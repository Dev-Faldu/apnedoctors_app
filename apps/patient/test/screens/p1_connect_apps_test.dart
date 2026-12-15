// G15, connect your apps. Each kind is its own switch, nothing picked to start; the yes is given in Health Connect (or
// Apple Health), kind by kind. Two sources never count the same hour twice (G15-01); a no stays a no, with a way to
// settings and never a loop of asking (G15-02); no Health Connect means get it first (G15-03); nothing yet is words,
// never a zero (G15-04); the last 30 days, older only with its own yes (G15-05); sleep only as usual times (G15-06);
// read only, never written, never in the background (G15-07); no ranges or verdicts (G15-08). The same for everyone
// (plan/deep/01-getting-in.md, G15).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_connect_apps.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, double text = 1}) => phone(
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

String _words(WidgetTester tester) =>
    [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''].join(' | ');

ConnectAppsState _state(WidgetTester tester) => tester.state<ConnectAppsState>(find.byType(ConnectAppsFlow));

void _tall(WidgetTester tester) => setPhone(tester, const Size(390, 2400));

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label)).onPressed != null;

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('G15-01 two sources never count the same hour twice: the one higher in your order counts', () {
      final c = countedOnce(caStepHours, caOrder);
      expect(c.total, 7830);
      expect(c.added, [('Your watch', 7412), ('This phone', 418)]);
      expect(c.own, [('Your watch', 7412), ('This phone', 6980)]);
      expect(c.addedUp, 14392);
      expect(CaWords.notAddedUp(c.addedUp), 'Counted once, not 14,392.');
    });

    test('G15-01 the order is the person\'s: phone first, the phone counts', () {
      final c = countedOnce(caStepHours, const ['This phone', 'Your watch']);
      expect(c.total, 6980);
      expect(c.added, [('This phone', 6980)]);
    });

    test('G15-01 a source not in the order goes last; one source is just itself', () {
      final c = countedOnce([
        (source: 'A ring', hour: 9, steps: 500),
        (source: 'Your watch', hour: 9, steps: 400),
        (source: 'A ring', hour: 10, steps: 300),
      ], caOrder);
      expect(c.total, 700);
      expect(c.added, [('Your watch', 400), ('A ring', 300)]);
      final alone = countedOnce(caPhoneOnly, caOrder);
      expect(alone.total, 6980);
      expect(alone.own, hasLength(1));
    });

    test('G15-06 sleep is only your usual times, across midnight, to the quarter hour', () {
      final u = usualTimes(caNights)!;
      expect(u.asleep, 23 * 60 + 30);
      expect(u.up, 7 * 60);
      expect(usualTimes(caNights.take(2).toList()), isNull, reason: 'fewer than three nights tell nothing');
      final late = usualTimes([
        for (final d in [1, 2, 3]) (asleep: DateTime(2026, 12, d + 1, 0, 50), up: DateTime(2026, 12, d + 1, 8, 10)),
      ])!;
      expect(late.asleep, 45, reason: '12:50 am rounds to 12:45 am, not to the evening before');
    });

    test('G15-07 every permission is a read, never a write', () {
      for (final k in CaKind.values) {
        expect(k.healthConnect, isNotEmpty);
        for (final p in k.healthConnect) {
          expect(p, startsWith('android.permission.health.READ_'));
          expect(p, isNot(contains('BACKGROUND')));
        }
        expect(k.healthKit, isNotEmpty);
      }
      expect(CaKind.sleep.healthConnect, ['android.permission.health.READ_SLEEP']);
    });

    test('numbers are written the Indian way people read on their phones here', () {
      expect(caNumber(7830), '7,830');
      expect(caNumber(14392), '14,392');
      expect(caNumber(418), '418');
    });
  });

  group('the screen', () {
    testWidgets('nothing is picked to start, and the dock waits for a pick', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow()));
      await tester.pump(const Duration(seconds: 1));
      expect(_state(tester).tiles.values.toSet(), {CaTile.off});
      expect(_enabled(tester, CaWords.pickFirst), isFalse);
      expect(find.text(CaWords.pickLine(false)), findsOneWidget);
      await _tap(tester, 'Steps');
      await _tap(tester, 'Sleep times');
      expect(_enabled(tester, CaWords.bringIn(2)), isTrue);
      await _tap(tester, 'Sleep times');
      expect(find.text(CaWords.bringIn(1)), findsOneWidget);
    });

    testWidgets('G15-01 bring in: each number with where it\'s from, steps counted once', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow()));
      await tester.pump(const Duration(seconds: 1));
      for (final k in CaKind.values) {
        await _tap(tester, k.label);
      }
      await _tap(tester, CaWords.bringIn(5));
      await tester.pump(const Duration(seconds: 2));
      expect(_state(tester).tiles.values.toSet(), {CaTile.on});
      final w = _words(tester);
      expect(w, contains('7,830'));
      expect(w, contains('Counted once, not 14,392.'));
      expect(w, contains(CaWords.whileOff));
      expect(w, contains('68'));
      expect(w, contains('From your watch | 10:12 pm'));
      expect(w, contains('118/76'));
      expect(w, contains('Before breakfast'));
      expect(w, contains('11:30 pm'));
      expect(w, contains('7:00 am'));
      expect(w, contains(CaWords.days30));
      expect(w, contains(CaWords.readOnly));
      expect(find.text(CaWords.cont), findsOneWidget);
    });

    testWidgets('G15-02 a no stays a no: it says so, points to settings, and never asks again', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.some)));
      await tester.pump(const Duration(seconds: 2));
      final s = _state(tester);
      expect(s.tiles[CaKind.pressure], CaTile.refused);
      expect(s.tiles[CaKind.glucose], CaTile.refused);
      expect(find.text(CaWords.saidNo(false)), findsNWidgets(2));
      await _tap(tester, 'Blood pressure');
      expect(_state(tester).tiles[CaKind.pressure], CaTile.refused, reason: 'never a loop of asking');
      expect(find.text(CaWords.goThere(false)), findsOneWidget);
    });

    testWidgets('G15-03 no Health Connect: get it first, the kinds wait', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.get)));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(CaWords.noHc), findsOneWidget);
      expect(find.text(CaWords.getHc), findsOneWidget);
      await _tap(tester, 'Steps');
      expect(_state(tester).tiles[CaKind.steps], CaTile.off, reason: 'nothing to pick from yet');
      await _tap(tester, CaWords.getHc);
      expect(find.text(CaWords.pickFirst), findsOneWidget);
    });

    testWidgets('G15-04 nothing yet is said in words, never a zero; no watch is a whole source', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.empty)));
      await tester.pump(const Duration(seconds: 2));
      final w = _words(tester);
      expect(w, contains('6,980'));
      expect(w, isNot(contains('Counted once')), reason: 'one source, nothing to join');
      expect(w, isNot(contains(CaWords.whileOff)));
      expect(find.text(CaWords.nothing), findsNWidgets(4));
      expect(RegExp(r'(^|\| )0( |$)').hasMatch(w), isFalse);
    });

    testWidgets('G15-05 the last 30 days; older only with its own yes', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.on)));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(CaWords.days30), findsOneWidget);
      await _tap(tester, CaWords.older);
      expect(find.text(CaWords.everything(false)), findsOneWidget);
      expect(find.text(CaWords.olderIn), findsOneWidget);
      expect(find.text(CaWords.older), findsNothing);
    });

    testWidgets('on an iPhone: Apple Health, no 30-day line, and a no reads as nothing yet', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.iphone)));
      await tester.pump(const Duration(seconds: 2));
      final w = _words(tester);
      expect(w, contains(CaWords.connected(true)));
      expect(w, contains(CaWords.everything(true)));
      expect(w, isNot(contains('Health Connect')));
      expect(_state(tester).tiles[CaKind.glucose], CaTile.nothing);
      expect(w, contains(CaWords.nothingIphone));
    });

    testWidgets('turning a kind off keeps what came in, with Undo', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.on)));
      await tester.pump(const Duration(seconds: 2));
      await _tap(tester, 'Heart rate');
      expect(_state(tester).tiles[CaKind.heart], CaTile.off);
      expect(find.text(CaWords.off('Heart rate')), findsOneWidget);
      await _tap(tester, CaWords.undo);
      expect(_state(tester).tiles[CaKind.heart], CaTile.on);
      expect(find.text(CaWords.off('Heart rate')), findsNothing);
    });

    testWidgets('G15-08 no verdicts, goals, scores or ranges anywhere; the same for everyone', (tester) async {
      _tall(tester);
      for (final at in CaAt.values) {
        await tester.pumpWidget(_page(ConnectAppsFlow(key: ValueKey(at), at: at)));
        await tester.pump(const Duration(seconds: 2));
        final w = _words(tester).toLowerCase();
        for (final bad in [
          'normal',
          'high',
          'low',
          'healthy',
          'goal',
          'good',
          'score',
          'range',
          'hours',
          'great',
          'she',
          'he',
          'his',
          'her',
          'woman',
          'man',
        ]) {
          expect(RegExp('\\b$bad\\b').hasMatch(w), isFalse, reason: '$at says "$bad"');
        }
      }
    });

    testWidgets('mid-wake, the steps are still counting up', (tester) async {
      _tall(tester);
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.on), reduced: false));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('7,830'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('7,830'), findsOneWidget);
    });

    testWidgets('at 200% text the tiles stand in one column and nothing overflows', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const ConnectAppsFlow(at: CaAt.on), text: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      final steps = tester.getRect(find.text('Steps'));
      await tester.scrollUntilVisible(find.text('Heart rate'), 200, scrollable: find.byType(Scrollable).first);
      final heart = tester.getRect(find.text('Heart rate'));
      final pressureFinder = find.text('Blood pressure');
      await tester.scrollUntilVisible(pressureFinder, 200, scrollable: find.byType(Scrollable).first);
      final pressure = tester.getRect(pressureFinder);
      expect(heart.left, closeTo(steps.left, 1));
      expect(pressure.left, closeTo(heart.left, 1), reason: 'one column, not two');
      expect(tester.takeException(), isNull);
    });
  });
}
