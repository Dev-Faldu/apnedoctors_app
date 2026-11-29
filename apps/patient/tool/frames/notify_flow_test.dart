// Renders notifications frame by frame: the lock screen rises, taps drop in one after another, a kind turned off
// leaves the lock screen, quiet nights, turn on → a welcome lands, petals, the a jumps for joy.
//   flutter test tool/frames/notify_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/notify/notify_screen.dart';

import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';
import '../../test/support/notify_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('notifications', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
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

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(
          const NotifyScreen(firstName: 'Priya'),
          overrides: [
            notifyServiceProvider.overrideWithValue(FakeNotifyService()),
            launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
            notifyClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 16, 11)),
            notifyAskerProvider.overrideWithValue(() async => true),
          ],
        ),
      ),
    );
    await play(7.5); // the lock screen rises; taps drop in
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(160);
    await play(.3);
    await tester.tap(find.bySemanticsLabel(NotifyKind.family.label));
    await play(1.0);
    await tester.tap(find.bySemanticsLabel(NotifyKind.family.label));
    await play(1.0);
    await tester.ensureVisible(find.bySemanticsLabel(RegExp('^${NotifyCopy.quiet}')));
    await tester.tap(find.bySemanticsLabel(RegExp('^${NotifyCopy.quiet}')));
    await play(.6);
    await tester.tap(find.bySemanticsLabel(RegExp('^${NotifyCopy.quiet}')));
    await play(.6);
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.tap(find.text(NotifyCopy.turnOn));
    await play(3.0); // you're in
  }, timeout: const Timeout(Duration(minutes: 20)));
}
