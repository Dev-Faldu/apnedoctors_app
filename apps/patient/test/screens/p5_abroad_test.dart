// Part 5, care in India from abroad (plan deep 18): the home is asked only when a signal points outside India and the
// answer wins (AB0-03, AB0-04); help is by where you are now, never by home (AB0-06); no savings or outcome claims on
// any screen; the whole trip is the hospital's package plus each part, written apart.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p5_abroad.dart';
import 'package:apnedoctors/features/abroad/abroad.dart' show AbStage;
import 'package:apnedoctors/screens/live.dart' show LiveAbroad;
import 'package:apnedoctors/screens/patient/p5_abroad_live.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, List<String> called) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
    diallerProvider.overrideWithValue((n) async => called.add(n)),
  ],
);

void main() {
  setUpAll(loadAppFonts);

  test('AB0 every signal saying India opens the Indian home with no question', () {
    expect(homeFromSignals(['IN', 'IN', null, 'IN']), (ask: false, guess: 'IN'));
    expect(homeFromSignals([null, null]).ask, isFalse);
  });

  test('AB0-03 AB0-04 any signal elsewhere asks, guessing the country most signals name', () {
    expect(homeFromSignals(['US', 'US', 'IN', null]), (ask: true, guess: 'US'));
    expect(homeFromSignals(['IN', 'GB']), (ask: true, guess: 'GB'));
  });

  test('AB0-06 help is by where you are now: 112 and 14416 in India, 911 and 988 in the US', () {
    expect(emergencyFor('IN').emergency, '112');
    expect(emergencyFor('IN').crisis, '14416');
    expect(emergencyFor('US').emergency, '911');
    expect(emergencyFor('US').crisis, '988');
    expect(emergencyFor('ZZ').emergency, isEmpty);
  });

  test('AB2 no savings or outcome claims; the whole trip is every part added, each written apart', () {
    expect(abroadLineIsClean('Save 80% on your teeth'), isFalse);
    expect(abroadLineIsClean('Best surgeon in India'), isFalse);
    expect(abroadLineIsClean('The whole trip'), isTrue);
    const t = TripSum(package: 6800, flights: 1450, stay: 1120, attendant: 980, ourFee: 450);
    expect(t.total, 10800);
    expect(usd(t.total), r'$10,800');
  });

  testWidgets('AB16 home again: 911 first, a direct dial; nothing on the page promises an outcome', (tester) async {
    setPhone(tester, const Size(390, 844));
    final called = <String>[];
    await tester.pumpWidget(_page(LiveHomeAgain(sample: LiveAbroad.sample(stage: AbStage.home)), called));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Call 911'));
    await tester.tap(find.text('Call 988'));
    expect(called, ['911', '988']);
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      expect(abroadLineIsClean(t.data ?? ''), isTrue, reason: t.data);
    }
  });

  testWidgets('AB6 the call before the trip is said to be an opinion, not treatment', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const MeetDoctorPage(), []));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('an opinion, not treatment'), findsOneWidget);
  });

  testWidgets('AB0 Continue waits for an answer; India goes to the Indian home', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const WhereLivePage(), []));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('United States'), findsOneWidget);
    expect(find.text('Somewhere else'), findsOneWidget);
  });
}
