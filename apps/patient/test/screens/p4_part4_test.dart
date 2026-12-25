// Part 4's rules (plan deep 09 and 10): SOS calls 112 with no AI or network in between (a hold, or a screen reader's
// double tap at once), Tele-MANAS is a direct dial, the organs never sound like a doctor or a diet coach, symptoms step
// back to a real doctor, crisis words leave the chat for the crisis screen, and Free is said when it's right.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p4_gang.dart';
import 'package:apnedoctors/screens/patient/p4_plans_system.dart';
import 'package:apnedoctors/screens/patient/p4_sos.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, List<String> called) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
    diallerProvider.overrideWithValue((n) async => called.add(n)),
  ],
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('SOS1 holding for 3 seconds calls 112; letting go early calls nobody', (tester) async {
    setPhone(tester, const Size(390, 844));
    final called = <String>[];
    await tester.pumpWidget(_page(const SosHoldPage(), called));
    await tester.pump(const Duration(milliseconds: 600));
    final circle = find.bySemanticsLabel('Hold to call 112');
    Future<void> frames(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final early = await tester.startGesture(tester.getCenter(circle));
    await frames(15);
    await early.up();
    await frames(30);
    expect(called, isEmpty);

    final hold = await tester.startGesture(tester.getCenter(circle));
    await frames(36);
    await hold.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(called, ['112']);
    expect(find.text('Calling 112'), findsOneWidget);
    expect(find.text('I’m safe now'), findsOneWidget);
  });

  testWidgets('SOS1 a screen reader’s double tap calls at once; 14416 is one tap below', (tester) async {
    setPhone(tester, const Size(390, 844));
    final handle = tester.ensureSemantics();
    final called = <String>[];
    await tester.pumpWidget(_page(const SosHoldPage(), called));
    await tester.pump(const Duration(milliseconds: 600));
    final node = tester.getSemantics(find.bySemanticsLabel('Hold to call 112'));
    tester.binding.pipelineOwner.semanticsOwner!.performAction(node.id, SemanticsAction.tap);
    await tester.pump(const Duration(milliseconds: 300));
    expect(called, ['112']);
    await tester.tap(find.textContaining('need to talk?'));
    expect(called, ['112', '14416']);
    handle.dispose();
  });

  testWidgets('SOS8 Tele-MANAS is a direct dial, with 112 beside it', (tester) async {
    setPhone(tester, const Size(390, 844));
    final called = <String>[];
    await tester.pumpWidget(_page(const SosTeleManasPage(), called));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Call 14416'));
    await tester.tap(find.text('In danger right now? 112'));
    expect(called, ['14416', '112']);
  });

  test('GANG-01 no organ line names a condition, a medicine, a dose, a diet or a streak', () {
    for (final (_, line) in GangLines.all) {
      expect(gangLineIsClean(line), isTrue, reason: line);
    }
    expect(gangLineIsClean('Take 500 mg tonight'), isFalse);
    expect(gangLineIsClean('Cut 200 calories'), isFalse);
  });

  test('GANG4 symptoms step back to a real doctor; chat about the day doesn’t', () {
    expect(gangHandsOff('my head hurts since morning'), isTrue);
    expect(gangHandsOff('I have a fever'), isTrue);
    expect(gangHandsOff('slept late again lol'), isFalse);
  });

  testWidgets('GANG4 a symptom typed in the chat brings Find care, carrying it to a real doctor', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const GangChatPage(start: 'my head hurts since morning'), []));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('This one’s for a real doctor'), findsOneWidget);
    expect(find.text('Find care'), findsOneWidget);
  });

  test('PL1 Free is said when no plan would save money from your own 90 days', () {
    expect(planSaving(bookingFees: 0, deliveryFees: 0, people: 1).best, 'Free');
    expect(planSaving(bookingFees: 400, deliveryFees: 200, people: 1).best, 'Plus');
    expect(planSaving(bookingFees: 400, deliveryFees: 200, people: 3).best, 'Family');
  });
}
