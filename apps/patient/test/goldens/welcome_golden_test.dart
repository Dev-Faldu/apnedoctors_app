// OP1 → OP2 · Welcome in Porcelain (board WelcomeD): settled at 360x640 and 390x844, text at 100% and 200%, and three
// moments of the first open (the a on its disc, the glide into the lockup, the glass sheet arriving). Regenerate after
// an approved design change:
//   flutter test --update-goldens test/goldens/welcome_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';

import '../support/fonts.dart';
import '../support/porcelain_samples.dart';

void _noop() {}

PzWelcome _welcome(PzWelcomeStart start, {DoctorsOnline? online}) => PzWelcome(
  start: start,
  doctorsOnline: online,
  onGetStarted: _noop,
  onSignIn: _noop,
  onForDoctors: _noop,
  onPrivacy: _noop,
);

void main() {
  setUpAll(loadAppFonts);

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      final file = 'welcome_${size.width.toInt()}x${size.height.toInt()}_text${(scale * 100).toInt()}';
      testWidgets('OP2 golden $file', (tester) async {
        debugDisableShadows = false;
        final key = GlobalKey();
        await pumpPorcelain(tester, _welcome(PzWelcomeStart.settled), size: size, textScale: scale, key: key);
        await tester.pumpAndSettle();
        await expectLater(find.byKey(key), matchesGoldenFile('welcome/$file.png'));
        debugDisableShadows = true;
      });
    }
  }

  testWidgets('OP2 golden with doctors online', (tester) async {
    debugDisableShadows = false;
    final key = GlobalKey();
    await pumpPorcelain(tester, _welcome(PzWelcomeStart.settled, online: boardDoctorsOnline), key: key);
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('welcome/welcome_online_390x844.png'));
    debugDisableShadows = true;
  });

  testWidgets('OP1 → OP2 goldens: the first open at 1.5 s, 3.2 s and 5 s', (tester) async {
    debugDisableShadows = false;
    final key = GlobalKey();
    await pumpPorcelain(tester, _welcome(PzWelcomeStart.full), motion: true, key: key);
    var at = 0;
    for (final ms in const [1500, 3200, 5000]) {
      await tester.pump(Duration(milliseconds: ms - at));
      at = ms;
      await expectLater(find.byKey(key), matchesGoldenFile('welcome/first_open_${ms}ms.png'));
    }
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
  });
}
