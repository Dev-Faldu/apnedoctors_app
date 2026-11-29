// Renders "your card, from your words" (GS7b) frame by frame: the card's first step → Say it in your words → typing →
// reading → here's what I heard → one removed → Put it on my card → it lands with a shine, on to making it yours.
//   flutter test tool/frames/card_words_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';

import '../../test/support/card_driver.dart';
import '../../test/support/fonts.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('your card, from your words', (tester) async {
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

    final reader = FakeCardReader(hold: true);
    await pumpCard(tester, key: key, reduced: false, reader: reader);
    tester.view.devicePixelRatio = _dpr.toDouble();
    tester.view.physicalSize = const Size(390, 844) * _dpr.toDouble();
    await play(1.4);
    await tester.tap(find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')));
    await play(1.0);
    const words = 'Mera blood group B+ hai. Penicillin aur peanuts se allergy. Mumma Asha 98765 43210';
    for (var i = 8; i <= words.length; i += 8) {
      await tester.enterText(find.byType(EditableText).last, words.substring(0, i));
      await play(.12);
    }
    await tester.enterText(find.byType(EditableText).last, words);
    await play(.5);
    await tester.tap(find.text(WordsCopy.fill));
    await play(1.2); // reading
    reader.pending!.complete(
      const CardHeard(
        EmergencyCard(
          blood: BloodGroup.bPos,
          allergies: ['Penicillin', 'peanuts'],
          contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210')],
        ),
      ),
    );
    await play(1.8); // here's what I heard
    await tester.tap(find.text(WordsCopy.apply));
    await play(2.6); // it lands with a shine
  }, timeout: const Timeout(Duration(minutes: 20)));
}
