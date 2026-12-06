// G4 · the code in Porcelain (board SignCode), in each state, at 360x640 and 390x844, text at 100% and 200% (GI-60);
// Sign in's words too. An Android phone (the code fills in once Allow is tapped). Reduced motion, so every frame is
// exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/code_golden_test.dart

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/get_started/sms_code.dart';

import '../support/code_driver.dart';
import '../support/fonts.dart';
import '../support/get_started_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Future<void> _type(WidgetTester tester, String code) async {
  final field = find.descendant(
    of: find.byType(CodeTiles, skipOffstage: false),
    matching: find.byType(EditableText, skipOffstage: false),
  );
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, code);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

Future<void> _pump(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key, {
  FakeVerifier? verifier,
  DateTime? sentAt,
  bool online = true,
  Door door = Door.getStarted,
}) => pumpCodeScreen(
  tester,
  size: size,
  textScale: scale,
  key: key,
  verifier: verifier,
  sentAt: sentAt,
  online: online,
  door: door,
  reader: FakeSmsReader(fill: CodeFill.consent),
  onCreateAccount: door == Door.signIn ? () {} : null,
);

final Map<String, _Setup> _states = {
  // just arrived: the first tile waits with the caret (the board)
  'empty': (tester, size, scale, key) => _pump(tester, size, scale, key),
  // three digits in, the keyboard up: the tiles stay in view (GI-63)
  'typing': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key);
    await setKeyboard(tester, boardKeyboard(size));
    await _type(tester, '482');
  },
  'checking': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, verifier: FakeVerifier(hold: true));
    await _type(tester, '482913');
  },
  // GI-25: the shake has played; the digits are about to clear
  'wrong': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key);
    await _type(tester, '111111');
  },
  'verified': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key);
    await _type(tester, '482913');
  },
  // GI-27: locked, Send a new code docked
  'expired': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, sentAt: clock.now().subtract(const Duration(minutes: 2)));
    await _type(tester, '111111');
  },
  // GI-28: after 30 s, Call me instead, and what it waits for
  'help': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, sentAt: clock.now().subtract(const Duration(seconds: 40)));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final call = find.text(PzCodeCopy.callMe, skipOffstage: false);
    await tester.ensureVisible(call);
    await tester.pump();
    await tester.tap(call);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.ensureVisible(find.text(PzCodeCopy.callSoon, skipOffstage: false));
  },
  // waits, and is checked when the phone is back
  'offline': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, online: false);
    await _type(tester, '482913');
  },
  // GI-26
  'wait': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, verifier: FakeVerifier(next: const VerifyWait(Duration(minutes: 12))));
    await _type(tester, '482913');
  },
  // G4-05
  'blocked': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, verifier: FakeVerifier(next: const VerifyBlocked()));
    await _type(tester, '482913');
  },
};

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, GlobalKey key, String file) async {
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(key), matchesGoldenFile('code/$file.png'));
    // let the screen's timers run out before the test ends
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('G4 golden $state ${_name(size, scale)}', (tester) async {
          debugDisableShadows = false;
          final key = GlobalKey();
          await setUp(tester, size, scale, key);
          await shoot(tester, key, '${state}_${_name(size, scale)}');
          debugDisableShadows = true;
        });
      }
    }
  }

  for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(360, 640), 2.0)]) {
    testWidgets('G4 golden signIn ${_name(size, scale)}', (tester) async {
      debugDisableShadows = false;
      final key = GlobalKey();
      await _pump(tester, size, scale, key, door: Door.signIn);
      await shoot(tester, key, 'signIn_${_name(size, scale)}');
      debugDisableShadows = true;
    });
  }
}
