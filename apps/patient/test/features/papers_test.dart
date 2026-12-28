// Every PDF the app makes, from its own record (PDF-01..PDF-15): what's on the paper is the record's words, a draft is
// never a paper, and each lays out as a real PDF.
import 'dart:convert';
import 'dart:io';

import 'package:apnedoctors/core/pdf/paper.dart';
import 'package:apnedoctors/core/pdf/paper_pdf.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/pad/rx_pdf.dart';
import 'package:apnedoctors/features/partners/imaging.dart';
import 'package:apnedoctors/features/partners/lab.dart';
import 'package:apnedoctors/features/partners/orders.dart' show rupees;
import 'package:apnedoctors/features/pro/followups.dart';
import 'package:apnedoctors/features/stay/stay.dart';
import 'package:apnedoctors/screens/letter_paper.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/screens/patient/p3_her_live.dart' show herSummaryDoc;
import 'package:apnedoctors/screens/patient/p3_lab_live.dart' show labReportDoc;
import 'package:apnedoctors/screens/patient/p3_meds_live.dart' show twoWeeksDoc;
import 'package:apnedoctors/screens/patient/p3_scan_live.dart' show scanReportDoc;
import 'package:apnedoctors/screens/patient/p3_stay_live.dart' show stayBillDoc, stayMedsDoc, staySummaryDoc;
import 'package:apnedoctors/features/her/her_deep.dart' show Change;
import 'package:flutter_test/flutter_test.dart';

import '../support/book_driver.dart' show bookNow;
import '../support/meds_driver.dart';

void keep(String name, List<int> bytes) {
  final out = Platform.environment['PAPER_OUT'];
  if (out == null || out.isEmpty) return;
  File('$out/$name').writeAsBytesSync(bytes);
}

Future<void> isPdf(PaperDoc d, String name) async {
  final bytes = await paperPdf(d);
  keep(name, bytes);
  expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
}

/// Words a paper must never carry: a judgement of ours about a person or a value.
final _judging = RegExp(
  r'\b(good|bad|poor|great|well done|normal|abnormal|worrying|excellent|failed)\b',
  caseSensitive: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 28, 10, 40);

  group('the prescription (V13, P25)', () {
    const para = RxItem(
      id: 'i1',
      name: 'Paracetamol 500 mg tablet',
      amount: 1,
      unit: 'tablet',
      schedule: 'fixed',
      morning: true,
      night: true,
      food: 'after',
      days: 3,
      purpose: 'for fever',
      missedNote: 'Take it when you remember, not two together',
      noSwap: true,
      checked: true,
    );
    Prescription rx({DateTime? signed}) => Prescription(
      id: 'rx1',
      visitId: 'v1',
      signedAt: signed,
      items: const [para],
      tests: const ['CBC'],
      advice: const ['Drink water'],
      reviewDays: 5,
      comeBackIf: const ['Fever above 103°F for 2 days'],
      note: 'Rest well.',
      allergyKept: const ['Paracetamol 500 mg tablet'],
      patient: RxPatient(
        name: 'Priya Sharma',
        age: 22,
        token: 4,
        day: DateTime.utc(2026, 12, 28),
        allergies: const ['Penicillin'],
      ),
      doctor: const RxDoctor(
        fullName: 'Asha Rao',
        speciality: 'General medicine',
        council: 'Gujarat Medical Council',
        registrationNumber: 'G-24518',
      ),
      place: const RxPlace(name: 'Rao Clinic', address: '12 CG Road', city: 'Ahmedabad', pincode: '380009'),
    );

    test('PDF-05 a prescription not signed is never a paper', () {
      expect(prescriptionDoc(rx(), now: now), isNull);
    });

    test('PDF-01 every line the doctor wrote, and nothing of ours: no dose, no medicine, no advice', () async {
      final d = prescriptionDoc(rx(signed: DateTime.utc(2026, 12, 28, 6, 15)), now: now)!;
      final w = d.words;
      expect(
        w,
        containsAll([
          'Dr Asha Rao',
          'General medicine',
          'Gujarat Medical Council · registration G-24518',
          'Rao Clinic',
          'Priya Sharma',
          'Penicillin',
          para.name,
          para.howToRead,
          'For fever',
          'If a dose is missed: Take it when you remember, not two together',
          'No substitute: give this medicine as written',
          'CBC',
          'Drink water',
          'Fever above 103°F for 2 days',
          '“Rest well.”',
        ]),
      );
      expect(w.join(' '), contains('India time'));
      // one medicine on the paper, the one she wrote
      expect(d.blocks.whereType<PaperMeds>().single.meds.single.name, para.name);
      expect(d.fileName.contains('Priya'), isFalse);
      await isPdf(d, 'prescription.pdf');
    });
  });

  group('a letter (R14, LETTERS)', () {
    DoctorLetter letter({DateTime? signed}) => DoctorLetter(
      id: 'l1',
      kind: LetterKind.referral,
      to: 'Dr Suresh Iyer, Shalby Hospital',
      lines: const [
        (text: 'Seen on 28 Dec 2026 at Rao Clinic.', source: LetterSource.visit),
        (text: 'They said: “pain in my right knee for 3 weeks”.', source: LetterSource.booking),
      ],
      blanks: const {'reason': 'For an orthopaedic opinion on the knee.'},
      needs: const ['reason'],
      signedAt: signed,
      createdAt: now,
      visitId: 'v1',
      visitDay: DateTime.utc(2026, 12, 28),
      token: 4,
      aboutName: 'Kamla Sharma',
      aboutAge: 61,
      doctorName: 'Asha Rao',
      speciality: 'General medicine',
      council: 'Gujarat Medical Council',
      registration: 'G-24518',
      placeName: 'Rao Clinic',
      placeCity: 'Ahmedabad',
    );

    test('PDF-05 LETTERS-03 a draft letter is never a paper', () => expect(letterDoc(letter(), now: now), isNull));

    test('PDF-01 each fact with where it came from, each judgement in her words, her signature', () async {
      final d = letterDoc(letter(signed: DateTime.utc(2026, 12, 28, 9)), now: now)!;
      expect(d.kind, 'Referral');
      expect(
        d.words,
        containsAll([
          'Dr Asha Rao',
          'Dr Suresh Iyer, Shalby Hospital',
          'Kamla Sharma, 61',
          'Seen on 28 Dec 2026 at Rao Clinic.',
          'From the visit’s record',
          'From the booking, in their words',
          'Why I’m referring them',
          'For an orthopaedic opinion on the knee.',
        ]),
      );
      // a reader outside the app never sees "your visit" words
      expect(d.words.any((w) => w.startsWith('Your ')), isFalse);
      await isPdf(d, 'letter.pdf');
    });
  });

  group('a hospital stay (Y8a, Y8b, Y7-bill)', () {
    Future<Stay> stay({bool home = true}) async =>
        (await MemoryStayService.sample(now: now, home: home).mine()).value!.first;

    test('PDF-01 the summary as signed, the medicines as written, the bill line by line', () async {
      final s = await stay();
      final sum = staySummaryDoc(s, now: now);
      if (s.summary != null && s.shares.contains(StayShare.summary)) {
        expect(sum!.words.join(' '), contains(s.summary!.words.split('\n').first.trim()));
        await isPdf(sum, 'summary.pdf');
      } else {
        expect(sum, isNull);
      }
      final meds = stayMedsDoc(s, now: now);
      if (s.medicines case final m? when m.isNotEmpty) {
        for (final x in m) {
          expect(meds!.words, contains(x.line));
        }
        await isPdf(meds!, 'home-meds.pdf');
      }
      final bill = stayBillDoc(s, now: now);
      if (s.bill case final b?) {
        for (final l in b.lines) {
          expect(bill!.words, containsAll([l.name, rupees(l.paise)]));
        }
        expect(bill!.words, contains(rupees(b.leftPaise)));
        expect(bill.stamp == null, b.finalisedAt != null);
        await isPdf(bill, 'bill.pdf');
      }
    });

    test('PDF-15 a running bill says it still changes; nothing not shared becomes a paper', () {
      final s = Stay.from({
        'id': 's1',
        'hospital': 'Sahyog Hospital',
        'name': 'Kamla Sharma',
        'status': 'admitted',
        'admitted_at': '2026-12-26T05:00:00Z',
        'shares': ['where'],
        'bill': {
          'lines': [
            {'name': 'Room, 2 nights', 'paise': 600000},
          ],
          'deposit': 500000,
          'insurer': 0,
        },
      });
      expect(staySummaryDoc(s), isNull);
      expect(stayBillDoc(s, now: now)!.stamp, contains('running bill'));
    });
  });

  group('reports (R17, SCAN-mine)', () {
    test('PDF-01 PDF-12 a lab report: every value released, as printed, and what still waits said', () async {
      final l = LiveLabs.sample(status: LabStatus.signed, noted: true);
      final o = (await l.service.mine()).value!.firstWhere((o) => o.id == l.open);
      final d = labReportDoc(o, now: now)!;
      for (final r in o.results) {
        expect(
          d.words,
          containsAll([
            r.name,
            [r.value, ?r.unit].join(' '),
          ]),
        );
        if (r.range case final x?) expect(d.words, contains(x));
      }
      expect(d.stamp != null, o.waiting > 0);
      await isPdf(d, 'lab.pdf');
    });

    test('PDF-05 a lab report not signed is never a paper', () async {
      final l = LiveLabs.sample(status: LabStatus.testing);
      final o = (await l.service.mine()).value!.firstWhere((o) => o.id == l.open);
      expect(labReportDoc(o, now: now), isNull);
    });

    test('PDF-01 a scan report once released, the radiologist\'s words exactly; before that, nothing', () async {
      final shown = LiveScans.sample(status: ScanStatus.signed, released: true, noted: true);
      final s = (await shown.service.mine()).value!.firstWhere((s) => s.id == shown.open);
      final d = scanReportDoc(s, now: now)!;
      expect(d.words, containsAll([?s.findings, ?s.impression]));
      await isPdf(d, 'scan.pdf');
      final held = LiveScans.sample(status: ScanStatus.signed);
      final h = (await held.service.mine()).value!.firstWhere((s) => s.id == held.open);
      expect(scanReportDoc(h, now: now), isNull);
    });
  });

  group('two weeks of doses (MD15) and her summary (H12-sum)', () {
    test('PDF-01 every moment as marked, the screen\'s own legend, no judging word', () async {
      final svc = FakeMedsService(medicines: [docMed(orsItem, daysAgo: 2)], now: bookNow);
      final v = await svc.view();
      final d = twoWeeksDoc(v, bookNow, who: 'Priya Sharma');
      final grid = d.blocks.whereType<PaperGrid>().single;
      expect(grid.days, hasLength(14));
      expect(grid.rows, isNotEmpty);
      expect(d.words.where(_judging.hasMatch), isEmpty);
      expect(d.words, contains(orsItem.name));
      await isPdf(d, 'two-weeks.pdf');
    });

    test('PDF-06 her summary\'s file says only "for my doctor", never what\'s in it', () async {
      final d = herSummaryDoc(
        (days: {for (final c in Change.values) c: 3}, gaps: const [28, 30], periods: 3),
        span: 'Oct 2026 to Dec 2026',
        period: '3 · 28 and 30 days between starts',
        who: 'Priya Sharma',
        now: now,
      );
      expect(d.fileName, 'ApneDoctors for my doctor 2026-12-28.pdf');
      expect(d.words, contains('Periods logged'));
      expect(d.words.where(_judging.hasMatch), isEmpty);
      await isPdf(d, 'her.pdf');
    });
  });
}
