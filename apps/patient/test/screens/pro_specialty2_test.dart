// Pro specialty tools, part 2 (S18 onward). Case IDs:
// S18: each study named with where and when (S18-01); scrolling locked by position in the head, not slice number;
// unlocked, each on its own (S18-02); one study shown alone and said so (S18-03).

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/kit.dart' show Pressable, ToggleRow;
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
}
