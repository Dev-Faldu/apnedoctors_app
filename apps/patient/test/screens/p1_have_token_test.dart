// G19, I have a token already (deep 01 G19): the number on the desk's slip, typed onto the slip, matched against the
// tokens given today to this phone's number. Yours: your place, live. Tomorrow's: shown for tomorrow (G19-02). Given
// without a number: a code for the desk to type (G19-01). Linked to another phone: nothing about it is shown, ask the
// desk (G19-03). No such token: said in words, the keypad stays (G19-04). A slip printed 014 is token 14 (G19-05).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_have_token.dart';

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

Future<void> _settle(WidgetTester tester, [int ms = 1600]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _type(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tester.tap(find.byKey(ValueKey('key-${k == '<' ? 'del' : k}')));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _find(WidgetTester tester) async {
  await tester.tap(find.text(TkWords.find));
  await _settle(tester, 2000);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G19 the slip waits for the number; Find with nothing typed says what to do', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken()));
    await _settle(tester);
    expect(find.text(TkWords.title), findsOneWidget);
    expect(find.text(TkWords.slipHead), findsOneWidget);
    expect(find.text(TkWords.matchedTo), findsOneWidget);
    await tester.tap(find.text(TkWords.find));
    await _settle(tester, 600);
    expect(find.text(TkWords.typeFirst), findsOneWidget);
    expect(find.text(TkWords.yoursTitle), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19 yours: the stub becomes your place, live, and the queue moves while you look', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken()));
    await _settle(tester);
    // G19-05 a slip printed 014 is token 14; Delete takes back a slip of the finger.
    await _type(tester, '015<4');
    await _find(tester);
    expect(find.text(TkWords.yoursTitle), findsOneWidget);
    expect(find.text(TkWords.yoursLine), findsOneWidget);
    expect(find.text('Dr Anjali Mehta'), findsOneWidget);
    expect(find.text(TkWords.nowSeeing(11)), findsOneWidget);
    expect(find.text(TkWords.ahead(2)), findsOneWidget);
    expect(find.text(TkWords.about(10, 20)), findsOneWidget);
    expect(find.text(TkWords.whileYouWait), findsOneWidget);
    expect(find.text(TkWords.showPlace), findsOneWidget);
    expect(find.byKey(const ValueKey('key-1')), findsNothing, reason: 'the keypad folds away');

    await tester.pump(const Duration(seconds: 6));
    await _settle(tester, 800);
    expect(find.text(TkWords.nowSeeing(12)), findsOneWidget);
    expect(find.text(TkWords.ahead(1)), findsOneWidget);
    expect(find.text(TkWords.about(5, 10)), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await _settle(tester, 800);
    expect(find.text(TkWords.ahead(0)), findsOneWidget);
    // You're next: the line stops there; your turn is the visit day's to say.
    await tester.pump(const Duration(seconds: 12));
    await _settle(tester, 800);
    expect(find.text(TkWords.nowSeeing(13)), findsOneWidget);
    expect(find.text(TkWords.ahead(0)), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19-02 a token for tomorrow is shown for tomorrow, never as live', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken(at: TkAt.tomorrow)));
    await _settle(tester);
    expect(find.text(TkWords.tomorrowTitle), findsOneWidget);
    expect(find.text(TkWords.tomorrowHead), findsOneWidget);
    expect(find.text(TkWords.tomorrowTime), findsOneWidget);
    expect(find.text(TkWords.goesLive), findsOneWidget);
    expect(find.textContaining('Now seeing'), findsNothing);
    expect(find.text(TkWords.done), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19-01 given without a number: a code to show the desk, and a way back', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken(at: TkAt.claim)));
    await _settle(tester);
    expect(find.text(TkWords.claimTitle), findsOneWidget);
    // Token 7 is on the slip too, so the code's 7 is the second one.
    for (final ch in TkWords.claimCode.split('')) {
      expect(find.text(ch), ch == '7' ? findsNWidgets(2) : findsOneWidget);
    }
    expect(RegExp(r'[0O1I]').hasMatch(TkWords.claimCode), isFalse, reason: 'no look-alike characters');
    expect(find.text(TkWords.waiting), findsOneWidget);
    expect(find.text(TkWords.todayOnly), findsOneWidget);
    await tester.tap(find.text(TkWords.another));
    await _settle(tester);
    expect(find.text(TkWords.title), findsOneWidget);
    expect(find.byKey(const ValueKey('key-1')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19-03 linked to another phone: nothing about that token is shown, ask the desk', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken(at: TkAt.other)));
    await _settle(tester);
    expect(find.text(TkWords.otherTitle), findsOneWidget);
    expect(find.text(TkWords.otherLine), findsOneWidget);
    expect(find.text(TkWords.linked), findsOneWidget);
    expect(find.text(TkWords.nothingShown), findsOneWidget);
    expect(find.text('Dr Anjali Mehta'), findsNothing);
    expect(find.textContaining('Room'), findsNothing);
    expect(find.textContaining('Token time'), findsNothing);
    expect(find.textContaining('Now seeing'), findsNothing);
    expect(find.textContaining('ahead'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19-04 no such token: said in words, the keypad stays, typing again clears it', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken()));
    await _settle(tester);
    await _type(tester, '4123');
    await _find(tester);
    expect(find.text(TkWords.none('412')), findsOneWidget, reason: 'three digits at most');
    expect(find.byKey(const ValueKey('key-1')), findsOneWidget);
    await _type(tester, '<');
    await _settle(tester, 400);
    expect(find.text(TkWords.none('412')), findsNothing);
    expect(find.text(TkWords.line), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19 reduced motion: no band of light, the answer still lands', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HaveToken(), reduced: true));
    await tester.pump();
    await _type(tester, '14');
    await tester.tap(find.text(TkWords.find));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.text(TkWords.yoursTitle), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G19 small phone and large text: the keypad and Find are always reachable', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const HaveToken()));
    await _settle(tester);
    final del = tester.getRect(find.byKey(const ValueKey('key-del')));
    final findTop = tester.getTopLeft(find.text(TkWords.find)).dy;
    expect(del.bottom, lessThan(findTop), reason: 'the keypad sits clear of the button on a small phone');

    await tester.pumpWidget(_page(const HaveToken(), text: 2));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text(TkWords.find), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text(TkWords.find), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
