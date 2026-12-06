// Porcelain's kit, rebuilding the founder's boards (docs/design/porcelain/canvas): Today, G1, a full moment and a
// detail page, by day and by night, at 360x640 and 390x844, text at 100% and 200%. Motion off, so every frame is exact.
// Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/porcelain_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';
import '../support/porcelain_samples.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

final _screens = <String, Widget>{
  'today': const SampleToday(),
  'number': const SampleNumber(),
  'token': const SampleTokenMoment(),
  'journey': const SampleJourney(),
};

void main() {
  setUpAll(loadAppFonts);

  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    for (final night in [false, true]) {
      for (final size in _sizes) {
        for (final scale in _scales) {
          if (night && scale != 1) continue; // night is a colour check; large text is checked by day
          final file =
              '${name}_${night ? 'night' : 'day'}_${size.width.toInt()}x${size.height.toInt()}'
              '_text${(scale * 100).toInt()}';
          testWidgets('PZ golden $file', (tester) async {
            final key = GlobalKey();
            // Porcelain is made of soft shadows: draw them as they are (tests draw solid shapes by default).
            debugDisableShadows = false;
            await pumpPorcelain(tester, screen, size: size, textScale: scale, night: night, key: key);
            await tester.pumpAndSettle();
            await expectLater(find.byKey(key), matchesGoldenFile('porcelain/$file.png'));
            debugDisableShadows = true;
          });
        }
      }
    }
  }
}
