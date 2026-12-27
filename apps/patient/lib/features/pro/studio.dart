// Studio's checks (deep 13: P7, P8b, P8c, P9c; deep 10). Rules on the phone, no model: an answer a verified doctor
// writes for Discover is checked as she writes for a patient's details (the network's NET-03 check), promotion of
// herself, a clinic or a brand (NMC's ethics rules), a dose for a person, and a promise of a cure. A live question
// that's about the asker's own body is hidden from the stream and its asker is told to book a visit. Questions come
// grouped by the topic each asker picked; a crisis question is flagged first and its asker gets the numbers at once.
//
// These are checks, never a verdict on medicine: they look for words, and the doctor decides what to change. Anything
// she keeps after a flag is kept with her reason, for the trust team to read.

import '../network/network.dart' show looksLikePatient;

/// What one check looks for.
enum StudioRule {
  patient('No patient’s details', 'A name, number or date that could point to a patient.'),
  promotion('No promotion', 'Your clinic, a brand, an offer, or how to reach you.'),
  dose('No dose for a person', 'Doses are for a visit: “Your doctor will tell you your dose.”'),
  cure('No promise of a cure', 'Words like “cures”, “guaranteed”, “100%” or “never comes back”.');

  const StudioRule(this.label, this.line);
  final String label;
  final String line;
}

/// One flag: the rule and the words that set it off, as typed.
final class StudioFlag {
  const StudioFlag(this.rule, this.words);
  final StudioRule rule;
  final String words;
}

final _promotion = RegExp(
  r"\b(my|our) (clinic|hospital|centre|center|practice|pharmacy|lab|product|app|channel|page)\b|"
  r'\b(visit|book|call|message|whatsapp|dm|follow|subscribe to) (me|us)\b|'
  r'\b(best|top|no\.? ?1|number one|leading) (doctor|clinic|hospital|specialist)\b|'
  r'\b(discount|coupon|promo|offer|% off|free consultation|link in bio)\b|'
  r'https?://|www\.|\.(com|in|org|net)\b',
  caseSensitive: false,
);

final _dose = RegExp(
  r'\b\d+(\.\d+)?\s?(mg|mcg|µg|g|ml|iu|units?|tablets?|tabs?|capsules?|caps?|drops?|puffs?|sachets?|spoons?|tsp)\b|'
  r'\b[0-2]\s?-\s?[0-2]\s?-\s?[0-2]\b|'
  r'\b(once|twice|thrice|three times|four times) (a|per|every) (day|daily|night)\b',
  caseSensitive: false,
);

final _cure = RegExp(
  r'\b(cures?|cured|guarantee[ds]?|100 ?%|permanent(ly)? (cure|fix|relief)|miracle|never comes? back|'
  r'completely (gone|removed|reversed)|reverses?|no side effects)\b',
  caseSensitive: false,
);

String _quote(Match m) => m.group(0)!.trim();

/// Checks an answer or a line of captions. Returns every flag, in the rules' order, each with its words.
List<StudioFlag> studioCheck(String text, {DateTime? now}) {
  final flags = <StudioFlag>[];
  final kind = looksLikePatient(text, now: now);
  if (kind != null) {
    flags.add(
      StudioFlag(StudioRule.patient, switch (kind) {
        'phone' => 'a phone number',
        'aadhaar' => 'an Aadhaar number',
        'abha' => 'an ABHA number',
        'email' => 'an email',
        _ => 'a date of birth',
      }),
    );
  }
  final p = _promotion.firstMatch(text);
  if (p != null) flags.add(StudioFlag(StudioRule.promotion, _quote(p)));
  final d = _dose.firstMatch(text);
  if (d != null) flags.add(StudioFlag(StudioRule.dose, _quote(d)));
  final c = _cure.firstMatch(text);
  if (c != null) flags.add(StudioFlag(StudioRule.cure, _quote(c)));
  return flags;
}

/// P8c: the first line of captions that a check flags, and why. Exactly one line, never a list.
({int index, StudioFlag flag})? oneLineToLook(List<String> lines, {DateTime? now}) {
  for (var i = 0; i < lines.length; i++) {
    final flags = studioCheck(lines[i], now: now);
    if (flags.isNotEmpty) return (index: i, flag: flags.first);
  }
  return null;
}

final _mine = RegExp(
  r"\b(i|i'm|i’m|im|i've|i’ve|ive|me|my|mine|myself|my (son|daughter|mother|mom|mum|father|dad|husband|wife|baby|child))\b",
  caseSensitive: false,
);
final _body = RegExp(
  r'\b(pain|fever|bleed\w*|period\w*|pregnan\w*|lump|rash|cough\w*|vomit\w*|dizz\w*|report|test|medicine|tablet|'
  r'dose|sugar|bp|pressure|should i|can i take|is it normal|what do i)\b',
  caseSensitive: false,
);

/// P9c: a live question about the asker's own body or someone they care for is personal: hidden from the stream, its
/// asker sent "Book a visit". A general question ("What causes migraines?") stays.
bool isPersonal(String question) => _mine.hasMatch(question) && _body.hasMatch(question);

/// A question for Studio: anonymous, with the topic its asker picked.
final class StudioQuestion {
  const StudioQuestion({
    required this.id,
    required this.topic,
    required this.text,
    required this.at,
    this.age,
    this.her = false,
    this.crisis = false,
    this.share = false,
  });
  final String id;
  final String topic;
  final String text;
  final DateTime at;

  /// The asker's age band, when they gave it ("16–17"), never more.
  final String? age;

  /// Asked from her space: only a woman doctor answers, and the answer stays in her space.
  final bool her;

  /// Its words needed help now: its asker was shown 14416 and 112, and it isn't answered here.
  final bool crisis;

  /// Its asker lets others read the answer on Discover, never by name.
  final bool share;
}

/// A topic and its questions, oldest first.
final class StudioTopic {
  const StudioTopic(this.topic, this.questions);
  final String topic;
  final List<StudioQuestion> questions;
}

/// P6 / P9c: questions grouped by the topic each asker picked, the biggest group first, oldest first inside each.
List<StudioTopic> byTopic(Iterable<StudioQuestion> questions) {
  final groups = <String, List<StudioQuestion>>{};
  for (final q in questions) {
    (groups[q.topic] ??= []).add(q);
  }
  final out = [
    for (final e in groups.entries) StudioTopic(e.key, [...e.value]..sort((a, b) => a.at.compareTo(b.at))),
  ];
  out.sort((a, b) {
    final n = b.questions.length.compareTo(a.questions.length);
    return n != 0 ? n : a.questions.first.at.compareTo(b.questions.first.at);
  });
  return out;
}
