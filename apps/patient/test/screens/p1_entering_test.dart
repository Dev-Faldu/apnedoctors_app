// EN, entering the app: everything given in setup floats round the a, the a reads each one, writes the first brief
// (each line saying what it came from) and lands on the Ask orb as Today rises. The brief is built on the phone from
// the answers alone (EN-03); after bedtime it's for tomorrow (EN-01); little entered means fewer objects and never a
// filler line (EN-02); reduced motion or a screen reader gets the same work and the brief, still (EN-04); there is no
// skip: EN is the setup time for the whole app, and the reading waits for the work (EN-05); a teen gets no fam or
// medicine line (EN-06); the same for women and men (EN-07); work that can't finish is kept for later and said so
// (EN-08) (plan/deep/01, EN, G17).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/scaffolds.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_entering.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart';
import 'package:apnedoctors/screens/patient/p1_your_day.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, bool online = true, bool reader = false, double text = 1}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: PorcelainMode.day,
        child: reader
            ? Builder(
                builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(accessibleNavigation: true), child: child),
              )
            : child,
      ),
    ),
  ),
  reducedMotion: reduced,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(online)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

EnteringAppState _state(WidgetTester tester) => tester.state<EnteringAppState>(find.byType(EnteringApp));

/// Plays the way in until [at] seconds on its timeline as it stands then, a frame at a time.
Future<void> _to(WidgetTester tester, double Function(EnTimeline tl) at) async {
  while (_state(tester).t < at(_state(tester).timeline) && !_state(tester).done) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The sample world's work with one piece swapped for real work.
List<EnStep> _with(String label, Future<void> Function() run) => [
  for (final s in enSampleSteps(EnSetup.priya)) s.label == label ? EnStep(s.label, thing: s.thing, run: run) : s,
];

VoidCallback? _open(WidgetTester tester) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, 'Open Today')).onPressed;

/// Shown: on screen and not faded out (the words cross over, so both can be in the tree at once).
bool _shows(WidgetTester tester, String text) =>
    find.text(text).evaluate().isNotEmpty &&
    tester
            .widgetList<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)))
            .fold<double>(1, (a, o) => a * o.opacity) >
        .9;

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('the first brief is the first three useful things, each from something entered, in G17’s order', () {
      final lines = enBrief(EnSetup.priya);
      expect(lines.map((l) => l.title), [
        'Add Mumma to your fam',
        'Set a refill for Amoxicillin 500',
        'Book the blood test you mentioned',
      ]);
      expect(lines.map((l) => l.from), ['From who to call', 'From your strips · 6 days left', 'From your words']);
      final made = enThings(EnSetup.priya).map((x) => x.kind).toSet();
      for (final l in lines) {
        expect(made, contains(l.source), reason: '${l.title} comes from something on screen');
      }
      expect(enThings(EnSetup.priya).map((x) => '${x.value} ${x.label}'), [
        '7:00 am Your day',
        'B+ Medical ID',
        '3 strips Snapped',
        'Mumma Call first',
        'Blood test You said',
        '11 Papers home',
      ]);
    });

    test('EN-02 little entered: fewer objects and no filler line', () {
      expect(enThings(EnSetup.little).map((x) => x.kind), [EnKind.day, EnKind.id]);
      expect(enBrief(EnSetup.little), isEmpty);
      const bare = EnSetup(blood: null, callFirst: null, strips: 0, refill: null, saidTest: null, papers: 0);
      expect(enThings(bare).map((x) => x.kind), [EnKind.day]);
      expect(enBrief(bare), isEmpty);
    });

    test('a refill shows only when a strip is running low by the doctor’s plan', () {
      expect(enBrief(const EnSetup(refillDays: 7)).map((l) => l.source), contains(EnKind.strips));
      expect(enBrief(const EnSetup(refillDays: 12)).map((l) => l.source), isNot(contains(EnKind.strips)));
      expect(enBrief(const EnSetup(strips: 0)).map((l) => l.source), isNot(contains(EnKind.strips)));
    });

    test('EN-06 a teen: their parent’s okay first, no fam and no medicine line', () {
      const teen = EnSetup(name: 'Rohan', teen: true, okayFrom: 'Mumma');
      final lines = enBrief(teen);
      expect(lines.first.title, 'Mumma’s okay is on its way');
      expect(lines.first.from, 'Chat, medicines and posts open with a yes');
      expect(lines.map((l) => l.source), isNot(contains(EnKind.call)));
      expect(lines.map((l) => l.source), isNot(contains(EnKind.strips)));
      expect(enBrief(EnSetup.rohan).map((l) => l.title), ['Mumma’s okay is on its way']);
      expect(enThings(EnSetup.rohan).map((x) => x.kind), contains(EnKind.slip));
    });

    test('EN-07 the same for women and men', () {
      const her = EnSetup();
      const him = EnSetup(name: 'Arjun', gender: 'man');
      expect(enBrief(him), enBrief(her));
      expect(enThings(him).map((x) => x.value), enThings(her).map((x) => x.value));
    });

    test('EN-01 after bedtime the brief is for tomorrow; a night shift’s night falls in the day', () {
      expect(enTonight(EnSetup.priya), isFalse);
      expect(enTonight(EnSetup.late), isTrue);
      const nights = DaySky(wake: 960, lunch: 30, sleep: 480);
      expect(enTonight(const EnSetup(day: nights, now: 600)), isTrue);
      expect(enTonight(const EnSetup(day: nights, now: 1100)), isFalse);
    });

    test('at most three lines and six objects; nothing in the brief names a condition or a dose', () {
      final all = [EnSetup.priya, EnSetup.late, EnSetup.little, EnSetup.rohan];
      for (final s in all) {
        expect(enBrief(s).length, lessThanOrEqualTo(3));
        expect(enThings(s).length, lessThanOrEqualTo(6));
        for (final l in enBrief(s)) {
          expect('${l.title} ${l.from}', isNot(matches(RegExp(r'\b(mg|tablet|dose|diagnos\w*|infection)\b'))));
        }
      }
    });

    test('the timeline: everything gathers, is read, written, then lands, in that order', () {
      const tl = EnTimeline(6, 3);
      expect(tl.landed(5), lessThan(tl.readStart));
      expect(tl.arrived(5), tl.readEnd);
      expect(tl.readEnd, lessThan(tl.brief));
      expect(tl.written, lessThan(tl.handoff));
      expect(tl.landedOnOrb, lessThan(tl.letGo));
      expect(tl.end, lessThan(10.5), reason: 'about ten seconds when nothing has to wait');
    });

    test('EN-05 the reading waits for the work: an object follows in once its own is done, the brief once all is', () {
      const going = EnTimeline(6, 3, settled: [0, 0, 0, 0, 0, double.infinity], ready: double.infinity);
      expect(going.arrived(4), going.readAt(4) + .72, reason: 'work done early never holds the reading');
      expect(going.arrived(5), double.infinity);
      expect(going.brief, double.infinity);
      const later = EnTimeline(6, 3, settled: [0, 0, 0, 0, 0, 9], ready: 11);
      expect(later.follow(5), 9);
      expect(later.readEnd, closeTo(9.42, 1e-9));
      expect(later.brief, closeTo(11.2, 1e-9));
      expect(later.handoff, greaterThan(later.written));
    });

    test('the work: one piece per object, then the app’s own; offline, what needs the network waits', () {
      final steps = enSampleSteps(EnSetup.priya);
      for (final x in enThings(EnSetup.priya)) {
        expect(steps.where((s) => s.thing == x.kind), hasLength(1), reason: '${x.kind}');
      }
      expect(steps.where((s) => s.thing == null).map((s) => s.label), [
        'Getting Today ready',
        'Keeping help near you for offline',
        'Making SOS work without internet',
      ]);
      expect(steps.every((s) => s.sample < EnTimeline.backstop), isTrue);
      expect(steps.where((s) => s.sampleLater), isEmpty);
      expect(enSampleSteps(EnSetup.priya, offline: true).where((s) => s.sampleLater).map((s) => s.label), [
        'Bringing your 11 papers onto this phone',
        'Getting Today ready',
        'Keeping help near you for offline',
      ]);
      final teen = enSampleSteps(EnSetup.rohan).map((s) => s.label);
      expect(teen, contains('Watching for Mumma’s okay'));
      expect(teen, isNot(contains('Saving your medicines on this phone')));
    });
  });

  group('the screen', () {
    testWidgets('EN-04 reduced motion: the same work, still; Open Today once the app is ready', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_state(tester).still, isTrue);
      expect(_state(tester).ready, isFalse);
      expect(find.text('All set, Priya.'), findsOneWidget);
      expect(find.text('Setting your reminders to your day'), findsOneWidget, reason: 'says what it is doing');
      expect(find.text('Getting your app ready: 0 of 9'), findsOneWidget);
      expect(_open(tester), isNull, reason: 'Today waits until everything is on the phone');
      expect(find.text('Your brief is ready'), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Bringing your 11 papers onto this phone'), findsOneWidget);
      expect(find.text('Getting your app ready: 6 of 9'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(_state(tester).ready, isTrue);
      expect(_open(tester), isNotNull);
      expect(find.text('Your brief is ready'), findsOneWidget);
      expect(find.text('Three useful things, from what you told us.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Add Mumma to your fam. From who to call')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Set a refill for Amoxicillin 500')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Book the blood test you mentioned')), findsOneWidget);
      expect(find.text('Only you see this.'), findsOneWidget);
      expect(find.text('Open Today'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('EN-04 a screen reader gets the still brief too', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(), reduced: false, reader: true));
      await tester.pump();
      expect(_state(tester).still, isTrue);
      expect(_open(tester), isNull);
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
      expect(_open(tester), isNotNull);
      expect(find.text('Your brief is ready'), findsOneWidget);
    });

    testWidgets('the way in: gathered, read, written, then the a lands on the Ask orb and Today stays', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(), reduced: false));

      await _to(tester, (tl) => tl.gathered + .5);
      expect(_shows(tester, 'All set, Priya.'), isTrue);
      expect(_shows(tester, 'Everything you gave us, in one place.'), isTrue);
      for (final v in ['7:00 am', 'B+', '3 strips', 'Mumma', 'Blood test', '11']) {
        expect(find.text(v), findsOneWidget, reason: v);
      }

      await _to(tester, (tl) => tl.readAt(2) + .1);
      expect(_shows(tester, 'Reading what you gave us: 3 of 6'), isTrue);
      expect(_shows(tester, 'Everything you gave us, in one place.'), isFalse);

      // The papers take longest to come onto the phone: they wait at the end of their thread, and it says so.
      await _to(tester, (tl) => tl.drawn(5) + .7);
      expect(_shows(tester, 'Bringing your 11 papers onto this phone'), isTrue);
      expect(find.text('11'), findsOneWidget);

      await _to(tester, (tl) => tl.written + .5);
      expect(_state(tester).ready, isTrue);
      expect(find.text('Your brief is ready'), findsOneWidget);
      expect(find.text('Add Mumma to your fam'), findsOneWidget);
      expect(find.text('B+'), findsNothing, reason: 'every object has been read into the a');

      await _to(tester, (tl) => tl.letGo - .03);
      final a = tester.getCenter(find.byKey(enDisc));
      final orb = tester.getCenter(find.byType(AskOrb));
      expect((a - orb).distance, lessThan(3), reason: 'the a sits exactly on the orb before it lets go');

      await _to(tester, (tl) => tl.end + 1);
      expect(_state(tester).done, isTrue);
      expect(find.byKey(enDisc), findsNothing);
      expect(find.byType(TodayHome), findsOneWidget);
      expect(find.text('Welcome, Priya'), findsOneWidget);
      expect(find.text('Add Mumma to your fam'), findsOneWidget, reason: 'the brief is now Today’s float stack');
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('EN-05 no skip: a tap changes nothing, the way in moves at the pace of the work', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(), reduced: false));
      await _to(tester, (_) => 1.2);
      expect(find.text('Skip'), findsNothing);
      await tester.tapAt(const Offset(195, 420));
      await tester.pump(const Duration(milliseconds: 50));
      expect(_state(tester).t, lessThan(1.4));
      expect(find.byType(TodayHome), findsNothing);
      await _to(tester, (tl) => tl.end + 1);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('EN-05 an object waits on its thread until its own work is done, saying what it’s doing', (
      tester,
    ) async {
      setPhone(tester, const Size(390, 844));
      final papers = Completer<void>();
      await tester.pumpWidget(
        _page(
          EnteringApp(steps: _with('Bringing your 11 papers onto this phone', () => papers.future)),
          reduced: false,
        ),
      );
      await _to(tester, (tl) => tl.drawn(5) + 3);
      expect(_shows(tester, 'Bringing your 11 papers onto this phone'), isTrue);
      expect(find.text('11'), findsOneWidget, reason: 'the papers wait at the end of their thread');
      expect(find.text('B+'), findsNothing, reason: 'the rest are read in');
      expect(find.text('Your brief is ready'), findsNothing);

      papers.complete();
      await tester.pump();
      await _to(tester, (tl) => tl.written + .5);
      expect(find.text('Your brief is ready'), findsOneWidget);
      expect(find.text('11'), findsNothing);
      await _to(tester, (tl) => tl.end + 1);
      expect(find.byType(TodayHome), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('EN-05 the brief waits until the app’s own work is done', (tester) async {
      setPhone(tester, const Size(390, 844));
      final today = Completer<void>();
      await tester.pumpWidget(
        _page(EnteringApp(steps: _with('Getting Today ready', () => today.future)), reduced: false),
      );
      await _to(tester, (_) => 9);
      expect(find.text('11'), findsNothing, reason: 'every object is read');
      expect(_shows(tester, 'Getting Today ready'), isTrue);
      expect(find.text('Your brief is ready'), findsNothing);
      expect(find.byType(TodayHome), findsNothing);

      today.complete();
      await tester.pump();
      await _to(tester, (tl) => tl.written + .5);
      expect(find.text('Your brief is ready'), findsOneWidget);
      await _to(tester, (tl) => tl.end + 1);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('EN-08 work that can’t finish is kept for later and said so, never an error', (tester) async {
      setPhone(tester, const Size(390, 844));
      final never = Completer<void>();
      final steps = [
        for (final s in _with('Bringing your 11 papers onto this phone', () => never.future))
          s.label == 'Keeping help near you for offline'
              ? EnStep(s.label, run: () => Future<void>.error(StateError('offline')))
              : s,
      ];
      await tester.pumpWidget(_page(EnteringApp(steps: steps), reduced: false));
      await _to(tester, (_) => 12);
      expect(find.text('Your brief is ready'), findsNothing, reason: 'still trying the papers');
      await _to(tester, (tl) => tl.written + .5);
      expect(_state(tester).t, greaterThan(EnTimeline.backstop));
      expect(_state(tester).work.where((w) => w == EnState.later), hasLength(2));
      expect(find.text('Your brief is ready'), findsOneWidget);
      expect(find.textContaining('2 things are still coming in. They finish on their own.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _to(tester, (tl) => tl.end + 1);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('EN-03 offline: the brief is built on the phone; what needs the network waits', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(EnteringApp(steps: enSampleSteps(EnSetup.priya, offline: true)), online: false));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(_open(tester), isNotNull);
      expect(find.text('Your brief is ready'), findsOneWidget);
      expect(find.text('Add Mumma to your fam'), findsOneWidget);
      expect(find.textContaining('3 things are still coming in. They finish on their own.'), findsOneWidget);
    });

    testWidgets('EN-01 after bedtime: the brief for tomorrow, nothing rings tonight', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(setup: EnSetup.late, at: EnAt.brief)));
      await tester.pump();
      expect(find.text('Your brief for tomorrow'), findsOneWidget);
      expect(find.text('Nothing rings tonight. Quiet till 7:00 am.'), findsOneWidget);
    });

    testWidgets('EN-02 nothing needs them: all set, no card', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(setup: EnSetup.little, at: EnAt.brief)));
      await tester.pump();
      expect(find.text('All set, Priya.'), findsOneWidget);
      expect(find.text('Nothing needs you yet.'), findsOneWidget);
      expect(find.text('Only you see this.'), findsNothing);
    });

    testWidgets('EN-06 a teen: their parent’s okay, and nothing about fam or refills', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const EnteringApp(setup: EnSetup.rohan, at: EnAt.brief)));
      await tester.pump();
      expect(find.text('One useful thing, from what you told us.'), findsOneWidget);
      expect(find.text('Mumma’s okay is on its way'), findsOneWidget);
      expect(find.textContaining('fam'), findsNothing);
      expect(find.textContaining('refill'), findsNothing);
    });

    testWidgets('all of you, in one place: the constellation holds still for a screenshot', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const EnteringApp(at: EnAt.orbit), reduced: false, text: 2));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('All set, Priya.'), findsOneWidget);
      expect(find.text('Mumma'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
