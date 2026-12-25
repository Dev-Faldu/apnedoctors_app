// ApneDoctors OS's day on the live server (`20261225120000_hospital_os_work`, HOS-14 … HOS-27): what `hos_work`
// sends becomes the app's hospital (HOS-L14), every change the app makes names a real server function with its real
// arguments (HOS-L15), and the sample hospital keeps the server's rules (HOS-L16 … HOS-L24).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';

Map<String, dynamic> _board() => {
  'org': 'o-1',
  'name': 'Sabarmati Care Hospital',
  'city': 'Ahmedabad',
  'role': 'admin',
  'me': 'Asha',
  'desk_code': 'K7PM3Q',
  'alerts': [],
  'wards': [
    {
      'id': 'w-2',
      'name': 'Ward 2',
      'beds': [
        {'id': 'b-1', 'label': '2-01', 'state': 'occupied', 'admission': 'a-1'},
      ],
    },
    {'id': 'w-9', 'name': 'ICU', 'beds': []},
  ],
  'admissions': [
    {
      'id': 'a-1',
      'name': 'Kamla Devi',
      'age': 67,
      'ward': 'Ward 2',
      'bed': '2-01',
      'doctor': 'Dr Asha Rao',
      'dept': 'Medicine',
      'payer': 'Kavach Health',
      'expected_home': '2026-12-26',
      'admitted_at': '2026-12-24T04:30:00Z',
      'reason': 'Watch after a fall, as Dr Rao wrote',
      'blockers': [],
    },
  ],
  'enquiries': [],
  'attendance': [],
};

Map<String, dynamic> _work() => {
  'departments': ['Medicine', 'Orthopaedics'],
  'rates': [
    {'name': 'General ward, a day', 'cash': 250000, 'insurer': 300000, 'corporate': 280000, 'scheme': 180000},
  ],
  'doses': [
    {
      'id': 'd-1',
      'admission': 'a-1',
      'order': 'Inj. Ceftriaxone 1 g IV, as Dr Rao wrote',
      'due': '2026-12-25T04:30:00Z',
      'given_at': '2026-12-25T04:35:00Z',
      'given_by': 'Sunita',
    },
  ],
  'fluids': [
    {'admission': 'a-1', 'in': 1200, 'out': 900},
  ],
  'handovers': [
    {'admission': 'a-1', 'recommendation': 'Watch her saturation', 'by': 'Sunita', 'at': '2026-12-25T09:20:00Z'},
  ],
  'ot': [
    {
      'id': 'c-1',
      'day': '2026-12-25',
      'room': 'OT 1',
      'surgeon': 'Dr Desai',
      'procedure': 'Knee replacement',
      'patient': 'Rakesh Shah',
      'state': 'done',
      'started_at': '2026-12-25T03:30:00Z',
      'ended_at': '2026-12-25T05:10:00Z',
      'past': [95, 100, 110],
    },
  ],
  'ot_approved': [
    {'day': '2026-12-25', 'by': 'Imran'},
  ],
  'samples': [
    {
      'id': 's-1',
      'admission': 'a-1',
      'ward': 'Ward 2, bed 2-01',
      'patient': 'Kamla Devi',
      'test': 'Potassium',
      'state': 'resulted',
      'critical': 'K 6.8 mmol/L',
      'seen_by': null,
    },
  ],
  'studies': [
    {
      'id': 'st-1',
      'admission': 'a-1',
      'patient': 'Kamla Devi',
      'study': 'Chest X-ray',
      'urgency': 'urgent',
      'asked_at': '2026-12-25T04:00:00Z',
      'by': 'Dr Asha Rao',
      'reported_at': null,
    },
  ],
  'indents': [
    {
      'id': 'i-1',
      'ward': 'Ward 2',
      'items': ['IV cannula 20G × 10'],
      'issued_at': null,
      'issued_by': null,
    },
  ],
  'ndps': [
    {'medicine': 'Inj. Morphine 10 mg', 'opening': 20, 'received': 10, 'given': 3, 'destroyed': 1},
  ],
  'bills': [
    {
      'admission': 'a-1',
      'lines': [
        {'id': 'l-1', 'name': 'General ward, a day', 'paise': 300000},
      ],
      'deposit': 500000,
      'insurer': 0,
      'finalised_at': null,
    },
  ],
  'claims': [
    {
      'id': 'k-1',
      'admission': 'a-1',
      'insurer': 'Kavach Health',
      'amount': 0,
      'papers': ['Discharge summary'],
      'policy_start': '2026-12-01',
      'room': 300000,
      'room_limit': 250000,
      'sum_left': 50000000,
      'accident': false,
      'copay': 10,
      'second': null,
      'sent_at': null,
    },
  ],
  'stock': [
    {
      'id': 'it-1',
      'name': 'Suture 2-0',
      'unit': 'box',
      'stock': 8,
      'per_day': 2,
      'approved': {'qty': 20, 'by': 'Asha'},
    },
  ],
  'er': [
    {'id': 'e-1', 'name': 'Ravi Patel', 'age': 40, 'level': 2, 'since': '2026-12-25T04:50:00Z', 'words': 'Chest pain'},
  ],
  'staff': [
    {
      'id': 'u-1',
      'name': 'Sunita',
      'role': 'nurse',
      'unit': 'Ward 2',
      'council': 'Gujarat Nursing Council',
      'registration': 'GNC-1182',
      'expires': '2027-02-01',
      'shift': 'morning',
    },
  ],
  'cover': [
    {'ward': 'w-2', 'unit': 'Ward 2', 'per_nurse': 6, 'patients': 1},
  ],
  'my_unit': 'Ward 2',
  'complaints': [
    {
      'id': 'q-1',
      'patient': 'Mehul',
      'words': 'Waited long at billing',
      'at': '2026-12-24T05:00:00Z',
      'ack_at': '2026-12-24T06:00:00Z',
      'answered_at': null,
      'answer': null,
    },
  ],
  'complaint_days': 10,
  'estimates': [
    {
      'id': 'x-1',
      'patient': 'Ramesh',
      'procedure': 'Hernia repair',
      'payer': 'insurer',
      'lines': [
        {'name': 'Surgery', 'paise': 6000000},
      ],
      'low': 2,
      'high': 3,
      'given_at': '2026-12-25T05:00:00Z',
      'yes_at': null,
    },
  ],
  'history': [
    [1, 2, 3, 4, 5, 6, 7, 8],
  ],
  'billed': [
    {'dept': 'Medicine', 'paise': 300000},
  ],
};

/// Every `create function public.<name>(…)` in the migrations, with its arguments; a later one replaces an earlier.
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

void main() {
  test('HOS-L14 the day as the server sends it, by the reader’s role; live, with the wards’ ids', () {
    final h = osHospitalFrom(_board(), work: _work(), now: DateTime(2026, 12, 25, 10, 30));
    expect((h.live, h.myUnit, h.complaintDays), (true, 'Ward 2', 10));
    expect([for (final w in h.wards) (w.id, w.name)], [('w-2', 'Ward 2'), ('w-9', 'ICU')]);
    expect(h.departments, ['Medicine', 'Orthopaedics']);
    expect(h.rates.single.byPayer[Payer.scheme], 180000);
    expect((h.doses.single.givenBy, h.doses.single.given != null), ('Sunita', true));
    expect((h.fluids.single.inMl, h.fluids.single.outMl, h.fluids.single.balance), (1200, 900, 300));
    expect(h.handovers['a-1']!.recommendation, 'Watch her saturation');
    final c = h.cases.single;
    expect((c.state, c.day, c.ended != null), (CaseState.done, DateTime(2026, 12, 25), true));
    expect(c.past, [95, 100, 110]);
    expect(h.otApproved[DateTime(2026, 12, 25)], 'Imran');
    final s = h.samples.single;
    expect(
      (s.state, s.critical, s.admission, sampleStateLabel(s.state)),
      ('resulted', 'K 6.8 mmol/L', 'a-1', 'Result in'),
    );
    expect((h.studies.single.urgency, h.studies.single.reported), (Urgency.urgent, false));
    expect(h.indents.single.items, ['IV cannula 20G × 10']);
    expect(h.ndps.single.balance, 26);
    final b = h.bills['a-1']!;
    expect((b.totalPaise, b.depositPaise, b.lines.single.id, b.finalised), (300000, 500000, 'l-1', false));
    final k = h.claims.single;
    expect((k.policyDays, k.copayPct), (24, 10));
    expect(k.papers, {'Discharge summary'});
    expect(claimFlags(k), isNotEmpty); // a 24-day-old policy and a room over its limit
    final st = h.stock.single;
    expect((st.id, st.approved, st.approvedQty, st.daysLeft), ('it-1', true, 20, 4));
    expect((h.er.single.level, h.er.single.words), (2, 'Chest pain'));
    final x = h.staff.single;
    expect((x.id, x.role, x.shift, x.registration), ('u-1', OsRole.nurse, Shift.morning, 'GNC-1182'));
    expect((h.cover.single.ward, h.cover.single.nursesNeeded), ('w-2', 1));
    expect((h.complaints.single.acknowledged != null, h.complaints.single.answered), (true, null));
    final e = h.estimates.single;
    expect((e.payer, e.totalPaise, e.sent != null, e.patientYes), (Payer.insurer, 6000000, true, null));
    expect(h.history.first, [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(h.billed, {'Medicine': 300000});
    // still empty on the live server: OPD tokens, queues, moves, referrals, consent on the phone, ambulances
    expect([h.tokens, h.queues, h.moves, h.referrals, h.consents, h.ambulances].every((l) => l.isEmpty), isTrue);
  });

  test('HOS-L14 a role the server shows no part of the day gets empty lists, never a sample', () {
    final h = osHospitalFrom(_board(), now: DateTime(2026, 12, 25, 10));
    expect([h.doses, h.cases, h.samples, h.stock, h.staff, h.estimates].every((l) => l.isEmpty), isTrue);
    expect((h.bills.isEmpty, h.otApproved.isEmpty, h.live), (true, true, true));
  });

  test('HOS-L15 every change the app sends names a deployed function with exactly its arguments', () {
    final fns = _serverFunctions();
    final d = DateTime(2026, 12, 25);
    final v = OsVitals(
      at: d,
      resp: 18,
      spo2: 97,
      oxygen: false,
      systolic: 120,
      pulse: 80,
      temp: 36.8,
      avpu: Avpu.alert,
    );
    final all = [
      OsWork.ward('Ward 2'),
      OsWork.bed('w', '2-01'),
      OsWork.dept('Medicine'),
      OsWork.rate('Ward', const {}),
      OsWork.admit(bed: 'b', name: 'K', age: 60, reason: 'r', doctor: 'Dr', expected: d),
      OsWork.vitals('a', v),
      OsWork.expectedHome('a', d),
      OsWork.discharge('a'),
      OsWork.dose('a', 'o', d),
      OsWork.fluids('a', 1, 1),
      OsWork.otCase(d, 'OT 1', 'Dr', 'p', 'n'),
      OsWork.otState('c', 'done'),
      OsWork.sample('a', 't'),
      OsWork.sampleState('s', 'collected'),
      OsWork.critical('s', 'v'),
      OsWork.seen('s'),
      OsWork.study('a', 'x', Urgency.routine),
      OsWork.indent('Ward 2', ['x']),
      OsWork.ndps('m', 'given', 1, patient: 'p'),
      OsWork.billLine('a', 'n', 1),
      OsWork.billLineRemove('l'),
      OsWork.deposit('a', 1),
      OsWork.insurerShare('a', 1),
      OsWork.claim(admission: 'a', policyStart: d, roomPaise: 1, roomLimitPaise: 1, sumLeftPaise: 1),
      OsWork.paper('k', 'Discharge summary', true),
      OsWork.storeItem('n', 'u', 1),
      OsWork.storeMove('i', 'used', 1),
      OsWork.erAdd('n', 1, 1, 'w'),
      OsWork.erLeft('e'),
      OsWork.erReady('r'),
      OsWork.erReceive('r', 2, age: 40),
      OsWork.staff('u'),
      OsWork.roster('u', d, Shift.night),
      OsWork.cover('w', 6),
      OsWork.complaint('p', 'words'),
      OsWork.complaintAck('q'),
      OsWork.estimate(patient: 'p', procedure: 'x', payer: Payer.cash, lines: const [], daysLow: 1, daysHigh: 2),
      OsWork.estimateYes('x'),
      OsWork.enquiry('n', EnquiryWay.walkIn, 'w'),
      OsWork.summary('a', 'words'),
      OsWork.homeMed('a', 'Tab. X'),
      OsWork.homeMedRemove('m'),
      OsWork.form('a', 't', 'words'),
      OsWork.referral('a', 'o', 'why', const ['summary']),
      OsWork.referralAnswer('r', accept: true),
      OsWork.referralWithdraw('r'),
      OsWork.otBook('a', d, 'OT 1', 'Dr', 'p'),
      OsWork.opdDoctor('m', dept: 'd', minutes: 10, room: 'Room 4'),
      OsWork.opdPause('q', true),
      OsWork.opdDoctorRemove('q'),
      OsWork.opdStep('t', 'called'),
      OsWork.opdMoveAsk('t', 'q'),
      OsWork.opdMoveDesk('m', yes: true),
      OsWork.opdMoveDecide('m', accept: true),
      OsWork.opdMoveWithdraw('m'),
    ];
    for (final w in all) {
      final sent = {if (w.org) 'p_org', ...w.params.keys};
      expect(fns[w.fn], sent, reason: w.fn);
    }
    expect(OsWork.enquiry('n', EnquiryWay.walkIn, 'w').params['p_way'], 'walk_in');
    expect(OsWork.vitals('a', v).params['p_avpu'], 'alert');
    expect(OsWork.roster('u', d, null).params['p_shift'], isNull);
  });

  test('HOS-L16 a dose is ticked once, never more than an hour early', () async {
    final s = MemoryApneDoctorsOsService(role: OsRole.nurse);
    final h = (await s.hospital()).value!;
    expect((await s.work(OsWork.dose('a5', 'Inj. X', h.now))).word, 'not_your_part');
    final doc = MemoryApneDoctorsOsService(role: OsRole.doctor);
    expect(
      (await doc.work(OsWork.dose('a5', 'Inj. X as written', DateTime.now().add(const Duration(hours: 3))))).ok,
      isTrue,
    );
  });

  test('HOS-L17 a sample moves one step at a time; a critical value waits for a doctor’s seen', () async {
    final lab = MemoryApneDoctorsOsService(role: OsRole.lab);
    expect((await lab.work(OsWork.sampleState('s4', 'received'))).word, 'sample_state');
    expect((await lab.work(OsWork.sampleState('s4', 'collected'))).ok, isTrue);
    expect((await lab.work(OsWork.critical('s4', 'K 6.8'))).word, 'sample_state');
    expect((await lab.work(OsWork.sampleState('s4', 'received'))).ok, isTrue);
    expect((await lab.work(OsWork.critical('s4', 'K 6.8 mmol/L'))).ok, isTrue);
    expect((await lab.work(OsWork.seen('s4'))).word, 'not_your_part');
    final doc = MemoryApneDoctorsOsService(role: OsRole.doctor);
    expect((await doc.work(OsWork.seen('s1'))).ok, isTrue);
    expect((await doc.work(OsWork.seen('s1'))).word, 'already_seen');
  });

  test('HOS-L18 the NDPS register: opening once, a dose given needs the patient, never more than it holds', () async {
    final ph = MemoryApneDoctorsOsService(role: OsRole.pharmacy);
    expect((await ph.work(OsWork.ndps('Inj. Morphine 10 mg', 'opening', 5))).word, 'already_opened');
    expect((await ph.work(OsWork.ndps('Inj. Morphine 10 mg', 'given', 1))).word, 'field_invalid');
    expect((await ph.work(OsWork.ndps('Inj. Morphine 10 mg', 'given', 99, patient: 'Imran Khan'))).word, 'ndps_short');
    expect((await ph.work(OsWork.ndps('Inj. Morphine 10 mg', 'destroyed', 2))).ok, isTrue);
    final n = (await ph.hospital()).value!.ndps.firstWhere((x) => x.medicine == 'Inj. Morphine 10 mg');
    expect((n.destroyed, n.balance), (2, 10));
  });

  test('HOS-L19 a final bill takes no line; the insurer’s share only where an insurer pays', () async {
    final b = MemoryApneDoctorsOsService(role: OsRole.billing);
    expect((await b.work(OsWork.billLine('a1', 'Dressing', 50000))).ok, isTrue);
    expect((await b.finaliseBill('a1')).ok, isTrue);
    expect((await b.work(OsWork.billLine('a1', 'Dressing', 50000))).word, 'bill_final');
    expect((await b.work(OsWork.insurerShare('a3', 100))).word, 'not_your_part');
    final ins = MemoryApneDoctorsOsService(role: OsRole.insurance);
    final self = (await ins.hospital()).value!.admissions.firstWhere((a) => !a.insured);
    expect((await ins.work(OsWork.insurerShare(self.id, 100))).word, 'not_insured');
  });

  test('HOS-L20 a claim’s papers are only the insurer’s six; a sent claim can’t change', () async {
    final ins = MemoryApneDoctorsOsService(role: OsRole.insurance);
    expect((await ins.work(OsWork.paper('cl1', 'A photo of the patient', true))).word, 'paper_unknown');
    expect((await ins.work(OsWork.paper('cl1', 'Itemised bill', true))).ok, isTrue);
    expect((await ins.sendClaim('cl1')).ok, isTrue);
    expect((await ins.work(OsWork.paper('cl1', 'Itemised bill', false))).word, 'already_sent');
  });

  test('HOS-L21 stores: never used past the shelf; only the admin approves a reorder', () async {
    final ph = MemoryApneDoctorsOsService(role: OsRole.pharmacy);
    expect((await ph.work(OsWork.storeItem('Suture 2-0', 'box', 4))).ok, isTrue);
    final it = (await ph.hospital()).value!.stock.firstWhere((x) => x.name == 'Suture 2-0');
    expect((await ph.work(OsWork.storeMove(it.id, 'used', 5))).word, 'not_enough');
    expect((await ph.work(OsWork.storeMove(it.id, 'used', 3))).ok, isTrue);
    expect((await ph.approveReorder(it.id, 10)).word, 'not_your_part');
    expect((await ph.work(OsWork.storeItem('suture 2-0', 'box', 1))).word, 'item_exists');
  });

  test('HOS-L22 an estimate is given before its yes; a complaint is acknowledged once', () async {
    final r = MemoryApneDoctorsOsService(role: OsRole.reception);
    expect(
      (await r.work(
        OsWork.estimate(
          patient: 'Ramesh',
          procedure: 'Hernia repair',
          payer: Payer.cash,
          lines: const [OsBillLine('Surgery', 4500000)],
          daysLow: 2,
          daysHigh: 3,
        ),
      )).ok,
      isTrue,
    );
    final e = (await r.hospital()).value!.estimates.first;
    expect((await r.work(OsWork.estimateYes(e.id))).word, 'not_given');
    expect((await r.sendEstimate(e.id)).ok, isTrue);
    expect((await r.work(OsWork.estimateYes(e.id))).ok, isTrue);
    expect((await r.work(OsWork.estimateYes(e.id))).word, 'already_yes');
    expect((await r.work(OsWork.complaint('Mehul', 'Waited long at billing'))).ok, isTrue);
    final c = (await r.hospital()).value!.complaints.last;
    expect((await r.work(OsWork.complaintAck(c.id))).ok, isTrue);
    expect((await r.work(OsWork.complaintAck(c.id))).word, 'already_acknowledged');
  });

  test('HOS-L23 an admission takes only a free bed; discharge only once nothing holds them', () async {
    final r = MemoryApneDoctorsOsService(role: OsRole.reception);
    final h = (await r.hospital()).value!;
    final taken = h.beds.firstWhere((b) => b.state == BedState.occupied);
    final free = h.beds.firstWhere((b) => b.state == BedState.free);
    OsWork admit(String bed) => OsWork.admit(
      bed: bed,
      name: 'Ravi Patel',
      age: 40,
      reason: 'Chest pain, watch',
      doctor: 'Dr Rao',
      expected: h.today,
    );
    expect((await r.work(admit(taken.id))).word, 'bed_taken');
    expect((await r.work(admit(free.id))).ok, isTrue);
    final doc = MemoryApneDoctorsOsService(role: OsRole.doctor);
    final held = (await doc.hospital()).value!.admissions.firstWhere((a) => !a.readyToGo);
    expect((await doc.work(OsWork.discharge(held.id))).word, 'still_held');
  });

  test('HOS-L24 settings are the admin’s; a nurse adds no ward and no rate', () async {
    final n = MemoryApneDoctorsOsService(role: OsRole.nurse);
    expect((await n.work(OsWork.ward('Ward 9'))).word, 'not_your_part');
    expect((await n.work(OsWork.rate('A day', const {Payer.cash: 100}))).word, 'not_your_part');
    final a = MemoryApneDoctorsOsService();
    expect((await a.work(OsWork.ward('Ward 9'))).ok, isTrue);
    expect((await a.work(OsWork.ward('ward 9'))).word, 'ward_exists');
    final w = (await a.hospital()).value!.wards.firstWhere((x) => x.name == 'Ward 9');
    expect((await a.work(OsWork.bed(w.id, '9-01'))).ok, isTrue);
    expect((await a.work(OsWork.bed(w.id, '9-01'))).word, 'bed_exists');
  });
}
