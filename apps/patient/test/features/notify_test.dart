import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/features/card/card.dart' show cardServiceProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/screens/atlas.dart' show atlasRoutes;
import 'package:apnedoctors/screens/patient/p1_notifications.dart' show NotificationsFlow;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/card_driver.dart' show FakeCardService;
import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/notify_driver.dart';

/// GS8 notifications (docs/product/specs/getting-in.md, GI-100..GI-112).
void main() {
  setUpAll(loadAppFonts);

  bool onLock(String text) => find.text(text).evaluate().isNotEmpty;

  test('GI-104 every kind is on by default, quiet nights too; a kind turns off and on', () {
    const c = NotifyChoices();
    expect([for (final k in NotifyKind.values) c.allows(k)], [true, true, true, true]);
    expect(c.quietNights, isTrue);
    final off = c.toggled(NotifyKind.family);
    expect((off.allows(NotifyKind.family), off.allows(NotifyKind.visits)), (false, true));
    expect(off.toggled(NotifyKind.family).allows(NotifyKind.family), isTrue);
    expect(c.withQuiet(false).params(osAllowed: true), {
      'visits': true,
      'medicines': true,
      'family': true,
      'handled': true,
      'quiet_nights': false,
      'os_allowed': true,
    });
  });

  test('GI-105 the lock screen never names a medicine or a private topic', () {
    for (final k in NotifyKind.values) {
      expect(
        k.example.toLowerCase(),
        isNot(matches(RegExp(r'period|pregnan|tablet|mg\b|paracetamol'))),
        reason: k.name,
      );
    }
    expect(NotifyCopy.private, 'A note for you.');
  });

  testWidgets('GI-106 the lock screen shows the real time in India and the private tap', (tester) async {
    await pumpNotify(tester);
    expect(find.text('9:41'), findsOneWidget); // 16:11 UTC
    expect(find.text('Sunday, 29 November'), findsOneWidget);
    expect(onLock(NotifyCopy.private), isTrue);
    expect(find.bySemanticsLabel(RegExp('^Your lock screen. Taps for visits and doctors')), findsOneWidget);
  });

  testWidgets('GI-107 turning a kind off takes its taps off the lock screen at once', (tester) async {
    await pumpNotify(tester);
    expect(onLock(NotifyKind.family.example), isTrue);
    await tapNotify(tester, find.bySemanticsLabel(NotifyKind.family.label));
    expect(onLock(NotifyKind.family.example), isFalse);
    expect(
      tester.getSemantics(find.bySemanticsLabel(NotifyKind.family.label)).flagsCollection.isToggled,
      Tristate.isFalse,
    );
    expect(onLock(NotifyCopy.private), isTrue); // the private one stays, saying nothing
  });

  testWidgets('GI-100 turn on: the phone is asked, the choices saved, setup done, a welcome lands', (tester) async {
    final r = await pumpNotify(tester);
    await tapNotify(tester, find.bySemanticsLabel(NotifyKind.handled.label));
    await tapNotify(tester, find.bySemanticsLabel(RegExp('^${NotifyCopy.quiet}')));
    await tapNotify(tester, find.text(NotifyCopy.turnOn), const Duration(milliseconds: 1500));
    expect(r.asked, [1]);
    final (c, allowed) = r.service.saved.single;
    expect((c.handled, c.quietNights, c.visits, allowed), (false, false, true, true));
    expect(r.store.onboardingStep, 'done');
    expect(find.text(NotifyCopy.welcome('Priya')), findsOneWidget);
    expect(find.text(NotifyCopy.allowedLine), findsOneWidget);
    await tapNotify(tester, find.text(NotifyCopy.next));
    expect(r.done, ['done']);
  });

  testWidgets('GI-108 the phone says no: setup still finishes, and she is told how to turn them on', (tester) async {
    final r = await pumpNotify(tester, phoneSaysYes: false);
    await tapNotify(tester, find.text(NotifyCopy.turnOn), const Duration(milliseconds: 1500));
    expect(r.service.saved.single.$2, isFalse);
    expect(find.text(NotifyCopy.declinedLine), findsOneWidget);
  });

  testWidgets('GI-101 not now never asks the phone and still finishes setup', (tester) async {
    final r = await pumpNotify(tester);
    await tapNotify(tester, find.text(NotifyCopy.notNow), const Duration(milliseconds: 1500));
    expect(r.asked, isEmpty);
    expect(r.service.saved.single.$2, isFalse);
    expect(r.store.onboardingStep, 'done');
    expect(find.text(NotifyCopy.skippedLine), findsOneWidget);
  });

  testWidgets('GI-109 not saved: plain words, setup stays, try again', (tester) async {
    final r = await pumpNotify(tester, service: FakeNotifyService(result: const NotifyFailed(NotifyCopy.notSaved)));
    await tapNotify(tester, find.text(NotifyCopy.turnOn));
    expect(find.text(NotifyCopy.notSaved), findsOneWidget);
    expect(r.store.onboardingStep, isNull);
    expect(find.text(NotifyCopy.turnOn), findsOneWidget);
  });

  testWidgets('GI-110 a quick double tap asks once', (tester) async {
    final r = await pumpNotify(tester);
    await tester.tap(find.text(NotifyCopy.turnOn));
    await tester.tap(find.text(NotifyCopy.turnOn), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(r.asked, [1]);
    expect(r.service.saved, hasLength(1));
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('GI-111 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpNotify(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        await tapNotify(tester, find.text(NotifyCopy.turnOn), const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('GI-112 reduced motion: the taps are simply there, nothing keeps ticking', (tester) async {
    await pumpNotify(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the taps drop in with motion on', (tester) async {
    await pumpNotify(tester, reduced: false);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('GI-103 reopened with notifications next: back on the screen this phone reached (G16)', (tester) async {
    setPhone(tester, const Size(390, 844));
    resetLaunchRestore();
    final r = GoRouter(
      redirect: restoreOnLaunch,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        ...atlasRoutes(),
      ],
    );
    await tester.pumpWidget(
      phone(
        ApneDoctorsApp(routerConfig: r),
        reducedMotion: true,
        overrides: [
          signedInProvider.overrideWithValue(true),
          launchStoreProvider.overrideWithValue(
            MemoryLaunchStore()
              ..onboardingStep = 'notifications'
              ..savedBasics = jsonEncode({'first': 'Meera', 'gender': 'woman', 'teen': true})
              ..setupDraft = jsonEncode({'at': 'G16'}),
          ),
          cardServiceProvider.overrideWithValue(FakeCardService()),
          notifyServiceProvider.overrideWithValue(FakeNotifyService()),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(r.state.matchedLocation, '/s/G16');
    expect(find.byType(NotificationsFlow), findsOneWidget);
  });
}
