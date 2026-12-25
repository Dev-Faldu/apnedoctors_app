// OPD tokens and queues, the patient's side and the hospital's (OPD-L01 … OPD-L06): `my_opd_tokens` and `hos_opd_work`
// mapped as the server sends them, every call naming a deployed function with exactly its arguments, the slip's code
// typed any way, and the in-memory services keeping the server's rules (HOP-02 … HOP-10).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:apnedoctors/features/opd/opd.dart';
import 'package:apnedoctors/screens/patient/p3_opd_live.dart';

Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {for (final p in RegExp(r'\b(p_\w+)').allMatches(m[2]!)) p[1]!};
    }
  }
  return out;
}

Map<String, dynamic> _token({Map<String, dynamic>? move}) => {
  'id': 't-1',
  'token': 20,
  'day': '2026-12-25',
  'status': 'waiting',
  'name': 'Pooja Patel',
  'hospital': 'Sabarmati Care Hospital',
  'city': 'Ahmedabad',
  'doctor': 'Dr Karan Shah',
  'department': 'General medicine',
  'room': 'Room 5',
  'minutes_each': 8,
  'now_seeing': 7,
  'ahead': 13,
  'wait_minutes': 104,
  'moved_from': null,
  'as_of': '2026-12-25T05:00:00Z',
  'beads': [
    {'token': 7, 'state': 'now'},
    {'token': 20, 'state': 'you'},
  ],
  'move': move,
};

void main() {
  test('OPD-L01 the token as my_opd_tokens sends it: place, beads and an open move; never more', () {
    final t = OpdToken.from(
      _token(
        move: {
          'id': 'mv-1',
          'state': 'asked',
          'to': 'Dr Anjali Mehta',
          'room': 'Room 4',
          'minutes_now': 104,
          'minutes_then': 24,
        },
      ),
    );
    expect(
      (t.token, t.doctor, t.room, t.nowSeeing, t.ahead, t.waitMinutes),
      (20, 'Dr Karan Shah', 'Room 5', 7, 13, 104),
    );
    expect([for (final b in t.beads) (b.token, b.state)], [(7, 'now'), (20, 'you')]);
    expect((t.move!.to, t.move!.minutesThen, t.move!.asked), ('Dr Anjali Mehta', 24, true));
    expect(t.open, isTrue);
    expect(OpdToken.from(_token()).move, isNull);
    expect(OpdCopy.sooner(t.move!), 'Dr Anjali Mehta can see you in about 24 min instead of 1 h 44 min.');
    expect(OpdCopy.ahead(0, 0), 'You’re next.');
    expect(OpdCopy.ahead(13, 104), '13 ahead of you, about 1 h 44 min.');
  });

  test('OPD-L02 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Set<String>)>[];
    final svc = SupabaseOpdService.withRpc((fn, params) async {
      sent.add((fn, {...?params?.keys}));
      return switch (fn) {
        'my_opd_tokens' => <Object>[],
        'opd_join' => 't-1',
        'opd_preview' => {'hospital': 'H', 'doctor': 'D', 'token': 1, 'status': 'waiting', 'yours': false},
        _ => true,
      };
    });
    await svc.preview('k7m 2qp');
    await svc.join('K7M2QP');
    await svc.mine();
    await svc.answer('mv', yes: false);
    await svc.leave('t');
    expect(sent, hasLength(5));
    for (final (fn, params) in sent) {
      expect(fns[fn], params, reason: fn);
    }
    // the desk's token, and OPD today
    expect(fns['hos_opd_token'], {'p_org', 'p_doctor', 'p_name', 'p_age', 'p_words'});
    expect(fns['hos_opd_work'], {'p_org'});
  });

  test('OPD-L03 a slip’s code typed any way; who asks, never the name, before any yes', () async {
    expect(opdCodeOf('k7m 2qp'), 'K7M2QP');
    expect(opdCodeOf(' K7M-2QP '), 'K7M2QP');
    final s = MemoryOpdService();
    expect((await s.preview('zzzzzz')).word, 'code_wrong');
    final p = (await s.preview('k7m-2qp')).value!;
    expect((p.hospital, p.doctor, p.token, p.yours), ('Sahyog Hospital', 'Dr Karan Shah', 20, false));
    expect((await MemoryOpdService(usedElsewhere: true).preview('K7M2QP')).word, 'code_used');
    expect(OpdCopy.refusal('code_used'), contains('another phone'));
  });

  test('OPD-L04 the patient says yes once; a no takes the ask away and keeps the place; leaving unlinks', () async {
    final s = MemoryOpdService.sample();
    final t = (await s.mine()).value!.single;
    expect(t.move!.asked, isTrue);
    expect((await s.answer('mv-1', yes: true)).ok, isTrue);
    expect((await s.mine()).value!.single.move!.state, 'patient_yes');
    expect((await s.answer('mv-1', yes: false)).word, 'already_answered');
    final n = MemoryOpdService.sample();
    expect((await n.answer('mv-1', yes: false)).ok, isTrue);
    final kept = (await n.mine()).value!.single;
    expect((kept.move, kept.token, kept.doctor), (null, 20, 'Dr Karan Shah'));
    expect((await n.leave('opd-1')).ok, isTrue);
    expect((await n.mine()).value, isEmpty);
  });

  test('OPD-L05 OPD today as hos_opd_work sends it; null: no OPD part, never a sample', () {
    final h = sampleHospital(OsRole.reception);
    opdInto(h, {
      'departments': [
        {'id': 'd1', 'name': 'General medicine'},
      ],
      'doctors': [
        {
          'id': 'q1',
          'name': 'Dr Karan Shah',
          'department': 'd1',
          'department_name': 'General medicine',
          'minutes': 8,
          'room': 'Room 5',
          'paused': false,
          'mine': false,
          'waiting': 2,
          'now_seeing': 7,
          'seen': 6,
        },
      ],
      'tokens': [
        {
          'id': 't1',
          'doctor': 'q1',
          'token': 8,
          'name': 'Ravi Kumar',
          'age': 42,
          'words': 'Fever since Monday',
          'status': 'waiting',
          'on_phone': true,
          'code': 'K7M2QP',
          'ahead': 1,
        },
      ],
      'moves': [
        {
          'id': 'mv1',
          'token_id': 't1',
          'token': 8,
          'patient': 'Ravi Kumar',
          'from': 'Dr Karan Shah',
          'to': 'Dr Anjali Mehta',
          'to_doctor': 'q2',
          'minutes_now': 8,
          'minutes_then': 0,
          'state': 'patient_yes',
          'on_phone': true,
          'patient_by': 'phone',
          'mine': false,
        },
      ],
      'suggestions': <Object>[],
    });
    expect(h.opd, isTrue);
    expect([for (final d in h.opdDepts) (d.id, d.name)], [('d1', 'General medicine')]);
    final q = h.queues.single;
    expect(
      (q.id, q.doctor, q.waiting, q.waitMinutes, q.nowSeeing, q.room),
      ('q1', 'Dr Karan Shah', 2, 16, 7, 'Room 5'),
    );
    final t = h.tokens.single;
    expect(
      (t.number, t.state, t.onPhone, t.code, t.words, t.doctor),
      (8, 'Waiting', true, 'K7M2QP', 'Fever since Monday', 'Dr Karan Shah'),
    );
    expect((h.moves.single.state, h.moves.single.patientBy), (MoveState.patientYes, 'phone'));
    opdInto(h, null);
    expect(h.opd, isFalse);
    expect([...h.queues, ...h.tokens, ...h.moves], isEmpty);
  });

  test('OPD-L06 the desk gives the next number with a slip code; only the doctor moves their own queue', () async {
    final desk = MemoryApneDoctorsOsService(role: OsRole.reception);
    final h = (await desk.hospital()).value!;
    final slip = (await desk.opdToken('q2', name: 'Hasmukh Modi', age: 61, words: 'Cough for a week')).value!;
    expect((slip.token, slip.doctor, slip.room, slip.ahead), (12, 'Dr Anjali Mehta', 'Room 4', 3));
    expect(slip.code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{6}$')));
    expect((await desk.opdToken('q2', name: 'R')).word, 'field_invalid');
    expect((await desk.work(OsWork.opdStep(slip.id, 'in_room'))).word, 'not_your_part');
    expect((await desk.work(OsWork.opdStep(slip.id, 'called'))).ok, isTrue);
    expect((await desk.work(OsWork.opdStep(slip.id, 'missed'))).ok, isTrue);
    expect((await desk.work(OsWork.opdStep(slip.id, 'waiting'))).ok, isTrue);
    expect(h.tokens.firstWhere((t) => t.id == slip.id).words, 'Cough for a week');
    final lab = MemoryApneDoctorsOsService(role: OsRole.lab);
    expect((await lab.hospital()).value!.opd, isFalse);
    expect((await lab.opdToken('q2', name: 'Hasmukh Modi')).word, 'not_your_part');
    final doctor = MemoryApneDoctorsOsService(role: OsRole.doctor);
    final d = (await doctor.hospital()).value!;
    expect((await doctor.work(OsWork.opdStep('t-q1-8', 'called'))).word, 'not_your_queue');
    expect((await doctor.work(OsWork.opdStep('t-q2-10', 'seen'))).word, 'step_invalid');
    expect((await doctor.work(OsWork.opdStep('t-q2-10', 'called'))).ok, isTrue);
    expect(d.tokens.firstWhere((t) => t.id == 't-q1-8').words, isNull, reason: 'why they came is their own doctor’s');
    expect(d.tokens.firstWhere((t) => t.id == 't-q2-10').code, isNull, reason: 'the slip’s code is the desk’s');
  });
}
