// Renders her path frame by frame: Woman (a lotus opens on her choice) → saved → your rules → her space: the lotus
// fills the screen and the a hops into its heart → where are you right now → your space is ready. Then his space and
// your space open.
//   flutter test tool/frames/space_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/about_you/about_you_screen.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';

import '../../test/support/about_driver.dart';
import '../../test/support/consent_driver.dart';
import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';
import '../../test/support/space_driver.dart' hide tapAndSettle;

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('her path, then his space and your space', (tester) async {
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

    final store = MemoryLaunchStore()
      ..basicsDraft = const BasicsDraft(step: 'birth', first: 'Priya', last: 'Shah', month: 3, year: 2002).toJson();
    final router = GoRouter(
      initialLocation: Routes.aboutYou,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
        GoRoute(path: Routes.consent, pageBuilder: consentPage),
        GoRoute(path: Routes.space, pageBuilder: spacePage),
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
            launchStoreProvider.overrideWithValue(store),
            basicsSaverProvider.overrideWithValue(FakeSaver()),
            consentSaverProvider.overrideWithValue(FakeConsentSaver()),
            spaceServiceProvider.overrideWithValue(FakeSpaceService()),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await tester.tap(find.text(AboutCopy.next));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(microseconds: 33333));
    }
    await tester.tap(find.text(AboutCopy.yes));
    await play(1.0);
    await tester.tap(find.text(Gender.woman.label));
    await play(1.8); // the lotus opens on her choice; a space just for you is waiting
    await tester.tap(find.text(AboutCopy.next));
    await play(1.8); // saved
    await tester.tap(find.text(AboutCopy.next));
    await play(1.6); // your rules
    await tester.tap(find.text(ConsentCopy.agree));
    await play(2.0); // sealed
    await tester.tap(find.text(ConsentCopy.next));
    await play(3.4); // her space: the lotus fills the screen, the a hops into its heart
    await tester.tap(find.text(SpaceCopy.open));
    await play(1.2);
    await tester.tap(find.text(HerStage.periods.label));
    await play(.6);
    await tester.tap(find.text(SpaceCopy.next));
    await play(2.6); // your space is ready

    for (final kind in [SpaceKind.his, SpaceKind.your]) {
      key = GlobalKey();
      await pumpSpace(tester, kind: kind, reduced: false, key: key);
      // pumpSpace settles; restart so the opening is seen
      key = GlobalKey();
      await tester.pumpWidget(const SizedBox());
      setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: phone(
            spaceScreenFor(kind),
            overrides: [
              spaceServiceProvider.overrideWithValue(FakeSpaceService()),
              launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
            ],
          ),
        ),
      );
      await play(2.8);
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
