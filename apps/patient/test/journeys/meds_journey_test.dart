// Journeys J-32 … J-41: medicines in the real app, through the production routes, against a stand-in that keeps the
// server's rules (FakeMedsService). Today's dose card opens your day (MD1); Taken drops into the katori with Undo, all or
// none for a moment; Later; one from earlier asks only what the doctor wrote (MD12); a when-needed medicine with the
// doctor's limits; a new prescription checked (MD4); one medicine (MD5) with the strip and your words for the doctor;
// one added in your doctor's words (MD6) and stopped; the course's last dose (MD16); large type (MD13); two weeks
// (MD15); Ba's day through you (MD11); the account out of reach; both phone sizes at 100% and 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/pdf/paper.dart';
import 'package:apnedoctors/core/pdf/share_pdf.dart' show PaperWords;
import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/core/porcelain/moving.dart' show FloatStack;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart' show BookCopy, istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p3_meds_live.dart' show LiveMedsHome;

import '../support/returning_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

final _today = istDay(bookNow);
final _yesterday = _today.subtract(const Duration(days: 1));

/// Amoxicillin, one capsule each morning for 3 days: started two days ago, so this morning's is the last.
const _amoxItem = RxItem(id: 'i-amox', name: 'Amoxicillin 500 mg', unit: 'capsule', morning: true, days: 3);

/// Ba's tablet each morning, until her doctor says stop.
const _amloItem = RxItem(id: 'i-amlo', name: 'Amlodipine 5 mg', morning: true);

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeMedsService meds,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    meds: meds,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

/// Your medicines the way a reminder opens them (the old route, now your day in Porcelain).
Future<void> _toDay(WidgetTester tester, AppFlow f) async {
  f.router.push(Routes.medicines);
  await play(tester, 2);
  expect(where(f), '/s/MD1');
  expect(find.byType(LiveMedsHome), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Back to the top of the page (the arc and the card in front).
Future<void> _top(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
  await tester.pump();
  await play(tester, 1);
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

Dose _took(String key, DateTime day, Slot slot, int minute) =>
    Dose(id: 'd-$key-$day-$slot', key: key, day: day, slot: slot, status: DoseStatus.taken, at: atMinute(day, minute));

void main() {
  _journey('J-32 Today’s dose card opens your day: Taken into the katori for every medicine of the moment, Undo, '
      'then Later', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)]);
    final f = await _open(tester, meds: meds);
    await _tap(tester, find.text('Your morning dose'));
    expect(where(f), '/s/MD1');
    await play(tester, 1);
    expect(find.text('Medicines'), findsOneWidget);
    expect(find.text('Breakfast · ${MedCopy.time(510)}'), findsOneWidget, reason: 'the doctor’s line, at her meal');
    expect(find.textContaining('ORS sachet · 1 sachet, as Asha Rao wrote'), findsOneWidget);

    await _tap(tester, find.text(MedCopy.taken));
    expect(meds.doses.single.status, DoseStatus.taken);
    expect((meds.doses.single.key, meds.doses.single.slot), ('rx:i-ors', Slot.morning));
    expect(find.textContaining('Breakfast, done. Taken at'), findsOneWidget);
    expect(find.text('In the katori'), findsWidgets);

    // tapped by mistake: Undo takes it back on the account too
    await _tap(tester, find.text('Undo'));
    expect(meds.doses, isEmpty);
    expect(find.text('Breakfast · ${MedCopy.time(510)}'), findsOneWidget);

    // Later: one nudge in 30 minutes; nobody else is told
    await _tap(tester, find.text(MedCopy.later));
    await _tap(tester, find.text(MedCopy.laterIn(30)));
    expect(meds.doses.single.status, DoseStatus.later);
    expect(meds.doses.single.at.difference(bookNow).inMinutes, inInclusiveRange(29, 32));
    expect(find.textContaining('Later, at'), findsOneWidget);
    expect(find.text(MedCopy.taken), findsOneWidget, reason: 'it can still be taken now');
  });

  _journey('J-33 one from earlier (MD12): only what the doctor wrote, then taken roughly when, or skipped', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    final dinner = '${MedCopy.meal(Slot.night)}, ${BookCopy.date(_yesterday)}';
    await _tap(tester, find.text(dinner));
    expect(find.text('One from earlier is still open.'), findsOneWidget);
    expect(find.text('“${cetItem.missedNote}”'), findsOneWidget, reason: 'Asha Rao’s own missed-dose note');
    expect(find.text(MedCopy.noNote('Asha Rao')), findsOneWidget, reason: 'ORS has no note: the pharmacist, never us');

    await _tap(tester, find.text(MedCopy.tookIt));
    await _tap(tester, find.text('${MedCopy.atMoment} · ${MedCopy.time(1230)}'));
    final night = meds.doses.where((d) => d.day == _yesterday && d.slot == Slot.night).toList();
    expect(night.map((d) => d.key).toSet(), {'rx:i-ors', 'rx:i-cet'}, reason: 'every medicine of the moment');
    expect(night.every((d) => d.status == DoseStatus.taken && d.at == atMinute(_yesterday, 1230)), isTrue);

    // breakfast yesterday: skipped, kept as skipped
    await _tap(tester, find.text('${MedCopy.meal(Slot.morning)}, ${BookCopy.date(_yesterday)}'));
    await _tap(tester, find.text(MedCopy.skip).last);
    final skipped = meds.doses.where((d) => d.day == _yesterday && d.slot == Slot.morning).single;
    expect(skipped.status, DoseStatus.skipped);
    expect(find.text(MedCopy.skipLine), findsOneWidget);
  });

  _journey('J-34 when needed: one tap records one, the doctor’s limits shown, the record never refused', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(paraItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    await _visible(tester, find.text('Paracetamol 650 mg'));
    expect(find.textContaining('Asha Rao wrote at most 3 a day, 6 hours apart.'), findsOneWidget);
    await _tap(tester, find.text(MedCopy.tookOne));
    expect(meds.doses.single.slot, Slot.needed);
    expect(find.textContaining('The gap your doctor wrote ends at'), findsOneWidget);
    // two more today: as many as she wrote for a day; said, never refused
    meds.doses.addAll([
      Dose(id: 'p2', key: 'rx:i-para', day: _today, slot: Slot.needed, status: DoseStatus.taken, at: bookNow),
      Dose(id: 'p3', key: 'rx:i-para', day: _today, slot: Slot.needed, status: DoseStatus.taken, at: bookNow),
    ]);
    await _tap(tester, find.text('Paracetamol 650 mg'));
    expect(where(f), '/s/MD5');
    f.router.pop();
    await play(tester, 1);
    await _visible(tester, find.text(MedCopy.overLimit('Asha Rao')));
  });

  _journey('J-35 a new prescription (MD4): placed in your day already, Looks right', (tester) async {
    final meds = FakeMedsService(
      medicines: [docMed(orsItem, daysAgo: 0), docMed(cetItem, daysAgo: 0)],
      arrived: [const Arrived(prescriptionId: 'rx-1', doctor: 'Asha Rao', medicines: 2)],
    );
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    // the dose due now is in front; the new prescription waits behind it in the stack
    await tester.ensureVisible(find.byType(FloatStack));
    await tester.fling(find.byType(FloatStack), const Offset(-300, 0), 1000);
    await play(tester, 1);
    await _tap(tester, find.text('Check them'));
    expect(where(f), '/s/MD4');
    await play(tester, 1);
    expect(find.text('Placed in your day'), findsOneWidget);
    expect(find.textContaining('Breakfast ${MedCopy.time(510)}, lunch ${MedCopy.time(810)}, dinner'), findsOneWidget);
    await _tap(tester, find.text(MedCopy.looksRight));
    expect(meds.seenRx, ['rx-1']);
    await play(tester, 1);
    expect(where(f), '/s/MD1');
    expect(find.text('Check them'), findsNothing);
  });

  _journey('J-35b MD4-01 the same medicine in two prescriptions: both shown, the newer named, which is current asked', (
    tester,
  ) async {
    final older = docMed(cetItem, daysAgo: 2, doctor: 'Anjali Mehta');
    final meds = FakeMedsService(
      medicines: [
        docMed(cetItem, daysAgo: 0),
        Medicine(
          key: 'rx:old-cet',
          item: cetItem,
          doctor: 'Anjali Mehta',
          doctorId: 'doc-anjali',
          prescriptionId: 'rx-0',
          visitId: 'visit-0',
          startDay: older.startDay,
          endDay: older.startDay.add(const Duration(days: 9)),
        ),
      ],
      arrived: [const Arrived(prescriptionId: 'rx-1', doctor: 'Asha Rao', medicines: 1)],
    );
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    f.router.push('/s/MD4');
    await play(tester, 2);
    expect(find.text(MedCopy.alsoElsewhere), findsOneWidget);
    expect(find.textContaining('From Anjali Mehta, since'), findsOneWidget);
    expect(find.textContaining('Which one is current? Ask your doctor. The newer one is Asha Rao’s.'), findsOneWidget);
    expect(meds.seenRx, isEmpty, reason: 'nothing is stopped or marked by us');
  });

  _journey('J-36 one medicine (MD5): the doctor’s words, the course, the strip counted, your words for the doctor, '
      'a crisis line answered with the numbers first', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    await _tap(tester, find.text('Cetirizine 10 mg'));
    expect(where(f), '/s/MD5');
    await play(tester, 1);
    expect(find.text(cetItem.howToRead), findsOneWidget);
    expect(find.textContaining('day 2 of 5'), findsOneWidget);
    await _tap(tester, find.text(MedCopy.missedOne));
    expect(find.text('“${cetItem.missedNote}”'), findsOneWidget);
    await _tap(tester, find.text('Close'));

    await tester.enterText(find.byType(TextField).last, 'I want to die');
    await tester.pump();
    await _visible(tester, find.text('Call 14416'));
    await tester.enterText(find.byType(TextField).last, 'Sleepy in the mornings');
    await tester.pump();
    expect(find.text('Call 14416'), findsNothing);
    await _tap(tester, find.text(MedCopy.send));
    expect(meds.notes.first.text, 'Sleepy in the mornings');
    expect(meds.notes.first.key, 'rx:i-cet');

    // ORS's strip
    f.router.pop();
    await play(tester, 1);
    await _tap(tester, find.text('ORS sachet'));
    await _tap(tester, find.text(MedCopy.setCount));
    await _tap(tester, find.bySemanticsLabel('One fewer'));
    await _tap(tester, find.text('Save'));
    expect(meds.stockSet['rx:i-ors']?.$1, 9);
    expect(find.text(MedCopy.left(9)), findsOneWidget);
  });

  _journey('J-37 one you take, in your doctor’s words (MD6): never a dose filled in; stopped when you say', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    await _tap(tester, find.text('Add'));
    expect(where(f), '/s/MD6-words');
    await _tap(tester, find.text('Add to my day'));
    expect(find.text('Write the medicine’s name, as on the strip.'), findsOneWidget);
    expect(meds.added, isEmpty);

    await tester.enterText(find.byType(TextField).first, 'Vitamin D3 60K');
    await tester.pump();
    await _tap(tester, find.text('sachets'));
    await _tap(tester, find.text('Add to my day'));
    expect(find.text('Pick when you take it.'), findsOneWidget, reason: 'nothing chosen for them');
    await _tap(tester, find.text('Morning'));
    await _tap(tester, find.text('7 days'));
    await tester.enterText(find.byType(TextField).last, 'Dr Iyer');
    await tester.pump();
    await _visible(tester, find.text('Take 1 sachet every morning. For 7 days.'));
    await _tap(tester, find.text('Add to my day'));
    final (who, item, by) = meds.added.single;
    expect(
      (who, item.name, item.unit, item.morning, item.night, item.days, by),
      (null, 'Vitamin D3 60K', 'sachet', true, false, 7, 'Dr Iyer'),
    );
    await play(tester, 1);
    expect(where(f), '/s/MD1');
    await _visible(tester, find.textContaining('added by you'));

    await _tap(tester, find.text('Vitamin D3 60K'));
    await _tap(tester, find.text(MedCopy.stop));
    await _tap(tester, find.text(MedCopy.stop).last);
    expect(meds.stopped.single, startsWith('own:'));
  });

  _journey('J-37b MD6-01 an over-the-counter medicine, as on the pack: kept as said, never a dose of ours', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    await _tap(tester, find.text('Add'));
    expect(where(f), '/s/MD6-words');
    await tester.enterText(find.byType(TextField).first, 'Antacid chewable');
    await tester.pump();
    await _tap(tester, find.text('tablets'));
    await _tap(tester, find.text('Night'));
    await _tap(tester, find.text('3 days'));
    await _visible(tester, find.text(MedCopy.asOnPack));
    await _tap(tester, find.text(MedCopy.asOnPack));
    await _tap(tester, find.text('Add to my day'));
    final (_, item, by) = meds.added.single;
    expect((item.name, item.night, item.days, by), ('Antacid chewable', true, 3, MedCopy.asOnPack));
  });

  _journey('J-38 the course’s last dose: course done (MD16), how it went as it was, leftovers to the pharmacist', (
    tester,
  ) async {
    final meds = FakeMedsService(
      medicines: [docMed(_amoxItem, daysAgo: 2)],
      doses: [
        _took('rx:i-amox', _today.subtract(const Duration(days: 2)), Slot.morning, 515),
        _took('rx:i-amox', _yesterday, Slot.morning, 520),
      ],
    );
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    await _tap(tester, find.text(MedCopy.taken));
    await play(tester, 1);
    expect(where(f), '/s/MD16');
    expect(find.text('Amoxicillin, done'), findsOneWidget);
    expect(find.textContaining('3 days, 3 of 3. Every one on time.'), findsOneWidget);
    expect(find.textContaining('Ask your pharmacist what to do with them.'), findsOneWidget);
    await _tap(tester, find.text(MedCopy.lovely));
    expect(where(f), '/s/MD1');
  });

  _journey('J-39 large type (MD13), stock (MD10) and two weeks for your doctors (MD15)', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)]);
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);

    await _tap(tester, find.text('Large type'));
    expect(where(f), '/s/MD13');
    await play(tester, 1);
    await _tap(tester, find.text(MedCopy.tookItBig));
    expect(meds.doses.single.status, DoseStatus.taken);
    expect(find.text('Done.'), findsOneWidget);
    await _tap(tester, find.text('Undo'));
    expect(meds.doses, isEmpty);
    f.router.pop();
    await play(tester, 1);

    await _tap(tester, find.text('Stock and refill'));
    expect(where(f), '/s/MD10');
    await play(tester, 1);
    expect(find.text('Not counted yet.'), findsNWidgets(2), reason: 'counted only when you count; never made up');
    await _tap(tester, find.text(MedCopy.setCount));
    await _tap(tester, find.text('Save'));
    expect(meds.stockSet['rx:i-ors']?.$1, 10);
    f.router.pop();
    await play(tester, 1);

    await _tap(tester, find.text('Two weeks, for your doctors'));
    expect(where(f), '/s/MD15');
    await play(tester, 1);
    expect(find.text('Taken late'), findsOneWidget, reason: 'the legend, no judging words');
    // MD15-PDF: a page for the doctor, made on the phone, every moment as marked and each medicine as written
    await _tap(tester, find.text(PaperWords.shareAsPdf));
    final pdf = f.sharedPdfs.single;
    expect(pdf.kind, 'Two weeks of doses');
    expect(pdf.words, contains('Cetirizine 10 mg'));
    expect(pdf.blocks.whereType<PaperGrid>().single.days, hasLength(14));
    await tester.scrollUntilVisible(find.text('Share as text'), 200, scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text('Share as text'));
    expect(f.sharedText.single, startsWith('Medicines, the last 2 weeks'));
    expect(f.sharedText.single, contains('Cetirizine 10 mg: ${cetItem.howToRead}'));
  });

  _journey('J-40 Ba’s day through you (MD11), and the account out of reach: Try again, then the last read with its '
      'pill', (tester) async {
    final meds = FakeMedsService(
      medicines: [docMed(cetItem)],
      people: const [MedPerson(id: 'p-ba', name: 'Ba Sharma')],
      forPeople: {
        'p-ba': [docMed(_amloItem, doctor: 'Kiran Desai')],
      },
    )..unreachable = true;
    final f = await _open(tester, meds: meds);
    await _toDay(tester, f);
    expect(find.text('Try again'), findsOneWidget, reason: 'never a sample medicine');
    meds.unreachable = false;
    await _tap(tester, find.text('Try again'));
    await play(tester, 1);

    await _tap(tester, find.text('Ba'));
    await play(tester, 1);
    await _top(tester);
    expect(find.text('Ba’s day'), findsWidgets);
    expect(find.textContaining('Amlodipine 5 mg · 1 tablet, as Kiran Desai wrote'), findsOneWidget);
    await _tap(tester, find.text(MedCopy.taken));
    expect(meds.doses.single.key, 'rx:i-amlo');

    // the account drops: one medicine still opens from what was read, and says so
    meds.unreachable = true;
    await _tap(tester, find.text('Amlodipine 5 mg').last);
    await play(tester, 1);
    expect(where(f), '/s/MD5');
    expect(find.text('Can’t reach ApneDoctors. Showing what was read last.'), findsOneWidget);
    expect(find.text(_amloItem.howToRead), findsOneWidget);
  });

  _journey('J-41 every medicines screen at both phone sizes, 100% and 200%: nothing overflows', (tester) async {
    for (final (size, scale) in const [(Size(360, 640), 2.0), (Size(390, 844), 1.0)]) {
      final meds = FakeMedsService(
        medicines: [docMed(orsItem), docMed(cetItem), docMed(paraItem)],
        arrived: [const Arrived(prescriptionId: 'rx-1', doctor: 'Asha Rao', medicines: 3)],
      );
      final f = await _open(tester, meds: meds, size: size, textScale: scale);
      await _toDay(tester, f);
      expect(tester.takeException(), isNull);
      for (final id in const ['MD4', 'MD5', 'MD6-words', 'MD10', 'MD13', 'MD15']) {
        if (id == 'MD5') {
          f.router.push('/s/MD1');
          await play(tester, 1);
          await _tap(tester, find.text('Cetirizine 10 mg'));
        } else {
          f.router.push('/s/$id');
        }
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: '$id at $size, ${scale * 100}%');
      }
    }
  });
}
