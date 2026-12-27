// Journeys J-169 … J-171: location in the real app (LP), against FakeBookService and FakeLocation. Sorting places by
// nearest shows what location is for before the phone's own ask; allowed, places sort by how far, worked out on the
// phone (nothing about where you are is sent: find_places takes no location, LP-01); refused or off, never asked again
// on our own, Settings one tap, and an area typed instead filters places by their own city and PIN code, no location
// used (LP-02, LP-03).
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_location.dart' show LpWords;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

Future<AppFlow> _places(
  WidgetTester tester,
  FakeLocation location, {
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: text,
    book: FakeBookService(),
    location: location,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  f.router.push('/s/F1-list');
  await play(tester, 2);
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

double _y(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

void main() {
  _journey(
    'J-169 LP-06 Nearest says what location is for first; Allow asks the phone once and places sort by distance',
    (tester) async {
      final location = FakeLocation(const Here(23.03, 72.56));
      final f = await _places(tester, location);
      // by shortest wait, Desai Skin Care (nobody waiting) comes first
      expect(_y(tester, 'Desai Skin Care') < _y(tester, 'Rao Clinic'), isTrue);
      await _tap(tester, find.text(BookCopy.nearest));
      expect(where(f), '/s/LP');
      expect(find.text(LpWords.askTitle), findsOneWidget);
      expect(find.text(LpWords.liveAskLine), findsOneWidget);
      // nothing behind the sheet is a sample wait
      expect(find.text('10–20 min'), findsNothing);
      expect(location.asked, 0);
      await _tap(tester, find.text(LpWords.allow));
      await play(tester, 2);
      expect(location.asked, 1);
      expect(where(f), '/s/F1-list');
      expect(_y(tester, 'Rao Clinic') < _y(tester, 'Desai Skin Care'), isTrue);
      // asked again by the person, the phone isn't asked twice: where they are is kept on this phone
      await _tap(tester, find.text(BookCopy.shortestWait));
      await _tap(tester, find.text(BookCopy.nearest));
      expect(where(f), '/s/F1-list');
      expect(location.asked, 1);
    },
  );

  _journey('J-170 refused: never asked again on our own; Settings one tap; an area typed instead, no location used', (
    tester,
  ) async {
    final location = FakeLocation();
    final f = await _places(tester, location);
    await _tap(tester, find.text(BookCopy.nearest));
    await _tap(tester, find.text(LpWords.allow));
    expect(find.text(LpWords.offTitle), findsOneWidget);
    await _tap(tester, find.text(LpWords.openSettings));
    expect(location.settingsOpened, 1);
    await _tap(tester, find.text(LpWords.typeArea));
    expect(find.text(LpWords.liveAreaLine), findsOneWidget);
    // the places' own cities and PIN codes, never a sample area
    expect(find.text('Navrangpura'), findsNothing);
    await tester.enterText(find.byType(TextField), '380015');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('380009'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('area-Ahmedabad-380015')));
    await play(tester, 2);
    expect(where(f), '/s/F1-list');
    expect(find.text(BookCopy.inArea('Ahmedabad', '380015')), findsOneWidget);
    expect(find.text('Desai Skin Care'), findsOneWidget);
    expect(find.text('Rao Clinic'), findsNothing);
    expect(location.asked, 1);
    await _tap(tester, find.text(BookCopy.everywhere));
    expect(find.text('Rao Clinic'), findsOneWidget);
  });

  _journey('J-171 LP at 200% text on both phone sizes', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final f = await _places(tester, FakeLocation(), size: size, text: 2);
      await _tap(tester, find.text(BookCopy.nearest));
      expect(where(f), '/s/LP');
      await _tap(tester, find.text(LpWords.typeInstead));
      expect(find.text(LpWords.areaTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
