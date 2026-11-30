// The one icon set: every glyph draws, at small and large sizes, in any colour.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/theme/tokens.dart';
import 'package:apnedoctors/shared/widgets/ad_icon.dart';

void main() {
  testWidgets('every glyph paints at 16, 24 and 56 without throwing, and says nothing to a screen reader', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            for (final g in AdGlyph.values)
              for (final s in [16.0, 24.0, 56.0]) AdIcon(g, size: s, color: AdColors.raniText),
          ],
        ),
      ),
    );
    expect(find.byType(AdIcon), findsNWidgets(AdGlyph.values.length * 3));
    expect(t.takeException(), isNull);
    final handle = t.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('.')), findsNothing);
    handle.dispose();
  });

  test('a painter repaints only when what it draws changes', () {
    const a = AdIconPainter(AdGlyph.lock, AdColors.ink);
    expect(a.shouldRepaint(const AdIconPainter(AdGlyph.lock, AdColors.ink)), isFalse);
    expect(a.shouldRepaint(const AdIconPainter(AdGlyph.eye, AdColors.ink)), isTrue);
    expect(a.shouldRepaint(const AdIconPainter(AdGlyph.lock, AdColors.vermilion)), isTrue);
  });
}
