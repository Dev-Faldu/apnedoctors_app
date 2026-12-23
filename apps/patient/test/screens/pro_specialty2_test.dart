// Pro specialty tools, part 2 (S18 onward). Case IDs:
// S18: each study named with where and when (S18-01); scrolling locked by position in the head, not slice number;
// unlocked, each on its own (S18-02); one study shown alone and said so (S18-03).
// S19: sessions as the unit recorded them (S19-01); a record not sent, never filled in, Ask the unit (S19-02); eGFR by
// CKD-EPI 2021, not worked out once dialysis starts (S19-03); weights doctor-side with the dry weight his own (S19-04).

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/kit.dart' show CapsuleButton, Pressable, TakenPill, ToggleRow;
import 'package:apnedoctors/screens/pro/pro3_specialty2.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/pro_harness.dart';

Future<void> _press(WidgetTester tester, String label) async {
  final f = find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  test('S18-02: locking matches by position in the head, not by slice number', () {
    expect(ScanWords.at(0, 24), 0);
    expect(ScanWords.at(23, 24), 1);
    expect(ScanWords.sliceAt(ScanWords.at(23, 24), 30), 29);
    expect(ScanWords.sliceAt(ScanWords.at(12, 24), 30), 15);
    expect(ScanWords.sliceAt(ScanWords.at(11, 24), 30), 14);
  });

  testWidgets('S18-01: both studies named with where and when, each slice said', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProScans()));
    await tester.pumpAndSettle();
    for (final st in ScanWords.studies) {
      expect(find.text(st.name), findsOneWidget);
      expect(find.text(st.when), findsOneWidget);
    }
    expect(find.text(ScanWords.slice(11, 24)), findsOneWidget);
    expect(find.text(ScanWords.slice(14, 30)), findsOneWidget);
    expect(find.text(ScanWords.rule), findsOneWidget);
  });

  testWidgets('S18-02: locked, the other study follows; unlocked, each moves alone; locked again, they line up', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProScans()));
    await tester.pumpAndSettle();
    await _press(tester, '${ScanWords.next}, Before');
    expect(find.text(ScanWords.slice(12, 24)), findsOneWidget);
    expect(find.text(ScanWords.slice(15, 30)), findsOneWidget);
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();
    await _press(tester, '${ScanWords.next}, Now');
    await _press(tester, '${ScanWords.next}, Now');
    expect(find.text(ScanWords.slice(12, 24)), findsOneWidget, reason: 'Before stays put');
    expect(find.text(ScanWords.slice(17, 30)), findsOneWidget);
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();
    expect(find.text(ScanWords.slice(15, 30)), findsOneWidget, reason: 'Now lines up with Before again');
  });

  testWidgets('S18-02: a drag down a scan moves through it', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProScans()));
    await tester.pumpAndSettle();
    final scan = find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('Now, '));
    await tester.drag(scan, const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(find.text(ScanWords.slice(14, 30)), findsNothing, reason: 'Now moved on from slice 15');
    expect(find.text(ScanWords.slice(11, 24)), findsNothing, reason: 'Before followed, locked');
    final now = find.textContaining(RegExp(r'^Slice \d+ of 30$')).evaluate().single.widget as Text;
    expect(int.parse(now.data!.split(' ')[1]), greaterThan(16));
  });

  testWidgets('S18-03: one study is shown alone, with no lock, and says why', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProScans(one: true)));
    await tester.pumpAndSettle();
    expect(find.text(ScanWords.oneLine), findsOneWidget);
    expect(find.byType(ToggleRow), findsNothing);
    expect(find.text('Before'), findsNothing);
  });

  test('S19-03: CKD-EPI 2021 gives the published values, from his age on the day', () {
    expect(KidneyWords.egfrOf(1.0, 50, female: false).round(), 92);
    expect(KidneyWords.egfrOf(0.7, 50, female: true).round(), 105);
    expect(KidneyWords.ageOn(DateTime(2025, 3, 13)), 59);
    expect(KidneyWords.ageOn(DateTime(2025, 3, 14)), 60);
    final ts = KidneyWords.tests_;
    expect(KidneyWords.egfrFor(ts.first, dialysis: true), 22);
    expect(KidneyWords.egfrFor(ts[6], dialysis: true), 8);
    expect(KidneyWords.egfrFor(ts.last, dialysis: true), isNull, reason: 'after dialysis started');
    expect(KidneyWords.egfrFor(ts.last, dialysis: false), 7);
  });

  testWidgets('S19-01: a session as the unit recorded it, with its own words when it stopped early', (tester) async {
    setPhone(tester, const Size(390, 3000));
    await tester.pumpWidget(proPage(const ProKidney()));
    await tester.pumpAndSettle();
    expect(find.text('3 h 10 min of 4 h prescribed'), findsOneWidget);
    expect(find.text('“Cramps in the last hour. Stopped at his request.”'), findsOneWidget);
    expect(find.text('Recorded by Nurse Kavya, 1:20 pm'), findsOneWidget);
    await _press(tester, 'Mon 30 Nov: 4 h of 4 h');
    expect(find.text('4 h of 4 h prescribed'), findsOneWidget);
    expect(find.text('Stopped early. The unit wrote:'), findsNothing);
    expect(find.text('68.6 kg before · 66.3 kg after · 2.3 kg off'), findsOneWidget);
  });

  testWidgets('S19-04: weights stay doctor-side, and the dry weight is the one he set', (tester) async {
    setPhone(tester, const Size(390, 3000));
    await tester.pumpWidget(proPage(const ProKidney()));
    await tester.pumpAndSettle();
    expect(find.text(KidneyWords.dry), findsOneWidget);
    expect(find.text(KidneyWords.weightsLine), findsOneWidget);
  });

  testWidgets('S19-02: a record the unit hasn\'t sent is never filled in; Ask the unit', (tester) async {
    setPhone(tester, const Size(390, 3000));
    await tester.pumpWidget(proPage(const ProKidney(thisWeek: true)));
    await tester.pumpAndSettle();
    expect(find.text(KidneyWords.notSent), findsOneWidget);
    expect(find.textContaining(' kg before'), findsNothing);
    await tester.tap(find.widgetWithText(CapsuleButton, KidneyWords.ask));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TakenPill, KidneyWords.asked), findsOneWidget);
  });

  testWidgets('S19-03: eGFR isn\'t worked out after dialysis starts; not on dialysis, it is, with no week', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 3000));
    await tester.pumpWidget(proPage(const ProKidney()));
    await tester.pumpAndSettle();
    expect(find.text(KidneyWords.noEgfr), findsNWidgets(2));
    await tester.pumpWidget(proPage(const ProKidney(dialysis: false)));
    await tester.pumpAndSettle();
    expect(find.text(KidneyWords.noEgfr), findsNothing);
    expect(find.text(KidneyWords.nothingWeek), findsOneWidget);
    expect(find.text(KidneyWords.lastWeek), findsNothing);
  });
}
