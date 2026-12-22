// INS1, cashless approval (plan/deep/09-sos-insurance-mind-companion.md): exactly what goes and to whom, nothing sent
// without the yes, the insurer's hour counted down (IRDAI: a cashless request decided within an hour), past the hour,
// and a refusal with the insurer's own words, the clause, paying and claiming back, and the way to appeal (INS-02).
// INS2, your claim in progress: three yeses never skipped (the papers, the form line by line, the send), a missing
// paper asked for from the hospital or you (INS-01), the amount exactly the bill's, a pack you send yourself where
// NHCX can't take it, and two policies chosen in order (INS-03).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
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

  // ---------------------------------------------------------------------------------------------------------- INS2

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label)).onPressed != null;

  Future<void> tickAll(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      final f = find.bySemanticsLabel(RegExp(r'^(Patient|Policy|Hospital|In hospital|Dr .* wrote|Amount claimed):'));
      await tester.ensureVisible(f.at(i));
      await tester.pumpAndSettle();
      await tester.tap(f.at(i));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('INS2-01: nothing goes without each of the three yeses, in order', (tester) async {
    final semantics = tester.ensureSemantics();
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(_page(const ClaimInProgress()));
    await tester.pumpAndSettle();

    // the papers: no yes until all six are in
    expect(find.text(ClaimWords.gatherTitle), findsOneWidget);
    expect(find.text(ClaimWords.ofSix(4)), findsOneWidget);
    expect(enabled(tester, ClaimWords.papersRight), isFalse);
    expect(find.text(ClaimWords.yesWhenAll), findsOneWidget);

    // Shalby's desk sends the bill; Ba's ID is added by you
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.justNow), findsOneWidget);
    await _tap(tester, ClaimWords.add);
    expect(find.text(ClaimWords.addedNow), findsOneWidget);
    expect(find.text(ClaimWords.inTitle), findsOneWidget);
    expect(find.text(ClaimWords.ofSix(6)), findsOneWidget);
    expect(enabled(tester, ClaimWords.papersRight), isTrue);

    // a paper opens to what it says, as printed
    await _tap(tester, 'Discharge summary');
    expect(find.text(ClaimWords.asPrinted.toUpperCase()), findsOneWidget);

    // the form: no yes until every line is ticked
    await _tap(tester, ClaimWords.papersRight);
    expect(find.text(ClaimWords.formTitle), findsOneWidget);
    expect(enabled(tester, ClaimWords.formRight), isFalse);
    await tickAll(tester, 6);
    expect(find.text(ClaimWords.checked(6, 6)), findsOneWidget);
    expect(enabled(tester, ClaimWords.formRight), isTrue);

    // the send: through NHCX, then filed
    await _tap(tester, ClaimWords.formRight);
    expect(find.text(ClaimWords.sendTitle(InsSample.insurer)), findsOneWidget);
    expect(find.text(ClaimWords.throughNhcx), findsOneWidget);
    expect(find.text(ClaimWords.filed), findsNothing);
    await _tap(tester, ClaimWords.sendIt(InsSample.insurer));
    expect(find.text(ClaimWords.sentTitle(InsSample.insurer)), findsOneWidget);
    expect(find.text(ClaimWords.claimNo), findsOneWidget);
    expect(find.text(ClaimWords.follow), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('INS2-01: with motion, the sealed pack travels off before it is filed', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const ClaimInProgress(stage: Claim.send), reduced: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ClaimWords.sendIt(InsSample.insurer)));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text(ClaimWords.ready), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.sentTitle(InsSample.insurer)), findsOneWidget);
  });

  testWidgets('INS2-02 (INS-01): a missing paper is asked for from the hospital, with the time, or from you', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(_page(const ClaimInProgress()));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.askedDesk), findsOneWidget);
    expect(find.text(ClaimWords.waiting), findsOneWidget);
    expect(find.text(ClaimWords.idNeeded), findsOneWidget);
    expect(find.text(ClaimWords.add), findsOneWidget);

    // the ID alone isn't enough: the yes still waits for the hospital's bill
    await _tap(tester, ClaimWords.add);
    expect(find.text(ClaimWords.ofSix(5)), findsOneWidget);
    expect(enabled(tester, ClaimWords.papersRight), isFalse);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.waiting), findsNothing);
    expect(enabled(tester, ClaimWords.papersRight), isTrue);
  });

  testWidgets('INS2-03: the amount is the bill’s exactly, every line names its paper, all must be ticked', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(_page(const ClaimInProgress(stage: Claim.form)));
    await tester.pumpAndSettle();
    expect(find.text(ClaimSample.bill), findsOneWidget);
    expect(find.text('the final bill’s total, exactly'), findsOneWidget);
    expect(find.text(ClaimWords.neverDifferent), findsOneWidget);
    for (final from in ['from the policy', 'from Ba’s card', 'from the discharge summary, as written']) {
      expect(find.text(from), findsOneWidget, reason: from);
    }
    await tickAll(tester, 5);
    expect(find.text(ClaimWords.checked(5, 6)), findsOneWidget);
    expect(enabled(tester, ClaimWords.formRight), isFalse);
    await _tap(tester, ClaimWords.formRight);
    expect(find.text(ClaimWords.formTitle), findsOneWidget);
  });

  testWidgets('INS2-04: where NHCX can’t take it, the pack is sent by you and marked sent only when you say', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const ClaimInProgress(stage: Claim.pack)));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.packTitle(InsSample.insurer)), findsOneWidget);
    expect(find.text(ClaimWords.packFile), findsOneWidget);
    expect(find.text(ClaimWords.iSent), findsNothing);
    await _tap(tester, ClaimWords.sharePack);
    expect(find.text(ClaimWords.sharedTitle), findsOneWidget);
    expect(find.text(ClaimWords.sentTitle(InsSample.insurer)), findsNothing);
    await _tap(tester, ClaimWords.iSent);
    expect(find.text(ClaimWords.sentTitle(InsSample.insurer)), findsOneWidget);
    expect(find.textContaining('Sent by you at'), findsOneWidget);
  });

  testWidgets('INS2-05 (INS-03): two policies, nothing chosen until you choose; the second claims the balance', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(_page(const ClaimInProgress(stage: Claim.two)));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.twoTitle), findsOneWidget);
    expect(enabled(tester, ClaimWords.pickOne), isFalse);
    await _tap(tester, ClaimSample.secondPolicy);
    expect(find.text(ClaimWords.first(ClaimSample.second)), findsOneWidget);
    await _tap(tester, ClaimWords.first(ClaimSample.second));
    expect(find.text(ClaimWords.formTitle), findsOneWidget);
    expect(find.text(ClaimWords.formLabel(ClaimSample.second)), findsOneWidget);
    expect(find.text(ClaimSample.secondPolicy), findsOneWidget);
    expect(find.text(ClaimWords.balance(InsSample.insurer)), findsOneWidget);
  });

  testWidgets('INS2: filed says where the answer lands, with no deadline of ours', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_page(const ClaimInProgress(stage: Claim.sent)));
    await tester.pumpAndSettle();
    expect(find.text(ClaimWords.filed), findsOneWidget);
    expect(find.text(ClaimWords.nextLine(InsSample.insurer)), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d+ days')), findsNothing);
  });
}
