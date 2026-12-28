// S3 and the specialty tools (20261229090000_pro_tools). TLF-01: every call names a deployed function with exactly its
// arguments. TLF-02: read as the server sends it. TLF-03: the catalogue on the phone is the server's, tool for tool.
// TLF-04: the stand-in keeps the server's rules. TLF-05: the words.

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apnedoctors/features/pro/tools.dart';

final _sql = File('../../supabase/migrations/20261229090000_pro_tools.sql').readAsStringSync();

void main() {
  test('TLF-01: every call names a deployed function with exactly its arguments', () async {
    final calls = <(String, Map<String, Object?>)>[];
    final s = SupabaseToolsService.withRpc((fn, params) async {
      calls.add((fn, params ?? const {}));
      return switch (fn) {
        'my_pro_tools' => {'speciality': 'General medicine', 'approved': true, 'tools': const <Object?>[]},
        'pro_tool_entries' || 'doctor_reviews' || 'my_free_tokens' => const <Object?>[],
        'pro_tool_add' => 'entry-1',
        'doctor_review_remind' => '2026-12-28T05:12:00+00:00',
        _ => null,
      };
    });
    await s.mine();
    await s.set('S7', false);
    await s.setPrefs('S8', {'schedule': 'iap'});
    await s.entries('key', 'S6');
    final added = await s.add('key', 'S6', 'rom', {'deg': 142}, DateTime.utc(2026, 12, 28, 5));
    await s.strike('entry-1', 'Wrong patient');
    await s.reviews();
    final sent = await s.remind('key', 'Namaste Kamla');
    await s.freeTokens();

    for (final (fn, params) in calls) {
      final m = RegExp('create function public\\.$fn\\(([^)]*)\\)').firstMatch(_sql);
      expect(m, isNotNull, reason: '$fn is deployed');
      final args = [
        for (final a in m!.group(1)!.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty)) a.split(' ').first,
      ];
      expect(params.keys.toList(), args, reason: fn);
    }
    expect(calls.map((c) => c.$1), [
      'my_pro_tools',
      'pro_tool_set',
      'pro_tool_prefs_set',
      'pro_tool_entries',
      'pro_tool_add',
      'pro_tool_strike',
      'doctor_reviews',
      'doctor_review_remind',
      'my_free_tokens',
    ]);
    expect(added.value, 'entry-1');
    expect(calls.firstWhere((c) => c.$1 == 'pro_tool_add').$2['p_at'], '2026-12-28T05:00:00.000Z', reason: 'UTC');
    expect(sent.value, DateTime.utc(2026, 12, 28, 5, 12).toLocal());
  });

  test('TLF-02: read as the server sends it', () {
    final t = ProTools.from({
      'speciality': 'Paediatrics',
      'approved': false,
      'tools': [
        {'tool': 'S7', 'own': false, 'on': true, 'prefs': null},
        {
          'tool': 'S8',
          'own': true,
          'on': false,
          'prefs': {'schedule': 'iap'},
        },
        {'tool': 'S99', 'own': true, 'on': true},
      ],
    });
    expect((t.speciality, t.approved), ('Paediatrics', false));
    expect(t.tools.map((x) => x.info.id), ['S7', 'S8'], reason: 'a tool the phone doesn’t know is left out');
    expect(t.own.single.info.id, 'S8');
    expect(t.added.single.info.id, 'S7');
    expect(t.isOn('S8'), isFalse);
    expect(t.tools[1].prefs, {'schedule': 'iap'});
    expect(t.withTool('S8', true).isOn('S8'), isTrue);

    final r = ReviewItem.from({
      'key': 'k',
      'name': 'Kamla Devi',
      'age': 67,
      'state': 'past',
      'review_days': 90,
      'set_on': '2026-08-17',
      'review_on': '2026-11-15',
      'later_day': null,
      'reminded_at': '2026-11-24T05:00:00+00:00',
    })!;
    expect(
      (r.state, r.reviewDays, r.setOn, r.reviewOn),
      (ReviewState.past, 90, DateTime.utc(2026, 8, 17), DateTime.utc(2026, 11, 15)),
    );
    expect(r.remindedAt, DateTime.utc(2026, 11, 24, 5).toLocal());
    expect(ReviewItem.from({'key': 'k'}), isNull);

    final e = ToolEntry.from({
      'id': 'e1',
      'kind': 'rom',
      'data': {'deg': 142},
      'at': '2026-12-01T05:00:00+00:00',
      'made_at': '2026-12-01T05:01:00+00:00',
      'struck_at': '2026-12-02T05:00:00+00:00',
      'struck_reason': 'Wrong joint',
    })!;
    expect((e.kind, e.data['deg'], e.struck, e.struckReason), ('rom', 142, true, 'Wrong joint'));
    expect(FreeToken.from({'token': 9, 'at': '2026-12-29T05:40:00+00:00'})!.token, 9);
  });

  test('TLF-03: the catalogue on the phone is the server’s, tool for tool', () {
    final rows = RegExp(r"\('(S\d+)', '\{([^}]*)\}'\)").allMatches(_sql);
    final server = {for (final m in rows) m.group(1)!: m.group(2)!.split(',')};
    expect(server.length, 39);
    expect(toolSpecialties, server);
    expect(toolCatalogue.map((t) => t.id).toList(), server.keys.toList(), reason: 'the plan’s order of IDs');
    for (final t in toolCatalogue) {
      expect(toolSpecialties[t.id], contains(t.specialty.toLowerCase()), reason: t.id);
    }
  });

  test('TLF-04: the stand-in keeps the server’s rules', () async {
    await withClock(Clock.fixed(DateTime(2026, 12, 28, 10)), () async {
      final s = MemoryToolsService.sample();
      final mine = (await s.mine()).value!;
      expect(mine.on.map((t) => t.info.id), ['S7'], reason: 'general medicine starts S7 alone');
      await s.set('S7', false);
      expect((await s.remind('kamla', 'Hello')).word, 'tool_off');
      await s.set('S7', true);
      await s.set('S11', true);
      expect((await s.mine()).value!.added.single.info.id, 'S11');
      expect((await s.remind('kamla', '  ')).word, 'field_invalid');
      expect((await s.remind('kamla', 'Namaste Kamla')).ok, isTrue);
      expect((await s.remind('kamla', 'Again')).word, 'too_soon', reason: 'once in three days');
      expect((await s.remind('arvind', 'Arvind')).ok, isTrue, reason: 'reminded 13 days ago');
      expect((await s.remind('ananya', 'Ananya')).word, 'not_due', reason: 'booked since');
      expect((await s.remind('nobody', 'Hi')).word, 'not_your_patient');
      expect(s.sent.map((x) => x.$1), ['kamla', 'arvind']);
      final order = (await s.reviews()).value!.map((r) => r.state).toList();
      expect(order, [
        ReviewState.past,
        ReviewState.past,
        ReviewState.upcoming,
        ReviewState.closed,
      ], reason: 'past first');
      expect((await s.add('k', 'S6', 'rom', const {}, DateTime(2026))).word, 'tool_off', reason: 'the server’s order');
      await s.set('S6', true);
      expect(
        (await s.add('k', 'S6', 'rom', const {}, DateTime(2026))).word,
        'field_invalid',
        reason: 'nothing kept that a tool doesn’t name',
      );
      s.approved = false;
      expect((await s.reviews()).word, 'not_a_verified_doctor');
    });
  });

  test('TLF-05: the words', () {
    expect(ToolWords.seeAgain(90), 'See again in 3 months');
    expect(ToolWords.seeAgain(30), 'See again in 1 month');
    expect(ToolWords.seeAgain(14), 'See again in 2 weeks');
    expect(ToolWords.seeAgain(7), 'See again in 1 week');
    expect(ToolWords.seeAgain(10), 'See again in 10 days');
    expect(ToolWords.seeAgain(1), 'See again in 1 day');
    for (final w in ['tool_off', 'not_your_patient', 'not_seen', 'not_due', 'too_soon', 'field_invalid', 'off', null]) {
      expect(ToolWords.refusal(w), isNot(contains('_')), reason: '$w is said in words');
    }
    expect(ToolWords.forSpecialty('General medicine'), 'For general medicine');
    expect(ToolWords.forSpecialty(null), 'For your practice');
  });
}
