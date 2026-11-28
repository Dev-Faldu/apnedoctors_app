// Renders About you (saved) → Your health, your rules frame by frame: Continue, the card becomes the card of promises,
// a switch, I agree, the a becomes the seal.
//   flutter test tool/frames/consent_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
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
import 'package:apnedoctors/features/consent/consent_parts.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

import '../../test/support/about_driver.dart';
import '../../test/support/consent_driver.dart';
import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('About you → your rules → sealed', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
    final store = MemoryLaunchStore()
      ..basicsDraft = const BasicsDraft(step: 'birth', first: 'Priya', last: 'Shah', month: 3, year: 2002).toJson();
    final router = GoRouter(
      initialLocation: Routes.aboutYou,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
        GoRoute(path: Routes.consent, pageBuilder: consentPage),
        GoRoute(path: Routes.notice, pageBuilder: noticePage),
      ],
    );
    final key = GlobalKey();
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
          ],
        ),
      ),
    );
    var frame = 0;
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

    await tester.pump(const Duration(milliseconds: 900));
    await tester.tap(find.text(AboutCopy.next));
    await play(1.0);
    await tester.tap(find.text(AboutCopy.yes));
    await play(1.0);
    await tester.tap(find.text(Gender.woman.label));
    await play(.6);
    await tester.tap(find.text(AboutCopy.next));
    await play(2.2); // saved: nice to meet you
    await tester.tap(find.text(AboutCopy.next));
    await play(2.2); // the card becomes the card of promises
    await tester.tap(find.byType(KpSwitch).first);
    await play(.8);
    await tester.tap(find.text(ConsentCopy.agree));
    await play(2.6); // the a becomes the seal
  }, timeout: const Timeout(Duration(minutes: 20)));
}
