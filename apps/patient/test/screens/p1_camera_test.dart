// CP, camera permission (deep 01 CP): a short sheet before the system's ask says what the camera will read and that
// photos stay private; refused, it's never asked again on our own and a photo you already took or typing works the
// same; a strip typed in is written as printed, its strength split off only with a unit, never a dose.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_camera.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = false, double text = 1}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  reducedMotion: reduced,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

Future<void> _to(WidgetTester tester, int ms, int from) async {
  for (var t = from; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

CapsuleButton _button(WidgetTester tester, String label) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label));

void main() {
  setUpAll(loadAppFonts);

  test('CP-03 a strip as typed: strength only with a unit, capitals kept, all lowercase given them', () {
    expect(cpReadStrip('amoxicillin 500mg'), (name: 'Amoxicillin', strength: '500 mg'));
    expect(cpReadStrip('  paracetamol   650 MG '), (name: 'Paracetamol', strength: '650 mg'));
    expect(cpReadStrip('Dolo 650'), (name: 'Dolo 650', strength: ''), reason: 'a number in the name stays');
    expect(cpReadStrip('Vitamin D3 60000 iu'), (name: 'Vitamin D3', strength: '60000 IU'));
    expect(cpReadStrip('thyronorm 50 mcg'), (name: 'Thyronorm', strength: '50 mcg'));
    expect(cpReadStrip('ORS'), (name: 'ORS', strength: ''));
    expect(cpReadStrip('500 mg'), (name: '500 mg', strength: ''), reason: 'no name: kept as typed');
    expect(cpReadStrip(''), (name: '', strength: ''));
  });

  testWidgets('CP-01 the sheet says what the camera reads and that photos stay private', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const CameraAsk()));
    expect(find.text(CpWords.askTitle), findsOneWidget);
    expect(find.text(CpWords.private), findsOneWidget);
    expect(find.text(CpWords.allow), findsOneWidget);
    expect(find.text(CpWords.typeInstead), findsOneWidget);

    await _to(tester, 2200, 0);
    expect(find.text(CpWords.gotStrip), findsOneWidget);
    await _to(tester, 5000, 2200);
    expect(find.text(CpWords.paper), findsOneWidget);
    expect(find.text(CpWords.gotPaper), findsOneWidget);
    await _to(tester, 7900, 5000);
    expect(find.text(CpWords.desk), findsOneWidget);
    expect(find.text(CpWords.gotDesk), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('CP-02 refused: no asking again; a photo you took, typing, or Settings', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const CameraAsk(at: CpAt.refused)));
    await tester.pump();
    expect(find.text(CpWords.offTitle), findsOneWidget);
    expect(find.text(CpWords.allow), findsNothing);
    expect(find.text(CpWords.pickPhoto), findsOneWidget);
    expect(find.text(CpWords.openSettings), findsOneWidget);
    await tester.tap(find.text(CpWords.typeIt));
    await _to(tester, 600, 0);
    expect(find.text(CpWords.typeTitle), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('CP-03 typed in: the name prints on the strip as typed; nothing to add until there is one', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const CameraAsk(at: CpAt.type)));
    await tester.pump();
    expect(find.text(CpWords.typeLine), findsOneWidget);
    expect(find.text(CpWords.nameHere), findsOneWidget);
    expect(_button(tester, CpWords.add).onPressed, isNull);

    await tester.enterText(find.byType(EditableText), 'amoxicillin 500mg');
    await tester.pump();
    expect(find.bySemanticsLabel('A strip printed Amoxicillin 500 mg.'), findsOneWidget);
    expect(find.text(CpWords.nameHere), findsNothing);
    expect(_button(tester, CpWords.add).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a small phone at 200% text with reduced motion: the strip read, at once', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const CameraAsk(), reduced: true, text: 2));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text(CpWords.gotStrip), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
