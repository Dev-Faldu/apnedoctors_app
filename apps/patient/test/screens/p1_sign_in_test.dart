// G6, Sign in (deep 01 G6): it never says whether a number has an account before the code, so someone typing another
// person's number learns nothing (G6-01). Once the code proves the number, a number with no account is told kindly and
// carries on into setup at the name, the number and code done (G6-03); not finished, it's forgotten after a day (G6-02).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p1_sign_in.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _wrap(WidgetBuilder b) => phone(
  Navigator(
    key: UniqueKey(),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: PorcelainMode.day,
        child: Builder(builder: b),
      ),
    ),
  ),
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

Widget _screen(String id) => _wrap(allScreens.firstWhere((s) => s.id == id).build);

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G6 Sign in has its own words and a way to Get started', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G6'));
    await _wait(tester, 1200);
    expect(find.text('Good to see you again.'), findsOneWidget);
    expect(find.textContaining('Get started', findRichText: true), findsWidgets);
  });

  testWidgets('G6-01 before the code, nothing says whether the number has an account', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G6-code'));
    await _wait(tester, 1200);
    // the same line every number gets, account or not
    expect(find.textContaining('Sent to +91 91234 56780.', findRichText: true), findsOneWidget);
    expect(find.textContaining('No account', findRichText: true), findsNothing);
    expect(find.textContaining('one step in', findRichText: true), findsNothing);
  });

  testWidgets('G6-03 after the code, a number with no account is told kindly, its pass already started', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    var setUp = 0;
    var another = 0;
    await tester.pumpWidget(
      _wrap(
        (_) => NoAccountYet(phone: const PhoneOk('9123456780'), onSetUp: () => setUp++, onAnother: () => another++),
      ),
    );
    await _wait(tester, 3600);
    expect(find.text(NoAccountWords.title), findsOneWidget);
    expect(find.text(NoAccountWords.line), findsOneWidget);
    expect(find.text('+91 91234 56780'), findsOneWidget);
    expect(find.text('Checked'), findsOneWidget);
    // G6-02: said plainly, not finished, it isn't kept.
    expect(find.text('Not now? We forget this number after a day.'), findsOneWidget);
    await tester.tap(find.text('Set one up'));
    expect(setUp, 1);
    await tester.tap(find.text('Use another number'));
    expect(another, 1);
  });

  testWidgets('G6-03 with reduced motion the pass is filled in at once', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(
      phone(
        PorcelainScope(
          mode: PorcelainMode.day,
          child: const NoAccountYet(phone: PhoneOk('9123456780')),
        ),
        reducedMotion: true,
      ),
    );
    await tester.pump();
    expect(find.text('+91 91234 56780'), findsOneWidget);
    expect(find.text('Checked'), findsOneWidget);
  });
}
