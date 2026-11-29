// Renders your emergency card frame by frame: the card rises and turns into place → B+ stamps on → allergies drop in
// → the card turns round and Mumma lands on its back → make it yours (colours, a tilt under the finger, a flip) →
// saved: a shine sweeps across it and the a jumps for joy.
//   flutter test tool/frames/card_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/card/card_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart' show SpaceKind;

import '../../test/support/card_driver.dart';
import '../../test/support/fonts.dart';
import '../../test/support/harness.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('your emergency card', (tester) async {
    await loadAppFonts();
    Directory(_out).createSync(recursive: true);
    setPhone(tester, const Size(390, 844), dpr: _dpr.toDouble());
    var frame = 0;
    final key = GlobalKey();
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

    Future<void> tap(Finder f, double seconds) async {
      await tester.tap(f);
      await play(seconds);
    }

    Future<void> type(String text) async {
      await tester.enterText(find.byType(EditableText).first, text);
      await play(.35);
      await tap(find.bySemanticsLabel(CardCopy.add), .7);
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: phone(
          const CardScreen(kind: SpaceKind.her, firstName: 'Priya'),
          overrides: [
            cardServiceProvider.overrideWithValue(FakeCardService()),
            launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
          ],
        ),
      ),
    );
    await play(2.0); // the card rises and turns into place
    await tap(find.bySemanticsLabel(BloodGroup.bPos.spoken), 1.3); // B+ stamps on
    await tap(find.text(CardCopy.next), .9);
    await type('Peanuts');
    await type('Penicillin');
    FocusManager.instance.primaryFocus?.unfocus();
    await play(.4);
    await tap(find.text(CardCopy.next), .8);
    await tap(find.text(CardCopy.skipList), 1.2); // the card turns round
    await tester.tap(find.bySemanticsLabel(Relation.mumma.label));
    await play(.3);
    await tester.enterText(find.byType(EditableText).at(0), 'Asha');
    await play(.3);
    await tester.enterText(find.byType(EditableText).at(1), '9876543210');
    FocusManager.instance.primaryFocus?.unfocus();
    await play(.5);
    await tester.ensureVisible(find.text(CardCopy.addContact));
    await tap(find.text(CardCopy.addContact), 1.0); // Mumma lands on its back
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tap(find.text(CardCopy.next), 1.2); // make it yours: it turns back to the front
    await tap(find.bySemanticsLabel('Indigo card'), .7);
    await tap(find.bySemanticsLabel('Ink card'), .7);
    await tap(find.bySemanticsLabel('Vermilion card'), .7);
    // a tilt under the finger
    final card = tester.getCenter(find.bySemanticsLabel(RegExp('emergency card')));
    final g = await tester.startGesture(card);
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(9, 4));
      await play(1 / 30);
    }
    for (var i = 0; i < 16; i++) {
      await g.moveBy(const Offset(-11, -5));
      await play(1 / 30);
    }
    await g.up();
    await play(.9);
    await tap(find.bySemanticsLabel(RegExp('emergency card')), 1.0); // flip
    await tap(find.bySemanticsLabel(RegExp('emergency card')), 1.0); // and back
    await tap(find.text(CardCopy.save), 3.0); // saved: the shine, the petals, the a jumps
  }, timeout: const Timeout(Duration(minutes: 20)));
}
