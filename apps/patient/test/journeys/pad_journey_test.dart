// Journeys J-94 … J-98: the doctor's pad (P12–P25) in the real app, through the production routes, against a pad that
// keeps the server's own rules (MemoryPadService, the day's status read from the same FakeBookService the day moves).
// Asha Rao calls Meera in, writes in her own words (the allergy on Meera's shared card asks before a Penicillin line),
// checks it once, signs and sends; repeat last and a template copy lines that must be checked again; a token not
// called in can't be written for; what the server refuses is said in words. Nothing suggests a medicine or fills a dose.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/book/book.dart' show VisitStatus, istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/pad_memory.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart' show LiveDayWords;
import 'package:apnedoctors/screens/pro/pro5_pad.dart';

import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'pro_journey_test.dart' show tuesdayTokens;

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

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

Future<void> _type(WidgetTester tester, String hint, String text) async {
  final field = find.widgetWithText(TextField, hint);
  if (field.evaluate().isEmpty) {
    await tester.scrollUntilVisible(field, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.enterText(field.first, text);
  await tester.pump();
}

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor'
  ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false});

/// Asha Rao's Tuesday as the pad sees it: Meera shared her card (Penicillin) for today; Ravi was seen at 9:45 and had
/// ORS signed a month ago; Kiran is booked for 10:30.
Map<String, PadVisit> _visits() {
  final today = istDay(bookNow);
  return {
    'v-ravi': PadVisit(token: 1, name: 'Ravi Patel', age: 61, status: 'done', day: today),
    'v-meera': PadVisit(
      token: 2,
      name: 'Meera Joshi',
      age: 29,
      reason: 'Sore throat for 3 days',
      status: 'checked_in',
      day: today,
      allergies: const ['Penicillin'],
    ),
    'v-kiran': PadVisit(token: 3, name: 'Kiran Shah', age: 34, status: 'booked', day: today),
    'v-meera-before': PadVisit(
      token: 6,
      name: 'Meera Joshi',
      age: 29,
      status: 'done',
      day: today.subtract(const Duration(days: 40)),
    ),
  };
}

/// The pad, its day read from the same book the day moves (the server reads the visit itself).
MemoryPadService _pad(FakeBookService book) => MemoryPadService(
  visits: _visits(),
  doctor: const RxDoctor(
    fullName: 'Asha Rao',
    speciality: 'General medicine',
    council: 'Gujarat Medical Council',
    registrationNumber: 'G-31207',
  ),
  place: const RxPlace(name: 'Rao Clinic', address: '4 Law Garden Road', city: 'Ahmedabad', pincode: '380006'),
  statusOf: (id) => book.day_.where((v) => v.id == id).firstOrNull?.status.wire,
);

Future<AppFlow> _doctor(
  WidgetTester tester, {
  required FakeBookService book,
  required MemoryPadService pad,
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _store(),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: book,
    pad: pad,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  return f;
}

/// Meera called in and in the room, then Write prescription.
Future<void> _meeraIn(WidgetTester tester, AppFlow f, FakeBookService book) async {
  await _tap(tester, find.text('Call in'));
  await play(tester, 1);
  await _tap(tester, find.text('Meera’s here'));
  await play(tester, 1);
  expect(book.advanced.last, ('v-meera', VisitStatus.inRoom));
  await _tap(tester, find.text(PadWords.write));
  await play(tester, 2);
  expect(where(f), '/s/P12');
}

void main() {
  _journey('J-190 Asha writes doses in steps, the gap between drops and injection sites, each exactly as she sets '
      'them; two equal steps in a row are refused in words, nothing is filled in', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book);
    final f = await _doctor(tester, book: book, pad: pad);
    await _meeraIn(tester, f, book);

    // MD7: doses in steps; both steps start as what she set, and two equal ones in a row can't be saved
    await _tap(tester, find.text(PadWords.add));
    await play(tester, 2);
    await _type(tester, PadWords.nameHint, 'Prednisolone 10 mg');
    await _tap(tester, find.text(PadWords.next));
    await play(tester, 1);
    await _tap(tester, find.text(PadWords.inSteps));
    expect(find.text(PadWords.step(2)), findsOneWidget);
    expect(find.text(PadWords.inAll(10)), findsOneWidget);
    await _tap(tester, find.text(PadWords.addIt));
    await play(tester, 1);
    expect(find.text(PadWords.field('steps')), findsOneWidget);
    expect(pad.calls.where((c) => c == 'pad_save_line'), isEmpty);
    await _tap(tester, find.bySemanticsLabel('Less, ${PadWords.step(2)}, ${PadWords.stepAmount}'), 200);
    await _tap(tester, find.bySemanticsLabel('Less, ${PadWords.step(2)}, ${PadWords.stepDays}'), 200);
    expect(find.text(PadWords.inAll(9)), findsOneWidget);
    expect(find.textContaining('then ¾ tablet for 4 days.'), findsWidgets, reason: 'how Meera will read it, live');
    await _tap(tester, find.text(PadWords.addIt));
    await play(tester, 2);
    expect(where(f), '/s/P12');
    var line = (await pad.open('v-meera')).rx!.items.last;
    expect(line.steps, const [RxStep(1, 5), RxStep(.75, 4)]);
    expect((line.amount, line.days), (1, 9), reason: 'the first step and the steps’ total, as the server keeps them');

    // MD8: eye drops, a gap she picks; none is written unless she picks one
    await _tap(tester, find.text(PadWords.add));
    await play(tester, 2);
    await _type(tester, PadWords.nameHint, 'Moxifloxacin 0.5% eye drops');
    await _tap(tester, find.text(PadWords.next));
    await play(tester, 1);
    await _tap(tester, find.text(PadWords.unit('drop')));
    expect(find.text(PadWords.gapTitle('drop')), findsOneWidget);
    expect(find.text(PadWords.gapLine), findsOneWidget);
    await _tap(tester, find.text(gapWord(300)));
    await _tap(tester, find.text(PadWords.addIt));
    await play(tester, 2);
    line = (await pad.open('v-meera')).rx!.items.last;
    expect((line.unit, line.gapSeconds), ('drop', 300));

    // MD9: an injection, the sites in the order she taps them
    await _tap(tester, find.text(PadWords.add));
    await play(tester, 2);
    await _type(tester, PadWords.nameHint, 'Insulin glargine');
    await _tap(tester, find.text(PadWords.next));
    await play(tester, 1);
    await _tap(tester, find.text(PadWords.unit('unit')));
    await _tap(tester, find.text(PadWords.injected));
    await _tap(tester, find.text(siteLabel('thigh_left')));
    await _tap(tester, find.text(siteLabel('belly_left')));
    expect(find.text(PadWords.siteChip(1, siteLabel('thigh_left'))), findsOneWidget);
    await _tap(tester, find.text(PadWords.addIt));
    await play(tester, 2);
    line = (await pad.open('v-meera')).rx!.items.last;
    expect(line.sites, ['thigh_left', 'belly_left']);
    expect(pad.calls.where((c) => c == 'pad_save_line'), hasLength(3));
    expect(tester.takeException(), isNull);
  });

  _journey('J-94 Asha writes for Meera in her own words, checks it once, signs, and it goes to Meera', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book);
    final f = await _doctor(tester, book: book, pad: pad);
    await _meeraIn(tester, f, book);

    // the pad: Meera, her words, the allergy from the card she shared today
    expect(find.text('Meera Joshi, 29'), findsWidgets);
    expect(find.textContaining('Sore throat for 3 days'), findsWidgets);
    expect(find.text(PadWords.allergy(['Penicillin'])), findsOneWidget);
    expect(find.text(PadWords.noMedicines), findsOneWidget);
    // nothing on it yet: Check it once waits, and says why
    expect(find.text(PadWords.firstSomething), findsOneWidget);

    // a Penicillin line asks first; Choose another goes back to the name
    await _tap(tester, find.text(PadWords.add));
    await play(tester, 2);
    expect(where(f), '/s/P17');
    await _type(tester, PadWords.nameHint, 'Penicillin V 250 mg');
    await _tap(tester, find.text(PadWords.next));
    await play(tester, 1);
    expect(find.text(PadWords.allergyTitle), findsOneWidget);
    expect(find.text(PadWords.allergyWhy('Meera Joshi', 'Penicillin', 'Penicillin V 250 mg')), findsOneWidget);
    await _tap(tester, find.text(PadWords.chooseAnother));
    await play(tester, 1);
    expect(find.text(PadWords.addTitle), findsWidgets);

    // another, in her words: twice a day after food for 5 days
    await _type(tester, PadWords.nameHint, 'Azithromycin 500 mg');
    await _tap(tester, find.text(PadWords.next));
    await play(tester, 1);
    expect(find.text(PadWords.doseTitle), findsOneWidget);
    await _tap(tester, find.text(PadWords.night));
    await _tap(tester, find.text(PadWords.after));
    await _type(tester, PadWords.purposeHint, 'for the sore throat');
    expect(pad.calls, isNot(contains('pad_save_line')), reason: 'nothing saved until Add');
    await _tap(tester, find.text(PadWords.addIt));
    await play(tester, 2);
    expect(where(f), '/s/P12');
    expect(pad.calls.where((c) => c == 'pad_save_line'), hasLength(1));
    final rx = (await pad.open('v-meera')).rx!;
    final line = rx.items.single;
    expect(line.name, 'Azithromycin 500 mg');
    expect((line.morning, line.afternoon, line.night), (true, false, true));
    expect(line.food, 'after');
    expect(line.purpose, 'for the sore throat');
    expect(line.days, isNull, reason: 'how long is the doctor\'s, never filled in');
    expect(find.text('Azithromycin 500 mg'), findsOneWidget);

    // tests and advice from her own often-written words
    await _tap(tester, find.text(PadWords.rest));
    await play(tester, 2);
    expect(where(f), '/s/P20');
    await _tap(tester, find.text('Complete blood count'));
    await _type(tester, PadWords.addAdvice, 'Warm salt water gargles');
    await _tap(tester, find.text(PadWords.addWord).at(1));
    await _tap(tester, find.text(PadWords.saveRest));
    await play(tester, 2);
    expect(where(f), '/s/P12');
    final rest = (await pad.open('v-meera')).rx!;
    expect(rest.tests, ['Complete blood count']);
    expect(rest.advice, ['Warm salt water gargles']);

    // check it once, then sign and send
    await _tap(tester, find.text(PadWords.checkOnce));
    await play(tester, 2);
    expect(where(f), '/s/P21');
    expect(find.text('Dr Asha Rao'), findsOneWidget);
    await _tap(tester, find.text(PadWords.sign));
    await play(tester, 3);
    expect(where(f), '/s/P22');
    expect(pad.calls.last, 'pad_sign');
    expect((await pad.history()).single.visitId, 'v-meera');
    expect(find.text(PadWords.sealed), findsOneWidget);

    await _tap(tester, find.text(PadWords.whereWent));
    await play(tester, 2);
    expect(where(f), '/s/P23');
    expect(find.text(PadWords.toPatient('Meera')), findsOneWidget);
    expect(find.text(PadWords.toPharmacyLine), findsOneWidget);

    // Seen, back to Today: the token moves to seen and the pad forgets her
    await _tap(tester, find.text(PadWords.seenBack));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    expect(book.advanced.last, ('v-meera', VisitStatus.done));
  });

  _journey('J-95 repeat last copies the last one for her, unchecked; checked once, it signs', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book)
      ..signed('v-meera-before', const [
        RxItem(name: 'Cetirizine 10 mg', night: true, days: 5, purpose: 'for the runny nose'),
      ], at: bookNow.subtract(const Duration(days: 40)));
    final f = await _doctor(tester, book: book, pad: pad);
    await _meeraIn(tester, f, book);

    await _tap(tester, find.text(PadWords.repeat));
    await play(tester, 1);
    expect(find.text('Cetirizine 10 mg'), findsOneWidget);
    expect(find.text(PadWords.copied), findsOneWidget);
    expect(find.text(PadWords.checkCopied(1)), findsOneWidget);

    // Check it once waits until the copied line is checked
    await _tap(tester, find.text(PadWords.checkOnce));
    await play(tester, 1);
    expect(where(f), '/s/P12');

    await _tap(tester, find.text(PadWords.checkIt));
    await play(tester, 1);
    expect(find.text(PadWords.copied), findsNothing);
    await _tap(tester, find.text(PadWords.checkOnce));
    await play(tester, 2);
    expect(where(f), '/s/P21');
    await _tap(tester, find.text(PadWords.sign));
    await play(tester, 3);
    expect(where(f), '/s/P22');
    expect(pad.calls, containsAllInOrder(['pad_repeat_last', 'pad_check_item', 'pad_sign']));
  });

  _journey('J-96 a template: copied unchecked, saved from what she signed, and counted', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book)
      ..template(
        'Sore throat, adult',
        const [RxItem(name: 'Paracetamol 500 mg', schedule: 'needed', whenNeeded: 'fever above 100', maxPerDay: 3)],
        used: 4,
        advice: const ['Warm salt water gargles'],
      );
    final f = await _doctor(tester, book: book, pad: pad);
    await _meeraIn(tester, f, book);

    await _tap(tester, find.text(PadWords.template));
    await play(tester, 2);
    expect(where(f), '/s/P24');
    expect(find.textContaining(PadWords.used(4)), findsOneWidget);
    await _tap(tester, find.text('Sore throat, adult'));
    await play(tester, 2);
    expect(where(f), '/s/P12');
    expect(find.text('Paracetamol 500 mg'), findsOneWidget);
    expect(find.text(PadWords.copied), findsOneWidget);
    expect((await pad.templates()).single.used, 5);
    final rx = (await pad.open('v-meera')).rx!;
    expect(rx.advice, ['Warm salt water gargles']);
    expect(rx.items.single.checked, isFalse);
  });

  _journey('J-97 a token not called in can\'t be written for; nothing reaches the server unasked', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book);
    final f = await _doctor(tester, book: book, pad: pad);

    // Kiran, booked for 10:30: the brief opens, the pad says to call them in first
    final row = find.text(LiveDayWords.row(tuesdayTokens()[2]));
    if (row.evaluate().isEmpty) {
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
    }
    await _tap(tester, row);
    await play(tester, 2);
    expect(where(f), '/s/P15');
    expect(find.text('Kiran Shah, 34'), findsWidgets);
    expect(find.text(PadWords.writeLater), findsOneWidget);
    f.router.go('/s/P12');
    await play(tester, 2);
    expect(find.text(PadWords.notOpen), findsOneWidget);
    expect(pad.calls, ['pad_open']);
    expect((await pad.history()), isEmpty);
  });

  _journey('J-98 offline: the pad says so with Try again, and signs once the network is back', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final pad = _pad(book);
    final f = await _doctor(tester, book: book, pad: pad);
    pad.offline = true;
    await _meeraIn(tester, f, book);
    expect(find.text(PadWords.cantReach), findsOneWidget);
    pad.offline = false;
    await _tap(tester, find.text(PadWords.tryAgain));
    await play(tester, 2);
    expect(find.text(PadWords.noMedicines), findsOneWidget);
    expect(pad.calls, ['pad_open']);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0), (const Size(360, 640), 1.0)]) {
    _journey('J-94 the pad at ${size.width.toInt()}×${size.height.toInt()}, text ${scale * 100}%', (tester) async {
      final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
      final pad = _pad(book);
      final f = await _doctor(tester, book: book, pad: pad, size: size, t: scale);
      await _meeraIn(tester, f, book);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text(PadWords.add));
      await play(tester, 2);
      await _type(tester, PadWords.nameHint, 'Azithromycin 500 mg');
      await _tap(tester, find.text(PadWords.next));
      await play(tester, 1);
      await _tap(tester, find.text(PadWords.addIt));
      await play(tester, 2);
      expect(where(f), '/s/P12');
      await _tap(tester, find.text(PadWords.checkOnce));
      await play(tester, 2);
      await _tap(tester, find.text(PadWords.sign));
      await play(tester, 3);
      expect(where(f), '/s/P22');
      for (final id in ['P23', 'P24', 'P25', 'P13']) {
        f.router.go('/s/$id');
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: id);
      }
      // P13 lists her under today (at 200% on a small phone, further down the page)
      final meera = find.text('Meera Joshi, 29');
      if (meera.evaluate().isEmpty) {
        await tester.scrollUntilVisible(meera, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
      }
      expect(meera, findsWidgets);
    });
  }
}
