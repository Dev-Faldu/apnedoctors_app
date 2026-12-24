// Journeys J-109 … J-110: Studio in the real app (deep 13, P6, P7). Asha Rao opens Studio from P5's bar: questions
// switch on with Ask a doctor anonymously and it says so; she practises an answer and the check marks a dose and her
// clinic as she types, then ticks once she changes them; nothing is posted or kept. Shorts and live say soon.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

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

Future<AppFlow> _asha(WidgetTester tester, {Size size = const Size(390, 844), double t = 1}) async {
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
  _journey('J-109 Studio says questions switch on soon; a practice answer is checked as she types and goes nowhere', (
    tester,
  ) async {
    final f = await _asha(tester);
    expect(find.text(StudioWords.soon), findsOneWidget);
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
  });

  _journey('J-110 shorts and live open "switches on soon" in the real app', (tester) async {
    final f = await _asha(tester);
    await _tap(tester, find.text(StudioWords.short));
    await play(tester, 2);
    expect(where(f), '/soon/P8a');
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
}
