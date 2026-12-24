// POST from a bridge box (deep 20 section 3): pairing once, then what its machines sent. See ingest.ts for the rules.
// The box has no person's token, so deploy with verify_jwt off: the Ed25519 signature is its proof. Runs as the
// service role (Supabase sets SUPABASE_SERVICE_ROLE_KEY for every function).
import { createClient } from 'npm:@supabase/supabase-js@2.49.4';
import { handle, MAX_BODY } from './ingest.ts';

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) return json({ kind: 'not_ready' }, 503);
  if (Number(req.headers.get('content-length') ?? '0') > MAX_BODY) return json({ kind: 'too_big' }, 413);
  const db = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
  const rpc = async (fn: string, args: Record<string, unknown>) => {
    const { data, error } = await db.rpc(fn, args);
    if (error) throw error;
    return data;
  };
  try {
    const body = new Uint8Array(await req.arrayBuffer());
    const r = await handle(req.method, req.headers, body, {
      pair: (code, publicKey, name) => rpc('bridge_pair', { p_code: code, p_public_key: publicKey, p_name: name }),
      key: (bridge) => rpc('bridge_key', { p_bridge: bridge }),
      ingest: (bridge, items) => rpc('bridge_ingest', { p_bridge: bridge, p_items: items }),
    });
    return json(r.body, r.status);
  } catch {
    return json({ kind: 'failed' }, 500);
  }
});
