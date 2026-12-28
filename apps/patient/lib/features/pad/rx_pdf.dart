import 'package:clock/clock.dart';

import '../../core/pdf/paper.dart';
import 'rx.dart';
import 'rx_paper.dart' show RxCopy;

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A signed prescription as a PDF made on the phone: the doctor's letterhead (name, speciality, council and
/// registration, the place), who it's for, each medicine in the doctor's own fields as plain words, tests, advice, when
/// to come back, the note, and the signature with its time. Null for a prescription not signed yet: a draft is never a
/// paper (PDF-05). Nothing is added: no dose, no medicine, no advice of ours.
PaperDoc? prescriptionDoc(Prescription rx, {DateTime? now}) {
  final at = rx.signedAt;
  if (at == null) return null;
  final made = now ?? clock.now();
  final d = rx.doctor, p = rx.patient;
  final reg = [d.council, if (d.registrationNumber case final n?) 'registration $n'].whereType<String>().join(' · ');
  return PaperDoc(
    kind: 'Prescription',
    tone: PaperTone.visit,
    issuer: d.fullName.isEmpty ? 'Your doctor' : paperDoctor(d.fullName),
    issuerLines: [
      ?d.speciality,
      if (reg.isNotEmpty) reg,
      if (rx.place.name.isNotEmpty) rx.place.name,
      if (rx.place.where.isNotEmpty) rx.place.where,
    ],
    reference: 'Signed ${paperDay(at)}',
    about: [
      ('For', p.name.isEmpty ? '—' : p.name),
      if (p.age case final a?) ('Age', '$a'),
      if (p.day case final day?) ('Seen', paperDay(day)),
      if (p.token case final t?) ('Token', '$t'),
      if (p.allergies.isNotEmpty) ('Allergy, as they shared it', p.allergies.join(', ')),
    ],
    blocks: [
      if (rx.items.isNotEmpty) ...[
        const PaperHeading('Medicines'),
        PaperMeds([
          for (final i in rx.items)
            PaperMed(
              i.name,
              how: i.howToRead,
              lines: [
                if (i.purpose case final pu?) _cap(pu),
                if (i.missedNote case final m? when m.trim().isNotEmpty) 'If a dose is missed: ${m.trim()}',
                if (i.noSwap) 'No substitute: give this medicine as written',
                if (rx.allergyKept.contains(i.name)) RxCopy.allergyNoted,
              ],
            ),
        ]),
      ],
      if (rx.tests.isNotEmpty) ...[const PaperHeading('Tests'), PaperBullets(rx.tests)],
      if (rx.advice.isNotEmpty) ...[const PaperHeading('Advice'), PaperBullets(rx.advice)],
      if (rx.reviewDays case final r?) ...[const PaperHeading('See again'), PaperText(RxCopy.seeAgainIn(r))],
      if (rx.comeBackIf.isNotEmpty) ...[
        const PaperHeading('Come back straight away if'),
        PaperBullets(rx.comeBackIf),
        const PaperText('In an emergency, call 108 or 112.', muted: true),
      ],
      if (rx.note case final n? when n.trim().isNotEmpty) ...[
        const PaperHeading('The doctor’s note'),
        PaperText('“${n.trim()}”'),
      ],
    ],
    sign: PaperSign(
      label: 'Signed in ApneDoctors',
      name: d.fullName.isEmpty ? 'Your doctor' : paperDoctor(d.fullName),
      lines: [?d.speciality, if (reg.isNotEmpty) reg],
      at: '${paperWhen(at)} India time',
    ),
    small: [
      RxCopy.dosesOnly(d.fullName.isEmpty ? 'your doctor' : paperDoctor(d.fullName)),
      'Every medicine and dose here is the doctor’s own. ApneDoctors writes none of it.',
    ],
    madeAt: made,
    fileName: paperFileName(['prescription', d.fullName, paperDay(at)], made),
    title: 'Prescription from ${paperDoctor(d.fullName)}',
  );
}
