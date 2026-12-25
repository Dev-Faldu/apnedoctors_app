// Journeys J-165 … J-168: a place's code from its desk or poster, typed in the real app and read by the server
// (`place_lookup`, against FakeBookService, which keeps its rules: PC-01 … PC-05). Found, it opens the place's live page
// with its doctors (F2), which is what the hospital landing (G18) shows; one character off is offered, never taken; five
// misses wait; a place nobody can book in the app says so; offline says what to do.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/kit.dart' show to;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p1_hospital_code.dart' show HcWords;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

const _empty = PlaceInfo(
  id: 'place-empty',
  name: 'Navjeevan Nursing Home',
  address: '3 Ring Road',
  city: 'Surat',
  pincode: '395001',
  facilities: [],
);

Future<AppFlow> _today(
  WidgetTester tester,
  FakeBookService book, {
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: text,
    book: book,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _type(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField), code);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  _journey('J-165 from places near you, the code typed any way finds the place, and Yes opens its doctors', (
    tester,
  ) async {
    final book = FakeBookService();
    final f = await _today(tester, book);
    f.router.push('/s/F1-list');
    await play(tester, 2);
    await _tap(tester, find.text(BookCopy.typeCode));
    expect(where(f), '/s/V4');
    await _type(tester, 'raoc-4k');
    // the field reads it the way it was meant before anything is sent
    expect(book.codeLooks, ['RAOC4K']);
    expect(find.text('Rao Clinic'), findsOneWidget);
    expect(find.text(HcWords.bookable(1)), findsOneWidget);
    await _tap(tester, find.text(HcWords.yes));
    expect(where(f), '/s/F2');
    await play(tester, 2);
    expect(find.textContaining('Asha Rao'), findsWidgets);
  });

  _journey('J-166 one character off is offered with the place, never taken; five misses wait; G18 opens V4', (
    tester,
  ) async {
    final book = FakeBookService();
    final f = await _today(tester, book);
    // a poster's landing is its code until posters carry a signed link
    to(tester.element(find.byType(TodayHome)), 'G18');
    await play(tester, 2);
    expect(where(f), '/s/V4');
    await _type(tester, 'RAOC4X');
    expect(find.text(HcWords.didYouMean('RAOC4K')), findsOneWidget);
    expect(find.text(HcWords.yesPlace('Rao Clinic')), findsOneWidget);
    // nobody's place is opened until they say yes
    expect(where(f), '/s/V4');
    await _tap(tester, find.text(HcWords.again));
    for (final c in ['ZZZZ22', 'ZZZZ33', 'ZZZZ44', 'ZZZZ55']) {
      await _type(tester, c);
      expect(find.text(HcWords.none(c)), findsOneWidget);
    }
    await _type(tester, 'RAOC4K');
    expect(find.textContaining('Too many codes in a row'), findsOneWidget);
    expect(find.text(HcWords.yes), findsNothing);
  });

  _journey('J-167 a place nobody can book in the app says so, with nothing to tap', (tester) async {
    final book = FakeBookService()..codes['NAVJ7M'] = _empty;
    final f = await _today(tester, book);
    f.router.push('/s/V4');
    await play(tester, 2);
    await _type(tester, 'navj7m');
    expect(find.text('Navjeevan Nursing Home'), findsOneWidget);
    expect(find.text(HcWords.nobody), findsOneWidget);
    expect(find.text(HcWords.yes), findsNothing);
  });

  _journey('J-168 offline says what to do; both phone sizes at 200% text', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final book = FakeBookService()..unreachable = true;
      final f = await _today(tester, book, size: size, text: 2);
      f.router.push('/s/V4');
      await play(tester, 2);
      await _type(tester, 'RAOC4K');
      expect(find.text(HcWords.offline), findsOneWidget);
      book.unreachable = false;
      await _type(tester, 'RAOC4');
      await _type(tester, 'RAOC4K');
      expect(find.text('Rao Clinic'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
