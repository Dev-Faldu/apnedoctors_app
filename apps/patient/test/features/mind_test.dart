// ApneDoctors Mind and his space (wave F, part 2; docs/product/specs/mind-and-his-space.md: MN, HM): the check-in, the week,
// one slow minute, the journal that stays on the phone and its crisis screen (the same patterns as the server's), talk
// to someone, his day, his quit plan, the tiles on Today, and where the data goes.
import 'dart:io';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/mind/mind.dart';
import 'package:apnedoctors/features/mind/mind_screens.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_home.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/shared/safety_screen.dart';

import '../support/fonts.dart';
import '../support/her_driver.dart' show herDay;
import '../support/mind_driver.dart';
import '../support/today_driver.dart';

void main() {
  setUpAll(loadAppFonts);

  // ---- the crisis screen on the phone ---------------------------------------------------------------------------
  group('MN-05 the phone screens the journal with the server’s own patterns', () {
    test('every list, every pattern, in the same order as supabase/functions/_shared/safety.ts', () {
      final ts = File('../../supabase/functions/_shared/safety.ts').readAsStringSync();
      for (final name in screenPatterns.keys) {
        final block = RegExp('const $name = \\[(.*?)\\n\\];', dotAll: true).firstMatch(ts)!.group(1)!;
        final server = [
          for (final line in block.trim().split('\n'))
            line
                .trim()
                .replaceFirst(RegExp(r',$'), '')
                .replaceFirst(RegExp(r'^/'), '')
                .replaceFirst(RegExp(r'/i$'), ''),
        ];
        expect(screenPatterns[name], server, reason: name);
      }
    });
    test('the same answers as the server’s tests', () {
      expect(screenText('i want to die')?.kind, ScreenKind.crisis);
      expect(screenText('i want to die')?.calls, ['14416', '112']);
      expect(screenText('marna chahti hu')?.kind, ScreenKind.crisis);
      expect(screenText('my friend wants to die')?.kind, ScreenKind.helper);
      expect(screenText('my uncle touches me')?.kind, ScreenKind.abuse);
      expect(screenText('chest pain since morning')?.kind, ScreenKind.emergency);
      expect(screenText('someone is threatening to leak my pics')?.kind, ScreenKind.cyber);
      expect(screenText('i feel so empty')?.kind, ScreenKind.low);
      expect(screenText('long day at work, tired but okay'), isNull);
    });
    test('AI-19 curly apostrophes and quotes from phone keyboards are screened like plain ones', () {
      expect(plainQuotes('I don’t want to live anymore'), "I don't want to live anymore");
      expect(screenText('I don’t want to live anymore')?.kind, ScreenKind.crisis);
      expect(screenText('“I can’t do this anymore. I want to end it.”')?.kind, ScreenKind.crisis);
      expect(screenText('I want to end it all')?.kind, ScreenKind.crisis);
      expect(screenText('I’m going to end it tonight')?.kind, ScreenKind.crisis);
      expect(screenText('I want to end it with him, he lies all the time'), isNull);
    });
  });

  // ---- MN · ApneDoctors Mind ---------------------------------------------------------------------------------------------
  testWidgets('MN-01 one tap saves how she is; low brings a slow minute and someone to talk to; then what it’s about', (
    tester,
  ) async {
    final r = await pumpMindScreen(tester, (w) => mindScreen(MindPart.home, w));
    await mindTap(tester, find.bySemanticsLabel('Low'));
    expect(r.mind.calls, contains('checkin low '));
    expect(find.text(MindCopy.reply[Mood.low]!), findsOneWidget);
    await mindTap(tester, find.text(MindCopy.breatheTile).first);
    expect(r.went, ['mind breathe']);
    await mindTap(tester, find.text('Work'));
    expect(r.mind.calls, contains('checkin low work'));
  });

  testWidgets('MN-01 really low: Tele-MANAS one tap; a teen also sees Childline', (tester) async {
    final r = await pumpMindScreen(tester, (w) => mindScreen(MindPart.home, w), teen: true);
    await mindTap(tester, find.bySemanticsLabel('Really low'));
    expect(find.text(MindCopy.reply[Mood.reallyLow]!), findsOneWidget);
    await mindTap(tester, find.text(MindCopy.teleManas).first);
    expect(r.opened.single.toString(), 'tel:14416');
    await mindTap(tester, find.text(MindCopy.childline));
    expect(r.opened.last.toString(), 'tel:1098');
  });

  testWidgets('MN-02 MN-03 her week from her own taps; three heavy days bring talking close, never a score', (
    tester,
  ) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.home, w),
      mind: FakeMindService(
        checkins: {
          for (final (d, m) in [(1, Mood.low), (2, Mood.reallyLow), (4, Mood.low), (5, Mood.good)])
            ago(d): MindCheckin(day: ago(d), mood: m),
        },
      ),
    );
    expect(find.text(MindCopy.heavyWeek(3)), findsOneWidget);
    expect(
      find.bySemanticsLabel('Your week: no check-in, good, low, no check-in, really low, low, no check-in'),
      findsOneWidget,
    );
  });

  testWidgets('MN-07 forget her check-ins after a yes', (tester) async {
    final r = await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.home, w),
      mind: FakeMindService(
        checkins: {ago(1): MindCheckin(day: ago(1), mood: Mood.okay)},
      ),
    );
    await mindTap(tester, find.text(MindCopy.forget));
    expect(find.text(MindCopy.forgetWhy), findsOneWidget);
    await mindTap(tester, find.text(MindCopy.forgetYes));
    expect(r.mind.calls, contains('forget'));
    expect(find.text(MindCopy.forgotten), findsOneWidget);
  });

  test('MN-04 one slow minute: in for 4, hold for 2, out for 6', () {
    expect(
      [
        for (final t in [0.0, 3.9, 4.0, 5.9, 6.0, 11.9, 12.0]) breathAt(t).phase,
      ],
      [0, 0, 1, 1, 2, 2, 0],
    );
    expect(breathAt(0).scale, closeTo(.55, .001));
    expect(breathAt(5).scale, 1);
  });

  testWidgets('MN-04 nothing to log: I’m done just says so', (tester) async {
    final r = await pumpMindScreen(tester, (w) => mindScreen(MindPart.breathe, w));
    await mindTap(tester, find.text(MindCopy.done));
    expect(find.text(MindCopy.breatheDone), findsOneWidget);
    expect(r.mind.calls, isEmpty);
  });

  testWidgets('MN-05 the journal keeps her words on this phone; crisis words get real help right there', (
    tester,
  ) async {
    final r = await pumpMindScreen(tester, (w) => mindScreen(MindPart.journal, w));
    expect(find.text(MindCopy.journalEmpty), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Exams next week. Scared but okay.');
    await tester.pump();
    await mindTap(tester, find.text(MindCopy.journalSave));
    expect(r.journal.entries.single.text, 'Exams next week. Scared but okay.');
    expect(find.text(MindCopy.journalKept), findsOneWidget);
    expect(r.mind.calls, isEmpty, reason: 'nothing goes to the server');
    await tester.enterText(find.byType(EditableText), 'some nights i want to die');
    await tester.pump();
    await mindTap(tester, find.text(MindCopy.journalSave));
    expect(find.text(screenReplies[ScreenKind.crisis]!.$1), findsOneWidget);
    await mindTap(tester, find.text('Call 14416'));
    expect(r.opened.single.toString(), 'tel:14416');
    expect(r.journal.entries.length, 2);
  });

  testWidgets('MN-05 delete one, or clear it all after a yes', (tester) async {
    final r = await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.journal, w),
      journal: MemoryJournalStore([
        JournalEntry(at: DateTime.utc(2026, 11, 29, 4), text: 'One'),
        JournalEntry(at: DateTime.utc(2026, 11, 27, 4), text: 'Two'),
      ]),
    );
    expect(find.text('Today, 9:30 am'), findsOneWidget);
    expect(find.text('2 days ago'), findsOneWidget);
    await mindTap(tester, find.text(MindCopy.journalDelete).first);
    expect([for (final e in r.journal.entries) e.text], ['Two']);
    await mindTap(tester, find.text(MindCopy.journalClear));
    await mindTap(tester, find.text(MindCopy.journalClearYes));
    expect(r.journal.entries, isEmpty);
  });

  testWidgets('MN-06 talk to someone: Tele-MANAS, Childline for a teen, 112, and a psychologist near you', (
    tester,
  ) async {
    final r = await pumpMindScreen(tester, (w) => mindScreen(MindPart.talk, w), teen: true);
    await mindTap(tester, find.text('Call 14416'));
    expect(r.opened.single.toString(), 'tel:14416');
    await mindTap(tester, find.text(MindCopy.childline));
    await mindTap(tester, find.text(MindCopy.emergency));
    expect([for (final u in r.opened) u.path], ['14416', '1098', '112']);
    await mindTap(tester, find.text(MindCopy.see));
    expect(r.went, ['find mind']);
  });

  test('MN-05 signing out clears the journal from this phone', () async {
    final j = MemoryJournalStore([JournalEntry(at: DateTime.utc(2026), text: 'Mine')]);
    await clearPhone(MemoryLaunchStore(), j);
    expect(j.entries, isEmpty);
  });

  test('MN-08 Download it all carries the check-ins, his days and her space in depth; the journal never', () {
    final doc = exportDocument(now: DateTime.utc(2026, 12, 1), mind: {'checkins': []}, spaceHome: {'days': []});
    expect(doc.keys, containsAll(['mind_check_ins', 'your_space_days']));
    expect((doc['not_in_this_file']! as List).join(' '), contains('journal'));
  });

  // ---- Today ------------------------------------------------------------------------------------------------------
  testWidgets('MN-00 HM-00 his Today (older): his space and the mind tile', (tester) async {
    final r = await pumpToday(tester, kind: SpaceKind.his, spaces: true);
    await tester.ensureVisible(find.bySemanticsLabel('his space. ${SpaceHomeCopy.tileLine}'));
    await tester.tap(find.bySemanticsLabel('his space. ${SpaceHomeCopy.tileLine}'));
    await tester.ensureVisible(find.bySemanticsLabel('${MindCopy.tileTitle}. ${MindCopy.tileLine}'));
    await tester.tap(find.bySemanticsLabel('${MindCopy.tileTitle}. ${MindCopy.tileLine}'));
    expect(r.went, ['space', 'mind']);
  });

  // ---- HM · his space ---------------------------------------------------------------------------------------------
  testWidgets('HM-01 his day in three taps; a rough night opens a door to his mind', (tester) async {
    final r = await pumpMindScreen(tester, spaceHomeScreen);
    expect(find.text('HIS SPACE'), findsOneWidget);
    await mindTap(tester, find.bySemanticsLabel('Sleep: Rough night'));
    expect(r.space.calls, contains('day rough null null'));
    expect(find.text(SpaceHomeCopy.headFull), findsOneWidget);
    await mindTap(tester, find.bySemanticsLabel('Moved: Walked'));
    expect(r.space.calls, contains('day rough null walked'));
    expect(find.bySemanticsLabel(RegExp(r'^Moved this week: .*walked$')), findsOneWidget);
    await mindTap(tester, find.text(SpaceHomeCopy.slowMinute));
    expect(r.went, ['mind breathe']);
  });

  testWidgets('HM-02 your space puts your topics first: women’s health doctors; the mind part is hidden for launch', (
    tester,
  ) async {
    final r = await pumpMindScreen(
      tester,
      spaceHomeScreen,
      space: FakeSpaceHomeService(kind: SpaceKind.your, topics: {SpaceTopic.mind, SpaceTopic.periods}),
    );
    expect(find.text('YOUR SPACE'), findsOneWidget);
    expect(find.text(SpaceHomeCopy.mindTile), findsNothing);
    final women = tester.getTopLeft(find.text(SpaceHomeCopy.womenTile)).dy;
    final quit = tester.getTopLeft(find.text(SpaceHomeCopy.quitTile)).dy;
    expect(women < quit, isTrue);
    await mindTap(tester, find.text(SpaceHomeCopy.womenTile));
    expect(r.went, ['find women']);
  });

  testWidgets('HM-04 a quit plan: what he uses and his quit day; the national quit line one tap', (tester) async {
    final r = await pumpMindScreen(tester, quitScreen);
    expect(find.text(SpaceHomeCopy.quitWhy), findsOneWidget);
    await mindTap(tester, find.text('Bidi'));
    await mindTap(tester, find.text('+').last); // a week on: still within 30 days
    await mindTap(tester, find.text(SpaceHomeCopy.quitSave));
    expect(r.space.calls, contains('quit bidi 2026-12-06'));
    expect(find.text(SpaceHomeCopy.untilLine(7)), findsOneWidget);
    await mindTap(tester, find.text(SpaceHomeCopy.quitLine));
    expect(r.opened.single.toString(), 'tel:18001122356');
  });

  testWidgets('HM-05 had one? his quit day starts again today, nothing counted against him', (tester) async {
    final r = await pumpMindScreen(
      tester,
      quitScreen,
      space: FakeSpaceHomeService(
        quit: QuitPlan(uses: {QuitUse.cigarettes}, quitOn: ago(12)),
      ),
    );
    expect(find.text(SpaceHomeCopy.daysSince(12)), findsOneWidget);
    await mindTap(tester, find.text(SpaceHomeCopy.hadOne));
    expect(find.text(SpaceHomeCopy.hadOneWhy), findsOneWidget);
    await mindTap(tester, find.text(SpaceHomeCopy.hadOneYes));
    expect(r.space.calls, contains('again'));
    expect(find.text(SpaceHomeCopy.startedAgain), findsOneWidget);
    expect(find.text(SpaceHomeCopy.sinceLine(0)), findsOneWidget);
  });

  test('HM-05 days since or until his quit day', () {
    final p = QuitPlan(uses: {QuitUse.vape}, quitOn: herDay);
    expect(quitStatus(p, herDay), (since: 0, until: null));
    expect(quitStatus(p, herDay.add(const Duration(days: 3))), (since: 3, until: null));
    expect(quitStatus(p, herDay.subtract(const Duration(days: 2))), (since: null, until: 2));
  });

  testWidgets('HM-07 clear his space after a yes', (tester) async {
    final r = await pumpMindScreen(tester, spaceHomeScreen);
    await mindTap(tester, find.text(SpaceHomeCopy.clear));
    await mindTap(tester, find.text(SpaceHomeCopy.clearYes));
    expect(r.space.calls, contains('clear'));
    expect(find.text(SpaceHomeCopy.cleared), findsOneWidget);
  });

  testWidgets('MN-09 HM-09 can’t load: says so, Try again; a save that fails says what to do', (tester) async {
    final m = FakeMindService(loads: false);
    await pumpMindScreen(tester, (w) => mindScreen(MindPart.home, w), mind: m);
    expect(find.text(MindCopy.couldNotLoad), findsOneWidget);
    m
      ..loads = true
      ..refuse = 'failed';
    await mindTap(tester, find.text(MindCopy.tryAgain));
    await mindTap(tester, find.bySemanticsLabel('Okay'));
    expect(find.text(MindCopy.notSaved), findsOneWidget);
  });
}
