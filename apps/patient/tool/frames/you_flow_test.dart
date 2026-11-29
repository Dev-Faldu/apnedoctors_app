// Renders You frame by frame: Today → your photo → You slides up (profile card, your card) → down through your rules,
// notifications, the assistant (turned off and on), your data → back to Today.
//   flutter test tool/frames/you_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/you/you.dart';

import '../../test/support/card_driver.dart' show fullCard;
import '../../test/support/fonts.dart';
import '../../test/support/returning_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('You', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    var frame = 0;
    final key = GlobalKey();
    Future<void> play(double seconds) async {
      for (var i = 0; i < (seconds * 30).round(); i++) {
        await tester.pump(const Duration(microseconds: 33333));
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await b.toImage(pixelRatio: _dpr.toDouble());
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/f_${(frame++).toString().padLeft(4, '0')}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    }

    Future<void> glide(double by, double seconds) async {
      final s = tester.state<ScrollableState>(find.byType(Scrollable).last);
      final from = s.position.pixels;
      final steps = (seconds * 30).round();
      for (var i = 1; i <= steps; i++) {
        final t = Curves.easeInOutCubic.transform(i / steps);
        s.position.jumpTo((from + by * t).clamp(0, s.position.maxScrollExtent));
        await play(1 / 30);
      }
    }

    await pumpFlow(
      tester,
      key: key,
      reduced: false,
      initial: Routes.today,
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..onboardingStep = 'done'
        ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'})
        ..emergencyCard = fullCard.encode(),
      remembered: const Remembered(first: 'Priya', national: '9876543210'),
      you: FakeYouService(
        data: YouData(
          lastName: 'Shah',
          since: DateTime.utc(2026, 11, 29, 6),
          careSince: DateTime.utc(2026, 11, 29, 6),
          notify: const NotifyChoices(),
          osAllowed: true,
        ),
      ),
    );
    tester.view.devicePixelRatio = _dpr.toDouble();
    tester.view.physicalSize = const Size(390, 844) * _dpr.toDouble();
    await play(1.4);
    await tester.tap(find.bySemanticsLabel(TodayCopy.you));
    await play(1.4);
    await glide(560, 1.4);
    await play(.4);
    await tester.tap(find.bySemanticsLabel('${YouCopy.improve}. ${YouCopy.improveSub}'));
    await play(.8);
    await glide(700, 1.4);
    await tester.tap(find.bySemanticsLabel('${YouCopy.useIt}. ${YouCopy.useItWhy}'));
    await play(.8);
    await tester.tap(find.bySemanticsLabel('${YouCopy.useIt}. ${YouCopy.useItWhy}'));
    await play(.6);
    await glide(600, 1.2);
    await play(.6);
    await glide(-2400, 1.4);
    await tester.tap(find.bySemanticsLabel(YouCopy.back));
    await play(1.2);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
