// Ambulances on the phone (deep 14: A1 a request from SOS, A2 on the way): what the server sends read as sent, and the
// memory service keeping the deployed migration's rules (`20261224200000_ambulance`, AM-01–AM-10): a request offered
// only to free vehicles on duty within 30 km, with how far and what's needed and nothing about who; the first to take it
// with their own estimate; advanced life support only to an ALS vehicle; each step in order; the patient's own request,
// none near, one open at a time, cancel before arrival, and ten minutes with nobody taking it.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show Here;
import 'package:apnedoctors/features/partners/ambulance.dart';
import 'package:apnedoctors/features/partners/ambulance_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);
const _home = Here(MemoryAmbulanceService.homeLat, MemoryAmbulanceService.homeLng);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

void main() {
  test('AMF-01 the board offers only how far and what’s needed, nearest first, within 30 km', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample();
      final b = (await s.board(MemoryAmbulanceService.org)).value!;
      // ar-1 near Ramesh's basic one; ar-2 asked for ALS but the only ALS vehicle is on a job: not offered
      expect(b.open.map((o) => o.id), ['ar-1']);
      expect(b.open.single.km, closeTo(2.3, 0.2));
      expect(b.open.single.vehicle, 'va-1');
      expect(b.mine?.registration, 'GJ 01 AB 1234');
      expect(b.live.map((j) => j.forName), ['Suresh Rana']);
      expect(b.jobs.map((j) => j.status), containsAll([AmbStatus.arrived, AmbStatus.handedOver]));
    });
  });

  test('AMF-02 the first to take it gets who and where; the next is told it was taken', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample();
      final j = (await s.accept('ar-1', 'va-1', 9)).value!;
      expect(j.forName, 'Priya Sharma');
      expect(j.phone, '919812345678');
      expect(j.landmark, 'Opposite the Satellite police station');
      expect(j.card?.bloodGroup, 'B+');
      expect(j.eta, 9);
      expect(j.crewName, 'Ramesh');
      expect((await s.accept('ar-1', 'va-1', 9)).word, 'on_a_job');
      final other = MemoryAmbulanceService.sample()..otherServiceTakesIt = true;
      expect((await other.accept('ar-1', 'va-1', 9)).word, 'taken');
    });
  });

  test('AMF-03 advanced life support only to an ALS vehicle; the estimate is theirs, 1 to 180 minutes', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample();
      expect((await s.accept('ar-2', 'va-1', 10)).word, 'needs_als');
      expect((await s.accept('ar-1', 'va-1', 0)).word, 'field_invalid:eta');
      expect((await s.accept('ar-1', 'va-1', 181)).word, 'field_invalid:eta');
      // off duty: nothing to take with
      s.vehicles['va-1']!.onDuty = null;
      expect((await s.accept('ar-1', 'va-1', 9)).word, 'vehicle_off');
    });
  });

  test('AMF-04 each step in order: with them, to a named hospital, handed over; or not taken anywhere', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample();
      await s.accept('ar-1', 'va-1', 9);
      expect((await s.step('ar-1', 'to_hospital', hospital: 'Sterling')).word, 'not_arrived');
      expect((await s.step('ar-1', 'handed_over')).word, 'too_early');
      expect((await s.step('ar-1', 'arrived')).ok, isTrue);
      expect((await s.step('ar-1', 'to_hospital', hospital: ' ')).word, 'field_invalid:hospital');
      expect((await s.step('ar-1', 'to_hospital', hospital: '  Sterling   Hospital ')).ok, isTrue);
      expect((await s.job('ar-1')).value!.hospital, 'Sterling Hospital');
      expect((await s.step('ar-1', 'handed_over')).ok, isTrue);
      expect((await s.job('ar-1')).value!.status, AmbStatus.handedOver);
      // the vehicle is free again
      expect((await s.board(MemoryAmbulanceService.org)).value!.mine?.job, isNull);
      // no transport ends it after arriving
      expect((await s.step('ar-3', 'no_transport')).ok, isTrue);
      expect((await s.job('ar-3')).value!.status, AmbStatus.noTransport);
    });
  });

  test('AMF-05 duty: one vehicle each, with the phone’s place; never off duty mid-job', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample(me: 'u-hetal');
      expect((await s.duty('va-1', true, at: _home)).word, 'vehicle_busy');
      expect((await s.duty('va-3', true)).word, 'field_invalid:where');
      expect((await s.duty('va-3', true, at: _home)).ok, isTrue);
      final other = MemoryAmbulanceService.sample(me: 'u-kiran');
      expect((await other.duty('va-2', false)).word, 'on_a_job');
      s.actAs(TeamRole.counter);
      expect((await s.duty('va-3', false)).word, 'not_your_part');
    });
  });

  test('AMF-06 vehicles as registered, only the owner changes them', () async {
    await _at(_morning, () async {
      final s = MemoryAmbulanceService.sample(role: TeamRole.owner);
      expect((await s.saveVehicle(MemoryAmbulanceService.org, null, 'gj-01-xy-77', AmbKind.als)).ok, isTrue);
      expect(s.vehicles.values.map((v) => v.registration), contains('GJ 01 XY 77'));
      expect(
        (await s.saveVehicle(MemoryAmbulanceService.org, null, 'gj 01 ab 1234', AmbKind.bls)).word,
        'vehicle_exists',
      );
      expect(
        (await s.saveVehicle(MemoryAmbulanceService.org, null, 'not a number', AmbKind.bls)).word,
        'field_invalid:registration',
      );
      s.actAs(TeamRole.driver);
      expect((await s.saveVehicle(MemoryAmbulanceService.org, null, 'GJ 01 ZZ 1', AmbKind.bls)).word, 'owner_only');
    });
  });

  test('AMF-07 the patient asks: none near says so and makes nothing; one open at a time', () async {
    await _at(_morning, () async {
      final none = MemoryAmbulanceService.sample();
      for (final v in none.vehicles.values) {
        v.onDuty = null;
      }
      expect((await none.request(_home)).word, 'none_near');
      expect((await none.mine()).value, isNull);
      final s = MemoryAmbulanceService.sample();
      expect((await s.request(const Here(51.5, -0.1))).word, 'field_invalid:where');
      final id = (await s.request(_home, landmark: '  Gate   2 ', shareCard: false)).value!;
      final mine = (await s.mine()).value!;
      expect(mine.id, id);
      expect(mine.landmark, 'Gate 2');
      expect(mine.cardShared, isFalse);
      expect(mine.km, isNull);
      expect((await s.request(_home)).word, 'already_live');
    });
  });

  test(
    'AMF-08 the patient sees the crew’s own estimate and how far only while it’s coming; cancel before arrival',
    () async {
      await _at(_morning, () async {
        final s = MemoryAmbulanceService.sample()..patientRequest(AmbStatus.accepted);
        final a = (await s.mine()).value!;
        expect(a.service, 'Jeevan Ambulance');
        expect(a.vehicleReg, 'GJ 01 AB 1234');
        expect(a.crewName, 'Ramesh');
        expect(a.eta, 9);
        expect(a.km, closeTo(2.3, 0.2));
        expect((await s.cancel(a.id)).ok, isTrue);
        expect((await s.mine()).value!.status, AmbStatus.cancelled);
        final there = MemoryAmbulanceService.sample()..patientRequest(AmbStatus.arrived);
        expect((await there.mine()).value!.km, isNull);
        expect((await there.cancel('mine-1')).word, 'too_late');
      });
    },
  );

  test('AMF-09 nobody takes it in 10 minutes: it ends', () async {
    final s = MemoryAmbulanceService.sample();
    final id = await _at(_morning, () async => (await s.request(_home)).value!);
    await _at(_morning.add(const Duration(minutes: 11)), () async {
      expect((await s.mine()).value!.status, AmbStatus.expired);
      expect((await s.board(MemoryAmbulanceService.org)).value!.open.map((o) => o.id), isNot(contains(id)));
      // a new one can be asked
      expect((await s.request(_home)).ok, isTrue);
    });
  });

  test('AMF-10 what the server sends is read as sent', () {
    final j = AmbJob.from({
      'id': 'r1',
      'for_name': 'Priya Sharma',
      'phone': '919812345678',
      'lat': '23.03012',
      'lng': 72.53031,
      'landmark': 'Gate 2',
      'wants': 'als',
      'card': {
        'blood_group': 'O−',
        'allergies': ['Penicillin'],
        'conditions': <String>[],
      },
      'status': 'to_hospital',
      'vehicle_reg': 'GJ 01 CD 5678',
      'vehicle_kind': 'als',
      'eta_minutes': 8,
      'hospital': 'Sterling Hospital',
      'requested_at': '2026-12-24T04:00:00Z',
      'km': '2.3',
      'role': 'nurse',
    });
    expect(j.lat, 23.03012);
    expect(j.als, isTrue);
    expect(j.card?.bloodGroup, 'O−');
    expect(j.status, AmbStatus.toHospital);
    expect(j.vehicleKind, AmbKind.als);
    expect(j.km, 2.3);
    expect(j.role, TeamRole.nurse);
    final b = AmbBoard.from({
      'role': 'driver',
      'paused': true,
      'vehicles': [
        {'id': 'v1', 'registration': 'GJ 01 AB 1234', 'kind': 'bls', 'active': true, 'on_duty': 'Ramesh', 'mine': true},
      ],
      'open': [
        {'id': 'r2', 'wants': 'any', 'requested_at': '2026-12-24T04:00:00Z', 'km': 4.1, 'vehicle': 'v1'},
      ],
      'jobs': <Object>[],
    });
    expect(b.paused, isTrue);
    expect(b.mine?.id, 'v1');
    expect(b.open.single.km, 4.1);
    expect(b.open.single.als, isFalse);
    final m = MyAmb.from({
      'id': 'r3',
      'status': 'expired',
      'card_shared': true,
      'requested_at': '2026-12-24T04:00:00Z',
    });
    expect(m.status.live, isFalse);
    expect(m.cardShared, isTrue);
  });
}
