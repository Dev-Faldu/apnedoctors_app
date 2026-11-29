// Reading UIDAI's Aadhaar paperless offline e-KYC file, for one purpose: is this person a woman? (Her space is only for
// women, founder 2026-11-29.) The file is a ZIP she downloads from UIDAI and locks with a 4-digit share code she picks;
// inside, one XML document signed by UIDAI. We open it with her code, check UIDAI's signature over the whole document,
// and read only the gender, the birth year and what makes a one-way identity hash. Nothing here keeps the file, the
// photo, the address or any Aadhaar number (Aadhaar Act s.8A: offline verification, with her consent).
import { DOMParser } from 'npm:@xmldom/xmldom@0.8.10';
import { SignedXml } from 'npm:xml-crypto@6.1.2';
import { configure, TextWriter, Uint8ArrayReader, ZipReader } from 'npm:@zip.js/zip.js@2.7.57';

configure({ useWebWorkers: false });

/// A reason the file can't confirm anything, as a word the app turns into plain words.
export type KycProblem = 'wrong_code' | 'invalid' | 'stale';

export class KycError extends Error {
  constructor(readonly problem: KycProblem) {
    super(problem);
  }
}

export type Kyc = {
  gender: 'F' | 'M' | 'T';
  dobYear: number;
  /// When UIDAI made the file (from its reference id).
  generatedAt: Date;
  /// What the identity hash is made from; never stored as it is.
  identity: string;
};

const DSIG = 'http://www.w3.org/2000/09/xmldsig#';
/// UIDAI's files are meant to be fresh: older than this, she downloads a new one.
export const maxAge = 3 * 24 * 60 * 60 * 1000;

/// Opens the ZIP with her share code and returns the XML inside. A wrong code or a file that isn't a ZIP are refused.
export async function unzipKyc(bytes: Uint8Array, shareCode: string): Promise<string> {
  let reader: ZipReader<unknown> | undefined;
  try {
    reader = new ZipReader(new Uint8ArrayReader(bytes), { password: shareCode });
    const entries = await reader.getEntries();
    const xml = entries.find((e) => !e.directory && e.filename.toLowerCase().endsWith('.xml'));
    if (!xml?.getData) throw new KycError('invalid');
    return await xml.getData(new TextWriter(), { password: shareCode });
  } catch (e) {
    if (e instanceof KycError) throw e;
    const message = String((e as Error)?.message ?? e).toLowerCase();
    throw new KycError(message.includes('password') ? 'wrong_code' : 'invalid');
  } finally {
    await reader?.close().catch(() => {});
  }
}

/// Checks UIDAI's signature with [certPem] and reads the answer from the signed document only (never from anything
/// outside the signature, so nothing can be slipped in beside it).
export function readKyc(xml: string, certPem: string, now: Date): Kyc {
  let signed: string;
  try {
    const doc = new DOMParser().parseFromString(xml, 'text/xml');
    const sigs = doc.getElementsByTagNameNS(DSIG, 'Signature');
    if (sigs.length !== 1) throw new KycError('invalid');
    const sig = new SignedXml({ publicCert: certPem });
    sig.loadSignature(sigs[0]);
    // the one reference must cover the whole document
    const refs = sig.getReferences();
    if (refs.length !== 1 || (refs[0].uri ?? '') !== '') throw new KycError('invalid');
    if (!sig.checkSignature(xml)) throw new KycError('invalid');
    const covered = sig.getSignedReferences();
    if (covered.length !== 1) throw new KycError('invalid');
    signed = covered[0];
  } catch (e) {
    if (e instanceof KycError) throw e;
    throw new KycError('invalid');
  }
  const doc = new DOMParser().parseFromString(signed, 'text/xml');
  const root = doc.documentElement;
  const poi = doc.getElementsByTagName('Poi')[0];
  if (!root || root.tagName !== 'OfflinePaperlessKyc' || !poi) throw new KycError('invalid');
  const ref = root.getAttribute('referenceId') ?? '';
  const gender = poi.getAttribute('gender') ?? '';
  const dob = poi.getAttribute('dob') ?? '';
  const name = (poi.getAttribute('name') ?? '').trim().toLowerCase().replace(/\s+/g, ' ');
  const when = /^(\d{4})(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{3})$/.exec(ref);
  const year = /(\d{4})$/.exec(dob);
  if (!when || !year || !name || (gender !== 'F' && gender !== 'M' && gender !== 'T')) throw new KycError('invalid');
  // UIDAI writes the time in IST (UTC+5:30)
  const [, last4, y, mo, d, h, mi, s, ms] = when;
  const generatedAt = new Date(Date.UTC(+y, +mo - 1, +d, +h, +mi, +s, +ms) - 330 * 60 * 1000);
  const age = now.getTime() - generatedAt.getTime();
  if (age > maxAge || age < -10 * 60 * 1000) throw new KycError('stale');
  return { gender, dobYear: +year[1], generatedAt, identity: `${name}|${dob}|${last4}` };
}

/// A one-way, salted hash of who the file belongs to: one Aadhaar confirms one account.
export async function identityHash(salt: string, kyc: Kyc): Promise<string> {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(salt), { name: 'HMAC', hash: 'SHA-256' }, false, [
    'sign',
  ]);
  const mac = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(kyc.identity));
  return Array.from(new Uint8Array(mac), (b) => b.toString(16).padStart(2, '0')).join('');
}

/// The birth year About you saved should be the one on Aadhaar (a year either way: Aadhaar dates are often rounded;
/// two for an age-only estimate), so a file from someone else in the family doesn't confirm this person.
export function sameYear(profileYear: number | null, estimated: boolean, kycYear: number): boolean {
  if (profileYear == null) return false;
  return Math.abs(profileYear - kycYear) <= (estimated ? 2 : 1);
}
