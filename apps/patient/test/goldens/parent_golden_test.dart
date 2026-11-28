// A parent's yes (GS4 · G11): the teen's side in every state, and the parent's answer, at 360x640 and 390x844, text at
// 100% and 200% (GI-60). Reduced motion, so every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/parent/parent.dart';

import '../support/fonts.dart';
import '../support/get_started_driver.dart' show phoneInput;
import '../support/parent_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester, const Duration(milliseconds: 1200));
}

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

/// The teen typed their parent's number and asked: the message, ready to send.
Future<void> _toSend(WidgetTester tester) async {
  await tester.enterText(phoneInput, '9876543210');
  await tester.pump();
  await _tap(tester, find.text(ParentCopy.ask));
  await _top(tester);
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Future<void> Function(WidgetTester, Size, double, GlobalKey) _resumed(ParentStatus status) =>
    (tester, size, scale, key) async {
      await pumpParent(
        tester,
        size: size,
        textScale: scale,
        key: key,
        resume: true,
        service: FakeParentService(statuses: [status]),
      );
      await settle(tester);
    };

final Map<String, _Setup> _states = {
  'ask': (tester, size, scale, key) async {
    await pumpParent(tester, size: size, textScale: scale, key: key);
    await settle(tester);
  },
  'ask_typed': (tester, size, scale, key) async {
    await pumpParent(tester, size: size, textScale: scale, key: key);
    await tester.enterText(phoneInput, '9876543210');
    await settle(tester);
    await _top(tester);
  },
  'own_number': (tester, size, scale, key) async {
    await pumpParent(
      tester,
      size: size,
      textScale: scale,
      key: key,
      service: FakeParentService(askResult: const AskRefused(AskRefusal.ownNumber)),
    );
    await tester.enterText(phoneInput, '9876543210');
    await tester.pump();
    await _tap(tester, find.text(ParentCopy.ask));
    await _top(tester);
  },
  'send': (tester, size, scale, key) async {
    await pumpParent(tester, size: size, textScale: scale, key: key);
    await _toSend(tester);
  },
  'waiting': _resumed(ParentStatus(state: ParentState.pending, parent: parentPhone)),
  'yes': _resumed(ParentStatus(state: ParentState.granted, parent: parentPhone)),
  'no': _resumed(const ParentStatus(state: ParentState.declined)),
  'expired': _resumed(const ParentStatus(state: ParentState.expired)),
  'eighteen': _resumed(const ParentStatus(state: ParentState.notNeeded)),
  'parent': (tester, size, scale, key) async {
    await pumpAnswer(tester, size: size, textScale: scale, key: key);
    await settle(tester);
  },
  'parent_thanks': (tester, size, scale, key) async {
    await pumpAnswer(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.text(AnswerCopy.yes));
    await _top(tester);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('parent, $state ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await setUp(tester, size, scale, key);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          await expectLater(find.byKey(key), matchesGoldenFile('parent/${state}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
