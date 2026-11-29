// POST {zip: base64, shareCode: "1234"} with the signed-in person's token → {result}. result: woman | not_woman |
// identity_in_use | not_matching | wrong_code | invalid | stale | not_ready | sign_in | failed. The file is read in
// memory and dropped; only the answer is recorded (public.record_gender_check, service role).
import { createClient } from 'npm:@supabase/supabase-js@2.49.4';
import { identityHash, KycError, readKyc, sameYear, unzipKyc } from './kyc.ts';

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function bytesOf(b64: string): Uint8Array {
  const raw = atob(b64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ result: 'invalid' }, 405);
  const url = Deno.env.get('SUPABASE_URL') ?? '';
  const anon = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const cert = Deno.env.get('UIDAI_OFFLINE_CERT') ?? '';
  const salt = Deno.env.get('IDENTITY_SALT') ?? '';
  if (!url || !anon || !service || !cert || salt.length < 32) return json({ result: 'not_ready' }, 503);

  const asUser = createClient(url, anon, { global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } } });
  const { data: who } = await asUser.auth.getUser();
  const user = who?.user;
  if (!user) return json({ result: 'sign_in' }, 401);

  let body: { zip?: unknown; shareCode?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ result: 'invalid' }, 400);
  }
  const code = String(body.shareCode ?? '');
  const zip = String(body.zip ?? '');
  if (!/^\d{4}$/.test(code) || zip.length === 0 || zip.length > 8_000_000) return json({ result: 'invalid' }, 400);

  try {
    const kyc = readKyc(await unzipKyc(bytesOf(zip), code), cert, new Date());
    const admin = createClient(url, service, { auth: { persistSession: false } });
    const { data: profile } = await admin.from('profiles').select('birth_year, birth_estimated').eq('id', user.id).single();
    if (!sameYear(profile?.birth_year ?? null, profile?.birth_estimated === true, kyc.dobYear)) {
      return json({ result: 'not_matching' });
    }
    const { data, error } = await admin.rpc('record_gender_check', {
      person: user.id,
      gender: kyc.gender,
      method: 'aadhaar_offline',
      identity_hash: await identityHash(salt, kyc),
    });
    if (error || !data?.result) return json({ result: 'failed' }, 500);
    return json({ result: data.result });
  } catch (e) {
    if (e instanceof KycError) return json({ result: e.problem });
    return json({ result: 'failed' }, 500);
  }
});
