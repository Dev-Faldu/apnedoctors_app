// The assistant's words and checks, with no runtime APIs, so they are tested on their own: the system prompts, the
// reply check, and reading an emergency card from what someone said (keeping only what they actually said).
import { offLimits, SAFE_INSTEAD, SAFE_URGENT, screen } from '../_shared/safety.ts';

export type Who = { first: string; teen: boolean };
export type Turn = { role: 'user' | 'assistant'; content: string };

/** Claude, through Anthropic's own API (founder, 2026-12-27: "Yes, Claude API now"), in place of NVIDIA's free trial,
 * which isn't for real people's health. Only for a paid plan, with limits (the ai_plans migration): which model each
 * plan gets, and the most an answer may write, come from the server's allowance; the key is the ANTHROPIC_API_KEY
 * secret, never in the app. */
export type Mode = 'chat' | 'card' | 'act';

/** How hard the model thinks before it answers: a short reply in a conversation at medium; reading a card or one step
 * out of someone's words at low (it only reads; every item is checked against their words after). */
export const EFFORT: Record<Mode, 'low' | 'medium'> = { chat: 'medium', card: 'low', act: 'low' };

/** The turns as Claude takes them: the conversation must start with the person, so anything the app said first goes. */
export function forClaude(turns: Turn[]): Turn[] {
  const first = turns.findIndex((t) => t.role === 'user');
  return first < 0 ? [] : turns.slice(first);
}

/** What one answer used, as Anthropic counts it (kept, priced on the server). */
export type Used = { input: number; output: number; cacheRead: number; cacheWrite: number; served: string | null };

/** What a reply says, read by its fields: the text blocks joined (thinking and fallback markers skipped), whether the
 * model declined (a refusal left after the fallback models had their turn; never shown as words), and what it used. */
export function readClaude(r: {
  model?: string | null;
  stop_reason?: string | null;
  content?: { type: string; text?: unknown }[];
  usage?: {
    input_tokens?: number | null;
    output_tokens?: number | null;
    cache_read_input_tokens?: number | null;
    cache_creation_input_tokens?: number | null;
  } | null;
}): { text: string; refused: boolean; used: Used } {
  const n = (x: number | null | undefined) => (typeof x === 'number' && x > 0 ? Math.ceil(x) : 0);
  const used: Used = {
    input: n(r.usage?.input_tokens),
    output: n(r.usage?.output_tokens),
    cacheRead: n(r.usage?.cache_read_input_tokens),
    cacheWrite: n(r.usage?.cache_creation_input_tokens),
    served: typeof r.model === 'string' && r.model ? r.model : null,
  };
  if (r.stop_reason === 'refusal') return { text: '', refused: true, used };
  const text = (r.content ?? [])
    .filter((b) => b.type === 'text' && typeof b.text === 'string')
    .map((b) => b.text as string)
    .join('')
    .trim();
  return { text, refused: false, used };
}

/** The server's allowance read carefully: go on with the plan's model and the most it may write, or stop with what the
 * app shows. No plan: needs_plan. A limit spent: limit, which one and when it resets. Anything else (a model too dear
 * for the plan, an answer that doesn't read): not switched on yet. Never a model outside Claude's. */
export type Gate =
  | { go: true; model: string; maxTokens: number; plan: string }
  | { go: false; status: number; body: Record<string, unknown> };

export function gateFrom(a: unknown): Gate {
  const x = a && typeof a === 'object' ? (a as Record<string, unknown>) : {};
  if (
    x.allowed === true && typeof x.model === 'string' && /^claude-[a-z0-9-]+$/.test(x.model) &&
    typeof x.max_tokens === 'number' && x.max_tokens >= 256 && x.max_tokens <= 16000 && typeof x.plan === 'string'
  ) {
    return { go: true, model: x.model, maxTokens: x.max_tokens, plan: x.plan };
  }
  if (x.why === 'no_plan') return { go: false, status: 402, body: { kind: 'needs_plan' } };
  // the model picked costs more than the plan's window holds: it runs only on extra usage (credit)
  if (x.why === 'needs_credit') return { go: false, status: 402, body: { kind: 'needs_credit' } };
  if (x.why === 'week' || x.why === 'window') {
    return {
      go: false,
      status: 429,
      body: { kind: 'limit', which: x.why, resets_at: typeof x.resets_at === 'string' ? x.resets_at : null },
    };
  }
  return { go: false, status: 503, body: { kind: 'not_ready' } };
}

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

// ---------------------------------------------------------------------------------------------------------------------
// Act: what the person said becomes ONE step the app can take (companion.md, AG). The model sees only their words, the
// kinds of doctor and the facts they chose to save; never their visits, medicines or people. It names which visit,
// medicine or person in the person's own words, and the phone matches those against its own records, then asks for
// their yes before anything that books, moves, cancels, remembers or switches something.

export const INTENTS = [
  'chat',
  'find_care',
  'book',
  'move_visit',
  'cancel_visit',
  'mark_dose',
  'remember',
  'open',
  'automation',
] as const;
export type Intent = (typeof INTENTS)[number];

/** The kinds of doctor, as the app shows them (book.dart's Department): picking one is routing, never a diagnosis. */
export const KINDS: Record<string, string> = {
  general: 'General medicine: fever, cough, body ache and most everyday problems',
  children: 'Children: babies and children',
  women: "Women's health: periods, pregnancy and women's health",
  skin: 'Skin: skin, hair and nails',
  bones: 'Bones and joints: bones, joints, back and sprains',
  eyes: 'Eyes: eyes and sight',
  ent: 'Ear, nose, throat',
  teeth: 'Teeth: teeth and gums',
  mind: 'Mind: stress, mood, sleep and worries',
};
export const PLACES = ['medicines', 'care', 'card', 'you', 'her_space', 'automations', 'sos'] as const;
export const AUTOMATIONS = ['new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed'] as const;
const PARTS = ['morning', 'afternoon', 'evening'];
const MOMENTS = ['breakfast', 'lunch', 'dinner', 'now'];
const WEEKDAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

export type Plan = {
  say: string;
  intent: Intent;
  kind: string | null;
  who: string | null; // the person's own word for whom: "Ba", "my mother"; null: themselves
  day: string | null; // an India date, YYYY-MM-DD, today to 14 days on
  part: string | null;
  doctor: string | null;
  medicine: string | null;
  moment: string | null;
  status: 'taken' | 'skipped' | null;
  fact: string | null;
  place: string | null;
  automation: string | null;
  enabled: boolean | null;
};

export function actPrompt(who: Who, memory: string[], todayLine: string): string {
  return [
    'You are ApneDoctors, the assistant inside the ApneDoctors app in India. Turn what the person says into ONE step',
    'the app can take, and a short reply. Return JSON only, with exactly these keys:',
    '{"say": string, "intent": string, "kind": string|null, "who": string|null, "day": string|null,',
    ' "part": "morning"|"afternoon"|"evening"|null, "doctor": string|null, "medicine": string|null,',
    ' "moment": "breakfast"|"lunch"|"dinner"|"now"|null, "status": "taken"|"skipped"|null, "fact": string|null,',
    ' "place": string|null, "automation": string|null, "enabled": true|false|null}',
    'Intents:',
    '- "find_care": they feel unwell or want a doctor. kind = the kind of doctor below that fits their words best',
    '  ("general" when unsure). Choosing a kind is not a diagnosis.',
    '- "book": they ask to book a visit, token or appointment. kind, who, day, part and doctor as they said them.',
    '- "move_visit" or "cancel_visit": change or cancel a visit. day and part for the new time; doctor or who, in',
    '  their words, to say which visit.',
    '- "mark_dose": they say they took or skipped medicines. medicine = the exact word they used, or null for all of',
    '  that moment; moment; status.',
    '- "remember": they ask you to remember something about them or their family. fact = their words, short.',
    `- "open": they want to see part of the app. place: one of ${PLACES.join(', ')}.`,
    `- "automation": they want to be told about something automatically, or to stop it. automation: one of`,
    `  ${AUTOMATIONS.join(', ')} (a new plan arrives, a token tomorrow, the doctor's check-in, medicines running`,
    '  low, a dose not marked); enabled true or false.',
    '- "chat": anything else.',
    'who: null when it is for themselves; otherwise their own word for the person ("Ba", "my mother").',
    'day: "today", "tomorrow", a weekday name, or YYYY-MM-DD; null if they did not say.',
    'Rules you never break:',
    '- Never diagnose. Never name a condition or disease.',
    '- Never suggest, name or dose a medicine. Never put a medicine name in "say".',
    '- Never talk about calories, weight, dieting or fasting.',
    '- If anything could be urgent, "say" tells them to call 112 now, and intent is "chat".',
    '- Never invent anything they did not say: use null.',
    '- "say" never claims something is done: the app does it after their yes. 1 or 2 short sentences, simple',
    '  English, warm and plain. No emoji.',
    'Kinds of doctor:',
    ...Object.entries(KINDS).map(([k, v]) => `- ${k}: ${v}`),
    `Today in India: ${todayLine}.`,
    `Person: ${who.first || 'unknown name'}${who.teen ? ', a teenager (13-17): keep everything age-appropriate' : ''}.`,
    ...(memory.length ? ['What they asked you to remember:', ...memory.map((m) => `- ${m}`)] : []),
  ].join('\n');
}

const iso = (d: Date) => d.toISOString().slice(0, 10);

/** An India date from the model's day: today, tomorrow, a weekday (the next one, today included), or a date 0–14 days
 * on. Anything else: null. [todayIst] is today's India date, YYYY-MM-DD. */
export function resolveDay(raw: unknown, todayIst: string): string | null {
  if (typeof raw !== 'string') return null;
  const s = raw.trim().toLowerCase();
  const base = new Date(`${todayIst}T00:00:00Z`);
  const plus = (n: number) => iso(new Date(base.getTime() + n * 864e5));
  if (s === 'today') return todayIst;
  if (s === 'tomorrow') return plus(1);
  const w = WEEKDAYS.indexOf(s);
  if (w >= 0) return plus((w - base.getUTCDay() + 7) % 7);
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) {
    const n = Math.round((new Date(`${s}T00:00:00Z`).getTime() - base.getTime()) / 864e5);
    return n >= 0 && n <= 14 ? s : null;
  }
  return null;
}

/** The model's step, kept only where it holds: a known intent and kinds, a day within 14 days, and every free word
 * (who, doctor, medicine, fact) something the person actually wrote. "say" passes the reply check; if it fails, the step
 * becomes a plain safe reply. Unreadable: null (the caller answers "couldn't answer"). */
export function readPlan(modelText: string, source: string, todayIst: string): Plan | null {
  const m = /\{[\s\S]*\}/.exec(modelText.replace(/<think>[\s\S]*?<\/think>/gi, ''));
  if (!m) return null;
  let raw: Record<string, unknown>;
  try {
    raw = JSON.parse(m[0]);
  } catch {
    return null;
  }
  const pick = <T extends string>(x: unknown, from: readonly T[]): T | null =>
    typeof x === 'string' && (from as readonly string[]).includes(x.trim().toLowerCase())
      ? (x.trim().toLowerCase() as T)
      : null;
  const words = (x: unknown, max: number) => {
    if (typeof x !== 'string') return null;
    const t = x.trim().replace(/\s+/g, ' ').slice(0, max);
    return t && said(t, source) ? t : null;
  };
  let intent = pick(raw.intent, INTENTS) ?? 'chat';
  const { reply, replaced } = checkReply(String(raw.say ?? ''));
  if (replaced) intent = 'chat';
  const who = words(raw.who, 40);
  const plan: Plan = {
    say: reply,
    intent,
    kind: intent === 'find_care' || intent === 'book'
      ? (pick(raw.kind, Object.keys(KINDS)) ?? (intent === 'find_care' ? 'general' : null))
      : null,
    who: who && !/^(me|myself|i)$/i.test(who) ? who : null,
    day: resolveDay(raw.day, todayIst),
    part: pick(raw.part, PARTS),
    doctor: words(raw.doctor, 60),
    medicine: intent === 'mark_dose' ? words(raw.medicine, 60) : null,
    moment: pick(raw.moment, MOMENTS),
    status: pick(raw.status, ['taken', 'skipped'] as const),
    fact: intent === 'remember' ? words(raw.fact, 200) : null,
    place: pick(raw.place, PLACES),
    automation: pick(raw.automation, AUTOMATIONS),
    enabled: typeof raw.enabled === 'boolean' ? raw.enabled : null,
  };
  // a step that can't be taken without its one needed part becomes a plain reply
  if (
    (intent === 'remember' && !plan.fact) ||
    (intent === 'open' && !plan.place) ||
    (intent === 'automation' && (!plan.automation || plan.enabled === null))
  ) {
    plan.intent = 'chat';
  }
  if (intent === 'mark_dose' && !plan.status) plan.status = 'taken';
  return plan;
}
