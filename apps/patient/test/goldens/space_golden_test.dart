// Your space, the welcome (GS6): her space (adult and teen), his space, your space, each step, at 360x640 and
// 390x844, text at 100% and 200% (GI-60). Reduced motion, so every frame is exact. Regenerate after an approved
// design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/space/space.dart';

import '../support/fonts.dart';
import '../support/space_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'her_welcome': (tester, size, scale, key) async {
    await pumpSpace(tester, size: size, textScale: scale, key: key);
  },
  'her_where': (tester, size, scale, key) async {
    await pumpSpace(tester, size: size, textScale: scale, key: key);
    await tapAndSettle(tester, find.text(SpaceCopy.open));
    await tapAndSettle(tester, find.text(HerStage.periods.label));
    await _top(tester);
  },
  'her_ready': (tester, size, scale, key) async {
    await pumpSpace(tester, size: size, textScale: scale, key: key);
    await tapAndSettle(tester, find.text(SpaceCopy.open));
    await tapAndSettle(tester, find.text(HerStage.periods.label));
    await tapAndSettle(tester, find.text(SpaceCopy.next));
    await _top(tester);
  },
  'her_confirm': (tester, size, scale, key) async {
    await pumpSpace(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeSpaceService(check: const GenderCheck(checked: false, woman: false)),
    );
    await tapAndSettle(tester, find.text(SpaceCopy.open));
    await tapAndSettle(tester, find.bySemanticsLabel(SpaceCopy.chooseFile));
    await tester.enterText(find.byType(EditableText), '2468');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 400));
    await _top(tester);
  },
  'her_closed': (tester, size, scale, key) async {
    await pumpSpace(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeSpaceService(check: const GenderCheck(checked: true, woman: false)),
    );
    await tapAndSettle(tester, find.text(SpaceCopy.open));
  },
  'teen_welcome': (tester, size, scale, key) async {
    await pumpSpace(tester, teen: true, size: size, textScale: scale, key: key);
  },
  'teen_where': (tester, size, scale, key) async {
    await pumpSpace(tester, teen: true, size: size, textScale: scale, key: key);
    await tapAndSettle(tester, find.text(SpaceCopy.open));
    await _top(tester);
  },
  'his_welcome': (tester, size, scale, key) async {
    await pumpSpace(tester, kind: SpaceKind.his, size: size, textScale: scale, key: key);
  },
  'your_welcome': (tester, size, scale, key) async {
    await pumpSpace(tester, kind: SpaceKind.your, size: size, textScale: scale, key: key);
  },
  'your_topics': (tester, size, scale, key) async {
    await pumpSpace(tester, kind: SpaceKind.your, size: size, textScale: scale, key: key);
    await tapAndSettle(tester, find.text(SpaceCopy.open));
    await tapAndSettle(tester, find.text(SpaceTopic.periods.label));
    await tapAndSettle(tester, find.text(SpaceTopic.mind.label));
    await _top(tester);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('space, $state ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await setUp(tester, size, scale, key);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          await expectLater(find.byKey(key), matchesGoldenFile('space/${state}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
