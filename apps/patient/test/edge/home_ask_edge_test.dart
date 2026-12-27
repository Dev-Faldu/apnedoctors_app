// Home and Ask's edge cases on the live screens (plan/deep/02-home-and-ask.md): the bar's orb (BAR-01–BAR-03), Today
// at your own night (NIGHT-01) and what night never silences (NIGHT-02).
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/agent/agent.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/scaffolds.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

const me = Whose('me', 'Priya', me: true);

Widget _orb({required int waiting, bool reduced = false}) => phone(
  PorcelainScope(
    mode: PorcelainMode.day,
    child: Center(
      child: AskOrb(onTap: () {}, waiting: waiting),
    ),
  ),
  reducedMotion: reduced,
);

Widget _today({({int wake, int sleep})? day}) => phone(
  LiveWorld(
    me: const LiveMe(first: 'Priya', full: 'Priya Sharma', gender: 'woman'),
    setup: LiveSetup(),
    save: (_) async => null,
    go: (_, _) => true,
    agent: AgentWorld(const []),
    yourDay: day,
    child: Navigator(
      key: UniqueKey(),
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const PorcelainScope(mode: PorcelainMode.day, child: TodayHome()),
      ),
    ),
  ),
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

// India is UTC+5:30: 18:00 UTC is 11:30 pm in India, 04:30 UTC is 10:00 am.
Clock _at(int utcHour, [int minute = 0]) => Clock.fixed(DateTime.utc(2026, 12, 15, utcHour, minute));

void main() {
  setUpAll(loadAppFonts);

  testWidgets('BAR-01 with reduced motion the orb’s ring rests as a still ring, never pulsing', (tester) async {
    await tester.pumpWidget(_orb(waiting: 2, reduced: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'nothing animates');
    expect(find.byType(AskOrb), findsOneWidget);
  });

  testWidgets('BAR-02 a screen reader hears what waits: “Ask, 2 things waiting for your yes”', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_orb(waiting: 2, reduced: true));
    expect(find.bySemanticsLabel('Ask, 2 things waiting for your yes'), findsOneWidget);
    await tester.pumpWidget(_orb(waiting: 1, reduced: true));
    expect(find.bySemanticsLabel('Ask, 1 thing waiting for your yes'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('BAR-03 nothing waiting: no ring at all, and the orb is just “Ask”', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_orb(waiting: 0));
    final orb = find.byType(AskOrb);
    final rings = find.descendant(of: orb, matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_WaitRing'));
    expect(rings, findsNothing);
    expect(find.bySemanticsLabel('Ask'), findsOneWidget);
    await tester.pumpWidget(_orb(waiting: 2));
    expect(
      find.descendant(of: orb, matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_WaitRing')),
      findsOneWidget,
    );
    handle.dispose();
  });

  test('NIGHT-01 your night runs from your own sleep to your own wake, also across a night shift', () {
    DateTime at(int h, [int m = 0]) => DateTime(2026, 12, 15, h, m);
    // asleep at 11 pm, up at 7 am
    expect(Brief.asleep(at(22, 59), wake: 420, sleep: 1380), isFalse);
    expect(Brief.asleep(at(23), wake: 420, sleep: 1380), isTrue);
    expect(Brief.asleep(at(3), wake: 420, sleep: 1380), isTrue);
    expect(Brief.asleep(at(7), wake: 420, sleep: 1380), isFalse);
    // a night shift: asleep at 9 am, up at 4 pm
    expect(Brief.asleep(at(8, 59), wake: 960, sleep: 540), isFalse);
    expect(Brief.asleep(at(12), wake: 960, sleep: 540), isTrue);
    expect(Brief.asleep(at(23), wake: 960, sleep: 540), isFalse);
  });

  testWidgets('NIGHT-01 the real Today turns to tonight after your own sleep time, and back by day', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await withClock(_at(18), () async {
      await tester.pumpWidget(_today(day: (wake: 420, sleep: 1380)));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('Still up, Priya?'), findsOneWidget);
    });
    await withClock(_at(4, 30), () async {
      await tester.pumpWidget(_today(day: (wake: 420, sleep: 1380)));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('Still up, Priya?'), findsNothing);
      expect(find.textContaining('Priya'), findsWidgets);
    });
    // a night owl who sleeps at 2 am is still in their day at 11:30 pm
    await withClock(_at(18), () async {
      await tester.pumpWidget(_today(day: (wake: 600, sleep: 1430)));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('Still up, Priya?'), findsNothing);
    });
    // no day set yet: Today never guesses a night
    await withClock(_at(18), () async {
      await tester.pumpWidget(_today());
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('Still up, Priya?'), findsNothing);
    });
  });

  test('NIGHT-02 something urgent at 3 am is shown at night, first, never silenced', () {
    final at = DateTime(2026, 12, 16, 3);
    final world = AgentWorld([
      CheckedIn(at.subtract(const Duration(minutes: 5)), me, feeling: Feeling.worse, doctor: 'Asha Rao'),
      Promised(
        DateTime(2026, 12, 15, 20),
        me,
        title: 'Call Mumma',
        said: 'I’ll call Mumma',
        by: DateTime(2026, 12, 18),
      ),
    ]);
    final b = Brief.night(world, at);
    expect(b.night, isTrue);
    expect([for (final i in b.now) i.loop.title], ['You said you feel worse']);
    expect(b.now.single.loop.urgent, isTrue);
  });
}
