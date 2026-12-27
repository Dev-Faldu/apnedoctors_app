import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/launch/launch_gate.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/features/welcome/doctors_online.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  group('LaunchStore', () {
    test('GI-01: a fresh device has not opened the app; marking is remembered', () async {
      SharedPreferences.setMockInitialValues({});
      final store = PrefsLaunchStore(await SharedPreferences.getInstance());
      expect(store.openedBefore, isFalse);
      await store.markOpened();
      final again = PrefsLaunchStore(await SharedPreferences.getInstance());
      expect(again.openedBefore, isTrue);
    });
  });

  Widget gate(LaunchKind kind, {bool reduced = false}) => phone(
    const LaunchGate(),
    reducedMotion: reduced,
    overrides: [
      launchKindProvider.overrideWithValue(kind),
      launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
      porcelainHomeProvider.overrideWithValue(false),
      // nobody online: what the live project answers today
      doctorsOnlineProvider.overrideWith((ref) => Stream.value(DoctorsOnline.fromJson({'count': 0, 'faces': []}))),
    ],
  );

  testWidgets('GI-01: openedBefore is set only once Welcome is shown, not when the opening starts', (tester) async {
    setPhone(tester, const Size(390, 844));
    final store = MemoryLaunchStore();
    await tester.pumpWidget(
      phone(
        const LaunchGate(),
        overrides: [
          launchKindProvider.overrideWithValue(LaunchKind.firstOpen),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          doctorsOnlineProvider.overrideWith((ref) => Stream.value(null)),
        ],
      ),
    );
    for (var i = 0; i < 60 * 5; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(store.openedBefore, isFalse, reason: 'still in the opening: closing now shows it again');
    for (var i = 0; i < 60 * 6; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(store.openedBefore, isTrue);
  });

  testWidgets('GI-01: the first open plays the full opening', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(gate(LaunchKind.firstOpen));
    expect(tester.widget<PzWelcome>(find.byType(PzWelcome)).start, PzWelcomeStart.full);
    // the a's disc, then the a glides into the lockup and Welcome builds around it
    await tester.pump(const Duration(seconds: 6));
    expect(find.text(PzWelcomeCopy.getStarted), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('GI-03: opened before goes to Welcome, never the full opening again', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(gate(LaunchKind.returning));
    expect(tester.widget<PzWelcome>(find.byType(PzWelcome)).start, PzWelcomeStart.returning);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('GI-62 OP1-03: reduced motion skips the opening and nothing keeps moving', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(gate(LaunchKind.firstOpen, reduced: true));
    expect(tester.widget<PzWelcome>(find.byType(PzWelcome)).start, PzWelcomeStart.settled);
    await tester.pumpAndSettle(); // settles only if no ticker runs
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
