// Journeys J-99 … J-103: the doctor's account (PROSET, P10a, P10b, L13, PROPLAN, P11a) in the real app, through the
// production routes, against stand-ins that keep the server's own answers. Asha Rao opens her profile from P5's
// initials: her council details read only from her application, what patients see from her practice; her weeks by
// count only; her desk code shared by her; the Pro trial charges nothing and says paying switches on soon; money says
// patients pay at her desk, with no sample numbers in the real app.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/core/porcelain/members.dart' show MemberCard;
import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/insights.dart';
import 'package:apnedoctors/features/pro/practice.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro6_account.dart';

import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'pro_journey_test.dart' show tuesdayTokens;

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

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

/// Back from a detail page: its back circle scrolls with the page, so up to it first.
Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor'
  ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false});

const _rao = MyPractice(
  practice: Practice(
    feeRupees: 400,
    clinicName: 'Rao Clinic',
    address: '4 Law Garden Road',
    city: 'Ahmedabad',
    pincode: '380006',
    languages: ['English', 'Gujarati'],
    visitMinutes: 15,
    followUpDays: 7,
    deskCode: 'RAOC4K',
  ),
  hours: [HoursRange(2, 600, 780)],
);

/// Asha's last three weeks as the server counts them, oldest first.
List<PracticeWeek> _weeks() {
  final t = istDay(bookNow);
  final monday = t.subtract(Duration(days: t.weekday - 1));
  return [
    PracticeWeek(week: monday.subtract(const Duration(days: 14)), booked: 30, seen: 27, missed: 2, waitMinutes: 14),
    PracticeWeek(week: monday.subtract(const Duration(days: 7))),
    PracticeWeek(week: monday, booked: 9, seen: 6, missed: 1, cancelledByPatient: 1, followUps: 2, waitMinutes: 11),
  ];
}

Future<AppFlow> _asha(
  WidgetTester tester, {
  FakePracticeService? practice,
  InsightsService? insights,
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _store(),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: FakeBookService(day: tuesdayTokens(), now: bookNow),
    practice: practice ?? FakePracticeService(mine: _rao),
    insights: insights,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  await _tap(tester, find.bySemanticsLabel('Your profile'));
  await play(tester, 2);
  expect(where(f), '/s/PROSET');
  return f;
}

void main() {
  _journey('J-99 Asha’s profile: her application’s council details, what patients see from her practice', (
    tester,
  ) async {
    final f = await _asha(tester);
    expect(find.text('Dr Asha Rao'), findsWidgets);
    expect(find.text('General medicine'), findsOneWidget);
    expect(find.text('Gujarat Medical Council · G-28411'), findsOneWidget);
    expect(find.text('Anjali Mehta'), findsNothing, reason: 'never the sample doctor in the real app');
    await _see(tester, find.text(AccountWords.fee(400)));
    expect(find.text('Rao Clinic, Ahmedabad'), findsOneWidget);
    expect(find.text('English, Gujarati'), findsOneWidget);
    await _see(tester, find.text('RAOC4K'));
    // what patients see changes in her practice (the live practice screen)
    await _tap(tester, find.text(AccountWords.change));
    await play(tester, 2);
    expect(where(f), Routes.practice);
  });

  _journey('J-99b no practice yet: patients can’t book her, and it says how to start', (tester) async {
    await _asha(tester, practice: FakePracticeService());
    await _see(tester, find.text(AccountWords.noPractice));
    expect(find.text(AccountWords.addPractice), findsWidgets);
  });

  _journey('J-100 insights: her weeks by count only, read once per opening, kept when the server can’t be reached', (
    tester,
  ) async {
    final insights = MemoryInsightsService(weeks: _weeks());
    final f = await _asha(tester, insights: insights);
    await _tap(tester, find.text(AccountWords.insights));
    await play(tester, 2);
    expect(where(f), '/s/P10a');
    expect(insights.reads, 1);
    expect(find.text('6'), findsOneWidget, reason: 'this week: 6 seen');
    expect(find.text(AccountWords.waitMin(11)), findsOneWidget);
    await _see(tester, find.text(AccountWords.quietWeek));
    await _see(tester, find.text(AccountWords.countsOnly));
    expect(find.textContaining('Meera'), findsNothing, reason: 'no patient in the numbers');

    // the server can't be reached next time: the last read stays, said so
    insights.offline = true;
    await _back(tester);
    await play(tester, 2);
    await _tap(tester, find.text(AccountWords.insights));
    await play(tester, 2);
    expect(insights.reads, 2);
    expect(find.text(AccountWords.cantRead), findsOneWidget);
    expect(find.text('6'), findsOneWidget);

    // how patients find her: not counted yet, and never for sale
    await _tap(tester, find.text(AccountWords.found));
    await play(tester, 2);
    expect(where(f), '/s/P10b');
    expect(find.text(AccountWords.foundSoon), findsOneWidget);
    expect(find.text(AccountWords.neverForSale), findsOneWidget);
  });

  _journey('J-100b insights never read and unreachable: Try again, never a sample', (tester) async {
    final insights = MemoryInsightsService(offline: true);
    await _asha(tester, insights: insights);
    await _tap(tester, find.text(AccountWords.insights));
    await play(tester, 2);
    expect(find.text(AccountWords.cantReadNone), findsOneWidget);
    expect(find.text('31'), findsNothing);
    insights.offline = false;
    await _tap(tester, find.text(AccountWords.tryAgain));
    await play(tester, 2);
    expect(find.text(AccountWords.noneYet), findsOneWidget);
  });

  _journey('J-101 the desk code: hers, from her practice, shared by her; the booking link switches on soon', (
    tester,
  ) async {
    final f = await _asha(tester);
    await _tap(tester, find.text(AccountWords.deskCode));
    await play(tester, 2);
    expect(where(f), '/s/L13');
    expect(find.text('RAOC · 4K'), findsOneWidget);
    await _tap(tester, find.text(AccountWords.shareCode));
    await play(tester, 1);
    expect(f.sharedText, [AccountWords.shareText('Rao Clinic', 'RAOC4K')]);
    await _see(tester, find.text(AccountWords.linkSoon));
  });

  _journey('J-102 the Pro trial charges nothing and says so; money says patients pay at her desk', (tester) async {
    final f = await _asha(tester);
    await _tap(tester, find.text(AccountWords.plan));
    await play(tester, 2);
    expect(where(f), '/s/PROPLAN');
    expect(find.text(AccountWords.onFree), findsOneWidget);
    expect(find.byType(MemberCard), findsOneWidget, reason: 'Pro is drawn as its member card');
    expect(find.text(AccountWords.perMonth), findsOneWidget);
    await _tap(tester, find.text(AccountWords.yearly));
    expect(find.text(AccountWords.perYear), findsOneWidget);
    await _tap(tester, find.text(AccountWords.startTrial));
    await _see(tester, find.text(AccountWords.paySoon));

    await _back(tester);
    await play(tester, 2);
    await _tap(tester, find.text(AccountWords.money));
    await play(tester, 2);
    expect(where(f), '/s/P11a');
    expect(find.text(AccountWords.moneySoon), findsOneWidget);
    expect(find.text(AccountWords.sample), findsNothing, reason: 'no sample numbers in the real app');
    expect(find.textContaining('₹38,400'), findsNothing);
  });

  for (final (size, t) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0), (const Size(360, 640), 1.0)]) {
    _journey('J-103 every account screen at ${size.width.toInt()}×${size.height.toInt()}, text ${(t * 100).toInt()}%', (
      tester,
    ) async {
      final f = await _asha(
        tester,
        size: size,
        t: t,
        insights: MemoryInsightsService(weeks: _weeks()),
      );
      for (final (row, id) in [
        (AccountWords.insights, 'P10a'),
        (AccountWords.deskCode, 'L13'),
        (AccountWords.plan, 'PROPLAN'),
        (AccountWords.money, 'P11a'),
      ]) {
        await _tap(tester, find.text(row));
        await play(tester, 2);
        expect(where(f), '/s/$id');
        expect(tester.takeException(), isNull);
        await _back(tester);
        await play(tester, 2);
        expect(where(f), '/s/PROSET');
      }
    });
  }
}
