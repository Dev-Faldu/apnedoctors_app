// Journeys J-104 … J-108: the doctor's assistant (PAI1, PAILOG, CDS1, AIPLAN) in the real app, through the production
// routes, against stand-ins that keep the server's own answers. Asha Rao opens it from P5's orb: who's next and how many
// are waiting come from her own day, read on the phone; a pause waits for her yes and can be taken back; what it did is
// kept as codes, never her words; crisis words get the numbers first; CDS1 answers nothing and sends nothing yet.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/assistant.dart';
import 'package:apnedoctors/features/pro/insights.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro7_assistant.dart';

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
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Types into the assistant's box and sends.
Future<void> _say(WidgetTester tester, String words) async {
  await tester.enterText(find.widgetWithText(TextField, AssistantWords.write), words);
  await tester.pump();
  await tester.tap(find.bySemanticsLabel(AssistantWords.send));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  await play(tester, 1);
}

/// A row in the assistant's list, above the conversation: scrolls up to it.
Future<void> _row(WidgetTester tester, String title) async {
  final row = find.text(title);
  if (row.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(row, -300, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(row.first);
  await tester.pumpAndSettle();
  await tester.tap(row.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// A quick ask, from the row above the box.
Future<void> _chip(WidgetTester tester, String label) async {
  final chip = find.descendant(of: find.byType(SingleChildScrollView), matching: find.text(label));
  await tester.ensureVisible(chip.last);
  await tester.pump();
  await tester.tap(chip.last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  await play(tester, 1);
}

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor'
  ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false});

typedef _Asha = ({AppFlow f, FakeBookService book, MemoryProAssistantService log});

Future<_Asha> _asha(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double t = 1,
  InsightsService? insights,
}) async {
  final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
  final log = MemoryProAssistantService();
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
    book: book,
    insights: insights,
    assistant: log,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  await _tap(tester, find.bySemanticsLabel('Assistant'));
  await play(tester, 2);
  expect(where(f), '/s/PAI1');
  return (f: f, book: book, log: log);
}

void main() {
  _journey('J-104 who’s next and how many are waiting, from her own day; each answer kept as a code', (tester) async {
    final a = await _asha(tester);
    expect(find.text(AssistantWords.hello), findsOneWidget);
    await _chip(tester, ProAsk.next.label);
    await play(tester, 1);
    expect(find.text('Token 2, Meera Joshi, 29, here, checked in.'), findsOneWidget);
    await _say(tester, 'how many are waiting?');
    await play(tester, 1);
    expect(find.text('1 person is here and waiting. 1 more is booked and not here yet.'), findsOneWidget);
    await _say(tester, 'How many have I seen today');
    await play(tester, 1);
    expect(find.text('You’ve seen 1 person today.'), findsOneWidget);
    expect(a.log.entries.map((e) => e.did), [ProDid.answeredSeenToday, ProDid.answeredWaiting, ProDid.answeredNext]);
  });

  _journey('J-105 a pause waits for her yes, says what it means, and can be taken back', (tester) async {
    final a = await _asha(tester);
    await _say(tester, 'pause new bookings');
    expect(find.text(AssistantWords.pauseAsk), findsOneWidget);
    expect(find.text(AssistantWords.pauseWhy), findsOneWidget);
    expect(a.book.paused, isEmpty, reason: 'nothing until her yes');
    // not now leaves it
    await _tap(tester, find.text(AssistantWords.notNow));
    expect(find.text(AssistantWords.left), findsOneWidget);
    expect(a.book.paused, isEmpty);

    await _chip(tester, AssistantWords.pause);
    await _tap(tester, find.text(AssistantWords.yesPause));
    await play(tester, 1);
    expect(a.book.paused, [pauseTill()]);
    expect(find.text(AssistantWords.paused), findsOneWidget);
    expect(a.log.entries.first.did, ProDid.paused);

    // take them again: asks first too
    await _tap(tester, find.text(AssistantWords.resume).last);
    expect(find.text(AssistantWords.resumeAsk), findsOneWidget);
    await _tap(tester, find.text(AssistantWords.yesResume));
    await play(tester, 1);
    expect(a.book.paused, [pauseTill(), null]);
    expect(find.text(AssistantWords.resumed), findsOneWidget);
    expect(a.log.entries.map((e) => e.did).take(2), [ProDid.resumed, ProDid.paused]);
  });

  _journey('J-106 crisis words get the numbers first; anything it can’t answer is said honestly, and not kept', (
    tester,
  ) async {
    final a = await _asha(tester);
    await _say(tester, 'I don’t want to live anymore');
    expect(find.text(AssistantWords.call('14416')), findsOneWidget);
    expect(find.text(AssistantWords.call('112')), findsOneWidget);
    await _say(tester, 'What should I give Meera for her throat?');
    expect(find.text(AssistantWords.cantAnswer), findsOneWidget);
    expect(a.log.entries, isEmpty, reason: 'nothing answered, nothing kept; never her words');
  });

  _journey('J-107 what it did, from the server, newest first; CDS1 answers nothing and sends nothing yet', (
    tester,
  ) async {
    final a = await _asha(
      tester,
      insights: MemoryInsightsService(weeks: [PracticeWeek(week: DateTime(2026, 11, 30), followUps: 2)]),
    );
    await _chip(tester, ProAsk.followUps.label);
    await play(tester, 1);
    expect(find.text('2 follow-ups seen this week.'), findsOneWidget);
    await _row(tester, AssistantWords.did);
    await play(tester, 2);
    expect(where(a.f), '/s/PAILOG');
    expect(find.text(ProDid.answeredFollowUps.words), findsOneWidget);
    expect(find.textContaining('Today,'), findsOneWidget);

    await _back(tester);
    await play(tester, 2);
    await _row(tester, AssistantWords.cds);
    await play(tester, 2);
    expect(where(a.f), '/s/CDS1');
    expect(find.text(AssistantWords.cdsSoon), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(AssistantWords.cdsHint),
      200,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 40,
    );
    await tester.enterText(find.widgetWithText(TextField, AssistantWords.cdsHint), 'First steps for a sore throat');
    await tester.pump();
    await _tap(tester, find.text(AssistantWords.send).last);
    expect(find.text(AssistantWords.cdsNotYet), findsOneWidget);
    expect(a.log.entries.map((e) => e.did), [ProDid.answeredFollowUps], reason: 'CDS1 keeps and sends nothing yet');

    await _back(tester);
    await play(tester, 2);
    await _row(tester, AssistantWords.plan);
    await play(tester, 2);
    expect(where(a.f), '/s/AIPLAN');
    await _tap(tester, find.text(AssistantWords.seePlan));
    await play(tester, 2);
    expect(where(a.f), '/s/PROPLAN');
  });

  for (final (size, t) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-108 the assistant at ${size.width.toInt()}×${size.height.toInt()}, text ${(t * 100).toInt()}%', (
      tester,
    ) async {
      final a = await _asha(tester, size: size, t: t);
      await _chip(tester, ProAsk.next.label);
      await play(tester, 1);
      expect(find.text('Token 2, Meera Joshi, 29, here, checked in.'), findsOneWidget);
      await _chip(tester, AssistantWords.pause);
      await _tap(tester, find.text(AssistantWords.yesPause));
      await play(tester, 1);
      expect(a.book.paused, hasLength(1));
      expect(tester.takeException(), isNull);
      for (final id in ['PAILOG', 'CDS1', 'AIPLAN']) {
        await _row(tester, switch (id) {
          'PAILOG' => AssistantWords.did,
          'CDS1' => AssistantWords.cds,
          _ => AssistantWords.plan,
        });
        await play(tester, 2);
        expect(where(a.f), '/s/$id');
        expect(tester.takeException(), isNull);
        await _back(tester);
        await play(tester, 2);
      }
    });
  }
}
