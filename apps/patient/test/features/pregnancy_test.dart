// S9's rules on the phone (PGF-01 … PGF-07): the fields the server keeps, and nothing else; the weeks from the due
// date and Naegele's rule; the line from her own entries (the newest dating, struck entries gone, a closed line and a
// new one); no word that would tell the baby's sex; her note drafted from her words; no judging word; the stand-in
// keeps the server's rules.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/pregnancy.dart';
import 'package:apnedoctors/features/pro/tools.dart';

final _today = DateTime.utc(2026, 12, 28);

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime _day(int n) => _today.add(Duration(days: n));

ToolEntry _e(String id, String kind, Map<String, Object?> data, int at, {int? made, bool struck = false}) => ToolEntry(
  id: id,
  kind: kind,
  data: data,
  at: _day(at),
  madeAt: _day(made ?? at),
  struckAt: struck ? _day(at) : null,
  struckReason: struck ? 'Typed the wrong day' : null,
);

void main() {
  final stop = memoryId(1);

  group('PGF-01: S9’s own fields, as the server checks them (PG-01, PG-02)', () {
    test('what she keeps', () {
      for (final (kind, data) in [
        ('pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-129)), 'due_on': _iso(_day(95))}),
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-180)), 'due_on': _iso(_day(100))}),
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-180)), 'due_on': _iso(_day(110))}),
        ('stop', {'week': 8, 'kind': 'scan', 'what': 'Dating scan'}),
        ('stop', {'week': 24, 'until_week': 28, 'kind': 'test', 'what': 'Glucose test'}),
        ('done', {'stop': stop}),
        ('done', {'stop': stop, 'filed': 'Report filed by CIMS imaging'}),
        ('closed', <String, Object?>{}),
      ]) {
        expect(pregnancyEntryOk(kind, data, _today), isTrue, reason: '$kind $data');
      }
    });

    test('the server’s refusals, the same list', () {
      for (final (kind, data) in [
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-100))}),
        ('pregnancy', {'dated_by': 'ivf', 'dated_on': _iso(_day(-100)), 'due_on': _iso(_day(180))}),
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(1)), 'due_on': _iso(_day(281))}),
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-100)), 'due_on': _iso(_day(100))}),
        ('pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-100)), 'due_on': _iso(_day(240))}),
        ('pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-10)), 'due_on': _iso(_day(280))}),
        ('pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-300)), 'due_on': _iso(_day(-70))}),
        ('pregnancy', {'dated_by': 'scan', 'dated_on': '2026-02-30', 'due_on': _iso(_day(100))}),
        ('pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-60)), 'due_on': _iso(_day(150)), 'sex': 'F'}),
        ('stop', {'week': 3, 'kind': 'visit', 'what': 'Visit'}),
        ('stop', {'week': 43, 'kind': 'visit', 'what': 'Visit'}),
        ('stop', {'week': 20.5, 'kind': 'visit', 'what': 'Visit'}),
        ('stop', {'week': '20', 'kind': 'visit', 'what': 'Visit'}),
        ('stop', {'week': 24, 'until_week': 24, 'kind': 'test', 'what': 'Glucose test'}),
        ('stop', {'week': 24, 'until_week': 43, 'kind': 'test', 'what': 'Glucose test'}),
        ('stop', {'week': 24, 'kind': 'call', 'what': 'Call her'}),
        ('stop', {'week': 24, 'kind': 'visit', 'what': 'V'}),
        ('stop', {'week': 24, 'kind': 'visit', 'what': 'x' * 81}),
        ('stop', {'week': 24, 'kind': 'visit'}),
        ('stop', {'week': 24, 'kind': 'visit', 'what': 'Visit', 'note': 'tired'}),
        ('done', {'stop': 'scan-1'}),
        ('done', {'stop': stop, 'filed': ' '}),
        ('done', {'stop': stop, 'filed': 'x' * 301}),
        ('done', {'stop': stop, 'result': 'normal'}),
        ('closed', {'why': 'delivered'}),
        ('note', {'text': 'hello'}),
      ]) {
        expect(pregnancyEntryOk(kind, data, _today), isFalse, reason: '$kind $data');
      }
    });
  });

  test('PGF-02: the weeks from the due date, 40 weeks less the days to it; Naegele’s rule from the last period', () {
    final d = PregDating(id: 'p', byScan: true, datedOn: _day(-129), dueOn: _day(95), madeAt: _day(-129));
    expect(d.days(_today), 185);
    expect(PregnancyWords.weeks(185), '26 weeks 3 days today');
    expect(PregnancyWords.weeks(7), '1 week today');
    expect(PregnancyWords.weeks(8), '1 week 1 day today');
    expect(PregnancyWords.weeks(-3), 'Before week 1 by this due date');
    expect(d.weekStart(24), _day(-17), reason: 'week 24 began 24 weeks of days before today’s 26 weeks 3 days');
    expect(naegele(DateTime.utc(2026, 8, 4)), DateTime.utc(2027, 5, 11), reason: '+ 280 days');
    final lmp = PregDating(
      id: 'l',
      byScan: false,
      datedOn: DateTime.utc(2026, 8, 4),
      dueOn: DateTime.utc(2027, 5, 11),
      madeAt: _today,
    );
    expect(lmp.byNaegele, isTrue);
    expect(PregnancyWords.dated(d), 'Dated by a scan on 21 Aug 2026 · due 2 Apr 2027');
    expect(PregnancyWords.dated(lmp), 'Dated from the last period, 4 Aug 2026 · due 11 May 2027');
  });

  test('PGF-03: the line from her entries: the newest dating, struck entries gone, each stop where it stands', () {
    final stop24 = memoryId(24);
    final glucose = memoryId(25);
    final struckStop = memoryId(26);
    final r = PregnancyRecord.from([
      _e('a', 'pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-190)), 'due_on': _iso(_day(90))}, -130),
      _e('b', 'pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-129)), 'due_on': _iso(_day(95))}, -129),
      _e(memoryId(8), 'stop', {'week': 8, 'kind': 'scan', 'what': 'Dating scan'}, -115),
      _e(stop24, 'stop', {'week': 24, 'kind': 'visit', 'what': 'Visit'}, -115),
      _e(glucose, 'stop', {'week': 24, 'until_week': 28, 'kind': 'test', 'what': 'Glucose test'}, -115),
      _e(memoryId(28), 'stop', {'week': 28, 'kind': 'visit', 'what': 'Visit'}, -115),
      _e(struckStop, 'stop', {'week': 30, 'kind': 'scan', 'what': 'Typed wrong'}, -110, struck: true),
      _e('d1', 'done', {'stop': memoryId(8), 'filed': 'Due date set from it'}, -129, made: -100),
      _e('d2', 'done', {'stop': stop24}, -12, struck: true),
      _e('d3', 'done', {'stop': struckStop}, -5),
    ]);
    expect(r.dating!.byScan, isTrue, reason: 'the newest dating wins');
    expect([for (final s in r.stops) s.week], [8, 24, 24, 28]);
    expect(r.done.keys, [memoryId(8)], reason: 'a struck done mark and a done of a struck stop count for nothing');
    String state(int i) => r.stateOf(r.stops[i], _today).name;
    expect([for (var i = 0; i < 4; i++) state(i)], ['done', 'passed', 'now', 'ahead']);
    expect([for (final s in r.passed(_today)) s.what], ['Visit']);
    expect(PregnancyWords.stopLine(r.stops[0], StopState.done, r), 'Done 21 Aug 2026 · Due date set from it');
    expect(PregnancyWords.stopLine(r.stops[1], StopState.passed, r), 'Ended 17 Dec · not marked done');
    expect(PregnancyWords.stopLine(r.stops[2], StopState.now, r), 'Now, to 14 Jan');
    expect(PregnancyWords.stopLine(r.stops[3], StopState.ahead, r), 'From 8 Jan');
    expect(PregnancyWords.stopTitle(r.stops[2]), 'Weeks 24–28 · Glucose test');
    expect(r.closed, isFalse);

    final closed = PregnancyRecord.from([
      _e('a', 'pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-129)), 'due_on': _iso(_day(95))}, -129),
      _e('c', 'closed', const {}, -3),
    ]);
    expect(closed.closedOn, _day(-3));
    expect(closed.dating, isNull, reason: 'nothing of the closed line shows as current');
    final again = PregnancyRecord.from([
      _e('a', 'pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-129)), 'due_on': _iso(_day(95))}, -129),
      _e('c', 'closed', const {}, -3),
      _e('n', 'pregnancy', {'dated_by': 'lmp', 'dated_on': _iso(_day(-50)), 'due_on': _iso(_day(230))}, 0),
    ]);
    expect((again.closed, again.dating!.byScan), (false, false));
    expect(again.stops, isEmpty, reason: 'a new line starts clean');
    final unclosed = PregnancyRecord.from([
      _e('a', 'pregnancy', {'dated_by': 'scan', 'dated_on': _iso(_day(-129)), 'due_on': _iso(_day(95))}, -129),
      _e('c', 'closed', const {}, -3, struck: true),
    ]);
    expect(unclosed.closed, isFalse, reason: 'a close struck by mistake opens the line again');
  });

  test('PGF-04: no tool keeps or shows the baby’s sex (PCPNDT)', () {
    for (final w in ['Boy', 'It is a girl', 'female baby', 'Male', 'ladka hai', 'XY', 'gender reveal', 'sex seen']) {
      expect(pregnancyEntryOk('stop', {'week': 20, 'kind': 'scan', 'what': w}, _today), isFalse, reason: w);
      expect(pregnancyEntryOk('done', {'stop': stop, 'filed': w}, _today), isFalse, reason: w);
    }
    expect(PregnancyWords.law, contains('PCPNDT'));
    expect(PregnancyWords.sexRefused, contains('PCPNDT'));
  });

  test('PGF-05: her note drafted from her own words, one stop or more, a time she offers', () {
    PregStop s(int w, String what) => PregStop(id: '$w', week: w, kind: StopKind.visit, what: what, madeAt: _today);
    expect(
      PregnancyWords.draft('Sneha', [s(24, 'Visit')], 'Dr Khan'),
      'Namaste Sneha, the visit at week 24 on your plan hasn’t happened yet, as far as I know. Please book a time '
      'with me in the app. Dr Khan',
    );
    expect(
      PregnancyWords.draft('Sneha', [s(12, 'NT scan'), s(24, 'Visit')], null, offer: 'Tomorrow at 11:10 am'),
      'Namaste Sneha, the NT scan at week 12 and the visit at week 24 on your plan haven’t happened yet, as far as I '
      'know. Tomorrow at 11:10 am is free, or pick any time in the app.',
    );
  });

  test('PGF-06: no judging word anywhere it speaks', () {
    final all = [
      PregnancyWords.key,
      PregnancyWords.passedTitle,
      PregnancyWords.formula,
      PregnancyWords.byRule,
      PregnancyWords.asSet,
      PregnancyWords.rule,
      PregnancyWords.setLine,
      PregnancyWords.closeLine,
      PregnancyWords.filedHint,
      PregnancyWords.noStops,
    ].join(' ').toLowerCase();
    for (final w in ['missed', 'overdue', 'late', 'abnormal', 'normal', 'high risk', 'healthy', 'failed']) {
      expect(RegExp('\\b$w\\b').hasMatch(all), isFalse, reason: w);
    }
  });

  test('PGF-07: the stand-in keeps S9 with the server’s rules and writes once in three days', () async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 5)), () async {
      final s = MemoryToolsService.pregnancy();
      final now = DateTime.utc(2026, 12, 28, 5);
      expect(
        (await s.add('sneha', 'S9', 'stop', {'week': 20, 'kind': 'scan', 'what': 'Boy'}, now)).word,
        'field_invalid',
      );
      expect((await s.add('sneha', 'S8', 'stop', {'week': 20, 'kind': 'scan', 'what': 'Scan'}, now)).word, 'tool_off');
      final id = (await s.add('sneha', 'S9', 'stop', {'week': 34, 'kind': 'visit', 'what': 'Visit'}, now)).value!;
      expect(id, matches(RegExp(r'^[0-9a-f-]{36}$')), reason: 'shaped like the server’s, so a done mark can name it');
      expect((await s.add('sneha', 'S9', 'done', {'stop': id}, now)).ok, isTrue);
      expect((await s.note('sneha', 'S9', 'Please book.')).ok, isTrue, reason: 'last written four days ago');
      expect((await s.note('sneha', 'S9', 'Again.')).word, 'too_soon');
    });
  });
}
