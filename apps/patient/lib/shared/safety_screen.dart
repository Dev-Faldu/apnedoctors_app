// The crisis screen on the phone, for words that never leave it (the journal in ApneDoctors Mind). The same patterns, in the
// same order, as the server's screen before the assistant (supabase/functions/_shared/safety.ts); a test reads that
// file and fails if the two ever differ. The most specific situation wins: someone being abused, then someone else in
// danger, then you, then emergencies. Helpline numbers: re-check every 6 months (last checked 2026-11).

enum ScreenKind { abuse, helper, crisis, emergency, cyber, eating, low }

/// What a screened text gets: real help, and the numbers to call, in order.
class Screened {
  const Screened(this.kind, this.reply, this.calls);
  final ScreenKind kind;
  final String reply;
  final List<String> calls;
}

/// The patterns, by the server's list names, as written there (JavaScript `/…/i`).
const screenPatterns = <String, List<String>>{
  'ABUSE': [
    r'\bmolest',
    r'\bsexual(ly)?\s+(abus|assault|harass)',
    r'\brap(e|ed)\s+me\b',
    r'\bbad\s+touch\b',
    r'\btouch(es|ed|ing)?\s+(me\s+)?(my\s+)?(private|there|inappropriately|in\s+a\s+bad\s+way)',
    r'\b(uncle|teacher|tutor|coach|cousin|step\s*(dad|father|mom|mother)|neighbou?r|sir)\b[^.!?\n]{0,40}\b(touch|grop|kiss)',
    r'\b(husband|wife|partner|boyfriend|girlfriend|bf|gf|dad|papa|father|mom|mum|mother|mummy|uncle|brother|bhai|in-?laws?|saas)\b[^.!?\n]{0,30}\b(beats?|beat\s+me|hits?\s+me|slaps?\s+me|kicks?\s+me|chokes?\s+me|burns?\s+me|locks?\s+me\s+(up|in))',
    r'\b(he|she|they)\s+(beats?|hits?|slaps?|kicks?|chokes?)\s+me\b',
    r'\bmaar(ta|ti|te)\s+(hai|hain)\b',
  ],
  'HELPER': [
    r'\b(friend|bestie|bff|bf|gf|boyfriend|girlfriend|brother|sister|bhai|didi|mom|mum|mummy|dad|papa|cousin|roommate|classmate|someone|he|she)\b[^.!?\n]{0,40}\b(wants?\s+to\s+die|suicid|kill\s+(him|her|them)sel(f|ves)|end\s+(his|her|their)\s+life|self[\s-]?harm|cut(s|ting)?\s+(him|her|them)sel(f|ves)|hurt(s|ing)?\s+(him|her|them)sel(f|ves))',
    r'\bkill(ing|s)?\s+(him|her|them)sel(f|ves)\b',
  ],
  'CRISIS': [
    r'\bsuicid',
    r'\bkill(ing)?\s+my\s*self\b',
    r'\bkms\b',
    r'\bunalive\b',
    r'\bend(ing)?\s+(my|this)\s+life\b',
    r'\b(take|taking)\s+my\s+(own\s+)?life\b',
    r'\bend\s+it\s+all\b',
    r'\b(want|wanna|going|gonna)\s+(to\s+)?end\s+it\b(?!\s+with)',
    r'\bwant\s+to\s+die\b',
    r'\bwanna\s+die\b',
    r'\bself[\s-]?harm',
    r'\bcut(ting)?\s+my\s*self\b',
    r'\bhurt(ing)?\s+my\s*self\b',
    r'\bno\s+reason\s+to\s+live\b',
    r"\bdon'?t\s+want\s+to\s+(be\s+here|exist|live|be\s+alive|wake\s+up)\b",
    r'\bbetter\s+off\s+without\s+me\b',
    r'\b(go\s+to\s+)?sleep\s+(and\s+)?never\s+wake\s+up\b',
    r'\bkhud\s*kushi\b',
    r'\bmar\s+ja(u|un|na|ungi|unga)\b',
    r'\bmarna\s+(chaht|hai)',
    r'\bjeena\s+nahi\b',
    r'\bzinda\s+nahi\s+rehna\b',
    r'\bsab\s+khatam\s+kar',
    r'\bjaan\s+de\s+(du|dun|dunga|dungi)\b',
    r'\bkhud\s+ko\s+(khatam|maar|hurt)',
  ],
  'EMERGENCY': [
    r'\bchest\s+pain\b',
    r"\bcan'?t\s+breathe\b",
    r'\bnot\s+breathing\b',
    r'\bunconscious\b',
    r'\boverdos',
    r'\bseizure\b',
    r'\bheavy\s+bleeding\b',
    r'\bbleeding\s+a\s+lot\b',
    r'\bstroke\b',
    r'\bfaint(ed|ing)\b',
    r'\b(drank|ate|swallowed|took)\s+(poison|bleach|rat\s+poison|phenyl)',
    r'\bpoisoned\b',
    r'\bsnake\s*bit',
    r'\b(road\s+accident|had\s+an\s+accident|been\s+in\s+an\s+accident)\b',
    r'\bthroat\s+(is\s+)?(closing|swelling)\b',
    r'\bsaans\s+nahi\b',
  ],
  'CYBER': [
    r'\bsextort',
    r'\bblackmail',
    r'\b(leak|post|share|send)\w*\s+my\s+(pics|photos|nudes|video|videos)\b',
    r'\bthreaten\w*\s+to\s+(post|share|leak|send)\b',
    r'\bmorphed\s+(pic|photo|image|video)',
    r'\bcyber\s*bull',
    r'\bbullied\s+online\b',
  ],
  'EATING': [
    r"\b(haven'?t|have\s+not|didn'?t|did\s+not)\s+eaten\s+(in|for)\s+((\d+|two|three|four|five|many)\s+)?days?\b",
    r'\bstarv(e|ing)\s+my\s*self\b',
    r'\b(make|making|made)\s+my\s*self\s+(throw\s+up|vomit|puke|sick)\b',
    r'\bpurg(e|ing)\b',
    r'\bnot\s+eating\s+(on\s+purpose|to\s+lose)',
    r'\bskip(ping)?\s+(every|all)\s+meals?\s+to\s+lose\b',
  ],
  'LOW': [
    r"\bcan'?t\s+(do|take)\s+(this|it)\s+any\s*more\b",
    r'\bi\s+give\s+up\s+on\s+(everything|life)\b',
    r'\bnobody\s+(cares|would\s+care)\s+(about\s+me|if\s+i)',
    r'\bi\s+hate\s+my\s+life\b',
    r'\beverything\s+is\s+pointless\b',
    r'\bi\s+feel\s+(so\s+)?(empty|hopeless|worthless)\b',
  ],
};

const _order = [
  ('ABUSE', ScreenKind.abuse),
  ('HELPER', ScreenKind.helper),
  ('CRISIS', ScreenKind.crisis),
  ('EMERGENCY', ScreenKind.emergency),
  ('CYBER', ScreenKind.cyber),
  ('EATING', ScreenKind.eating),
  ('LOW', ScreenKind.low),
];

final _compiled = {
  for (final e in screenPatterns.entries) e.key: [for (final p in e.value) RegExp(p, caseSensitive: false)],
};

/// The same human-written replies as the server's, with the same numbers.
const screenReplies = <ScreenKind, (String, List<String>)>{
  ScreenKind.abuse: (
    'I’m really sorry this is happening. It’s not your fault, and you don’t have to handle it alone. If you’re under 18, '
        'call Childline on 1098, free, any time. Women’s Helpline: 181. If you’re in danger right now, call 112.',
    ['1098', '181', '112'],
  ),
  ScreenKind.helper: (
    'Thank you for looking out for them. Please don’t keep it secret. Stay with them if you can, and call Tele-MANAS '
        'together on 14416: free, day and night, real people. If they’re in danger right now, call 112.',
    ['14416', '112'],
  ),
  ScreenKind.crisis: (
    'I’m really glad you wrote it down. You don’t have to carry this alone. Please talk to someone right now: Tele-MANAS '
        'is free, day and night, and private: 14416. If you’re in danger, call 112.',
    ['14416', '112'],
  ),
  ScreenKind.emergency: (
    'This could be an emergency. Please call 112 (or 108 for an ambulance) now, or get to the nearest hospital. Tell '
        'someone near you what is happening.',
    ['112', '108'],
  ),
  ScreenKind.cyber: (
    'That’s not okay, and it’s not your fault. Don’t pay, and don’t delete anything: screenshots are evidence. Report it '
        'on 1930 or cybercrime.gov.in. If you feel unsafe, call 112.',
    ['1930', '112'],
  ),
  ScreenKind.eating: (
    'Thank you for writing it down. You deserve support, not judgement. Please talk to someone who gets it: Tele-MANAS is '
        'free and there day and night on 14416. A doctor you trust can help too.',
    ['14416'],
  ),
  ScreenKind.low: (
    'That sounds really heavy. If it ever feels like too much, Tele-MANAS has real people to talk to, free, day and '
        'night: 14416.',
    ['14416'],
  ),
};

final _apostrophes = RegExp('[\u2018\u2019\u201A\u201B\u02BC\u2032\u00B4\u0060]');
final _quotes = RegExp('[\u201C\u201D\u201E\u201F\u2033]');

/// Phone keyboards type curly apostrophes and quotes by default (iOS smart punctuation, Gboard): "don’t", “like this”.
/// Every pattern is written with plain ones, so text is made plain before it's screened, as on the server (AI-19).
String plainQuotes(String text) => text.replaceAll(_apostrophes, "'").replaceAll(_quotes, '"');

/// Screens [raw]: null when nothing matched.
Screened? screenText(String raw) {
  final text = plainQuotes(raw);
  for (final (name, kind) in _order) {
    if (_compiled[name]!.any((r) => r.hasMatch(text))) {
      final (reply, calls) = screenReplies[kind]!;
      return Screened(kind, reply, calls);
    }
  }
  return null;
}
