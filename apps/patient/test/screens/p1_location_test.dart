// LP, location permission (deep 01 LP): only a square of about 1 km ever leaves the phone, and every spot in it sends
// the same middle; an area or a PIN code typed instead uses no location at all; turned off, it's never asked again on
// its own and typing an area still works; the exact spot is asked only in its own sheet, at a visit (the desk code
// instead) and in SOS (calling 112 never waits).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_location.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = false, double text = 1, List<String>? called}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  reducedMotion: reduced,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
    diallerProvider.overrideWithValue((n) async => called?.add(n)),
  ],
);

Future<void> _settle(WidgetTester tester, [int ms = 2400]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('what leaves the phone', () {
    test('LP-01 every spot in a square sends the same middle, never the spot', () {
      final a = lpSquare(23.0372, 72.5613);
      final b = lpSquare(23.0331, 72.5689);
      expect(a, b, reason: 'two spots in the same square of about 1 km');
      expect(a, (lat: 23.035, lng: 72.565));
      expect(a.lat == 23.0372 || a.lng == 72.5613, isFalse);
      expect(lpSquare(23.0412, 72.5613), isNot(a), reason: 'the next square up');
    });

    test('LP-03 an area by any part of its name, or its PIN code', () {
      expect(lpFind('sat').map((a) => a.name), ['Satellite']);
      expect(lpFind('  NAVRANG ').map((a) => a.name), ['Navrangpura']);
      expect(lpFind('pura').map((a) => a.name), ['Navrangpura'], reason: 'anywhere in the name');
      expect(lpFind('380015').map((a) => a.name), ['Satellite', 'Vastrapur'], reason: 'one PIN, two areas');
      expect(lpFind('3800').length, 5, reason: 'five at most');
      expect(lpFind('xyz'), isEmpty);
      expect(lpFind('').length, 4);
    });
  });

  group('the sheet', () {
    testWidgets('LP-01 the ask names your area, never your spot; allowed, the square takes its name', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const LocationAsk()));
      await _settle(tester);
      expect(find.text(LpWords.askTitle), findsOneWidget);
      expect(find.text('YOUR AREA'), findsOneWidget);
      expect(find.text(LpWords.staysHere), findsOneWidget);

      await tester.tap(find.text(LpWords.allow));
      await _settle(tester);
      expect(find.text(LpWords.nearTitle('Navrangpura')), findsOneWidget);
      expect(find.text(LpWords.aboutArea('Navrangpura')), findsOneWidget);
      expect(find.text(LpWords.nearPhone), findsOneWidget);
      expect(find.text(LpWords.showNearMe), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('LP-03 an area typed instead: no location used', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const LocationAsk()));
      await _settle(tester);
      await tester.tap(find.text(LpWords.typeInstead));
      await _settle(tester, 600);
      expect(find.text(LpWords.areaTitle), findsOneWidget);
      expect(find.text(LpWords.noLocation), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'xyz');
      await tester.pump();
      expect(find.text(LpWords.noMatch('xyz')), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'sat');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('area-Satellite-380015')));
      await _settle(tester);
      expect(find.text(LpWords.nearTitle('Satellite')), findsOneWidget);
      expect(find.text(LpWords.nearTyped('Satellite')), findsOneWidget);
      expect(find.text(LpWords.showNear('Satellite')), findsOneWidget);
      expect(find.text(LpWords.staysHere), findsNothing, reason: 'nothing came from the phone');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('LP-02 turned off: no asking again, an area still works', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const LocationAsk(at: LpAt.off)));
      await _settle(tester);
      expect(find.text(LpWords.offTitle), findsOneWidget);
      expect(find.text(LpWords.allow), findsNothing);
      expect(find.text(LpWords.openSettings), findsOneWidget);
      await tester.tap(find.text(LpWords.typeArea));
      await _settle(tester, 600);
      expect(find.text(LpWords.areaTitle), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('LP-04 the exact spot at a visit is its own ask, with the desk code instead', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const LocationAsk(at: LpAt.exact)));
      await _settle(tester);
      expect(find.text(LpWords.exactTitle), findsOneWidget);
      expect(find.text(LpWords.allowVisit), findsOneWidget);
      expect(find.text(LpWords.deskCode), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('LP-05 in SOS, 112 is one tap and never waits for location', (tester) async {
      setPhone(tester, const Size(390, 844));
      final called = <String>[];
      await tester.pumpWidget(_page(const LocationAsk(at: LpAt.sos), called: called));
      await _settle(tester);
      expect(find.text(LpWords.sosTitle), findsOneWidget);
      expect(find.text(LpWords.sendWithout), findsOneWidget);
      await tester.tap(find.text(LpWords.call112));
      await tester.pump();
      expect(called, ['112']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a small phone at 200% text with reduced motion: settled at once', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const LocationAsk(), reduced: true, text: 2));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('YOUR AREA'), findsOneWidget);
      expect(find.text(LpWords.staysHere), findsOneWidget, reason: 'no waiting for the melt');
      await tester.pumpWidget(const SizedBox());
    });
  });
}
