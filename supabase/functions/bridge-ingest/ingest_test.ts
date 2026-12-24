// bridge-ingest's rules (MC-13 … MC-19): deno test --allow-env --allow-read supabase/functions
import { assertEquals } from 'jsr:@std/assert@1';
import { handle, SKEW_MS, verify } from './ingest.ts';

const enc = { encode: (s: string) => new TextEncoder().encode(s) as Uint8Array<ArrayBuffer> };
const hex = (h: string) => Uint8Array.from(h.match(/../g)!.map((x) => parseInt(x, 16)));
const b64 = (u: Uint8Array) => btoa(String.fromCharCode(...u));
const NOW = Date.parse('2026-12-24T10:00:00Z');
const BRIDGE = '0b0f8a9e-5f43-4c3a-9a51-5e1a7d3c2b10';

async function aKey() {
  const k = await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']) as CryptoKeyPair;
  const pub = b64(new Uint8Array(await crypto.subtle.exportKey('raw', k.publicKey)));
  const sign = async (body: Uint8Array<ArrayBuffer>) =>
    b64(new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, k.privateKey, body)));
  return { pub, sign };
}

function db(key: string | null, seen: unknown[] = []) {
  return {
    pair: (code: string, publicKey: string, name: string) => {
      seen.push(['pair', code, publicKey, name]);
      return Promise.resolve(code === 'ABCDEFGH' ? { kind: 'paired', bridge: BRIDGE } : { kind: 'code_wrong' });
    },
    key: () => Promise.resolve(key),
    ingest: (bridge: string, items: unknown[]) => {
      seen.push(['ingest', bridge, items.length]);
      return Promise.resolve({ kind: 'kept', accepted: items.map((i) => (i as { id: string }).id), refused: [] });
    },
  };
}

const headers = (h: Record<string, string>) => new Headers(h);

Deno.test('MC-13 Ed25519 as RFC 8032 has it (the same vector the box is tested with)', async () => {
  const pub = b64(hex('d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a'));
  const sig = b64(hex('e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b'));
  assertEquals(await verify(pub, new Uint8Array(), sig), true);
  assertEquals(await verify(pub, enc.encode('x'), sig), false);
  assertEquals(await verify('not base64!', new Uint8Array(), sig), false);
  assertEquals(await verify(pub, new Uint8Array(), 'AAAA'), false);
});

Deno.test('MC-14 pairing is signed by the new key itself', async () => {
  const k = await aKey();
  const body = enc.encode(JSON.stringify({ pair: 'ABCDEFGH', public_key: k.pub, name: 'Lab bench box' }));
  const seen: unknown[] = [];
  const ok = await handle('POST', headers({ 'x-bridge-signature': await k.sign(body) }), body, db(null, seen), NOW);
  assertEquals(ok, { status: 200, body: { kind: 'paired', bridge: BRIDGE } });
  assertEquals(seen, [['pair', 'ABCDEFGH', k.pub, 'Lab bench box']]);
  // someone else's signature, or none: nothing reaches the database
  const other = await aKey();
  const forged = await handle('POST', headers({ 'x-bridge-signature': await other.sign(body) }), body, db(null, seen),
    NOW);
  assertEquals(forged.body.kind, 'bad_signature');
  assertEquals((await handle('POST', headers({}), body, db(null), NOW)).body.kind, 'bad_signature');
  assertEquals(seen.length, 1);
  const wrong = enc.encode(JSON.stringify({ pair: 'ZZZZZZZZ', public_key: k.pub, name: '' }));
  assertEquals(
    await handle('POST', headers({ 'x-bridge-signature': await k.sign(wrong) }), wrong, db(null), NOW),
    { status: 400, body: { kind: 'code_wrong' } },
  );
});

async function sent(k: { sign: (b: Uint8Array<ArrayBuffer>) => Promise<string> }, items: unknown[], at = NOW, bridge = BRIDGE) {
  const body = enc.encode(JSON.stringify({ bridge, at: new Date(at).toISOString(), items }));
  return { body, h: headers({ 'x-bridge-id': bridge, 'x-bridge-signature': await k.sign(body) }) };
}

Deno.test('MC-15 a paired box is checked with its own key; items reach the database once checked', async () => {
  const k = await aKey();
  const seen: unknown[] = [];
  const { body, h } = await sent(k, [{ id: 'a' }, { id: 'b' }]);
  assertEquals(await handle('POST', h, body, db(k.pub, seen), NOW),
    { status: 200, body: { kind: 'kept', accepted: ['a', 'b'], refused: [] } });
  assertEquals(seen, [['ingest', BRIDGE, 2]]);
});

Deno.test('MC-16 a changed byte, another key or an unpaired box: refused before the database', async () => {
  const k = await aKey();
  const seen: unknown[] = [];
  const { body, h } = await sent(k, [{ id: 'a', value: '112' }]);
  const changed = enc.encode(new TextDecoder().decode(body).replace('112', '113'));
  assertEquals((await handle('POST', h, changed, db(k.pub, seen), NOW)).body.kind, 'bad_signature');
  assertEquals((await handle('POST', h, body, db((await aKey()).pub, seen), NOW)).body.kind, 'bad_signature');
  assertEquals((await handle('POST', h, body, db(null, seen), NOW)), { status: 401, body: { kind: 'unknown_bridge' } });
  assertEquals(seen, []);
});

Deno.test('MC-17 only the last 10 minutes, and the header names the same box as the body', async () => {
  const k = await aKey();
  const old = await sent(k, [], NOW - SKEW_MS - 1000);
  assertEquals((await handle('POST', old.h, old.body, db(k.pub), NOW)).body.kind, 'stale');
  const ahead = await sent(k, [], NOW + SKEW_MS + 1000);
  assertEquals((await handle('POST', ahead.h, ahead.body, db(k.pub), NOW)).body.kind, 'stale');
  const mixed = await sent(k, []);
  const other = headers({ 'x-bridge-id': 'f'.repeat(8) + '-0000-0000-0000-' + '0'.repeat(12),
    'x-bridge-signature': mixed.h.get('x-bridge-signature')! });
  assertEquals((await handle('POST', other, mixed.body, db(k.pub), NOW)).body.kind, 'bad_bridge');
});

Deno.test('MC-18 the shape: POST only, JSON, at most 500 items, at most 1 MB', async () => {
  const k = await aKey();
  assertEquals((await handle('GET', headers({}), new Uint8Array(), db(k.pub), NOW)).status, 405);
  assertEquals((await handle('POST', headers({ 'x-bridge-signature': 'x' }), enc.encode('not json'), db(k.pub), NOW))
    .body.kind, 'not_json');
  const many = await sent(k, Array.from({ length: 501 }, (_, i) => ({ id: String(i) })));
  assertEquals((await handle('POST', many.h, many.body, db(k.pub), NOW)).body.kind, 'too_many');
  assertEquals((await handle('POST', headers({}), new Uint8Array(1_000_001), db(k.pub), NOW)).status, 413);
});

Deno.test('MC-19 what the database says about the box is passed on as said', async () => {
  const k = await aKey();
  const { body, h } = await sent(k, [{ id: 'a' }]);
  const gone = { ...db(k.pub), ingest: () => Promise.resolve({ kind: 'unknown_bridge' }) };
  assertEquals(await handle('POST', h, body, gone, NOW), { status: 401, body: { kind: 'unknown_bridge' } });
});
