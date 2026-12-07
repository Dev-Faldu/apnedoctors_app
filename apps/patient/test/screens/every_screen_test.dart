// Every screen in the atlas opens without an error, overflow or missing piece: on a small phone (360×640) and a large
// one (390×844), with text at 100% and 200%, by day and by night, with motion and with reduced motion. This is the
// frontend's safety net while screens are built fast; goldens come per part once a part is approved.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _open(ScreenEntry e, PorcelainMode mode, {required double text, required bool reduced}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: mode,
        child: Builder(builder: e.build),
      ),
    ),
  ),
  textScale: text,
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

void main() {
  setUpAll(loadAppFonts);

  test('every screen has its own ID, a name and a part', () {
    final ids = <String>{};
    for (final s in allScreens) {
      expect(ids.add(s.id), isTrue, reason: '${s.id} is listed twice');
      expect(s.name.trim(), isNotEmpty);
      expect(s.part.trim(), isNotEmpty);
    }
  });

  const runs = [
    (Size(360, 640), 1.0, PorcelainMode.day, true),
    (Size(360, 640), 2.0, PorcelainMode.day, true),
    (Size(390, 844), 1.0, PorcelainMode.day, false),
    (Size(390, 844), 2.0, PorcelainMode.day, true),
    (Size(390, 844), 1.0, PorcelainMode.night, true),
  ];

  for (final e in allScreens) {
    testWidgets('${e.id} ${e.name} opens cleanly', (tester) async {
      final reports = <String>[];
      final handler = FlutterError.onError;
      FlutterError.onError = (d) => reports.add(d.toStringShort() == '' ? '$d' : d.toString());
      try {
        for (final (size, text, mode, reduced) in runs) {
          setPhone(tester, size);
          await tester.pumpWidget(_open(e, mode, text: text, reduced: reduced));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 400));
          }
          await tester.pumpWidget(const SizedBox());
          expect(
            reports,
            isEmpty,
            reason:
                '${e.id} at ${size.width.round()}×${size.height.round()}, text ${text * 100}%, $mode:\n${reports.join('\n')}',
          );
        }
      } finally {
        FlutterError.onError = handler;
      }
    });
  }
}
