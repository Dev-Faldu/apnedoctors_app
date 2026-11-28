// Renders a parent's yes (both sides) as stills.
//   flutter test tool/frames/parent_shots_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/parent/parent.dart';

import '../../test/support/fonts.dart';
import '../../test/support/get_started_driver.dart';
import '../../test/support/parent_driver.dart';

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
    testWidgets('teen $tag', (tester) async {
      final key = GlobalKey();
      final service = FakeParentService(
        statuses: [ParentStatus(state: ParentState.granted, parent: parentPhone)],
      );
      await pumpParent(tester, size: size, key: key, reduced: false, service: service);
      tester.view.devicePixelRatio = _dpr.toDouble();
      tester.view.physicalSize = size * _dpr.toDouble();
      await tester.pump(const Duration(seconds: 1));
      await _shoot(tester, key, '${tag}_1_ask');
      await tester.enterText(phoneInput, '9876543210');
      await setKeyboard(tester, size.height < 700 ? 260 : 300);
      await tester.pump(const Duration(milliseconds: 500));
      await _shoot(tester, key, '${tag}_2_ask_typed_kb');
      await setKeyboard(tester, 0);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(ParentCopy.ask));
      await settle(tester, const Duration(milliseconds: 900));
      await _shoot(tester, key, '${tag}_3_send');
      await tester.tap(find.text(ParentCopy.sent));
      await settle(tester, const Duration(milliseconds: 900));
      await _shoot(tester, key, '${tag}_4_waiting');
      await tester.pump(const Duration(seconds: 8));
      await settle(tester, const Duration(milliseconds: 1200));
      await _shoot(tester, key, '${tag}_5_yes');
    });

    testWidgets('no and 18 $tag', (tester) async {
      final key = GlobalKey();
      await pumpParent(
        tester,
        size: size,
        key: key,
        resume: true,
        service: FakeParentService(statuses: [const ParentStatus(state: ParentState.declined)]),
      );
      tester.view.devicePixelRatio = _dpr.toDouble();
      tester.view.physicalSize = size * _dpr.toDouble();
      await settle(tester);
      await _shoot(tester, key, '${tag}_6_no');
    });

    testWidgets('parent $tag', (tester) async {
      final key = GlobalKey();
      await pumpAnswer(tester, size: size, key: key, reduced: false);
      tester.view.devicePixelRatio = _dpr.toDouble();
      tester.view.physicalSize = size * _dpr.toDouble();
      await tester.pump(const Duration(seconds: 1));
      await _shoot(tester, key, '${tag}_7_parent');
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester, const Duration(milliseconds: 900));
      await _shoot(tester, key, '${tag}_8_parent_thanks');
    });
  }
}
