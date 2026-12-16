// V4, type the hospital code (deep 01 V4): read the way it was meant (any case, spaces and dashes, 0 as O and 1 as I),
// one wrong character offered with the place's name and address and never taken without a yes, an old code says it
// changed, and codes that match nothing in a row wait a minute so they can't be guessed through the app.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_hospital_code.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = false, double text = 1}) => phone(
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
  ],
);

Future<void> _settle(WidgetTester tester, [int ms = 1200]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _type(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(EditableText), code);
  await _settle(tester);
}

void main() {
  setUpAll(loadAppFonts);

  group('reading a code', () {
    test('V4-01 any case, spaces, dashes and dots are read as the code', () {
      expect(readHospitalCode('shal-7k').code, 'SHAL7K');
      expect(readHospitalCode(' Shal 7K ').code, 'SHAL7K');
      expect(readHospitalCode('s.h.a.l.7.k').code, 'SHAL7K');
      expect(readHospitalCode('SHAL7KXYZ').code, 'SHAL7K', reason: 'six at most');
    });

    test('V4-02 0 is read as O and 1 as I, and each is marked', () {
      final r = readHospitalCode('c1ty2m');
      expect(r.code, 'CITY2M');
      expect(r.readDigit, [false, true, false, false, false, false]);
      expect(readHospitalCode('RA0C').code, 'RAOC');
    });

    test('V4-03 one wrong character offers the one place that close, with where it differs', () {
      final r = lookUpHospitalCode('SHAL7X');
      expect(r, isA<HcFix>());
      r as HcFix;
      expect(r.place.name, 'Shalby Hospital');
      expect(r.at, 5);
      expect(r.typed, 'X');
      expect(lookUpHospitalCode('SHAL7K'), isA<HcFound>());
    });

    test('V4-04 two characters off, or nothing close: no guess', () {
      expect(lookUpHospitalCode('SHAX7X'), isA<HcNone>());
      expect(lookUpHospitalCode('QQQQ9P'), isA<HcNone>());
    });

    test('V4-05 an old code says it changed', () {
      expect(lookUpHospitalCode('SHAL2B'), isA<HcOld>());
    });

    test('codes never use 0, O, 1 or I in their last two characters', () {
      for (final p in hcPlaces) {
        expect(RegExp(r'^[A-Z]{4}[A-HJ-NP-Z2-9]{2}$').hasMatch(p.code), isTrue, reason: p.code);
      }
    });
  });

  testWidgets('V4 found: the place rises with its name and address to confirm', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalCode()));
    await _settle(tester);
    expect(find.text(HcWords.title), findsOneWidget);
    expect(find.text(HcWords.yes), findsNothing, reason: 'nothing to confirm yet');
    await _type(tester, 'c1ty-2m');
    expect(find.text(HcWords.readDigits), findsOneWidget);
    expect(find.text(HcWords.found), findsOneWidget);
    expect(find.text('City Clinic'), findsOneWidget);
    expect(find.text('Navrangpura, Ahmedabad'), findsOneWidget);
    expect(find.text(HcWords.yes), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V4-03 one letter off: "Did you mean", the place to confirm, and a way to type again', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalCode()));
    await _settle(tester);
    await _type(tester, 'shal 7x');
    expect(find.bySemanticsLabel(HcWords.didYouMean('SHAL7K')), findsOneWidget);
    expect(find.text('Shalby Hospital'), findsOneWidget);
    expect(find.text('SG Highway, Ahmedabad'), findsOneWidget);
    expect(find.text(HcWords.yesPlace('Shalby Hospital')), findsOneWidget);
    expect(find.text(HcWords.found), findsNothing, reason: 'never changed quietly');
    await tester.tap(find.text(HcWords.again));
    await _settle(tester);
    expect(find.text('Shalby Hospital'), findsNothing);
    expect(find.text(HcWords.line), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V4-04 and V4-05: nothing close, or an old code, said in words', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalCode()));
    await _settle(tester);
    await _type(tester, 'QQQQ9P');
    expect(find.text(HcWords.none('QQQQ9P')), findsOneWidget);
    await _type(tester, 'SHAL2B');
    expect(find.text(HcWords.old), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V4-06 five codes that match nothing in a row: a minute’s wait, then it opens again', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalCode()));
    await _settle(tester);
    for (final code in ['QQQQ9P', 'QQQQ9R', 'QQQQ9S', 'QQQQ9T', 'QQQQ9U']) {
      await _type(tester, code);
    }
    expect(find.text(HcWords.wait(60)), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text(HcWords.wait(30)), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    await _settle(tester, 400);
    expect(find.textContaining('Too many codes'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V4 from the desk: the same code checks you in', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalCode(checkIn: true)));
    await _settle(tester);
    await _type(tester, 'shal7k');
    expect(find.text(HcWords.checkIn), findsOneWidget);
    expect(find.text(HcWords.yes), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V4 large text and reduced motion: no overflow, the answer still lands', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const HospitalCode(at: HcAt.found), text: 2, reduced: true));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text(HcWords.yes), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text(HcWords.yes), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
