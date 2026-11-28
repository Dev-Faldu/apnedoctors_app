// Renders Your health, your rules as stills, for looking at the design.
//   flutter test tool/frames/consent_shots_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/consent_parts.dart';
import 'package:apnedoctors/features/consent/notice_screen.dart';

import '../../test/support/consent_driver.dart';
import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

Future<void> _shoot(WidgetTester tester, GlobalKey key, String name) async {
  final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await b.toImage(pixelRatio: _dpr.toDouble());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
  });

  for (final size in const [Size(390, 844), Size(360, 640)]) {
    final tag = '${size.width.toInt()}';
    testWidgets('consent $tag', (tester) async {
      final key = GlobalKey();
      await pumpConsent(tester, size: size, key: key, reduced: false);
      tester.view.devicePixelRatio = _dpr.toDouble();
      tester.view.physicalSize = size * _dpr.toDouble();
      await tester.pump(const Duration(seconds: 2));
      await _shoot(tester, key, '${tag}_1_default');
      await tester.tap(find.byType(KpSwitch).first);
      await tester.pump(const Duration(milliseconds: 400));
      await _shoot(tester, key, '${tag}_2_switch');
      await tester.tap(find.text(ConsentCopy.agree));
      await tester.pump();
      for (final ms in [200, 400, 520, 700, 1100]) {
        await tester.pump(
          Duration(
            milliseconds: ms == 200
                ? 200
                : (ms - [200, 400, 520, 700, 1100][[200, 400, 520, 700, 1100].indexOf(ms) - 1]),
          ),
        );
        await _shoot(tester, key, '${tag}_3_stamp_$ms');
      }
      await tester.pump(const Duration(seconds: 2));
      await _shoot(tester, key, '${tag}_4_sealed');
    });

    testWidgets('not now $tag', (tester) async {
      final key = GlobalKey();
      await pumpConsent(tester, size: size, key: key, reduced: false);
      tester.view.devicePixelRatio = _dpr.toDouble();
      tester.view.physicalSize = size * _dpr.toDouble();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(ConsentCopy.notNow));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await _shoot(tester, key, '${tag}_5_notnow');
    });

    testWidgets('notice $tag', (tester) async {
      final key = GlobalKey();
      setPhone(tester, size, dpr: _dpr.toDouble());
      await tester.pumpWidget(RepaintBoundary(key: key, child: phone(const NoticeScreen(), reducedMotion: true)));
      await tester.pump(const Duration(milliseconds: 300));
      await _shoot(tester, key, '${tag}_6_notice');
    });
  }
}
