// MN1, ApneDoctors Mind, coming soon (founder, 2026-12-16: "coming soon … not now"): the a asleep among breathing lavender
// rings, one tap to be told when it opens, and help in a hard moment one tap away, never coming soon (Tele-MANAS
// 14416, 112). Nothing on it names a condition (plan/deep/09, MN1–MN3).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart';
import 'package:apnedoctors/screens/patient/p4_mind.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, List<String> called, {bool reduced = false, double text = 1}) => phone(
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
    diallerProvider.overrideWithValue((n) async => called.add(n)),
  ],
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('MN1 coming soon: one tap to be told once, and help now is always one tap away', (tester) async {
    setPhone(tester, const Size(390, 844));
    final called = <String>[];
    await tester.pumpWidget(_page(const MindSoon(), called));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Care for your mind is on its way'), findsOneWidget);
    expect(find.text('Help in a hard moment is never coming soon.'), findsOneWidget);

    await tester.tap(find.text('Tell me when it opens'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('You’re on the list'), findsOneWidget);
    expect(find.text('We’ll tell you once, when it opens. Nothing else.'), findsOneWidget);

    await tester.ensureVisible(find.text('Tele-MANAS 14416'));
    await tester.tap(find.text('Tele-MANAS 14416'));
    await tester.ensureVisible(find.text('In danger right now? 112'));
    await tester.tap(find.text('In danger right now? 112'));
    expect(called, ['14416', '112']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('MN1 nothing names a condition; still with reduced motion; fits at 200% on a small phone', (
    tester,
  ) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const MindSoon(), [], reduced: true, text: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    final words = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join(' ').toLowerCase();
    expect(words, isNot(matches(RegExp(r'\b(depress\w*|anxiety|disorder|diagnos\w*|therapy for)\b'))));
  });

  testWidgets('Today has no mind tile for launch, and no made-up name anywhere (founder, 2026-12-22)', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const TodayHome(mode: TodayMode.firstTime, waiting: 0), [], reduced: true));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Coming soon. Help now: 14416'), findsNothing);
    final words = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join(' ');
    expect(words, isNot(contains('ApneMind')));
    expect(words, isNot(contains('Apne Mind')));
  });
}
