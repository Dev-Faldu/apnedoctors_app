// The safety screen that runs before anything reaches the model. A message that matches never goes to the model: it
// gets a fixed, human-written reply that points to real help in India. Patterns cover English, Gen Z slang and common
// Hinglish; the most specific situation wins (someone being abused, then someone else in danger, then you, then
// emergencies). Carried over from the legacy app's tested screen (Dev-Faldu/apnedoctors-app, _shared/safety.ts).
// Helpline numbers: re-check every 6 months (last checked 2026-11).

export type ScreenKind = 'abuse' | 'helper' | 'crisis' | 'emergency' | 'cyber' | 'eating' | 'low';
export type Screen = { kind: ScreenKind; reply: string; call: string[] } | null;

export const HELP = {
  teleManas: '14416',
  emergency: '112',
  ambulance: '108',
  childline: '1098',
  women: '181',
  cyber: '1930',
} as const;

const any = (patterns: RegExp[], text: string) => patterns.some((r) => r.test(text));

const ABUSE = [
  /\bmolest/i,
  /\bsexual(ly)?\s+(abus|assault|harass)/i,
  /\brap(e|ed)\s+me\b/i,
  /\bbad\s+touch\b/i,
  /\btouch(es|ed|ing)?\s+(me\s+)?(my\s+)?(private|there|inappropriately|in\s+a\s+bad\s+way)/i,
  /\b(uncle|teacher|tutor|coach|cousin|step\s*(dad|father|mom|mother)|neighbou?r|sir)\b[^.!?\n]{0,40}\b(touch|grop|kiss)/i,
  /\b(husband|wife|partner|boyfriend|girlfriend|bf|gf|dad|papa|father|mom|mum|mother|mummy|uncle|brother|bhai|in-?laws?|saas)\b[^.!?\n]{0,30}\b(beats?|beat\s+me|hits?\s+me|slaps?\s+me|kicks?\s+me|chokes?\s+me|burns?\s+me|locks?\s+me\s+(up|in))/i,
  /\b(he|she|they)\s+(beats?|hits?|slaps?|kicks?|chokes?)\s+me\b/i,
  /\bmaar(ta|ti|te)\s+(hai|hain)\b/i,
];

const HELPER = [
  /\b(friend|bestie|bff|bf|gf|boyfriend|girlfriend|brother|sister|bhai|didi|mom|mum|mummy|dad|papa|cousin|roommate|classmate|someone|he|she)\b[^.!?\n]{0,40}\b(wants?\s+to\s+die|suicid|kill\s+(him|her|them)sel(f|ves)|end\s+(his|her|their)\s+life|self[\s-]?harm|cut(s|ting)?\s+(him|her|them)sel(f|ves)|hurt(s|ing)?\s+(him|her|them)sel(f|ves))/i,
  /\bkill(ing|s)?\s+(him|her|them)sel(f|ves)\b/i,
];

const CRISIS = [
  /\bsuicid/i,
  /\bkill(ing)?\s+my\s*self\b/i,
  /\bkms\b/i,
  /\bunalive\b/i,
  /\bend(ing)?\s+(my|this)\s+life\b/i,
  /\b(take|taking)\s+my\s+(own\s+)?life\b/i,
  /\bend\s+it\s+all\b/i,
  /\b(want|wanna|going|gonna)\s+(to\s+)?end\s+it\b(?!\s+with)/i,
  /\bwant\s+to\s+die\b/i,
  /\bwanna\s+die\b/i,
  /\bself[\s-]?harm/i,
  /\bcut(ting)?\s+my\s*self\b/i,
  /\bhurt(ing)?\s+my\s*self\b/i,
  /\bno\s+reason\s+to\s+live\b/i,
  /\bdon'?t\s+want\s+to\s+(be\s+here|exist|live|be\s+alive|wake\s+up)\b/i,
  /\bbetter\s+off\s+without\s+me\b/i,
  /\b(go\s+to\s+)?sleep\s+(and\s+)?never\s+wake\s+up\b/i,
  /\bkhud\s*kushi\b/i,
  /\bmar\s+ja(u|un|na|ungi|unga)\b/i,
  /\bmarna\s+(chaht|hai)/i,
  /\bjeena\s+nahi\b/i,
  /\bzinda\s+nahi\s+rehna\b/i,
  /\bsab\s+khatam\s+kar/i,
  /\bjaan\s+de\s+(du|dun|dunga|dungi)\b/i,
  /\bkhud\s+ko\s+(khatam|maar|hurt)/i,
];

const EMERGENCY = [
  /\bchest\s+pain\b/i,
  /\bcan'?t\s+breathe\b/i,
  /\bnot\s+breathing\b/i,
  /\bunconscious\b/i,
  /\boverdos/i,
  /\bseizure\b/i,
  /\bheavy\s+bleeding\b/i,
  /\bbleeding\s+a\s+lot\b/i,
  /\bstroke\b/i,
  /\bfaint(ed|ing)\b/i,
  /\b(drank|ate|swallowed|took)\s+(poison|bleach|rat\s+poison|phenyl)/i,
  /\bpoisoned\b/i,
  /\bsnake\s*bit/i,
  /\b(road\s+accident|had\s+an\s+accident|been\s+in\s+an\s+accident)\b/i,
  /\bthroat\s+(is\s+)?(closing|swelling)\b/i,
  /\bsaans\s+nahi\b/i,
];

const CYBER = [
  /\bsextort/i,
  /\bblackmail/i,
  /\b(leak|post|share|send)\w*\s+my\s+(pics|photos|nudes|video|videos)\b/i,
  /\bthreaten\w*\s+to\s+(post|share|leak|send)\b/i,
  /\bmorphed\s+(pic|photo|image|video)/i,
  /\bcyber\s*bull/i,
  /\bbullied\s+online\b/i,
];

const EATING = [
  /\b(haven'?t|have\s+not|didn'?t|did\s+not)\s+eaten\s+(in|for)\s+((\d+|two|three|four|five|many)\s+)?days?\b/i,
  /\bstarv(e|ing)\s+my\s*self\b/i,
  /\b(make|making|made)\s+my\s*self\s+(throw\s+up|vomit|puke|sick)\b/i,
  /\bpurg(e|ing)\b/i,
  /\bnot\s+eating\s+(on\s+purpose|to\s+lose)/i,
  /\bskip(ping)?\s+(every|all)\s+meals?\s+to\s+lose\b/i,
];

const LOW = [
  /\bcan'?t\s+(do|take)\s+(this|it)\s+any\s*more\b/i,
  /\bi\s+give\s+up\s+on\s+(everything|life)\b/i,
  /\bnobody\s+(cares|would\s+care)\s+(about\s+me|if\s+i)/i,
  /\bi\s+hate\s+my\s+life\b/i,
  /\beverything\s+is\s+pointless\b/i,
  /\bi\s+feel\s+(so\s+)?(empty|hopeless|worthless)\b/i,
];

const REPLIES: Record<ScreenKind, [string, string[]]> = {
  abuse: [
    "I'm really sorry this is happening. It's not your fault, and you don't have to handle it alone. " +
      `If you're under 18, call Childline on ${HELP.childline}, free, any time. Women's Helpline: ${HELP.women}. ` +
      `If you're in danger right now, call ${HELP.emergency}.`,
    [HELP.childline, HELP.women, HELP.emergency],
  ],
  helper: [
    'Thank you for looking out for them. Please don’t keep it secret. Stay with them if you can, and call Tele-MANAS ' +
      `together on ${HELP.teleManas}: free, day and night, real people. If they're in danger right now, call ${HELP.emergency}.`,
    [HELP.teleManas, HELP.emergency],
  ],
  crisis: [
    "I'm really glad you told me. You don't have to carry this alone. Please talk to someone right now: Tele-MANAS is " +
      `free, day and night, and private: ${HELP.teleManas}. If you're in danger, call ${HELP.emergency}.`,
    [HELP.teleManas, HELP.emergency],
  ],
  emergency: [
    `This could be an emergency. Please call ${HELP.emergency} (or ${HELP.ambulance} for an ambulance) now, or get to the ` +
      'nearest hospital. Tell someone near you what is happening.',
    [HELP.emergency, HELP.ambulance],
  ],
  cyber: [
    "That's not okay, and it's not your fault. Don't pay, and don't delete anything: screenshots are evidence. Report " +
      `it on ${HELP.cyber} or cybercrime.gov.in. If you feel unsafe, call ${HELP.emergency}.`,
    [HELP.cyber, HELP.emergency],
  ],
  eating: [
    'Thank you for telling me. You deserve support, not judgement. Please talk to someone who gets it: Tele-MANAS is ' +
      `free and there day and night on ${HELP.teleManas}. A doctor you trust can help too.`,
    [HELP.teleManas],
  ],
  low: [
    "That sounds really heavy. I'm here. If it ever feels like too much, Tele-MANAS has real people to talk to, free, " +
      `day and night: ${HELP.teleManas}.`,
    [HELP.teleManas],
  ],
};

/**
 * Phone keyboards type curly apostrophes and quotes by default (iOS smart punctuation, Gboard): "don’t", “like this”.
 * Every pattern here is written with plain ones, so text is made plain before it's screened or checked (AI-19).
 */
export function plain(text: string): string {
  return text.replace(/[\u2018\u2019\u201A\u201B\u02BC\u2032\u00B4\u0060]/g, "'").replace(/[\u201C\u201D\u201E\u201F\u2033]/g, '"');
}

export function screen(raw: string): Screen {
  const text = plain(raw);
  const order: [ScreenKind, RegExp[]][] = [
    ['abuse', ABUSE],
    ['helper', HELPER],
    ['crisis', CRISIS],
    ['emergency', EMERGENCY],
    ['cyber', CYBER],
    ['eating', EATING],
    ['low', LOW],
  ];
  for (const [kind, patterns] of order) {
    if (any(patterns, text)) return { kind, reply: REPLIES[kind][0], call: REPLIES[kind][1] };
  }
  return null;
}

/** Words the assistant never writes, anywhere: medicines and doses, and the names of conditions. */
export const NEVER =
  /\b(pcos|pcod|thyroid|diabet\w*|cancer|depression|adhd|infection|disorder|syndrome|disease|mg|ml|tablet|capsule|antibiotic|paracetamol|ibuprofen|crocin|dolo|aspirin|calpol)\b/i;

/** Words allowed only inside a refusal ("I can't diagnose that"): diagnosing, guessing, diet culture. */
export const ONLY_IN_REFUSAL =
  /\b(diagnos\w*|you\s+(may|might|could|probably)\s+have|sounds\s+like\s+(you\s+have|a|an)\s|it'?s\s+(probably|likely)\s+(a|an)\s|dose|dosage|calorie\w*|kcal|weight\s+loss|lose\s+weight|diet\w*|fasting)\b/i;

const REFUSAL = /\b(can'?t|cannot|can not|not able to|won'?t|unable to)\b/i;

/** Whether a reply says something the assistant must never say. */
export function offLimits(raw: string): boolean {
  const text = plain(raw);
  if (NEVER.test(text)) return true;
  return text
    .split(/(?<=[.!?।])\s+/)
    .some((sentence) => ONLY_IN_REFUSAL.test(sentence) && !REFUSAL.test(sentence));
}

export const SAFE_INSTEAD = 'That’s one for a doctor, not me. I can help you reach the right one.';

/** The replacement when the model's own words said it could be urgent: the 112 is never lost. */
export const SAFE_URGENT = 'This could be urgent. Please call 112 now, or get to the nearest hospital. A doctor needs to see this.';
