// Pro, the day (deep 11 P5–LETTERS; look 6e), one screen at a time.
// P5, Today from board ProToday: Call in is one tap and the card follows the patient in place, each step with Undo
// (P5-01); an arrival by the desk code lands as a live row and brings their card forward without reordering (P5-02);
// paused, people already booked keep their tokens (P5-03); the brief counts what changed, the first day asks for hours
// and the end of the day says so (P5-04).
// MBRIEF, the morning brief: anyone worse first, every row from a structured event and opening its source, never a
// diagnosis (MBRIEF-01); unsigned reports still go on time, with their clocks (MBRIEF-02); nothing new is said in words
// (MBRIEF-03).
// PLIST: needs you in order, from where each came (PLIST-01); search by name or token, any case, nothing found in
// words (PLIST-02); only her own patients, a first day said so (PLIST-03).
// PPAGE: only what they share, the share in a band with Who looked (PPAGE-01); a report as printed, her note signed
// and sent as written (PPAGE-02); stopped sharing keeps only her own visits (PPAGE-03).
// PBRIEF: every line with its source, opening it, never a condition (PBRIEF-01); an allergy only from a shared card,
// not shared said as not shared (PBRIEF-02); a first visit has nothing before, answers are theirs (PBRIEF-03).
// ROOM: three tabs on a phone, three columns on a tablet (ROOM-01); signing waits for every line checked (ROOM-02).
// SCRIBE-P: only with their yes (SCRIBE-01); her words and theirs, muted until kept (SCRIBE-02); a medicine said aloud is
// an unchecked pad line (SCRIBE-03).
// SIGN: every part hers to change, marked (SIGN-01); eSign switches on soon, the seal signs (SIGN-02); signed: who,
// council, time, sent, audio deleted (SIGN-03).
// PVIDEO: who this is confirmed first (PVIDEO-01); captions and scribe with their yes (PVIDEO-02); the prohibited list
// greyed, never signed by video (PVIDEO-03).
// INBOX: red flags first, no draft (INBOX-01); drafts in her voice, sent only by her, with Undo (INBOX-02); nothing
// waiting in words (INBOX-03).
// WATCH: worse first with actions (WATCH-01); answers as given, asked once (WATCH-02); nobody worse in words
// (WATCH-03). CALL-01: Call says calls switch on soon, never a dead button.
// LETTERS: every line with its source on her letterhead (LETTERS-01); every judgement blank, signing waits for each
// (LETTERS-02); discharge summaries said soon, nothing waiting in words (LETTERS-03).
// SCHED: likely to miss is a word with its why, never a number (SCHED-01); a free slot is offered to the waitlist or
// kept for walk-ins, never double-booked (SCHED-02); hours by day never move anyone booked (SCHED-03).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/kit.dart' show CapsuleButton, PorcelainSheet, PzChip;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/pro_harness.dart';

/// Only what's on the sheet, not the page drawn behind it.
Finder _onSheet(String text) => find.descendant(of: find.byType(PorcelainSheet), matching: find.text(text));

Future<void> _tapSheet(WidgetTester tester, String text) async {
  final f = _onSheet(text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// The text field on the open sheet.
Finder _sheetField() => find.descendant(of: find.byType(PorcelainSheet), matching: find.byType(EditableText));

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('P5: the board as drawn: the clinic, the day’s line, the next patient with the brief inside, Needs you', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday()));
    await tester.pumpAndSettle();
    for (final words in [
      ProTodayWords.open,
      'Mehta Clinic',
      ProTodayWords.greeting(ProDayKind.ordinary),
      '14 patients today. 3 are waiting.',
      'Priya Sharma, 22',
      '10:40, token 14',
      '1 of 14',
      'Follow-up from 18 Nov',
      ProTodayWords.openBrief,
      ProTodayWords.callIn,
      ProTodayWords.needsYou,
      '5 replies drafted',
      '2 reports to sign',
    ]) {
      expect(find.text(words), findsOneWidget, reason: words);
    }
    expect(find.textContaining('Brief ready.', findRichText: true), findsOneWidget);
    for (final tab in ['Today', 'Patients', 'Inbox', 'Studio']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    await _tap(tester, ProTodayWords.openBrief);
    expect(find.text('opened PBRIEF'), findsOneWidget);
  });

  testWidgets('P5-01: Call in, here, in the room, seen; Undo brings them back; didn’t come moves on', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday()));
    await tester.pumpAndSettle();

    await _tap(tester, ProTodayWords.callIn);
    expect(find.text(ProTodayWords.called), findsOneWidget);
    expect(find.textContaining('Priya’s phone shows it’s their turn', findRichText: true), findsOneWidget);
    await _tap(tester, ProTodayWords.here('Priya'));
    expect(find.text(ProTodayWords.room), findsOneWidget);
    expect(find.text(ProTodayWords.write), findsOneWidget);
    await _tap(tester, ProTodayWords.seen);
    expect(find.text(ProTodayWords.seenAt('Priya Sharma')), findsOneWidget);
    expect(find.text('14 patients today. 1 seen, 2 waiting.'), findsOneWidget);
    expect(find.text('Ananya Iyer, 34'), findsOneWidget);
    expect(find.text('2 of 14'), findsOneWidget);

    await _tap(tester, 'Undo');
    expect(find.text('Priya Sharma, 22'), findsOneWidget);
    expect(find.text(ProTodayWords.room), findsOneWidget, reason: 'back in the room, where she was');
    expect(find.text('14 patients today. 3 are waiting.'), findsOneWidget);

    await _tap(tester, ProTodayWords.write);
    expect(find.text('opened P12'), findsOneWidget);
  });

  testWidgets('P5-01: didn’t come is kept with Undo; someone not here yet has no Call in', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday(stage: ProTurn.called)));
    await tester.pumpAndSettle();
    await _tap(tester, ProTodayWords.didntCome);
    expect(find.text(ProTodayWords.missed('Priya Sharma')), findsOneWidget);
    expect(find.text('Ananya Iyer, 34'), findsOneWidget);

    // swipe to the last card: Rakesh hasn't checked in, so there's nothing to call
    for (final front in ['Ananya Iyer, 34', 'Meera Joshi, 29']) {
      await tester.fling(find.text(front), const Offset(-300, 0), 800);
      await tester.pumpAndSettle();
    }
    expect(find.text('Rakesh Patel, 58'), findsOneWidget);
    expect(find.text(ProTodayWords.notHere), findsOneWidget);
    expect(find.text(ProTodayWords.callIn), findsNothing);
  });

  testWidgets('P5-02: an arrival by the desk code is a live row; tapping it brings their card forward', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday()));
    await tester.pumpAndSettle();
    expect(find.text(ProTodayWords.arrived('Ananya Iyer')), findsOneWidget);
    expect(find.text(ProTodayWords.byDesk('10:38')), findsOneWidget);
    await _tap(tester, ProTodayWords.arrived('Ananya Iyer'));
    await tester.ensureVisible(find.text('Ananya Iyer, 34'));
    expect(find.text('Ananya Iyer, 34'), findsOneWidget);
    expect(find.text('2 of 14'), findsOneWidget, reason: 'her place in the day stays as it was');
  });

  testWidgets('P5-03: pausing new bookings keeps everyone already booked', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday()));
    await tester.pumpAndSettle();
    await _tap(tester, ProTodayWords.pause);
    expect(find.text(ProTodayWords.paused), findsOneWidget);
    expect(find.text(ProTodayWords.pausedLine), findsOneWidget);
    expect(find.text('Priya Sharma, 22'), findsOneWidget);
    await _tap(tester, ProTodayWords.pause);
    expect(find.text(ProTodayWords.open), findsOneWidget);

    await _tap(tester, ProTodayWords.deskCode);
    expect(find.text('MEHT · 4X'), findsOneWidget);
    expect(find.text(ProTodayWords.printSoon), findsOneWidget, reason: 'never a print button that does nothing');
  });

  testWidgets('P5-04: the first day asks for hours; the end of the day says so; the brief only counts', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProToday(day: ProDayKind.first)));
    await tester.pumpAndSettle();
    expect(find.text(ProTodayWords.firstLine), findsOneWidget);
    expect(find.text(ProTodayWords.needsYou), findsNothing);
    await _tap(tester, ProTodayWords.firstGo);
    expect(find.text('opened SCHED-hours'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProToday(day: ProDayKind.done)));
    await tester.pumpAndSettle();
    expect(find.text(ProTodayWords.greeting(ProDayKind.done)), findsOneWidget);
    expect(find.text(ProTodayWords.doneTitle), findsOneWidget);
    expect(find.text(ProTodayWords.closed), findsOneWidget);

    for (final p in ProDaySample.queue) {
      expect(
        p.brief,
        contains(RegExp(r'since last visit|own words')),
        reason: 'a count of what changed, never a verdict',
      );
    }
  });

  testWidgets('P5: the bar goes to Patients, Inbox, Studio and the assistant', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProToday()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Patients'));
    await tester.pumpAndSettle();
    expect(find.text('opened PLIST'), findsOneWidget);
  });

  testWidgets('MBRIEF-01: anyone worse comes first; each row opens where it came from', (tester) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProMorningBrief()));
    await tester.pumpAndSettle();
    final worse = tester.getTopLeft(find.text(BriefWords.worse)).dy;
    final reports = tester.getTopLeft(find.text(BriefWords.reports)).dy;
    final today = tester.getTopLeft(find.text(BriefWords.today)).dy;
    expect(worse < reports && reports < today, isTrue, reason: 'worse, then reports, then everyone');
    expect(find.text(BriefWords.worsePill), findsOneWidget);
    for (final chip in [BriefWords.newReport, BriefWords.firstVisit, BriefWords.worseCheckIn, BriefWords.newMedicine]) {
      expect(find.text(chip), findsWidgets, reason: chip);
    }
    expect(find.text(BriefWords.source), findsOneWidget);
    await tester.tap(find.text('Ananya Iyer, 34'));
    await tester.pumpAndSettle();
    expect(find.text('opened PBRIEF'), findsOneWidget);
  });

  testWidgets('MBRIEF-02: reports waiting carry their clocks; unsigned ones still go on time', (tester) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProMorningBrief()));
    await tester.pumpAndSettle();
    for (final r in BriefWords.waiting) {
      expect(find.text(r.clock), findsOneWidget, reason: r.clock);
      expect(r.marked, contains('the lab’s range'), reason: 'the lab’s mark, never our verdict');
    }
    expect(find.text(BriefWords.releaseRule), findsOneWidget);
    await tester.tap(find.text(BriefWords.waiting.first.clock));
    await tester.pumpAndSettle();
    expect(find.text('opened PPAGE'), findsOneWidget);
  });

  testWidgets('MBRIEF-03: nothing new is said in words; the time is one choice', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProMorningBrief(quiet: true)));
    await tester.pumpAndSettle();
    expect(find.text(BriefWords.quiet), findsOneWidget);
    expect(find.text(BriefWords.worse), findsNothing);
    await tester.tap(find.text('8:30 am'));
    await tester.pumpAndSettle();
    final picked = tester.widgetList<PzChip>(find.byType(PzChip)).where((c) => c.on).map((c) => c.label).toList();
    expect(picked, ['8:30 am']);
  });

  testWidgets('SCHED-01: likely to miss is a word with its why, never a number; ask them to confirm', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProSchedule()));
    await tester.pumpAndSettle();
    expect(find.text(SchedWords.likely), findsNWidgets(2));
    expect(find.textContaining('%'), findsNothing);
    await tester.tap(find.text(SchedWords.likely).first);
    await tester.pumpAndSettle();
    expect(find.text(SchedWords.likelyWhy), findsOneWidget);
    expect(SchedWords.likelyWhy, contains('never a number about a person'));
    await _tap(tester, SchedWords.confirm);
    expect(find.text(SchedWords.confirmed), findsOneWidget);
  });

  testWidgets('SCHED-02: a free slot goes to the waitlist (they choose) or is kept for walk-ins', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProSchedule()));
    await tester.pumpAndSettle();
    expect(find.text(SchedWords.free), findsNWidgets(2));
    await _tap(tester, SchedWords.fill);
    expect(find.text(SchedWords.fillTitle('11:20')), findsOneWidget);
    expect(find.text(SchedWords.fillRule), findsOneWidget);
    await _tap(tester, SchedWords.offer('11:20'));
    expect(find.text(SchedWords.offered(2)), findsOneWidget);
    await _tap(tester, SchedWords.walkIn);
    expect(find.text(SchedWords.walkInOn), findsOneWidget, reason: 'the evening slot, kept for walk-ins');
    expect(find.text(SchedWords.fill), findsNothing);
  });

  testWidgets('SCHED-03: hours by day; changing them never moves anyone already booked', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProHours()));
    await tester.pumpAndSettle();
    expect(find.text(SchedWords.rule), findsOneWidget);
    await _tap(tester, 'Monday');
    await _tap(tester, '${OpdDay.morning.title}: ${OpdDay.morning.times}');
    await _tap(tester, HoursWords.same);
    expect(find.text(OpdDay.morning.times), findsNWidgets(6), reason: 'Monday copied to Tuesday–Friday, and Saturday');
    expect(find.text(OpdDay.closed.title), findsOneWidget, reason: 'Sunday stays closed');
    await _tap(tester, HoursWords.save);
  });

  testWidgets('PLIST-01: needs you first, in order: worse, report, review due, message; each opens its source', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPatients()));
    await tester.pumpAndSettle();
    expect(find.text(PlistWords.line(4, 312)), findsOneWidget);
    final ys = [
      for (final k in ['Worse', 'Report', 'Review due', 'Message']) tester.getTopLeft(find.text(k)).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(
      tester.getTopLeft(find.text(PlistWords.needs)).dy,
      lessThan(tester.getTopLeft(find.text(PlistWords.everyone)).dy),
    );
    await _tap(tester, 'Rohit Malhotra, 41');
    expect(find.text('opened INBOX'), findsOneWidget);
  });

  testWidgets('PLIST-01: a worse or report row opens their page; the bar is Pro’s, on Patients', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPatients()));
    await tester.pumpAndSettle();
    await _tap(tester, 'Meera Joshi, 29');
    expect(find.text('opened PPAGE'), findsOneWidget);
  });

  testWidgets('PLIST-02: search by any part of a name, any case, or today’s token; nothing found in words', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProPatients()));
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    await tester.enterText(field, 'joSHI');
    await tester.pump();
    expect(find.text(PlistWords.found(1)), findsOneWidget);
    expect(find.text('Meera Joshi, 29'), findsOneWidget);
    expect(find.text(PlistWords.needs), findsNothing);
    await tester.enterText(field, '015');
    await tester.pump();
    expect(find.text('Ananya Iyer, 34'), findsOneWidget, reason: 'token 015 is 15');
    await tester.enterText(field, '42');
    await tester.pump();
    expect(find.text(PlistWords.none('42')), findsOneWidget);
    expect(PlistWords.none('42'), contains('No token 42'));
    await tester.enterText(field, 'Zoya');
    await tester.pump();
    expect(find.text(PlistWords.none('Zoya')), findsOneWidget);
    expect(PlistWords.none('Zoya'), isNot(contains('token Zoya')));
  });

  testWidgets('PLIST-03: a first day says so, never an empty list; only her own patients', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProPatients(first: true)));
    await tester.pumpAndSettle();
    expect(find.text(PlistWords.firstTitle), findsOneWidget);
    expect(find.text(PlistWords.only), findsOneWidget);
    expect(find.text(PlistWords.needs), findsNothing);
    await _tap(tester, PlistWords.firstGo);
    expect(find.text('opened SCHED-hours'), findsOneWidget);
  });

  testWidgets('PPAGE-01: the share is named in a band with Who looked; what they don’t share is said', (tester) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProPatientPage()));
    await tester.pumpAndSettle();
    expect(find.text(PageWords.band(PageShare.today, 'Priya')), findsOneWidget);
    expect(PageWords.band(PageShare.today, 'Priya'), contains('Who looked'));
    expect(find.text(PageWords.notShared), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    await _tap(tester, PageWords.brief);
    expect(find.text('opened PBRIEF'), findsOneWidget);
  });

  testWidgets('PPAGE-02: a report as printed with the lab’s marks; her note is signed and sent as written', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProPatientPage()));
    await tester.pumpAndSettle();
    expect(find.text('Lab marked L'), findsNWidgets(2));
    expect(find.text('Lab’s range 12.0–15.5'), findsOneWidget);
    expect(find.textContaining('with or without your note'), findsOneWidget);
    await _tap(tester, PageWords.note);
    expect(find.text(PageWords.noteLine), findsOneWidget);
    await _tap(tester, PageWords.send);
    expect(find.text(PageWords.sent), findsOneWidget);
    expect(find.text(PageWords.note), findsNothing);
  });

  testWidgets('PPAGE-03: stopped sharing keeps only her own visits; a standing grant asks them to book', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProPatientPage(share: PageShare.ended)));
    await tester.pumpAndSettle();
    expect(find.text(PageWords.band(PageShare.ended, 'Priya')), findsOneWidget);
    expect(find.text(PageWords.ended), findsOneWidget);
    expect(find.text(PageWords.yours), findsOneWidget);
    expect(find.text(PageWords.timeline), findsNothing);
    expect(find.text('Penicillin'), findsNothing);
    expect(find.text(PageWords.brief), findsNothing);
    await tester.pumpWidget(proPage(const ProPatientPage(share: PageShare.standing)));
    await tester.pumpAndSettle();
    expect(find.text('146/90'), findsOneWidget);
    await _tap(tester, PageWords.askBook);
    expect(find.text(PageWords.asked), findsOneWidget);
  });

  testWidgets('PBRIEF-01: every line carries its source and opens it; Call in calls them in', (tester) async {
    setPhone(tester, const Size(390, 1600));
    await tester.pumpWidget(proPage(const ProBrief()));
    await tester.pumpAndSettle();
    for (final src in ['Her words', 'Sterling Lab', 'Her doses', 'Her check-in', 'Your pad']) {
      expect(find.text(src), findsOneWidget, reason: src);
    }
    expect(find.text(PbriefWords.rule), findsOneWidget);
    await _tap(tester, 'Your pad');
    expect(find.text('opened P25'), findsOneWidget);
  });

  testWidgets('PBRIEF-01: Call in moves the day on', (tester) async {
    setPhone(tester, const Size(390, 1600));
    await tester.pumpWidget(proPage(const ProBrief()));
    await tester.pumpAndSettle();
    await _tapSheet(tester, PbriefWords.callIn);
    expect(find.text('opened P5-called'), findsOneWidget);
  });

  testWidgets('PBRIEF-02: an allergy only from a shared card; not shared is never “no allergies”', (tester) async {
    setPhone(tester, const Size(390, 1600));
    await tester.pumpWidget(proPage(const ProBrief()));
    await tester.pumpAndSettle();
    expect(find.text(PbriefWords.allergy('Penicillin')), findsOneWidget);
    await tester.pumpWidget(proPage(const ProBrief(who: BriefWho.unshared)));
    await tester.pumpAndSettle();
    expect(find.text(PbriefWords.noCard), findsOneWidget);
    expect(_onSheet(PbriefWords.callIn), findsNothing, reason: 'not checked in yet');
    expect(find.text(PbriefWords.notHere), findsOneWidget);
  });

  testWidgets('PBRIEF-03: a first visit has nothing before today; the answers are theirs', (tester) async {
    setPhone(tester, const Size(390, 1600));
    await tester.pumpWidget(proPage(const ProBrief(who: BriefWho.first)));
    await tester.pumpAndSettle();
    expect(find.text(PbriefWords.nothingBefore), findsOneWidget);
    expect(find.text(PbriefWords.firstLines), findsOneWidget);
    expect(find.text(PbriefWords.askedLine), findsOneWidget);
    expect(find.text('5 days'), findsOneWidget);
    expect(find.text(PbriefWords.doses), findsNothing);
  });

  testWidgets('ROOM-01: three capsule tabs on a phone, all three side by side on a tablet', (tester) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProRoom()));
    await tester.pumpAndSettle();
    expect(find.text(PbriefWords.allergy('Penicillin')), findsOneWidget);
    expect(find.text(RoomWords.listening), findsNothing);
    await _tap(tester, 'Scribe');
    expect(find.text(RoomWords.listening), findsOneWidget);
    expect(find.text(PbriefWords.allergy('Penicillin')), findsNothing);
    setPhone(tester, const Size(1280, 1100));
    await tester.pumpWidget(proPage(const ProRoom()));
    await tester.pumpAndSettle();
    expect(find.text(PbriefWords.allergy('Penicillin')), findsOneWidget);
    expect(find.text(RoomWords.listening), findsOneWidget);
    expect(find.text(RoomWords.padLines), findsOneWidget);
  });

  testWidgets('ROOM-02 / SCRIBE-03: a medicine said aloud is an unchecked pad line; sign waits until it is checked', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProRoom(tab: RoomTab.pad)));
    await tester.pumpAndSettle();
    expect(find.text(RoomWords.unchecked), findsOneWidget);
    expect(find.text(RoomWords.fromScribe), findsOneWidget);
    expect(find.text(RoomWords.toCheck(1)), findsOneWidget);
    await tester.tap(find.text(RoomWords.sign));
    await tester.pumpAndSettle();
    expect(find.text('opened SIGN'), findsNothing);
    await _tap(tester, RoomWords.check);
    expect(find.text(RoomWords.toCheck(1)), findsNothing);
    await _tap(tester, RoomWords.sign);
    expect(find.text('opened SIGN'), findsOneWidget);
  });

  testWidgets('SCRIBE-02: her words and theirs apart, muted until kept; it adds nothing; pause stops it', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProRoom(tab: RoomTab.scribe)));
    await tester.pumpAndSettle();
    expect(find.text(RoomWords.priyaSaid), findsNWidgets(2));
    expect(find.text(RoomWords.youSaid), findsNWidgets(3));
    expect(find.text(RoomWords.kept), findsNWidgets(2));
    expect(RoomWords.rule, contains('never adds a diagnosis, a test or a dose'));
    await _tap(tester, RoomWords.keep);
    expect(find.text(RoomWords.kept), findsNWidgets(3));
    await _tap(tester, RoomWords.pause);
    expect(find.text(RoomWords.paused), findsOneWidget);
  });

  testWidgets('SCRIBE-01: only with their yes: waiting and a no are said, nothing drafted', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProRoom(tab: RoomTab.scribe, scribe: Scribe.waiting)));
    await tester.pumpAndSettle();
    expect(find.text(RoomWords.waiting), findsOneWidget);
    expect(find.text(RoomWords.priyaSaid), findsNothing);
    await tester.pumpWidget(proPage(const ProRoom(tab: RoomTab.scribe, scribe: Scribe.no)));
    await tester.pumpAndSettle();
    expect(find.text(RoomWords.no), findsOneWidget);
    expect(find.text(RoomWords.noLine), findsOneWidget);
  });

  testWidgets('SIGN-01: every part of the note is hers to change; a change is marked as hers', (tester) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProSign()));
    await tester.pumpAndSettle();
    expect(find.text(SignWords.edit), findsNWidgets(5));
    await _tap(tester, SignWords.edit);
    await tester.enterText(_sheetField(), 'Tired most afternoons for three weeks.');
    await _tapSheet(tester, SignWords.save);
    expect(find.text('Tired most afternoons for three weeks.'), findsOneWidget);
    expect(find.text(SignWords.changed), findsOneWidget);
  });

  testWidgets('SIGN-02 / SIGN-03: eSign says switches on soon; the seal signs once, with who, council and time', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProSign()));
    await tester.pumpAndSettle();
    await _tap(tester, SignWords.sign);
    expect(_onSheet(SignWords.esign), findsOneWidget);
    expect(_onSheet(SignWords.esignLine), findsOneWidget);
    expect(_onSheet(SignWords.sealLine), findsOneWidget);
    await _tapSheet(tester, SignWords.seal);
    expect(find.text(SignWords.by), findsOneWidget);
    expect(find.text(SignWords.council), findsOneWidget);
    expect(find.text(SignWords.sent), findsOneWidget);
    expect(find.text(SignWords.audio), findsOneWidget);
    await _tap(tester, SignWords.today);
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('PVIDEO-01: confirm who this is before anything clinical; someone else is said plainly', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProVideo()));
    await tester.pumpAndSettle();
    expect(find.text(VideoWords.confirm), findsOneWidget);
    expect(find.text('Ritu Verma'), findsOneWidget);
    expect(find.text(VideoWords.caption), findsNothing, reason: 'nothing clinical before the check');
    await _tap(tester, VideoWords.someoneElse);
    expect(find.text(VideoWords.elseLine), findsOneWidget);
    await _tap(tester, VideoWords.yes);
    expect(find.text(VideoWords.confirm), findsNothing);
    expect(find.text(VideoWords.caption), findsOneWidget);
  });

  testWidgets('PVIDEO-02: captions and the scribe say they run with the patient’s yes; the pad opens', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProVideo(confirmed: true)));
    await tester.pumpAndSettle();
    expect(find.text(VideoWords.captionsOn), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(VideoWords.pad));
    await tester.pumpAndSettle();
    expect(find.text('opened PVIDEO-pad'), findsOneWidget);
  });

  testWidgets('PVIDEO-03: the prohibited list is a grey row, never signed by video; ask them in', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProVideoPad()));
    await tester.pumpAndSettle();
    expect(_onSheet(VideoWords.notAllowed), findsOneWidget);
    expect(_onSheet(VideoWords.notAllowedLine), findsOneWidget);
    expect(_onSheet(VideoWords.rule), findsOneWidget);
    await _tapSheet(tester, VideoWords.remove);
    expect(_onSheet(VideoWords.removed), findsOneWidget);
    expect(_onSheet(VideoWords.notAllowed), findsNothing);
    await _tapSheet(tester, VideoWords.askIn);
    expect(_onSheet(VideoWords.asked), findsOneWidget);
  });

  testWidgets('INBOX-01: a red flag comes first, with Call and no draft; they were shown the emergency screen', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1800));
    await tester.pumpWidget(proPage(const ProInbox()));
    await tester.pumpAndSettle();
    expect(find.text(InboxWords.line(1, 3)), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(InboxWords.flag)).dy,
      lessThan(tester.getTopLeft(find.text(InboxWords.messages)).dy),
    );
    expect(find.text(InboxWords.flagShown), findsOneWidget);
    expect(find.text(InboxWords.drafted), findsNWidgets(3), reason: 'a draft for each message, none for the flag');
    expect(find.text(InboxWords.call), findsOneWidget);
  });

  testWidgets('INBOX-02: she edits and sends; nothing goes without her; a send has Undo', (tester) async {
    setPhone(tester, const Size(390, 1800));
    await tester.pumpWidget(proPage(const ProInbox()));
    await tester.pumpAndSettle();
    await _tap(tester, InboxWords.edit);
    await tester.enterText(_sheetField(), 'Hi Rohit, come in on Thursday at 11:10. Dr Mehta');
    await _tapSheet(tester, InboxWords.send);
    expect(find.text(InboxWords.sent('Rohit')), findsOneWidget);
    expect(find.text(InboxWords.line(1, 2)), findsOneWidget);
    await _tap(tester, 'Undo');
    expect(find.text(InboxWords.sent('Rohit')), findsNothing);
    expect(find.text('Hi Rohit, come in on Thursday at 11:10. Dr Mehta'), findsOneWidget);
    expect(InboxWords.rule, contains('never make the clinical call'));
  });

  testWidgets('INBOX-03: nothing waiting is said in words; the bar is on Inbox', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProInbox(clear: true)));
    await tester.pumpAndSettle();
    expect(find.text(InboxWords.clearTitle), findsOneWidget);
    expect(find.text(InboxWords.flag), findsNothing);
    expect(InboxWords.line(0, 0), 'Every message answered.');
  });

  testWidgets('WATCH-01: worse first, with Call, Message and Book earlier; book earlier offers, they choose', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProWatch()));
    await tester.pumpAndSettle();
    final ys = [
      for (final k in ['Worse', 'Same', 'Better', 'No answer yet']) tester.getTopLeft(find.text(k).first).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    await _tap(tester, WatchWords.earlier);
    expect(find.text(WatchWords.offered('Meera')), findsOneWidget);
  });

  testWidgets('WATCH-02 / WATCH-03: answers as given, asked once; nobody worse in words', (tester) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProWatch()));
    await tester.pumpAndSettle();
    expect(find.textContaining('it won’t ask again'), findsOneWidget);
    expect(find.text(WatchWords.answer), findsOneWidget);
    expect(WatchWords.rule, contains('nothing says what they mean'));
    await tester.pumpWidget(proPage(const ProWatch(quiet: true)));
    await tester.pumpAndSettle();
    expect(find.text(WatchWords.quietLine), findsOneWidget);
    expect(find.text('Meera Joshi, 29'), findsNothing);
  });

  testWidgets('CALL-01: Call never sits dead: calls switch on soon, numbers stay private, message instead', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1900));
    await tester.pumpWidget(proPage(const ProWatch()));
    await tester.pumpAndSettle();
    await _tap(tester, WatchWords.call);
    expect(_onSheet(CallWords.soon), findsOneWidget);
    expect(_onSheet(CallWords.soonLine), findsOneWidget);
    await _tapSheet(tester, CallWords.message);
    expect(find.text('opened INBOX'), findsOneWidget);
    await tester.pumpWidget(proPage(const ProInbox()));
    await tester.pumpAndSettle();
    await _tap(tester, InboxWords.call);
    expect(_onSheet(CallWords.flagged('Meera')), findsOneWidget);
  });

  testWidgets('LETTERS-01: drafts on her letterhead, every line with its source', (tester) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProLetters()));
    await tester.pumpAndSettle();
    expect(find.text(LettersWords.head), findsNWidgets(2));
    for (final source in ['Your visits', 'Sterling Lab', 'Dr Rao’s prescription', 'Her yes, 8 Dec', 'His request']) {
      expect(find.text(source), findsOneWidget, reason: source);
    }
  });

  testWidgets('LETTERS-02: every judgement is blank; signing waits until she fills each one', (tester) async {
    setPhone(tester, const Size(390, 2400));
    await tester.pumpWidget(proPage(const ProLetters()));
    await tester.pumpAndSettle();
    expect(find.text(LettersWords.blanks(1)), findsOneWidget);
    expect(find.text(LettersWords.blanks(2)), findsOneWidget);
    final signs = find.widgetWithText(CapsuleButton, LettersWords.sign);
    expect(tester.widget<CapsuleButton>(signs.first).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel(RegExp('^Why I’m referring her')));
    await tester.pumpAndSettle();
    await tester.enterText(_sheetField(), 'For an opinion on her anaemia work-up.');
    await _tapSheet(tester, LettersWords.save);
    expect(find.text('For an opinion on her anaemia work-up.'), findsOneWidget);
    expect(find.text(LettersWords.blanks(1)), findsNothing);
    expect(find.text(LettersWords.blanks(2)), findsOneWidget, reason: 'the certificate still waits');
    expect(tester.widget<CapsuleButton>(signs.first).onPressed, isNotNull);
    await tester.tap(signs.first);
    await tester.pumpAndSettle();
    expect(find.text(LettersWords.list.first.sent), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, LettersWords.sign)).onPressed, isNull);
  });

  testWidgets('LETTERS-03: discharge summaries switch on soon; nothing waiting is said in words', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProLetters(none: true)));
    await tester.pumpAndSettle();
    expect(find.text(LettersWords.noneTitle), findsOneWidget);
    expect(find.text(LettersWords.discharge), findsOneWidget);
    expect(find.text(LettersWords.head), findsNothing);
  });
}
