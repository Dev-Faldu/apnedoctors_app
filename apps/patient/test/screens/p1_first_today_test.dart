// G17, Today the first time: your first day, made from what you told us. Up to three cards, each holding the thing you
// made in setup and each from something you entered; done in one tap where the phone can do it, put away for good with
// Not now; none left, the stack folds away and Today says "All set". Never a filler card (plan/deep/01, G17-01–G17-07).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p1_entering.dart';
import 'package:apnedoctors/screens/patient/p1_first_today.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _screen(String id, {bool reduced = false}) => phone(
  Navigator(
    key: UniqueKey(),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: PorcelainMode.day,
        child: Builder(builder: allScreens.firstWhere((s) => s.id == id).build),
      ),
    ),
  ),
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G17-01 each card comes from something you entered; nothing fits, nothing is shown', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('G17'));
    await _wait(tester, 1200);
    expect(find.text('Welcome, Priya'), findsOneWidget);
    expect(find.text('Add Mumma to your fam'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.text('CALL FIRST'), findsOneWidget, reason: 'the card holds who you picked to call');

    await tester.pumpWidget(_screen('G17-none'));
    await _wait(tester, 1200);
    expect(find.text('All set, Priya'), findsOneWidget);
    expect(find.text(FirstWords.nothing), findsWidgets);
    expect(find.byType(FirstCard), findsNothing);
    expect(find.byType(FloatStack), findsNothing, reason: 'never a filler card');
    await _wait(tester, 3000);
  });

  test('G17-02 what each card does: done on the phone, its own page, or proving it’s you first', () {
    final things = [for (final l in enBrief(EnSetup.priya)) FirstThing.of(l, EnSetup.priya)];
    expect(things.map((t) => t.title), [
      'Add Mumma to your fam',
      'Set a refill for Amoxicillin 500',
      'Book the blood test you mentioned',
    ]);
    // Reaching another person waits for "Prove it's you" (deep 17).
    expect(things[0].goes, 'ID');
    expect(things[0].note, FirstWords.proveFirst);
    // A reminder on this phone reaches nobody: one tap, done. Tuesday 8 + 6 days runs out Monday; two days before.
    expect(things[1].inPlace, isTrue);
    expect(things[1].line, 'Your strips run out on Monday, by your doctor’s plan.');
    expect(things[1].action, 'Remind me Saturday');
    expect(things[1].done, 'Set for Saturday, 9:00 am. Only on this phone.');
    // A lab is yours to pick, so it opens its page; we never pick the test.
    expect(things[2].goes, 'M6');
    expect(things[2].why, contains('We never pick a test for you.'));
  });

  testWidgets('G17-02 one tap sets the refill reminder in place, with Undo', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('G17'));
    await _wait(tester, 1200);
    await tester.fling(find.text('Add Mumma to your fam'), const Offset(-300, 0), 1000);
    await _wait(tester, 800);
    await _tap(tester, 'Remind me Saturday');
    expect(find.text('Set for Saturday, 9:00 am. Only on this phone.'), findsOneWidget);
    await _tap(tester, FirstWords.undo);
    await _wait(tester, 400);
    expect(find.text('Remind me Saturday'), findsOneWidget);
    expect(find.text('Set a refill for Amoxicillin 500'), findsOneWidget, reason: 'Undo keeps you on the card');
    await _wait(tester, 2000);
  });

  testWidgets('G17-03 Not now puts a card away for good, and it can be brought back while it’s there', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('G17'));
    await _wait(tester, 1200);
    await _tap(tester, FirstWords.notNow);
    expect(find.text(FirstWords.away), findsOneWidget);
    await _tap(tester, FirstWords.back);
    await _wait(tester, 1600);
    expect(find.text('Ask Mumma'), findsOneWidget, reason: 'brought back, it stays in front');

    await _tap(tester, FirstWords.notNow);
    await _wait(tester, 1900);
    expect(find.text('Set a refill for Amoxicillin 500'), findsOneWidget, reason: 'the stack moves on by itself');
    expect(find.text('Add Mumma to your fam'), findsNothing);
  });

  for (final reduced in [false, true]) {
    testWidgets('G17-04 none left: the stack folds away, Today says all set, and Done today keeps Undo'
        '${reduced ? ' (reduced motion)' : ''}', (tester) async {
      setPhone(tester, const Size(390, 1400));
      await tester.pumpWidget(_screen('G17', reduced: reduced));
      await _wait(tester, 1200);
      await _tap(tester, FirstWords.notNow);
      await _wait(tester, 1900);
      await _tap(tester, 'Remind me Saturday');
      await _wait(tester, 1900);
      expect(find.text('Book the blood test you mentioned'), findsOneWidget);
      await _tap(tester, FirstWords.notNow);
      await _wait(tester, 2600);
      expect(find.text('All set, Priya'), findsOneWidget);
      expect(find.byType(FirstCard), findsNothing);
      expect(find.text(FirstWords.doneToday), findsOneWidget);
      expect(find.text('Refill reminder set'), findsOneWidget);

      await _tap(tester, FirstWords.undo);
      await _wait(tester, 1200);
      expect(find.text('Welcome, Priya'), findsOneWidget);
      expect(find.text('Remind me Saturday'), findsOneWidget, reason: 'undone, its card is back in front');
      expect(find.text(FirstWords.doneToday), findsNothing);
      await _wait(tester, 3000);
    });
  }

  testWidgets('G17-05 a teen: their parent’s okay first, no fam or medicine card, no space tile for him', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('G17-teen'));
    await _wait(tester, 1200);
    expect(find.text('Welcome, Rohan'), findsOneWidget);
    expect(find.text('Mumma’s okay is on its way'), findsOneWidget);
    expect(find.textContaining('to your fam'), findsNothing);
    expect(find.textContaining('refill'), findsNothing);
    expect(find.text('His space'), findsNothing);
    expect(find.text('Her space'), findsNothing);
    await _wait(tester, 3000);
  });

  testWidgets('G17-06 the first day names no day of her cycle; proving it’s you waits on Today', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('G17'));
    await _wait(tester, 1200);
    expect(find.text('Ready when you are. Yours only.'), findsOneWidget);
    expect(find.textContaining('Day 13'), findsNothing);
    expect(find.text(FirstWords.proveTitle), findsOneWidget);
    await _wait(tester, 3000);
  });

  test('G17-07 the same cards for women and men', () {
    List<String> titles(EnSetup s) => [for (final l in enBrief(s)) FirstThing.of(l, s).title];
    expect(titles(const EnSetup(gender: 'man')), titles(EnSetup.priya));
  });
}
