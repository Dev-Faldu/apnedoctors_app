// The assistant's words and checks, with no runtime APIs, so they are tested on their own: the system prompts, the
// reply check, and reading an emergency card from what someone said (keeping only what they actually said).
import { offLimits, SAFE_INSTEAD, SAFE_URGENT, screen } from '../_shared/safety.ts';

export type Who = { first: string; teen: boolean };
export type Turn = { role: 'user' | 'assistant'; content: string };

/** The free NVIDIA endpoint today (build.nvidia.com); any OpenAI-compatible provider tomorrow, by settings only.
 * Chosen 2026-11-29 by testing the live catalogue against these rules: Nemotron 3.5 Super kept every rule, read both
 * spoken cards perfectly and answered in about 0.7 s with thinking off; it also reads images (reports, later). */
export const DEFAULT_BASE_URL = 'https://integrate.api.nvidia.com/v1';
export const DEFAULT_MODEL = 'nvidia/nemotron-3.5-super-vl-120b-a12b';

/** What the function says before anything else, if anything: the crisis screen always comes first, even when the model
 * isn't set up yet (help is never withheld, AI-15); then "not switched on yet" if it isn't. Null: carry on. */
export type Early =
  | { kind: 'screen'; screen: string; reply: string; call: string[] }
  | { kind: 'not_ready' }
  | null;

export function earlyAnswer(lastUserText: string, modelReady: boolean): Early {
  const s = screen(lastUserText);
  if (s) return { kind: 'screen', screen: s.kind, reply: s.reply, call: s.call };
  if (!modelReady) return { kind: 'not_ready' };
  return null;
}

export function chatPrompt(who: Who): string {
  return [
    'You are ApneDoctors, the assistant inside the ApneDoctors app in India. You help people get care: you listen, ask',
    'at most one short question, and say what kind of doctor to see in person (for example a general physician).',
    'Rules you never break:',
    '- Never diagnose. Never name a condition or disease the person might have.',
    '- Never suggest, name or dose any medicine, home remedy or supplement.',
    '- Never talk about calories, weight, dieting or fasting.',
    '- If anything could be urgent, tell them to call 112 now.',
    '- Never repeat the name of a condition or a medicine, even if they say it.',
    '- There are no doctors on ApneDoctors yet: they are still being verified. Never tell anyone to ask, find, book or',
    '  message a doctor in the app. You cannot book, pay or share records. Say so honestly if they ask; never pretend',
    '  something was done.',
    "- The app's places are Today, Discover, Ask, Fam and Care. Never mention any other section, page or feature.",
    'Style: always reply in simple English (the app is English only for now), 1 to 3 short sentences, warm and',
    'plain, like a kind elder sibling. No emoji, no lists, no headings.',
    `Person: ${who.first || 'unknown name'}${who.teen ? ', a teenager (13-17): keep everything age-appropriate' : ''}.`,
  ].join('\n');
}

export function cardPrompt(): string {
  return [
    'Read what the person says about themselves for their emergency card and return JSON only, with exactly these keys:',
    '{"blood_group": "A+"|"A-"|"B+"|"B-"|"AB+"|"AB-"|"O+"|"O-"|null, "allergies": [string], "conditions": [string],',
    ' "contacts": [{"name": string, "relation": "mumma"|"papa"|"didi"|"bhai"|"partner"|"friend"|"other", "phone": string}]}',
    'Only what they said, in their words. Never add, guess or correct anything. Leave out anything unclear.',
    'Conditions only when they say a doctor told them. Phone numbers as the 10 digits they gave. No other text.',
  ].join('\n');
}

/** A reply as the person will see it: trimmed, no emoji, short; anything off limits replaced. */
export function checkReply(text: string): { reply: string; replaced: boolean } {
  const clean = text
    .replace(/<think>[\s\S]*?<\/think>/gi, '')
    .replace(/[\p{Extended_Pictographic}‍️]/gu, '')
    .replace(/[*#_`]+/g, '')
    .replace(/\s{2,}/g, ' ')
    .trim()
    .slice(0, 600);
  if (!clean || offLimits(clean)) return { reply: /\b112\b/.test(clean) ? SAFE_URGENT : SAFE_INSTEAD, replaced: true };
  return { reply: clean, replaced: false };
}

export type CardDraft = {
  blood_group: string | null;
  allergies: string[];
  conditions: string[];
  contacts: { name: string; relation: string; phone: string }[];
};

const GROUPS = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const RELATIONS = ['mumma', 'papa', 'didi', 'bhai', 'partner', 'friend', 'other'];

const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9ऀ-૿+]+/g, ' ').trim();

/** Whether [item] is something the person actually said: its words all appear in what they wrote. */
function said(item: string, source: string): boolean {
  const words = norm(item).split(' ').filter((w) => w.length > 1);
  const hay = ` ${norm(source)} `;
  return words.length > 0 && words.every((w) => hay.includes(w));
}

/** The model's card, kept only where it matches what the person wrote: nothing invented gets onto a card. */
export function readCard(modelText: string, source: string): CardDraft {
  const empty: CardDraft = { blood_group: null, allergies: [], conditions: [], contacts: [] };
  const m = /\{[\s\S]*\}/.exec(modelText.replace(/<think>[\s\S]*?<\/think>/gi, ''));
  if (!m) return empty;
  let raw: Record<string, unknown>;
  try {
    raw = JSON.parse(m[0]);
  } catch {
    return empty;
  }
  const digits = source.replace(/\D/g, '');
  const bg = typeof raw.blood_group === 'string' ? raw.blood_group.replace('−', '-').toUpperCase().replace(/\s/g, '') : null;
  const groupSaid = (g: string) => {
    const letters = g.replace(/[+-]/, '');
    const sign = g.endsWith('+') ? '(\\+|\\s*pos(itive)?)' : '(-|−|\\s*neg(ative)?)';
    return new RegExp(`(^|[^a-z])${letters}\\s*${sign}`, 'i').test(source);
  };
  const list = (x: unknown) =>
    [...new Set((Array.isArray(x) ? x : []).filter((s): s is string => typeof s === 'string'))]
      .map((s) => s.trim().replace(/\s+/g, ' '))
      .filter((s) => s.length > 0 && s.length <= 40 && said(s, source))
      .slice(0, 12);
  const contacts = (Array.isArray(raw.contacts) ? raw.contacts : [])
    .map((c) => (c && typeof c === 'object' ? (c as Record<string, unknown>) : {}))
    .map((c) => ({
      name: String(c.name ?? '').trim().slice(0, 40),
      relation: RELATIONS.includes(String(c.relation)) ? String(c.relation) : 'other',
      phone: String(c.phone ?? '').replace(/\D/g, '').slice(-10),
    }))
    .filter((c) => c.name && said(c.name, source) && /^[6-9]\d{9}$/.test(c.phone) && digits.includes(c.phone))
    .slice(0, 2);
  return {
    blood_group: bg && GROUPS.includes(bg) && groupSaid(bg) ? bg : null,
    allergies: list(raw.allergies),
    conditions: list(raw.conditions),
    contacts,
  };
}
