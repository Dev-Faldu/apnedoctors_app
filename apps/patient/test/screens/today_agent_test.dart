// Today drawn by the agent's core (deep 19 §8, deep 02 TODAY and NIGHT): the stack, Later today, This week and Done
// today all come from the brief the core ranks from the sample world's signals, never from hand-written cards.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _screen(String id) => phone(
  Navigator(
    key: UniqueKey(),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: PorcelainMode.day,
        child: Builder(builder: allScreens.firstWhere((s) => s.id == id).build),
      ),
    ),
  ),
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

void main() {
  setUpAll(loadAppFonts);

  testWidgets('TODAY the stack is the core’s brief: the dose due now in front, marked in place with Undo', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_screen('TODAY'));
    await _wait(tester, 1200);
    expect(find.text('Your morning dose'), findsOneWidget);
    expect(find.text('1 capsule, as Dr Mehta wrote'), findsOneWidget);
    expect(find.text('9:00, after breakfast'), findsOneWidget);
    expect(find.text('1 of 4'), findsOneWidget);

    await tester.tap(find.text('Why am I seeing this?').first);
    await tester.pump();
    expect(find.text('It’s due now. Dr Mehta’s plan has a morning dose after breakfast.'), findsOneWidget);

    await tester.tap(find.text('Mark as taken'));
    await _wait(tester, 600);
    expect(find.text('Taken at 9:10'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await _wait(tester, 600);
    expect(find.text('Mark as taken'), findsOneWidget);
  });

  testWidgets('TODAY below the stack: later today, this week for Ba, and what was done today', (tester) async {
    setPhone(tester, const Size(390, 2000));
    await tester.pumpWidget(_screen('TODAY'));
    await _wait(tester, 1200);
    expect(find.text('Later today'), findsOneWidget);
    expect(find.text('Your night dose'), findsOneWidget);
    expect(find.text('9:30, after dinner'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Book Ba’s eye checkup'), findsOneWidget);
    expect(find.text('Done today'), findsOneWidget);
    expect(find.text('Ba’s 9:00 dose: taken'), findsOneWidget);
    expect(find.text('Fam, 2 minutes ago'), findsOneWidget);
    expect(find.text('Refill Amoxicillin 500'), findsNothing, reason: 'it is the fourth card, behind the front one');
  });

  testWidgets('NIGHT only what matters tonight: the night dose in front, nothing below', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(_screen('NIGHT'));
    await _wait(tester, 1200);
    expect(find.text('Your night dose'), findsOneWidget);
    expect(find.text('10:30, after dinner'), findsOneWidget);
    expect(find.text('Tonight'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Later'), findsNothing, reason: 'at night a dose is taken or not, never put off');
    expect(find.text('Later today'), findsNothing);
    expect(find.text('Done today'), findsNothing);
  });
}
