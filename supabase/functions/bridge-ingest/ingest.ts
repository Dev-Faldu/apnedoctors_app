// The bridge's way in (deep 20 section 3). A box at a clinic or lab sends what its machines sent, signed with its own
// Ed25519 key over the exact bytes of the request. Nothing here trusts the body before the signature checks:
// pairing (MC3) is signed by the new key itself, so the server knows the box holds it; every later request is checked
// with the key saved when it paired, and must be from the last 10 minutes. The database keeps each item once.
export const MAX_BODY = 1_000_000;
export const SKEW_MS = 10 * 60 * 1000;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export type Db = {
  pair: (code: string, publicKey: string, name: string) => Promise<Record<string, unknown>>;
  key: (bridge: string) => Promise<string | null>;
  ingest: (bridge: string, items: unknown[]) => Promise<Record<string, unknown>>;
};

export type Answer = { status: number; body: Record<string, unknown> };

function bytes(b64: string): Uint8Array<ArrayBuffer> | null {
  try {
    return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  } catch {
    return null;
  }
}

/** Ed25519 (RFC 8032) over the exact bytes; any bad key, signature or encoding is a no. */
export async function verify(publicB64: string, body: Uint8Array<ArrayBuffer>, signatureB64: string):
  Promise<boolean> {
  const raw = bytes(publicB64);
  const sig = bytes(signatureB64);
  if (!raw || !sig || raw.length !== 32 || sig.length !== 64) return false;
  try {
    const key = await crypto.subtle.importKey('raw', raw, { name: 'Ed25519' }, false, ['verify']);
    return await crypto.subtle.verify({ name: 'Ed25519' }, key, sig, body);
  } catch {
    return false;
  }
}

const no = (status: number, kind: string): Answer => ({ status, body: { kind } });

export async function handle(method: string, headers: Headers, body: Uint8Array<ArrayBuffer>, db: Db,
  now = Date.now()):
  Promise<Answer> {
  if (method !== 'POST') return no(405, 'post_only');
  if (body.length > MAX_BODY) return no(413, 'too_big');
  let json: Record<string, unknown>;
  try {
    const parsed = JSON.parse(new TextDecoder().decode(body));
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return no(400, 'not_json');
    json = parsed as Record<string, unknown>;
  } catch {
    return no(400, 'not_json');
  }
  const signature = headers.get('x-bridge-signature') ?? '';
  if (!signature) return no(401, 'bad_signature');

  if (typeof json.pair === 'string') {
    const key = typeof json.public_key === 'string' ? json.public_key : '';
    if (!(await verify(key, body, signature))) return no(401, 'bad_signature');
    const name = typeof json.name === 'string' ? json.name : '';
    const r = await db.pair(json.pair, key, name);
    return { status: r.kind === 'paired' ? 200 : 400, body: r };
  }

  const bridge = headers.get('x-bridge-id') ?? '';
  if (!UUID.test(bridge) || json.bridge !== bridge) return no(400, 'bad_bridge');
  const key = await db.key(bridge);
  if (!key) return no(401, 'unknown_bridge');
  if (!(await verify(key, body, signature))) return no(401, 'bad_signature');
  const at = typeof json.at === 'string' ? Date.parse(json.at) : NaN;
  if (!Number.isFinite(at) || Math.abs(now - at) > SKEW_MS) return no(401, 'stale');
  if (!Array.isArray(json.items)) return no(400, 'no_items');
  if (json.items.length > 500) return no(400, 'too_many');
  const r = await db.ingest(bridge, json.items);
  if (r.kind === 'unknown_bridge') return { status: 401, body: r };
  if (r.kind !== 'kept') return { status: 400, body: r };
  return { status: 200, body: r };
}
