// S8, paediatrics' growth and vaccines (20261229100000_pro_tool_growth). GRF-01: every call names a deployed function
// with exactly its arguments. GRF-02: the WHO tables reproduce WHO's own printed values. GRF-03: z-scores with WHO's
// rules. GRF-04: the record read from the tool's entries. GRF-05: the fields the server keeps, mirrored. GRF-06: the
// stand-in's rules. GRF-07: the words judge nothing.

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apnedoctors/features/pro/growth.dart';
import 'package:apnedoctors/features/pro/iap_2023.dart';
import 'package:apnedoctors/features/pro/tools.dart';
import 'package:apnedoctors/features/pro/who_growth_2006.g.dart';

final _sql = [
  File('../../supabase/migrations/20261229090000_pro_tools.sql').readAsStringSync(),
  File('../../supabase/migrations/20261229100000_pro_tool_growth.sql').readAsStringSync(),
].join('\n');

const _month = 30.4375;

/// The value at [z] on a table at [month], to one decimal, as WHO prints it.
double _printed(String table, WhoChart c, int month, double z) =>
    double.parse(whoLms(table, c, month * _month)!.at(z).toStringAsFixed(1));

ToolEntry _e(String id, String kind, Map<String, Object?> data, DateTime at, {String? struck}) => ToolEntry(
  id: id,
  kind: kind,
  data: data,
  at: at,
  madeAt: at,
  struckAt: struck == null ? null : at,
  struckReason: struck,
);

void main() {
  test('GRF-01: every call names a deployed function with exactly its arguments', () async {
    final calls = <(String, Map<String, Object?>)>[];
    final s = SupabaseToolsService.withRpc((fn, params) async {
      calls.add((fn, params ?? const {}));
      return switch (fn) {
        'pro_tool_note' => '2026-12-28T05:12:00+00:00',
        'pro_tool_last_note' => null,
        _ => null,
      };
    });
    final sent = await s.note('key', 'S8', 'Please bring the card.');
    final last = await s.lastNote('key', 'S8');
    for (final (fn, params) in calls) {
      final m = RegExp('create function public\\.$fn\\(([^)]*)\\)').firstMatch(_sql);
      expect(m, isNotNull, reason: '$fn is deployed');
      final args = [
        for (final a in m!.group(1)!.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty)) a.split(' ').first,
      ];
      expect(params.keys.toList(), args, reason: fn);
    }
    expect(calls.map((c) => c.$1), ['pro_tool_note', 'pro_tool_last_note']);
    expect(sent.value, DateTime.utc(2026, 12, 28, 5, 12).toLocal());
    expect((last.ok, last.value?.at), (true, null), reason: 'never written to yet is an answer, not a failure');
  });

  group('GRF-02: the WHO tables', () {
    test('weekly to 13 weeks, then monthly; length to 2 years, height from 2', () {
      for (final t in whoGrowth2006.values) {
        for (final rows in t.values) {
          final days = [for (final r in rows) r[0]];
          expect(days, [...days]..sort(), reason: 'in order of age');
        }
      }
      expect(whoGrowth2006['weight']!['girls']!.length, 14 + 58, reason: 'weeks 0–13, months 3–60');
      expect(whoGrowth2006['length']!['boys']!.last[0], 24 * _month);
      expect(whoGrowth2006['height']!['boys']!.first[0], 24 * _month);
      expect(whoGrowth2006['height']!['boys']!.last[0], 60 * _month);
    });

    test('the LMS values give back the SD values WHO prints in its own tables', () {
      // from WHO's simplified field tables (the same files), to one decimal
      expect(
        [
          for (final z in const [-2.0, 0.0, 2.0]) _printed('weight', WhoChart.girls, 0, z),
        ],
        [2.4, 3.2, 4.2],
      );
      expect(
        [
          for (final z in const [-3.0, 0.0, 3.0]) _printed('weight', WhoChart.boys, 60, z),
        ],
        [12.4, 18.3, 27.9],
      );
      expect(
        [
          for (final z in const [-2.0, 0.0, 2.0]) _printed('length', WhoChart.girls, 24, z),
        ],
        [80.0, 86.4, 92.9],
      );
      expect(_printed('height', WhoChart.girls, 24, 0), 85.7, reason: 'height at 2 years is length less 0.7 cm');
      expect(_printed('height', WhoChart.boys, 60, 0), 110.0);
      expect(_printed('head', WhoChart.boys, 0, 0), 34.5);
      expect(_printed('head', WhoChart.girls, 60, 0), 49.9);
    });

    test('read between rows by straight lines; nothing outside them', () {
      final a = whoLms('weight', WhoChart.girls, 12 * _month)!;
      final b = whoLms('weight', WhoChart.girls, 13 * _month)!;
      final mid = whoLms('weight', WhoChart.girls, 12.5 * _month)!;
      expect(mid.m, closeTo((a.m + b.m) / 2, 1e-9));
      expect(mid.s, closeTo((a.s + b.s) / 2, 1e-9));
      expect(whoLms('weight', WhoChart.girls, -1), isNull);
      expect(whoLms('weight', WhoChart.girls, 61 * _month), isNull);
    });
  });

  group('GRF-03: z-scores with WHO’s rules', () {
    test('the median is 0; the table is named', () {
      final p = whoLms('weight', WhoChart.girls, 365)!;
      final z = whoZ(GrowthKind.weight, WhoChart.girls, 365, p.m)!;
      expect(z.z, closeTo(0, 1e-9));
      expect(z.table, 'weight');
      expect(GrowthWords.standard(WhoChart.girls, z.table), contains('WHO Child Growth Standards (2006), girls'));
    });

    test('a length taken standing before 2 years gains 0.7 cm; lying from 2 years loses it', () {
      final lying = whoZ(GrowthKind.length, WhoChart.boys, 400, 75, lying: true)!;
      final standing = whoZ(GrowthKind.length, WhoChart.boys, 400, 75, lying: false)!;
      expect((lying.table, lying.used, lying.note), ('length', 75.0, null));
      expect((standing.used, standing.note), (75.7, GrowthWords.addedLying));
      final older = whoZ(GrowthKind.length, WhoChart.boys, 900, 90, lying: true)!;
      expect((older.table, older.note), ('height', GrowthWords.tookStanding));
      expect(older.used, closeTo(89.3, 1e-9));
      expect(whoZ(GrowthKind.length, WhoChart.boys, 900, 90, lying: false)!.used, 90);
    });

    test('weight beyond ±3: the distance between 2 and 3 SD is the unit', () {
      final p = whoLms('weight', WhoChart.girls, 730)!;
      final y = p.at(3) + (p.at(3) - p.at(2));
      expect(whoZ(GrowthKind.weight, WhoChart.girls, 730, y)!.z, closeTo(4, 1e-9));
      final lo = p.at(-3) - (p.at(-2) - p.at(-3));
      expect(whoZ(GrowthKind.weight, WhoChart.girls, 730, lo)!.z, closeTo(-4, 1e-9));
    });

    test('a weight on days 1 to 5 says it sits between WHO’s weekly rows (S8-09)', () {
      // checked against WHO's by-day values (WHO's anthro 1.1.0, not shipped): up to 0.14 on days 1–5, under 0.05
      // from day 6, under 0.03 after day 13; head, length and height under 0.04 every day to 5 years
      for (final d in [1, 3, 5]) {
        expect(whoZ(GrowthKind.weight, WhoChart.girls, d, 3.0)!.note, GrowthWords.firstDays, reason: 'day $d');
      }
      for (final d in [0, 6, 7, 400]) {
        expect(whoZ(GrowthKind.weight, WhoChart.boys, d, 3.4)!.note, isNull, reason: 'day $d');
      }
      expect(whoZ(GrowthKind.head, WhoChart.boys, 3, 34)!.note, isNull);
    });

    test('nothing after 5 years or before birth', () {
      expect(whoZ(GrowthKind.weight, WhoChart.girls, whoLastDay + 1, 18), isNull);
      expect(whoZ(GrowthKind.weight, WhoChart.girls, -1, 3), isNull);
      expect(whoZ(GrowthKind.weight, WhoChart.girls, 30, 0), isNull);
    });
  });

  test('GRF-04: the record read from the tool’s entries', () {
    final born = DateTime.utc(2025, 6, 28);
    final rec = GrowthRecord.from([
      _e('c1', 'child', {'born_on': '2025-06-20', 'chart': 'boys'}, DateTime.utc(2025, 7, 1)),
      _e('c2', 'child', {'born_on': '2025-06-28', 'chart': 'girls'}, DateTime.utc(2025, 7, 2)),
      _e('m2', 'measure', {'weight_kg': 9.8, 'length_cm': 79.0, 'how': 'lying'}, DateTime.utc(2026, 12, 28, 6)),
      _e('m1', 'measure', {'weight_kg': 3.0}, DateTime.utc(2025, 6, 28, 6)),
      _e('m3', 'measure', {'weight_kg': 99.0}, DateTime.utc(2026, 12, 1, 6), struck: 'Typed wrong'),
      _e('d1', 'vaccine', {'name': 'BCG', 'from': 'card'}, DateTime.utc(2025, 6, 29, 6)),
      _e('d2', 'vaccine', {'name': 'MR, dose 1', 'from': 'here'}, DateTime.utc(2026, 3, 29, 6)),
    ]);
    expect((rec.child!.born, rec.child!.chart), (born, WhoChart.girls), reason: 'the latest date of birth wins');
    expect(rec.measures.map((m) => m.id), ['m1', 'm2'], reason: 'oldest first, the struck one apart');
    expect(rec.struck.single.reason, 'Typed wrong');
    expect(rec.doses.map((d) => d.name), ['MR, dose 1', 'BCG'], reason: 'newest first');
    expect(rec.doses.last.fromCard, isTrue);
    expect(rec.of(GrowthKind.length).single.id, 'm2');
    expect(rec.zOf(rec.measures.last, GrowthKind.weight)!.z, closeTo(-0.4, 0.1));
    expect(GrowthRecord.from(const []).zOf(rec.measures.first, GrowthKind.weight), isNull, reason: 'no birth date');
  });

  test('GRF-05: S8’s fields, as the server keeps them', () {
    final today = DateTime.utc(2026, 12, 28);
    for (final (kind, data) in <(String, Map<String, Object?>)>[
      ('child', {'born_on': '2025-06-28', 'chart': 'girls'}),
      ('measure', {'weight_kg': 9.8}),
      ('measure', {'length_cm': 79.0, 'how': 'standing', 'head_cm': 45.2}),
      ('vaccine', {'name': 'MR, dose 2', 'from': 'card'}),
    ]) {
      expect(growthEntryOk(kind, data, today), isTrue, reason: '$kind $data');
    }
    for (final (kind, data) in <(String, Map<String, Object?>)>[
      ('child', {'born_on': '2025-06-28'}),
      ('child', {'born_on': '2025-06-28', 'chart': 'girl'}),
      ('child', {'born_on': '2025-06-28', 'chart': 'girls', 'sex': 'F'}),
      ('child', {'born_on': '2026-12-29', 'chart': 'boys'}),
      ('child', {'born_on': '2006-12-01', 'chart': 'boys'}),
      ('child', {'born_on': '2025-02-30', 'chart': 'boys'}),
      ('measure', const {}),
      ('measure', {'how': 'lying'}),
      ('measure', {'length_cm': 70.0}),
      ('measure', {'length_cm': 70.0, 'how': 'sitting'}),
      ('measure', {'weight_kg': '9.8'}),
      ('measure', {'weight_kg': 0.2}),
      ('measure', {'head_cm': 71}),
      ('measure', {'weight_kg': 9.8, 'note': 'thin'}),
      ('vaccine', {'name': 'MR'}),
      ('vaccine', {'name': 'M', 'from': 'card'}),
      ('note', {'text': 'hello'}),
    ]) {
      expect(growthEntryOk(kind, data, today), isFalse, reason: '$kind $data');
    }
    expect(growthPrefsOk('S8', {'schedule': 'iap2023'}), isTrue);
    expect(growthPrefsOk('S8', const {}), isFalse, reason: 'a missing field is a no');
    expect(growthPrefsOk('S7', {'schedule': 'uip'}), isFalse);
  });

  test('GRF-06: the stand-in keeps the server’s rules', () async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 28, 5)), () async {
      final s = MemoryToolsService.growth();
      expect((await s.entries('myra', 'S8')).value!.length, 12);
      expect((await s.add('myra', 'S8', 'measure', {'weight_kg': 10.1}, clock.now())).ok, isTrue);
      expect((await s.add('myra', 'S8', 'measure', {'length_cm': 80.0}, clock.now())).word, 'field_invalid');
      expect(
        (await s.add('myra', 'S8', 'measure', {'weight_kg': 10.1}, clock.now().add(const Duration(days: 1)))).word,
        'field_invalid',
        reason: 'never in the future',
      );
      s.unseen.add('aarav');
      expect((await s.add('aarav', 'S8', 'measure', {'weight_kg': 10.1}, clock.now())).word, 'not_seen');
      expect((await s.note('myra', 'S7', 'Hi')).word, 'field_invalid');
      expect((await s.note('myra', 'S8', 'Please bring the card.')).ok, isTrue);
      expect((await s.note('myra', 'S8', 'Again')).word, 'too_soon');
      expect((await s.lastNote('myra', 'S8')).value!.at, clock.now());
      final id = (await s.entries('myra', 'S8')).value!.first.id;
      expect((await s.strike(id, 'no')).word, 'field_invalid');
      expect((await s.strike(id, 'Typed wrong')).ok, isTrue);
      expect((await s.strike(id, 'Typed wrong')).word, 'not_found', reason: 'struck once');
      await s.set('S8', false);
      expect((await s.add('myra', 'S8', 'measure', {'weight_kg': 10.1}, clock.now())).word, 'tool_off');
    });
  });

  test('GRF-07: the words name the table and judge nothing', () {
    expect(GrowthWords.z(-0.44), 'z\u00A0−0.4');
    expect(GrowthWords.z(1.25), 'z\u00A0+1.3');
    expect(GrowthWords.value(GrowthKind.weight, 9.80), '9.8\u00A0kg', reason: 'a number never parts from its unit');
    expect(GrowthWords.value(GrowthKind.head, 45.0), '45\u00A0cm');
    expect(GrowthWords.age(0), 'born today');
    expect(GrowthWords.age(10), '10 days');
    expect(GrowthWords.age(60), '8 weeks');
    expect(GrowthWords.age(548), '1 year 6 months');
    expect(GrowthWords.age(731), '2 years');
    final all = [
      GrowthWords.formula,
      GrowthWords.weightRule,
      GrowthWords.after5,
      GrowthWords.rule,
      GrowthWords.schedulePick,
      GrowthWords.uipSoon,
      GrowthWords.iapNot,
      GrowthWords.iapNotes,
      for (final r in iap2023) r.vaccines,
      GrowthWords.addedLying,
      GrowthWords.tookStanding,
      GrowthWords.firstDays,
      for (final t in ['weight', 'length', 'height', 'head']) GrowthWords.standard(WhoChart.boys, t),
    ].join(' ').toLowerCase();
    for (final w in ['underweight', 'overweight', 'normal', 'stunted', 'wasted', 'obese', 'healthy', 'abnormal']) {
      expect(all, isNot(contains(w)), reason: 'no word says what a z-score means');
    }
    for (final w in ['overdue', 'missed', 'late', 'behind']) {
      expect(all, isNot(contains(w)), reason: 'the timetable is read, never judged');
    }
  });

  group('GRF-08: IAP’s 2023 timetable (Indian Pediatrics, Feb 2024, Table I)', () {
    test('its 17 rows as printed, in its own order, its source named', () {
      expect(
        [for (final r in iap2023) r.age],
        [
          'Birth', '6 wk', '10 wk', '14 wk', '6 mo', '7 mo', '6-9 mo', '9 mo', '12 mo', '15 mo', '16-18 mo', //
          '18-19 mo', '4-6 y', '9-14 y', '10 y', '15-18 y', '16-18 y',
        ],
      );
      expect(iap2023.first.vaccines, 'BCG, OPV, Hepatitis B-1');
      expect(iap2023[1].vaccines, 'DTwP/DTaP-1, IPV-1, Hib-1, Hep B-2, Rotavirus-1, PCV-1');
      expect(iap2023Source, contains('Indian Pediatrics, 15 Feb 2024; 61:113–125'));
      for (final r in iap2023) {
        expect(r.vaccines, isNot(matches(RegExp('GSK|Gardasil|Menactra|Menveo'))), reason: 'no brand, only the table');
      }
    });

    test('completed weeks, months and years from the date of birth; a short month ends on its last day', () {
      expect(iapAfter(DateTime.utc(2025, 1, 31), 1, IapUnit.month), DateTime.utc(2025, 2, 28));
      expect(iapAfter(DateTime.utc(2025, 1, 31), 6, IapUnit.week), DateTime.utc(2025, 3, 14));
      expect(iapAfter(DateTime.utc(2024, 2, 29), 1, IapUnit.year), DateTime.utc(2025, 2, 28));
      expect(iapAfter(DateTime.utc(2025, 6, 28), 18, IapUnit.month), DateTime.utc(2026, 12, 28));
    });

    test('every row begun on the latest day, a range still open, and every row on the next day', () {
      final born = DateTime.utc(2025, 6, 28);
      String ages(List<IapRow> rs) => [for (final r in rs) r.age].join(' · ');
      var at = iapAt(born, born);
      expect((ages(at.now), ages(at.next)), ('Birth', '6 wk'));
      at = iapAt(born, DateTime.utc(2026, 1, 12));
      expect((ages(at.now), ages(at.next)), ('6 mo · 6-9 mo', '7 mo'), reason: 'two rows begin the same day');
      at = iapAt(born, DateTime.utc(2026, 2, 28));
      expect((ages(at.now), ages(at.next)), ('7 mo · 6-9 mo', '9 mo'), reason: 'a range stays until it ends');
      at = iapAt(born, DateTime.utc(2026, 12, 28));
      expect((ages(at.now), ages(at.next)), ('18-19 mo', '4-6 y'), reason: '16-18 mo ended today');
      at = iapAt(born, DateTime.utc(2045, 6, 28));
      expect(at.next, isEmpty);
    });
  });
}
