// G5, Welcome back (deep 01 G5, Porcelain 6a): your face or fingerprint is the key; nothing about your health shows
// before it; what changed while you were away is a count on Today, never on this page. G5-01 fingerprints changed and
// G5-02 none set up send a code; the session ended says so calmly; G5-03 an account on hold is said only after the
// unlock.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p1_welcome_back.dart';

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

/// Words that would tell someone holding the phone about Priya's health.
const _private = ['dose', 'report', 'blood test', 'Dr ', 'Amoxicillin', 'refill', 'new thing'];

void _nothingPrivate() {
  for (final w in _private) {
    expect(find.textContaining(w, findRichText: true), findsNothing, reason: '"$w" must not show before the unlock');
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G5 the key: a name, a masked number and a lock; nothing about your health, no count', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5'));
    await _wait(tester, 1500);
    expect(find.text('Welcome back, Priya'), findsOneWidget);
    expect(find.text('+91 98••• ••210'), findsOneWidget);
    expect(find.text(WbWords.hidden), findsOneWidget);
    expect(find.text('Continue with fingerprint'), findsOneWidget);
    expect(find.text('Use my phone number'), findsOneWidget);
    expect(find.text('Not Priya?'), findsOneWidget);
    _nothingPrivate();

    await tester.tap(find.text('Continue with fingerprint'));
    await _wait(tester, 1500);
    expect(find.text(WbWords.itsYou), findsOneWidget);
    _nothingPrivate();
  });

  testWidgets('G5 on an iPhone the key is Face ID', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_wrap((_) => const WelcomeBack(face: true)));
    await _wait(tester, 1200);
    expect(find.text('Continue with Face ID'), findsOneWidget);
  });

  testWidgets('G5 Not Priya? removes this account from the phone or uses another', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5'));
    await _wait(tester, 1200);
    await tester.tap(find.text('Not Priya?'));
    await _wait(tester, 1000);
    expect(find.text(WbWords.removeLine), findsOneWidget);
    expect(find.text('Remove from this phone'), findsOneWidget);
    expect(find.text('Use another account'), findsOneWidget);
  });

  testWidgets('G5-01 the phone’s fingerprints changed: a code this once, no key', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5-changed'));
    await _wait(tester, 1200);
    expect(find.text('Your phone’s fingerprints changed, so we’ll send a code this once.'), findsOneWidget);
    expect(find.text('Send me a code'), findsOneWidget);
    expect(find.text('Continue with fingerprint'), findsNothing);
    _nothingPrivate();
  });

  testWidgets('G5-02 nothing set up to unlock with: a code', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5-none'));
    await _wait(tester, 1200);
    expect(find.text('There’s no fingerprint on this phone, so we’ll send a code.'), findsOneWidget);
    expect(find.text('Send me a code'), findsOneWidget);
    await tester.pumpWidget(_wrap((_) => const WelcomeBack(at: WbAt.none, face: true)));
    await _wait(tester, 1200);
    expect(find.text('Face ID isn’t set up on this phone, so we’ll send a code.'), findsOneWidget);
  });

  testWidgets('G5 signed out by the system: a calm banner and a code, never an error', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5-ended'));
    await _wait(tester, 1200);
    expect(find.text('You were signed out to keep things safe'), findsOneWidget);
    expect(find.text('Send me a code'), findsOneWidget);
    expect(find.text('Welcome back, Priya'), findsOneWidget);
    _nothingPrivate();
  });

  testWidgets('G5-03 an account on hold is said only after the unlock', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('G5-hold'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Your account is on hold'), findsNothing);
    expect(find.text('Welcome back, Priya'), findsOneWidget);
    await _wait(tester, 3000);
    expect(find.text('Your account is on hold'), findsOneWidget);
    expect(find.text(WbWords.holdLine), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('In an emergency, call 112'), findsOneWidget);
    expect(find.text(WbWords.itsYou), findsNothing);
  });

  testWidgets('G5 then Today: the count of what changed while you were away, only there', (tester) async {
    setPhone(tester, const Size(390, 1600));
    await tester.pumpWidget(_screen('TODAY-back'));
    await _wait(tester, 2000);
    expect(find.text('3 new things while you were away'), findsOneWidget);
    await tester.pumpWidget(_screen('TODAY'));
    await _wait(tester, 2000);
    expect(find.textContaining('while you were away'), findsNothing);
  });
}
