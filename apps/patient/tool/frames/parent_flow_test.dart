// Renders a teen's About you (saved) → a parent's yes frame by frame: the number, the message, WhatsApp, waiting (the
// bud breathes), the parent says yes (the last marigold blooms); then the parent's side: Aarav asked you to say yes.
//   flutter test tool/frames/parent_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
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
import 'package:apnedoctors/features/parent/parent.dart';

import '../../test/support/about_driver.dart';
import '../../test/support/consent_driver.dart';
import '../../test/support/fonts.dart';
import '../../test/support/get_started_driver.dart' show phoneInput;
import '../../test/support/harness.dart';
import '../../test/support/parent_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('About you (teen) → a parent’s yes → the parent answers', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
    final y = istToday(DateTime.now()).year - 15;
    final store = MemoryLaunchStore()
      ..basicsDraft = BasicsDraft(step: 'birth', first: 'Aarav', month: 6, year: y).toJson();
    final service = FakeParentService(
      statuses: [ParentStatus(state: ParentState.granted, parent: parentPhone)], // the first check finds the yes
    );
    final router = GoRouter(
      initialLocation: Routes.aboutYou,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
        GoRoute(path: Routes.parent, pageBuilder: parentPage),
        GoRoute(path: Routes.consent, pageBuilder: consentPage),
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
            parentServiceProvider.overrideWithValue(service),
            openerProvider.overrideWithValue((uri) async => true),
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

    Future<void> type(String digits) async {
      for (var i = 1; i <= digits.length; i++) {
        await tester.enterText(phoneInput, digits.substring(0, i));
        await play(.12);
      }
    }

    await tester.pump(const Duration(milliseconds: 900));
    await tester.tap(find.text(AboutCopy.next));
    await play(1.0);
    await tester.tap(find.text(AboutCopy.yes));
    await play(1.0);
    await tester.tap(find.text(Gender.man.label));
    await play(.6);
    await tester.tap(find.text(AboutCopy.next));
    await play(2.0); // saved
    await tester.tap(find.text(AboutCopy.next));
    await play(1.6); // one quick yes from a parent
    await tester.tap(phoneInput);
    await play(.5);
    await type('9876543210');
    await play(.6);
    await tester.tap(find.text(ParentCopy.ask));
    await play(1.8); // now send it to them: the message
    await tester.tap(find.text(ParentCopy.whatsapp));
    await play(.6);
    await tester.tap(find.text(ParentCopy.sent));
    await play(2.6); // waiting: the bud breathes
    await tester.pump(const Duration(milliseconds: 5000)); // (a cut: the page checks every 8 s)
    await play(3.0); // the parent said yes: the last marigold blooms

    // the parent's side, on its own
    final key2 = GlobalKey();
    await pumpAnswer(tester, key: key2, reduced: false);
    Future<void> shoot2() async {
      final b = key2.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await b.toImage(pixelRatio: _dpr.toDouble());
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/f_${(frame++).toString().padLeft(4, '0')}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> play2(double seconds) async {
      for (var i = 0; i < (seconds * 30).round(); i++) {
        await tester.pump(const Duration(microseconds: 33333));
        await shoot2();
      }
    }

    await play2(2.4);
    await tester.tap(find.text(AnswerCopy.yes));
    await play2(2.6);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
