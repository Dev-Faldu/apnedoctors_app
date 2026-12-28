// CT, care threads: worked out on the phone from the account's own visits, plans and messages, with what the person
// chose kept on the server (20261228160000_care_threads). CTF-01: every call names a deployed function with exactly
// its arguments.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/companion/threads.dart';
import 'package:apnedoctors/features/pad/rx.dart' show RunningPlan;

final _now = DateTime.utc(2026, 12, 28, 6);
const _rao = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _desai = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _ba = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';

Visit _visit(
  String id, {
  String doctor = _rao,
  String name = 'Asha Rao',
  int days = 0,
  VisitStatus status = VisitStatus.done,
  String? person,
  String who = 'Priya Shah',
}) {
  final at = _now.add(Duration(days: days));
  return Visit(
    id: id,
    token: 7,
    startsAt: at,
    endsAt: at.add(const Duration(minutes: 15)),
    personId: person,
    forSelf: person == null,
    visitorName: who,
    feeRupees: 500,
    status: status,
    doctor: VisitDoctor(id: doctor, fullName: name),
    place: const PlaceInfo(id: 'p', name: 'Rao Clinic'),
  );
}

void main() {
  test('CTF-01: every call names a deployed function with exactly its arguments', () async {
    final calls = <(String, Map<String, Object?>)>[];
    final s = SupabaseCompanionService.withRpc((fn, params) async {
      calls.add((fn, params));
      return fn == 'my_care_threads' ? const <Object?>[] : null;
    });
    await s.threadPicks();
    await s.threadName('doctor:$_rao', 'My skin');
    await s.threadClose('doctor:$_rao', closed: true);
    await s.threadMerge('doctor:$_rao', 'doctor:$_desai');
    final sql = File('../../supabase/migrations/20261228160000_care_threads.sql').readAsStringSync();
    for (final (fn, params) in calls) {
      final m = RegExp('create function public\\.$fn\\(([^)]*)\\)').firstMatch(sql);
      expect(m, isNotNull, reason: '$fn is deployed');
      final args = [
        for (final a in m!.group(1)!.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty)) a.split(' ').first,
      ];
      expect(params.keys.toList(), args, reason: fn);
    }
    expect(calls.map((c) => c.$1), ['my_care_threads', 'care_thread_name', 'care_thread_close', 'care_thread_merge']);
  });

  test('CTF-02: one thread a doctor and one a person they manage, named by who, never a condition', () {
    final t = careThreads(
      now: _now,
      visits: [
        _visit('v1', days: -12),
        _visit('v2', days: 1, status: VisitStatus.booked),
        _visit('v3', doctor: _desai, name: 'Dr Rahul Desai', days: -40),
        _visit('v4', days: -5, person: _ba, who: 'Savitaben Shah'),
      ],
    );
    expect(t.map((t) => t.key), ['doctor:$_rao', 'person:$_ba', 'doctor:$_desai'], reason: 'the next step first');
    expect(t.map((t) => t.shown), [
      'With Dr Asha Rao',
      'Savitaben’s care',
      'With Dr Rahul Desai',
    ], reason: 'Dr once, however the record writes it');
    expect(t.first.next.single.title, 'Token 7 with Dr Asha Rao');
    expect(t.first.timeline.single.line, contains('Seen'));
    expect(t[1].whose, 'Savitaben Shah');
    expect(t[1].isPerson, isTrue, reason: 'Ba’s visit with Dr Rao is in Ba’s thread, not Priya’s');
  });

  test('CTF-03: their name wins; closed sinks; a visit booked since opens it again', () {
    final visits = [_visit('v1', days: -12), _visit('v3', doctor: _desai, name: 'Rahul Desai', days: -40)];
    var t = careThreads(
      now: _now,
      visits: visits,
      picks: [
        ThreadPick(key: 'doctor:$_desai', closedAt: _now.subtract(const Duration(days: 30))),
        const ThreadPick(key: 'doctor:$_rao', name: 'My skin'),
      ],
    );
    expect((t.first.shown, t.first.ownName), ('My skin', 'With Dr Asha Rao'));
    expect((t.last.key, t.last.closed), ('doctor:$_desai', true));
    t = careThreads(
      now: _now,
      visits: [
        ...visits,
        _visit('v5', doctor: _desai, name: 'Rahul Desai', days: 2, status: VisitStatus.booked),
      ],
      picks: [ThreadPick(key: 'doctor:$_desai', closedAt: _now.subtract(const Duration(days: 30)))],
    );
    expect(t.firstWhere((t) => t.key == 'doctor:$_desai').closed, isFalse, reason: 'a new visit opens it again');
  });

  test('CTF-04: a merged thread folds into the one it was put with; plans and a reply land in their thread', () {
    final t = careThreads(
      now: _now,
      visits: [
        _visit('v1', days: -12),
        _visit('v3', doctor: _desai, name: 'Rahul Desai', days: -40),
      ],
      plans: [RunningPlan(visitId: 'v1', signedAt: _now.subtract(const Duration(days: 12)), doctor: 'Asha Rao')],
      messages: [
        MsgDoctor(
          id: _rao,
          name: 'Asha Rao',
          takes: true,
          replyHours: 48,
          last: Msg(fromDoctor: true, text: 'Take it after food.', at: _now.subtract(const Duration(hours: 2))),
          unread: 1,
        ),
      ],
      picks: [const ThreadPick(key: 'doctor:$_desai', mergedInto: 'doctor:$_rao')],
    );
    expect(t.single.key, 'doctor:$_rao');
    expect(t.single.merged, ['doctor:$_desai']);
    expect(t.single.with_, ['Dr Asha Rao · Rao Clinic', 'Dr Rahul Desai · Rao Clinic']);
    expect(t.single.next.single.title, 'Dr Asha Rao replied', reason: 'an unread reply is what comes next');
    expect(t.single.timeline.map((e) => e.kind), [ThreadEventKind.visit, ThreadEventKind.plan, ThreadEventKind.visit]);
    expect(t.single.timeline[1].title, 'Plan signed by Dr Asha Rao');
  });

  test('CTF-05: read as the server sends it; nothing invented', () {
    final p = ThreadPick.list([
      {'key': 'doctor:$_rao', 'name': 'My skin', 'closed_at': null, 'merged_into': null},
      {'key': 'person:$_ba', 'name': null, 'closed_at': '2026-12-01T10:00:00Z', 'merged_into': null},
      {'nope': 1},
    ]);
    expect(p.length, 2);
    expect((p.first.name, p.last.closedAt), ('My skin', DateTime.utc(2026, 12, 1, 10)));
    expect(careThreads(now: _now), isEmpty, reason: 'no visits, no threads');
    for (final w in [
      ThreadWords.title,
      ThreadWords.lede,
      ThreadWords.noneTitle,
      ThreadWords.none,
      ThreadWords.private,
    ]) {
      expect(w.toLowerCase(), isNot(contains('her space')));
    }
  });
}
