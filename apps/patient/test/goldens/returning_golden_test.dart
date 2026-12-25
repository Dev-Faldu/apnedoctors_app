// The returning person: Welcome back (and its banner), Sign in, its code, Opening your account when it can't be
// reached, on hold, set to be deleted, and Today's two lines; at 360x640 and 390x844, text 100% and 200% (GI-60,
// GI-119). Reduced motion, so every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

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
  'signed_out_x12': (tester, size, scale, key) async {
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
  // Sign in itself is in Porcelain now: test/goldens/get_started (signIn_*); its code reopened from a waiting code
  // (G4-02), through the router, in Porcelain too (every state: test/goldens/code)
  'sign_in_code': (tester, size, scale, key) async {
    final store = MemoryLaunchStore()
      ..openedBefore = true
      ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: 'sign_in');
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
  // GI-33: the real Today after Get started found the account already on this number
  'today_already_had': (tester, size, scale, key) async {
    final f = await pumpFlow(
      tester,
      initial: Routes.you,
      store: _done(),
      signedIn: true,
      porcelainHome: true,
      remembered: _priya,
      size: size,
      textScale: scale,
      key: key,
    );
    f.container.read(alreadyHadProvider.notifier).set(true);
    f.router.go(Routes.today);
    await play(tester, 2);
  },
  // GI-11: the real Today when the account can't be reached
  'today_offline': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      restore: true,
      signedIn: true,
      porcelainHome: true,
      store: _done(),
      account: FakeAccountService(answer: const AccountUnreachable()),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
  },
};

/// The real Today writes the day and greets by India's hour: drawn on one fixed morning (Tuesday 1 December 2026,
/// 10:00 am in India), so the pictures never change with the day they're made.
const _fixedMorning = {'today_already_had', 'today_offline'};

Clock _tuesdayMorning() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => DateTime.utc(2026, 12, 1, 4, 30).add(fake.now().difference(start)));
}

/// The pages here already rebuilt in Porcelain.
const _porcelain = {'sign_in_code', 'signed_out_x12', 'today_already_had', 'today_offline'};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('returning ${entry.key} ${_name(size, scale)}', (tester) async {
          // Porcelain's pages float on soft shadows, so they're drawn as they really are
          final porcelain = _porcelain.contains(entry.key);
          if (porcelain) debugDisableShadows = false;
          final key = GlobalKey();
          if (_fixedMorning.contains(entry.key)) {
            await withClock(_tuesdayMorning(), () => entry.value(tester, size, scale, key));
          } else {
            await entry.value(tester, size, scale, key);
          }
          await expectLater(find.byKey(key), matchesGoldenFile('returning/${entry.key}_${_name(size, scale)}.png'));
          debugDisableShadows = true;
        });
      }
    }
  }
}
