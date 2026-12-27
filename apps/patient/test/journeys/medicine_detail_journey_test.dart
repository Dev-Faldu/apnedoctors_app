// Journeys J-191 … J-194: what a doctor writes in more detail, in the real app, through the production routes,
// against a stand-in that keeps the server's rules (FakeMedsService). Doses in steps show today's step everywhere and
// the change ahead (MD7); eye drops wait the doctor's gap, or the one the person set from what their doctor told them,
// with a reminder on this phone in private words (MD8, MD8-set); an injection takes turns through the doctor's sites,
// never the same twice in a row, marking that moment's dose with Undo (MD9); every page at both sizes, 200% text.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/reminders/reminders.dart';
import 'package:apnedoctors/screens/patient/p3_meds_live.dart';

import '../support/reminders_driver.dart';
import '../support/returning_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

/// Prednisolone each morning after food: 4 tablets for 2 days, 2 for 2, then 1 for 2. Started 3 days ago, so today
/// is step 2's last day and tomorrow the last step begins.
const _pred = RxItem(
  id: 'i-pred',
  name: 'Prednisolone 10 mg',
  amount: 4,
  morning: true,
  food: 'after',
  days: 6,
  steps: [RxStep(4, 2), RxStep(2, 2), RxStep(1, 2)],
);

/// Eye drops morning and night, 5 minutes apart as the doctor wrote.
const _drops = RxItem(
  id: 'i-drop',
  name: 'Moxifloxacin eye drops',
  unit: 'drop',
  amount: 1,
  morning: true,
  night: true,
  days: 5,
  gapSeconds: 300,
);

/// The same drops with no gap written.
const _dropsNoGap = RxItem(
  id: 'i-tear',
  name: 'Carboxymethylcellulose eye drops',
  unit: 'drop',
  amount: 1,
  morning: true,
  days: 5,
);

/// Insulin each morning, taking turns through four sites.
const _insulin = RxItem(
  id: 'i-ins',
  name: 'Insulin glargine',
  unit: 'unit',
  amount: 10,
  morning: true,
  sites: ['belly_left', 'belly_right', 'thigh_left', 'thigh_right'],
);

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeMedsService meds,
  MemoryLaunchStore? store,
  FakeReminderScheduler? reminders,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: store ?? _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    meds: meds,
    reminders: reminders,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  f.router.push(Routes.medicines);
  await play(tester, 2);
  expect(where(f), '/s/MD1');
  expect(find.byType(LiveMedsHome), findsOneWidget);
  return f;
}

/// Scrolls the page down until [f] is built (lists build lazily), at most 40 drags.
Future<void> _reach(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
    await tester.pump();
  }
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  await _reach(tester, f);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  await _reach(tester, f);
  expect(f, findsWidgets);
}

void main() {
  final today = istDay(bookNow);

  _journey('J-191 doses in steps: today’s step on your day and in one medicine, the steps with today’s in ink, and '
      'tomorrow’s change said ahead, with a 7 pm note in private words', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(_pred, daysAgo: 3)]);
    final reminders = FakeReminderScheduler();
    final f = await _open(tester, meds: meds, reminders: reminders);

    // your day: this morning's moment at today's step, and what changes tomorrow
    await _visible(tester, find.text('Prednisolone 10 mg · 2 tablets, as Asha Rao wrote'));
    expect(find.text('From tomorrow: 1 tablet'), findsOneWidget);

    // the evening before, at 7 pm, a note that names nothing (set as the app opened)
    await play(tester, 1);
    final change = reminders.current.where((r) => r.kind == ReminderKind.change).toList();
    expect(change, isNotEmpty);
    expect(change.first.title, ReminderCopy.changeTitle);
    expect('${change.first.title} ${change.first.body}', isNot(contains('Prednisolone')));

    // one medicine → the steps
    // the list says today's step, never the first one's
    await _visible(tester, find.text('Your medicines'));
    await _visible(tester, find.textContaining('2–0–0 · in 3 steps'));
    await _tap(tester, find.text('Prednisolone 10 mg').last);
    expect(where(f), '/s/MD5');
    await play(tester, 1);
    await _tap(tester, find.text('Doses in steps'));
    expect(where(f), '/s/MD7');
    await play(tester, 1);
    expect(find.text(StepCopy.today(2, 3)), findsOneWidget);
    expect(find.text('2 tablets'), findsWidgets);
    expect(find.text(StepCopy.fromTomorrow('1 tablet')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Step 2, 2 tablets, .*, today\$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Step 1, 4 tablets, .*, done\$')), findsOneWidget);
    expect(find.text(StepCopy.follow('Asha Rao')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  _journey('J-192 eye drops: the doctor’s gap from the moment, started after the first drop, a reminder at its end in '
      'private words, then the next drop; the doctor’s gap can’t be changed here', (tester) async {
    final store = _done();
    final reminders = FakeReminderScheduler();
    final meds = FakeMedsService(medicines: [docMed(_drops)]);
    final f = await _open(tester, meds: meds, store: store, reminders: reminders);

    await _tap(tester, find.text('Time the gap between drops'));
    expect(where(f), '/s/MD8');
    await play(tester, 1);
    expect(find.text(GapCopy.readyTitle('5 minutes', 'drop')), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);
    expect(find.textContaining(GapCopy.fromDoctor('Asha Rao')), findsOneWidget);
    expect(find.text(GapCopy.change), findsNothing, reason: 'only Asha Rao changes the gap she wrote');

    await _tap(tester, find.text(GapCopy.start('drop')));
    expect(find.text(GapCopy.waitTitle('drop')), findsOneWidget);
    expect(store.gapAt, isNotNull);
    await play(tester, 1);
    final gap = reminders.current.where((r) => r.kind == ReminderKind.gap).single;
    expect(gap.title, ReminderCopy.gapTitle);
    expect('${gap.title} ${gap.body}', isNot(contains('Moxifloxacin')));

    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^2:5\d$')), findsOneWidget, reason: 'about two minutes gone, never rounded up');
    await tester.pump(const Duration(minutes: 3, seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(GapCopy.doneTitle('drop')), findsOneWidget);
    await _tap(tester, find.text(GapCopy.done('drop')));
    await play(tester, 1);
    expect(where(f), '/s/MD1');
    expect(store.gapAt, isNull, reason: 'done: the reminder goes');
    expect(tester.takeException(), isNull);
  });

  _journey('J-193 drops with no gap written: nothing made up; the person sets the one their doctor told them, kept on '
      'this phone, and it times that', (tester) async {
    final store = _done();
    final meds = FakeMedsService(medicines: [docMed(_dropsNoGap)]);
    final f = await _open(tester, meds: meds, store: store);

    await _visible(tester, find.text('Your medicines'));
    await _tap(tester, find.text('Carboxymethylcellulose eye drops').last);
    expect(where(f), '/s/MD5');
    await play(tester, 1);
    await _tap(tester, find.text('Wait between drops'));
    expect(where(f), '/s/MD8');
    await play(tester, 1);
    expect(find.text(GapCopy.noneTitle), findsOneWidget);
    await _tap(tester, find.text(GapCopy.set));
    expect(where(f), '/s/MD8-set');
    await play(tester, 1);
    await _tap(tester, find.text(GapCopy.save));
    expect(where(f), '/s/MD8-set', reason: 'nothing picked for them, so nothing saves');
    await _tap(tester, find.text('2 minutes'));
    await _tap(tester, find.text(GapCopy.save));
    await play(tester, 1);
    expect(where(f), '/s/MD8');
    expect(jsonDecode(store.medGaps!), {'rx:i-tear': 120});
    expect(find.text(GapCopy.readyTitle('2 minutes', 'drop')), findsOneWidget);
    expect(find.textContaining(GapCopy.fromYou), findsOneWidget);
    expect(find.text(GapCopy.change), findsOneWidget, reason: 'their own gap is theirs to change');
    expect(tester.takeException(), isNull);
  });

  _journey('J-194 an injection: the next of the doctor’s sites from the moment, Given here marks that dose with Undo, '
      'another spot never the last one, and the next turn follows', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(_insulin)]);
    final f = await _open(tester, meds: meds);

    await _tap(tester, find.text('Next spot: belly, left'));
    expect(where(f), '/s/MD9');
    await play(tester, 1);
    expect(find.text(SiteCopy.next('belly_left')), findsOneWidget);
    expect(find.text(SiteCopy.first('Asha Rao')), findsOneWidget);

    await _tap(tester, find.text(SiteCopy.given));
    await play(tester, 1);
    expect([for (final s in meds.sites) s.site], ['belly_left']);
    expect(
      meds.doses.where((d) => d.key == 'rx:i-ins' && d.day == today && d.slot == Slot.morning),
      hasLength(1),
      reason: 'the morning dose is marked taken with it',
    );
    expect(find.text(SiteCopy.marked), findsOneWidget);

    // Undo takes back both
    await _tap(tester, find.text('Undo'));
    await play(tester, 1);
    expect(meds.sites, isEmpty);
    expect(meds.doses.where((d) => d.key == 'rx:i-ins'), isEmpty);

    // another spot: the doctor's sites only
    await _tap(tester, find.text(SiteCopy.another));
    await play(tester, 1);
    expect(find.text(SiteCopy.anotherTitle), findsOneWidget);
    for (final s in _insulin.sites) {
      expect(find.text(siteLabel(s)), findsWidgets);
    }
    await _tap(tester, find.text(siteLabel('thigh_left')).last);
    await play(tester, 1);
    expect([for (final s in meds.sites) s.site], ['thigh_left']);

    // the next turn, after it: never the same spot twice
    await _tap(tester, find.text('Undo'));
    await play(tester, 1);
    final last = meds.sites.firstOrNull;
    expect(last, isNull);
    await meds.site('rx:i-ins', 'thigh_left');
    expect((await meds.site('rx:i-ins', 'thigh_left')).word, 'same_site');
    f.router.pop();
    await play(tester, 1);
    await _tap(tester, find.text('Next spot: right thigh'));
    await play(tester, 1);
    expect(find.text(SiteCopy.next('thigh_right')), findsOneWidget);
    await _visible(tester, find.text(SiteCopy.before));
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    _journey('J-191–J-194 at ${size.width.toInt()}×${size.height.toInt()}, text 200%', (tester) async {
      final meds = FakeMedsService(medicines: [docMed(_pred, daysAgo: 3), docMed(_drops), docMed(_insulin)]);
      final f = await _open(tester, meds: meds, size: size, textScale: 2);
      for (final (key, id) in const [('rx:i-pred', 'MD7'), ('rx:i-drop', 'MD8'), ('rx:i-ins', 'MD9')]) {
        f.router.push('/s/$id');
        await play(tester, 2);
        expect(where(f), '/s/$id');
        expect(tester.takeException(), isNull, reason: '$id ($key)');
        f.router.pop();
        await play(tester, 1);
      }
      f.router.push('/s/MD8-set');
      await play(tester, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
