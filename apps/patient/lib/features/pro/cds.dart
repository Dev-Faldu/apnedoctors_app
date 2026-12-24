// CDS1, ask the evidence (deep 20 section 4): for verified doctors only, never shown to a patient. Until a private AI
// endpoint, a licensed and sourced reference set, a lawyer and a doctors' panel are in place, no answer exists; these
// are the rules every answer will meet first, so they're tested before the first one:
//   CDS-01 a non-doctor account is refused at the server (the screen opens only in Pro for an approved doctor);
//   CDS-02 an answer without a source for every line is not shown at all;
//   CDS-03 nothing in an answer goes into a prescription: there is no copy, and a dose in a line is marked so the
//          doctor types her own;
//   CDS-04 crisis words in the doctor's question get the safety lines first, before anything else.
import 'package:flutter/foundation.dart';

import '../../shared/safety_screen.dart';

/// One thing to consider, with where it comes from.
@immutable
class CdsLine {
  const CdsLine(this.consider, {this.source, this.section});

  /// Said as something to consider, never as what is.
  final String consider;

  /// The guideline or reference, and its section.
  final String? source;
  final String? section;

  bool get sourced => (source ?? '').trim().isNotEmpty && (section ?? '').trim().isNotEmpty;

  /// A dose written in the line (CDS-03): shown as marked, never copied.
  bool get hasDose => cdsDose.hasMatch(consider);
}

/// A number with a dose unit: 500 mg, 5 ml, 2 tablets, 10 units, 1 g/kg.
final cdsDose = RegExp(
  r'\b\d+(\.\d+)?\s*(mg|mcg|µg|g|ml|mL|iu|IU|units?|tablets?|tabs?|capsules?|caps?|drops?|puffs?)\b',
  caseSensitive: false,
);

/// What the screen shows for an answer.
sealed class CdsShown {
  const CdsShown();
}

/// Crisis words in her question: the safety lines, first (CDS-04).
class CdsSafety extends CdsShown {
  const CdsSafety(this.screened);
  final Screened screened;
}

/// Lines to consider, each with its source (CDS-02).
class CdsLines extends CdsShown {
  const CdsLines(this.lines);
  final List<CdsLine> lines;
}

/// Not shown: a line came without its source, or there was nothing.
class CdsWithheld extends CdsShown {
  const CdsWithheld();
}

/// What an answer may show, for her question.
CdsShown cdsShow(String question, List<CdsLine> answer) {
  final screened = screenText(question);
  if (screened != null) return CdsSafety(screened);
  if (answer.isEmpty || answer.any((l) => !l.sourced || l.consider.trim().isEmpty)) return const CdsWithheld();
  return CdsLines(List.unmodifiable(answer));
}
