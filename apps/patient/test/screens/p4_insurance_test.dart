// INS1, cashless approval (plan/deep/09-sos-insurance-mind-companion.md): exactly what goes and to whom, nothing sent
// without the yes, the insurer's hour counted down (IRDAI: a cashless request decided within an hour), past the hour,
// and a refusal with the insurer's own words, the clause, paying and claiming back, and the way to appeal (INS-02).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p4_insurance.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true}) => phone(
  PorcelainScope(mode: PorcelainMode.day, child: child),
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('INS1-01: exactly what goes, and nothing goes without the yes', (tester) async {
    final semantics = tester.ensureSemantics();
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval()));
    await tester.pumpAndSettle();

    expect(find.text(InsWords.checkTitle), findsOneWidget);
    for (final v in [
      InsSample.estimate,
      InsSample.who,
      InsSample.admitted,
      InsSample.doctorWords,
      InsSample.policy,
      InsWords.only,
    ]) {
      expect(find.text(v), findsOneWidget, reason: v);
    }

    // something's wrong holds it: nothing has gone, and there's no send until it's checked again
    await _tap(tester, InsWords.wrong);
    expect(find.text(InsWords.heldTitle), findsOneWidget);
    expect(find.text(InsWords.send), findsNothing);
    await _tap(tester, InsWords.checkAgain);
    expect(find.text(InsWords.send), findsOneWidget);

    // the yes: the request goes and the insurer's hour starts, the whole of it left
    await _tap(tester, InsWords.send);
    expect(find.text(InsWords.waitingTitle), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^60 minutes left of the hour')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('INS1-01: the yes plays the request along its route, then the hour', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval(), reduced: false));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(InsWords.send));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(InsWords.checkTitle), findsOneWidget, reason: 'still on its way');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(InsWords.waitingTitle), findsOneWidget);
  });

  testWidgets('INS1-02: the hour counts down a minute at a time, then it is past the hour', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval(stage: Cashless.waiting)));
    await tester.pumpAndSettle();
    expect(find.text('38'), findsOneWidget);
    expect(find.text(InsWords.due('10:12 am', '11:12 am')), findsOneWidget);
    expect(find.text(InsWords.hourLine), findsOneWidget);

    await tester.pump(const Duration(minutes: 1));
    expect(find.text('37'), findsOneWidget);

    // a fresh request, two minutes before the hour is up
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_page(const CashlessApproval(stage: Cashless.waiting, gone: 58)));
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text(InsWords.lateTitle), findsOneWidget);
  });

  testWidgets('INS1-03: past the hour, the desk chases it and the complaint route is plain', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval(stage: Cashless.late)));
    await tester.pumpAndSettle();
    expect(find.text(InsWords.lateLine), findsOneWidget);

    await _tap(tester, InsWords.complain);
    expect(find.text(InsWords.complainLine), findsOneWidget);
    expect(find.textContaining('Bima Bharosa'), findsOneWidget);

    await _tap(tester, InsWords.chase);
    expect(find.text(InsWords.chasedTitle), findsOneWidget);
    expect(find.text(InsWords.done), findsOneWidget);
  });

  testWidgets('INS1-04 (INS-02): not approved shows their words, the clause, claiming back and appealing', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval(stage: Cashless.refused)));
    await tester.pumpAndSettle();
    expect(find.text(InsWords.noTitle), findsOneWidget);
    expect(find.text(InsSample.refusedNote), findsOneWidget);
    expect(find.text(InsSample.refusedClause), findsOneWidget);
    expect(find.text(InsWords.payBack), findsOneWidget);
    expect(find.text(InsWords.wrongNoSub), findsOneWidget);
    expect(find.textContaining('Insurance Ombudsman'), findsOneWidget);
  });

  testWidgets('INS1: approved shows the amount, their words and the discharge rule', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const CashlessApproval(stage: Cashless.approved)));
    await tester.pumpAndSettle();
    expect(find.text(InsSample.approved), findsOneWidget);
    expect(find.text(InsSample.approvedNote), findsOneWidget);
    expect(find.text(InsWords.dischargeLine), findsOneWidget);
  });
}
