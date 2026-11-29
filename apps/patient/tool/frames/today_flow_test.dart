// Renders the end of setup into Today frame by frame: you're in → Open ApneDoctors → a lotus of light draws round the
// a and opens like a portal onto Today (the aura, the greeting, the bento) → the Ask orb → a question and its answer.
//   flutter test tool/frames/today_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/today/today.dart';

import '../../test/support/card_driver.dart' show fullCard;
import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';
import '../../test/support/her_driver.dart';
import '../../test/support/notify_driver.dart';
import '../../test/support/today_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('the lotus of light opens onto Today', (tester) async {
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

    final router = GoRouter(
      initialLocation: Routes.notify,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.notify, pageBuilder: notifyPage),
        GoRoute(path: Routes.today, pageBuilder: todayPage),
      ],
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(
          ApneDoctorsApp(routerConfig: router),
          overrides: [
            launchStoreProvider.overrideWithValue(
              MemoryLaunchStore()
                ..emergencyCard = fullCard.encode()
                ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false}),
            ),
            notifyServiceProvider.overrideWithValue(FakeNotifyService()),
            notifyClockProvider.overrideWithValue(() => indiaAt(19, 41)),
            notifyAskerProvider.overrideWithValue(() async => true),
            herServiceProvider.overrideWithValue(herWithCycles()),
            askServiceProvider.overrideWithValue(
              FakeAskService(
                answer: const AskReply(
                  'That sounds rough. How long has the fever been there? A general physician is the right first doctor.',
                ),
              ),
            ),
            todayClockProvider.overrideWithValue(() => indiaAt(19, 41)),
          ],
        ),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    await tester.tap(find.text(NotifyCopy.turnOn));
    await play(2.2); // you're in
    await tester.tap(find.text(NotifyCopy.next));
    await play(3.6); // the lotus of light opens onto Today
    await tester.tap(find.bySemanticsLabel('Ask ApneDoctors'));
    await play(1.0);
    await tester.enterText(find.byType(EditableText).last, 'fever and sore throat since yesterday');
    await play(.5);
    await tester.tap(find.bySemanticsLabel(TodayCopy.send));
    await play(2.4);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
