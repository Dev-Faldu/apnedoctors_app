// Notifications (GS8): choosing, a kind turned off, and you're in, at 360x640 and 390x844, text at 100% and 200%
// (GI-60). Reduced motion, so every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/notify/notify.dart';

import '../support/fonts.dart';
import '../support/notify_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'choosing': (tester, size, scale, key) async {
    await pumpNotify(tester, size: size, textScale: scale, key: key);
  },
  'visits_off': (tester, size, scale, key) async {
    await pumpNotify(tester, size: size, textScale: scale, key: key);
    await tapNotify(tester, find.bySemanticsLabel(NotifyKind.visits.label));
    await _top(tester);
  },
  'in': (tester, size, scale, key) async {
    await pumpNotify(tester, size: size, textScale: scale, key: key);
    await tapNotify(tester, find.text(NotifyCopy.turnOn), const Duration(milliseconds: 1500));
    await _top(tester);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('notifications ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('notify/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
