// Quit tobacco for anyone, in Care (founder, 2026-12-27: his space is gone; its useful parts are in the app for
// everyone). QT-01 … QT-05.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_home.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p3_quit_live.dart';

import '../support/harness.dart';

Future<void> _open(WidgetTester tester, QuitSample s, {List overrides = const [], double textScale = 1}) async {
  await tester.pumpWidget(
    phone(
      PorcelainScope(
        mode: PorcelainMode.day,
        child: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (context, _, _) => LiveQuitPage(sample: s)),
        ),
      ),
      overrides: overrides,
      textScale: textScale,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 1500)); // the page's entrance has played
}

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
}

void main() {
  testWidgets('QT-01 a quit day is set from what you use; nothing picked is refused in words', (tester) async {
    setPhone(tester, const Size(390, 844));
    final s = QuitSample();
    await _open(tester, s);
    expect(find.text(QuitCopy.why), findsOneWidget);
    await _tap(tester, QuitCopy.set);
    expect(find.text(QuitCopy.pickOne), findsOneWidget);
    expect(s.calls, isEmpty);
    await _tap(tester, 'Bidi');
    await _tap(tester, 'Tomorrow');
    await _tap(tester, QuitCopy.set);
    final tomorrow = quitToday().add(const Duration(days: 1)).toIso8601String().substring(0, 10);
    expect(s.calls, ['set bidi $tomorrow']);
    expect(find.text('Tomorrow'), findsOneWidget); // the big line: tomorrow your quit day comes
    expect(find.text(QuitCopy.under(s.quit!, quitToday())), findsOneWidget);
  });

  testWidgets('QT-02 had one? asks first, then the quit day is today and nothing is counted', (tester) async {
    setPhone(tester, const Size(390, 844));
    final s = QuitSample(
      quit: QuitPlan(uses: {QuitUse.cigarettes}, quitOn: quitToday().subtract(const Duration(days: 12))),
    );
    await _open(tester, s);
    expect(find.text('12 days'), findsOneWidget);
    await _tap(tester, QuitCopy.hadOne);
    expect(s.calls, isEmpty, reason: 'asked first');
    await _tap(tester, QuitCopy.startAgain);
    expect(s.calls, ['again']);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text(QuitCopy.startedAgain), findsOneWidget);
    for (final w in [QuitCopy.hadOneWhy, QuitCopy.startedAgain, QuitCopy.why, QuitCopy.cravingWhy]) {
      expect(w, isNot(matches(RegExp(r'streak|lost|failed|relapse|shame|weak', caseSensitive: false))));
    }
  });

  testWidgets('QT-03 the quit line is one tap, and a craving gets a slow minute', (tester) async {
    setPhone(tester, const Size(390, 844));
    final dialled = <String>[];
    final s = QuitSample(
      quit: QuitPlan(uses: {QuitUse.chewing}, quitOn: quitToday()),
    );
    await _open(
      tester,
      s,
      overrides: [
        diallerProvider.overrideWithValue((n) async {
          dialled.add(n);
        }),
      ],
    );
    await _tap(tester, QuitCopy.line);
    expect(dialled, ['18001122356']);
    await _tap(tester, QuitCopy.craving);
    expect(find.byType(BreathRing), findsOneWidget);
  });

  testWidgets('QT-04 at 200% on a small phone nothing overflows, set or not', (tester) async {
    for (final s in [
      QuitSample(),
      QuitSample(
        quit: QuitPlan(uses: {...QuitUse.values}, quitOn: quitToday().add(const Duration(days: 5))),
      ),
    ]) {
      setPhone(tester, const Size(360, 640));
      await _open(tester, s, textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test(
    'QT-05 his space is gone: the gender step says nothing about a space for men, and Care opens Quit for anyone',
    () {
      expect(SpaceCopy.genderNote('man'), isNot(contains('space')));
      final care = File('lib/screens/patient/p2_visit_live.dart').readAsStringSync();
      expect(care, contains("onTap: () => to(context, 'QUIT')"));
      final today = File('lib/screens/patient/p1_home_ask.dart').readAsStringSync();
      expect(today, isNot(contains("label: 'His space'")));
      expect(today, contains('if (!night && !his)'));
      final profile = File('lib/screens/patient/p4_profile_live.dart').readAsStringSync();
      expect(profile, isNot(contains("('His space'")));
      // the server's quit functions need only the care consent, never a space
      final sql = File('../../supabase/migrations/20261205090000_mind_and_his_space.sql').readAsStringSync();
      final set = sql.substring(
        sql.indexOf('create function public.quit_set'),
        sql.indexOf('create function public.quit_again'),
      );
      expect(set, contains('private.cared()'));
      expect(set, isNot(contains('spaces')));
    },
  );
}
