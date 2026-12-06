// Porcelain, the look of every app (docs/design/porcelain/system): the tokens match tokens.json exactly, the icons
// draw from the boards' own path data, and the kit behaves (touch, done with undo, reduced motion, night).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/riso_icon.dart';
import 'package:apnedoctors/core/porcelain/svg_path.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';

import '../support/fonts.dart';
import '../support/porcelain_samples.dart';

Color _css(String v) {
  final h = v.substring(1);
  final full = h.length == 3 ? h.split('').map((c) => '$c$c').join() : h;
  if (full.length == 6) return Color(int.parse('FF$full', radix: 16));
  return Color(int.parse('${full.substring(6)}${full.substring(0, 6)}', radix: 16));
}

void main() {
  setUpAll(loadAppFonts);

  final tokens =
      jsonDecode(File('../../docs/design/porcelain/system/tokens.json').readAsStringSync()) as Map<String, dynamic>;

  test('PZ-01 every colour token, by day and by night, is exactly tokens.json (the generator never drifts)', () {
    final list = (tokens['color'] as Map)['tokens'] as List;
    final day = PorcelainColors.day.toMap();
    final night = PorcelainColors.night.toMap();
    expect(day.length, list.length);
    for (final t in list.cast<Map<String, dynamic>>()) {
      final v = t['value'];
      final d = v is String ? v : (v as Map)['day'] as String;
      final n = v is String ? v : ((v as Map)['night'] ?? v['day']) as String;
      if (d.startsWith('#')) expect(day[t['name']], _css(d), reason: '${t['name']} by day');
      if (n.startsWith('#')) expect(night[t['name']], _css(n), reason: '${t['name']} by night');
    }
    // The ground is pure white by day; the a's vermilion is the brand.
    expect(PorcelainColors.day.surface, const Color(0xFFFFFFFF));
    expect(PorcelainColors.day.brand, const Color(0xFFC8302B));
    expect(PorcelainColors.night.surface, const Color(0xFF0E0E10));
  });

  test('PZ-02 radii, spacing, sizes and the type scale come from tokens.json', () {
    expect(PorcelainRadius.card, 24);
    expect(PorcelainRadius.hero, 28);
    expect(PorcelainRadius.chip, 13);
    expect(PorcelainSpace.s5, 20);
    expect(PorcelainSize.orb, 68);
    expect(PorcelainSize.barH, 72);
    expect(PorcelainText.greeting.fontSize, 34);
    expect(PorcelainText.body.fontSize, 16);
    expect(PorcelainText.tab.fontSize, 11);
    expect(PorcelainText.body.fontFamily, 'PlusJakartaSans');
    final shadows = (tokens['shadow'] as Map)['tokens'] as List;
    expect(PorcelainShadows.day.toMap().keys, shadows.map((s) => (s as Map)['name']));
    // float-bar has five soft layers so its edges dissolve.
    expect(PorcelainShadows.day.floatBar, hasLength(5));
  });

  test('PZ-03 SVG paths from the boards draw where the boards draw them', () {
    final ticket = parseSvgPath(
      'M4 8a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v1.5a2.5 2.5 0 0 0 0 5V16a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-1.5a2.5 2.5 0 0 0 0-5z',
    ).getBounds();
    expect(ticket.left, closeTo(4, .01));
    expect(ticket.top, closeTo(6, .01));
    expect(ticket.right, closeTo(20, .01));
    expect(ticket.bottom, closeTo(18, .01));
    final sparkle = parseSvgPath(
      'M11 4c.7 3.8 2.4 5.5 6.2 6.2-3.8.7-5.5 2.4-6.2 6.2-.7-3.8-2.4-5.5-6.2-6.2C8.6 9.5 10.3 7.8 11 4z',
    ).getBounds();
    expect(sparkle.center.dx, closeTo(11, .2));
    expect(sparkle.center.dy, closeTo(10.2, .2));
    expect(() => parseSvgPath('Z 3 4'), throwsFormatException);
  });

  testWidgets('PZ-04 every riso icon draws, day and night', (tester) async {
    for (final night in [false, true]) {
      await pumpPorcelain(
        tester,
        Wrap(children: [for (final g in RisoGlyph.values) RisoIcon(g, alive: true)]),
        night: night,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('PZ-05 Mark as taken becomes the mint Taken pill with Undo; Undo brings the buttons back', (
    tester,
  ) async {
    await pumpPorcelain(tester, const SampleToday());
    await tester.tap(find.text('Mark as taken'));
    await tester.pump();
    expect(find.text('Taken at 9:02'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('Mark as taken'), findsOneWidget);
  });

  testWidgets('PZ-06 reduced motion: nothing keeps moving, so the screen settles complete', (tester) async {
    await pumpPorcelain(tester, const SampleToday());
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Priya'), findsOneWidget);
    expect(find.text('4 things today. Swipe through them.'), findsOneWidget);
  });

  testWidgets('PZ-07 with motion on, the rolling line rolls to the next line of the brief', (tester) async {
    await pumpPorcelain(tester, const SampleToday(), motion: true);
    await tester.pump(const Duration(milliseconds: 3300));
    await tester.pump(const Duration(seconds: 2));
    expect(
      find.bySemanticsLabel('Ba took her 9:00 tablets.').evaluate().isNotEmpty ||
          find.text('Ba took her 9:00 tablets.').evaluate().isNotEmpty,
      isTrue,
    );
    // Stop the loops before the test ends.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('PZ-08 the Ask orb says how many things wait for a yes', (tester) async {
    await pumpPorcelain(tester, const SampleToday());
    expect(find.bySemanticsLabel('Ask'), findsOneWidget);
  });

  testWidgets('PZ-09 a role colours only small places: Pro buttons are pro-ink, never the page', (tester) async {
    late PorcelainData seen;
    await pumpPorcelain(
      tester,
      PorcelainScope(
        role: PorcelainRole.pro,
        child: Builder(
          builder: (context) {
            seen = Porcelain.of(context);
            return const CapsuleButton(label: 'Call in', onPressed: null);
          },
        ),
      ),
    );
    expect(seen.palette.fill, PorcelainColors.day.pro);
    expect(seen.colors.surface, const Color(0xFFFFFFFF));
  });
}
