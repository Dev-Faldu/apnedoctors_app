// What people pay for, made to feel like it (MEM-01–MEM-05): the member card, its badge and mark, and the plans' words,
// every size and text, day and night, with motion and without; the light moves on its own layer; only true words.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/members.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/screens/patient/p4_plans_system.dart';
import 'package:apnedoctors/screens/pro/pro6_account.dart' show AccountWords;

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _cards({bool night = false, double text = 1, bool still = false, VoidCallback? onTap}) => phone(
  PorcelainScope(
    mode: night ? PorcelainMode.night : PorcelainMode.day,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          MemberCard(
            tier: MemberTier.plus,
            title: PlanWords.plus,
            price: PlanWords.plusPrice,
            badge: const MemberBadge(PlanWords.freeWeek),
            lines: PlanWords.plusLines,
            shine: MemberShine.loop,
            onTap: onTap,
          ),
          const SizedBox(height: 20),
          const MemberCard(
            tier: MemberTier.family,
            title: PlanWords.family,
            price: PlanWords.familyPrice,
            badge: MemberBadge(PlanWords.freeWeek),
            lines: PlanWords.familyLines,
          ),
          const SizedBox(height: 20),
          const MemberCard(tier: MemberTier.pro, title: 'Pro', price: '₹4,990 a year', compact: true),
        ],
      ),
    ),
  ),
  textScale: text,
  reducedMotion: still,
);

int _lines(WidgetTester tester, String text) {
  final p = tester.renderObject<RenderParagraph>(find.text(text));
  final boxes = p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
  return boxes.map((b) => b.top.round()).toSet().length;
}

void main() {
  setUpAll(loadAppFonts);

  for (final (size, text, night, still) in [
    (const Size(360, 640), 1.0, false, false),
    (const Size(360, 640), 2.0, true, false),
    (const Size(390, 844), 2.0, false, true),
    (const Size(390, 844), 1.0, true, true),
  ]) {
    testWidgets('MEM-01 ${size.width.toInt()}×${size.height.toInt()}, text ×$text, ${night ? 'night' : 'day'}'
        '${still ? ', reduced motion' : ''}: every plan’s card whole, its name on one line', (tester) async {
      setPhone(tester, size);
      await tester.pumpWidget(_cards(night: night, text: text, still: still));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(tester.takeException(), isNull);
      for (final name in [PlanWords.plus, PlanWords.family, 'Pro']) {
        expect(_lines(tester, name), 1, reason: '$name stays whole');
      }
      expect(find.text(PlanWords.freeWeek), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('MEM-02 the light crosses on its own layer: frames mid-light redraw no words', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_cards());
    await tester.pump(const Duration(milliseconds: 500));
    var objects = 0;
    final words = <String>[];
    debugOnProfilePaint = (o) {
      objects++;
      if (o is RenderParagraph) words.add(o.text.toPlainText());
    };
    try {
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
    } finally {
      debugOnProfilePaint = null;
    }
    expect(words, isEmpty);
    expect(objects, lessThanOrEqualTo(12));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('MEM-03 reduced motion: no light at all; a single pass ends, and a press shines it again', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_cards(still: true));
    await tester.pump();
    final layers = find.descendant(of: find.byType(MemberCard), matching: find.byType(IgnorePointer));
    expect(layers, findsNothing, reason: 'no light layer with reduced motion');
    var taps = 0;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      phone(
        PorcelainScope(
          mode: PorcelainMode.day,
          child: Center(
            child: MemberCard(tier: MemberTier.family, title: PlanWords.family, onTap: () => taps++),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(tester.hasRunningAnimations, isFalse, reason: 'a single pass ends');
    await tester.tap(find.text(PlanWords.family));
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
    expect(tester.hasRunningAnimations, isTrue, reason: 'pressed, the light crosses again');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
  });

  test('MEM-04 the plans promise only what’s true: the assistant, never a booking fee or delivery taken away', () {
    final all = [
      PlanWords.careFree,
      PlanWords.freeRightLine,
      PlanWords.freeLine,
      ...PlanWords.plusLines,
      ...PlanWords.familyLines,
      PlanWords.welcomeLine,
      PlanWords.afterWeek,
    ].join(' ').toLowerCase();
    for (final never in ['booking fee', 'delivery', 'save ₹', 'saving', 'hurry', 'only today', 'last chance']) {
      expect(all.contains(never), isFalse, reason: never);
    }
    expect(PlanWords.careFree, contains('free on every plan'));
    expect(PlanWords.plusLines.first, contains('assistant'));
    expect(AccountWords.freeNote, contains('never sold'));
  });

  testWidgets('MEM-05 the member mark and badge read in both lights', (tester) async {
    for (final night in [false, true]) {
      await tester.pumpWidget(
        phone(
          PorcelainScope(
            mode: night ? PorcelainMode.night : PorcelainMode.day,
            child: const Center(child: MemberBadge('Plus')),
          ),
        ),
      );
      await tester.pump();
      final c = night ? PorcelainColors.night : PorcelainColors.day;
      final t = tester.widget<Text>(find.text('Plus'));
      expect(t.style!.color, c.plusDeep);
      expect(find.byType(MemberMark), findsOneWidget);
    }
  });
}
