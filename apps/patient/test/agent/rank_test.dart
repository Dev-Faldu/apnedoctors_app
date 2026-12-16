// Ranking (deep 19 §6, deep 02 TODAY): safety first, then stakes × time × readiness ÷ effort, learned only for adults,
// never by who pays, and never jittering on a tie.
import 'package:apnedoctors/agent/agent.dart';
import 'package:flutter_test/flutter_test.dart';

const me = Whose('me', 'Priya', me: true);
DateTime t(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m);

Loop loop(
  String id, {
  LoopKind kind = LoopKind.promise,
  DateTime? due,
  DateTime? opened,
  Stakes stakes = Stakes.medium,
  int taps = 1,
  bool urgent = false,
  (int, int)? hours,
  Owner owner = Owner.you,
}) => Loop(
  id: id,
  kind: kind,
  whose: me,
  title: id,
  line: '',
  when: '',
  why: 'From $id.',
  next: 'Do it',
  opened: opened ?? t(7, 9),
  lock: 'A note for you.',
  due: due,
  stakes: stakes,
  taps: taps,
  urgent: urgent,
  hours: hours,
  owner: owner,
);

List<String> order(List<Loop> loops, DateTime now, {bool adult = true, Map<LoopKind, int> usual = const {}}) => [
  for (final r in Rank.rank(loops, now, adult: adult, usual: usual)) r.loop.id,
];

void main() {
  final now = t(8, 9, 10);

  test('TODAY urgency comes first, always: a worse check-in, a dose due now, a token within the hour', () {
    final ranked = Rank.rank([
      loop('report', kind: LoopKind.report, stakes: Stakes.high, opened: t(8, 8)),
      loop('token', kind: LoopKind.visit, due: t(8, 9, 55), stakes: Stakes.high),
      loop('dose', kind: LoopKind.dose, due: t(8, 9), stakes: Stakes.high),
      loop('worse', kind: LoopKind.checkIn, urgent: true, stakes: Stakes.high),
    ], now);
    expect([for (final r in ranked) r.loop.id], ['dose', 'token', 'worse', 'report']);
    expect([for (final r in ranked) r.first], [true, true, true, false]);
    expect(ranked[0].reason, Reason.dueNow);
    expect(ranked[1].reason, Reason.leaveSoon);
    expect(ranked[1].why, 'You leave within the hour. From token.');
  });

  test('a token 70 minutes away rises by time, not by safety; one a day off waits', () {
    expect(Rank.safety(loop('t', kind: LoopKind.visit, due: t(8, 10, 20)), now), isNull);
    expect(Rank.safety(loop('d', kind: LoopKind.dose, due: t(8, 21, 30)), now), isNull);
    expect(order([loop('later', due: t(9, 9)), loop('soon', due: t(8, 10, 20))], now), ['soon', 'later']);
  });

  test('something it can’t be done yet sinks: a pharmacy closed at night', () {
    final refill = loop('refill', kind: LoopKind.refill, due: t(10, 9), hours: (9 * 60, 21 * 60));
    final open = Rank.rank([refill], t(8, 12)).single.score;
    final closed = Rank.rank([refill], t(8, 22)).single.score;
    expect(closed, closeTo(open * .3, 1e-9));
  });

  test('more taps sink a little; higher stakes rise', () {
    expect(order([loop('two taps', taps: 2, due: t(9, 9)), loop('one tap', due: t(9, 9))], now), [
      'one tap',
      'two taps',
    ]);
    expect(
      order([loop('low', stakes: Stakes.low, due: t(9, 9)), loop('high', stakes: Stakes.high, due: t(9, 9))], now),
      ['high', 'low'],
    );
  });

  test('TODAY-03 what you usually act on counts for adults only, never for anyone under 18', () {
    final a = loop('a', kind: LoopKind.report, due: t(9, 9));
    final b = loop('b', kind: LoopKind.promise, due: t(9, 9), opened: t(6, 9));
    const usual = {LoopKind.promise: 10};
    expect(order([a, b], now), ['b', 'a'], reason: 'a tie broken by the older loop');
    expect(order([a, b], now, usual: usual), ['b', 'a']);
    final adult = Rank.rank([a, b], now, usual: usual).firstWhere((r) => r.loop.id == 'b').score;
    final teen = Rank.rank([a, b], now, usual: usual, adult: false).firstWhere((r) => r.loop.id == 'b').score;
    final none = Rank.rank([a, b], now).firstWhere((r) => r.loop.id == 'b').score;
    expect(adult, greaterThan(none));
    expect(teen, none);
  });

  test('a tie never jitters: the same order whatever order the loops come in', () {
    final loops = [for (var i = 0; i < 6; i++) loop('l$i', due: t(9, 9), opened: t(7, 9, i % 2))];
    final first = order(loops, now);
    expect(order(loops.reversed.toList(), now), first);
    expect(order([...loops.skip(3), ...loops.take(3)], now), first);
  });

  test('only open loops are ranked', () {
    final done = loop('done').copyWith(state: LoopState.done);
    final gone = loop('gone').copyWith(state: LoopState.letGo);
    expect(order([done, gone, loop('open')], now), ['open']);
  });

  test('the why says the top reason in plain time, then where it came from', () {
    String why(Loop l, DateTime at) => Rank.rank([l], at).single.why;
    expect(why(loop('v', kind: LoopKind.visit, due: t(8, 10, 20)), now), 'You leave at 10:20. From v.');
    expect(
      why(loop('d', kind: LoopKind.dose, due: t(8, 21, 30), stakes: Stakes.high), now),
      'It’s due at 9:30 tonight. From d.',
    );
    expect(why(loop('v', kind: LoopKind.visit, due: t(9, 7, 50)), t(8, 21)), 'You leave at 7:50 tomorrow. From v.');
    expect(why(loop('p', due: t(11, 18)), now), 'It’s due by Friday. From p.');
    expect(why(loop('n', opened: t(8, 8)), now), 'It’s new today. From n.');
    expect(why(loop('o', due: t(7, 9)), now), 'It’s past its date. From o.');
  });
}
