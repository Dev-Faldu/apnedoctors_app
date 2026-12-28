// Journeys J-109 … J-110: Studio in the real app (deep 13, P6, P7). Asha Rao opens Studio from P5's bar: the
// questions waiting are read from the server (none here; J-200 answers one); she practises an answer and the check
// marks a dose and her clinic as she types, then ticks once she changes them; nothing is posted or kept. A short opens
// its script page; live Q&A says soon.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/anon/anon.dart';
import 'package:apnedoctors/features/discover/shorts.dart' show ShortWords;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/studio.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro8_studio.dart';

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
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<AppFlow> _asha(WidgetTester tester, {Size size = const Size(390, 844), double t = 1, AnonService? anon}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor'
      ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: FakeBookService(day: tuesdayTokens(), now: bookNow),
    anon: anon,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  await _tap(tester, find.bySemanticsLabel(RegExp('^Studio')));
  await play(tester, 2);
  expect(where(f), '/s/P6');
  return f;
}

Finder _rule(StudioRule r) => find.text(r.label);

void main() {
  _journey(
    'J-109 Studio reads the questions waiting (none yet); a practice answer is checked as she types and goes nowhere',
    (tester) async {
      final f = await _asha(tester);
      expect(find.text('Nothing waiting'), findsOneWidget);
      expect(find.text(StudioWords.soon), findsNothing);
      expect(find.textContaining('Kiran'), findsNothing, reason: 'never a sample question in the real app');
      await _tap(tester, find.text(StudioWords.practise));
      await play(tester, 2);
      expect(where(f), '/s/P7');
      expect(find.text(StudioWords.practiceTitle), findsOneWidget);
      expect(find.text(StudioWords.post), findsNothing, reason: 'practice posts nothing');

      final box = find.widgetWithText(TextField, StudioWords.hint);
      await tester.enterText(box, 'Take 400 mg after food and visit my clinic if it doesn’t settle.');
      await tester.pump();
      expect(find.text(StudioWords.flagged('400 mg')), findsOneWidget);
      expect(find.text(StudioWords.flagged('my clinic')), findsOneWidget);
      expect(_rule(StudioRule.dose), findsOneWidget);

      await tester.enterText(
        box,
        'Most cramps ease in a day or two. If they stop you going to school or work, see a doctor.',
      );
      await tester.pump();
      expect(find.textContaining('Here: '), findsNothing);
      expect(find.text(StudioWords.practiceDone), findsOneWidget);
    },
  );

  _journey('J-110 a short opens its script page in the real app; live Q&A still says soon', (tester) async {
    final f = await _asha(tester);
    await _tap(tester, find.text(StudioWords.short));
    await play(tester, 2);
    expect(where(f), '/s/P8a');
    expect(find.text(ShortWords.writeTitle), findsOneWidget);
    expect(find.text(ShortWords.toCamera), findsOneWidget);
    await _tap(tester, find.byType(BackCircle).first);
    await play(tester, 2);
    await _tap(tester, find.text(StudioWords.live));
    await play(tester, 2);
    expect(where(f), '/soon/P9a');
  });

  for (final (size, t) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-110b Studio at ${size.width.toInt()}×${size.height.toInt()}, text ${(t * 100).toInt()}%', (
      tester,
    ) async {
      final f = await _asha(tester, size: size, t: t);
      await _tap(tester, find.text(StudioWords.practise));
      await play(tester, 2);
      expect(where(f), '/s/P7');
      await tester.enterText(find.widgetWithText(TextField, StudioWords.hint), 'This cures it, guaranteed.');
      await tester.pump();
      expect(find.text(StudioWords.flagged('cures')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  _journey(
    'J-200 the questions waiting by topic, her space’s marked; one answered for real, sent once (AQ-09, AQ-10)',
    (tester) async {
      final svc = sampleAnon();
      final f = await _asha(tester, anon: svc);
      expect(find.text('Skin'), findsOneWidget);
      expect(find.text('Periods'), findsOneWidget);
      expect(find.text(StudioWords.herMark), findsOneWidget, reason: 'her space’s question, for a woman doctor');
      expect(find.text(StudioWords.sharedMark), findsOneWidget);
      expect(svc.calls, contains('doctor_anon_questions'));

      await tester.scrollUntilVisible(find.textContaining('Under 18'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('Under 18'), findsOneWidget, reason: 'a teen’s question says so, never more');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('“Why does acne come back on the jawline?”'));
      await play(tester, 2);
      expect(where(f), '/s/P7');
      expect(find.text(StudioWords.answerTitle), findsOneWidget);
      final box = find.widgetWithText(TextField, StudioWords.hint);
      await tester.enterText(box, 'Take 400 mg at night.');
      await tester.pump();
      expect(find.text(StudioWords.fixFirst), findsOneWidget, reason: 'a dose for a person waits to be changed');
      await tester.enterText(
        box,
        'Hormones, sweat and touching your face all play a part. A dermatologist can help you find what works.',
      );
      await tester.pump();
      await _tap(tester, find.text(StudioWords.post));
      await play(tester, 2);
      expect(find.text(StudioWords.sent), findsWidgets);
      expect(find.textContaining('also shows on Discover under Skin'), findsOneWidget);
      expect(svc.calls.where((c) => c == 'doctor_anon_answer').length, 1);
      // back in P6 it's gone from what's waiting
      f.router.pop();
      await play(tester, 2);
      expect(find.text('Skin'), findsNothing);
    },
  );

  _journey('J-200 a man doctor never sees her space’s questions (AQ-09)', (tester) async {
    await _asha(tester, anon: sampleAnon()..woman = false);
    expect(find.text(StudioWords.herMark), findsNothing);
    expect(find.text('Periods'), findsNothing);
  });
}
