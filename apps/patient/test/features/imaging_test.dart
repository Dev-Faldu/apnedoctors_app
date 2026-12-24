// Imaging on the phone (deep 14: I1, I2, I3): what the server sends read as sent, and the memory centre keeping the
// deployed migration's rules (`20261224180000_imaging`, IM-01–IM-10): a scan matches only the centre's own words, a
// free slot taken once, an ultrasound's pregnancy question and her declaration with Form F filled in ahead, no word that
// would tell a baby's sex, each role its own part, Form F signed before the report, and the release rule.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/partners/imaging.dart';
import 'package:apnedoctors/features/partners/imaging_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

void main() {
  test('IMF-01 a scan matches only the centre’s own words; centres by how many they do, then price', () async {
    await _at(_morning, () async {
      final s = MemoryImagingService.sample();
      final c = (await s.centres('rx-kamla-scan')).value!;
      expect(c.map((x) => x.name), ['Clearview Imaging', 'Vision Scans']);
      expect(c.first.scans.map((x) => x.written), ['USG abdomen', 'Chest X-ray']);
      expect(c.first.scans.map((x) => x.study.name), ['USG whole abdomen', 'X-ray chest PA']);
      // Vision does only the ultrasound, in its own words
      expect(c.last.scans.single.study.name, 'Abdomen ultrasound');
      // a word that's in nobody's list matches nothing (nothing guessed)
      s.addPrescription('rx-odd', 'Asha Rao', 'Kamla Sharma', const ['Sono of the tummy']);
      expect((await s.centres('rx-odd')).value, isEmpty);
      expect((await s.centres('rx-none')).word, 'not_found');
    });
  });

  test('IMF-02 free slots: inside the room’s hours, 30 minutes ahead, never twice', () async {
    await _at(_morning, () async {
      final s = MemoryImagingService.sample();
      final tomorrow = istDay(_morning).add(const Duration(days: 1));
      final slots = (await s.slots('st-cxr', tomorrow)).value!;
      // 08:00–20:00 in 10-minute steps: 72, the first at 08:00 India time
      expect(slots, hasLength(72));
      expect(slots.first.startsAt, DateTime.utc(2026, 12, 25, 2, 30));
      expect(slots.first.room, 'X-ray 1');
      // today: nothing before 10:00 (now + 30 minutes) and not the X-ray room's booked times
      final today = (await s.slots('st-cxr', istDay(_morning))).value!;
      expect(today.first.startsAt.isBefore(_morning.add(const Duration(minutes: 30))), isFalse);
      expect(today.any((x) => x.startsAt == DateTime.utc(2026, 12, 24, 5, 30)), isFalse); // Suresh at 11:00
      expect((await s.slots('st-cxr', istDay(_morning).add(const Duration(days: 15)))).word, 'field_invalid:day');
      final first = slots.first;
      final a = await s.book(
        prescription: 'rx-kamla-scan',
        written: 'Chest X-ray',
        study: 'st-cxr',
        room: first.roomId,
        startsAt: first.startsAt,
      );
      expect(a.ok, isTrue);
      s.addPrescription('rx-other', 'Asha Rao', 'Kamla Sharma', const ['CXR']);
      final b = await s.book(
        prescription: 'rx-other',
        written: 'CXR',
        study: 'st-cxr',
        room: first.roomId,
        startsAt: first.startsAt,
      );
      expect(b.word, 'slot_taken');
      final again = await s.book(
        prescription: 'rx-kamla-scan',
        written: 'chest x-ray',
        study: 'st-cxr',
        room: first.roomId,
        startsAt: slots[3].startsAt,
      );
      expect(again.word, 'already_booked');
      final notWritten = await s.book(
        prescription: 'rx-kamla-scan',
        written: 'MRI brain',
        study: 'st-cxr',
        room: first.roomId,
        startsAt: slots[4].startsAt,
      );
      expect(notWritten.word, 'not_on_prescription');
    });
  });

  test('IMF-03 an ultrasound asks about a pregnancy; a pregnancy needs her declaration and fills Form F', () async {
    await _at(_morning, () async {
      final s = MemoryImagingService.sample();
      final day = istDay(_morning).add(const Duration(days: 1));
      final slot = (await s.slots('st-obs', day)).value!.first;
      Future<MAnswer<String>> book({bool? pregnant, bool declared = false}) => s.book(
        prescription: 'rx-priya-scan',
        written: 'USG obstetric',
        study: 'st-obs',
        room: slot.roomId,
        startsAt: slot.startsAt,
        pregnant: pregnant,
        declared: declared,
      );
      expect((await book()).word, 'pregnant_asked');
      expect((await book(pregnant: true)).word, 'declaration_needed');
      final id = (await book(pregnant: true, declared: true)).value!;
      s.actAs(TeamRole.radiologist);
      final f = (await s.formF(id)).value!;
      expect(f.woman, 'Priya Sharma');
      expect(f.indication, 'USG obstetric');
      expect(f.weeks, isNull);
      expect(f.declaredAt, _morning);
      // an X-ray never asks
      final x = (await s.slots('st-cxr', day)).value!.first;
      final xr = await s.book(
        prescription: 'rx-kamla-scan',
        written: 'Chest X-ray',
        study: 'st-cxr',
        room: x.roomId,
        startsAt: x.startsAt,
      );
      expect(xr.ok, isTrue);
      expect((await s.formF(xr.value!)).word, 'no_form_f');
    });
  });

  test('IMF-04 no word that would tell a baby’s sex, on the phone and in the centre', () async {
    expect(tellsSex('Single live fetus, female'), isTrue);
    expect(tellsSex('Its gender is clear'), isTrue);
    expect(tellsSex('ladka hai'), isTrue);
    expect(tellsSex('Beta hCG raised; placenta posterior'), isFalse);
    expect(tellsSex('Femur length normal'), isFalse);
    await _at(_morning, () async {
      final s = MemoryImagingService.sample(role: TeamRole.radiologist);
      final r = await s.saveFormF('sc-2', indication: 'USG obstetric', weeks: 20, age: 27, result: 'A healthy boy');
      expect(r.word, 'sex_words');
      expect((await s.saveReport('sc-2', 'Single live fetus. Male.', null, null, null)).word, 'sex_words');
      // an X-ray of an adult may say so
      expect((await s.saveReport('sc-3', 'Adult male. Lung fields clear.', null, null, null)).ok, isTrue);
    });
  });

  test('IMF-05 each role its part; Form F is signed before the report, then filed', () async {
    await _at(_morning, () async {
      final s = MemoryImagingService.sample(role: TeamRole.counter);
      expect((await s.step('sc-5', 'arrived')).value, ScanStatus.arrived);
      expect((await s.step('sc-5', 'scanned')).word, 'not_your_part');
      expect((await s.booking('sc-1')).value!.findings, isNull, reason: 'the counter never reads findings');
      s.actAs(TeamRole.technician);
      expect((await s.step('sc-5', 'scanned')).value, ScanStatus.scanned);
      expect((await s.saveReport('sc-5', 'Normal study.', null, null, null)).word, 'not_your_part');
      s.actAs(TeamRole.owner);
      expect((await s.saveReport('sc-5', 'Normal study.', null, 'http://x', null)).word, 'field_invalid:viewer_url');
      expect((await s.saveReport('sc-5', 'Normal study.', null, null, '1.2.x')).word, 'field_invalid:study_uid');
      expect((await s.saveReport('sc-5', 'Normal study.', 'Nothing abnormal.', null, null)).ok, isTrue);
      expect((await s.sign('sc-5')).word, 'not_your_part', reason: 'only the radiologist signs');
      s.actAs(TeamRole.radiologist);
      expect((await s.sign('sc-5')).ok, isTrue);
      expect((await s.sign('sc-5')).word, 'already_signed');
      // Anita's pregnancy scan: the report waits for Form F, which waits for the weeks, her age and the result
      expect((await s.saveReport('sc-2', 'Single live intrauterine pregnancy.', null, null, null)).ok, isTrue);
      expect((await s.sign('sc-2')).word, 'form_f_first');
      expect((await s.signFormF('sc-2')).word, 'form_f_incomplete');
      await s.saveFormF('sc-2', indication: 'USG obstetric', weeks: 20, age: 27, result: 'Single live pregnancy.');
      expect((await s.signFormF('sc-2')).ok, isTrue);
      expect((await s.saveFormF('sc-2', indication: 'x')).word, 'already_signed');
      expect((await s.sign('sc-2')).ok, isTrue);
      s.actAs(TeamRole.counter);
      expect((await s.filedFormF('sc-2', ' ')).word, 'field_invalid:ref');
      expect((await s.filedFormF('sc-2', 'GJ/F/2026/1182')).ok, isTrue);
      expect((await s.formF('sc-2')).value!.filedRef, 'GJ/F/2026/1182');
      // didn't come only once its time has come
      expect((await s.step('sc-6', 'missed')).word, 'too_early');
    });
  });

  test('IMF-06 the release rule: the doctor first; the patient with her note, or 24 hours after signing', () async {
    await _at(_morning, () async {
      final s = MemoryImagingService.sample();
      s.patientScan(ScanStatus.signed);
      var mine = (await s.mine()).value!.single;
      expect(mine.released, isFalse);
      expect(mine.findings, isNull);
      expect(mine.releaseAt, isNotNull);
      final doctor = (await s.myReports()).value!.firstWhere((r) => r.id == 'mine-1');
      expect(doctor.findings, isNotNull);
      expect(doctor.waitsForNote, isTrue);
      expect((await s.note('mine-1', 'x')).word, 'field_invalid:note');
      expect((await s.note('mine-1', 'Nothing to worry about.')).ok, isTrue);
      mine = (await s.mine()).value!.single;
      expect(mine.released, isTrue);
      expect(mine.note, 'Nothing to worry about.');
      expect(mine.findings, startsWith('Liver normal'));
    });
    await _at(_morning, () async {
      final s = MemoryImagingService.sample()..patientScan(ScanStatus.signed, released: true);
      expect((await s.mine()).value!.single.released, isTrue);
    });
  });

  test('IMF-07 what the server sends is read as sent', () {
    final m = ScanMine.from({
      'id': 'b1',
      'prescription_id': 'p1',
      'status': 'signed',
      'for': 'Kamla Sharma',
      'written': 'USG abdomen',
      'name': 'USG whole abdomen',
      'kind': 'ultrasound',
      'price_paise': 120000,
      'starts_at': '2026-12-24T04:30:00Z',
      'room': 'USG 1',
      'pregnant': false,
      'centre': {'id': 'o1', 'name': 'Clearview Imaging', 'city': 'Ahmedabad'},
      'doctor': 'Asha Rao',
      'released': false,
      'release_at': '2026-12-25T05:00:00Z',
      'findings': null,
    });
    expect(m.status, ScanStatus.signed);
    expect(m.centre, 'Clearview Imaging');
    expect(m.pregnant, isFalse);
    expect(m.findings, isNull);
    expect(m.releaseAt!.toUtc(), DateTime.utc(2026, 12, 25, 5));
    final d = ScanDay.from({
      'role': 'radiologist',
      'day': '2026-12-24',
      'radiologists': ['Kavya Desai'],
      'to_sign': 1,
      'form_f_to_file': 0,
      'rooms': [
        {
          'id': 'r1',
          'kind': 'xray',
          'name': 'X-ray 1',
          'open': true,
          'opens': '08:00',
          'closes': '20:00',
          'bookings': [
            {
              'id': 'b2',
              'for': 'Meera Iyer',
              'name': 'X-ray chest PA',
              'kind': 'xray',
              'written': 'CXR',
              'starts_at': '2026-12-24T04:30:00Z',
              'ends_at': '2026-12-24T04:40:00Z',
              'status': 'scanned',
              'pregnant': false,
              'form_f': null,
              'reported': true,
            },
          ],
        },
      ],
    });
    expect(d.role, TeamRole.radiologist);
    expect(d.rooms.single.kind, ScanKind.xray);
    expect(d.all.single.reported, isTrue);
    expect(d.all.single.formF, isNull);
    final f = FormF.from({
      'id': 'f1',
      'woman': 'Anita Shah',
      'age': 27,
      'referrer': 'Asha Rao',
      'indication': 'USG obstetric',
      'weeks': 20,
      'scan_on': '2026-12-24',
      'declared_at': '2026-12-23T12:34:00Z',
      'result': null,
      'may_sign': true,
    });
    expect(f.complete, isFalse);
    expect(f.maySign, isTrue);
  });
}
