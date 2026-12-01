// Your records (wave G, part 1; docs/product/specs/records.md: RC): one thread, search the way you remember it, a
// paper read back in your own typing with its photos, a report as the lab wrote it, vaccines as set with their
// reminders, readings with no verdicts, and your health ID.
import 'package:flutter/widgets.dart' show EditableText, Widget;
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/records/records.dart';
import 'package:apnedoctors/features/records/records_screens.dart';
import 'package:apnedoctors/features/reminders/reminders.dart';

import '../support/book_driver.dart';
import '../support/fonts.dart';
import '../support/her_driver.dart' show herDay;
import '../support/records_driver.dart';

Visit _seen(DateTime at, {String plan = 'signed'}) {
  final b = FakeBookService();
  return Visit(
    id: 'v1',
    token: 4,
    startsAt: at,
    endsAt: at.add(const Duration(minutes: 15)),
    forSelf: true,
    visitorName: 'Priya Sharma',
    feeRupees: 500,
    status: VisitStatus.done,
    doctor: const VisitDoctor(id: 'doc-asha', fullName: 'Asha Rao'),
    place: b.doctors.first.place,
    plan: plan,
  );
}

Widget _records(void Function(String) went) => RecordsScreen(
  onPaper: (p) async => went('paper ${p.id}'),
  onVisit: (v) => went('visit ${v.id}'),
  onAdd: () async => went('add'),
  onVaccines: () async => went('vaccines'),
  onReadings: () => went('readings'),
  onHealthId: () => went('health id'),
);

void main() {
  setUpAll(loadAppFonts);

  // ---- RC-03 search the way you remember it -------------------------------------------------------------------
  group('RC-03 search', () {
    test('“that BP report from summer” is April to June, and BP, looked for inside every paper', () {
      final u = understand('that BP report from summer');
      expect(u.months, {4, 5, 6});
      expect(u.words, ['bp']);
      expect(
        RecordsCopy.understood(u),
        'We looked for “summer” as April to June, “bp” inside every paper, not just its name.',
      );
      final found = search(thread(RecordsView(today: herDay, records: samplePapers()), const []), u);
      expect([for (final i in found) i.paper!.id], ['p1']);
    });
    test('a month by name, a kind, a doctor', () {
      expect(understand('nov visits').months, {11});
      expect(understand('nov visits').kind, ThreadKind.visit);
      final t = thread(RecordsView(today: herDay, records: samplePapers()), const []);
      expect([for (final i in search(t, understand('Dr Joshi'))) i.paper!.id], ['p2']);
      expect(search(t, understand('ultrasound')), isEmpty);
    });
  });

  test('RC-01 one thread: visits that happened, papers, vaccines given; newest first', () {
    final t = thread(
      RecordsView(
        today: herDay,
        records: samplePapers(),
        vaccines: [
          Vaccine(id: 'x1', name: 'HPV', dose: 1, of: 3, givenOn: DateTime.utc(2026, 11, 4)),
          Vaccine(id: 'x2', name: 'HPV', dose: 2, of: 3, dueOn: DateTime.utc(2027, 1, 4)),
        ],
      ),
      [_seen(DateTime.utc(2026, 11, 24, 6)), _seen(DateTime.utc(2026, 11, 25, 6)).copyAsBooked()],
    );
    expect([for (final i in t) i.title], ['Visit with Dr Asha Rao', 'Prescription', 'HPV', 'Blood test · CBC']);
    expect(t.first.sub, contains('Prescription'));
  });

  test('RC-04 a value’s place in the lab’s printed range, only for the bar', () {
    expect(const RecordValue(name: 'Hb', value: '11.8', range: '12–15').place, lessThan(0));
    expect(const RecordValue(name: 'Plt', value: '2,10,000', range: '1,50,000 - 4,50,000').place, closeTo(.2, .001));
    expect(const RecordValue(name: 'BP', value: '128/84').place, isNull);
  });

  // ---- RC-01 the screen ---------------------------------------------------------------------------------------
  testWidgets('RC-01 your records: the thread by month, search, kinds, and each item opens', (tester) async {
    final r = await pumpRecords(
      tester,
      _records,
      records: FakeRecordsService(records: samplePapers()),
      book: FakeBookService(visits: [_seen(DateTime.utc(2026, 11, 24, 6))]),
    );
    expect(find.text('NOVEMBER 2026'), findsOneWidget);
    expect(find.text('JUNE 2026'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'bp from summer');
    await tester.pump();
    expect(find.text('Blood test · CBC'), findsOneWidget);
    expect(find.text('Prescription'), findsNothing);
    await tester.enterText(find.byType(EditableText), '');
    await tester.pump();
    await recTap(tester, find.text('Visits'));
    expect(find.text('Blood test · CBC'), findsNothing);
    await recTap(tester, find.text('Visit with Dr Asha Rao'));
    await recTap(tester, find.text('All'));
    await recTap(tester, find.text('Blood test · CBC'));
    expect(r.went, ['visit v1', 'paper p1']);
    expect(r.records.calls.where((c) => c.startsWith('view')).length, 2, reason: 'read again on the way back');
  });

  // ---- RC-04 add a paper ----------------------------------------------------------------------------------------
  testWidgets('RC-04 a paper as printed: its name, a photo, a value with the lab’s mark; saved with its photo', (
    tester,
  ) async {
    final r = await pumpRecords(tester, (w) => AddPaperScreen(onSaved: () => w('saved')));
    await recTap(tester, find.text(RecordsCopy.save));
    expect(find.text(RecordsCopy.needName), findsOneWidget);
    expect(r.records.calls, isEmpty);
    await tester.enterText(find.byType(EditableText).first, 'Blood test');
    await recTap(tester, find.text(RecordsCopy.addPhoto));
    expect(find.text('photo.jpg'), findsOneWidget);
    await recTap(tester, find.text(RecordsCopy.addValue));
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(3), 'Haemoglobin');
    await tester.enterText(fields.at(4), '11.8');
    await recTap(tester, find.text('Lab marked low'));
    await recTap(tester, find.text(RecordsCopy.save));
    expect(r.records.calls, ['upload 1 photo.jpg', 'save report Blood test 1 1']);
    expect(r.records.records.single.values.single.flag, 'low');
    expect(r.went, ['saved']);
  });

  testWidgets('RC-04 a photo that fails to upload saves nothing and says what to do', (tester) async {
    final r = await pumpRecords(tester, (w) => AddPaperScreen(onSaved: () => w('saved')));
    r.records.refuse = 'failed';
    await tester.enterText(find.byType(EditableText).first, 'X-ray chest');
    await recTap(tester, find.text(RecordsCopy.addFile));
    await recTap(tester, find.text(RecordsCopy.save));
    expect(find.text(RecordsCopy.notSaved), findsOneWidget);
    expect(r.records.records, isEmpty);
    expect(r.went, isEmpty);
  });

  // ---- the paper ------------------------------------------------------------------------------------------------
  testWidgets('RC-04 a report as the lab wrote it: its values, the lab’s range and marks, never our words', (
    tester,
  ) async {
    final r = await pumpRecords(
      tester,
      (w) => PaperScreen(paper: samplePapers().first, onAsk: () => w('ask'), onDeleted: () => w('deleted')),
      records: FakeRecordsService(records: samplePapers()),
    );
    expect(find.text(RecordsCopy.labMarked('low')), findsOneWidget);
    expect(find.text(RecordsCopy.withinRange), findsOneWidget);
    expect(find.text(RecordsCopy.flagsAreTheLabs), findsOneWidget);
    await recTap(tester, find.text('${RecordsCopy.openPhoto} 1'));
    expect(r.opened.single.toString(), startsWith('https://example.test/me/p1-1.jpg'));
    await recTap(tester, find.text(RecordsCopy.delete));
    await recTap(tester, find.text(RecordsCopy.deleteYes));
    expect(r.records.calls, contains('delete p1'));
    expect(r.went, ['deleted']);
  });

  // ---- RC-05 vaccines -------------------------------------------------------------------------------------------
  testWidgets('RC-05 due as set, with Book; done with when; add one that’s due', (tester) async {
    final r = await pumpRecords(
      tester,
      (w) => VaccinesScreen(onBook: () => w('book')),
      records: FakeRecordsService(
        vaccines: [
          Vaccine(id: 'x1', name: 'HPV', dose: 1, of: 3, givenOn: DateTime.utc(2026, 11, 4), place: 'Dr Shah'),
          Vaccine(id: 'x2', name: 'HPV', dose: 2, of: 3, dueOn: DateTime.utc(2027, 1, 4)),
        ],
      ),
    );
    expect(find.textContaining(RecordsCopy.dueOn(DateTime.utc(2027, 1, 4))), findsOneWidget);
    expect(find.textContaining(RecordsCopy.givenOn(DateTime.utc(2026, 11, 4))), findsOneWidget);
    await recTap(tester, find.text(RecordsCopy.book));
    expect(r.went, ['book']);
    await recTap(tester, find.text(RecordsCopy.addVaccine));
    await tester.enterText(find.byType(EditableText).first, 'Td');
    await recTap(tester, find.text(RecordsCopy.isDue));
    await recTap(tester, find.text('Dose 1 of 1'));
    await recTap(tester, find.text(RecordsCopy.save));
    expect(r.records.calls, contains('vaccine Td 1/1 due'));
  });

  test('RC-05 reminders a week before and on the day, at 9:30 am; never the vaccine’s name', () {
    final now = DateTime.utc(2026, 12, 1, 4);
    final p = planReminders(
      vaccines: [
        Vaccine(id: 'x2', name: 'HPV', dose: 2, of: 3, dueOn: DateTime.utc(2026, 12, 20)),
        Vaccine(id: 'x1', name: 'Flu', givenOn: DateTime.utc(2026, 11, 1)),
      ],
      now: now,
    );
    expect(
      [for (final r in p.set) (BookCopy.date(r.at), BookCopy.time(r.at), r.body)],
      [('Sun 13 Dec', '9:30 am', ReminderCopy.vaccineWeekBody), ('Sun 20 Dec', '9:30 am', ReminderCopy.vaccineDayBody)],
    );
    expect(p.set.every((r) => !'${r.title} ${r.body}'.contains('HPV')), isTrue);
  });

  // ---- RC-06 readings -------------------------------------------------------------------------------------------
  testWidgets('RC-06 a reading as measured, a step at a time; sugar says when; nothing judges it', (tester) async {
    final r = await pumpRecords(
      tester,
      (w) => const ReadingsScreen(),
      records: FakeRecordsService(
        readings: [Reading(id: 'r1', kind: ReadingKind.bp, a: 118, b: 76, at: DateTime.utc(2026, 11, 24, 6))],
      ),
    );
    expect(find.bySemanticsLabel(RegExp(r'^Blood pressure, 1 readings\. Latest 118/76 mmHg\.')), findsOneWidget);
    await recTap(tester, find.text(RecordsCopy.addReading));
    await recTap(tester, find.text('+').first);
    await recTap(tester, find.text(RecordsCopy.save));
    expect(r.records.calls, contains('reading bp 121 80 -'));
    await recTap(tester, find.text('Sugar'));
    await recTap(tester, find.text(RecordsCopy.addReading));
    await recTap(tester, find.text('After food'));
    await recTap(tester, find.text(RecordsCopy.save));
    expect(r.records.calls, contains('reading sugar 100 - after_food'));
  });

  // ---- RC-09 health ID ----------------------------------------------------------------------------------------
  testWidgets('RC-09 your health ID from your card; ABHA said honestly', (tester) async {
    final card = EmergencyCard(blood: BloodGroup.bPos, allergies: const ['Penicillin']).encode();
    await pumpRecords(tester, (w) => HealthIdScreen(onCard: () => w('card')), card: card);
    expect(find.text('B+'), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    expect(find.text(RecordsCopy.abhaLine), findsOneWidget);
  });

  testWidgets('RC-09 can’t load: says so, Try again', (tester) async {
    final s = FakeRecordsService(loads: false);
    await pumpRecords(tester, _records, records: s);
    expect(find.text(RecordsCopy.couldNotLoad), findsOneWidget);
    s.loads = true;
    await recTap(tester, find.text(RecordsCopy.tryAgain));
    expect(find.text(RecordsCopy.empty), findsOneWidget);
  });
}

extension on Visit {
  Visit copyAsBooked() => Visit(
    id: 'v2',
    token: token,
    startsAt: startsAt,
    endsAt: endsAt,
    forSelf: true,
    visitorName: visitorName,
    feeRupees: feeRupees,
    status: VisitStatus.booked,
    doctor: doctor,
    place: place,
  );
}
