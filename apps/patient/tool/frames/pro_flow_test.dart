// Renders For doctors frame by frame: Welcome → For doctors → the partner welcome (the a wakes in its stethoscope) →
// "join as a partner." (Doctor) → their number and code → the details, landing on the practice card as they're typed → the three documents
// stamping onto it → Send for checking: the seal → approved: the foil rosette.
//   flutter test tool/frames/pro_flow_test.dart --dart-define=OUT=/path/to/dir [--dart-define=DPR=2]
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/get_started/pz_number.dart' show PzNumberCopy;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/application_screen.dart';
import 'package:apnedoctors/features/pro/pro.dart';

import '../../test/support/code_driver.dart' show codeInput;
import '../../test/support/fonts.dart';
import '../../test/support/returning_driver.dart';

const _out = String.fromEnvironment('OUT');
const _dpr = int.fromEnvironment('DPR', defaultValue: 1);

void main() {
  testWidgets('For doctors', (tester) async {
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

    Future<void> typeIn(String fieldKey, String text) async {
      final f = find.descendant(
        of: find.byWidgetPredicate((w) => w is ProFieldBox && w.field.key == fieldKey),
        matching: find.byType(EditableText),
      );
      await tester.ensureVisible(f);
      await tester.tap(f);
      await play(.2);
      for (var i = 1; i <= text.length; i++) {
        await tester.enterText(f, text.substring(0, i));
        await play(.05);
      }
      await play(.25);
    }

    final pro = FakeProService();
    await pumpFlow(
      tester,
      key: key,
      reduced: false,
      store: MemoryLaunchStore()..openedBefore = true,
      pro: pro,
      picker: FakePicker(file: pdf, photo: jpg),
    );
    tester.view.devicePixelRatio = _dpr.toDouble();
    tester.view.physicalSize = const Size(390, 844) * _dpr.toDouble();
    await play(3.2);
    await tester.tap(find.text('For doctors'));
    await play(2.6);
    await tester.tap(find.text(ProCopy.join));
    await play(1.2);
    await tester.tap(find.bySemanticsLabel('${ProKind.doctor.label}. ${ProKind.doctor.asks}'));
    await play(1);
    await tester.tap(find.text(ProCopy.next));
    await play(1.4);
    // PR2: their own number, then the code; the account decides it's a partner's: the application
    for (var i = 1; i <= 10; i++) {
      await tester.enterText(find.byType(EditableText), '9876543210'.substring(0, i));
      await play(.08);
    }
    await play(.4);
    await tester.tap(find.text(PzNumberCopy.send));
    await play(1.8);
    for (var i = 1; i <= 6; i++) {
      await tester.enterText(codeInput, '482913'.substring(0, i));
      await play(.12);
    }
    await play(3.4);
    await typeIn('full_name', 'Asha Rao');
    await typeIn('speciality', 'General medicine');
    await typeIn('council', 'Gujarat Medical Council');
    await typeIn('registration_number', 'G-28411');
    await typeIn('registration_year', '2014');
    FocusManager.instance.primaryFocus?.unfocus();
    await play(.6);
    await tester.tap(find.text(ProCopy.next));
    await play(1.4);
    await glide(-400, .5);
    for (final d in ProDoc.values) {
      final add = d == ProDoc.selfie ? find.text(ProCopy.takePhoto).last : find.text(ProCopy.chooseFile).first;
      await tester.ensureVisible(add);
      await play(.3);
      await tester.tap(add);
      await play(1.1);
    }
    await tester.tap(find.text(ProCopy.send));
    await play(2.6);
    pro.app = pro.app!.copyWith(status: ProStatus.approved);
    await tester.tap(find.text('Check again'));
    await play(3);
  });
}
