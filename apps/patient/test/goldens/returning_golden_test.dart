// The returning person: Welcome back (and its banner), Sign in, its code, Opening your account when it can't be
// reached, on hold, set to be deleted, You, and Today's two lines; at 360x640 and 390x844, text 100% and 200% (GI-60,
// GI-119). Reduced motion, so every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/today/today.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];
const _priya = Remembered(first: 'Priya', national: '9876543210');

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = '{"first":"Priya","gender":"woman","teen":false,"space":"her"}';

final Map<String, _Setup> _states = {
  'welcome_back': (tester, size, scale, key) async {
    await pumpFlow(tester, remembered: _priya, size: size, textScale: scale, key: key);
    await play(tester, 2);
  },
  'welcome_back_safety': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      remembered: _priya,
      extra: const WelcomeArrival(signedOutForSafety: true),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
  'sign_in': (tester, size, scale, key) async {
    await pumpFlow(tester, initial: Routes.signIn, size: size, textScale: scale, key: key);
    await play(tester, 2);
  },
  'sign_in_code': (tester, size, scale, key) async {
    final store = MemoryLaunchStore()
      ..openedBefore = true
      ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), signIn: true);
    await pumpFlow(tester, initial: Routes.code, store: store, size: size, textScale: scale, key: key);
    await play(tester, 2);
  },
  'opening_failed': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.opening,
      account: FakeAccountService(answer: const AccountUnreachable()),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
  'on_hold': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.onHold,
      extra: const OnHoldArrival('Several reports to check, so a person is looking at them.'),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
  'deletion': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.deletion,
      extra: DateTime.utc(2026, 12, 12, 6),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
  'you': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.today,
      store: _done(),
      remembered: _priya,
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
    await tester.tap(find.bySemanticsLabel(TodayCopy.you));
    await play(tester, 1);
  },
  'today_already_had': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.today,
      extra: const TodayArrival(alreadyHad: true),
      store: _done(),
      remembered: _priya,
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
  'today_offline': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      restore: true,
      signedIn: true,
      store: _done(),
      account: FakeAccountService(answer: const AccountUnreachable()),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('returning ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('returning/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
