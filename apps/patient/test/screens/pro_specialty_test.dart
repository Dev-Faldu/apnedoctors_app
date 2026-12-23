// Pro's specialty tools (deep 12), one screen at a time. Case IDs in names.
//
// S4: anything missing leads its case in `warning`, with what was done while she was away and one next step (S4-01);
// the WHO checklist waits until theatre and keeps each tick's time (S4-02); no case today in words (S4-03).

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/kit.dart' show PorcelainSheet;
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
}
