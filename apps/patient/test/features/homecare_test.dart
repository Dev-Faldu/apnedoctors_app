// Care at home on the phone (deep 14: HC1 shifts, HC2 the visit note): what the server sends read as sent, and the
// memory agency keeping the deployed migration's rules (`20261224190000_home_care`, HC-01–HC-10): agencies by name, the
// rules' nurse (her service, a woman when asked, free then, nearest, fewest visits) placed only by a person, each role its
// own part, the code at the door with five tries, the note as the nurse wrote it and signed with her registration, and
// the patient's own ask, cancel and new code.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/partners/homecare.dart';
import 'package:apnedoctors/features/partners/homecare_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

CareAsk _ask({
  String service = 'sv-nurse',
  int inDays = 1,
  String slot = '09-11',
  String address = '12, Shanti Kunj, Satellite Road, Ahmedabad',
  String pincode = '380015',
  bool woman = false,
  String? words,
  String? prescription,
}) => CareAsk(
  service: service,
  day: istDay(clock.now()).add(Duration(days: inDays)),
  slot: slot,
  address: address,
  pincode: pincode,
  lat: 23.03,
  lng: 72.53,
  wantsWoman: woman,
  words: words,
  prescription: prescription,
);

void main() {
  test('HCF-01 agencies by name, never by who pays; found by a service’s other names', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      final all = (await s.agencies()).value!;
      expect(all.map((a) => a.name), ['Arogya Care at Home', 'CareNest Home Nursing']);
      expect(all.last.womanNurse, isTrue);
      expect(all.last.services.map((x) => x.name), contains('Wound dressing'));
      // "Dressing" is CareNest's own other name for its wound dressing
      expect((await s.agencies('dressing')).value!.map((a) => a.name), ['CareNest Home Nursing']);
      expect((await s.agencies('dialysis')).value, isEmpty);
    });
  });

  test('HCF-02 the rules propose; only a person places a visit', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      final v = (await s.visit('hv-4')).value!;
      // a woman nurse was asked for: Meena (a nurse, free then); Rohit isn't a woman, Sunita doesn't do nursing visits
      expect(v.proposal?.name, 'Meena Patel');
      expect(v.candidates!.map((c) => c.name), ['Meena Patel']);
      expect(v.status, CareStatus.requested, reason: 'nothing is placed by itself');
      expect((await s.assign('hv-4', 'n-rohit')).word, 'woman_asked');
      expect((await s.assign('hv-4', 'n-sunita')).word, 'not_her_service');
      expect((await s.assign('hv-4', 'n-meena')).value, 'Meena Patel');
      final placed = (await s.visit('hv-4')).value!;
      expect(placed.status, CareStatus.confirmed);
      expect(placed.nurse, 'Meena Patel');
      // the patient asks for another nursing visit in the same window: Meena is busy then, so nobody is proposed
      final id = (await s.ask(_ask(inDays: 0, slot: '13-15', woman: true))).value!;
      expect((await s.visit(id)).value!.proposal, isNull);
      expect((await s.assign(id, 'n-meena')).word, 'nurse_busy');
      // physiotherapy: only Sunita does it
      expect((await s.visit('hv-5')).value!.candidates!.map((c) => c.name), ['Sunita Rao']);
    });
  });

  test('HCF-03 each role its own part: the counter never reads the doctor’s lines or a note', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      s.addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', const ['Keep the wound dry']);
      final id = (await s.ask(_ask(prescription: 'rx-1'))).value!;
      expect((await s.visit(id)).value!.rxLines, ['Keep the wound dry']);
      s.actAs(TeamRole.counter);
      final atCounter = (await s.visit(id)).value!;
      expect(atCounter.rxLines, isEmpty);
      expect(atCounter.rxDoctor, isNull);
      expect((await s.visit('hv-1')).value!.note, isNull, reason: 'a signed note is the owner’s and the nurse’s');
      s.actAs(TeamRole.owner);
      expect((await s.visit('hv-1')).value!.note?.signer, 'Meena Patel');
      // a nurse opens only her own visits
      s.actAs(TeamRole.nurse, as: 'n-rohit');
      expect((await s.visit('hv-3')).value!.mine, isTrue);
      expect((await s.visit('hv-2')).word, 'not_your_part');
      expect((await s.assign('hv-4', 'n-rohit')).word, 'not_your_part');
      final day = (await s.day('o-care', istDay(clock.now()))).value!;
      expect(day.visits.map((v) => v.forName), ['Farida Khan']);
    });
  });

  test('HCF-04 the code at the door: typed any way, five tries, then a new code from the patient', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample()..patientVisit(CareStatus.confirmed);
      s.actAs(TeamRole.nurse, as: 'n-meena');
      expect((await s.step('mine-1', 'arrived', code: 'AAAAAA')).word, 'wrong_code:4');
      expect((await s.step('mine-1', 'arrived', code: 'BBBBBB')).word, 'wrong_code:3');
      for (final c in ['CCCCCC', 'DDDDDD']) {
        await s.step('mine-1', 'arrived', code: c);
      }
      expect((await s.step('mine-1', 'arrived', code: 'EEEEEE')).word, 'wrong_code:0');
      expect((await s.step('mine-1', 'arrived', code: 'H4TR8W')).word, 'code_locked');
      expect((await s.mine()).value!.single.codeLocked, isTrue);
      // only the patient makes a new one
      final fresh = (await s.newCode('mine-1')).value!;
      expect(fresh, hasLength(6));
      expect(fresh, isNot(matches(RegExp('[01IO]'))));
      final typed = '${fresh.substring(0, 3).toLowerCase()}-${fresh.substring(3)}';
      expect((await s.step('mine-1', 'arrived', code: typed)).value, CareStatus.arrived);
      expect((await s.mine()).value!.single.code, isNull, reason: 'the code goes once she’s in');
    });
  });

  test('HCF-05 the note: numbers as she took them, signed once with her registration', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      s.actAs(TeamRole.nurse, as: 'n-meena');
      expect((await s.saveNote('hv-2', const VisitNote(bpSys: 128))).word, 'field_invalid:bp');
      expect((await s.saveNote('hv-2', const VisitNote(bpSys: 80, bpDia: 90))).word, 'field_invalid:bp');
      expect((await s.saveNote('hv-2', const VisitNote(sugar: 140))).word, 'field_invalid:sugar');
      expect((await s.saveNote('hv-2', const VisitNote(tempC: 51))).word, 'field_invalid:temp');
      expect((await s.saveNote('hv-2', const VisitNote(pulse: 80))).ok, isTrue);
      expect((await s.signNote('hv-2')).word, 'care_needed');
      const note = VisitNote(
        bpSys: 128,
        bpDia: 82,
        pulse: 76,
        tempC: 37.24,
        sugar: 140,
        sugarWhen: SugarWhen.fasting,
        care: '  Dressing changed on the left knee.  ',
      );
      expect((await s.saveNote('hv-2', note)).ok, isTrue);
      expect((await s.signNote('hv-2')).ok, isTrue);
      final done = (await s.visit('hv-2')).value!;
      expect(done.status, CareStatus.done);
      expect(done.note!.signer, 'Meena Patel');
      expect(done.note!.signerRegistration, 'GNC 55120');
      expect(done.note!.care, 'Dressing changed on the left knee.');
      expect(done.note!.vitals, [
        ('Blood pressure', '128/82'),
        ('Pulse', '76 a minute'),
        ('Temperature', '37.2 °C'),
        ('Sugar', '140 mg/dL, fasting'),
      ]);
      expect((await s.saveNote('hv-2', note)).word, 'not_arrived');
      expect((await s.signNote('hv-2')).word, 'already_signed');
      // Sunita has no registration on file: she can write, not sign
      s
        ..patientVisit(CareStatus.confirmed)
        ..visits['mine-1']!.nurse = 'n-sunita'
        ..visits['mine-1']!.status = CareStatus.arrived;
      s.actAs(TeamRole.nurse, as: 'n-sunita');
      expect((await s.visit('mine-1')).value!.maySign, isFalse);
      await s.saveNote('mine-1', const VisitNote(care: 'Checked the stitches.'));
      expect((await s.signNote('mine-1')).word, 'registration_needed');
    });
  });

  test('HCF-06 the patient asks: an address, a PIN code, a window still to come, once', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      expect((await s.ask(_ask(address: 'Home'))).word, 'field_invalid:address');
      expect((await s.ask(_ask(pincode: '012345'))).word, 'field_invalid:pincode');
      expect((await s.ask(_ask(inDays: 0, slot: '07-09'))).word, 'slot_past');
      expect((await s.ask(_ask(inDays: 20))).word, 'field_invalid:slot');
      expect((await s.ask(_ask(service: 'sv-gone'))).word, 'agency_unavailable');
      final id = (await s.ask(_ask(pincode: '380 015', words: 'After my operation'))).value!;
      expect((await s.ask(_ask())).word, 'already_requested');
      final mine = (await s.mine()).value!.single;
      expect(mine.id, id);
      expect(mine.status, CareStatus.requested);
      expect(mine.nurse, isNull);
      expect(mine.rxLines, isEmpty, reason: 'the doctor’s lines go only when the patient turns them on');
      // placed: only her first name, and the code
      await s.assign(id, 'n-meena');
      final placed = (await s.mine()).value!.single;
      expect(placed.nurse, 'Meena');
      expect(placed.code, hasLength(6));
      expect((await s.cancel(id)).ok, isTrue);
      expect((await s.mine()).value!.single.status, CareStatus.cancelled);
      expect((await s.cancel(id)).word, 'too_late');
    });
  });

  test('HCF-07 didn’t happen only once the window has begun; declined says why', () async {
    await _at(_morning, () async {
      final s = MemoryHomeCareService.sample();
      // Farida's injection is 11 am–1 pm today: too early at 9:30
      expect((await s.step('hv-3', 'missed')).word, 'too_early');
      expect((await s.decline('hv-5', ' ')).word, 'reason_needed');
      expect((await s.decline('hv-5', 'No physiotherapist free that afternoon.')).ok, isTrue);
      expect((await s.visit('hv-5')).value!.declinedReason, 'No physiotherapist free that afternoon.');
      expect((await s.assign('hv-5', 'n-sunita')).word, 'too_late');
    });
    await _at(DateTime.utc(2026, 12, 24, 6), () async {
      final s = MemoryHomeCareService.sample();
      expect((await s.step('hv-3', 'missed')).value, CareStatus.missed);
    });
  });

  test('HCF-08 what the server sends, read as sent', () {
    final v = CareVisit.from({
      'id': 'a1',
      'for_name': 'Priya Sharma',
      'name': 'Nursing visit',
      'minutes': 60,
      'price_paise': 80000,
      'day': '2026-12-25',
      'slot': '13-15',
      'status': 'on_way',
      'wants_woman': true,
      'rx_lines': ['Keep the wound dry'],
      'proposal': {'user_id': 'u1', 'name': 'Meena Patel', 'woman': true, 'km': 2.3, 'visits': 1},
      'role': 'nurse',
      'mine': true,
      'may_sign': true,
      'note': {'bp_sys': 128, 'bp_dia': 82, 'sugar': 168, 'sugar_when': 'after_food', 'care': 'Dressing changed.'},
    });
    expect(v.status, CareStatus.onWay);
    expect(v.day, DateTime.utc(2026, 12, 25));
    expect(v.proposal!.km, 2.3);
    expect(v.role, TeamRole.nurse);
    expect(v.note!.vitals, [('Blood pressure', '128/82'), ('Sugar', '168 mg/dL, after food')]);
    expect(const VisitNote(sugar: 90, sugarWhen: SugarWhen.random, care: 'x').json(), {
      'bp_sys': null,
      'bp_dia': null,
      'pulse': null,
      'temp_c': null,
      'spo2': null,
      'sugar': 90,
      'sugar_when': 'random',
      'care': 'x',
      'notes': null,
    });
  });
}
