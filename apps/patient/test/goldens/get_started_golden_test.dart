// G3 · the number in Porcelain (board SignNumber), in each state, at 360x640 and 390x844, text at 100% and 200%
// (GI-60); Sign in's and a partner's words too. Reduced motion, so every frame is exact. Regenerate after an approved
// design change:
//   flutter test --update-goldens test/goldens/get_started_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';

import '../support/fonts.dart';
import '../support/get_started_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Future<void> _typed(WidgetTester tester, String number, {bool unfocus = true}) async {
  await tester.ensureVisible(find.byType(EditableText, skipOffstage: false));
  await tester.pump();
  await tester.enterText(find.byType(EditableText, skipOffstage: false), number);
  if (unfocus) FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Future<void> _tapSend(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
}

final Map<String, _Setup> _states = {
  // nothing typed yet: Send code resting
  'empty': (tester, size, scale, key) => pumpGetStarted(tester, size: size, textScale: scale, key: key),
  // G3-04 Android: the phone's own numbers, one tap
  'hint': (tester, size, scale, key) =>
      pumpGetStarted(tester, size: size, textScale: scale, key: key, hint: FakeHint(available: true)),
  // typing, keyboard open: the ring turns ink, Send code stays above the keyboard (GI-63)
  'typing': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await tester.ensureVisible(find.byType(EditableText, skipOffstage: false));
    await tester.pump();
    await tester.tap(find.byType(EditableText));
    await setKeyboard(tester, boardKeyboard(size)); // the field keeps itself in view as the keyboard rises
    await _typed(tester, '98250', unfocus: false);
  },
  // the board's own state: a good number, the check
  'ready': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await _typed(tester, '9825041312');
  },
  // G3-02
  'landline': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await _typed(tester, '02226123456');
  },
  // G3-01, after Send code
  'short': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await _typed(tester, '982504131');
    await _tapSend(tester, PzNumberCopy.send);
  },
  'sending': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await _typed(tester, '9825041312');
    await _tapSend(tester, PzNumberCopy.send);
  },
  'sent': (tester, size, scale, key) async {
    await pumpGetStarted(
      tester,
      size: size,
      textScale: scale,
      key: key,
      sender: FakeSender(next: const CodeSent()),
    );
    await _typed(tester, '9825041312');
    await _tapSend(tester, PzNumberCopy.send);
  },
  // GI-26
  'wait': (tester, size, scale, key) async {
    await pumpGetStarted(
      tester,
      size: size,
      textScale: scale,
      key: key,
      sender: FakeSender(next: const SendWait(Duration(seconds: 42))),
    );
    await _typed(tester, '9825041312');
    await _tapSend(tester, PzNumberCopy.send);
  },
  // G3-05: offline, Send code tapped, waiting for the phone to be back
  'offline': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key, online: false);
    await _typed(tester, '9825041312');
    await _tapSend(tester, PzNumberCopy.send);
  },
  // GI-37
  'google': (tester, size, scale, key) async {
    await pumpGetStarted(tester, size: size, textScale: scale, key: key);
    await tester.ensureVisible(find.text(PzNumberCopy.google, skipOffstage: false));
    await tester.pump();
    await _tapSend(tester, PzNumberCopy.google);
    await tester.ensureVisible(find.text(PzNumberCopy.googleSoon, skipOffstage: false));
  },
};

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, GlobalKey key, String file) async {
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(key), matchesGoldenFile('get_started/$file.png'));
  }

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('G3 golden $state ${_name(size, scale)}', (tester) async {
          debugDisableShadows = false;
          final key = GlobalKey();
          await setUp(tester, size, scale, key);
          await shoot(tester, key, '${state}_${_name(size, scale)}');
          debugDisableShadows = true;
        });
      }
    }
  }

  for (final door in [Door.signIn, Door.partner]) {
    for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(360, 640), 2.0)]) {
      testWidgets('G3 golden ${door.name} ${_name(size, scale)}', (tester) async {
        debugDisableShadows = false;
        final key = GlobalKey();
        await pumpGetStarted(tester, size: size, textScale: scale, key: key, door: door, onOtherDoor: (_) {});
        await shoot(tester, key, '${door.name}_${_name(size, scale)}');
        debugDisableShadows = true;
      });
    }
  }
}
