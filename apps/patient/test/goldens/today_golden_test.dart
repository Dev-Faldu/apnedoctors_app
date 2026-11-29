// Today: the aura at dawn, day, dusk and night; his Today; SOS; the Ask sheet talking and screening; at 360x640 and
// 390x844, text at 100% and 200% (GI-60). Reduced motion, so every frame is exact. Regenerate after an approved
// design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/space/space.dart' show SpaceKind;
import 'package:apnedoctors/features/today/today.dart';

import '../support/fonts.dart';
import '../support/today_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'dawn': (tester, size, scale, key) async => pumpToday(tester, size: size, textScale: scale, key: key, hour: 6),
  'day': (tester, size, scale, key) async => pumpToday(tester, size: size, textScale: scale, key: key, hour: 11),
  'dusk': (tester, size, scale, key) async => pumpToday(tester, size: size, textScale: scale, key: key, hour: 18),
  'night': (tester, size, scale, key) async => pumpToday(tester, size: size, textScale: scale, key: key, hour: 23),
  'his': (tester, size, scale, key) async =>
      pumpToday(tester, size: size, textScale: scale, key: key, hour: 15, kind: SpaceKind.his, name: 'Arjun'),
  'sos': (tester, size, scale, key) async {
    await pumpToday(tester, size: size, textScale: scale, key: key);
    await tapToday(tester, find.bySemanticsLabel(RegExp('^${TodayCopy.sos}')));
  },
  'ask': (tester, size, scale, key) async {
    await pumpToday(tester, size: size, textScale: scale, key: key);
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.suggestions.first), const Duration(milliseconds: 1500));
  },
  'ask_screened': (tester, size, scale, key) async {
    await pumpToday(
      tester,
      size: size,
      textScale: scale,
      key: key,
      ask: FakeAskService(
        answer: const AskScreened(
          "I'm really glad you told me. You don't have to carry this alone. Please talk to someone right now: "
          'Tele-MANAS is free, day and night, and private: 14416. If you\'re in danger, call 112.',
          ['14416', '112'],
        ),
      ),
    );
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.askHint));
    await tester.enterText(find.byType(EditableText).last, 'i feel like i cant do this');
    await tapToday(tester, find.bySemanticsLabel(TodayCopy.send), const Duration(milliseconds: 1200));
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('today ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('today/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
