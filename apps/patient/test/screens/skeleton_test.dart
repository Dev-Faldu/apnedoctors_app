// Loading, the one waiting after EN (memory, 2026-12-16; Porcelain 6-every-screen.md, Loading): a screen opens from
// what's on the phone at once, and only what's new waits, as the screen's own layout in soft blocks with one slow
// shimmer; it lands in place with the new dot. Inside a button: three breathing dots. (plan/deep/01, SK-01–SK-05.)
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = false, double text = 1}) => phone(
  Navigator(
    key: UniqueKey(), // each pump opens its own screen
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

Widget _screen(String id, {bool reduced = false, double text = 1}) => _page(
  Builder(builder: allScreens.firstWhere((s) => s.id == id).build),
  reduced: reduced,
  text: text,
);

int get _ticking => SchedulerBinding.instance.transientCallbackCount;

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('SK-01 a skeleton takes the room of what it stands for, at 100% and 200% text', (tester) async {
    // Line for line: a title that wraps at 200% grows when it lands, and the space eases to it (Arriving).
    setPhone(tester, const Size(390, 844));
    for (final text in [1.0, 2.0]) {
      const skeleton = Key('skeleton');
      const real = Key('real');
      await tester.pumpWidget(
        _page(
          Column(
            children: [
              const SkeletonRow(key: skeleton),
              KeyedSubtree(
                key: real,
                child: kindRow('Lipid profile', sub: 'Thyrocare', glyph: RisoGlyph.tube, onTap: () {}),
              ),
            ],
          ),
          text: text,
        ),
      );
      await tester.pump();
      expect(
        tester.getSize(find.byKey(skeleton)).height,
        moreOrLessEquals(tester.getSize(find.byKey(real)).height, epsilon: 1),
        reason: 'text $text',
      );
    }

    // A place card waits as the same card: nothing moves when it lands.
    await tester.pumpWidget(_screen('F1-list-loading'));
    // once the page has risen in (its one entrance), before the places land at 1.8 s
    await tester.pump(const Duration(milliseconds: 1300));
    final waiting = tester.getRect(find.byType(PorcelainCard).first);
    await _wait(tester, 3000);
    expect(find.text('City Clinic'), findsOneWidget);
    final landed = tester.getRect(find.byType(PorcelainCard).first);
    expect(landed.top, moreOrLessEquals(waiting.top, epsilon: .5));
    expect(landed.height, moreOrLessEquals(waiting.height, epsilon: .5));
  });

  testWidgets('SK-02 one slow shimmer (1.6 s) while it waits; still with reduced motion', (tester) async {
    setPhone(tester, const Size(390, 844));
    expect(skeletonPeriod, const Duration(milliseconds: 1600));
    const block = Skeleton(child: SkeletonBlock(width: 200, height: 20));

    await tester.pumpWidget(_page(block));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_ticking, greaterThan(0), reason: 'the light crosses the blocks');

    await tester.pumpWidget(_page(block, reduced: true));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_ticking, 0, reason: 'reduced motion stops everything');
    expect(find.byType(SkeletonBlock), findsOneWidget);
  });

  testWidgets('SK-03 a screen reader hears one line for what is coming, never the blocks', (tester) async {
    setPhone(tester, const Size(390, 844));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_screen('F1-list-loading'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel('Finding care near you'), findsOneWidget, reason: 'four cards wait, said once');
    await _wait(tester, 3000);
    expect(find.bySemanticsLabel('Finding care near you'), findsNothing);
    expect(find.text('CIMS Hospital'), findsOneWidget);

    await tester.pumpWidget(_screen('R1-arriving'));
    await _wait(tester, 2000);
    expect(find.bySemanticsLabel('A paper is coming in'), findsOneWidget, reason: 'only the next one is said');
    semantics.dispose();
  });

  testWidgets('SK-04 what is on the phone shows at once; only the new thing waits, then lands with the new dot', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1800));

    // Today: the brief from the phone at once; only the agent's pharmacy check is on its way, in its own row.
    await tester.pumpWidget(_screen('TODAY-arriving'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Your morning dose'), findsOneWidget);
    expect(find.text('Ba’s 9:00 dose: taken'), findsOneWidget);
    expect(find.text('Refill Amoxicillin 500'), findsOneWidget);
    expect(find.text('4 left. Checking pharmacies near you.'), findsOneWidget);
    expect(find.text('Apollo Pharmacy, Vastrapur has it, open till 9 pm'), findsNothing);
    expect(find.byType(Skeleton), findsOneWidget);
    await _wait(tester, 3000);
    expect(find.text('Apollo Pharmacy, Vastrapur has it, open till 9 pm'), findsOneWidget);
    expect(find.byType(NewDot), findsOneWidget);
    expect(find.byType(Skeleton), findsNothing);
    // AG-21: it lands where it is; the stack doesn't reshuffle while you look.
    expect(find.text('Refill Amoxicillin 500'), findsOneWidget);
    expect(find.text('Your morning dose'), findsOneWidget);

    // Today as usual has nothing waiting and no new dot.
    await tester.pumpWidget(_screen('TODAY'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Your morning dose'), findsOneWidget);
    expect(find.byType(NewDot), findsNothing);
    expect(find.byType(Skeleton), findsNothing);
    await _wait(tester, 400);

    // Places: the filters work at once; the cards land one after another.
    await tester.pumpWidget(_screen('F1-list-loading'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Shortest wait'), findsOneWidget);
    expect(find.text('City Clinic'), findsNothing);
    expect(find.byType(Skeleton), findsNWidgets(4));
    await _wait(tester, 1900);
    expect(find.text('City Clinic'), findsOneWidget);
    expect(find.text('CIMS Hospital'), findsNothing);
    await _wait(tester, 1000);
    expect(find.byType(Skeleton), findsNothing);

    // Records: your papers at once; the ones EN kept for later come in one by one.
    await tester.pumpWidget(_screen('R1-arriving'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Complete blood count'), findsOneWidget);
    expect(find.text('Coming in through your ABHA'), findsOneWidget);
    expect(find.text('0 of 3'), findsOneWidget);
    await _wait(tester, 2000);
    expect(find.text('Lipid profile'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    await _wait(tester, 2200);
    expect(find.text('Just came in'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);
    expect(find.byType(NewDot), findsNWidgets(3));
  });

  testWidgets('SK-04 with reduced motion the new things still arrive, in place, without moving', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_screen('F1-list-loading', reduced: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('City Clinic'), findsNothing);
    await _wait(tester, 2600);
    expect(find.text('City Clinic'), findsOneWidget);
    expect(find.byType(Skeleton), findsNothing);
  });

  testWidgets('SK-05 a busy button keeps its words, breathes three dots and lets a tap wait', (tester) async {
    setPhone(tester, const Size(390, 844));
    var taps = 0;
    Widget button({bool reduced = false}) => _page(
      Center(
        child: CapsuleButton(label: 'Sending code', busy: true, onPressed: () => taps++),
      ),
      reduced: reduced,
    );

    await tester.pumpWidget(button());
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sending code'), findsOneWidget);
    expect(find.byType(BreathingDots), findsOneWidget);
    expect(_ticking, greaterThan(0));
    await tester.tap(find.text('Sending code'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 0);

    await tester.pumpWidget(button(reduced: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BreathingDots), findsOneWidget);
    expect(_ticking, 0);
  });
}
