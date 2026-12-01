// Fam (wave G, part 2; docs/product/specs/fam.md: FM): invite with a code sent on WhatsApp or as a text; they say yes on
// their own phone with nothing pre-ticked; what you see of them; what they see of you, changed or stopped; "I'm okay";
// who looked.
import 'package:flutter/widgets.dart' show EditableText, Widget;
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/consent/consent_parts.dart' show KpSwitch;
import 'package:apnedoctors/features/fam/fam_screens.dart';

import '../support/fam_driver.dart';
import '../support/fonts.dart';

Widget _home(void Function(String) went) => FamScreen(
  onAdd: () async => went('add'),
  onJoin: () async => went('join'),
  onMember: (l) => went('member ${l.id}'),
  onWhoLooked: () => went('looked'),
);

void main() {
  setUpAll(loadAppFonts);

  test('FM-02 the message sends the code and how to join; nothing about health', () {
    final m = famInviteMessage('WXYZ6789');
    expect(m, contains('WXYZ-6789'));
    expect(m, contains('You choose what I can see'));
  });

  testWidgets('FM-02 invite Papa: his code to send on WhatsApp or as a text', (tester) async {
    final r = await pumpFam(tester, (w) => AddFamScreen(onDone: () => w('done')));
    await famTap(tester, find.text(FamCopy.makeCode));
    expect(find.text(FamCopy.needName), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Papa');
    await famTap(tester, find.text(FamCopy.makeCode));
    expect(r.fam.calls, ['invite Papa father']);
    expect(find.bySemanticsLabel('Code W X Y Z 6 7 8 9'), findsOneWidget);
    await famTap(tester, find.text(FamCopy.sendWhatsApp));
    expect(r.opened.single.host, 'wa.me');
    expect(r.opened.single.queryParameters['text'], famInviteMessage('WXYZ6789'));
    await famTap(tester, find.text(FamCopy.sendText));
    expect(r.opened.last.scheme, 'sms');
  });

  testWidgets('FM-03 on Papa’s phone: the code, who asks, nothing ticked, then he chooses and joins', (tester) async {
    final r = await pumpFam(tester, (w) => JoinFamScreen(onJoined: () => w('joined')));
    await tester.enterText(find.byType(EditableText), 'abcd-2345');
    await tester.pump();
    await famTap(tester, find.text(FamCopy.check));
    expect(r.fam.calls, ['preview ABCD2345']);
    expect(find.text(FamCopy.wantsWhy), findsOneWidget);
    expect(tester.widgetList<KpSwitch>(find.byType(KpSwitch)).map((w) => w.value), everyElement(isFalse));
    await famTap(tester, find.text(FamShare.visits.label));
    await famTap(tester, find.text(FamShare.okay.label));
    await famTap(tester, find.text(FamCopy.join('Priya')));
    expect(r.fam.calls.last, 'join ABCD2345 visits,okay');
    expect(find.text(FamCopy.joined('Priya')), findsOneWidget);
    expect(r.went, ['joined']);
  });

  testWidgets('FM-03 a code that doesn’t work says what to do', (tester) async {
    await pumpFam(tester, (w) => const JoinFamScreen());
    await tester.enterText(find.byType(EditableText), 'ZZZZ9999');
    await tester.pump();
    await famTap(tester, find.text(FamCopy.check));
    expect(find.text(FamCopy.notFound), findsOneWidget);
    expect(famRefusal('not_for_age'), FamCopy.notForAge);
    expect(famRefusal('expired'), FamCopy.codeExpired);
  });

  testWidgets('FM-01 your fam: who you look out for, an invite still open, who looks out for you', (tester) async {
    final r = await pumpFam(
      tester,
      _home,
      fam: FakeFamService(
        lookOutFor: [
          FamLink(
            id: 'l1',
            name: 'Papa',
            relation: FamRelation.father,
            active: true,
            shares: {FamShare.okay, FamShare.visits},
            okayAt: DateTime.utc(2026, 11, 29, 3, 10),
          ),
          const FamLink(id: 'l2', name: 'Ba', relation: FamRelation.grandmother, active: false, code: 'ABCD2345'),
        ],
        lookOutForMe: [
          const FamWatcher(id: 'w1', name: 'Mummy', relation: FamRelation.mother, shares: {FamShare.visits}),
        ],
      ),
    );
    expect(find.textContaining(FamCopy.okaySaid('8:40 am')), findsOneWidget);
    expect(find.textContaining(FamCopy.invited('ABCD2345')), findsOneWidget);
    await famTap(tester, find.text(FamCopy.sendWhatsApp));
    expect(r.opened.single.queryParameters['text'], famInviteMessage('ABCD2345'));
    await famTap(tester, find.text('Papa'));
    expect(r.went, ['member l1']);
  });

  testWidgets('FM-04 what Mummy sees of you: change it, or stop after a yes', (tester) async {
    final r = await pumpFam(
      tester,
      _home,
      fam: FakeFamService(
        lookOutForMe: [
          const FamWatcher(id: 'w1', name: 'Mummy', relation: FamRelation.mother, shares: {FamShare.visits}),
        ],
      ),
    );
    await famTap(tester, find.text('Mummy'));
    await famTap(tester, find.text(FamShare.records.label));
    await famTap(tester, find.text(FamCopy.saveShares));
    expect(r.fam.calls, contains('shares w1 visits,records'));
    await famTap(tester, find.text('Mummy'));
    await famTap(tester, find.text(FamCopy.stop('Mummy')));
    await famTap(tester, find.text(FamCopy.stopYes));
    expect(r.fam.calls, contains('leave w1'));
    expect(find.text('Mummy'), findsNothing);
  });

  testWidgets('FM-05 I’m okay: one tap, then the time you told them', (tester) async {
    final r = await pumpFam(tester, _home, fam: FakeFamService(sharesOkay: true));
    await famTap(tester, find.text(FamCopy.okayButton));
    expect(r.fam.calls, contains('okay'));
    expect(find.text(FamCopy.okayDone('8:40 am')), findsOneWidget);
  });

  testWidgets('FM-05 on Today, only for someone who shares it, until they’ve said it', (tester) async {
    final f = FakeFamService(sharesOkay: true);
    await pumpFam(tester, (w) => const FamOkayCard(), fam: f);
    await famTap(tester, find.text(FamCopy.okayButton));
    expect(find.text(FamCopy.okayDone('8:40 am')), findsOneWidget);
    await pumpFam(tester, (w) => const FamOkayCard(), fam: FakeFamService());
    expect(find.text(FamCopy.okayButton), findsNothing);
  });

  testWidgets('FM-06 what Papa shares, and only that; opening it is in his who looked', (tester) async {
    final r = await pumpFam(
      tester,
      (w) => FamMemberScreen(
        link: const FamLink(id: 'l1', name: 'Papa', relation: FamRelation.father, active: true),
        onStopped: () => w('stopped'),
      ),
      fam: FakeFamService(member_: papaShares()),
    );
    expect(find.textContaining('Dr Anand Mehta'), findsOneWidget);
    expect(find.text('ECG'), findsOneWidget);
    expect(find.text(FamCopy.noMedicines), findsOneWidget);
    expect(find.text(FamCopy.logged), findsOneWidget);
    await famTap(tester, find.text(FamCopy.stopLooking('Papa')));
    await famTap(tester, find.text(FamCopy.stopYes));
    expect(r.fam.calls, contains('leave l1'));
    expect(r.went, ['stopped']);
  });

  testWidgets('FM-07 who looked: each time, by whom, at what', (tester) async {
    await pumpFam(
      tester,
      (w) => const WhoLookedScreen(),
      fam: FakeFamService(
        looked: [Looked(who: 'Priya', what: FamShare.records, at: DateTime.utc(2026, 11, 29, 4, 10))],
      ),
    );
    expect(find.text(FamCopy.lookedLine('Priya', FamShare.records)), findsOneWidget);
    expect(find.text('Today, 9:40 am'), findsOneWidget);
  });

  testWidgets('FM-08 a teen sees that fam is for 18 and over; nothing to add', (tester) async {
    await pumpFam(tester, _home, fam: FakeFamService(teen: true));
    expect(find.text(FamCopy.notForAge), findsOneWidget);
    expect(find.text(FamCopy.add), findsNothing);
  });
}
