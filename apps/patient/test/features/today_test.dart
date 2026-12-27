import 'dart:convert';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/features/her/her.dart' show herServiceProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/space/space.dart' show SpaceKind;
import 'package:apnedoctors/features/companion/companion.dart' show AiPlanCopy;
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/today/aura.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/her_driver.dart' show herWithCycles;
import '../support/notify_driver.dart' show FakeNotifyService;
import '../support/today_driver.dart';

/// Today and the Ask sheet (docs/product/specs/today.md, TD-01..TD-20).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('TD-01 India’s day: dawn, day, dusk, night, and a greeting for each hour', () {
      expect(
        [
          for (final h in [4, 5, 7, 8, 16, 17, 19, 20, 23]) DayPhase.at(h),
        ],
        [
          DayPhase.night,
          DayPhase.dawn,
          DayPhase.dawn,
          DayPhase.day,
          DayPhase.day,
          DayPhase.dusk,
          DayPhase.dusk,
          DayPhase.night,
          DayPhase.night,
        ],
      );
      expect(TodayCopy.greeting(9, 'Priya'), 'good morning,\npriya.');
      expect(TodayCopy.greeting(14, 'Priya'), 'good afternoon,\npriya.');
      expect(TodayCopy.greeting(19, 'Priya'), 'good evening,\npriya.');
      expect(TodayCopy.greeting(23, 'Priya'), 'still up,\npriya?');
      expect(TodayCopy.greeting(2, ''), 'still up?');
      expect(indiaNow(DateTime.utc(2026, 11, 29, 18, 45)).hour, 0); // 00:15 in India
    });

    test('TD-02 the assistant’s replies are read carefully', () {
      expect((askAnswerFrom({'kind': 'reply', 'reply': 'hi'}) as AskReply).text, 'hi');
      final s = askAnswerFrom({
        'kind': 'screen',
        'reply': 'call',
        'call': ['14416', 112],
      });
      expect((s as AskScreened).call, ['14416']);
      expect((askAnswerFrom({'kind': 'not_ready'}) as AskProblem).word, 'not_ready');
      expect((askAnswerFrom('nope') as AskProblem).word, 'failed');
    });
  });

  testWidgets('TD-03 the greeting and the date are India’s now; one headline, on soft white', (tester) async {
    await pumpToday(tester, hour: 20);
    expect(findParagraph('good evening,\npriya.'), findsOneWidget);
    expect(find.bySemanticsLabel('good evening, priya'), findsOneWidget);
    expect(find.text('SUN · 29 NOV'), findsOneWidget);
    expect(find.bySemanticsLabel('Sunday, 29 November'), findsOneWidget);
  });

  testWidgets('TD-04 her lotus tile shows her day and opens her space', (tester) async {
    final r = await pumpToday(tester);
    expect(find.bySemanticsLabel('her space. Day 13. Your strong days.'), findsOneWidget);
    await tapToday(tester, find.bySemanticsLabel(RegExp('^her space')));
    expect(r.went, ['her']);
  });

  testWidgets('TD-05 his Today has no her space; his card is there', (tester) async {
    final r = await pumpToday(tester, kind: SpaceKind.his, name: 'Arjun');
    expect(find.bySemanticsLabel(RegExp('^her space')), findsNothing);
    await tapToday(tester, find.bySemanticsLabel(RegExp('^your card')));
    expect(r.went, ['card']);
  });

  testWidgets('TD-06 no card yet: the tile asks to make one', (tester) async {
    final r = await pumpToday(tester, card: null);
    await tapToday(tester, find.bySemanticsLabel('your card. ${TodayCopy.cardEmpty}'));
    expect(r.went, ['make card']);
  });

  testWidgets('TD-07 ask: she types, it answers beside the orb', (tester) async {
    final r = await pumpToday(tester);
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.askHint));
    await tester.enterText(find.byType(EditableText).last, 'sore throat for 3 days');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send));
    expect(r.ask.sent.single.single.text, 'sore throat for 3 days');
    expect(find.text('That sounds rough. How long has it been? A general physician can help.'), findsOneWidget);
  });

  testWidgets('TD-08 a suggestion sends itself; the conversation keeps its turns', (tester) async {
    final r = await pumpToday(tester);
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.suggestions[1]), const Duration(milliseconds: 1500));
    await tester.enterText(find.byType(EditableText).last, 'in Ahmedabad');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send));
    expect([for (final t in r.ask.sent.last) t.mine], [true, false, true]);
  });

  testWidgets('TD-09 the safety screen’s words come with one-tap calls', (tester) async {
    final r = await pumpToday(
      tester,
      ask: FakeAskService(answer: const AskScreened('Please talk to someone right now.', ['14416', '112'])),
    );
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.askHint));
    await tester.enterText(find.byType(EditableText).last, 'i want to die');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send));
    expect(find.text('Please talk to someone right now.'), findsOneWidget);
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.call('1 4 4 1 6')));
    expect(r.dialled, [Uri(scheme: 'tel', path: '14416')]);
  });

  testWidgets('TD-10 the screened words never go back to the model', (tester) async {
    final a = FakeAskService(answer: const AskScreened('help', ['112']));
    await pumpToday(tester, ask: a);
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.askHint));
    await tester.enterText(find.byType(EditableText).last, 'chest pain');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send));
    a.answer = const AskReply('ok');
    await tester.enterText(find.byType(EditableText).last, 'thanks');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send));
    expect([for (final t in a.sent.last) t.text], ['chest pain', 'thanks']);
  });

  for (final (word, line) in [
    ('not_ready', TodayCopy.notReady),
    ('needs_parent', TodayCopy.needsParent),
    ('consent_needed', TodayCopy.consentNeeded),
    ('slow_down', TodayCopy.slowDown),
    ('needs_plan', '${AiPlanCopy.comesWith} ${AiPlanCopy.payingSoon}'),
    ('failed', TodayCopy.failed),
  ]) {
    testWidgets('TD-11 when it can’t answer ($word), it says so plainly', (tester) async {
      await pumpToday(tester, ask: FakeAskService(answer: AskProblem(word)));
      await tapToday(tester, find.bySemanticsLabel(TodayCopy.suggestions.first), const Duration(milliseconds: 1500));
      expect(find.text(line), findsOneWidget);
    });
  }

  testWidgets('AIPF-06 a spent limit says which one and when it is back, as Anthropic does', (tester) async {
    final at = DateTime.now().toUtc().add(const Duration(hours: 2));
    await pumpToday(
      tester,
      ask: FakeAskService(
        answer: AskProblem('limit', which: 'window', resetsAt: at),
      ),
    );
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.suggestions.first), const Duration(milliseconds: 1500));
    expect(find.text(AiPlanCopy.spent('window', at, DateTime.now())), findsOneWidget);
    expect(find.textContaining('SOS works any time'), findsOneWidget);
  });

  testWidgets('TD-12 the places not built yet say what they will hold', (tester) async {
    await pumpToday(tester);
    await tapToday(tester, find.bySemanticsLabel('Fam'));
    expect(find.text(TodayCopy.soonWhy('Fam')), findsOneWidget);
    await tapToday(tester, find.text(TodayCopy.close));
    expect(find.text(TodayCopy.soonWhy('Fam')), findsNothing);
  });

  testWidgets('TD-13 the Ask orb in the bar opens the assistant', (tester) async {
    await pumpToday(tester);
    await tapToday(tester, find.bySemanticsLabel('Ask ApneDoctors'));
    expect(find.text(TodayCopy.askTitle), findsOneWidget);
  });

  testWidgets('TD-14 the welcome in: a lotus of light blooms, then lifts away onto Today', (tester) async {
    setPhone(tester, const Size(390, 844));
    await pumpToday(tester, doors: true, reduced: false);
    expect(find.byType(AuraEntrance), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(AuraEntrance), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TD-18 OP1-01 a tap skips the welcome in', (tester) async {
    setPhone(tester, const Size(390, 844));
    await pumpToday(tester, doors: true, reduced: false);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tapAt(const Offset(195, 420));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(AuraEntrance), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TD-19 the time of day sets the greeting and the small mark by the date', (tester) async {
    expect(DayPhase.at(23), DayPhase.night);
    expect(DayPhase.at(7), DayPhase.dawn);
    await pumpToday(tester, hour: 23);
    expect(findParagraph('still up,\npriya?'), findsOneWidget);
  });

  testWidgets('TD-20 SOS: 108 and 14416 in one tap; 112 held, or one double tap with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final r = await pumpToday(tester);
    await tapToday(tester, find.bySemanticsLabel(RegExp('^${TodayCopy.sos}')));
    expect(find.text(TodayCopy.sosTitle), findsOneWidget);
    await tapToday(tester, find.bySemanticsLabel(RegExp(r'^Call .*, 1 0 8\.')));
    expect(r.dialled, [Uri(scheme: 'tel', path: '108')]);
    tester.semantics.tap(find.semantics.byLabel(RegExp(r'^Call 112, emergency')));
    await tester.pump();
    expect(r.dialled.last, Uri(scheme: 'tel', path: '112'));
    semantics.dispose();
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('TD-15 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpToday(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        await tapToday(tester, find.bySemanticsLabel(TodayCopy.suggestions.first), const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('TD-16 reduced motion: the sky and the orb are still, nothing keeps ticking', (tester) async {
    await pumpToday(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('TD-17 notifications → the doors → Today; a reopened app with setup done opens Today', (tester) async {
    setPhone(tester, const Size(390, 844));
    resetLaunchRestore();
    final store = MemoryLaunchStore()
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Meera', 'gender': 'woman', 'teen': false});
    final r = GoRouter(
      redirect: restoreOnLaunch,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.notify, pageBuilder: notifyPage),
        GoRoute(path: Routes.today, pageBuilder: todayPage),
        // the real app's Today (Porcelain); journeys J-01 and J-09 check it shows this person
        GoRoute(
          path: '/s/TODAY',
          builder: (context, state) => const SizedBox(key: ValueKey('TODAY')),
        ),
      ],
    );
    await tester.pumpWidget(
      phone(
        ApneDoctorsApp(routerConfig: r),
        reducedMotion: true,
        overrides: [
          signedInProvider.overrideWithValue(true),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          notifyServiceProvider.overrideWithValue(FakeNotifyService()),
          askServiceProvider.overrideWithValue(FakeAskService()),
          herServiceProvider.overrideWithValue(herWithCycles()),
          todayClockProvider.overrideWithValue(() => indiaAt(9)),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(r.routerDelegate.currentConfiguration.uri.path, '/s/TODAY');
    expect(find.byKey(const ValueKey('TODAY')), findsOneWidget, reason: 'opens Today, not the doors again');
  });
}
