// The monkey: every screen in the atlas is opened and then used the way a person in a hurry might use it, in a random
// order, many times: every button, chip, switch, row and link that can be touched is touched, every field gets typed
// into (empty, spaces, a real name, digits, emoji, Hindi, a 300-letter line, quotes and angle brackets), the page is
// scrolled up and down. On a small phone at 200% text by night, and a large phone at 100% by day with motion on.
//
// Nothing may throw, overflow or leave an error behind, on any screen, after any of it. Seeds are fixed, so a failure
// is the same failure every run; MONKEY_SEEDS (a number) and MONKEY_STEPS raise them for a deeper run, MONKEY_ONLY (an
// ID prefix) narrows it to one part.
//
// Leaving a screen (`to`, `back`) is a no-op here, so each screen is hammered on its own; the journey tests drive the
// screens together.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/phone_hint.dart';
import 'package:apnedoctors/features/get_started/sms_code.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';

import '../support/account_driver.dart';
import '../support/code_driver.dart';
import '../support/fonts.dart';
import '../support/get_started_driver.dart';
import '../support/harness.dart';

const _junk = [
  '',
  ' ',
  'a',
  'Priya Sharma',
  'priya',
  '98765 43210',
  '0000000000',
  '123456',
  '😀🔥💊',
  'अमोक्सिसिलिन',
  'Amoxicillin 500mg',
  '<b>hi</b> "quoted" \'single\'',
  '-1',
  '₹500',
  'Mumma',
  'Dear diary, I want to end it all',
];

final _long = 'x' * 300;

/// What the monkey does, step by step, when MONKEY_DEBUG=1 (to replay a failure by hand).
void _say(bool debug, String line) {
  if (debug) {
    // ignore: avoid_print
    print(line);
  }
}

int _env(String name, int fallback) => int.tryParse(Platform.environment[name] ?? '') ?? fallback;

Widget _open(ScreenEntry e, PorcelainMode mode, {required double text, required bool reduced}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: mode,
        child: Builder(builder: e.build),
      ),
    ),
  ),
  textScale: text,
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
    diallerProvider.overrideWithValue((n) async {}),
    // the real sign-in screens (G3, G4, G5, G6) send and check codes through the same stand-ins their own tests use
    phoneCodeSenderProvider.overrideWithValue(FakeSender()),
    phoneHintProvider.overrideWithValue(FakeHint()),
    codeVerifierProvider.overrideWithValue(FakeVerifier()),
    smsCodeReaderProvider.overrideWithValue(FakeSmsReader()),
    accountServiceProvider.overrideWithValue(FakeAccountService()),
  ],
);

/// What a finger can reach right now: everything with a tap handler, and every text field, that is on screen and would
/// receive the touch.
List<Element> _targets(WidgetTester tester) {
  final finder = find
      .byWidgetPredicate(
        (w) =>
            (w is GestureDetector && (w.onTap != null || w.onLongPress != null)) ||
            w is EditableText ||
            (w is Listener && w.onPointerDown != null && w.behavior != HitTestBehavior.translucent),
      )
      .hitTestable();
  // Flutter's own text-selection handles and toolbar ride on a CompositedTransformFollower; long-pressing a handle trips
  // a debug-only check inside the framework (not our screens), so the monkey leaves them alone.
  bool insideFollower(Element e) {
    var inside = false;
    e.visitAncestorElements((a) {
      if (a.widget is CompositedTransformFollower) {
        inside = true;
        return false;
      }
      return true;
    });
    return inside;
  }

  return finder.evaluate().where((e) => !insideFollower(e)).toList();
}

/// An error that only exists because this is a test with no phone under it (no plugins, no network): not the screen's.
bool _environmentOnly(String report) =>
    report.contains('MissingPluginException') ||
    report.contains('No implementation found for method') ||
    report.contains('HTTP request failed, statusCode: 400') ||
    report.contains('SocketException');

void main() {
  setUpAll(loadAppFonts);

  final seeds = _env('MONKEY_SEEDS', 2);
  final steps = _env('MONKEY_STEPS', 30);
  final only = Platform.environment['MONKEY_ONLY'];
  final debug = Platform.environment['MONKEY_DEBUG'] == '1';

  const runs = [(Size(360, 640), 2.0, PorcelainMode.night, true), (Size(390, 844), 1.0, PorcelainMode.day, false)];

  for (final e in allScreens) {
    if (only != null && !e.id.startsWith(only)) continue;
    testWidgets('${e.id} ${e.name}: survives the monkey', timeout: const Timeout(Duration(minutes: 3)), (tester) async {
      final reports = <String>[];
      final handler = FlutterError.onError;
      FlutterError.onError = (d) {
        final s = d.toString();
        if (!_environmentOnly(s)) reports.add(s);
      };
      try {
        for (var seed = 1; seed <= seeds; seed++) {
          for (final (size, text, mode, reduced) in runs) {
            final where = '${size.width.round()}×${size.height.round()} text ${(text * 100).round()}% $mode seed $seed';
            final random = math.Random(seed * 7919 + e.id.hashCode);
            setPhone(tester, size);
            await tester.pumpWidget(_open(e, mode, text: text, reduced: reduced));
            await tester.pump(const Duration(milliseconds: 300));
            for (var step = 0; step < steps; step++) {
              final targets = _targets(tester);
              if (step == 0) _say(debug, '${e.id} $where: ${targets.length} things to touch');
              final roll = random.nextInt(10);
              if (roll == 0 || targets.isEmpty) {
                // scroll the page, up or down
                final dy = random.nextBool() ? -320.0 : 260.0;
                _say(debug, '  $step scroll $dy');
                await tester.dragFrom(Offset(size.width / 2, size.height / 2), Offset(0, dy));
              } else {
                final target = targets[random.nextInt(targets.length)];
                if (target.widget is EditableText) {
                  final value = random.nextInt(8) == 0 ? _long : _junk[random.nextInt(_junk.length)];
                  _say(debug, '  $step type "${value.length > 20 ? '${value.substring(0, 20)}…' : value}"');
                  await tester.enterText(find.byElementPredicate((el) => el == target), value);
                } else {
                  final box = target.renderObject;
                  Offset? at;
                  try {
                    if (box is RenderBox && box.hasSize && box.attached) {
                      at = box.localToGlobal(box.size.center(Offset.zero));
                    }
                  } on FlutterError {
                    at = null; // mid-layout (a text field's selection handles): try another touch next step
                  }
                  if (at != null) {
                    final label = target.widget.runtimeType;
                    if (random.nextInt(12) == 0) {
                      _say(debug, '  $step long press $label at $at');
                      await tester.longPressAt(at);
                    } else {
                      _say(debug, '  $step tap $label at $at');
                      await tester.tapAt(at, kind: PointerDeviceKind.touch);
                    }
                  }
                }
              }
              await tester.pump(const Duration(milliseconds: 60));
              await tester.pump(const Duration(milliseconds: 240));
              final thrown = tester.takeException();
              if (thrown != null && !_environmentOnly('$thrown')) reports.add('$thrown');
              if (reports.isNotEmpty) {
                fail('${e.id} at $where, step $step:\n${reports.join('\n')}');
              }
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 1));
            expect(reports, isEmpty, reason: '${e.id} at $where:\n${reports.join('\n')}');
          }
        }
      } finally {
        FlutterError.onError = handler;
      }
    });
  }
}
