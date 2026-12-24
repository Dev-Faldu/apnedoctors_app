// The doctor's assistant (PAI1, PAILOG) and CDS1's rules. The assistant answers about her own day and weeks by fixed
// rules on the phone; anything else waits for a private AI endpoint. CDS1 shows nothing until every line has a source,
// copies nothing into a prescription, and screens crisis words first.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/pro/assistant.dart';
import 'package:apnedoctors/features/pro/cds.dart';
import 'package:apnedoctors/features/pro/insights.dart';

DayVisit _v(int token, VisitStatus status, {String name = 'Kamla Sharma', int? age}) => DayVisit(
  id: 'v$token',
  token: token,
  startsAt: DateTime.utc(2026, 12, 1, 4, 30).add(Duration(minutes: 15 * token)),
  endsAt: DateTime.utc(2026, 12, 1, 4, 45).add(Duration(minutes: 15 * token)),
  visitorName: name,
  visitorAge: age,
  status: status,
);

void main() {
  test('PA-01 what she types, matched to what the assistant can answer; anything else is said honestly', () {
    expect(proAskFrom('Who’s next?'), ProAsk.next);
    expect(proAskFrom("who's next"), ProAsk.next);
    expect(proAskFrom('How many are waiting'), ProAsk.waiting);
    expect(proAskFrom('the queue?'), ProAsk.waiting);
    expect(proAskFrom('How many follow-ups this week?'), ProAsk.followUps);
    expect(proAskFrom('no shows this week'), ProAsk.missed);
    expect(proAskFrom('who didn’t come'), ProAsk.missed);
    expect(proAskFrom('how long is the wait'), ProAsk.wait);
    expect(proAskFrom('how many have I seen today'), ProAsk.seenToday);
    expect(proAskFrom('What dose of amoxicillin for a child?'), isNull);
    expect(proAskFrom(''), isNull);
  });

  test('PA-02 who’s next, in the order she meets them: in the room, called, here, then by token', () {
    final day = MyDay(
      visits: [
        _v(1, VisitStatus.done),
        _v(2, VisitStatus.booked),
        _v(3, VisitStatus.checkedIn, name: 'Meera Joshi', age: 29),
        _v(4, VisitStatus.checkedIn),
      ],
    );
    expect(proAnswer(ProAsk.next, day: day), 'Token 3, Meera Joshi, 29, here, checked in.');
    final inRoom = MyDay(
      visits: [
        _v(3, VisitStatus.checkedIn),
        _v(5, VisitStatus.inRoom, name: 'Ravi Patel'),
      ],
    );
    expect(proAnswer(ProAsk.next, day: inRoom), 'Token 5, Ravi Patel, in your room now.');
    expect(proAnswer(ProAsk.next, day: MyDay(visits: [_v(1, VisitStatus.done)])), contains('Nobody’s waiting'));
    expect(proAnswer(ProAsk.next), 'I can’t read today yet.', reason: 'never a guess');
  });

  test('PA-03 waiting and seen today, counted from her day', () {
    final day = MyDay(
      visits: [
        _v(1, VisitStatus.done),
        _v(2, VisitStatus.done),
        _v(3, VisitStatus.missed),
        _v(4, VisitStatus.checkedIn),
        _v(5, VisitStatus.booked),
        _v(6, VisitStatus.booked),
        _v(7, VisitStatus.cancelled),
      ],
    );
    expect(proAnswer(ProAsk.waiting, day: day), '1 person is here and waiting. 2 more are booked and not here yet.');
    expect(proAnswer(ProAsk.seenToday, day: day), 'You’ve seen 2 people today, and 1 person didn’t come.');
  });

  test('PA-04 the week’s follow-ups, didn’t come and wait, from her weeks; nothing made up when there’s nothing', () {
    final weeks = [
      PracticeWeek(week: DateTime(2026, 11, 23), seen: 40, followUps: 9, missed: 4, waitMinutes: 15),
      PracticeWeek(week: DateTime(2026, 11, 30), booked: 8, seen: 6, followUps: 2, missed: 1, waitMinutes: 11),
    ];
    expect(proAnswer(ProAsk.followUps, weeks: weeks), '2 follow-ups seen this week.');
    expect(proAnswer(ProAsk.missed, weeks: weeks), '1 person didn’t come this week. The names are in your day.');
    expect(proAnswer(ProAsk.wait, weeks: weeks), contains('about 11 minutes'));
    final quiet = [PracticeWeek(week: DateTime(2026, 11, 30))];
    expect(proAnswer(ProAsk.wait, weeks: quiet), contains('no wait to tell'));
    expect(proAnswer(ProAsk.followUps, weeks: quiet), 'No follow-ups seen this week yet.');
    expect(proAnswer(ProAsk.missed), 'I can’t read this week yet.');
  });

  test('PA-05 pausing bookings and taking them again are asked for in her words', () {
    expect(asksToPause('pause new bookings'), isTrue);
    expect(asksToPause('Stop bookings for today'), isTrue);
    expect(asksToPause('no more patients today'), isTrue);
    expect(asksToResume('take bookings again'), isTrue);
    expect(asksToResume('resume bookings'), isTrue);
    expect(asksToResume('pause bookings'), isFalse);
    expect(asksToPause('who’s next'), isFalse);
  });

  test('PA-06 a pause lasts till 23:45 in India, today, as P5’s switch does', () {
    final now = DateTime.utc(2026, 12, 1, 4, 30); // 10:00 am IST
    expect(pauseTill(now), DateTime.utc(2026, 12, 1, 18, 15));
    final late = DateTime.utc(2026, 12, 1, 19); // 12:30 am IST on the 2nd
    expect(pauseTill(late), DateTime.utc(2026, 12, 2, 18, 15));
  });

  test('PA-07 the log keeps fixed codes, newest first, and drops anything it doesn’t know', () async {
    final log = MemoryProAssistantService();
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 1, 5)), () => log.log(ProDid.answeredNext));
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 1, 6)), () => log.log(ProDid.paused));
    expect((await log.mine()).map((e) => e.did), [ProDid.paused, ProDid.answeredNext]);
    expect(
      proLogFrom([
        {'what': 'paused_bookings', 'at': '2026-12-01T06:00:00Z'},
        {'what': 'Meera Joshi', 'at': '2026-12-01T06:00:00Z'},
        {'what': 'answered_next'},
      ]).map((e) => e.did),
      [ProDid.paused],
    );
    expect(ProDid.values.map((d) => d.wire).toSet(), {
      'answered_next',
      'answered_waiting',
      'answered_seen_today',
      'answered_follow_ups',
      'answered_missed',
      'answered_wait',
      'paused_bookings',
      'took_bookings_again',
    }, reason: 'the same codes the server allows');
  });

  test('CDS-02 an answer is shown only when every line has its source and section', () {
    const good = [CdsLine('Consider the first thing', source: 'A reference', section: '4.2')];
    expect(cdsShow('question', good), isA<CdsLines>());
    expect(cdsShow('question', const []), isA<CdsWithheld>());
    expect(
      cdsShow('question', const [...good, CdsLine('Consider a second thing', source: 'A reference')]),
      isA<CdsWithheld>(),
    );
    expect(cdsShow('question', const [CdsLine('Consider it', section: '1')]), isA<CdsWithheld>());
  });

  test('CDS-03 a dose in a line is marked so the doctor types her own, never copied', () {
    expect(const CdsLine('Consider 500 mg twice a day').hasDose, isTrue);
    expect(const CdsLine('Consider 5 ml at night').hasDose, isTrue);
    expect(const CdsLine('Consider 2 tablets').hasDose, isTrue);
    expect(const CdsLine('Consider a blood count').hasDose, isFalse);
  });

  test('CDS-04 crisis words in her question get the safety lines first', () {
    const lines = [CdsLine('Consider it', source: 'A reference', section: '1')];
    final shown = cdsShow('I don’t want to live anymore', lines);
    expect(shown, isA<CdsSafety>());
    expect((shown as CdsSafety).screened.calls, contains('14416'));
  });
}
