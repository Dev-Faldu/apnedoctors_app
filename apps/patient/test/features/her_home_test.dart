import 'dart:ui' show Tristate;

import 'package:apnedoctors/core/theme/css_paragraph.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_home_screen.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/her_driver.dart';

/// HS1 her space, the lotus (docs/product/specs/her-space.md).
void main() {
  setUpAll(loadAppFonts);

  Future<void> tap(WidgetTester tester, Finder f, [Duration d = const Duration(milliseconds: 900)]) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await tester.pump();
    await tester.pump(d);
  }

  bool headline(String text) =>
      find.byWidgetPredicate((w) => w is CssParagraph && w.text == text).evaluate().isNotEmpty;

  testWidgets('HS-20 nothing logged: your rhythm, one tap to say it started', (tester) async {
    final h = await pumpHer(tester);
    expect(headline('your rhythm.'), isTrue);
    expect(find.text(HerCopy.started), findsOneWidget);
    expect(find.text(HerCopy.startedEarlier), findsOneWidget);
    expect(find.text(HerCopy.private(teen: false)), findsOneWidget);
    expect(find.bySemanticsLabel('Your rhythm. Nothing logged yet.'), findsOneWidget);
    expect(h.service.calls, ['load']);
  });

  testWidgets('HS-21 my period started today: day 1, be gentle, and an undo for 10 seconds', (tester) async {
    final h = await pumpHer(tester);
    await tap(tester, find.text(HerCopy.started));
    expect(h.service.calls.last, 'started 2026-11-29');
    expect(headline('day 1.\nbe gentle.'), isTrue);
    expect(find.text(HerCopy.ended), findsOneWidget);
    expect(find.text(HerCopy.undo), findsOneWidget);
    expect(find.bySemanticsLabel('Day 1 of your cycle. Period logged on day 1.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(HerCopy.undo), findsNothing);
    expect(find.text(HerCopy.endedEarlier), findsOneWidget);
  });

  testWidgets('HS-21 not yet? undo forgets it and her ring is as it was', (tester) async {
    final h = await pumpHer(tester);
    await tap(tester, find.text(HerCopy.started));
    await tap(tester, find.text(HerCopy.undo));
    expect(h.service.calls.last, 'undo 2026-11-29');
    expect(h.service.periods, isEmpty);
    expect(headline('your rhythm.'), isTrue);
    expect(find.text(HerCopy.started), findsOneWidget);
  });

  testWidgets('HS-22 it started earlier: she picks the day, newest first, and saves', (tester) async {
    final h = await pumpHer(tester);
    await tap(tester, find.text(HerCopy.startedEarlier));
    expect(find.bySemanticsLabel(HerCopy.today), findsOneWidget);
    expect(find.bySemanticsLabel('Mon 16'), findsOneWidget); // two weeks back
    expect(find.bySemanticsLabel('Sun 15'), findsNothing);
    final save = find.text(HerCopy.save);
    await tap(tester, find.bySemanticsLabel('Fri 27'));
    await tap(tester, save);
    expect(h.service.calls.last, 'started 2026-11-27');
    expect(headline('day 3.'), isTrue);
    expect(find.text(HerCopy.save), findsNothing);
  });

  testWidgets('HS-22 the sheet closes from its scrim without saving', (tester) async {
    final h = await pumpHer(tester);
    await tap(tester, find.text(HerCopy.startedEarlier));
    await tester.tapAt(const Offset(195, 60));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(HerCopy.save), findsNothing);
    expect(h.service.calls, ['load']);
  });

  testWidgets('HS-23 my period ended: the ring moves on to between periods', (tester) async {
    final h = await pumpHer(tester, service: FakeHerService(periods: [HerPeriod(herAgo(4))]));
    expect(headline('day 5.'), isTrue);
    await tap(tester, find.text(HerCopy.ended));
    expect(h.service.calls.last, 'ended 2026-11-29');
    expect(find.text(HerCopy.started), findsOneWidget);
    expect(find.text(HerCopy.lede(HerRhythm.of(h.service.data))), findsOneWidget);
  });

  testWidgets('HS-23 it ended earlier offers only the days since it started', (tester) async {
    final h = await pumpHer(tester, service: FakeHerService(periods: [HerPeriod(herAgo(4))]));
    await tap(tester, find.text(HerCopy.endedEarlier));
    expect(find.bySemanticsLabel('Wed 25'), findsOneWidget); // the day it started
    expect(find.bySemanticsLabel('Tue 24'), findsNothing);
    await tap(tester, find.bySemanticsLabel(HerCopy.yesterday));
    await tap(tester, find.text(HerCopy.save));
    expect(h.service.calls.last, 'ended 2026-11-28');
  });

  testWidgets('HS-24 an open period from 12 days ago reads as between periods', (tester) async {
    await pumpHer(tester, service: FakeHerService(periods: [HerPeriod(herAgo(12))]));
    expect(headline('day 13.'), isTrue);
    expect(find.text(HerCopy.started), findsOneWidget);
  });

  testWidgets('HS-26 her strong days come from her own logs, and today’s chips are hers', (tester) async {
    await pumpHer(tester, service: herWithCycles());
    expect(headline('your strong\ndays.'), isTrue);
    expect(find.text('Day 13. In your last cycles, you felt energetic around now.'), findsOneWidget);
    final calm = tester.getSemantics(find.bySemanticsLabel(Feeling.calm.label));
    expect(calm.flagsCollection.isToggled, Tristate.isTrue);
  });

  testWidgets('HS-27 her first period: waiting, then it’s here, you’re okay', (tester) async {
    final h = await pumpHer(tester, service: FakeHerService(stage: HerStage.firstPeriodWaiting, teen: true));
    expect(headline('when it comes,\nyou’ll be ready.'), isTrue);
    expect(find.text(HerCopy.startedEarlier), findsNothing);
    await tap(tester, find.text(HerCopy.firstCame));
    expect(h.service.calls.last, 'started 2026-11-29');
    expect(headline('it’s here.\nyou’re okay.'), isTrue);
  });

  testWidgets('HS-28 pregnant: no period tracking, only how she feels', (tester) async {
    await pumpHer(
      tester,
      service: FakeHerService(stage: HerStage.pregnant, periods: [HerPeriod(herAgo(80))]),
    );
    expect(headline('your space,\nyour pace.'), isTrue);
    expect(find.text(HerCopy.started), findsNothing);
    expect(find.text(HerCopy.ended), findsNothing);
    expect(find.bySemanticsLabel(HerCopy.howsToday), findsOneWidget);
  });

  testWidgets('HS-29 how’s today saves once after a pause, and says only she sees it', (tester) async {
    final h = await pumpHer(tester);
    await tap(tester, find.bySemanticsLabel(Feeling.cramps.label), const Duration(milliseconds: 200));
    await tap(tester, find.bySemanticsLabel(Feeling.low.label), const Duration(milliseconds: 200));
    await tap(tester, find.bySemanticsLabel(Feeling.cramps.label), const Duration(milliseconds: 200));
    expect(h.service.calls, ['load']);
    await tester.pump(const Duration(milliseconds: 800));
    expect(h.service.calls, ['load', 'day 2026-11-29 low']);
    expect(find.text(HerCopy.savedToday), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(HerCopy.savedToday), findsNothing);
  });

  testWidgets('HS-29 offline: her chips stay as she set them and she is told it didn’t save', (tester) async {
    final h = await pumpHer(tester);
    h.service.offline = true;
    await tap(tester, find.bySemanticsLabel(Feeling.calm.label), const Duration(milliseconds: 900));
    expect(find.text(HerCopy.notSaved), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel(Feeling.calm.label)).flagsCollection.isToggled, Tristate.isTrue);
  });

  testWidgets('HS-30 her space can’t be read: says so, and Try again opens it', (tester) async {
    final s = FakeHerService(loads: false);
    await pumpHer(tester, service: s);
    expect(find.text(HerCopy.openFailed), findsOneWidget);
    expect(find.text(HerCopy.started), findsNothing);
    s.loads = true;
    await tap(tester, find.text(HerCopy.tryAgain), const Duration(milliseconds: 2400));
    expect(headline('your rhythm.'), isTrue);
  });

  testWidgets('HS-31 refused by the server: plain words, never a code', (tester) async {
    final s = FakeHerService(loads: false)..refusal = 'her_needs_check';
    await pumpHer(tester, service: s);
    expect(find.text(HerCopy.refused('her_needs_check')), findsOneWidget);
  });

  testWidgets('HS-31 a change the server refuses is said plainly and nothing changes', (tester) async {
    final h = await pumpHer(tester);
    h.service.refuse = 'day_out_of_range';
    await tap(tester, find.text(HerCopy.started));
    expect(find.text('Pick a day in the last two months.'), findsOneWidget);
    expect(headline('your rhythm.'), isTrue);
  });

  testWidgets('HS-32 her safe circle: Childline first for a teen, one tap calls', (tester) async {
    final h = await pumpHer(tester, service: FakeHerService(teen: true));
    await tap(tester, find.bySemanticsLabel(HerCopy.safeCircle));
    expect(find.text('your safe\ncircle.'), findsOneWidget);
    final numbers = [for (final e in find.textContaining(RegExp(r'^\d{3,5}$')).evaluate()) (e.widget as Text).data];
    expect(numbers, ['1098', '181', '112', '14416']);
    await tap(tester, find.bySemanticsLabel(RegExp('^Call Women helpline')));
    expect(h.calls, [Uri(scheme: 'tel', path: '181')]);
    await tap(tester, find.text('Close'));
    expect(find.text('your safe\ncircle.'), findsNothing);
  });

  testWidgets('HS-32 an adult’s safe circle starts with the women helpline', (tester) async {
    await pumpHer(tester);
    await tap(tester, find.bySemanticsLabel(HerCopy.safeCircle));
    final numbers = [for (final e in find.textContaining(RegExp(r'^\d{3,5}$')).evaluate()) (e.widget as Text).data];
    expect(numbers, ['181', '112', '14416']);
  });

  testWidgets('HS-33 a teen is told her parent can’t see it', (tester) async {
    await pumpHer(tester, service: FakeHerService(teen: true));
    expect(find.text(HerCopy.private(teen: true)), findsOneWidget);
  });

  testWidgets('HS-34 a quick double tap on started saves once', (tester) async {
    final h = await pumpHer(tester);
    final b = find.text(HerCopy.started);
    await tester.tap(b);
    await tester.tap(b, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 900));
    expect(h.service.calls.where((c) => c.startsWith('started')), hasLength(1));
  });

  testWidgets('HS-38 a start inside a period she already logged changes nothing and offers no undo', (tester) async {
    final h = await pumpHer(tester, service: FakeHerService(periods: [HerPeriod(herAgo(6), herAgo(2))]));
    await tap(tester, find.text(HerCopy.startedEarlier));
    await tap(tester, find.bySemanticsLabel('Wed 25'));
    await tap(tester, find.text(HerCopy.save));
    expect(h.service.periods, [HerPeriod(herAgo(6), herAgo(2))]);
    expect(find.text(HerCopy.undo), findsNothing);
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('HS-35 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpHer(tester, size: size, textScale: scale, service: herWithCycles());
        expect(tester.takeException(), isNull);
        await tap(tester, find.bySemanticsLabel(HerCopy.safeCircle));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('HS-36 reduced motion: everything is still, nothing keeps ticking', (tester) async {
    await pumpHer(tester, service: herWithCycles());
    await tap(tester, find.bySemanticsLabel(Feeling.energetic.label));
    await tester.pump(const Duration(seconds: 3));
    // the saved line leaving takes two 1 µs frames, then nothing is scheduled
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('the lotus breathes and the petals arrive with motion on', (tester) async {
    setPhone(tester, const Size(390, 844));
    await pumpHer(tester, reduced: false, service: herWithCycles());
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(find.byType(HerHomeScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
