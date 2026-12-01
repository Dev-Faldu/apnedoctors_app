// Her space, in depth (HD): every part at 360x640 and 390x844, text at 100% and 200%. Reduced motion, so every frame
// is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/her_deep_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/her/her_deep.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;

import '../support/fonts.dart';
import '../support/her_deep_driver.dart';
import '../support/her_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Future<void> _part(
  WidgetTester tester,
  HerPart part,
  Size size,
  double scale,
  GlobalKey key, {
  FakeHerDeepService? service,
  FakeHerService? her,
  bool teen = false,
}) => pumpHerDeep(tester, part, size: size, textScale: scale, key: key, service: service, her: her, teen: teen);

final Map<String, _Setup> _states = {
  'home_tiles': (tester, size, scale, key) async {
    await pumpHer(tester, size: size, textScale: scale, key: key, service: herWithCycles(), onOpen: (_) {});
    await tester.ensureVisible(find.text(HerDeepCopy.moreLabel));
    await tester.pump();
  },
  'log': (tester, size, scale, key) async {
    await _part(tester, HerPart.log, size, scale, key);
    await herTap(tester, find.text('Medium'));
    await herTap(tester, find.text('A little'));
    await herTap(tester, find.text('Cup'));
    await _top(tester);
  },
  'first_period': (tester, size, scale, key) async {
    await _part(tester, HerPart.first, size, scale, key, teen: true);
  },
  'tell': (tester, size, scale, key) async {
    await _part(tester, HerPart.tell, size, scale, key, teen: true);
  },
  'worth_a_look': (tester, size, scale, key) async {
    await _part(tester, HerPart.doctor, size, scale, key, teen: true);
  },
  'where': (tester, size, scale, key) async {
    await _part(tester, HerPart.where, size, scale, key, service: FakeHerDeepService(stage: HerStage.pregnant));
  },
  'trying': (tester, size, scale, key) async {
    await _part(
      tester,
      HerPart.trying,
      size,
      scale,
      key,
      service: FakeHerDeepService(stage: HerStage.trying),
      her: herWithCycles()..stage = HerStage.trying,
    );
  },
  'pregnant_ask': (tester, size, scale, key) async {
    await _part(tester, HerPart.pregnant, size, scale, key, service: FakeHerDeepService(stage: HerStage.pregnant));
  },
  'pregnant_weeks': (tester, size, scale, key) async {
    await _part(
      tester,
      HerPart.pregnant,
      size,
      scale,
      key,
      service: FakeHerDeepService(
        stage: HerStage.pregnant,
        life: HerLife(dueOn: herDay.add(const Duration(days: 129))),
      ),
    );
  },
  'after_low': (tester, size, scale, key) async {
    await _part(
      tester,
      HerPart.after,
      size,
      scale,
      key,
      service: FakeHerDeepService(
        stage: HerStage.afterBirth,
        life: HerLife(bornOn: herDay.subtract(const Duration(days: 20))),
        logs: {herDay: HerLog(day: herDay, afterMood: AfterMood.low)},
      ),
    );
  },
  'gentle': (tester, size, scale, key) async {
    await _part(tester, HerPart.loss, size, scale, key);
  },
  'changes': (tester, size, scale, key) async {
    await _part(
      tester,
      HerPart.change,
      size,
      scale,
      key,
      service: FakeHerDeepService(
        stage: HerStage.changing,
        logs: {
          for (var i = 0; i < 6; i++)
            herAgo(i): HerLog(
              day: herAgo(i),
              change: {Change.hotFlushes: (i + 1) % 3, Change.sleepTrouble: i % 2, Change.moodDips: i == 2 ? 2 : 0},
            ),
        },
      ),
      her: herWithCycles()..stage = HerStage.changing,
    );
  },
  'private': (tester, size, scale, key) async {
    await _part(tester, HerPart.private, size, scale, key);
  },
  'private_delete': (tester, size, scale, key) async {
    await _part(tester, HerPart.private, size, scale, key);
    await herTap(tester, find.text(HerDeepCopy.deleteAll));
  },
  'not_for_age': (tester, size, scale, key) async {
    await _part(tester, HerPart.trying, size, scale, key, teen: true);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('her space deep ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('her_deep/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
