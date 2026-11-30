// Reviewing partners (docs/product/specs/pro.md, PR6–PR7, PR-23–PR-34, PR-39): the queue, one application, its
// documents and the three decisions, as a reviewer sees them. The server's own rules are tested in
// supabase/tests/test_partner_review.py.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart' show Remembered;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/review/review.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/you/you.dart';

import '../support/fonts.dart';
import '../support/harness.dart' show findParagraph;
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

final waiting = [
  QueueItem(id: 'a1', kind: ProKind.doctor, title: 'Asha Rao', submittedAt: DateTime(2026, 11, 28, 10)),
  QueueItem(
    id: 'a2',
    kind: ProKind.pharmacy,
    title: 'Shree Medicals',
    submittedAt: DateTime(2026, 11, 29, 10),
    checking: Checking.someone,
  ),
  QueueItem(id: 'a3', kind: ProKind.lab, title: 'My own lab', submittedAt: DateTime(2026, 11, 30, 9), own: true),
];

MemoryLaunchStore doneStore() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

final loaded = YouData(
  lastName: 'Shah',
  since: DateTime.utc(2026, 11, 29, 6),
  careSince: DateTime.utc(2026, 11, 29, 6),
  notify: const NotifyChoices(),
  osAllowed: true,
);

Future<AppFlow> openQueue(WidgetTester tester, FakeReviewService review, {Size size = const Size(390, 844)}) async {
  final f = await pumpFlow(
    tester,
    initial: Routes.review,
    store: doneStore(),
    signedIn: true,
    review: review,
    size: size,
  );
  await play(tester, 2);
  return f;
}

Future<void> tapThing(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

Future<void> openAsha(WidgetTester tester, FakeReviewService review) async {
  await openQueue(tester, review);
  await tapThing(tester, find.bySemanticsLabel(RegExp('^Asha Rao')));
}

void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('the queue is read carefully: rows it can\'t read are left out, a missing name says the kind', () {
      final q = queueFrom([
        {'id': 'a', 'kind': 'doctor', 'title': ' Asha Rao ', 'submitted_at': '2026-11-28T10:00:00Z', 'checking': 'you'},
        {'id': 'b', 'kind': 'lab', 'title': '', 'checking': 'someone', 'own': true},
        {'id': 'c', 'kind': 'spaceship'},
        'nonsense',
      ]);
      expect(q.map((i) => (i.id, i.title, i.checking, i.own)).toList(), [
        ('a', 'Asha Rao', Checking.you, false),
        ('b', 'Lab', Checking.someone, true),
      ]);
      expect(queueFrom(null), isEmpty);
    });

    test('an opened application keeps the newest document of each kind, and what was asked before', () {
      final a = openedFrom({
        'id': 'x',
        'kind': 'doctor',
        'details': {'full_name': 'Asha Rao', 'council': 'NMC', 'odd': 3},
        'registration_taken': true,
        'documents': [
          {'kind': 'selfie', 'path': 'u/s.jpg', 'mime': 'image/jpeg', 'bytes': 420000},
          {'kind': 'certificate', 'path': 'u/c.pdf', 'mime': 'application/pdf', 'bytes': 1258291},
        ],
        'history': [
          {
            'action': 'needs_changes',
            'reason': 'Too dark.',
            'fix_fields': ['selfie'],
          },
        ],
      })!;
      expect((a.title, a.details.containsKey('odd'), a.registrationTaken), ('Asha Rao', false, true));
      expect(a.documents.map((d) => d.about).toList(), ['Photo · 411 KB', 'PDF · 1.2 MB']);
      expect(a.history.single.fixFields, ['selfie']);
      expect(openedFrom({'id': 'x', 'kind': 'nope'}), isNull);
    });

    test('"sent" in words', () {
      final now = DateTime(2026, 11, 30, 12);
      expect(ReviewCopy.sent(DateTime(2026, 11, 30, 1), now), 'Sent today');
      expect(ReviewCopy.sent(DateTime(2026, 11, 29, 23), now), 'Sent yesterday');
      expect(ReviewCopy.sent(DateTime(2026, 11, 26), now), 'Sent 4 days ago');
      expect(ReviewCopy.sent(null, now), 'Sent');
    });
  });

  group('the way in', () {
    testWidgets('PR-23 not a reviewer: You has no For the team; a reviewer\'s You does, and it opens the queue', (
      tester,
    ) async {
      Future<void> you(FakeReviewService review) async {
        await pumpFlow(
          tester,
          initial: Routes.today,
          store: doneStore(),
          remembered: const Remembered(first: 'Priya', national: '9876543210'),
          you: FakeYouService(data: loaded),
          review: review,
        );
        await play(tester, 2);
        await tester.tap(find.bySemanticsLabel(TodayCopy.you));
        await play(tester, 2);
      }

      await you(FakeReviewService(reviewer: false));
      expect(find.text(ReviewCopy.forTheTeam, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());

      final review = FakeReviewService(items: waiting);
      await you(review);
      expect(find.text(ReviewCopy.forTheTeam, skipOffstage: false), findsOneWidget);
      await tapThing(tester, find.bySemanticsLabel(RegExp('^${ReviewCopy.entry}')));
      expect(findParagraph(ReviewCopy.queue), findsOneWidget);
      expect(review.queueLoads, 1);
    });
  });

  group('PR6 the queue', () {
    testWidgets('PR-24 oldest first, each with its kind, when it was sent and who has it; PR-27 yours can\'t open', (
      tester,
    ) async {
      final review = FakeReviewService(items: waiting);
      await openQueue(tester, review);
      expect(find.bySemanticsLabel('Asha Rao. Doctor · Sent 2 days ago. New'), findsOneWidget);
      expect(find.bySemanticsLabel('Shree Medicals. Pharmacy · Sent yesterday. Someone’s checking it'), findsOneWidget);
      expect(find.bySemanticsLabel('My own lab. Lab · Sent today. Yours: someone else checks it'), findsOneWidget);
      await tapThing(tester, find.bySemanticsLabel(RegExp('^My own lab')));
      expect(review.opens, isEmpty);
      expect(findParagraph(ReviewCopy.queue), findsOneWidget);
    });

    testWidgets('nobody\'s waiting', (tester) async {
      await openQueue(tester, FakeReviewService());
      expect(findParagraph(ReviewCopy.empty), findsOneWidget);
      expect(find.text(ReviewCopy.emptyLede), findsOneWidget);
    });

    testWidgets('PR-39 the queue can\'t load: it says so, and Try again asks again', (tester) async {
      final review = FakeReviewService(items: waiting, unreachable: true);
      await openQueue(tester, review);
      expect(find.text(ReviewCopy.couldNotLoad), findsOneWidget);
      review.unreachable = false;
      await tapThing(tester, find.text(ReviewCopy.tryAgain));
      expect(find.bySemanticsLabel(RegExp('^Asha Rao')), findsOneWidget);
      expect(review.queueLoads, 2);
    });
  });

  group('PR7 one application', () {
    testWidgets('PR-25 opening it: their card, what they told us, their documents', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      expect(review.opens, ['a1']);
      expect(findParagraph(ReviewCopy.application), findsOneWidget);
      expect(find.bySemanticsLabel('Medical council: Gujarat Medical Council'), findsOneWidget);
      expect(find.bySemanticsLabel('HPR ID: ${ReviewCopy.notGiven}'), findsOneWidget);
      expect(find.bySemanticsLabel('Your registration certificate. PDF · 1.2 MB'), findsOneWidget);
      expect(find.bySemanticsLabel('A selfie. Photo · 411 KB'), findsOneWidget);
    });

    testWidgets('PR-28 a link that can\'t be made says so on the row', (tester) async {
      final review = FakeReviewService(items: waiting, linkWorks: false);
      await openAsha(tester, review);
      await tapThing(tester, find.bySemanticsLabel(RegExp('^A selfie')));
      expect(find.text(ReviewCopy.fileFailed), findsOneWidget);
    });

    testWidgets('a photo document opens inside the app, with Back', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      await tapThing(tester, find.bySemanticsLabel(RegExp('^A selfie')));
      expect(review.links, ['u/selfie.jpg']);
      expect(find.text('A selfie · Asha Rao'), findsOneWidget);
      await tapThing(tester, find.bySemanticsLabel('Back to the application'));
      expect(findParagraph(ReviewCopy.application), findsOneWidget);
    });

    testWidgets('PR-29 approve, confirmed in a sheet: back to the queue with the line, and it\'s gone', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      await tapThing(tester, find.text(ReviewCopy.approve));
      expect(findParagraph(ReviewCopy.approveTitle), findsOneWidget);
      expect(find.text(ReviewCopy.approveWhat(openedDoctor())), findsOneWidget);
      await tapThing(tester, find.text(ReviewCopy.approve).last);
      final d = review.decisions.single;
      expect((d.$1, d.$2, d.$3, d.$4.isEmpty), ('a1', Decision.approve, null, true));
      expect(find.text('Approved. Asha Rao is verified now.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Asha Rao')), findsNothing);
    });

    testWidgets('Not yet closes the sheet and decides nothing', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      await tapThing(tester, find.text(ReviewCopy.approve));
      await tapThing(tester, find.text(ReviewCopy.notYet));
      expect(findParagraph(ReviewCopy.approveTitle), findsNothing);
      expect(review.decisions, isEmpty);
    });

    testWidgets('PR-30 the registration is already verified: warned, and Approve can\'t be pressed', (tester) async {
      final review = FakeReviewService(
        items: waiting,
        opened: openedDoctor(id: 'a1', taken: true),
      );
      await openAsha(tester, review);
      expect(find.text(ReviewCopy.taken), findsOneWidget);
      await tapThing(tester, find.text(ReviewCopy.approve));
      expect(findParagraph(ReviewCopy.approveTitle), findsNothing);
    });

    testWidgets('PR-31 ask for changes: pick what, say why; only then it sends', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      await tapThing(tester, find.text(ReviewCopy.askChanges));
      expect(findParagraph(ReviewCopy.changesTitle), findsOneWidget);
      await tapThing(tester, find.text(ReviewCopy.send));
      expect(find.text(ReviewCopy.pickOne), findsOneWidget);
      await tapThing(tester, find.bySemanticsLabel('A selfie').last);
      await tapThing(tester, find.text(ReviewCopy.send));
      expect(find.text(ReviewCopy.sayWhy), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'The selfie is too dark to match the ID.');
      await tapThing(tester, find.text(ReviewCopy.send));
      final d = review.decisions.single;
      expect((d.$1, d.$2, d.$3), ('a1', Decision.changes, 'The selfie is too dark to match the ID.'));
      expect(d.$4, ['selfie']);
      expect(find.text('Sent back to Asha Rao with what to fix.'), findsOneWidget);
    });

    testWidgets('PR-32 not approved always says why', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      await tapThing(tester, find.text(ReviewCopy.notApproved));
      await tapThing(tester, find.text(ReviewCopy.send));
      expect(find.text(ReviewCopy.sayWhy), findsOneWidget);
      expect(review.decisions, isEmpty);
      await tester.enterText(find.byType(EditableText), 'The council has no record of this number.');
      await tapThing(tester, find.text(ReviewCopy.send));
      expect(review.decisions.single.$2, Decision.reject);
      expect(find.text('Not approved. Asha Rao sees why.'), findsOneWidget);
    });

    testWidgets('PR-33 someone else decided first: back to the queue, saying so', (tester) async {
      final review = FakeReviewService(items: waiting, decideRefusal: 'application_not_open');
      await openAsha(tester, review);
      await tapThing(tester, find.text(ReviewCopy.approve));
      await tapThing(tester, find.text(ReviewCopy.approve).last);
      expect(find.text(ReviewCopy.refused('application_not_open')), findsOneWidget);
      expect(findParagraph(ReviewCopy.queue), findsOneWidget);
    });

    testWidgets('PR-33 already decided when opened: straight back, saying so', (tester) async {
      final review = FakeReviewService(items: waiting, openRefusal: 'application_not_open');
      await openAsha(tester, review);
      expect(find.text(ReviewCopy.refused('application_not_open')), findsOneWidget);
      expect(findParagraph(ReviewCopy.queue), findsOneWidget);
    });

    testWidgets('PR-39 deciding can\'t reach the server: the sheet stays, saying so', (tester) async {
      final review = FakeReviewService(items: waiting);
      await openAsha(tester, review);
      review.unreachable = true;
      await tapThing(tester, find.text(ReviewCopy.approve));
      await tapThing(tester, find.text(ReviewCopy.approve).last);
      expect(find.text(ReviewCopy.failed), findsOneWidget);
      expect(findParagraph(ReviewCopy.approveTitle), findsOneWidget);
    });

    testWidgets('PR-40 every row and decision has words for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await openAsha(tester, FakeReviewService(items: waiting));
      expect(find.bySemanticsLabel(ReviewCopy.approve), findsOneWidget);
      expect(find.bySemanticsLabel(ReviewCopy.askChanges), findsOneWidget);
      expect(find.bySemanticsLabel(ReviewCopy.notApproved), findsOneWidget);
      handle.dispose();
    });
  });
}
