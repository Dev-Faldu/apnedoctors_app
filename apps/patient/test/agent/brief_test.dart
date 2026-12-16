// The brief Today draws (deep 02 TODAY and NIGHT, deep 19 §8): at most four in the stack, yours and doable now; at
// most seven in all, then "and N more"; never filler.
import 'package:apnedoctors/agent/agent.dart';
import 'package:apnedoctors/screens/sample_agent.dart';
import 'package:flutter_test/flutter_test.dart';

const me = Whose('me', 'Priya', me: true);
DateTime t(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m);

Promised promise(int i, {int byDay = 11}) =>
    Promised(t(6, 20, i), me, title: 'Thing $i', said: 'I’ll do thing $i', by: t(byDay, 18));

void main() {
  test('Priya’s morning: the dose due now, the token, the new report, the refill the agent found', () {
    final b = Brief.day(SampleAgent.day, SampleAgent.morning);
    expect(
      [for (final i in b.now) i.loop.title],
      ['Your morning dose', 'Leave by 10:20 for Dr Mehta', 'Your blood test is in', 'Refill Amoxicillin 500'],
    );
    expect([for (final i in b.now) i.pill], ['Now', 'Leave by 10:20', 'New', 'Refill']);
    expect(b.now.first.why, 'It’s due now. Dr Mehta’s plan has a morning dose after breakfast.');
    expect(b.now[2].why, 'It’s new today. Dr Mehta asked for it on 1 December and the lab released it at 8:40 am.');
    expect([for (final i in b.today) i.loop.title], ['Your night dose']);
    expect([for (final i in b.soon) i.loop.title], ['Book Ba’s eye checkup']);
    expect(b.soon.single.pill, 'For Ba');
    expect(b.more, 0);
    expect(b.news.single.words, 'Ba’s 9:00 dose: taken.');
    expect(BriefWords.count(b), '4 things today. Swipe through them.');
  });

  test('what the agent is still working on waits below the stack, moving, never as yours to do', () {
    final b = Brief.day(SampleAgent.checking, SampleAgent.morning);
    final refill = b.today.firstWhere((i) => i.loop.kind == LoopKind.refill);
    expect(refill.moving, isTrue);
    expect(refill.loop.line, '4 left. Checking pharmacies near you.');
    expect(b.now.every((i) => i.loop.owner == Owner.you), isTrue);
    expect(b.now.last.loop.title, 'Book Ba’s eye checkup');
  });

  test('the stack holds at most four, each yours and doable now', () {
    final w = AgentWorld([for (var i = 0; i < 6; i++) promise(i)]);
    final b = Brief.day(w, t(8, 9));
    expect(b.now, hasLength(Brief.stackMost));
    expect(b.shown, 6);
    final night = Brief.day(SampleAgent.day, t(8, 22, 30));
    expect(night.now.where((i) => i.loop.kind == LoopKind.refill), isEmpty, reason: 'pharmacies have closed');
  });

  test('AG-09 too much at once: seven shown, then "and N more"', () {
    final w = AgentWorld([for (var i = 0; i < 10; i++) promise(i, byDay: 9 + i % 3)]);
    final b = Brief.day(w, t(8, 9));
    expect(b.shown, Brief.most);
    expect(b.more, 3);
    expect(BriefWords.more(b.more), 'And 3 more');
    expect(BriefWords.more(1), 'And 1 more');
  });

  test('TODAY-01 nothing today: one calm line, never filler', () {
    final b = Brief.day(AgentWorld(const []), t(8, 9));
    expect(b.nothing, isTrue);
    expect(BriefWords.count(b), 'Nothing needs you yet.');
    expect(BriefWords.count(Brief.day(AgentWorld([promise(1)]), t(8, 9))), 'One thing for you today.');
  });

  test('NIGHT only what matters tonight: tonight’s dose, then an early token tomorrow', () {
    final b = Brief.night(SampleAgent.evening, SampleAgent.night);
    expect([for (final i in b.now) i.loop.title], ['Your night dose', 'Token 2 with Dr Desai']);
    expect([for (final i in b.now) i.pill], ['Tonight', 'Early']);
    expect(b.now.last.why, 'You leave at 7:50 tomorrow. You booked token 2 for tomorrow.');
    expect(BriefWords.count(b), 'Only what matters tonight.');

    final day = Brief.night(SampleAgent.day, t(8, 21, 50));
    expect([for (final i in day.now) i.loop.title], ['Your night dose'], reason: 'a promise for Friday waits');
    expect(day.today, isEmpty);
    expect(day.soon, isEmpty);
  });

  test('TODAY-03 a teen’s brief learns nothing from taps', () {
    final w = AgentWorld([promise(1), promise(2, byDay: 10)]);
    final adult = Brief.day(w, t(8, 9), usual: {LoopKind.promise: 10});
    final teen = Brief.day(w, t(8, 9), adult: false, usual: {LoopKind.promise: 10});
    expect(teen.now.first.ranked.score, lessThan(adult.now.first.ranked.score));
    expect(teen.now.first.ranked.score, Brief.day(w, t(8, 9)).now.first.ranked.score);
  });

  test('G5 what changed while you were away: a count of new things since you last looked, never the day’s doses', () {
    // Since Monday 10 pm: the refill (the strip ran low at 6:30), the blood test (released 8:40) and Ba’s dose (9:08).
    // The token was booked before then, and the two dose moments are the day itself, not news.
    expect(Brief.away(SampleAgent.day, since: SampleAgent.lastSeen, at: SampleAgent.morning), 3);
    expect(BriefWords.away(3), '3 new things while you were away');
    expect(BriefWords.away(1), '1 new thing while you were away');
    // Looked at 8:45: only Ba’s dose is new since.
    expect(Brief.away(SampleAgent.day, since: t(8, 8, 45), at: SampleAgent.morning), 1);
    // Nothing after now counts, and nothing at all once you've just looked.
    expect(Brief.away(SampleAgent.day, since: SampleAgent.morning, at: SampleAgent.morning), 0);
    // News from the night before counts too, across midnight.
    final w = AgentWorld([DoseMarked(t(7, 23), const Whose('ba', 'Ba'), due: t(7, 22))]);
    expect(Brief.away(w, since: SampleAgent.lastSeen, at: SampleAgent.morning), 1);
  });
}
