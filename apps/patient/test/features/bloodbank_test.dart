// Blood banks on the phone (deep 14: BB1 stock and cross-match; Pro S20): what the server sends read as sent, and the
// memory service keeping the deployed migration's rules (`20261224210000_blood_bank`, BB-01–BB-10): bags as printed,
// counted by group and component, an expired one never added and never counted; a doctor's request for her own patient
// with their written consent; each step by the right person, in order; fewer bags than asked is short in their words;
// cancel or decline puts held bags back; a bag's dates read as printed, never guessed.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/partners/bloodbank.dart';
import 'package:apnedoctors/features/partners/bloodbank_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

const _org = MemoryBloodBankService.org;

void main() {
  test('BBF-01 the shelf counts only free bags in date, by group and component; expired ones apart', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      final st = (await s.stock(_org)).value!;
      expect(st.of(BloodGroup.bPos, BloodComponent.packedRedCells), 3);
      expect(st.of(BloodGroup.bNeg, BloodComponent.packedRedCells), 0, reason: 'the B− bag ran out on the shelf');
      expect(st.expired, 1);
      expect(st.bags.first.expired, isTrue, reason: 'soonest to run out first');
      expect(st.mayChange, isTrue);
      // the counter reads, never changes
      s.actAs(TeamRole.counter);
      expect((await s.stock(_org)).value!.mayChange, isFalse);
      final r = await s.addBag(
        _org,
        bagNo: 'RC-1',
        group: BloodGroup.oPos,
        component: BloodComponent.plasma,
        collectedOn: DateTime.utc(2026, 12, 20),
        expiresOn: DateTime.utc(2027, 6, 1),
      );
      expect(r.word, 'not_your_part');
    });
  });

  test('BBF-02 a bag goes on as printed; an expired, a future-collected or a second one is refused', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      Future<String?> add(String no, DateTime from, DateTime till, {int? ml}) async => (await s.addBag(
        _org,
        bagNo: no,
        group: BloodGroup.aNeg,
        component: BloodComponent.packedRedCells,
        volumeMl: ml,
        collectedOn: from,
        expiresOn: till,
      )).word;
      final d20 = DateTime.utc(2026, 12, 20), jan = DateTime.utc(2027, 1, 20);
      expect(await add('rc 24  00200', d20, jan), isNull);
      expect(s.bags.values.any((b) => b.bagNo == 'RC 24 00200'), isTrue, reason: 'upper case, spaces single');
      expect(await add('RC-24-00117', d20, jan), 'unit_exists');
      expect(await add('RC-24-00300', d20, DateTime.utc(2026, 12, 23)), 'expired');
      expect(await add('RC-24-00301', DateTime.utc(2026, 12, 25), jan), 'field_invalid:collected');
      expect(await add('RC-24-00302', d20, jan, ml: 9), 'field_invalid:volume');
      expect(await add('R1', d20, jan), 'field_invalid:bag');
      expect((await s.stock(_org)).value!.of(BloodGroup.aNeg, BloodComponent.packedRedCells), 1);
    });
  });

  test('BBF-03 a bag comes off with its reason, once', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      final id = s.bags.values.firstWhere((b) => b.bagNo == 'RC-24-00117').id;
      expect((await s.discard(id, ' ')).word, 'field_invalid:reason');
      expect((await s.discard(id, 'Seal broken')).ok, isTrue);
      expect((await s.discard(id, 'Again')).word, 'not_available');
      expect((await s.stock(_org)).value!.of(BloodGroup.bPos, BloodComponent.packedRedCells), 2);
    });
  });

  test('BBF-04 each step in order by the right person; the counter only marks the sample in', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      s.actAs(TeamRole.counter);
      expect((await s.step('xr-2', 'matched')).word, 'not_your_part');
      expect((await s.step('xr-2', 'sample')).value!.status, XmStatus.sampleReceived);
      expect((await s.step('xr-2', 'sample')).word, 'too_late', reason: 'marked once');
      s.actAs(TeamRole.technician);
      expect((await s.step('xr-2', 'reserve', bags: const ['bag-10'])).word, 'not_matched');
      final m = (await s.step('xr-2', 'matched')).value!;
      expect((m.status, m.matchedBy), (XmStatus.crossMatched, 'Neha Joshi'));
      expect((await s.step('xr-2', 'issue')).word, 'not_reserved');
      expect((await s.step('xr-2', 'transfuse')).word, 'field_invalid:step');
    });
  });

  test('BBF-05 reserving: only free bags of what was asked; fewer is short in their words; then issued', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      String bag(String no) => s.bags.values.firstWhere((b) => b.bagNo == no).id;
      await s.step('xr-1', 'matched');
      expect((await s.step('xr-1', 'reserve', bags: [bag('RC-24-00133')])).word, 'unit_unavailable', reason: 'plasma');
      expect((await s.step('xr-1', 'reserve', bags: [bag('RC-24-00099')])).word, 'unit_unavailable', reason: 'ran out');
      expect((await s.step('xr-1', 'reserve', bags: [bag('RC-24-00126')])).word, 'unit_unavailable', reason: 'held');
      expect(
        (await s.step('xr-1', 'reserve', bags: [bag('RC-24-00117'), bag('RC-24-00118'), bag('RC-24-00121')])).word,
        'too_many',
      );
      expect((await s.step('xr-1', 'reserve', bags: [bag('RC-24-00117')])).word, 'field_invalid:words');
      final short = (await s.step('xr-1', 'reserve', bags: [bag('RC-24-00117')], words: 'One now, one at noon')).value!;
      expect((short.status, short.bankWords, short.bags.length), (XmStatus.short, 'One now, one at noon', 1));
      final full = (await s.step('xr-1', 'reserve', bags: [bag('RC-24-00118')])).value!;
      expect((full.status, full.bankWords, full.bags.length), (XmStatus.reserved, null, 2));
      expect(full.heldTill, isNotNull);
      final out = (await s.step('xr-1', 'issue')).value!;
      expect(out.status, XmStatus.issued);
      expect(out.bags.every((b) => b.status == BagStatus.issued), isTrue);
      expect((await s.step('xr-1', 'decline', words: 'Too late')).word, 'too_late');
    });
  });

  test('BBF-06 declined in their words or cancelled by the doctor: held bags back on the shelf', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      expect((await s.step('xr-3', 'decline')).word, 'field_invalid:words');
      final d = (await s.step('xr-3', 'decline', words: 'The sample was haemolysed.')).value!;
      expect(d.status, XmStatus.declined);
      expect(d.bags, isEmpty);
      expect((await s.stock(_org)).value!.of(BloodGroup.aPos, BloodComponent.packedRedCells), 2);
      // the doctor's own: cancelled before issued, not another doctor's
      expect((await s.cancel('xr-3')).word, 'not_found');
      expect((await s.cancel('xr-1')).ok, isTrue);
      expect((await s.cancel('xr-1')).word, 'too_late');
      expect((await s.cancel('xr-4')).word, 'too_late', reason: 'issued');
    });
  });

  test('BBF-07 the doctor sends for her own visit with their consent; name and age come from the visit', () async {
    await _at(_morning, () async {
      final s = MemoryBloodBankService.sample();
      XmAsk ask({String visit = 'v-meera', bool consent = true, int units = 2, int day = 1}) => XmAsk(
        bank: _org,
        visit: visit,
        component: BloodComponent.packedRedCells,
        units: units,
        neededOn: DateTime.utc(2026, 12, 24 + day),
        consent: consent,
      );
      expect((await s.send(ask(consent: false))).word, 'consent_needed');
      expect((await s.send(ask(visit: 'v-other'))).word, 'not_found');
      expect((await s.send(ask(units: 5))).word, 'field_invalid:units');
      expect((await s.send(ask(day: 15))).word, 'field_invalid:day');
      final q = (await s.send(ask())).value!;
      expect((q.forName, q.age, q.group, q.status), ('Meera Shah', 29, null, XmStatus.sent));
      final mine = (await s.mine()).value!;
      expect(mine.map((x) => x.id), contains(q.id));
      expect(mine.last.status.open, isFalse, reason: 'open first, the issued one last');
      expect(mine.any((x) => x.forName == 'Lata Joshi'), isFalse, reason: 'another doctor’s request isn’t hers');
      s.doctorMe = false;
      expect((await s.mine()).word, 'not_a_verified_doctor');
      expect((await s.centres()).word, 'not_a_verified_doctor');
    });
  });

  test('BBF-08 what the server sends is read as sent, the group with a true minus', () {
    final q = XmRequest.from({
      'id': 'q1',
      'bank': 'Red Cross Blood Centre',
      'doctor': 'Anjali Mehta',
      'registration': 'G-24518',
      'for_name': 'Meera Shah',
      'age': 29,
      'group': 'O-',
      'component': 'platelets',
      'units': 1,
      'needed_on': '2026-12-25',
      'urgent': true,
      'status': 'short',
      'bank_words': 'One now',
      'sent_at': '2026-12-24T04:00:00Z',
      'held_till': '2026-12-25T12:30:00Z',
      'bags': [
        {
          'id': 'b1',
          'bag_no': 'RC-1',
          'group': 'O-',
          'component': 'platelets',
          'collected_on': '2026-12-22',
          'expires_on': '2026-12-27',
          'status': 'reserved',
          'expired': false,
        },
      ],
    });
    expect((q.group?.label, q.component, q.status, q.urgent), ('O−', BloodComponent.platelets, XmStatus.short, true));
    expect(q.bags.single.status, BagStatus.reserved);
    expect(q.heldTill, DateTime.utc(2026, 12, 25, 12, 30));
    final st = BloodStock.from({
      'role': 'counter',
      'may_change': false,
      'counts': [
        {'group': 'B+', 'component': 'packed_red_cells', 'available': 3, 'expiring': 1},
      ],
      'expired': 2,
      'units': const [],
    });
    expect((st.role, st.mayChange, st.total, st.expiring, st.expired), (TeamRole.counter, false, 3, 1, 2));
  });

  test('BBF-09 a bag’s date is read as printed, never guessed', () {
    expect(readBagDate('12/01/2027'), DateTime.utc(2027, 1, 12));
    expect(readBagDate('12-01-2027'), DateTime.utc(2027, 1, 12));
    expect(readBagDate('5 Jan 2027'), DateTime.utc(2027, 1, 5));
    expect(readBagDate('5 January, 2027'), DateTime.utc(2027, 1, 5));
    expect(readBagDate('31/02/2027'), isNull);
    expect(readBagDate('5 Juno 2027'), isNull);
    expect(readBagDate('Jan 2027'), isNull);
    expect(readBagDate('2027-01-12'), isNull);
  });
}
