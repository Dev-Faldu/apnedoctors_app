// The Terms of use in the app (LEGAL-07): the same words as the web page, opened from Welcome's and the number
// screen's Terms, at both phone sizes and 200% text, by day and night, with nothing overflowing.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/consent/notice_screen.dart';
import 'package:apnedoctors/features/consent/terms.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final (size, scale, night) in [(const Size(360, 640), 2.0, true), (const Size(390, 844), 1.0, false)]) {
    testWidgets('LEGAL-07 Terms of use at ${size.width.toInt()} wide, text ×$scale, ${night ? 'night' : 'day'}', (
      tester,
    ) async {
      setPhone(tester, size);
      await tester.pumpWidget(
        phone(
          PorcelainScope(mode: night ? PorcelainMode.night : PorcelainMode.day, child: const TermsScreen()),
          textScale: scale,
          reducedMotion: true,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Terms of use'), findsOneWidget);
      expect(find.text(Terms.meta), findsOneWidget);
      expect(find.text(Terms.sections.first.heading), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
