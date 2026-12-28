// A letter or certificate as paper (LETTERS on the doctor's side, R14 on the patient's): its kind, her letterhead (name,
// speciality, council and registration, the clinic), who it's for and about, each fact with where it came from, and
// each judgement in her words, or a dashed blank for her to write. The same object on both sides, so what she signs is
// what they read.

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../core/pdf/paper.dart';

import '../features/pro/followups.dart';
import 'kit.dart';
import 'pro/pro_kit.dart' show DashedBox;

class LetterPaper extends StatelessWidget {
  const LetterPaper({super.key, required this.letter, this.doctor = true, this.onFill, this.footer});

  final DoctorLetter letter;

  /// Whose side it's read on: the sources say "Your visit" to her and "The visit" to them.
  final bool doctor;

  /// Opens the sheet for one blank (her side, before signing); null shows the blanks as they are.
  final void Function(String key)? onFill;

  /// What goes under the letter: her sign button, or the patient's share.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final l = letter;
    final source = RolePalette(fill: c.stack1, deep: c.ink, print: c.ink);
    final head = [l.doctorName.startsWith('Dr') ? l.doctorName : 'Dr ${l.doctorName}', ?l.speciality].join(' · ');
    final more = [
      [?l.council, ?l.registration].join(' '),
      [l.placeName, ?l.placeCity].join(', '),
    ].where((s) => s.trim().isNotEmpty).join(' · ');
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: KindPill(
              label: LetterCopy.kind(l.kind),
              palette: doctor ? p.palette : PorcelainKind.report.palette(c),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.hairlineStrong)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Txt.label(head, bold: true), if (more.isNotEmpty) Txt.caption(more)],
            ),
          ),
          const SizedBox(height: 10),
          Txt.label(l.to, muted: true),
          Txt.sub('About ${l.about}', bold: true),
          for (final line in l.lines) ...[
            const SizedBox(height: 12),
            Text(line.text, style: PorcelainText.body.copyWith(color: c.ink)),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: KindPill(
                label: LetterCopy.source(line.source, doctor: doctor),
                palette: source,
              ),
            ),
          ],
          for (final key in l.needs) ...[
            const SizedBox(height: 12),
            if (l.blanks[key] case final words?)
              Pressable(
                onTap: onFill == null || l.signed ? null : () => onFill!(key),
                semanticLabel: '${LetterCopy.blank(key)}: $words',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.label('${LetterCopy.blank(key)}:', bold: true),
                    const SizedBox(height: 2),
                    Text(words, style: PorcelainText.body.copyWith(color: c.ink)),
                  ],
                ),
              )
            else
              Pressable(
                onTap: onFill == null ? null : () => onFill!(key),
                semanticLabel: '${LetterCopy.blank(key)}. ${LettersBlankWords.fill}',
                child: DashedBox(
                  radius: PorcelainRadius.chip,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.label('${LetterCopy.blank(key)}:', bold: true),
                        const SizedBox(height: 2),
                        const Txt.label(LettersBlankWords.fill, muted: true),
                        const SizedBox(height: 6),
                        KindPill(label: LettersBlankWords.forYou, palette: PorcelainKind.later.palette(c)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          if (footer case final f?) ...[const SizedBox(height: 16), f],
        ],
      ),
    );
  }
}

abstract final class LettersBlankWords {
  static const fill = 'Fill in';
  static const forYou = 'For you to write';
}

/// The letter as plain text, for the phone's share sheet: exactly what was signed.
String letterText(DoctorLetter l) {
  final b = StringBuffer()
    ..writeln(LetterCopy.kind(l.kind))
    ..writeln(['Dr ${l.doctorName.replaceFirst(RegExp(r'^Dr\.? '), '')}', ?l.speciality].join(', '))
    ..writeln([?l.council, ?l.registration].join(' '))
    ..writeln([l.placeName, ?l.placeCity].join(', '))
    ..writeln()
    ..writeln(l.to)
    ..writeln('About ${l.about}')
    ..writeln();
  for (final line in l.lines) {
    b.writeln(line.text);
  }
  for (final k in l.needs) {
    if (l.blanks[k] case final w?) b.writeln('${LetterCopy.blank(k)}: $w');
  }
  if (l.signedAt case final s?) {
    b
      ..writeln()
      ..writeln('Signed ${s.day}/${s.month}/${s.year}, through ApneDoctors.');
  }
  return b.toString().trimRight();
}

/// A signed letter as a PDF made on the phone: her letterhead, who it's to and about, each fact with where it came
/// from, each judgement in her words, and her signature with its time. Null until it's signed: a draft is never a
/// paper (PDF-05, LETTERS-03).
PaperDoc? letterDoc(DoctorLetter l, {DateTime? now}) {
  final at = l.signedAt;
  if (at == null) return null;
  final made = now ?? clock.now();
  final name = paperDoctor(l.doctorName);
  final reg = [?l.council, if (l.registration case final r?) 'registration $r'].join(' · ');
  return PaperDoc(
    kind: LetterCopy.kind(l.kind),
    tone: PaperTone.letter,
    issuer: name,
    issuerLines: [
      ?l.speciality,
      if (reg.isNotEmpty) reg,
      [l.placeName, ?l.placeCity].where((s) => s.trim().isNotEmpty).join(', '),
    ].where((s) => s.trim().isNotEmpty).toList(),
    reference: 'Signed ${paperDay(at)}',
    about: [
      ('To', l.to),
      ('About', l.about),
      ('Seen', paperDay(l.visitDay)),
      if (l.token case final t?) ('Token', '$t'),
    ],
    blocks: [
      if (l.lines.isNotEmpty) ...[
        const PaperHeading('From the record'),
        for (final line in l.lines) ...[
          PaperText(line.text),
          PaperText(switch (line.source) {
            LetterSource.visit => 'From the visit’s record',
            LetterSource.booking => 'From the booking, in their words',
            LetterSource.prescription => 'From the signed prescription',
          }, muted: true),
        ],
      ],
      for (final k in l.needs)
        if (l.blanks[k] case final w?) ...[PaperHeading(LetterCopy.blank(k)), PaperText(w)],
    ],
    sign: PaperSign(
      label: 'Signed in ApneDoctors',
      name: name,
      lines: [?l.speciality, if (reg.isNotEmpty) reg],
      at: '${paperWhen(at)} India time',
    ),
    small: const ['Every judgement here is the doctor’s own words. ApneDoctors wrote none of it.'],
    madeAt: made,
    fileName: paperFileName([LetterCopy.kind(l.kind), name], made),
    title: '${LetterCopy.kind(l.kind)} from $name',
  );
}
