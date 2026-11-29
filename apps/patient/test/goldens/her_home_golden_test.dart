// Her space, the lotus (HS1): every state at 360x640 and 390x844, text at 100% and 200% (GI-60). Reduced motion, so
// every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;

import '../support/fonts.dart';
import '../support/her_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
}

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'empty': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key);
  },
  'day1': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.text(HerCopy.started));
    await _top(tester);
  },
  'strong_days': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key, service: herWithCycles());
  },
  'on_period': (tester, size, scale, key) async {
    await pumpHer(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeHerService(
        periods: [HerPeriod(herAgo(31), herAgo(27)), HerPeriod(herAgo(2))],
        days: {
          herDay: {Feeling.cramps, Feeling.low},
        },
      ),
    );
  },
  'teen_waiting': (tester, size, scale, key) async {
    await pumpHer(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeHerService(stage: HerStage.firstPeriodWaiting, teen: true),
    );
  },
  'pregnant': (tester, size, scale, key) async {
    await pumpHer(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeHerService(stage: HerStage.pregnant),
    );
  },
  'start_sheet': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.text(HerCopy.startedEarlier));
    await _tap(tester, find.bySemanticsLabel(HerCopy.yesterday));
  },
  'safe_teen': (tester, size, scale, key) async {
    await pumpHer(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeHerService(stage: HerStage.periods, teen: true),
    );
    await _tap(tester, find.bySemanticsLabel(HerCopy.safeCircle));
  },
  'failed': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key, service: FakeHerService(loads: false));
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('her space ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('her/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
