/// A paper the app makes as a PDF on the phone, from the record: a quote, a prescription, a letter, a summary, a bill,
/// a report. Pure Dart, no drawing: each part of the app turns its own record into a [PaperDoc], word for word, and
/// `paper_pdf.dart` lays it out. Nothing here adds a word to the record; the only words of ours are the footer (when it
/// was made, the page) and the small print each kind of paper already shows on screen.
library;

/// Which pastel the paper's kind wears (Porcelain's kinds and roles), so a quote, a prescription and a report each look
/// like what they are, the same as on screen.
enum PaperTone { visit, report, letter, bill, hospital, lab, pharmacy, her, abroad }

/// One part of the paper's body, in reading order.
sealed class PaperBlock {
  const PaperBlock();
}

/// A section's name, printed small in capitals with a hairline.
class PaperHeading extends PaperBlock {
  const PaperHeading(this.text);
  final String text;
}

/// Words as written. [muted] for a quieter line (a note, a time elsewhere); [strong] for a line that leads.
class PaperText extends PaperBlock {
  const PaperText(this.text, {this.muted = false, this.strong = false});
  final String text;
  final bool muted;
  final bool strong;
}

/// Label and value pairs, two to a row (who it's for, when, where).
class PaperFields extends PaperBlock {
  const PaperFields(this.fields);
  final List<(String, String)> fields;
}

/// One priced line: what, and its amount as written. [note] sits under it; [strong] is a total with a rule above.
class PaperSum extends PaperBlock {
  const PaperSum(this.what, this.amount, {this.note, this.strong = false, this.also});
  final String what;
  final String amount;
  final String? note;
  final bool strong;

  /// The same amount another way ("about $1,450 at your rate"), under the amount.
  final String? also;
}

/// A thin rule across the page.
class PaperRule extends PaperBlock {
  const PaperRule();
}

/// Items in a list, each its own line.
class PaperBullets extends PaperBlock {
  const PaperBullets(this.items);
  final List<String> items;
}

/// A lab's values exactly as printed: the test, the value and unit, the lab's own range and the lab's own mark.
class PaperValues extends PaperBlock {
  const PaperValues(this.rows, {this.headers = const ('Test', 'Result', 'The lab’s range', 'Lab’s mark')});
  final List<PaperValue> rows;
  final (String, String, String, String) headers;
}

class PaperValue {
  const PaperValue(this.name, this.value, {this.range, this.mark});
  final String name;

  /// The value with its unit, as printed ("13.1 g/dL").
  final String value;
  final String? range;
  final String? mark;
}

/// One square of a [PaperGrid]: nothing due, taken, taken late, skipped, or not marked.
enum PaperCell { none, taken, late, skipped, open }

/// Doses by moment and day, drawn as the screen's own dots, with its own legend; no judging word (MD15).
class PaperGrid extends PaperBlock {
  const PaperGrid({required this.days, required this.rows});

  /// Each column's label, oldest first ("14", "15" … with the month under the first).
  final List<String> days;
  final List<(String, List<PaperCell>)> rows;
}

/// A prescription's medicines, numbered, each in the doctor's own fields.
class PaperMeds extends PaperBlock {
  const PaperMeds(this.meds);
  final List<PaperMed> meds;
}

class PaperMed {
  const PaperMed(this.name, {this.how, this.lines = const []});

  /// The name as the doctor wrote it.
  final String name;

  /// How it's taken, in plain words from the doctor's fields ("1 tablet · morning and night · after food · 5 days").
  final String? how;

  /// Anything else the doctor wrote for it (what it's for, a missed dose, a limit), each its own line.
  final List<String> lines;
}

/// Who signed or sent it, and when. [label] says which ("Signed in ApneDoctors", "Sent by the hospital").
class PaperSign {
  const PaperSign({required this.label, required this.name, this.lines = const [], this.at});
  final String label;
  final String name;
  final List<String> lines;

  /// "Mon 28 Dec 2026, 4:10 pm India time", as the record keeps it.
  final String? at;
}

/// A whole paper.
class PaperDoc {
  const PaperDoc({
    required this.kind,
    required this.tone,
    required this.issuer,
    this.issuerLines = const [],
    this.reference,
    this.about = const [],
    required this.blocks,
    this.sign,
    this.stamp,
    this.small = const [],
    required this.madeAt,
    required this.fileName,
    required this.title,
  });

  /// The kind in the pill at the top right ("Quote 2", "Prescription", "Referral letter").
  final String kind;
  final PaperTone tone;

  /// Whose paper it is: the hospital, the doctor, the lab.
  final String issuer;

  /// Under the issuer, as printed (registration, address, accreditation as stated).
  final List<String> issuerLines;

  /// Under the pill ("Version 2, sent Tue 22 Dec 2026").
  final String? reference;

  /// Who it's for and the paper's facts, at the top.
  final List<(String, String)> about;
  final List<PaperBlock> blocks;
  final PaperSign? sign;

  /// A band over the body when the paper isn't the current one ("An older version. A newer one came.").
  final String? stamp;

  /// The small print at the end, as the screen shows it.
  final List<String> small;

  /// When this PDF was made on the phone (UTC); the footer says it in India's time.
  final DateTime madeAt;

  /// The file's name, "ApneDoctors quote 2 Sahyog Hospital 2026-12-28.pdf"; no account, phone or ID in it.
  final String fileName;

  /// The PDF's own title.
  final String title;

  /// Every word on the paper, in order, for tests and for checking that nothing of the record is left out.
  List<String> get words => [
    kind,
    issuer,
    ...issuerLines,
    ?reference,
    for (final (l, v) in about) ...[l, v],
    ?stamp,
    for (final b in blocks)
      ...switch (b) {
        PaperHeading(:final text) => [text],
        PaperText(:final text) => [text],
        PaperFields(:final fields) => [
          for (final (l, v) in fields) ...[l, v],
        ],
        PaperSum(:final what, :final amount, :final note, :final also) => [what, amount, ?note, ?also],
        PaperRule() => const <String>[],
        PaperBullets(:final items) => items,
        PaperValues(:final rows) => [
          for (final r in rows) ...[r.name, r.value, ?r.range, ?r.mark],
        ],
        PaperMeds(:final meds) => [
          for (final m in meds) ...[m.name, ?m.how, ...m.lines],
        ],
        PaperGrid(:final days, :final rows) => [...days, for (final (l, _) in rows) l],
      },
    if (sign case final s?) ...[s.label, s.name, ...s.lines, ?s.at],
    ...small,
  ];
}

/// A file name with only letters, digits, spaces and dashes, so every phone and app keeps it (PDF-06).
String paperFileName(List<String> parts, DateTime madeAt) {
  final day = madeAt.toUtc().add(const Duration(hours: 5, minutes: 30));
  final date = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
  final words = ['ApneDoctors', ...parts, date]
      .map((p) => p.replaceAll(RegExp(r'[^A-Za-z0-9 \-]'), '').replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((p) => p.isNotEmpty);
  final name = words.join(' ');
  return '${name.length > 96 ? name.substring(0, 96).trim() : name}.pdf';
}

/// "Mon 28 Dec 2026" in India's time: a printed paper always carries the year.
String paperDay(DateTime t) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${days[i.weekday - 1]} ${i.day} ${months[i.month - 1]} ${i.year}';
}

/// A doctor's name as printed: "Dr Asha Rao", never "Dr Dr".
String paperDoctor(String name) {
  final n = name.trim();
  if (n.isEmpty) return n;
  return RegExp(r'^Dr\.?\s', caseSensitive: false).hasMatch(n) ? n : 'Dr $n';
}

/// "28 Dec 2026, 4:10 pm" in India's time.
String paperWhen(DateTime t) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  final h = i.hour % 12 == 0 ? 12 : i.hour % 12;
  return '${i.day} ${months[i.month - 1]} ${i.year}, $h:${i.minute.toString().padLeft(2, '0')} ${i.hour < 12 ? 'am' : 'pm'}';
}

/// The footer's one line of ours.
String paperMadeLine(DateTime madeAt) =>
    'Made on the phone from the record on ApneDoctors, ${paperWhen(madeAt)} India time.';
