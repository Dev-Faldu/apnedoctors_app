// Your health, your rules (GS5 · G10) and the privacy notice, at 360x640 and 390x844, text at 100% and 200% (GI-60).
// Reduced motion, so every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/consent_parts.dart';
import 'package:apnedoctors/features/consent/notice_screen.dart';

import '../support/consent_driver.dart';
import '../support/fonts.dart';
import '../support/harness.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1600));
}

/// Back to the top of the page (a tap lower down may have scrolled it).
Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'default': (tester, size, scale, key) async {
    await pumpConsent(tester, size: size, textScale: scale, key: key);
  },
  'switch_on': (tester, size, scale, key) async {
    await pumpConsent(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.byType(KpSwitch).first);
    await _top(tester);
  },
  'sealed': (tester, size, scale, key) async {
    await pumpConsent(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.byType(KpSwitch).first);
    await _tap(tester, find.text(ConsentCopy.agree));
    await _top(tester);
  },
  'not_now': (tester, size, scale, key) async {
    await pumpConsent(tester, size: size, textScale: scale, key: key);
    await _tap(tester, find.text(ConsentCopy.notNow));
  },
  'notice': (tester, size, scale, key) async {
    setPhone(tester, size);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(const NoticeScreen(), reducedMotion: true, textScale: scale),
      ),
    );
    await tester.pump();
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('consent, $state ${_name(size, scale)}', (tester) async {
          await withClock(Clock.fixed(DateTime(2026, 11, 28, 12)), () async {
            final key = GlobalKey();
            await setUp(tester, size, scale, key);
            await tester.pump(const Duration(milliseconds: 500));
            expect(tester.takeException(), isNull);
            await expectLater(find.byKey(key), matchesGoldenFile('consent/${state}_${_name(size, scale)}.png'));
            await tester.pump(const Duration(seconds: 2));
          });
        });
      }
    }
  }
}
