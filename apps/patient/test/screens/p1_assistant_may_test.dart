// AP, what your assistant may do. Five jobs, each Off / Ask first / Allowed, all starting at Ask first. Messaging a
// doctor is never Allowed; payments are only drafted and paying always asks; a teen's booking stops at Ask first
// (AP-01); changing booking in the middle of a booking stops it before its next step (AP-02). The a says what it would
// say for each choice. The same for everyone (plan/deep/01-getting-in.md, AP).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_assistant_may.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {double text = 1}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  reducedMotion: true,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

String _words(WidgetTester tester) =>
    [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''].join(' | ');

AssistantMayState _state(WidgetTester tester) => tester.state<AssistantMayState>(find.byType(AssistantMayFlow));

Future<void> _pick(WidgetTester tester, ApJob job, ApLevel level) async {
  final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(job.label)}: ${level.label}'));
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('everything starts at Ask first', () => expect(apStart, ApLevel.ask));

    test('messaging a doctor is never Allowed, for anyone', () {
      expect(apCap(ApJob.message, teen: false), ApLevel.ask);
      expect(apCap(ApJob.message, teen: true), ApLevel.ask);
    });

    test('AP-01 a teen books at Ask first at most; an adult can allow it', () {
      expect(apCap(ApJob.book, teen: true), ApLevel.ask);
      expect(apCap(ApJob.book, teen: false), ApLevel.allowed);
      expect(apCap(ApJob.read, teen: true), ApLevel.allowed);
    });

    test('payments are only drafted: no line ever says it paid', () {
      for (final l in ApLevel.values) {
        final w = apLine(ApJob.pay, l).words.toLowerCase();
        expect(w, isNot(contains('paid')));
        if (l != ApLevel.off) expect(w, contains('draft'));
      }
    });

    test('each level says what it does: Off tells, Ask first asks, Allowed does', () {
      for (final j in ApJob.values) {
        expect(apLine(j, ApLevel.off).say, ApSay.told, reason: '$j off');
        expect(apLine(j, ApLevel.ask).say, ApSay.asks, reason: '$j ask');
        if (apCap(j, teen: false) == ApLevel.allowed) expect(apLine(j, ApLevel.allowed).say, ApSay.did);
      }
    });

    test('reading records copies the paper, never a verdict', () {
      final w = apLine(ApJob.read, ApLevel.allowed).words.toLowerCase();
      expect(w, contains('as printed'));
      for (final bad in ['normal', 'low', 'high', 'healthy', 'fine']) {
        expect(RegExp('\\b$bad\\b').hasMatch(w), isFalse, reason: bad);
      }
    });
  });

  group('the screen', () {
    testWidgets('all five start at Ask first, and the a asks before booking', (tester) async {
      setPhone(tester, const Size(390, 2000));
      await tester.pumpWidget(_page(const AssistantMayFlow()));
      await tester.pump(const Duration(seconds: 1));
      expect(_state(tester).levels.values.toSet(), {ApLevel.ask});
      final w = _words(tester);
      expect(w, contains('Book Dr Anjali Mehta, Tue 10:30?'));
      expect(w, contains('Yes'));
      expect(w, contains('Not now'));
      expect(w, contains(ApWords.neverPays));
    });

    testWidgets('picking a level shows what the assistant would say, right away', (tester) async {
      setPhone(tester, const Size(390, 2000));
      await tester.pumpWidget(_page(const AssistantMayFlow()));
      await tester.pump(const Duration(seconds: 1));
      await _pick(tester, ApJob.book, ApLevel.allowed);
      expect(_state(tester).levels[ApJob.book], ApLevel.allowed);
      expect(_words(tester), contains('Booked Dr Anjali Mehta, Tue 10:30. Token 4.'));
      expect(_words(tester), contains('Undo'));
      await _pick(tester, ApJob.call, ApLevel.off);
      expect(_words(tester), contains('I won’t call anyone. SOS still calls.'));
    });

    testWidgets('Allowed for messaging a doctor stays locked, and says why', (tester) async {
      setPhone(tester, const Size(390, 2000));
      await tester.pumpWidget(_page(const AssistantMayFlow()));
      await tester.pump(const Duration(seconds: 1));
      final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(ApWords.locked(ApJob.message, ApLevel.allowed))}'));
      expect(f, findsOneWidget);
      await tester.tap(f);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_state(tester).levels[ApJob.message], ApLevel.ask);
      expect(_words(tester), contains(ApWords.messageCap));
    });

    testWidgets('AP-01 a teen can\'t allow booking; their parent\'s rules are named', (tester) async {
      setPhone(tester, const Size(390, 2000));
      await tester.pumpWidget(_page(const AssistantMayFlow(at: ApAt.teen)));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(ApWords.teenBook).hitTestable(), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(ApWords.locked(ApJob.book, ApLevel.allowed))}')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_state(tester).levels[ApJob.book], ApLevel.ask);
      await _pick(tester, ApJob.read, ApLevel.allowed);
      expect(_state(tester).levels[ApJob.read], ApLevel.allowed, reason: 'only booking is capped for a teen');
    });

    testWidgets('AP-02 changing booking mid-task stops it before its next step', (tester) async {
      setPhone(tester, const Size(390, 2000));
      await tester.pumpWidget(_page(const AssistantMayFlow(at: ApAt.stop)));
      await tester.pump(const Duration(seconds: 1));
      expect(_state(tester).task, isTrue);
      expect(find.text(ApWords.running), findsOneWidget);
      await _pick(tester, ApJob.call, ApLevel.off);
      expect(_state(tester).task, isTrue, reason: 'another job leaves the booking alone');
      await _pick(tester, ApJob.book, ApLevel.off);
      expect(_state(tester).task, isFalse);
      expect(find.text(ApWords.stopped), findsOneWidget);
    });

    testWidgets('no gendered words, and nothing overflows at 200% on a small phone', (tester) async {
      setPhone(tester, const Size(360, 640));
      for (final at in ApAt.values) {
        await tester.pumpWidget(_page(AssistantMayFlow(key: ValueKey(at), at: at), text: 2));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        final w = _words(tester).toLowerCase();
        for (final bad in ['she', 'he', 'her', 'his', 'woman', 'man']) {
          expect(RegExp('\\b$bad\\b').hasMatch(w), isFalse, reason: '$at says "$bad"');
        }
      }
    });
  });
}
