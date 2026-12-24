// Journeys J-132 … J-136: tests from a lab in the real app, on its real routes, against one memory lab that keeps the
// deployed migration's rules (`20261224170000_lab_orders`, LB-01–LB-12). The patient sends her doctor's tests to the
// one lab she picks (V13 → M6); the lab checks them in its own words and says plainly what it can't do (L2 →
// L1-order); tubes reach the bench and are checked, results come from the machine as printed and the pathologist signs
// (L3 → L4 → L6-one); a critical value reaches the doctor who asked first, as a red flag with no draft, and her "I've
// seen it" stops the chain (P5 → INBOX); and the lab's screens fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/account/account.dart' show AccountLoaded;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/book/book.dart' show VisitStatus;
import 'package:apnedoctors/features/pad/rx_paper.dart' show RxCopy;
import 'package:apnedoctors/features/partners/lab.dart';
import 'package:apnedoctors/features/partners/lab_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners4_lab.dart' show LabSide;
import 'package:apnedoctors/screens/partners/partners5_lab_results.dart' show LabResultWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;
import 'package:apnedoctors/screens/patient/p3_lab_live.dart' show LabWords;
import 'package:apnedoctors/screens/pro/pro10_lab_inbox.dart' show ProLabWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';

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

/// The page's own scroll (the floating stack is a sideways pager of its own).
final _page = find
    .byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical)
    .first;

/// Scrolls the page until [f] is built and on screen: down first, then back up (it may be above where the page is).
Future<void> _reach(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 70 && f.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(_page, Offset(0, i < 30 ? -200 : 200));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Taps [f] (its last match with [last]: a name can be both a card in the stack and a row), scrolling to it first.
Future<void> _tap(WidgetTester tester, Finder f, {bool last = false, int ms = 700}) async {
  await _reach(tester, f);
  final one = last ? f.last : f.first;
  await tester.ensureVisible(one);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(one);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await _reach(tester, f);
  expect(f, findsWidgets);
}

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: _page, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Today, 10:45 am in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

/// Priya, signed in on her phone, her signed plan from Asha Rao opened (V13); its test is CBC.
Future<AppFlow> _toPlan(WidgetTester tester, MemoryLabService labs) async {
  final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Fever since Saturday')])
    ..queue = (nowSeeing: 6, ahead: 1);
  final plan = FakePlanService(byVisit: {'visit-1': signedPlan()});
  labs.addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', const ['CBC']);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    book: book,
    plan: plan,
    labs: labs,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  await _tap(tester, find.text('Your place in line'));
  await play(tester, 1);
  book
    ..serverSets('visit-1', VisitStatus.inRoom)
    ..serverPlan('visit-1', 'signed');
  await play(tester, 4);
  await _tap(tester, find.text(RxCopy.seePlan));
  await play(tester, 1);
  expect(where(f), '/s/V13');
  return f;
}

/// Rakesh, Pathcare Labs' pathologist, from "where it stands" into the lab's day (L1).
Future<AppFlow> _toLab(
  WidgetTester tester,
  MemoryLabService labs, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'lab'
      ..savedBasics = jsonEncode({'first': 'Rakesh', 'full': 'Rakesh Patel', 'gender': 'man', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-7',
        kind: ProKind.lab,
        status: ProStatus.approved,
        details: {'store_name': 'Pathcare Labs'},
      ),
    ),
    partners: MemoryPartnersService.sample(),
    labs: labs,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/L1');
  expect(find.text('Pathcare Labs'), findsWidgets);
  return f;
}

void main() {
  _journey('J-132 a patient sends her doctor\'s tests to the one lab she picks, at the lab, and sees it sent', (
    tester,
  ) async {
    final labs = MemoryLabService.sample(role: TeamRole.pathologist);
    final f = await _toPlan(tester, labs);
    await _tap(tester, find.text('Book these tests'));
    await play(tester, 2);
    expect(where(f), '/s/M6');
    await _see(tester, find.text('Pathcare Labs'));
    await _tap(tester, find.text('Pathcare Labs'));
    await _tap(tester, find.text(LabWords.next));
    await play(tester, 1);
    await _tap(tester, find.text(LabWords.atLab));
    await _tap(tester, find.text(LabWords.send('Pathcare Labs')));
    await play(tester, 2);
    expect(labs.calls, contains('lab_send'));
    await _see(tester, find.text('Sent for checking'));
    // what went: the test as Dr Asha Rao wrote it, for Priya, at the lab
    final sent = labs.orders.values.where((o) => o.forName == 'Priya Sharma' && o.status == LabStatus.sent).single;
    expect(sent.how, 'lab');
    expect([for (final l in sent.lines) l.written], ['CBC']);
  });

  _journey('J-133 the lab checks an order in its own words, is told plainly what it can\'t do, and takes the rest', (
    tester,
  ) async {
    final labs = MemoryLabService.sample(role: TeamRole.pathologist);
    final f = await _toLab(tester, labs);
    await _tap(tester, find.text('Samples'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/L2');
    await _tap(tester, find.text('Kamla Sharma'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/L1-order');
    // "Thyroid profile" isn't matched; TSH can't be collected at home, so taking it is refused in words
    await _tap(tester, find.text('Thyroid profile'));
    await play(tester, 1);
    await _tap(tester, find.text('TSH'), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(LabSide.accept));
    await play(tester, 1);
    await _see(tester, find.text(LabSide.refusal('not_home')));
    expect(labs.orders['lo-kamla']!.status, LabStatus.sent);
    // the line still reads TSH as picked here; say they can't do it instead, and take the other two
    await _tap(tester, find.text('TSH'));
    await play(tester, 1);
    await _tap(tester, find.text(LabSide.cantDo), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(LabSide.accept));
    await play(tester, 2);
    expect(labs.orders['lo-kamla']!.status, LabStatus.accepted);
    await _see(tester, find.text(LabSide.standsAt(LabStatus.accepted)));
  });

  _journey('J-134 tubes are checked at the bench, results come from the machine as printed, the pathologist signs', (
    tester,
  ) async {
    final labs = MemoryLabService.sample(role: TeamRole.pathologist);
    final f = await _toLab(tester, labs);
    await _tap(tester, find.text('Samples'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text('Meera Iyer'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/L3');
    // both tubes are good
    await _tap(tester, find.text(LabSide.take).first);
    await play(tester, 1);
    await _tap(tester, find.text(LabSide.take).first);
    await play(tester, 1);
    expect(labs.orders['lo-meera']!.status, LabStatus.received);
    await _tap(tester, find.text('Results'));
    await play(tester, 2);
    expect(where(f), '/s/L4');
    await _tap(tester, find.text(LabResultWords.pull));
    await play(tester, 1);
    await _see(tester, find.text(LabResultWords.pulled(2)));
    await _see(tester, find.text('13.1 g/dL'));
    await _tap(tester, find.text(LabResultWords.sign));
    await play(tester, 2);
    expect(where(f), '/s/L6-one');
    await _tap(tester, find.text(LabResultWords.sign), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(LabResultWords.sign), last: true);
    await play(tester, 2);
    expect(labs.orders['lo-meera']!.status, LabStatus.signed);
    expect(labs.calls, containsAll(['lab_receive', 'lab_pull', 'lab_sign']));
    await _back(tester);
  });

  _journey('J-135 a critical value reaches the doctor who asked first, with no draft, and her "seen" stops the chain', (
    tester,
  ) async {
    final labs = MemoryLabService.sample(doctorMe: true);
    final f = await pumpFlow(
      tester,
      restore: true,
      signedIn: true,
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..proKind = 'doctor'
        ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false}),
      porcelainHome: true,
      pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
      doctor: FakeDoctorService(),
      book: FakeBookService(now: bookNow),
      labs: labs,
    );
    await play(tester, 2);
    await _tap(tester, find.text(LiveProWords.yesGo));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    // Needs you, first: Anil's critical value and the reports waiting for her note
    await _see(tester, find.text('${ProLabWords.flag}: Anil Mehta'));
    await _tap(tester, find.text('${ProLabWords.flag}: Anil Mehta'));
    await play(tester, 2);
    expect(where(f), '/s/INBOX');
    expect(find.text(ProLabWords.noDraft), findsWidgets);
    await _tap(tester, find.text(ProLabWords.seen).first);
    await play(tester, 2);
    await _see(tester, find.text(ProLabWords.seenDone));
    final c = labs.criticalsKept['lc-1']!;
    expect(c.ackedName, 'Asha Rao');
    expect(c.log.last.kind, 'seen');
    // the chain stops: nothing moves on however long it waits
    labs.runChain(clock.now().add(const Duration(hours: 2)));
    expect(c.step, 'pathologist');
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-136 the lab\'s work at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'samples, an order, tubes and results', (tester) async {
      final labs = MemoryLabService.sample(role: TeamRole.pathologist);
      final f = await _toLab(tester, labs, size: size, t: scale);
      await _tap(tester, find.text('Samples'), last: true);
      await play(tester, 2);
      expect(where(f), '/s/L2');
      await _tap(tester, find.text('Kamla Sharma'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(LabSide.accept));
      await _back(tester);
      await _tap(tester, find.text('Meera Iyer'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(LabSide.take));
      await _back(tester);
      await _tap(tester, find.text('Anil Mehta'), last: true);
      await play(tester, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
