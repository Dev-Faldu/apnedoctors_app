// An ambulance tells the ER it's coming (deep 14 A2 "the hospital alerted", deep 15 OS15;
// `20261225150000_ambulance_er_ahead`, AE-01 … AE-10): every call names a deployed function with exactly its arguments,
// what the server sends is read as sent, and the memory services keep the server's rules: the crew picks a hospital on
// ApneDoctors OS only once they're with the person, with their own note and minutes; the ER's clinical people say
// they're ready once; the desk or the clinical people put them on the board, which takes them off the list.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:apnedoctors/features/partners/ambulance.dart';
import 'package:apnedoctors/features/partners/ambulance_memory.dart';
import 'package:apnedoctors/screens/apnedoctors_os/os1_hospital.dart' show OsErWords, osClinical;

/// Every public function the migrations create, with its parameter names (the last definition wins).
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

const _note = 'Fell from a scooter, awake, cut on the forehead';

void main() {
  test('AEF-01 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Set<String>)>[];
    final svc = SupabaseAmbulanceService.withRpc((fn, params) async {
      sent.add((fn, {...?params?.keys}));
      return switch (fn) {
        'ambulance_hospitals' => [
          {'id': 'h1', 'name': 'Sahyog Hospital', 'city': 'Ahmedabad'},
        ],
        'ambulance_to_er' => 'Sahyog Hospital',
        _ => true,
      };
    });
    final hs = (await svc.hospitals('o')).value!;
    expect((hs.single.id, hs.single.name, hs.single.city), ('h1', 'Sahyog Hospital', 'Ahmedabad'));
    expect((await svc.toEr('r', 'h1', _note, null, 12)).value, 'Sahyog Hospital');
    expect(sent, hasLength(2));
    for (final (fn, params) in sent) {
      expect(fns[fn], params, reason: fn);
    }
    // the ER's side: the list read with the hospital, and its two steps
    expect(fns['hos_er_ahead'], {'p_org'});
    for (final w in [OsWork.erReady('r'), OsWork.erReceive('r', 2, name: 'Mohan Patel', age: 50)]) {
      expect(fns[w.fn], {if (w.org) 'p_org', ...w.params.keys}, reason: w.fn);
    }
  });

  test('AEF-02 what the server sends is read as sent: the job, the person, the ER (the desk gets no note)', () {
    final j = AmbJob.from({
      'id': 'r1',
      'for_name': 'Priya Sharma',
      'lat': 23.03,
      'lng': 72.53,
      'status': 'to_hospital',
      'hospital': 'Sahyog Hospital',
      'requested_at': '2026-12-25T04:00:00Z',
      'er_told': true,
      'er_note': _note,
      'er_age': 50,
      'er_minutes': 12,
      'er_seen_at': '2026-12-25T04:20:00Z',
    });
    expect((j.erTold, j.erNote, j.erAge, j.erMinutes), (true, _note, 50, 12));
    expect(j.erSeenAt, DateTime.utc(2026, 12, 25, 4, 20));
    expect(j.erReceivedAt, isNull);
    expect(AmbJob.from({'id': 'r2', 'status': 'arrived'}).erTold, isFalse, reason: 'an older server says nothing');
    final m = MyAmb.from({
      'id': 'r1',
      'status': 'to_hospital',
      'requested_at': '2026-12-25T04:00:00Z',
      'er_told': true,
      'er_seen_at': '2026-12-25T04:20:00Z',
    });
    expect((m.erTold, m.erSeenAt), (true, DateTime.utc(2026, 12, 25, 4, 20)));
    final now = DateTime(2026, 12, 25, 10, 30);
    final er = osAmbulanceFrom({
      'id': 'r1',
      'service': 'Jeevan Ambulance',
      'vehicle_reg': 'GJ 01 AB 1234',
      'vehicle_kind': 'als',
      'crew_name': 'Ramesh',
      'name': 'Mohan Patel',
      'age': 50,
      'note': _note,
      'minutes': 12,
      'due_at': now.add(const Duration(minutes: 8)).toUtc().toIso8601String(),
      'wants': 'als',
      'card_shared': true,
      'card': {
        'blood_group': 'O+',
        'allergies': ['Penicillin'],
        'conditions': <String>[],
      },
    }, now);
    expect(
      (er.service, er.vehicle, er.kind, er.crew, er.name, er.age, er.note),
      ('Jeevan Ambulance', 'GJ 01 AB 1234', 'Advanced life support', 'Ramesh', 'Mohan Patel', 50, _note),
    );
    expect(er.minutesFrom(now), 8);
    expect(er.card?.blood, 'O+');
    expect(er.card?.allergies, ['Penicillin']);
    expect(er.als, isTrue);
    final desk = osAmbulanceFrom({
      'id': 'r1',
      'service': 'Jeevan Ambulance',
      'name': 'Mohan Patel',
      'card_shared': true,
    }, now);
    expect((desk.note, desk.card, desk.cardShared), (null, null, true));
    final h = osHospitalFrom(
      {'role': 'er', 'name': 'Sahyog Hospital'},
      ahead: [
        {'id': 'r1', 'service': 'Jeevan Ambulance', 'name': 'Mohan Patel'},
      ],
    );
    expect(h.ambulances.single.name, 'Mohan Patel');
  });

  test(
    'AEF-03 the crew picks a hospital on ApneDoctors OS only once with them, with a note and their minutes',
    () async {
      final s = MemoryAmbulanceService.sample(me: 'u-kiran');
      final hs = (await s.hospitals(MemoryAmbulanceService.org)).value!;
      expect([for (final h in hs) h.city], ['Ahmedabad', 'Ahmedabad', 'Vadodara'], reason: 'their own city first');
      expect(
        [for (final h in hs.take(2)) h.name],
        ['Narmada City Hospital', 'Sahyog Hospital'],
        reason: 'then by name',
      );
      expect((await s.hospitals('o-other')).word, 'not_in_org');
      // ar-1 is still asking: not with them yet
      expect((await s.toEr('ar-1', 'h-sahyog', _note, 50, 12)).word, 'not_found');
      expect((await s.toEr('ar-3', 'h-elsewhere', _note, 50, 12)).word, 'hospital_unknown');
      expect((await s.toEr('ar-3', 'h-sahyog', ' ', 50, 12)).word, 'field_invalid:note');
      expect((await s.toEr('ar-3', 'h-sahyog', _note, 50, 0)).word, 'field_invalid:minutes');
      expect((await s.toEr('ar-3', 'h-sahyog', _note, 130, 12)).word, 'field_invalid:age');
      expect((await s.toEr('ar-3', 'h-sahyog', '  Fell   from a scooter ', null, 12)).value, 'Sahyog Hospital');
      final j = (await s.job('ar-3')).value!;
      expect(
        (j.status, j.hospital, j.erTold, j.erNote, j.erAge, j.erMinutes),
        (AmbStatus.toHospital, 'Sahyog Hospital', true, 'Fell from a scooter', null, 12),
      );
      expect((await s.toEr('ar-3', 'h-sahyog', _note, 50, 12)).word, 'not_arrived', reason: 'once');
      // typed by name: nobody is told
      final t = MemoryAmbulanceService.sample(me: 'u-kiran');
      expect((await t.step('ar-3', 'to_hospital', hospital: 'Civil Hospital')).ok, isTrue);
      expect((await t.job('ar-3')).value!.erTold, isFalse);
      // the person sees their ER was told, and when it said it's ready
      final p = MemoryAmbulanceService.sample()..patientRequest(AmbStatus.toHospital, er: true);
      final mine = (await p.mine()).value!;
      expect((mine.erTold, mine.hospital), (true, 'Sahyog Hospital'));
      expect(mine.erSeenAt, isNotNull);
    },
  );

  test(
    'AEF-04 the ER: ready only by its clinical people and once; on the board by the desk too, off the list',
    () async {
      final desk = MemoryApneDoctorsOsService(role: OsRole.reception);
      var h = (await desk.hospital()).value!;
      final id = h.ambulances.single.id;
      expect((await desk.work(OsWork.erReady(id))).word, 'not_your_part');
      expect((await MemoryApneDoctorsOsService(role: OsRole.lab).work(OsWork.erReceive(id, 2))).word, 'not_your_part');
      final nurse = MemoryApneDoctorsOsService(role: OsRole.nurse);
      expect((await nurse.work(OsWork.erReady(id))).ok, isTrue);
      h = (await nurse.hospital()).value!;
      final first = h.ambulances.single.seenAt;
      expect(h.ambulances.single.seenBy, MemoryApneDoctorsOsService.nameFor(OsRole.nurse));
      expect((await nurse.work(OsWork.erReady(id))).ok, isTrue);
      expect(h.ambulances.single.seenAt, first, reason: 'the first time stays');
      expect((await nurse.work(OsWork.erReceive(id, 9))).word, 'field_invalid');
      expect((await desk.work(OsWork.erReceive(id, 2))).ok, isTrue);
      h = (await desk.hospital()).value!;
      expect(h.ambulances, isEmpty);
      final e = h.er.firstWhere((x) => x.name == 'Mohan Patel');
      expect((e.age, e.level, e.words), (50, 2, 'Fell from a scooter, awake, cut on the forehead, bleeding stopped'));
      expect((await desk.work(OsWork.erReceive(id, 2))).word, 'already_received');
    },
  );

  test('AEF-05 no age from the crew: the ER types it; the words count and gate', () async {
    final er = MemoryApneDoctorsOsService(role: OsRole.er);
    final h = (await er.hospital()).value!;
    final a = h.ambulances.single;
    h.ambulances[0] = OsAmbulanceIn(id: a.id, service: a.service, name: 'Mohan Patel', dueAt: a.dueAt, note: a.note);
    expect((await er.work(OsWork.erReceive(a.id, 3))).word, 'field_invalid');
    expect((await er.work(OsWork.erReceive(a.id, 3, name: ' Mohan  K. Patel ', age: 52))).ok, isTrue);
    expect(h.er.where((x) => x.name == 'Mohan K. Patel' && x.age == 52 && x.level == 3), hasLength(1));
    expect(
      [OsErWords.count(0), OsErWords.count(1), OsErWords.count(2)],
      ['No ambulance on the way', '1 ambulance on the way', '2 ambulances on the way'],
    );
    final now = DateTime(2026, 12, 25, 10, 30);
    final soon = OsAmbulanceIn(
      id: 'x',
      service: 'Jeevan Ambulance',
      name: 'Ravi',
      dueAt: now.add(const Duration(minutes: 8)),
    );
    expect(OsErWords.coming(soon, now), 'Jeevan Ambulance, about 8 min away');
    final late = OsAmbulanceIn(
      id: 'y',
      service: 'Jeevan Ambulance',
      name: 'Ravi',
      dueAt: now.subtract(const Duration(minutes: 2)),
    );
    expect((OsErWords.coming(late, now), OsErWords.due(late, now)), ('Jeevan Ambulance, due now', 'Due now'));
    expect(
      [
        for (final r in OsRole.values)
          if (osClinical(r)) r,
      ],
      [OsRole.admin, OsRole.doctor, OsRole.nurse, OsRole.er],
    );
  });
}
