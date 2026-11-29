// Renders her space frame by frame: your space is ready → Open my space → the lotus rises, the petals arrive round
// the ring → how's today (cramps, low) → my period started today (a ring goes out from day 1) → her safe circle. Then
// a woman with a few cycles logged: her strong days.
//   flutter test tool/frames/her_home_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_home_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';

import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';
import '../../test/support/her_driver.dart';
import '../../test/support/space_driver.dart' hide tapAndSettle;

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('her space, the lotus', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
    var frame = 0;
    late GlobalKey key;
    Future<void> shoot() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: _dpr.toDouble());
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/f_${(frame++).toString().padLeft(4, '0')}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> play(double seconds) async {
      for (var i = 0; i < (seconds * 30).round(); i++) {
        await tester.pump(const Duration(microseconds: 33333));
        await shoot();
      }
    }

    Future<void> tapThen(Finder f, double seconds) async {
      await tester.tap(f);
      await play(seconds);
    }

    final router = GoRouter(
      initialLocation: Routes.space,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.space, pageBuilder: spacePage),
        GoRoute(path: Routes.her, pageBuilder: herPage),
      ],
    );
    key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(
          ApneDoctorsApp(routerConfig: router),
          overrides: [
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            launchStoreProvider.overrideWithValue(
              MemoryLaunchStore()..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false}),
            ),
            spaceServiceProvider.overrideWithValue(FakeSpaceService()),
            herServiceProvider.overrideWithValue(FakeHerService()),
            herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          ],
        ),
      ),
    );
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    await tester.tap(find.text(SpaceCopy.open));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    await tester.tap(find.text(HerStage.periods.label));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(SpaceCopy.next));
    await play(2.2); // your space is ready
    await tapThen(find.text(SpaceCopy.open), 3.2); // the lotus rises, the petals arrive
    await tapThen(find.bySemanticsLabel(Feeling.cramps.label), .5);
    await tapThen(find.bySemanticsLabel(Feeling.low.label), 1.8); // saved, only you see it
    await tapThen(find.text(HerCopy.started), 2.6); // day 1. be gentle.
    await tapThen(find.bySemanticsLabel(HerCopy.safeCircle), 2.2);
    await tapThen(find.text('Close'), 1.0);

    // a woman with a few cycles of her own logs
    key = GlobalKey();
    await tester.pumpWidget(const SizedBox());
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(
          const HerHomeScreen(),
          overrides: [
            herServiceProvider.overrideWithValue(herWithCycles()),
            herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          ],
        ),
      ),
    );
    await play(3.4);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
