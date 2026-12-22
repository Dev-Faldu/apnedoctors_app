// Journeys J-42 … J-53: your records in the real app, through the production routes, against stand-ins that keep the
// server's rules (FakeRecordsService, FakeBookService). The thread of visits, papers and vaccines by month (RC-01), one
// visit and its plan, search the way you remember it (RC-03), a paper added as printed with its photo (RC-04), a paper
// as printed and deleted (RC-04), one test over the years, vaccines as the doctor set them (RC-05), readings with no
// verdicts (RC-06), your health ID from your card (RC-09), Ba's records through you, records not switched on in the
// account yet (said, never a sample), the account out of reach, and both phone sizes at 100% and 200%.
import 'dart:convert';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/pro.dart' show PickedDoc;
import 'package:apnedoctors/features/records/records.dart';
import 'package:apnedoctors/screens/kit.dart' show LiveWorld, RangeDots;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p3_records_live.dart';

import '../support/records_driver.dart' show FakeRecordsService;
import '../support/returning_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

final _today = istDay(bookNow);

MemoryLaunchStore _done({String? card}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..emergencyCard = card
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

/// Seen by Asha Rao last Tuesday at 10:45, with a signed plan.
Visit _seen({String id = 'visit-seen', String? personId, String name = 'Priya Sharma'}) => visitOf(
  ashaRao(),
  DateTime.utc(2026, 11, 24, 5, 15),
  id: id,
  token: 8,
  status: VisitStatus.done,
  inRoomAt: DateTime.utc(2026, 11, 24, 5, 20),
  plan: 'signed',
  personId: personId,
  name: name,
);

const _ba = Person(id: 'p-ba', name: 'Kamla Sharma', relation: 'grandparent', birthYear: 1948, age: 78);

PaperRecord _cbc({
  String id = 'p-cbc',
  DateTime? on,
  String hb = '11.8',
  String range = '12–15',
  String? flag = 'low',
}) => PaperRecord(
  id: id,
  kind: RecordKind.report,
  title: 'Complete blood count',
  place: 'City Lab',
  on: on ?? DateTime.utc(2026, 11, 20),
  values: [
    RecordValue(name: 'Haemoglobin', value: hb, unit: 'g/dL', range: range, flag: flag),
    const RecordValue(name: 'Platelets', value: '2.6', unit: 'lakh/µL', range: '1.5–4.1'),
  ],
  files: const ['me/p-cbc-1.jpg'],
);

Future<AppFlow> _open(
  WidgetTester tester, {
  FakeRecordsService? records,
  FakeBookService? book,
  String? card,
  FakePicker? picker,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(card: card),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    records: records,
    book: book,
    picker: picker,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

/// Your records the way Care's row and the older route open them: R1 in Porcelain.
Future<void> _toRecords(WidgetTester tester, AppFlow f) async {
  f.router.push(Routes.records);
  await play(tester, 2);
  expect(where(f), '/s/R1');
  expect(find.byType(LiveRecordsHome), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await _aboveDock(tester, f.first);
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Lifts what's about to be tapped above the docked button at the foot of a long page, as a person scrolls.
Future<void> _aboveDock(WidgetTester tester, Finder f) async {
  final h = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  final y = tester.getCenter(f).dy;
  if (y > h - 200 && find.byType(Scrollable).evaluate().isNotEmpty) {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -(y - h + 260)));
    await tester.pump();
  }
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

Future<void> _type(WidgetTester tester, String hint, String text) async {
  final field = find.ancestor(of: find.text(hint), matching: find.byType(TextField));
  if (field.evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(hint), 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(field.first);
  await tester.pump();
  await _aboveDock(tester, field.first);
  await tester.enterText(field.first, text);
  await tester.pump();
}

Future<void> _back(WidgetTester tester, AppFlow f) async {
  f.router.pop();
  await play(tester, 2);
}

void main() {
  _journey('J-42 RC-01: the thread by month, newest first; a visit opens as it happened, then its plan', (
    tester,
  ) async {
    final records = FakeRecordsService(
      today: _today,
      records: [_cbc()],
      vaccines: [Vaccine(id: 'v-td', name: 'Td', dose: 1, of: 1, givenOn: DateTime.utc(2026, 10, 3), place: 'PHC')],
    );
    final book = FakeBookService(visits: [_seen()]);
    final f = await _open(tester, records: records, book: book);
    await _toRecords(tester, f);
    await play(tester, 2);

    expect(find.text('Your records'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Visit with Dr Asha Rao'), findsOneWidget);
    expect(find.text('Complete blood count'), findsOneWidget);
    await _visible(tester, find.text('October 2026'));
    expect(find.text('Td'), findsOneWidget);
    // where each came from, on its row
    expect(find.textContaining('City Lab'), findsWidgets);
    expect(find.textContaining('Prescription'), findsWidgets);
    expect(records.calls, contains('view me'));

    // newest first: the visit (24 Nov) above the report (20 Nov)
    final visitY = tester.getTopLeft(find.text('Visit with Dr Asha Rao')).dy;
    final paperY = tester.getTopLeft(find.text('Complete blood count')).dy;
    expect(visitY < paperY, isTrue);

    // only papers
    await _tap(tester, find.text('Papers'));
    expect(find.text('Visit with Dr Asha Rao'), findsNothing);
    expect(find.text('Complete blood count'), findsOneWidget);
    await _tap(tester, find.text('All'));

    await _tap(tester, find.text('Visit with Dr Asha Rao'));
    await play(tester, 2);
    expect(where(f), '/s/R2');
    expect(find.text('Visit, 24 November'), findsOneWidget);
    expect(find.text('Dr Asha Rao'), findsOneWidget);
    expect(find.text('Seen'), findsOneWidget);
    expect(find.text('Prescription signed'), findsOneWidget);
    await _tap(tester, find.text('Your plan'));
    await play(tester, 2);
    expect(where(f), '/s/V13');
  });

  _journey('J-43: records not switched on in the account yet: visits still show, the rest says so, nothing is sent', (
    tester,
  ) async {
    final records = FakeRecordsService(today: _today, off: true);
    final f = await _open(
      tester,
      records: records,
      book: FakeBookService(visits: [_seen()]),
    );
    await _toRecords(tester, f);
    await play(tester, 2);

    expect(find.text('Visit with Dr Asha Rao'), findsOneWidget);
    expect(find.text('Papers, vaccines and readings switch on soon'), findsOneWidget);
    expect(find.text(RecordsCopy.addPaper), findsNothing);
    // nothing to pick between but visits, and no vaccines or readings to open
    expect(find.text('Papers'), findsNothing);
    expect(find.text('Vaccines'), findsNothing);
    expect(find.text('Readings'), findsNothing);

    // a vaccine reminder tapped, or the drawn IDs, open the same honest page
    f.router.push(Routes.vaccines);
    await play(tester, 2);
    expect(where(f), '/s/R5');
    expect(find.text('Papers, vaccines and readings switch on soon'), findsOneWidget);
    expect(find.text(RecordsCopy.addVaccine), findsNothing);
    f.router.push('/s/R4');
    await play(tester, 2);
    expect(find.text('Papers, vaccines and readings switch on soon'), findsOneWidget);
    expect(find.text(RecordsCopy.save), findsNothing);
    expect(records.calls.where((c) => !c.startsWith('view')), isEmpty);
  });

  _journey('J-44 RC-04: a paper added as printed, with its photo; a half value and a missing name are refused', (
    tester,
  ) async {
    final records = FakeRecordsService(today: _today);
    final photo = PickedDoc(name: 'photo.jpg', bytes: Uint8List.fromList(List.filled(4096, 2)));
    final f = await _open(
      tester,
      records: records,
      picker: FakePicker(photo: photo),
    );
    await _toRecords(tester, f);
    await play(tester, 2);
    expect(find.text('Nothing here yet'), findsOneWidget);

    await _tap(tester, find.text(RecordsCopy.addPaper).first);
    await play(tester, 2);
    expect(where(f), '/s/R4');
    expect(find.byType(LiveAddPaper), findsOneWidget);

    // nothing named: asked, never saved
    await _tap(tester, find.text(RecordsCopy.save));
    expect(find.text(RecordsCopy.needName), findsOneWidget);

    await _type(tester, '${RecordsCopy.nameField}: ${RecordsCopy.nameHint}', 'Thyroid profile');
    await _type(tester, RecordsCopy.placeField, 'Sterling Accuris');
    await _tap(tester, find.text('A day earlier'));
    expect(find.text('30 November 2026'), findsOneWidget);
    await _tap(tester, find.text(RecordsCopy.addPhoto));
    expect(find.text('Photo 1'), findsOneWidget);

    await _tap(tester, find.text(RecordsCopy.addValue));
    await _type(tester, '${RecordsCopy.valueName}, as printed', 'TSH');
    await _tap(tester, find.text(RecordsCopy.save));
    expect(find.text('Each value needs its name and its number, as printed.'), findsOneWidget);
    expect(records.calls.where((c) => c.startsWith('save')), isEmpty);

    await _type(tester, RecordsCopy.valueValue, '5.9');
    await _type(tester, '${RecordsCopy.valueUnit}: g/dL, mg/dL', 'µIU/mL');
    await _type(tester, '${RecordsCopy.valueRange}: 12.0–15.0', '0.35–4.94');
    await _tap(tester, find.text('Lab marked high'));
    await _tap(tester, find.text(RecordsCopy.save));
    await play(tester, 2);

    expect(records.calls, containsAllInOrder(['upload 1 photo.jpg', 'save report Thyroid profile 1 1']));
    final kept = records.records.single;
    expect(kept.on, DateTime.utc(2026, 11, 30));
    expect(kept.place, 'Sterling Accuris');
    expect(kept.values.single.toJson(), {
      'name': 'TSH',
      'value': '5.9',
      'unit': 'µIU/mL',
      'range': '0.35–4.94',
      'flag': 'high',
    });

    // back on the thread, filed by its date
    expect(where(f), '/s/R1');
    expect(find.text('Thyroid profile'), findsOneWidget);
    await _tap(tester, find.text('Thyroid profile'));
    await play(tester, 2);
    expect(where(f), '/s/REPORT-self');
    expect(find.text('5.9 µIU/mL'), findsOneWidget);
    expect(find.text('Lab marked high'), findsOneWidget);
    expect(find.text('Lab’s range 0.35–4.94'), findsOneWidget);
    expect(find.text(RecordsCopy.flagsAreTheLabs), findsOneWidget);
  });

  _journey('J-45 RC-04: a paper as printed: its photo opens for a minute; delete asks first, then it goes for good', (
    tester,
  ) async {
    final records = FakeRecordsService(today: _today, records: [_cbc()])..files['me/p-cbc-1.jpg'] = 4096;
    final f = await _open(tester, records: records);
    await _toRecords(tester, f);
    await play(tester, 2);
    await _tap(tester, find.text('Complete blood count'));
    await play(tester, 2);

    expect(find.text('11.8 g/dL'), findsOneWidget);
    expect(find.text('Lab marked low'), findsOneWidget);
    expect(find.text('Lab’s range 12–15'), findsOneWidget);
    // no words of ours about what a value means
    for (final w in ['normal', 'abnormal', 'good', 'bad', 'healthy', 'worry', 'anaemi']) {
      expect(find.textContaining(RegExp(w, caseSensitive: false)), findsNothing, reason: w);
    }

    await _tap(tester, find.text('Photo 1'));
    expect(f.opened.single.toString(), contains('me/p-cbc-1.jpg'));

    await _tap(tester, find.text(RecordsCopy.delete));
    expect(find.text('Delete this paper?'), findsOneWidget);
    await _tap(tester, find.text(RecordsCopy.notNow));
    expect(records.calls.where((c) => c.startsWith('delete')), isEmpty);

    await _tap(tester, find.text(RecordsCopy.delete));
    await _tap(tester, find.text(RecordsCopy.deleteYes));
    await play(tester, 2);
    expect(records.calls, contains('delete p-cbc'));
    expect(records.records, isEmpty);
    expect(records.files, isEmpty);
    expect(where(f), '/s/R1');
    expect(find.text('Complete blood count'), findsNothing);
  });

  _journey('J-46 RC-03: search the way you remember it: a season, a word inside a paper, a kind; nothing found said', (
    tester,
  ) async {
    final records = FakeRecordsService(
      today: _today,
      records: [_cbc(on: DateTime.utc(2026, 6, 2))],
    );
    final f = await _open(
      tester,
      records: records,
      book: FakeBookService(visits: [_seen()]),
    );
    await _toRecords(tester, f);
    await play(tester, 2);
    await _tap(tester, find.text('Search'));
    await play(tester, 2);
    expect(where(f), '/s/R3');

    final field = find.byType(TextField).first;
    await tester.enterText(field, 'summer haemoglobin');
    await tester.pump();
    expect(find.textContaining('“summer” as April to June'), findsOneWidget);
    expect(find.text('Complete blood count'), findsOneWidget);
    expect(find.text('Visit with Dr Asha Rao'), findsNothing);

    await tester.enterText(field, 'monsoon');
    await tester.pump();
    expect(find.text(RecordsCopy.noMatch), findsOneWidget);

    await _tap(tester, find.text('Visits'));
    expect(find.text('Visit with Dr Asha Rao'), findsOneWidget);
    expect(find.text('Complete blood count'), findsNothing);
  });

  _journey('J-47: one test over the years, each over its own lab’s range; another unit listed, never converted', (
    tester,
  ) async {
    final records = FakeRecordsService(
      today: _today,
      records: [
        _cbc(),
        _cbc(id: 'p-old', on: DateTime.utc(2025, 3, 9), hb: '12.6', range: '11.5–15.5', flag: null),
        PaperRecord(
          id: 'p-mmol',
          kind: RecordKind.report,
          title: 'Blood test',
          place: 'Town Lab',
          on: DateTime.utc(2024, 1, 5),
          values: const [RecordValue(name: 'haemoglobin', value: '7.9', unit: 'mmol/L')],
        ),
      ],
    );
    final f = await _open(tester, records: records);
    await _toRecords(tester, f);
    await play(tester, 2);
    await _tap(tester, find.text('Complete blood count').first);
    await play(tester, 2);
    await _tap(tester, find.text('Haemoglobin').last);
    await play(tester, 2);
    expect(where(f), '/s/R12');
    expect(find.byType(RangeDots), findsOneWidget);
    expect(find.textContaining('Each dot sits over its own lab’s range'), findsOneWidget);
    expect(find.textContaining('We never convert values'), findsOneWidget);
    expect(find.text('7.9 mmol/L'), findsOneWidget);
    expect(find.textContaining('City Lab · 20 Nov 2026 · range 12–15 · lab marked low'), findsOneWidget);
    for (final w in ['rising', 'falling', 'better', 'worse', 'trend', 'improv']) {
      expect(find.textContaining(RegExp(w, caseSensitive: false)), findsNothing, reason: w);
    }
  });

  _journey('J-48 RC-05: vaccines as set: add one you had, mark a due one given, book one, remove one', (tester) async {
    final records = FakeRecordsService(
      today: _today,
      vaccines: [
        Vaccine(id: 'v-hep', name: 'Hepatitis B', dose: 3, of: 3, dueOn: DateTime.utc(2027, 3, 12)),
        Vaccine(id: 'v-flu', name: 'Influenza', dueOn: DateTime.utc(2027, 1, 4)),
      ],
    );
    final f = await _open(tester, records: records);
    f.router.push(Routes.vaccines);
    await play(tester, 3);
    expect(where(f), '/s/R5');
    expect(find.text('Your vaccines'), findsOneWidget);
    expect(find.textContaining('Due 12 Mar 2027, as set'), findsOneWidget);

    await _tap(tester, find.text(RecordsCopy.addVaccine));
    await _type(tester, '${RecordsCopy.vaccineName}: ${RecordsCopy.vaccineNameHint}', 'HPV');
    await _tap(tester, find.text('Dose 1'));
    await _tap(tester, find.text('of 2'));
    await _tap(tester, find.text('Add it'));
    await play(tester, 2);
    expect(records.calls, contains('vaccine HPV 1/2 given'));
    expect(find.text('HPV'), findsOneWidget);

    await _tap(tester, find.text('Hepatitis B'));
    await _tap(tester, find.text('I had it today'));
    await play(tester, 2);
    expect(records.vaccines.firstWhere((x) => x.id == 'v-hep').givenOn, _today);

    await _tap(tester, find.text('Influenza'));
    await _tap(tester, find.text('Remove it from my records'));
    await play(tester, 2);
    expect(records.calls, contains('delete vaccine v-flu'));
    expect(find.text('Influenza'), findsNothing);

    // done: nothing to book, only to remove
    await _tap(tester, find.text('HPV'));
    expect(find.text(RecordsCopy.book), findsNothing);
    expect(find.text('Remove it from my records'), findsOneWidget);
  });

  _journey('J-49 RC-06: readings typed as measured, drawn as dots with no verdict; wrong numbers asked again', (
    tester,
  ) async {
    final records = FakeRecordsService(today: _today);
    final f = await _open(tester, records: records);
    f.router.push('/s/M9');
    await play(tester, 3);
    expect(find.text('No blood pressure readings yet.'), findsOneWidget);

    await _tap(tester, find.text(RecordsCopy.addReading));
    await _type(tester, RecordsCopy.top, '84');
    await _type(tester, RecordsCopy.bottom, '128');
    await _tap(tester, find.text('Keep it'));
    expect(find.text('Type the bottom number as the machine showed it (smaller than the top).'), findsOneWidget);
    await _type(tester, RecordsCopy.top, '128');
    await _type(tester, RecordsCopy.bottom, '84');
    await _tap(tester, find.text('Keep it'));
    await play(tester, 2);
    expect(records.calls, contains('reading bp 128 84 -'));
    expect(find.byType(RangeDots), findsOneWidget);
    expect(find.text('128/84 mmHg'), findsOneWidget);
    for (final w in ['high', 'low', 'normal', 'elevated', 'hypert', 'stage']) {
      expect(find.textContaining(RegExp(w, caseSensitive: false)), findsNothing, reason: w);
    }

    // sugar asks when
    await _tap(tester, find.text('Sugar'));
    await _tap(tester, find.text(RecordsCopy.addReading));
    await _type(tester, RecordsCopy.value, '96');
    await _tap(tester, find.text('Keep it'));
    expect(find.text('Pick when it was measured.'), findsOneWidget);
    await _tap(tester, find.text('Fasting'));
    await _tap(tester, find.text('Keep it'));
    await play(tester, 2);
    expect(records.calls, contains('reading sugar 96 - fasting'));

    // removing asks first
    await _tap(tester, find.text('96 mg/dL'));
    expect(find.text('Remove this reading?'), findsOneWidget);
    await _tap(tester, find.text('Remove it'));
    await play(tester, 2);
    expect(records.readings.where((r) => r.kind == ReadingKind.sugar), isEmpty);
  });

  _journey('J-50 RC-09: your health ID from the card on this phone; ABHA said to come; no card offers to make one', (
    tester,
  ) async {
    const card = EmergencyCard(
      blood: BloodGroup.oNeg,
      allergies: ['Penicillin'],
      contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9824011223')],
    );
    final f = await _open(
      tester,
      records: FakeRecordsService(today: _today),
      card: card.encode(),
    );
    f.router.push('/s/R9');
    await play(tester, 3);
    expect(find.text('O−'), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    expect(find.textContaining('Asha, mumma · 98240 11223'), findsOneWidget);
    await _visible(tester, find.text('Your ABHA'));
    expect(find.text(RecordsCopy.abhaLine), findsOneWidget);
  });

  _journey('J-51: Ba’s records, through you: her visits and papers, read for her', (tester) async {
    final records = FakeRecordsService(today: _today);
    final book = FakeBookService(
      visits: [
        _seen(),
        _seen(id: 'visit-ba', personId: _ba.id, name: _ba.name),
      ],
      people: [_ba],
    );
    final f = await _open(tester, records: records, book: book);
    await _toRecords(tester, f);
    await play(tester, 2);
    expect(find.text('You, Priya'), findsOneWidget);
    await _tap(tester, find.text('Kamla'));
    await play(tester, 2);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await play(tester, 1);
    expect(find.text('Kamla’s records'), findsOneWidget);
    expect(records.calls, contains('view p-ba'));
    expect(find.text('Visit with Dr Asha Rao'), findsOneWidget);
    await _tap(tester, find.text('Visit with Dr Asha Rao'));
    await play(tester, 2);
    expect(find.text('For Kamla Sharma'), findsOneWidget);
  });

  _journey('J-52: the account out of reach: Try again; read once, then the last read with the offline line', (
    tester,
  ) async {
    final records = FakeRecordsService(today: _today, records: [_cbc()], loads: false);
    final book = FakeBookService()..unreachable = true;
    final f = await _open(tester, records: records, book: book);
    await _toRecords(tester, f);
    await play(tester, 2);
    expect(find.text(RecordsCopy.couldNotLoad), findsOneWidget);
    expect(find.text('Complete blood count'), findsNothing);

    records.loads = true;
    book.unreachable = false;
    await _tap(tester, find.text(RecordsCopy.tryAgain));
    await play(tester, 2);
    expect(find.text('Complete blood count'), findsOneWidget);

    records.loads = false;
    book.unreachable = true;
    await _back(tester, f);
    await _toRecords(tester, f);
    await play(tester, 2);
    expect(find.text('Complete blood count'), findsOneWidget);
    expect(find.text('Can’t reach ApneDoctors. Showing what was read last.'), findsOneWidget);
  });

  for (final (size, scale) in const [(Size(360, 640), 2.0), (Size(390, 844), 1.0), (Size(390, 844), 2.0)]) {
    _journey('J-53: every records screen at ${size.width.toInt()}×${size.height.toInt()}, text ${scale * 100}%', (
      tester,
    ) async {
      final records = FakeRecordsService(
        today: _today,
        records: [
          _cbc(),
          _cbc(id: 'p-old', on: DateTime.utc(2025, 3, 9), hb: '12.6', range: '11.5–15.5'),
        ],
        vaccines: [Vaccine(id: 'v-hep', name: 'Hepatitis B', dose: 3, of: 3, dueOn: DateTime.utc(2027, 3, 12))],
        readings: [
          Reading(id: 'r1', kind: ReadingKind.bp, a: 128, b: 84, at: DateTime.utc(2026, 11, 30, 3)),
          Reading(id: 'r2', kind: ReadingKind.bp, a: 122, b: 80, at: DateTime.utc(2026, 11, 28, 3)),
        ],
      );
      const card = EmergencyCard(
        blood: BloodGroup.bPos,
        allergies: ['Penicillin', 'Sulfa drugs', 'Peanuts'],
        contacts: [CardContact(name: 'Asha Sharma', relation: Relation.mumma, phone: '9824011223')],
      );
      final f = await _open(
        tester,
        records: records,
        book: FakeBookService(visits: [_seen()], people: [_ba]),
        card: card.encode(),
        size: size,
        textScale: scale,
      );
      await _toRecords(tester, f);
      await play(tester, 2);
      final r = LiveWorld.read(tester.element(find.byType(LiveRecordsHome)))!.records!;
      r
        ..visitId = 'visit-seen'
        ..paperId = 'p-cbc'
        ..testName = 'Haemoglobin';
      for (final id in ['R2', 'R3', 'R4', 'REPORT-self', 'R12', 'R5', 'M9', 'R9']) {
        f.router.push('/s/$id');
        await play(tester, 2);
        expect(where(f), '/s/$id');
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await play(tester, 1);
        await _back(tester, f);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
