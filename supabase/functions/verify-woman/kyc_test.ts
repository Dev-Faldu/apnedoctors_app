// The Aadhaar offline e-KYC reader, against files signed here with a throwaway key the way UIDAI signs (enveloped
// XML signature over the whole document, RSA-SHA256), locked in a ZIP with a share code.
//   deno test --allow-env supabase/functions/verify-woman
import { assert, assertEquals, assertNotEquals, assertRejects, assertThrows } from 'jsr:@std/assert@1.0.13';
import { generateKeyPairSync } from 'node:crypto';
import { SignedXml } from 'npm:xml-crypto@6.1.2';
import { TextReader, Uint8ArrayWriter, ZipWriter } from 'npm:@zip.js/zip.js@2.7.57';
import { identityHash, KycError, maxAge, readKyc, sameYear, unzipKyc } from './kyc.ts';

const uidai = generateKeyPairSync('rsa', { modulusLength: 2048 });
const uidaiPublic = uidai.publicKey.export({ type: 'spki', format: 'pem' }).toString();
const uidaiPrivate = uidai.privateKey.export({ type: 'pkcs8', format: 'pem' }).toString();
const stranger = generateKeyPairSync('rsa', { modulusLength: 2048 });
const strangerPrivate = stranger.privateKey.export({ type: 'pkcs8', format: 'pem' }).toString();

/// UIDAI's reference id: the Aadhaar's last four digits, then when the file was made, in IST.
function referenceId(last4: string, at: Date): string {
  const ist = new Date(at.getTime() + 330 * 60 * 1000);
  const p = (n: number, w = 2) => String(n).padStart(w, '0');
  return `${last4}${ist.getUTCFullYear()}${p(ist.getUTCMonth() + 1)}${p(ist.getUTCDate())}${p(ist.getUTCHours())}` +
    `${p(ist.getUTCMinutes())}${p(ist.getUTCSeconds())}${p(ist.getUTCMilliseconds(), 3)}`;
}

function kycXml({ gender = 'F', dob = '14-03-2002', at = new Date(), name = 'Priya Shah' } = {}): string {
  return `<?xml version="1.0" encoding="UTF-8"?><OfflinePaperlessKyc referenceId="${referenceId('4321', at)}">` +
    `<UidData><Poi dob="${dob}" e="" gender="${gender}" m="" name="${name}"/>` +
    `<Poa careof="" country="India" dist="Rajkot" house="" pc="360001" state="Gujarat"/><Pht>AAAA</Pht></UidData>` +
    `</OfflinePaperlessKyc>`;
}

function sign(xml: string, key = uidaiPrivate): string {
  const c14n = 'http://www.w3.org/TR/2001/REC-xml-c14n-20010315';
  const sig = new SignedXml({
    privateKey: key,
    canonicalizationAlgorithm: c14n,
    signatureAlgorithm: 'http://www.w3.org/2001/04/xmldsig-more#rsa-sha256',
  });
  sig.addReference({
    xpath: '/*',
    transforms: ['http://www.w3.org/2000/09/xmldsig#enveloped-signature', c14n],
    digestAlgorithm: 'http://www.w3.org/2001/04/xmlenc#sha256',
    isEmptyUri: true,
  });
  sig.computeSignature(xml);
  return sig.getSignedXml();
}

async function zipped(xml: string, code: string): Promise<Uint8Array> {
  const writer = new ZipWriter(new Uint8ArrayWriter(), { password: code, zipCrypto: true });
  await writer.add('offlineaadhaar20261129104256123.xml', new TextReader(xml));
  return await writer.close();
}

Deno.test('a file UIDAI signed says she is a woman, with her birth year', () => {
  const kyc = readKyc(sign(kycXml()), uidaiPublic, new Date());
  assertEquals([kyc.gender, kyc.dobYear], ['F', 2002]);
  assertEquals(kyc.identity, 'priya shah|14-03-2002|4321');
});

Deno.test('T is read as written (welcome in women’s spaces), M as a man', () => {
  assertEquals(readKyc(sign(kycXml({ gender: 'T' })), uidaiPublic, new Date()).gender, 'T');
  assertEquals(readKyc(sign(kycXml({ gender: 'M' })), uidaiPublic, new Date()).gender, 'M');
});

Deno.test('a man who edits his file to say F is refused: the signature no longer holds', () => {
  const edited = sign(kycXml({ gender: 'M' })).replace('gender="M"', 'gender="F"');
  const e = assertThrows(() => readKyc(edited, uidaiPublic, new Date()), KycError);
  assertEquals(e.problem, 'invalid');
});

Deno.test('a file signed by anyone but UIDAI is refused', () => {
  const e = assertThrows(() => readKyc(sign(kycXml(), strangerPrivate), uidaiPublic, new Date()), KycError);
  assertEquals(e.problem, 'invalid');
});

Deno.test('an unsigned file, or not a UIDAI file at all, is refused', () => {
  assertThrows(() => readKyc(kycXml(), uidaiPublic, new Date()), KycError);
  assertThrows(() => readKyc('<html></html>', uidaiPublic, new Date()), KycError);
});

Deno.test('a file older than three days is refused: she downloads a new one', () => {
  const old = new Date(Date.now() - maxAge - 60_000);
  const e = assertThrows(() => readKyc(sign(kycXml({ at: old })), uidaiPublic, new Date()), KycError);
  assertEquals(e.problem, 'stale');
});

Deno.test('the ZIP opens with her share code, and only with it', async () => {
  const signed = sign(kycXml());
  const bytes = await zipped(signed, '2468');
  assertEquals(await unzipKyc(bytes, '2468'), signed);
  const wrong = await assertRejects(() => unzipKyc(bytes, '1357'), KycError);
  assertEquals(wrong.problem, 'wrong_code');
  const junk = await assertRejects(() => unzipKyc(new TextEncoder().encode('not a zip'), '2468'), KycError);
  assertEquals(junk.problem, 'invalid');
});

Deno.test('one Aadhaar, one hash: the same file always hashes the same, never readable back', async () => {
  const kyc = readKyc(sign(kycXml()), uidaiPublic, new Date());
  const salt = 's'.repeat(40);
  const a = await identityHash(salt, kyc);
  assertEquals(a, await identityHash(salt, kyc));
  assert(/^[0-9a-f]{64}$/.test(a));
  assert(!a.includes('4321'));
  assertNotEquals(a, await identityHash('t'.repeat(40), kyc));
});

Deno.test('the birth year must be hers: a year either way, two for an age-only estimate', () => {
  assert(sameYear(2002, false, 2002));
  assert(sameYear(2001, false, 2002));
  assert(!sameYear(1999, false, 2002));
  assert(sameYear(2000, true, 2002));
  assert(!sameYear(null, false, 2002));
});
