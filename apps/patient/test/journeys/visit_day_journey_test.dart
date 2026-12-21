// Journeys J-25 … J-31: the visit day and Care in the real app, through the production routes, against stand-ins that
// keep the server's rules (FakeBookService, FakePlanService). Today's visit card opens the place live (V6); the desk's
// code checks in once; the line moves on its own; it's your turn; the room; the plan arriving as the doctor writes and
// your plan once signed (V13); running late, moving and cancelling a token; the next morning's question (V21); Care.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart' show RxCopy;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;

import '../support/returning_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) => testWidgets(name, (tester) async {
  final every = LiveVisitDay.every;
  LiveVisitDay.every = const Duration(seconds: 2);
  addTearDown(() => LiveVisitDay.every = every);
  await withClock(_tuesday(), () => body(tester));
});

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

/// Today, 10:45 am in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

/// Tomorrow, 10:45 am: token 8 with Asha Rao.
final _tomorrow1045 = DateTime.utc(2026, 12, 2, 5, 15);

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeBookService book,
  FakePlanService? plan,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    book: book,
    plan: plan ?? FakePlanService(),
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Opens the visit day from Today's own card, as a person would.
Future<void> _toPlace(WidgetTester tester, AppFlow f) async {
  await _tap(tester, find.text('Your place in line'));
  expect(where(f), '/s/V6');
  await play(tester, 1);
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

void main() {
  _journey('J-25 the visit day live: check in with the desk code, the line moves, your turn, the room, the plan '
      'arriving, your plan', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Fever since Saturday')])
      ..queue = (nowSeeing: 6, ahead: 1);
    final plan = FakePlanService();
    final f = await _open(tester, book: book, plan: plan);
    await _toPlace(tester, f);
    expect(find.text('1 ahead of you'), findsOneWidget);
    expect(find.text('Now seeing token 6. Yours is 8.'), findsOneWidget);

    // V3: the desk's code, typed (the camera switches on soon); a wrong one is said in words, nothing changes
    await _tap(tester, find.text(BookCopy.imHere));
    await tester.enterText(find.byType(TextField).last, 'abcd12');
    await _tap(tester, find.text(BookCopy.checkIn));
    expect(find.text(BookCopy.refused('wrong_code')), findsOneWidget);
    expect(book.visits_.single.status, VisitStatus.booked);
    // read the way it was meant: any case, a dash
    await tester.enterText(find.byType(TextField).last, 'raoc-4k');
    await _tap(tester, find.text(BookCopy.checkIn));
    expect(book.visits_.single.status, VisitStatus.checkedIn);
    expect(find.text('Checked in. Your place is live below.'), findsOneWidget);
    expect(find.text(BookCopy.imHere), findsNothing, reason: 'checked in once');

    // the line moves on its own (read every few seconds while it's today and open)
    book.queue = (nowSeeing: 7, ahead: 0);
    await play(tester, 4);
    expect(find.text('You’re next'), findsOneWidget);

    // V10: called
    book.serverSets('visit-1', VisitStatus.called);
    await play(tester, 4);
    expect(find.textContaining('It’s your turn, Priya'), findsOneWidget);
    expect(find.text('Room 2, first floor, Asha Rao'), findsOneWidget);
    await _tap(tester, find.text(BookCopy.goingIn));
    expect(find.text('With Asha Rao'), findsOneWidget);
    expect(find.text('“Fever since Saturday”'), findsOneWidget, reason: 'their words, big, to show the doctor');

    // V11 → V12: the doctor starts and writes; each line arrives as it's added
    book
      ..serverSets('visit-1', VisitStatus.inRoom)
      ..serverPlan('visit-1', 'draft');
    plan.byVisit['visit-1'] = rxOf(items: const [paracetamol]);
    await play(tester, 4);
    expect(find.textContaining('Asha Rao is writing'), findsOneWidget);
    expect(find.text('Paracetamol 650 mg'), findsOneWidget);
    expect(find.text(RxCopy.onlyDoctor('Asha Rao')), findsOneWidget);
    expect(plan.opened, isEmpty, reason: 'a draft is never “opened”');

    // signed: See your plan → V13, in the doctor's words only
    plan.byVisit['visit-1'] = signedPlan();
    book.serverPlan('visit-1', 'signed');
    await play(tester, 4);
    await _tap(tester, find.text(RxCopy.seePlan));
    expect(where(f), '/s/V13');
    await play(tester, 1);
    expect(plan.opened, ['visit-1'], reason: 'opening the signed plan is kept (the doctor sees Opened)');
    expect(find.textContaining(paracetamol.howToRead), findsOneWidget);
    expect(find.textContaining(cetirizine.howToRead), findsOneWidget);
    expect(find.text(RxCopy.dosesOnly('Asha Rao')), findsOneWidget);
    await _visible(tester, find.text('Trouble breathing'));
    await _tap(tester, find.text('Call 108'));
    expect(f.opened.last, Uri(scheme: 'tel', path: '108'));
    await _tap(tester, find.text(RxCopy.heardYes));
    expect(plan.heards, [('visit-1', 'yes')]);
    expect(find.text(RxCopy.heardThanks), findsOneWidget);
  });

  _journey('J-26 running late, then cancel: the doctor is told; cancelled once; Today reads again', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 6, ahead: 1);
    final f = await _open(tester, book: book);
    await _toPlace(tester, f);
    await _tap(tester, find.text(BookCopy.runningLate));
    await _tap(tester, find.text('Tell the doctor'));
    expect(book.visits_.single.runningLate, isTrue);
    expect(find.text(BookCopy.toldLate), findsOneWidget);
    expect(find.text('The doctor knows you’re late'), findsOneWidget);
    expect(find.text(BookCopy.runningLate), findsNothing, reason: 'told once');

    await _tap(tester, find.text(BookCopy.cancel));
    expect(find.text(BookCopy.cancelWhy(book.visits_.single, clock.now())), findsOneWidget);
    await _tap(tester, find.text(BookCopy.yesCancel));
    expect(book.visits_.single.status, VisitStatus.cancelled);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text(BookCopy.cancelled), findsOneWidget);

    await _tap(tester, find.byType(BackCircle), 900);
    expect(where(f), '/s/TODAY');
    await play(tester, 2);
    expect(find.text('Your place in line'), findsNothing, reason: 'the cancelled token left Today');
  });

  _journey('J-27 a token tomorrow, from Care: moved to another free token of the same doctor', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _tomorrow1045, token: 8)]);
    final f = await _open(tester, book: book);
    f.router.push(Routes.visits);
    await play(tester, 2);
    expect(where(f), '/s/CARE', reason: 'the old Care route opens Porcelain Care in the real app');
    expect(find.textContaining('Token 8, Tomorrow'), findsOneWidget);
    await _tap(tester, find.text('Your token'));
    expect(where(f), '/s/V6');
    await play(tester, 1);
    expect(find.text('Token 8'), findsWidgets);
    expect(find.text('Be there by 10:30 am'), findsOneWidget);
    expect(find.text(BookCopy.imHere), findsNothing, reason: 'check in only on the day');

    await _tap(tester, find.text(BookCopy.change));
    expect(where(f), '/s/MOVE');
    await play(tester, 1);
    expect(find.text('8 · 10:45 am'), findsNothing, reason: 'its own token isn’t offered');
    await _tap(tester, find.text('9 · 11:00 am'));
    final move = find.textContaining('Move to');
    expect(move, findsOneWidget);
    await _tap(tester, move, 900);
    expect(book.visits_.single.token, 9);
    expect(where(f), '/s/V6');
    expect(find.text('Moved. Your new token is below.'), findsOneWidget);
    expect(find.text('Token 9'), findsWidgets);
  });

  _journey('J-28 Care: the next morning’s question waits; Worse says 108 first and books an earlier visit', (
    tester,
  ) async {
    final seen = visitOf(kiranDesai(), DateTime.utc(2026, 11, 30, 12), id: 'visit-0', status: VisitStatus.done);
    final book = FakeBookService(visits: [seen]);
    final plan = FakePlanService(
      checkins_: const [Checkin(visitId: 'visit-0', doctor: 'Kiran Desai', doctorId: 'doc-kiran')],
    );
    final f = await _open(tester, book: book, plan: plan);
    f.router.push('/s/CARE');
    await play(tester, 2);
    expect(find.text(RxCopy.checkinCard('Kiran Desai')), findsOneWidget);
    await _visible(tester, find.text('Past visits'));
    expect(find.textContaining('Kiran Desai · '), findsWidgets);

    await _tap(tester, find.text('Answer'));
    expect(where(f), '/s/V21');
    await play(tester, 1);
    expect(find.text('How are you feeling, Priya?'), findsOneWidget);
    await _tap(tester, find.text(RxCopy.worse));
    expect(plan.answers, [('visit-0', 'worse')]);
    expect(find.text(RxCopy.thanksWorse('Kiran Desai')), findsOneWidget);
    await _tap(tester, find.text(RxCopy.call108));
    expect(f.opened.last, Uri(scheme: 'tel', path: '108'));
    await _tap(tester, find.text(RxCopy.bookEarlier));
    expect(where(f), '/s/F5');
    await play(tester, 1);
    expect(find.text('Kiran Desai'), findsWidgets);
  });

  _journey('J-29 the account can’t be reached: the place stays with when it was read; Care says Try again', (
    tester,
  ) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 6, ahead: 1);
    final f = await _open(tester, book: book);
    await _toPlace(tester, f);
    book.unreachable = true;
    await play(tester, 4);
    expect(find.text('1 ahead of you'), findsOneWidget, reason: 'the last good read stays');
    expect(find.textContaining('Can’t reach ApneDoctors. Showing your place as of'), findsOneWidget);
    book.unreachable = false;
    await play(tester, 4);
    expect(find.textContaining('Can’t reach ApneDoctors'), findsNothing);

    book.unreachable = true;
    f.router.push('/s/CARE');
    await play(tester, 2);
    expect(find.text(BookCopy.tryAgain), findsOneWidget);
    expect(find.text('Asha Rao'), findsNothing, reason: 'never a sample in its place');
    book.unreachable = false;
    await _tap(tester, find.text(BookCopy.tryAgain));
    await play(tester, 1);
    expect(find.text('Your doctors'), findsOneWidget);
  });

  _journey('J-30 sharing for today, once checked in: asked once, nothing pre-chosen, kept', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, status: VisitStatus.checkedIn)])
      ..queue = (nowSeeing: 6, ahead: 1);
    final plan = FakePlanService();
    final f = await _open(tester, book: book, plan: plan);
    await _toPlace(tester, f);
    expect(find.text('Asha Rao would like to prepare'), findsOneWidget);
    expect(find.text(RxCopy.shareNo), findsOneWidget);
    await _tap(tester, find.text(RxCopy.shareYes));
    expect(plan.shares, [('visit-1', true)]);
    expect(find.text(RxCopy.shared), findsOneWidget);
    expect(find.text('Asha Rao would like to prepare'), findsNothing, reason: 'asked once');
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    _journey('J-31 the visit day, the room, your plan and Care at ${size.width.toInt()}x${size.height.toInt()}, '
        'text ${scale * 100}%: nothing overflows', (tester) async {
      final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Fever since Saturday')])
        ..queue = (nowSeeing: 6, ahead: 1);
      final plan = FakePlanService(byVisit: {'visit-1': signedPlan()});
      final f = await _open(tester, book: book, plan: plan, size: size, textScale: scale);
      await _toPlace(tester, f);
      expect(tester.takeException(), isNull);
      book
        ..serverSets('visit-1', VisitStatus.inRoom)
        ..serverPlan('visit-1', 'signed');
      await play(tester, 4);
      expect(find.text('With Asha Rao'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text(RxCopy.seePlan));
      await play(tester, 1);
      expect(where(f), '/s/V13');
      expect(tester.takeException(), isNull);
      f.router.push('/s/CARE');
      await play(tester, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
