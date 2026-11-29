// Renders the returning path frame by frame: Welcome back (the a wakes, the pass tilts in with its foil) → Continue →
// Sign in's code → signed in → Today → You → Sign out → Welcome back again.
//   flutter test tool/frames/returning_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/account/welcome_back_screen.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/you/you.dart';

import '../../test/support/code_driver.dart' show codeInput;
import '../../test/support/fonts.dart';
import '../../test/support/returning_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('the returning path', (tester) async {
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

    await pumpFlow(
      tester,
      key: key,
      reduced: false,
      remembered: const Remembered(first: 'Priya', national: '9876543210'),
      account: FakeAccountService(answer: AccountLoaded(doneAccount())),
    );
    tester.view.devicePixelRatio = _dpr.toDouble();
    tester.view.physicalSize = const Size(390, 844) * _dpr.toDouble();
    await play(2.6); // the a wakes; the pass tilts in, foil crossing it
    await tester.tap(find.text(WbCopy.cont('+91 98•••••210')));
    await play(1.6); // the code is on its way; Sign in's code screen comes in
    await tester.enterText(codeInput, '482913');
    await play(3.4); // verified, then Today
    await tester.tap(find.bySemanticsLabel(TodayCopy.you));
    await play(1.2);
    await tester.ensureVisible(find.text(YouCopy.signOut));
    await play(.6);
    await tester.tap(find.text(YouCopy.signOut));
    await play(2.4); // signed out: Welcome back remembers
  }, timeout: const Timeout(Duration(minutes: 20)));
}
