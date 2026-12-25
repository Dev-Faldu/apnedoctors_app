// ApneDoctors OS's rules (founder, 2026-12-25: the hospital system runs on the phone, no laptop or PC): NEWS2 as
// published, claims flagged with their reasons, the OT day from each surgeon's own times, each role's part.

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  OsVitals v({
    int resp = 16,
    int spo2 = 98,
    bool oxygen = false,
    int sbp = 120,
    int pulse = 70,
    double temp = 37.0,
    Avpu avpu = Avpu.alert,
  }) => OsVitals(
    at: DateTime(2026, 12, 24, 10),
    resp: resp,
    spo2: spo2,
    oxygen: oxygen,
    systolic: sbp,
    pulse: pulse,
    temp: temp,
    avpu: avpu,
  );

  test('OSF-01 NEWS2 scores each part by the published table and gives its band', () {
    expect(news2(v()).total, 0);
    expect(news2Band(0, false), 'Low');
    final s = news2(v(resp: 24, spo2: 93, oxygen: true, sbp: 108, pulse: 104, temp: 37.9));
    expect(s.total, 8);
    expect(news2Band(s.total, s.anyThree), 'High');
    expect(news2(v(resp: 8)).parts['Breathing rate'], 3);
    expect(news2(v(avpu: Avpu.confused)).parts['Consciousness'], 3);
    final one = news2(v(sbp: 90));
    expect(one.total, 3);
    expect(news2Band(one.total, one.anyThree), 'Low-medium: a 3 in one part');
    expect(news2Band(5, false), 'Medium');
  });

  test('OSF-02 a claim is flagged with every reason it would likely be refused, never a silent score', () {
    final h = sampleHospital(OsRole.insurance);
    final ok = claimFlags(h.claims.first);
    expect(ok, ['Missing: Itemised bill']);
    final risky = claimFlags(h.claims[1]);
    expect(risky.where((f) => f.startsWith('Missing')), hasLength(2));
    expect(risky.any((f) => f.contains('first 30 days')), isTrue);
    expect(risky.any((f) => f.contains('room limit')), isTrue);
    expect(h.claims[1].copayPaise, 2000000);
  });

  test('OSF-03 the OT day uses each surgeon’s own middle time and 20 minutes to clean', () {
    final h = sampleHospital(OsRole.ot);
    final plan = otPlan(h.cases, DateTime(2026, 12, 24, 9));
    final knee = plan.firstWhere((x) => x.c.id == 'c1');
    expect(knee.c.minutes, 102);
    final next = plan.firstWhere((x) => x.c.id == 'c2');
    expect(next.start, knee.end.add(const Duration(minutes: 20)));
    expect(plan.firstWhere((x) => x.c.id == 'c3').start, DateTime(2026, 12, 24, 9));
  });

  test('OSF-04 each role opens only its part; the admin opens everything', () {
    expect(OsModule.values.every((m) => m.openFor(OsRole.admin)), isTrue);
    expect(OsModule.billing.openFor(OsRole.nurse), isFalse);
    expect(OsModule.nursing.openFor(OsRole.nurse), isTrue);
    expect(OsModule.management.openFor(OsRole.doctor), isFalse);
    expect(OsModule.audit.openFor(OsRole.reception), isFalse);
    expect(OsModule.attendance.openFor(OsRole.lab), isTrue);
  });

  test('OSF-05 only a blocker’s own role ticks it, and the bill must be final first', () async {
    final nurse = MemoryApneDoctorsOsService(role: OsRole.nurse);
    expect((await nurse.clearBlocker('a1', Blocker.bill)).word, 'not_your_part');
    final billing = MemoryApneDoctorsOsService(role: OsRole.billing);
    expect((await billing.clearBlocker('a1', Blocker.bill)).word, 'bill_not_final');
    expect((await billing.finaliseBill('a1')).ok, isTrue);
    expect((await billing.clearBlocker('a1', Blocker.bill)).ok, isTrue);
    final rec = MemoryApneDoctorsOsService(role: OsRole.reception);
    expect((await rec.clearBlocker('a3', Blocker.insurance)).word, anyOf('not_your_part', 'not_insured'));
  });

  test('OSF-06 nobody moves between doctors without the patient’s yes and the other doctor accepting', () async {
    final desk = MemoryApneDoctorsOsService(role: OsRole.reception);
    final h = (await desk.hospital()).value!;
    final s = h.suggestions.single;
    expect((s.patient, s.token, s.from, s.to), ('Ravi Kumar', 19, 'Dr Karan Shah', 'Dr Anjali Mehta'));
    expect((await desk.work(OsWork.opdMoveAsk(s.tokenId, s.toDoctor))).ok, isTrue);
    expect((await desk.work(OsWork.opdMoveAsk(s.tokenId, s.toDoctor))).word, 'already_asked');
    final asked = h.moves.firstWhere((m) => m.tokenId == s.tokenId);
    expect((await desk.work(OsWork.opdMoveDesk(asked.id, yes: true))).ok, isTrue, reason: 'no app: yes at the desk');
    expect((await desk.work(OsWork.opdMoveAsk('t-q1-15', 'q2'))).ok, isTrue);
    final onPhone = h.moves.firstWhere((m) => m.tokenId == 't-q1-15');
    expect((await desk.work(OsWork.opdMoveDesk(onPhone.id, yes: true))).word, 'ask_on_phone');
    expect((await desk.work(OsWork.opdMoveDecide(asked.id, accept: true))).word, 'not_your_queue');

    final doctor = MemoryApneDoctorsOsService(role: OsRole.doctor);
    final d = (await doctor.hospital()).value!;
    expect((await doctor.work(OsWork.opdMoveDecide('m2', accept: true))).ok, isTrue);
    final moved = d.tokens.where((t) => t.name == 'Pooja Patel').toList();
    expect([for (final t in moved) (t.doctor, t.status)], [('Dr Karan Shah', 'moved'), ('Dr Anjali Mehta', 'waiting')]);
    expect(moved.last.movedFrom, 20);
  });

  test('OSF-07 the forecast is a range from the hospital’s own weeks; a bed frees when its patient can go', () {
    final h = sampleHospital(OsRole.admin);
    final r = admissionsRange(h, DateTime.monday);
    expect(r.low <= r.high, isTrue);
    expect(r.low, greaterThanOrEqualTo(12));
    final bed = h.beds.firstWhere((b) => b.admission == 'a3');
    expect(h.admission('a3')!.readyToGo, isFalse);
    expect(bedFreeAt(h, bed)!.hour, 15);
  });

  test('OSF-08 a shift starts only with this hospital’s desk code, typed any way, once', () async {
    final s = MemoryApneDoctorsOsService(role: OsRole.lab);
    expect((await s.checkIn('ABCD12')).word, 'code_wrong');
    expect((await s.checkIn('sahy-4p')).ok, isTrue);
    expect((await s.checkIn('SAHY4P')).word, 'already_in');
  });

  test('OSF-09 a handover needs the nurse’s own recommendation; a bill past its deposit is said', () async {
    final s = MemoryApneDoctorsOsService(role: OsRole.nurse);
    expect((await s.signHandover('a5', '  ')).word, 'field_invalid:recommendation');
    expect((await s.signHandover('a5', 'Watch her saturation hourly')).ok, isTrue);
    final h = sampleHospital(OsRole.billing);
    expect(h.bills['a2']!.pastDeposit, isTrue);
    expect(h.bills['a1']!.pastDeposit, isFalse);
  });
}
