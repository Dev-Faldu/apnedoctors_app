// Tests from a lab, the patient's side, edge cases on live screens: JOURNEY-01 a sample the lab couldn't test says why
// in plain words, that a new sample is free, and gives the new code (never a made-up reason).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/lab.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/screens/patient/p3_lab_live.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('JOURNEY-01 a sample that couldn’t be tested: why in plain words, free again, the new code', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    final s = LiveLabs.sample(status: LabStatus.recollect);
    await tester.pumpWidget(_page(LiveLabJourney(sample: s)));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(LabWords.redoTitle), findsOneWidget);
    expect(find.textContaining(LabWords.why('haemolysed')), findsOneWidget);
    expect(find.textContaining('free'), findsOneWidget);
    expect(find.text(LabWords.showCode), findsOneWidget);
  });
}
