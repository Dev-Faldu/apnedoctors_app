// Her space, in depth (wave F; docs/product/specs/her-space-deep.md: HD): the honest maths, every part's screen, the
// walls for teens, telling someone, a loss, deleting it all, the tiles on her home, and her cup's private nudge.
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_deep.dart';
import 'package:apnedoctors/features/reminders/reminders.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;

import '../support/fonts.dart';
import '../support/her_deep_driver.dart';
import '../support/her_driver.dart';

void main() {
  setUpAll(loadAppFonts);

  // ---- the maths ----------------------------------------------------------------------------------------------
  group('HD-04 likely fertile days, only from her own rhythm', () {
    test('30-day cycles: days 11 to 16, from her 2 cycles', () {
      final r = HerRhythm.of(herWithCycles().data);
      expect(r.cycleLength, 30);
      expect(fertileDays(r, teen: false), (from: 11, to: 16, cycles: 2));
    });
    test('never for a teen; nothing until two cycles are logged', () {
      expect(fertileDays(HerRhythm.of(herWithCycles().data), teen: true), isNull);
      expect(fertileDays(HerRhythm.of(FakeHerService().data), teen: false), isNull);
    });
  });

  test('HD-06 weeks from the due date her doctor gave; past the date, any day now', () {
    expect(pregnancyWeek(herDay.add(const Duration(days: 140)), herDay), (weeks: 20, days: 0, toGo: 20));
    expect(pregnancyWeek(herDay.add(const Duration(days: 129)), herDay), (weeks: 21, days: 4, toGo: 19));
    expect(pregnancyWeek(herDay.subtract(const Duration(days: 3)), herDay), (weeks: 40, days: 3, toGo: 0));
    expect(HerDeepCopy.toGo(0), 'Any day now');
  });

  test('HD-07 her last cycles as she logged them, newest last', () {
    expect(lastCycles(herWithCycles().periods), [30, 30]);
    expect(lastCycles(const []), isEmpty);
  });

  group('HD-13 the tiles on her home follow where she is and her age', () {
    test('periods, an adult: log, where, worth a look, private', () {
      expect(herTiles(HerStage.periods, teen: false), [HerPart.log, HerPart.doctor, HerPart.where, HerPart.private]);
    });
    test('a teen waiting for her first period: first period first, telling someone, nothing adult', () {
      expect(herTiles(HerStage.firstPeriodWaiting, teen: true), [
        HerPart.first,
        HerPart.log,
        HerPart.tell,
        HerPart.doctor,
        HerPart.where,
        HerPart.private,
      ]);
    });
    test('pregnant: week by week, and no period log', () {
      final t = herTiles(HerStage.pregnant, teen: false);
      expect(t.first, HerPart.pregnant);
      expect(t, isNot(contains(HerPart.log)));
    });
    test('a teen is never shown trying, pregnancy or changes, whatever the stage says', () {
      for (final s in HerStage.values) {
        expect(herTiles(s, teen: true).where((p) => p.adult), isEmpty, reason: '$s');
      }
    });
  });

  testWidgets('HD-13 her home shows the tiles, and a tile opens its part', (tester) async {
    final opened = <HerPart>[];
    await pumpHer(
      tester,
      service: FakeHerService(stage: HerStage.trying),
      onOpen: opened.add,
    );
    expect(find.text(HerDeepCopy.moreLabel), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.tryingTile));
    expect(opened, [HerPart.trying]);
  });

  // ---- HD-01 log today ----------------------------------------------------------------------------------------
  testWidgets('HD-01 flow, cramps and a cup saved for today; the cup nudge set on this phone', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.log);
    await herTap(tester, find.text('Medium'));
    await herTap(tester, find.text('Strong'));
    await herTap(tester, find.text('Cup'));
    expect(find.text(HerDeepCopy.cupNudge), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.saveToday));
    expect(h.service.calls, contains('body 2026-11-29 medium strong cup null'));
    expect(find.text(HerDeepCopy.savedHere), findsOneWidget);
    expect(h.store.cupAt, DateTime.utc(2026, 11, 29, 6));
    expect(h.syncs(), 1);
    // she takes it out: the nudge goes
    await herTap(tester, find.text('Pad'));
    await herTap(tester, find.text(HerDeepCopy.saveToday));
    expect(h.store.cupAt, isNull);
    expect(h.syncs(), 2);
  });

  testWidgets('HD-01 pain that stops her day points to worth a doctor’s look; no test chips unless trying', (
    tester,
  ) async {
    final h = await pumpHerDeep(tester, HerPart.log);
    expect(find.text(HerDeepCopy.testLabel), findsNothing);
    await herTap(tester, find.text('Stops my day'));
    expect(find.text(HerDeepCopy.painStops), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.doctorTile));
    expect(h.parts, [HerPart.doctor]);
  });

  testWidgets('HD-01 what she logged today is there when she comes back', (tester) async {
    await pumpHerDeep(
      tester,
      HerPart.log,
      service: FakeHerDeepService(
        logs: {herDay: HerLog(day: herDay, flow: HerFlow.light, pain: Pain.little, product: Product.pad)},
      ),
    );
    expect(find.bySemanticsLabel('Light'), findsOneWidget);
    final semantics = tester.getSemantics(find.bySemanticsLabel('Light'));
    expect(semantics.flagsCollection.isSelected, Tristate.isTrue);
  });

  // ---- HD-02 tell someone -------------------------------------------------------------------------------------
  testWidgets('HD-02 a draft for Mumma, Didi changes it; she sends it on WhatsApp or as a text', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.tell, teen: true);
    expect(find.text(tellDraft(TellWho.mumma)), findsOneWidget);
    await herTap(tester, find.text('Didi'));
    expect(find.text(tellDraft(TellWho.didi)), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.sendWhatsApp));
    expect(h.opened.single.host, 'wa.me');
    expect(h.opened.single.queryParameters['text'], tellDraft(TellWho.didi));
    await herTap(tester, find.text(HerDeepCopy.sendText));
    expect(h.opened.last.scheme, 'sms');
    expect(h.opened.last.queryParameters['body'], tellDraft(TellWho.didi));
  });

  testWidgets('HD-02 one of the other ways to say it becomes her message, and stays when she picks someone', (
    tester,
  ) async {
    await pumpHerDeep(tester, HerPart.tell, teen: true);
    await herTap(tester, find.text(tellOthers[1]));
    const words = 'I got my period. Can we buy what I need?';
    expect(find.text(words), findsOneWidget);
    await herTap(tester, find.text('Papa'));
    expect(find.text(words), findsOneWidget);
  });

  // ---- HD-03 first period, worth a doctor's look -------------------------------------------------------------
  testWidgets('HD-03 her first period: what is happening, what to use, Childline one tap, then tell someone', (
    tester,
  ) async {
    final h = await pumpHerDeep(tester, HerPart.first, teen: true);
    expect(h.service.calls, isEmpty, reason: 'nothing to read');
    expect(find.text(HerDeepCopy.whatsHappeningText), findsOneWidget);
    for (final (name, _) in HerDeepCopy.products) {
      expect(find.text(name), findsOneWidget);
    }
    await herTap(tester, find.textContaining('Childline'));
    expect(h.opened.single.toString(), 'tel:1098');
    await herTap(tester, find.text(HerDeepCopy.tellSomeoneYouTrust));
    expect(h.parts, [HerPart.tell]);
  });

  testWidgets('HD-03 worth a doctor’s look: the signs, 108, and a women’s doctor near her', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.doctor, teen: true);
    for (final s in HerDeepCopy.signs) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.text(HerDeepCopy.takeSomeone), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.call108));
    expect(h.opened.single.toString(), 'tel:108');
    await herTap(tester, find.text(HerDeepCopy.findWomen));
    expect(h.finds(), 1);
  });

  // ---- HD-05 trying -------------------------------------------------------------------------------------------
  testWidgets('HD-05 trying: her likely days from her own cycles, never called birth control; a test saved', (
    tester,
  ) async {
    final h = await pumpHerDeep(
      tester,
      HerPart.trying,
      service: FakeHerDeepService(stage: HerStage.trying),
      her: herWithCycles()..stage = HerStage.trying,
    );
    expect(find.text(HerDeepCopy.tryingDays(11, 16)), findsOneWidget);
    expect(find.text(HerDeepCopy.tryingRange(2)), findsOneWidget);
    expect(HerDeepCopy.tryingRange(2), contains('isn’t birth control'));
    expect(find.text(HerDeepCopy.todayIs(13)), findsOneWidget);
    await herTap(tester, find.text('Positive'));
    expect(h.service.calls, contains('body 2026-11-29 null null null positive'));
  });

  testWidgets('HD-05 not enough cycles yet: it says what it needs, no guess', (tester) async {
    await pumpHerDeep(tester, HerPart.trying, service: FakeHerDeepService(stage: HerStage.trying));
    expect(find.text(HerDeepCopy.tryingNeedsMore), findsOneWidget);
  });

  testWidgets('HD-11 a teen opening an adult part sees only that it is for 18 and over', (tester) async {
    for (final p in [HerPart.trying, HerPart.pregnant, HerPart.after, HerPart.change, HerPart.loss]) {
      final h = await pumpHerDeep(tester, p, teen: true);
      expect(find.text(HerDeepCopy.notForAge), findsOneWidget, reason: '$p');
      expect(find.text(HerDeepCopy.findWomen), findsNothing);
      expect(h.service.calls.where((c) => c != 'more'), isEmpty);
    }
  });

  // ---- HD-06, HD-08 pregnant ----------------------------------------------------------------------------------
  testWidgets('HD-06 HD-08 the due date from her doctor, then week by week with the free 9th check-up', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.pregnant, service: FakeHerDeepService(stage: HerStage.pregnant));
    expect(find.text(HerDeepCopy.dueAsk), findsOneWidget);
    expect(find.text(HerDeepCopy.longDate(herDay.add(const Duration(days: 180)))), findsOneWidget);
    await herTap(tester, find.text('+').last); // a week on
    await herTap(tester, find.text('−').first); // a day back
    await herTap(tester, find.text(HerDeepCopy.save));
    expect(h.service.calls, contains('life 2027-06-03 -'));
    expect(find.text(HerDeepCopy.weeks(13, 3)), findsOneWidget); // 186 days to go: 94 days along
    expect(find.text(HerDeepCopy.pmsmaTitle), findsOneWidget);
    expect(find.text(HerDeepCopy.findWomen), findsOneWidget);
  });

  testWidgets('HD-10 I lost my pregnancy: asked gently, then everything about pregnancy is put away', (tester) async {
    final h = await pumpHerDeep(
      tester,
      HerPart.pregnant,
      service: FakeHerDeepService(
        stage: HerStage.pregnant,
        life: HerLife(dueOn: herDay.add(const Duration(days: 90))),
      ),
    );
    await herTap(tester, find.text(HerDeepCopy.lostPregnancy));
    expect(find.text(HerDeepCopy.lostConfirmWhy), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.lostConfirm));
    expect(h.service.calls.last, 'lost');
    expect(h.service.stage, HerStage.justCare);
    expect(h.switched, [HerPart.loss]);
  });

  testWidgets('HD-10 gentle days: Tele-MANAS one tap, a message for her, her doctor; nothing about pregnancy', (
    tester,
  ) async {
    final h = await pumpHerDeep(tester, HerPart.loss);
    expect(find.textContaining('to go'), findsNothing);
    expect(find.text(HerDeepCopy.pmsmaTitle), findsNothing);
    await herTap(tester, find.text(HerDeepCopy.talkNow));
    expect(h.opened.single.toString(), 'tel:14416');
    await herTap(tester, find.text(HerDeepCopy.tellForMe));
    expect(h.parts, [HerPart.tellLoss]);
    await herTap(tester, find.text(HerDeepCopy.yourDoctor));
    expect(h.finds(), 1);
  });

  testWidgets('HD-10 telling someone after a loss: her words, no teacher', (tester) async {
    await pumpHerDeep(tester, HerPart.tellLoss);
    expect(find.text(tellDraft(TellWho.mumma, loss: true)), findsOneWidget);
    expect(find.text('A teacher'), findsNothing);
  });

  // ---- HD-09 after the birth ----------------------------------------------------------------------------------
  testWidgets('HD-09 her baby’s day, then how her week went; low a lot brings Tele-MANAS close', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.after, service: FakeHerDeepService(stage: HerStage.afterBirth));
    expect(find.text(HerDeepCopy.crisis), findsOneWidget, reason: 'always there');
    await herTap(tester, find.text('−').last); // a week back
    await herTap(tester, find.text(HerDeepCopy.save));
    expect(h.service.calls, contains('life - 2026-11-22'));
    expect(find.text(HerDeepCopy.sinceBaby(7)), findsOneWidget);
    await herTap(tester, find.text('Low a lot'));
    expect(h.service.calls, contains('after low'));
    expect(find.text(HerDeepCopy.moodCare), findsOneWidget);
    await herTap(tester, find.textContaining('Tele-MANAS ·'));
    expect(h.opened.last.toString(), 'tel:14416');
    await herTap(tester, find.text(HerDeepCopy.call112));
    expect(h.opened.last.toString(), 'tel:112');
  });

  // ---- HD-07 her changes --------------------------------------------------------------------------------------
  testWidgets('HD-07 her changes today, her week as dots, her cycles, shared with her doctor as text', (tester) async {
    final h = await pumpHerDeep(
      tester,
      HerPart.change,
      service: FakeHerDeepService(stage: HerStage.changing),
      her: herWithCycles()..stage = HerStage.changing,
    );
    await herTap(tester, find.bySemanticsLabel('Hot flushes: A lot'));
    expect(h.service.calls, contains('change 2026-11-29 2,null,null,null'));
    expect(find.bySemanticsLabel(RegExp(r'^Hot flushes this week: .*a lot$')), findsOneWidget);
    expect(find.text(HerDeepCopy.cycleDays(30)), findsNWidgets(2));
    await herTap(tester, find.text(HerDeepCopy.shareDoctor));
    expect(h.shared.single, contains('Hot flushes: · · · · · · 2'));
    expect(h.shared.single, contains('My last cycles: 30 days, 30 days'));
  });

  // ---- HD-12 yours, only yours --------------------------------------------------------------------------------
  testWidgets('HD-12 how her lock screen looks, what we promise, and delete it all after a yes', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.private);
    await h.store.setCupAt(DateTime.utc(2026, 11, 29, 6));
    expect(find.text(HerDeepCopy.lockPreview), findsOneWidget);
    for (final p in HerDeepCopy.promises) {
      expect(find.text(p), findsOneWidget);
    }
    await herTap(tester, find.text(HerDeepCopy.deleteAll));
    expect(find.text(HerDeepCopy.deleteWhy), findsOneWidget);
    await herTap(tester, find.text(HerDeepCopy.deleteYes));
    expect(h.service.calls, ['clear']);
    expect(find.text(HerDeepCopy.deleted), findsOneWidget);
    expect(h.store.cupAt, isNull);
    expect(h.syncs(), 1);
  });

  // ---- HD-14 where you are now --------------------------------------------------------------------------------
  testWidgets('HD-14 where she is: six stages for an adult, she changes it with one tap', (tester) async {
    final h = await pumpHerDeep(tester, HerPart.where);
    for (final s in HerStage.forAge(teen: false)) {
      expect(find.text(s.label), findsOneWidget);
    }
    await herTap(tester, find.text(HerStage.trying.label));
    expect(h.service.calls, contains('stage trying'));
    expect(find.text(HerDeepCopy.savedHere), findsOneWidget);
  });

  testWidgets('HD-14 a teen sees only her three', (tester) async {
    await pumpHerDeep(tester, HerPart.where, teen: true);
    expect(find.text(HerStage.trying.label), findsNothing);
    expect(find.text(HerStage.firstPeriodWaiting.label), findsOneWidget);
  });

  // ---- HD-15 when things go wrong -----------------------------------------------------------------------------
  testWidgets('HD-15 it can’t load: says so with Try again; a save that fails says what to do', (tester) async {
    final s = FakeHerDeepService(loads: false);
    await pumpHerDeep(tester, HerPart.log, service: s);
    expect(find.text(HerDeepCopy.couldNotLoad), findsOneWidget);
    s.loads = true;
    await herTap(tester, find.text(HerDeepCopy.tryAgain));
    s.refuse = 'failed';
    await herTap(tester, find.text('Heavy'));
    await herTap(tester, find.text(HerDeepCopy.saveToday));
    expect(find.text(HerDeepCopy.notSaved), findsOneWidget);
  });

  // ---- her cup's nudge ----------------------------------------------------------------------------------------
  test('HD-01 HS-41 the cup nudge: 8 hours on, private words ("A note for you."), kept quiet at night', () {
    final at = DateTime.utc(2026, 11, 29, 6); // 11:30 am in India
    final p = planReminders(cupAt: at, now: at);
    final cup = p.set.single;
    expect(
      (cup.kind, cup.at, cup.title, cup.body),
      (ReminderKind.cup, at.add(const Duration(hours: 8)), 'A note for you.', 'Tap to open your space.'),
    );
    final late = DateTime.utc(2026, 11, 29, 10); // 3:30 pm: the nudge would fall at 11:30 pm
    expect(planReminders(cupAt: late, now: late).quieted, 1);
  });
}
