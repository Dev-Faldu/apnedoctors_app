// J-161 … J-163: the real app through its production routes, on the stand-in account. Today's photo opens Profile on the
// account; the visit's states open the one live visit page; screens whose job a live screen already does open there,
// never the sample world, and never "switches on soon" for something that works.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/kit.dart' show to;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;

import '../support/returning_driver.dart';

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

Future<AppFlow> _open(WidgetTester tester) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  return f;
}

/// Opens [id] the way a button on Today would, and says where it landed.
Future<String> _land(WidgetTester tester, AppFlow f, String id) async {
  to(tester.element(find.byType(TodayHome)), id);
  await play(tester, 2);
  final at = where(f);
  f.router.go('/s/TODAY');
  await play(tester, 2);
  await tester.pump(const Duration(milliseconds: 800)); // a second tap on the same id within 700 ms counts once
  return at;
}

void main() {
  testWidgets('J-161 Today’s photo opens Profile on the account, by name, never the sample person', (tester) async {
    final f = await _open(tester);
    await tester.tap(find.bySemanticsLabel('You'));
    await play(tester, 2);
    expect(where(f), '/s/PF1');
    expect(find.text('Priya Sharma'), findsWidgets);
    expect(find.textContaining('Your medical ID'), findsOneWidget);
  });

  testWidgets('J-162 screens whose job a live screen does open there', (tester) async {
    final f = await _open(tester);
    expect(await _land(tester, f, 'V14'), '/s/MD1');
    expect(await _land(tester, f, 'MD2'), '/s/MD1');
    expect(await _land(tester, f, 'THREAD'), '/s/R1');
    expect(await _land(tester, f, 'R8'), '/s/R8', reason: 'who looked is its own live page now (FL-08)');
    expect(await _land(tester, f, 'T1'), '/s/DISCOVER');
    expect(await _land(tester, f, 'FAMSCAN'), '/s/R4');
    expect(await _land(tester, f, 'F11'), '/s/CARE');
    expect(await _land(tester, f, 'V19'), '/s/CARE');
    expect(await _land(tester, f, 'MISSED'), '/s/FAMHOME');
  });

  testWidgets('J-163 the visit’s states with no visit followed open Care, never a sample visit', (tester) async {
    final f = await _open(tester);
    for (final id in const ['V3', 'X4', 'V10', 'V20', 'DESK', 'F12', 'SUM', 'V18b', 'V16']) {
      expect(await _land(tester, f, id), '/s/CARE', reason: id);
    }
    expect(await _land(tester, f, 'GANG1'), '/soon/GANG1', reason: 'the body’s chat waits for Health Connect');
  });
}
