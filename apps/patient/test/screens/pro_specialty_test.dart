// Pro's specialty tools (deep 12), one screen at a time. Case IDs in names.
//
// S4: anything missing leads its case in `warning`, with what was done while she was away and one next step (S4-01);
// the WHO checklist waits until theatre and keeps each tick's time (S4-02); no case today in words (S4-03).
// S5: her dictation in its parts, nothing filled in for her (S5-01); implants by barcode, signing waits for every part
// and implant (S5-02); a recall finds every patient with the lot (S5-03).
// S6: range of movement per joint and direction, as measured, with who (S6-01); a goal line only hers (S6-02); one
// measurement is a dot (S6-03).
// S7: only her reviews, past first, Remind drafted and sent only by her, Book offers (S7-01); coming up and closed on
// their own (S7-02); nobody past in words (S7-03).
// S8: growth as z-scores on the WHO standards, the standard named, no words for a number (S8-01); vaccines on her chosen
// schedule against the record (S8-02); a first visit is a dot and asks for the card (S8-03).
// S9: the pregnancy line from her plan (S9-01); a missed visit flagged with Remind or Book (S9-02); no tool records or
// shows the baby's sex (S9-03).
// S10: every medicine from every doctor as written (S10-01); the same salt twice flagged, never advice (S10-02);
// interactions switch on soon, no unlicensed list (S10-03).
// S11: the 14-day profile from the readings, the method named (S11-01); time in range only in her range, never one of
// ours (S11-02); fewer days than the consensus asks, said in words (S11-03).
// S12: percent predicted and LMS z-scores on the GLI equation she chooses (S12-01); the change after the bronchodilator
// (S12-02); no interpretation words (S12-03).
// S13: the culture as printed (S13-01); flags only from the hospital's rules, labelled, a restricted start waits for his
// yes (S13-02); no rules or still growing, said so (S13-03).
// S14: 28 joints, tapped through their marks (S14-01); DAS28 and CDAI from their formulas with the scales' own bands
// (S14-02); his global and Save (S14-03).
// S15: ECGs as cards with no reading (S15-01); home pressure as typed with the mean named (S15-02); the stent card on his
// medical ID (S15-03); his watch only with his yes (S15-04).
// S16: S and B from the chart with times (S16-01); A and R his alone, the handover waits for both (S16-02); a newer
// chart value is shown, never swapped quietly (S16-03).
// S17: the diary as logged with who logged it (S17-01); counts by week and month from the dates, zero said honestly
// (S17-02); nothing logged, said so (S17-03).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/kit.dart' show CapsuleButton, ChoiceCapsule, PorcelainSheet, Pressable;
import 'package:apnedoctors/screens/pro/pro3_specialty.dart';
import 'package:apnedoctors/screens/pro/pro_kit.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/pro_harness.dart';

Finder _onSheet(String text) => find.descendant(of: find.byType(PorcelainSheet), matching: find.text(text));

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('S4-01: anything missing leads its case, with what was done while away and one next step', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProOt()));
    await tester.pumpAndSettle();
    expect(find.text(OtWords.line(3, 2)), findsOneWidget);
    expect(find.text(OtWords.missingLabel), findsNWidgets(2));
    // cases stay in the OT's order
    final ys = [
      for (final t in ['9:00', '11:30', '2:30']) tester.getTopLeft(find.text(t)).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    // inside the case, the missing item comes before the beads
    expect(
      tester.getTopLeft(find.text(OtWords.cases[1].missing!)).dy,
      lessThan(tester.getTopLeft(find.text('Implant').at(1)).dy),
    );
    await _tap(tester, 'Remind her again');
    expect(find.text(OtWords.cases[2].nextDone!), findsOneWidget);
  });

  testWidgets('S4-01: every check says what proves it; fitness is the anaesthetist’s, as theirs', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProOt()));
    await tester.pumpAndSettle();
    await _tap(tester, OtWords.every);
    expect(_onSheet(OtWords.cases.first.checks[1].line), findsOneWidget);
    expect(OtWords.cases.first.checks[1].line, contains('her words'));
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(OtWords.openWho)));
    await tester.pumpAndSettle();
    expect(find.text('opened S4-who'), findsOneWidget);
  });

  testWidgets('S4-02: the WHO checklist waits until theatre and keeps each tick’s time', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProOtChecklist()));
    await tester.pumpAndSettle();
    expect(_onSheet(WhoWords.phaseDone(7, 7)), findsOneWidget);
    expect(_onSheet(WhoWords.phaseDone(2, 5)), findsOneWidget);
    final item = WhoWords.phases[1].items[2];
    await tester.ensureVisible(_onSheet(item));
    await tester.pumpAndSettle();
    await tester.tap(_onSheet(item));
    await tester.pumpAndSettle();
    expect(_onSheet(WhoWords.phaseDone(3, 5)), findsOneWidget);
    expect(_onSheet(WhoWords.ticked('10:42')), findsOneWidget);
    expect(_onSheet(WhoWords.source), findsOneWidget);
    expect(OtWords.cases.first.checks.last.state, Check.waiting, reason: 'before theatre it waits, never missing');
  });

  testWidgets('S4-03: no case today is said in words', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProOt(none: true)));
    await tester.pumpAndSettle();
    expect(find.text(OtWords.noneLine), findsOneWidget);
    expect(find.text(OtWords.missingLabel), findsNothing);
  });

  testWidgets('S5-01: her dictation in its parts; a part not said stays empty until she dictates it', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProOpNote()));
    await tester.pumpAndSettle();
    expect(find.text(OpWords.parts[1].words!), findsOneWidget);
    expect(find.text(OpWords.herWords), findsOneWidget);
    expect(find.text(OpWords.notSaid), findsOneWidget);
    expect(find.text(OpWords.postOp), findsNothing, reason: 'never filled in for her');
    await _tap(tester, OpWords.dictate);
    expect(find.text(OpWords.listening), findsWidgets);
    await _tap(tester, OpWords.stop);
    expect(find.text(OpWords.postOp), findsOneWidget);
    expect(find.text(OpWords.notSaid), findsNothing);
  });

  testWidgets('S5-01: each part is hers to change, marked changed by her', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProOpNote(done: true)));
    await tester.pumpAndSettle();
    await _tap(tester, OpWords.change);
    await tester.enterText(
      find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText)),
      'Total knee replacement, right, cemented.',
    );
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text('Save')));
    await tester.pumpAndSettle();
    expect(find.text('Total knee replacement, right, cemented.'), findsOneWidget);
    expect(find.text(OpWords.changed), findsOneWidget);
  });

  testWidgets('S5-02: signing waits for every part and every implant; the scan opens the camera', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProOpNote()));
    await tester.pumpAndSettle();
    expect(find.text(OpWords.waiting(1, 1)), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, OpWords.sign)).onPressed, isNull);
    await _tap(tester, OpWords.scan);
    expect(find.text('opened S5-scan'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProOpNote(done: true)));
    await tester.pumpAndSettle();
    expect(find.textContaining('to scan'), findsNothing);
    await _tap(tester, OpWords.sign);
    expect(find.text(OpWords.signed), findsOneWidget);
    expect(find.text(OpWords.change), findsNothing, reason: 'a signed note is closed');
  });

  testWidgets('S5-02: the barcode is read into the maker’s number, lot, use-by and serial', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProImplantScan()));
    await tester.pumpAndSettle();
    for (final (k, v) in ScanWords.fields) {
      expect(find.text(k), findsOneWidget);
      expect(find.text(v), findsOneWidget);
    }
    expect(find.text(ScanWords.log), findsOneWidget);
  });

  testWidgets('S5-03: a recall finds every patient with the lot; what to do next is hers', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProRecall()));
    await tester.pumpAndSettle();
    for (final h in RecallWords.hits) {
      expect(find.text('${h.name}, ${h.age}'), findsOneWidget);
    }
    expect(find.text(RecallWords.rule), findsOneWidget);
    await _tap(tester, RecallWords.letter);
    expect(find.text('opened LETTERS'), findsOneWidget);
  });

  testWidgets('S6-01: range of movement per joint and direction, as measured, with who measured it', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProJoints()));
    await tester.pumpAndSettle();
    expect(find.text('142°'), findsOneWidget);
    expect(find.text(RomWords.since(47, '6 Oct')), findsOneWidget);
    expect(find.text('1 Dec · Dr Vikram Iyer'), findsOneWidget);
    await _tap(tester, 'Abduction');
    expect(find.text('120°'), findsOneWidget);
    await _tap(tester, 'Right knee');
    expect(find.text('126°'), findsOneWidget);
    // today's measurement, typed as measured; nonsense is asked again in words
    await _tap(tester, RomWords.add);
    final field = find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText));
    await tester.enterText(field, '400');
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(RomWords.save)));
    await tester.pumpAndSettle();
    expect(find.textContaining('a whole number from 0 to 360'), findsOneWidget);
    await tester.enterText(field, '131');
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(RomWords.save)));
    await tester.pumpAndSettle();
    expect(find.text('131°'), findsOneWidget);
    expect(find.text(RomWords.add), findsNothing);
    await _tap(tester, RomWords.physio);
    expect(find.text('opened S40'), findsOneWidget);
  });

  testWidgets('S6-02: a goal line is only hers, labelled; none until she sets one', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProJoints()));
    await tester.pumpAndSettle();
    expect(find.text('${RomWords.goal(160)} · ${RomWords.goalSet('6 Oct')}'), findsOneWidget);
    await _tap(tester, 'Abduction');
    expect(find.text(RomWords.noGoal), findsOneWidget);
    await _tap(tester, RomWords.setGoal);
    await tester.enterText(
      find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText)),
      '150',
    );
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(RomWords.save)));
    await tester.pumpAndSettle();
    expect(find.text('${RomWords.goal(150)} · ${RomWords.goalSet(RomWords.today)}'), findsOneWidget);
    expect(RomWords.rule, contains('Nothing here says what’s normal'));
  });

  testWidgets('S6-03: one measurement is a dot; the line draws from the second', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProJoints(first: true)));
    await tester.pumpAndSettle();
    expect(find.text('95°'), findsOneWidget);
    expect(find.text(RomWords.firstLine), findsOneWidget);
    expect(find.textContaining('° since'), findsNothing);
  });

  testWidgets('S7-01: only the reviews she set, past first; Remind is her draft, sent by her; Book offers', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProReviews()));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.line(3, 2)), findsOneWidget);
    expect(find.text('His blood test was filed on 20 Nov.'), findsOneWidget);
    await _tap(tester, ReviewWords.remind);
    final field = find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(field).controller.text, ReviewWords.overdue.first.draft);
    expect(find.text(ReviewWords.reminded('Kamla')), findsNothing, reason: 'nothing goes until she sends it');
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(ReviewWords.send)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.reminded('Kamla')), findsOneWidget);
    await _tap(tester, ReviewWords.book);
    expect(find.text(ReviewWords.offered('Arvind')), findsOneWidget);
    expect(ReviewWords.rule, contains('Only the reviews you set yourself'));
  });

  testWidgets('S7-02: coming up this fortnight, and what closed on its own while she was away', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProReviews()));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.soon), findsOneWidget);
    expect(find.text('Booked her review herself for 10 Dec.'), findsOneWidget);
  });

  testWidgets('S7-03: no one past a review is said in words', (tester) async {
    setPhone(tester, const Size(390, 1000));
    await tester.pumpWidget(proPage(const ProReviews(none: true)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.noneHero), findsOneWidget);
    expect(find.text(ReviewWords.remind), findsNothing);
    expect(find.text(ReviewWords.closed), findsNothing);
  });

  test('S8-01: z-scores sit on the WHO curves: the median is 0, the −2 and +2 curves are −2 and +2', () {
    expect(WhoGirls.z(WhoGirls.weight, 12, 8.9), closeTo(0, 1e-9));
    expect(WhoGirls.z(WhoGirls.weight, 12, 7.0), closeTo(-2, 1e-9));
    expect(WhoGirls.z(WhoGirls.weight, 12, 11.5), closeTo(2, 1e-9));
    expect(WhoGirls.z(WhoGirls.length, 18, 80.7), closeTo(0, 1e-9));
    expect(GrowthWords.z(-0.44), 'z −0.4');
    expect(GrowthWords.z(1.25), 'z +1.3');
  });

  testWidgets('S8-01: every measurement with its z-score and the standard named; no word for what it means', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProGrowth()));
    await tester.pumpAndSettle();
    expect(find.text('9.8 kg'), findsWidgets);
    expect(find.text(GrowthWords.standard), findsOneWidget);
    expect(find.textContaining('z '), findsWidgets);
    for (final word in ['underweight', 'normal', 'stunted', 'healthy', 'low', 'high']) {
      expect(find.textContaining(RegExp(word, caseSensitive: false)), findsNothing, reason: word);
    }
    await _tap(tester, GrowthWords.chartLength);
    expect(find.text('79.0 cm'), findsWidgets);
    await _tap(tester, GrowthWords.change);
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(GrowthWords.after5Who)));
    await tester.pumpAndSettle();
    expect(find.text('After 5 years: WHO 2007 reference, your choice'), findsOneWidget);
  });

  testWidgets('S8-02: vaccines due on her chosen schedule, against the record; a switch never changes the record', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2100));
    await tester.pumpWidget(proPage(const ProGrowth()));
    await tester.pumpAndSettle();
    expect(find.text(GrowthWords.nationalSource), findsOneWidget);
    for (final v in GrowthWords.nationalDue) {
      expect(find.text(v.name), findsOneWidget);
    }
    await _tap(tester, GrowthWords.markGiven);
    expect(find.text('${GrowthWords.nationalDue.first.window} · ${GrowthWords.given}'), findsOneWidget);
    await _tap(tester, GrowthWords.iap);
    expect(find.text(GrowthWords.iapSource), findsOneWidget);
    expect(find.text(GrowthWords.iapDue.first.name), findsOneWidget);
    expect(find.text(GrowthWords.recorded), findsOneWidget);
    await _tap(tester, GrowthWords.remind);
    expect(find.text(GrowthWords.reminded), findsOneWidget);
  });

  testWidgets('S8-03: a first visit is one dot with its z-score; nothing shown as due until her card is in', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProGrowth(first: true)));
    await tester.pumpAndSettle();
    expect(find.text(GrowthWords.firstLine), findsOneWidget);
    expect(find.text(GrowthWords.markGiven), findsNothing);
    expect(find.text(GrowthWords.firstRecorded), findsOneWidget);
    await _tap(tester, GrowthWords.askCard);
    expect(find.text(GrowthWords.askedCard), findsOneWidget);
  });

  testWidgets('S9-01: the pregnancy line from her plan, every stop at its week, results as filed', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPregnancy()));
    await tester.pumpAndSettle();
    expect(find.text(PregWords.week), findsOneWidget);
    expect(find.text(PregWords.dating), findsOneWidget);
    for (final st in PregWords.stops) {
      expect(find.text('Week ${st.week} · ${st.what}'), findsOneWidget);
    }
    expect(find.text(PregWords.rule), findsOneWidget);
  });

  testWidgets('S9-02: a missed visit is flagged first, with what was done and Remind or Book', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPregnancy()));
    await tester.pumpAndSettle();
    expect(find.text('${PregWords.missed} · week 24'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('${PregWords.missed} · week 24')).dy,
      lessThan(tester.getTopLeft(find.text(PregWords.plan)).dy),
    );
    await _tap(tester, PregWords.book);
    expect(find.text(PregWords.offered), findsOneWidget);
  });

  testWidgets('S9-03: no tool records or shows the baby’s sex; the page says so', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPregnancy()));
    await tester.pumpAndSettle();
    expect(find.text(PregWords.law), findsOneWidget);
    for (final word in ['boy', 'girl', 'male', 'female', 'gender']) {
      expect(find.textContaining(RegExp('\\b$word\\b', caseSensitive: false)), findsNothing, reason: word);
    }
    for (final st in PregWords.stops) {
      expect(st.line.toLowerCase(), isNot(contains('sex')));
    }
  });

  test('S10-02: a salt is matched by its name only, across combinations, case and spaces', () {
    final twice = GeriWords.twiceOver(GeriWords.meds);
    expect(twice.keys, ['pantoprazole']);
    expect([for (final m in twice['pantoprazole']!) m.by], ['Dr Anjali Mehta', 'Dr Vikram Iyer']);
    final combo = GeriWords.twiceOver([
      (name: 'A', salt: 'Calcium carbonate, Cholecalciferol', strength: '', how: '', by: 'x', when: ''),
      (name: 'B', salt: 'cholecalciferol', strength: '', how: '', by: 'y', when: ''),
    ]);
    expect(combo.keys, ['cholecalciferol']);
  });

  testWidgets('S10-01: every medicine from every doctor, as written, with who wrote it and when', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProAllMeds()));
    await tester.pumpAndSettle();
    expect(find.text(GeriWords.count(6, 3)), findsOneWidget);
    for (final m in GeriWords.meds) {
      expect(find.text(m.how), findsWidgets, reason: m.name);
      expect(find.text('${m.by} · ${m.when}'), findsWidgets, reason: m.name);
    }
  });

  testWidgets('S10-02: the same salt twice is flagged with both sources; a draft to the other doctor, sent by her', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProAllMeds()));
    await tester.pumpAndSettle();
    expect(find.text(GeriWords.twiceLine('pantoprazole')), findsOneWidget);
    await _tap(tester, GeriWords.write);
    expect(find.text(GeriWords.sent), findsNothing);
    await _tap(tester, 'Send');
    expect(find.text(GeriWords.sent), findsOneWidget);
    for (final word in ['stop', 'reduce', 'switch to', 'avoid', 'dangerous']) {
      final advice = find.byWidgetPredicate(
        (w) =>
            w is Text && w.data != GeriWords.rule && RegExp('\\b$word\\b', caseSensitive: false).hasMatch(w.data ?? ''),
      );
      expect(advice, findsNothing, reason: word);
    }
  });

  testWidgets('S10-03: interactions say nothing is checked yet; no unlicensed list; no salt twice is said', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(proPage(const ProAllMeds(one: true)));
    await tester.pumpAndSettle();
    expect(find.text(GeriWords.none), findsOneWidget);
    expect(find.text(GeriWords.twice), findsNothing);
    expect(find.text(GeriWords.interactionsTitle), findsOneWidget);
    expect(find.textContaining(RegExp('beers', caseSensitive: false)), findsNothing);
  });

  test('S11-01: percentiles and the split come from the readings; the split adds to 100', () {
    expect(GlucoseWords.percentile([1, 2, 3, 4, 5], 50), 3);
    expect(GlucoseWords.percentile([10, 20], 25), 12.5);
    final rs = GlucoseWords.readings(14);
    expect(rs.length, 14 * 96 - 28, reason: 'one night without the sensor');
    final bands = GlucoseWords.bands(rs);
    expect(bands, hasLength(24));
    for (final b in bands) {
      expect(b.p5 <= b.p25 && b.p25 <= b.p50 && b.p50 <= b.p75 && b.p75 <= b.p95, isTrue);
    }
    final split = GlucoseWords.split(rs, (low: 70, high: 180));
    expect(split.below + split.inside + split.above, 100);
    final wide = GlucoseWords.split(rs, (low: 40, high: 400));
    expect(wide.inside, 100);
  });

  testWidgets('S11-01: time in range in her range, the method and the trademark-free name', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProGlucose()));
    await tester.pumpAndSettle();
    final split = GlucoseWords.split(GlucoseWords.readings(14), (low: 70, high: 180));
    expect(find.text('${split.inside}%'), findsOneWidget);
    expect(find.text(GlucoseWords.inRange((low: 70, high: 180))), findsOneWidget);
    expect(find.textContaining(GlucoseWords.method), findsOneWidget);
    expect(find.textContaining('AGP'), findsNothing);
    expect(find.text(GlucoseWords.coverage(98)), findsOneWidget);
  });

  testWidgets('S11-02: with no range set, none is picked; hers is checked before it is kept', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProGlucose(range: null)));
    await tester.pumpAndSettle();
    expect(find.text(GlucoseWords.noRange), findsOneWidget);
    expect(find.text('time in range'), findsNothing);
    await _tap(tester, GlucoseWords.setRange);
    final fields = find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText));
    await tester.enterText(fields.first, '180');
    await tester.enterText(fields.last, '70');
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(GlucoseWords.save)));
    await tester.pumpAndSettle();
    expect(find.text(GlucoseWords.wrong), findsOneWidget);
    await tester.enterText(fields.first, '80');
    await tester.enterText(fields.last, '160');
    await tester.tap(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(GlucoseWords.save)));
    await tester.pumpAndSettle();
    expect(find.text('time in range'), findsOneWidget);
    expect(find.text(GlucoseWords.inRange((low: 80, high: 160))), findsOneWidget);
  });

  testWidgets('S11-03: fewer days than the consensus asks is said; the profile is still drawn', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProGlucose(days: 5)));
    await tester.pumpAndSettle();
    expect(find.text(GlucoseWords.few(5)), findsOneWidget);
    expect(find.text(GlucoseWords.coverage(34)), findsOneWidget);
  });

  test('S12-01: the LMS z-score is 0 at the median and follows the formula; percent predicted is measured over M', () {
    const r = (l: 1.2, m: 3.3, s: .115);
    expect(SpiroWords.zScore(3.3, r), closeTo(0, 1e-12));
    expect(SpiroWords.zScore(2.41, r), closeTo((math.pow(2.41 / 3.3, 1.2) - 1) / (1.2 * .115), 1e-12));
    expect(SpiroWords.percent(2.41, r), 73);
    expect(SpiroWords.z(-2.014), 'z −2.01');
    expect(SpiroWords.change('L', .22, 9.13), '+220 mL (+9%) after');
  });

  testWidgets('S12-01: every measure with percent predicted and z on the chosen GLI equation; switching recomputes', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProSpiro()));
    await tester.pumpAndSettle();
    final fev1 = SpiroWords.measures.first;
    expect(find.text(SpiroWords.globalSource), findsOneWidget);
    expect(find.text(SpiroWords.z(SpiroWords.zScore(fev1.before, fev1.global))), findsOneWidget);
    await _tap(tester, SpiroWords.gli2012);
    expect(find.text(SpiroWords.gli2012Source), findsOneWidget);
    expect(find.text(SpiroWords.z(SpiroWords.zScore(fev1.before, fev1.gli2012))), findsOneWidget);
    expect(find.text(SpiroWords.pct(SpiroWords.percent(fev1.before, fev1.gli2012))), findsOneWidget);
  });

  testWidgets('S12-02: after the bronchodilator, each value and its change in mL and percent', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProSpiro()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceCapsule, SpiroWords.after));
    await tester.pumpAndSettle();
    final fev1 = SpiroWords.measures.first;
    final d = fev1.after - fev1.before;
    expect(find.text(SpiroWords.change('L', d, 100 * d / fev1.before)), findsOneWidget);
    expect(find.text(SpiroWords.value(fev1.after, 'L')), findsOneWidget);
  });

  testWidgets('S12-03: no interpretation words anywhere', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProSpiro()));
    await tester.pumpAndSettle();
    for (final word in [
      'obstruct',
      'restrict',
      'normal',
      'abnormal',
      'mild',
      'moderate',
      'severe',
      'LLN',
      'reversib',
    ]) {
      expect(find.textContaining(RegExp(word, caseSensitive: false)), findsNothing, reason: word);
    }
  });

  testWidgets('S13-01: the culture as the lab printed it, every antibiotic with its letter and MIC', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProCulture()));
    await tester.pumpAndSettle();
    expect(find.text(CultureWords.organism), findsOneWidget);
    expect(find.text(CultureWords.legend), findsOneWidget);
    for (final r in CultureWords.rows) {
      final label = '${r.drug}: ${r.letter}, MIC ${r.mic}';
      expect(
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
        findsOneWidget,
        reason: r.drug,
      );
    }
  });

  testWidgets('S13-02: every flag is labelled as the hospital’s; a restricted start waits for his yes', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProCulture()));
    await tester.pumpAndSettle();
    expect(find.text(CultureWords.ruleTag), findsNWidgets(2));
    expect(find.text(CultureWords.biogramTag), findsOneWidget);
    expect(find.text(CultureWords.approved), findsNothing);
    await _tap(tester, CultureWords.ask);
    await _tap(tester, 'Send');
    expect(find.text(CultureWords.asked), findsOneWidget);
    for (final word in ['recommend', 'suggest', 'consider', 'switch to', 'start with']) {
      expect(find.textContaining(RegExp(word, caseSensitive: false)), findsNothing, reason: word);
    }
  });

  testWidgets('S13-03: no rules entered flags nothing and says so; still growing guesses nothing', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProCulture(rules: false)));
    await tester.pumpAndSettle();
    expect(find.text(CultureWords.noRules), findsOneWidget);
    expect(find.text(CultureWords.ruleTag), findsNothing);
    await tester.pumpWidget(proPage(const ProCulture(growing: true)));
    await tester.pumpAndSettle();
    expect(find.text(CultureWords.growingLine), findsOneWidget);
    expect(find.text(CultureWords.organism), findsNothing);
  });

  test('S14-02: DAS28 and CDAI follow their published formulas; bands are the scales’ own cut-offs', () {
    expect(RaWords.all(), hasLength(28));
    expect(RaWords.das28Esr(7, 4, 22, 50), closeTo(.56 * math.sqrt(7) + .28 * 2 + .70 * math.log(22) + .7, 1e-12));
    expect(RaWords.das28Crp(0, 0, 0, 0), closeTo(.96, 1e-12));
    expect(RaWords.cdai(7, 4, 5, 4), 20);
    expect(RaWords.band(RaScale.esr, 2.59), contains('remission'));
    expect(RaWords.band(RaScale.esr, 2.6), contains('low'));
    expect(RaWords.band(RaScale.esr, 3.2), contains('low'));
    expect(RaWords.band(RaScale.esr, 5.1), contains('moderate'));
    expect(RaWords.band(RaScale.esr, 5.11), contains('high'));
    expect(RaWords.band(RaScale.cdai, 2.8), contains('remission'));
    expect(RaWords.band(RaScale.cdai, 22), contains('moderate'));
    expect(RaWords.band(RaScale.cdai, 22.1), contains('high'));
    expect(RaWords.band(RaScale.crp, 4), startsWith('DAS28-CRP’s own band'));
  });

  testWidgets('S14-01: tapping a joint cycles tender, swollen, both, clear; the counts and score follow', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProJointCount()));
    await tester.pumpAndSettle();
    expect(find.text(RaWords.counts(7, 4)), findsWidgets);
    final knee = find.byWidgetPredicate((w) => w is Pressable && (w.semanticLabel ?? '').startsWith('Right knee:'));
    await tester.tap(knee);
    await tester.pumpAndSettle();
    expect(find.text(RaWords.counts(8, 4)), findsWidgets);
    await tester.tap(knee);
    await tester.pumpAndSettle();
    expect(find.text(RaWords.counts(7, 5)), findsWidgets);
    await tester.tap(knee);
    await tester.pumpAndSettle();
    expect(find.text(RaWords.counts(8, 5)), findsWidgets);
    expect(find.text(RaWords.das28Esr(8, 5, RaWords.esr, RaWords.gh).toStringAsFixed(2)), findsOneWidget);
    await tester.tap(knee);
    await tester.pumpAndSettle();
    expect(find.text(RaWords.counts(7, 4)), findsWidgets);
  });

  testWidgets('S14-02: each scale shows its formula and its own band, labelled as the scale’s', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProJointCount()));
    await tester.pumpAndSettle();
    expect(find.text(RaWords.formula(RaScale.esr)), findsOneWidget);
    expect(find.textContaining('DAS28-ESR’s own band'), findsOneWidget);
    await _tap(tester, 'DAS28-CRP');
    expect(find.text(RaWords.formula(RaScale.crp)), findsOneWidget);
    expect(find.text(RaWords.das28Crp(7, 4, RaWords.crp, RaWords.gh).toStringAsFixed(2)), findsOneWidget);
  });

  testWidgets('S14-03: CDAI takes his global on a stepper; Save keeps today’s point', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProJointCount(scale: RaScale.cdai)));
    await tester.pumpAndSettle();
    expect(find.text('20.0'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == 'Raise'));
    await tester.pumpAndSettle();
    expect(find.text('21.0'), findsOneWidget);
    await _tap(tester, RaWords.save);
    expect(find.text(RaWords.saved), findsOneWidget);
  });

  test('S15-02: the average is the mean of each number, rounded', () {
    expect(HeartWords.mean([(when: 'a', sys: 120, dia: 80), (when: 'b', sys: 131, dia: 85)]), (sys: 126, dia: 83));
    final m = HeartWords.mean(HeartWords.readings);
    expect(HeartWords.average(12, m.sys, m.dia), 'Average of 12 readings: 134/83 mmHg (the mean of each number)');
  });

  testWidgets('S15-01: each ECG is a card with where and when; opened, it says we don’t read it', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHeart()));
    await tester.pumpAndSettle();
    for (final e in HeartWords.list) {
      expect(find.text(e.from), findsOneWidget);
    }
    await tester.tap(find.text(HeartWords.list.first.from));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(PorcelainSheet), matching: find.text(HeartWords.noReading)), findsOneWidget);
    for (final word in ['sinus', 'rhythm', 'normal', 'abnormal', 'fibrillation', 'ischemi', 'infarct']) {
      expect(find.textContaining(RegExp(word, caseSensitive: false)), findsNothing, reason: word);
    }
  });

  testWidgets('S15-02 and S15-03: pressure as typed with its mean; the stent card on his medical ID', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHeart()));
    await tester.pumpAndSettle();
    expect(find.text(HeartWords.pressureFrom), findsOneWidget);
    expect(find.textContaining('Average of 12 readings'), findsOneWidget);
    for (final line in [HeartWords.stentKind, HeartWords.stentSize, HeartWords.stentDate, HeartWords.stentLot]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    expect(find.text(HeartWords.onId), findsOneWidget);
  });

  testWidgets('S15-04: his watch ECGs come in only with his yes; asking says so', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHeart(watch: false)));
    await tester.pumpAndSettle();
    expect(find.text('Single lead'), findsNothing);
    await _tap(tester, HeartWords.askWatch);
    expect(find.text(HeartWords.askedWatch), findsOneWidget);
  });

  testWidgets('S16-01: situation and background copied from the chart, every line with its time', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHandover()));
    await tester.pumpAndSettle();
    for (final l in [...SbarWords.s, ...SbarWords.b, SbarWords.vitals]) {
      expect(find.text(l.text), findsOneWidget, reason: l.text);
      expect(find.text('${SbarWords.fromChart}, ${l.at}'), findsWidgets, reason: l.at);
    }
  });

  testWidgets('S16-02: assessment and recommendation start blank; the handover waits for both', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHandover()));
    await tester.pumpAndSettle();
    CapsuleButton hand() => tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, SbarWords.handOver));
    expect(find.text(SbarWords.yours), findsNWidgets(2));
    expect(hand().onPressed, isNull);
    await tester.tap(find.text(SbarWords.yours).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Stable after extubation; drains settling.');
    await _tap(tester, 'Save');
    expect(find.text(SbarWords.waiting(['recommendation'])), findsOneWidget);
    expect(hand().onPressed, isNull);
    await tester.tap(find.text(SbarWords.yours));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '   ');
    await _tap(tester, 'Save');
    expect(find.text(SbarWords.yours), findsOneWidget, reason: 'blank words never count');
    await tester.tap(find.text(SbarWords.yours));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Drain output hourly; call me if over 200 mL an hour.');
    await _tap(tester, 'Save');
    expect(find.text(SbarWords.byYou), findsNWidgets(2));
    await _tap(tester, SbarWords.handOver);
    expect(find.text(SbarWords.handed), findsOneWidget);
  });

  testWidgets('S16-03: a newer chart value is shown and used only when he says so', (tester) async {
    setPhone(tester, const Size(390, 2200));
    await tester.pumpWidget(proPage(const ProHandover()));
    await tester.pumpAndSettle();
    expect(find.text(SbarWords.vitals.text), findsOneWidget);
    expect(find.text(SbarWords.newer), findsOneWidget);
    await _tap(tester, SbarWords.useNewer);
    expect(find.text(SbarWords.vitalsNew.text), findsOneWidget);
    expect(find.text(SbarWords.vitals.text), findsNothing);
    expect(find.text(SbarWords.used), findsOneWidget);
  });

  test('S17-02: weeks run Monday to Sunday and months by the calendar, counted from the logged dates', () {
    expect(SeizureWords.monday(DateTime(2026, 12, 8)), DateTime(2026, 12, 7));
    expect(SeizureWords.monday(DateTime(2026, 12, 6)), DateTime(2026, 11, 30));
    final weeks = SeizureWords.weeks(SeizureWords.list, 12);
    expect(weeks, hasLength(12));
    expect(weeks.last.$1, DateTime(2026, 12, 7));
    expect(weeks.first.$1, DateTime(2026, 9, 21));
    expect(weeks.firstWhere((w) => w.$1 == DateTime(2026, 9, 21)).$2, 2, reason: '22 and 27 Sept');
    expect(weeks.last.$2, 0);
    final months = SeizureWords.monthsBack(SeizureWords.list, 6);
    expect([for (final m in months) m.$2], [1, 2, 2, 4, 3, 1]);
    expect(months.map((m) => m.$2).reduce((a, b) => a + b), SeizureWords.list.length);
  });

  testWidgets('S17-01: every entry as logged, in his words, with who logged it', (tester) async {
    setPhone(tester, const Size(390, 3200));
    await tester.pumpWidget(proPage(const ProSeizures()));
    await tester.pumpAndSettle();
    for (final e in SeizureWords.list) {
      expect(find.text(e.words), findsOneWidget, reason: e.words);
    }
    expect(find.text('Logged by his mother, Sunita, with his yes'), findsOneWidget);
    expect(find.text(SeizureWords.since(3)), findsOneWidget);
  });

  testWidgets('S17-02: by week or by month, with the zero said honestly for each', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProSeizures()));
    await tester.pumpAndSettle();
    expect(find.text(SeizureWords.zero(false)), findsOneWidget);
    expect(find.text('Dashed: ${SeizureWords.change}.'), findsOneWidget);
    await _tap(tester, SeizureWords.byMonth);
    expect(find.text(SeizureWords.zero(true)), findsOneWidget);
    expect(find.text('Dashed: ${SeizureWords.change}.'), findsNothing);
  });

  testWidgets('S17-03: nothing logged is said, with no chart', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProSeizures(none: true)));
    await tester.pumpAndSettle();
    expect(find.text(SeizureWords.none), findsOneWidget);
    expect(find.text(SeizureWords.byWeek), findsNothing);
  });
}
