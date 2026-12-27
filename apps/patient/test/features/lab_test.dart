// The lab on the phone (deep 06: M6 … R17; deep 14: L1–L6, COLROUTE, QFLAG, CHAIN): what the server sends read as
// sent, the windows of the day in India's time, Westgard's rules as the server keeps them, and the memory lab keeping
// the deployed migration's rules (`20261224170000_lab_orders`, LB-01–LB-12): a test matches only the lab's own words,
// the same code at the door with five tries, a rejected tube brought back free, a machine's result matched by its tube
// and code, the director's delta line, the critical chain, the pathologist's signature and the release rule.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/partners/lab.dart';
import 'package:apnedoctors/features/partners/lab_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);
final _today = DateTime.utc(2026, 12, 24);
final _tomorrow = DateTime.utc(2026, 12, 25);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

void main() {
  test('LF-01 the windows of the day: words, past ones in India, the time to stop eating', () {
    expect(slotLabel('07-09'), '7–9 am');
    expect(slotLabel('11-13'), '11 am–1 pm');
    expect(slotLabel('13-15'), '1–3 pm');
    // 9:30 am in India: 7–9 has ended, 9–11 hasn't
    expect(slotPast(_today, '07-09', _morning), isTrue);
    expect(slotPast(_today, '09-11', _morning), isFalse);
    expect(slotPast(_tomorrow, '07-09', _morning), isFalse);
    // M6-02: ten hours before tomorrow's 7 am is 9 pm tonight (India's wall clock)
    expect(fastFrom(_tomorrow, '07-09', 10), DateTime.utc(2026, 12, 24, 21));
    expect(fastFrom(_tomorrow, '07-09', 0), isNull);
    expect(testKey('PC-260412'), testKey('pc260412'));
    expect(labInRange(null), isTrue);
    expect(labInRange(' n '), isTrue);
    expect(labInRange('H'), isFalse);
  });

  test('LF-02 what the server sends is read as sent: the patient’s order, the lab’s list, a critical', () {
    final o = LabOrderMine.from({
      'id': 'o1',
      'prescription_id': 'rx1',
      'status': 'signed',
      'how': 'home',
      'day': '2026-12-25',
      'slot': '07-09',
      'for': 'Kamla Sharma',
      'sent_at': '2026-12-24T04:00:00Z',
      'signed_at': '2026-12-24T10:00:00Z',
      'lab': {'id': 'g1', 'name': 'Pathcare Labs', 'city': 'Ahmedabad', 'nabl': 'MC-4411'},
      'doctor': 'Asha Rao',
      'lines': [
        {
          'id': 'l1',
          'written': 'CBC',
          'test_id': 't1',
          'name': 'Complete blood count',
          'price_paise': 35000,
          'tube': 'EDTA (purple)',
          'fasting_hours': 0,
          'can_do': true,
        },
        {'id': 'l2', 'written': 'Thyroid profile', 'can_do': null},
      ],
      'total_paise': 35000,
      'results': [
        {
          'id': 'r1',
          'line_id': 'l1',
          'name': 'Haemoglobin',
          'value': '12.9',
          'unit': 'g/dL',
          'range': '12.0-15.0',
          'flag': 'N',
          'source': 'machine',
          'at': '2026-12-24T09:00:00Z',
          'held': false,
          'critical': false,
        },
      ],
      'waiting': 1,
      'release_at': '2026-12-25T10:00:00Z',
    });
    expect(o.status, LabStatus.signed);
    expect(o.atHome, isTrue);
    expect(o.day, _tomorrow);
    expect(o.lab.nabl, 'MC-4411');
    expect(o.lines.first.title, 'Complete blood count');
    expect(o.lines.last.title, 'Thyroid profile');
    expect(o.lines.last.canDo, isNull);
    expect(o.results.single.fromMachine, isTrue);
    expect(o.waiting, 1);
    expect(o.journey.last.at, isNotNull);

    final list = LabOrgOrders.from({
      'role': 'collector',
      'today': '2026-12-24',
      'orders': [
        {
          'id': 'o2',
          'status': 'accepted',
          'how': 'home',
          'day': '2026-12-24',
          'slot': '07-09',
          'for': 'Vikram Patel',
          'address': '4 Shanti Kunj',
          'code': 'R4V8PX',
          'tubes': ['EDTA (purple)'],
          'fasting_hours': 10,
        },
      ],
    });
    expect(list.role, TeamRole.collector);
    expect(list.homeToday.single.code, 'R4V8PX');
    expect(list.homeToday.single.late(_morning), isTrue);
    expect(list.homeToday.single.tests, 0); // a collector never sees a test's name

    final c = LabCritical.from({
      'id': 'c1',
      'order_id': 'o1',
      'step': 'pathologist',
      'step_at': '2026-12-24T09:00:00Z',
      'created_at': '2026-12-24T08:45:00Z',
      'for': 'Anil Mehta',
      'lab': 'Pathcare Labs',
      'test': 'Glucose, fasting',
      'result': {
        'id': 'r9',
        'line_id': 'l9',
        'name': 'Glucose, fasting',
        'value': '32',
        'flag': 'LL',
        'critical': true,
      },
      'log': [
        {'kind': 'alerted', 'step': 'doctor', 'who': 'Asha Rao', 'at': '2026-12-24T08:45:00Z'},
      ],
    });
    expect(c.open, isTrue);
    expect(c.nextAt, DateTime.utc(2026, 12, 24, 9, 15).toLocal());
    expect(c.phone, isNull);
    expect(c.result.critical, isTrue);
  });

  test('LF-03 Westgard’s rules, as the server keeps them: 1-2s warns, the rest hold the test', () {
    expect(westgard(100, 100, 2, const []), isNull);
    expect(westgard(104.5, 100, 2, const []), '1-2s');
    expect(westgardRejects('1-2s'), isFalse);
    expect(westgard(107, 100, 2, const []), '1-3s');
    expect(westgard(104.5, 100, 2, const [2.2]), '2-2s');
    expect(westgard(104.5, 100, 2, const [], otherZ: -2.3), 'R-4s');
    expect(westgard(102.5, 100, 2, const [1.2, 1.1, 1.4]), '4-1s');
    expect(westgard(100.5, 100, 2, List.filled(9, 0.3)), '10x');
    expect(westgardRejects('10x'), isTrue);
  });

  test('LF-04 M6: labs by how many tests they do in their own words, then price; never by who pays', () async {
    final s = MemoryLabService.sample();
    final labs = (await s.labs(prescription: 'rx-kamla')).value!;
    expect([for (final l in labs) l.name], ['Pathcare Labs', 'Sunrise Diagnostics']);
    expect(labs.first.does, 3); // CBC, Sugar fasting and Vitamin D are its own also-names
    expect(labs.last.does, 2); // Sunrise has no name for "Sugar fasting"
    expect(labs.last.tests[1].name, isNull);
    expect(labs.first.nabl, 'MC-4411');
    expect(labs.first.homeForAll, isTrue);
    expect(labs.last.homeForAll, isFalse);
    expect(labs.first.fastingHours, 10);
    expect((await s.labs(prescription: 'rx-kamla', query: 'sunrise')).value!.single.name, 'Sunrise Diagnostics');
    expect((await s.labs(prescription: 'rx-nobody')).word, 'not_found');
  });

  test(
    'M6-01 a test no lab names: each lab says it checks that one itself, the one that does the most first',
    () async {
      final s = MemoryLabService.sample()..addPrescription('rx-rare', 'Asha Rao', 'Kamla', ['CBC', 'Serum zinc']);
      final labs = (await s.labs(prescription: 'rx-rare')).value!;
      expect(labs, isNotEmpty);
      for (final l in labs) {
        final zinc = l.tests.firstWhere((t) => t.written == 'Serum zinc');
        expect(zinc.name, isNull, reason: 'no lab names it, so none claims it; a person there checks it');
        expect(l.does, lessThan(l.tests.length));
      }
      expect(labs.first.does, greaterThanOrEqualTo(labs.last.does));
    },
  );

  test('LF-05 M6: sending refuses a past window, a short address and a second order for the same tests', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample();
      Future<MAnswer<String>> send({DateTime? day, String slot = '07-09', String? address, String? pin}) => s.send(
        prescription: 'rx-kamla',
        lab: 'o-path',
        how: 'home',
        day: day ?? _tomorrow,
        slot: slot,
        address: address ?? '12 Park Street, Navrangpura',
        pincode: pin ?? '380009',
      );
      expect((await send(day: _today)).word, 'slot_past');
      expect((await send(day: _today.add(const Duration(days: 15)))).word, 'field_invalid:slot');
      expect((await send(address: 'Park')).word, 'field_invalid:address');
      expect((await send(pin: '012345')).word, 'field_invalid:pincode');
      final id = (await send()).value!;
      expect((await send()).word, 'already_sent');
      final mine = (await s.mine()).value!.firstWhere((o) => o.id == id);
      expect(mine.status, LabStatus.sent);
      expect(mine.code, isNull); // no code until the lab says yes
      expect([for (final l in mine.lines) l.title], ['Complete blood count', 'Glucose, fasting', 'Vitamin D (25-OH)']);
      expect([for (final l in mine.lines) l.written], ['CBC', 'Sugar fasting', 'Vitamin D']);
      // cancelled, it can go again
      expect((await s.cancel(id)).ok, isTrue);
      expect((await send()).ok, isTrue);
    });
  });

  test('LF-06 L1: every line decided before yes; a test the lab won’t collect at home is refused there', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample();
      // Kamla's order from the sample: CBC and Sugar fasting matched, "Thyroid profile" for the lab to decide
      expect((await s.accept('lo-kamla', const {}, _tomorrow, '07-09')).word, 'lines_needed');
      // TSH can't be collected at home
      expect((await s.accept('lo-kamla', const {'ll-3': 't-tsh'}, _tomorrow, '07-09')).word, 'not_home');
      final page = (await s.order('lo-kamla')).value!;
      expect(page.lines.last.canDo, isNull); // a refusal changes nothing
      expect((await s.accept('lo-kamla', const {'ll-3': null}, _tomorrow, '07-09')).ok, isTrue);
      final after = (await s.order('lo-kamla')).value!;
      expect(after.status, LabStatus.accepted);
      expect(after.lines.last.canDo, isFalse);
      expect(after.totalPaise, 35000 + 12000);
      expect((await s.accept('lo-kamla', const {'ll-3': null}, _tomorrow, '07-09')).word, 'already_answered');
    });
  });

  test('LF-07 DOOR at the lab: the code typed, five tries, then locked until the patient makes a new one', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample(role: TeamRole.counter);
      final id = s.patientOrder(LabStatus.accepted, home: false);
      const tube = [(barcode: 'PC-777001', tube: 'EDTA (purple)')];
      for (var i = 4; i >= 0; i--) {
        expect((await s.collect(id, tube, code: 'WRONG1')).value!.triesLeft, i);
      }
      expect((await s.collect(id, tube, code: 'K7Q4MP')).word, 'code_locked');
      final fresh = (await s.newCode(id)).value!;
      expect(fresh, isNot('K7Q4MP'));
      expect((await s.collect(id, tube, code: fresh.toLowerCase())).value!.collected, isTrue);
      expect((await s.collect(id, tube, code: fresh)).word, 'too_late');
    });
  });

  test('LF-08 L3: a tube the lab can’t use brings the order back for a free new sample with a new code', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample(role: TeamRole.technician);
      final page = (await s.order('lo-meera')).value!;
      final edta = page.samples.firstWhere((x) => x.tube.startsWith('EDTA'));
      final grey = page.samples.firstWhere((x) => x.tube.startsWith('Fluoride'));
      expect(
        (await s.receive(edta.id, volumeOk: true, rightTube: true, haemolysed: false)).value,
        LabStatus.collected, // one tube still to check
      );
      expect(
        (await s.receive(grey.id, volumeOk: true, rightTube: true, haemolysed: true, rejected: 'haemolysed')).value,
        LabStatus.recollect,
      );
      final o = s.orders['lo-meera']!;
      expect(o.code, isNotNull);
      // at the lab's counter the patient's new code is typed and the new tube collected
      s.actAs(TeamRole.counter);
      const again = [(barcode: 'PC-260499', tube: 'Fluoride (grey)')];
      expect((await s.collect('lo-meera', again, code: 'PC-260412')).word, isNull); // a wrong code is a try, no more
      expect((await s.collect('lo-meera', again, code: o.code)).value!.collected, isTrue);
      s.actAs(TeamRole.technician);
      final next = (await s.order('lo-meera')).value!;
      expect(next.samples.firstWhere((x) => x.id == grey.id).replacedAt, isNotNull);
      final fresh = next.samples.firstWhere((x) => x.barcode == 'PC-260499');
      expect(
        (await s.receive(fresh.id, volumeOk: true, rightTube: true, haemolysed: false)).value,
        LabStatus.received, // the rejected tube no longer holds the order back (LB-05)
      );
      expect((await s.collect('lo-meera', again, code: o.code)).word, 'too_late');
    });
  });

  test(
    'LF-09 L4: a machine’s result is matched by its tube and code; past the delta line it waits for a person',
    () async {
      await _at(_morning, () async {
        final s = MemoryLabService.sample(role: TeamRole.technician);
        // Meera's tubes checked, then pulled from the machine (the barcode matches without its dash)
        final page = (await s.order('lo-meera')).value!;
        for (final t in page.samples) {
          await s.receive(t.id, volumeOk: true, rightTube: true, haemolysed: false);
        }
        expect((await s.pull('lo-meera')).value, 2);
        expect((await s.pull('lo-meera')).value, 0); // never twice
        final after = (await s.order('lo-meera')).value!;
        expect(after.status, LabStatus.testing);
        expect([for (final r in after.results) r.value], ['13.1', '96']);
        expect(after.results.every((r) => r.fromMachine), isTrue);
        // Anil's haemoglobin dropped 25% since his last report: held, and only the owner or pathologist releases it
        expect((await s.release('lr-2')).word, 'not_your_part');
        s.actAs(TeamRole.pathologist);
        expect((await s.release('lr-2')).ok, isTrue);
        expect((await s.release('lr-2')).word, 'not_held');
      });
    },
  );

  test(
    'LF-10 CHAIN: a critical value climbs every 15 minutes nobody sees it; the number only at the last step',
    () async {
      final start = DateTime.utc(2026, 12, 24, 4);
      await _at(start, () async {
        final s = MemoryLabService.sample(role: TeamRole.technician);
        final page = (await s.order('lo-meera')).value!;
        for (final t in page.samples) {
          await s.receive(t.id, volumeOk: true, rightTube: true, haemolysed: false);
        }
        final line = page.lines.firstWhere((l) => l.title.startsWith('Glucose')).id;
        final r = (await s.saveResult(line, name: 'Glucose, fasting', value: '480', unit: 'mg/dL', flag: 'HH')).value!;
        expect(r.critical, isTrue);
        expect((await s.saveResult(line, name: 'Glucose, fasting', value: '48')).word, 'critical_kept');
        final c = s.criticalsKept.values.firstWhere((c) => c.result == r.id);
        expect(c.step, 'doctor');
        s.runChain(start.add(const Duration(minutes: 14)));
        expect(c.step, 'doctor'); // 14 minutes: still with Dr Asha Rao
        s.runChain(start.add(const Duration(minutes: 15)));
        expect(c.step, 'pathologist');
        s.runChain(start.add(const Duration(minutes: 30)));
        s.runChain(start.add(const Duration(minutes: 45)));
        expect(c.step, 'patient');
      });
      // the owner sees the number at the patient step; a technician never does
      await _at(start, () async {
        final owner = MemoryLabService.sample();
        final page = (await owner.order('lo-anil')).value!;
        expect(page.results.any((x) => x.critical), isTrue);
        // one step a run, as the server's job moves it every minute
        for (var m = 0; m <= 30; m += 15) {
          owner.runChain(start.add(Duration(minutes: 120 + m)));
        }
        final list = (await owner.criticals('o-path')).value!;
        expect(list.first.step, 'patient');
        expect(list.first.phone, isNotNull);
        expect((await owner.seen(list.first.id)).ok, isTrue);
        final after = (await owner.criticals('o-path')).value!.firstWhere((x) => x.id == list.first.id);
        expect(after.phone, isNull);
        expect(after.log.last.kind, 'called');
        expect(after.ackedName, 'Anita Joshi');
      });
      await _at(start, () async {
        final tech = MemoryLabService.sample(role: TeamRole.technician);
        for (var m = 0; m <= 30; m += 15) {
          tech.runChain(start.add(Duration(minutes: 120 + m)));
        }
        expect((await tech.criticals('o-path')).value!.every((x) => x.phone == null), isTrue);
      });
      expect((await MemoryLabService.sample(role: TeamRole.collector).criticals('o-path')).word, 'not_your_part');
    },
  );

  test('LF-11 L6: only a pathologist signs, and only with every result in, nothing held and control in', () async {
    await _at(_morning, () async {
      final owner = MemoryLabService.sample();
      expect((await owner.sign('lo-anil')).word, 'not_your_part');
      final p = MemoryLabService.sample(role: TeamRole.pathologist);
      expect((await p.sign('lo-anil')).word, 'results_held'); // Anil's haemoglobin waits past the delta line
      await p.release('lr-2');
      expect((await p.sign('lo-anil')).ok, isTrue);
      expect(p.orders['lo-anil']!.signer, 'Rakesh Patel');
      // TSH broke 2-2s this morning: an order with TSH can't be signed until a control run passes
      final q = (await p.qc('o-path')).value!;
      expect(q.first.name, 'TSH');
      expect(q.first.held, isTrue);
      expect((await p.qcAdd('t-tsh', 1, 2.02, 2.0, 0.2)).value!.held, isFalse);
    });
  });

  test('LF-12 REPORT: in range at once; out of range with the note or after 24 hours; a critical once seen', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample();
      final fresh = s.patientOrder(LabStatus.signed);
      final noted = s.patientOrder(LabStatus.signed, noted: true);
      final dayOn = s.patientOrder(LabStatus.signed, day: true);
      final critical = s.patientOrder(LabStatus.signed, day: true, critical: true, seen: false);
      final seen = s.patientOrder(LabStatus.signed, day: true, critical: true);
      final self = s.patientOrder(LabStatus.signed, self: true);
      final mine = {for (final o in (await s.mine()).value!) o.id: o};
      expect([for (final r in mine[fresh]!.results) r.name], ['Haemoglobin', 'Platelets', 'Vitamin D (25-OH)']);
      expect(mine[fresh]!.waiting, 1);
      expect(mine[fresh]!.releaseAt, isNotNull);
      expect(mine[noted]!.waiting, 0);
      expect(mine[noted]!.releaseAt, isNull);
      expect(mine[dayOn]!.waiting, 0);
      expect(mine[critical]!.waiting, 1); // past 24 hours, but nobody in the chain has seen it
      expect(mine[seen]!.waiting, 0);
      expect(mine[self]!.waiting, 0); // booked without a doctor: every value at once
      expect(mine[self]!.releaseAt, isNull);
    });
  });

  test('LF-13 a collector sees only their own visits: the address, the code and the tubes, never a test', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample(role: TeamRole.collector);
      final list = (await s.orgOrders('o-path')).value!;
      expect(list.role, TeamRole.collector);
      expect([for (final v in list.orders) v.forName], ['Vikram Patel']); // given to Ravi, who is signed in
      expect(list.orders.single.code, isNotNull);
      expect(list.orders.single.tests, 0);
      expect(list.team, isEmpty);
      expect((await s.order('lo-ravi')).value!.code, 'R4V8PX');
      expect((await s.order('lo-farah')).word, 'not_your_part'); // nobody has been given Farah's visit
      expect((await s.catalogue('o-path')).word, 'not_your_part');
      expect((await MemoryLabService.sample(me: 'stranger').orgOrders('o-path')).word, 'not_in_org');
    });
  });

  test('LF-14 the doctor writes a note only on a signed report of a test she ordered', () async {
    await _at(_morning, () async {
      final s = MemoryLabService.sample(doctorMe: true);
      final reports = (await s.myReports()).value!;
      expect(reports.first.waitsForNote, isTrue);
      expect((await s.note('lo-anil', 'Come and see me tomorrow.')).word, 'not_signed');
      expect((await s.note('lo-priya', 'x')).word, 'field_invalid:note');
      expect((await s.note('lo-priya', 'All as expected. Nothing to change.')).ok, isTrue);
      expect((await MemoryLabService.sample().note('lo-priya', 'Hello there')).word, 'not_your_part');
      final crit = (await s.myCriticals()).value!;
      expect(crit.single.forName, 'Anil Mehta');
      expect((await s.seen(crit.single.id)).ok, isTrue);
      expect((await s.myCriticals()).value!.single.open, isFalse);
    });
  });
}
