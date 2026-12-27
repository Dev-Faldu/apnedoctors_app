// J-185 … J-189: System in the real app, through its production routes on the stand-in account. Signed out by the
// system (X12) is Welcome back with its calm banner and brings the remembered number to Sign in; a version too old (X13)
// or a pause for planned work (X14), from what the server asks at launch, stop everything until Check again finds it
// over, then the app opens where it was; a link to nowhere (X15) says so with the way back; offline (OFF) from Today's
// offline capsule says what works on this phone and that nothing waits to sync; you're caught up (DONE) opens Discover.
// Help in an emergency is on every one.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/account_flow.dart' show WelcomeArrival;
import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show AppVersion, OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/launch/requirements.dart';
import 'package:apnedoctors/screens/kit.dart' show OfflinePill, to;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p1_welcome_back.dart' show WbWords, WelcomeBack;
import 'package:apnedoctors/screens/patient/p4_system_live.dart';

import '../support/returning_driver.dart';

/// India's clock from bookNow (10:00 am, 1 Dec), running with the test.
Clock _fromBookNow() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_fromBookNow(), () => body(tester)));

const _priya = Remembered(first: 'Priya', national: '9876543210');

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

/// What the server asks, changed by the test between reads.
class _Server {
  AppRequirements? answer;
  int reads = 0;
  Future<AppRequirements?> read() async {
    reads++;
    return answer;
  }
}

Future<AppFlow> _signedIn(
  WidgetTester tester, {
  _Server? server,
  AccountLoad? answer,
  Size size = const Size(390, 844),
  double textScale = 1,
  List<String>? dialled,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    dialled: dialled,
    requirements: server?.read,
    account: FakeAccountService(
      answer: answer ?? AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 3);
  return f;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await play(tester, 2);
}

void main() {
  _journey('J-185 signed out by the system: X12 is Welcome back with its banner; a code brings the remembered number', (
    tester,
  ) async {
    final f = await pumpFlow(tester, remembered: _priya, extra: const WelcomeArrival(signedOutForSafety: true));
    await play(tester, 2);
    expect(find.byType(WelcomeBack), findsOneWidget, reason: 'X12 is Welcome back (G5) with its banner, 6d');
    expect(find.text(WbWords.title('Priya')), findsOneWidget);
    expect(find.text(WbWords.ended), findsOneWidget);
    expect(find.text(_priya.masked), findsOneWidget);
    expect(find.text(WbWords.hidden), findsOneWidget, reason: 'nothing about their health on a signed-out page');
    await _tapText(tester, WbWords.sendCode);
    expect(where(f), Routes.signIn);
    expect(tester.widget<PzNumberScreen>(find.byType(PzNumberScreen)).initialPhone, _priya.national);
    f.router.pop();
    await play(tester, 2);
    await _tapText(tester, WbWords.another);
    expect(where(f), Routes.signIn);
    expect(tester.widget<PzNumberScreen>(find.byType(PzNumberScreen)).initialPhone, isNull);
    f.router.pop();
    await play(tester, 2);
    // Not you? forgets the number on this phone; Welcome again
    await _tapText(tester, WbWords.notYou('Priya'));
    await play(tester, 1);
    await _tapText(tester, WbWords.remove);
    await play(tester, 2);
    expect(f.memory.value, isNull);
    expect(find.byType(WelcomeBack), findsNothing);
  });

  _journey('J-186 a version too old: X13 before anything else, until Check again finds it updated', (tester) async {
    final server = _Server()..answer = const AppRequirements(min: AppVersion(9, 0, 0));
    final f = await _signedIn(tester, server: server);
    expect(where(f), '/s/X13');
    expect(find.text(SystemWords.updateTitle), findsOneWidget);
    expect(find.text(SystemWords.updateWhyAndroid), findsOneWidget);
    expect(find.text(SystemWords.needs('9.0.0')), findsOneWidget);
    expect(f.account.loads, 0, reason: 'nothing about the account is asked while the app is stopped');
    expect(find.text(SystemWords.sos), findsOneWidget);
    expect(find.text(SystemWords.medicalId), findsOneWidget);
    await _tapText(tester, SystemWords.update);
    expect(f.opened.last, Uri.parse(SystemWords.playPage));
    // still too old: it stays
    await _tapText(tester, SystemWords.check);
    expect(where(f), '/s/X13');
    // the server asks for this version or older: the app opens where this phone was
    server.answer = const AppRequirements(min: thisAppVersion);
    await _tapText(tester, SystemWords.check);
    await play(tester, 2);
    expect(where(f), '/s/TODAY');
    expect(server.reads, 3);
  });

  _journey('J-187 paused for planned work: X14 back by its time in India, then the app again', (tester) async {
    final server = _Server()..answer = AppRequirements(pausedUntil: bookNow.add(const Duration(hours: 5, minutes: 30)));
    final dialled = <String>[];
    final f = await _signedIn(tester, server: server, dialled: dialled);
    expect(where(f), '/s/X14');
    expect(find.text(SystemWords.backBy(server.answer!.pausedUntil!, bookNow)), findsOneWidget);
    expect(find.text(SystemWords.pausedWhy), findsOneWidget);
    for (final w in [SystemWords.calls, SystemWords.card, SystemWords.reminders]) {
      expect(find.text(w), findsOneWidget, reason: 'what still works, as rows: $w');
    }
    await _tapText(tester, SystemWords.call112);
    expect(dialled, ['112'], reason: '112 one tap, by the phone’s own dialler');
    server.answer = null; // can't be read, or nothing paused: the app opens
    await _tapText(tester, SystemWords.check);
    await play(tester, 2);
    expect(where(f), '/s/TODAY');
  });

  _journey('J-187b OP0-05 the pause ends while X14 is open: it asks again by itself and opens the app', (tester) async {
    final server = _Server()..answer = AppRequirements(pausedUntil: bookNow.add(const Duration(minutes: 20)));
    final f = await _signedIn(tester, server: server, dialled: <String>[]);
    expect(where(f), '/s/X14');
    // the team stretches the pause to 40 minutes: at the first time it asks again by itself and stays, with the new time
    final later = bookNow.add(const Duration(minutes: 40));
    server.answer = AppRequirements(pausedUntil: later);
    await tester.pump(const Duration(minutes: 21));
    await play(tester, 2);
    expect(where(f), '/s/X14');
    expect(find.text(SystemWords.backBy(later, clock.now())), findsOneWidget);
    // its new time comes: nobody taps anything, and the app opens
    await tester.pump(const Duration(minutes: 20));
    await play(tester, 2);
    expect(where(f), '/s/TODAY');
  });

  _journey('J-188 a link to nowhere: X15 says it didn’t open and nothing changed, then Today', (tester) async {
    final f = await _signedIn(tester);
    expect(where(f), '/s/TODAY');
    f.router.go('/no-such-page');
    await play(tester, 2);
    expect(find.text(SystemWords.wrongTitle), findsOneWidget);
    expect(find.text(SystemWords.wrongWhy), findsOneWidget);
    await _tapText(tester, SystemWords.toToday);
    expect(where(f), '/s/TODAY');
  });

  _journey('J-189 offline: Today’s line opens OFF, what works on this phone; you’re caught up opens Discover', (
    tester,
  ) async {
    final f = await _signedIn(tester, answer: const AccountUnreachable());
    expect(where(f), '/s/TODAY');
    expect(
      find.text('What works offline'),
      findsNothing,
      reason: 'Today looks as it did: the capsule itself opens OFF',
    );
    await tester.tap(find.byType(OfflinePill));
    await play(tester, 2);
    expect(where(f), '/s/OFF');
    expect(find.text(SystemWords.offTitle), findsOneWidget);
    expect(find.text(SystemWords.offNow), findsOneWidget);
    for (final w in [SystemWords.calls, SystemWords.card, SystemWords.reminders, SystemWords.opened]) {
      await tester.scrollUntilVisible(find.text(w), 120, scrollable: find.byType(Scrollable).last);
      expect(find.text(w), findsOneWidget, reason: w);
    }
    await tester.scrollUntilVisible(find.text(SystemWords.needsNet), 120, scrollable: find.byType(Scrollable).last);
    expect(find.text(SystemWords.needsNet), findsOneWidget);
    await _tapText(tester, SystemWords.toToday);
    expect(where(f), '/s/TODAY');
    to(tester.element(find.byType(TodayHome)), 'DONE');
    await play(tester, 2);
    expect(where(f), '/s/DISCOVER');
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    _journey('J-189 OFF and X13 at 200% on ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final f = await _signedIn(tester, answer: const AccountUnreachable(), size: size, textScale: 2);
      f.router.push('/s/OFF');
      await play(tester, 2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text(SystemWords.needsNet), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text(SystemWords.needsNet), findsOneWidget);
      f.router.go('/s/X13');
      await play(tester, 2);
      expect(tester.takeException(), isNull);
      expect(find.text(SystemWords.updateTitle), findsOneWidget);
    });
  }
}
