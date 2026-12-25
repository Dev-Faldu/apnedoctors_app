// ApneDoctors OS in memory: a sample hospital (Sahyog Hospital, Ahmedabad) and the rules the server will keep, so every
// screen is drawn on real behaviour before it is connected. Each role sees and changes only its part.

import 'apnedoctors_os.dart';

class MemoryApneDoctorsOsService implements ApneDoctorsOsService {
  MemoryApneDoctorsOsService({this.role = OsRole.admin, this.offline = false}) : h = sampleHospital(role);

  final OsRole role;
  bool offline;
  final OsHospital h;

  /// Who is signed in, by role, in the sample.
  static String nameFor(OsRole r) => switch (r) {
    OsRole.admin => 'Dr Rajiv Shah',
    OsRole.doctor => 'Dr Anjali Mehta',
    OsRole.nurse => 'Sister Leela Thomas',
    OsRole.reception => 'Komal Shah',
    OsRole.lab => 'Hiren Dave',
    OsRole.radiology => 'Dr Sneha Kapoor',
    OsRole.pharmacy => 'Mahesh Dave',
    OsRole.billing => 'Nilesh Joshi',
    OsRole.insurance => 'Bhavna Rana',
    OsRole.ot => 'Sister Mary Joseph',
    OsRole.er => 'Dr Aamir Sheikh',
  };

  Future<OsAnswer<T>> _do<T>(T Function() f) async {
    if (offline) return const OsAnswer.no('offline');
    try {
      return OsAnswer.ok(f());
    } on _No catch (e) {
      return OsAnswer.no(e.word);
    }
  }

  void _may(Set<OsRole> roles) {
    if (role != OsRole.admin && !roles.contains(role)) throw const _No('not_your_part');
  }

  @override
  Future<OsAnswer<OsHospital>> hospital() => _do(() => h);

  @override
  Future<OsAnswer<bool>> clearBlocker(String admission, Blocker b) => _do(() {
    _may({b.owner});
    final a = h.admission(admission) ?? (throw const _No('not_found'));
    if (b == Blocker.insurance && !a.insured) throw const _No('not_insured');
    if (b == Blocker.bill && h.bills[admission]?.finalised != true) throw const _No('bill_not_final');
    a.done[b] = DateTime.now();
    return true;
  });

  @override
  Future<OsAnswer<bool>> bedCleaned(String bed) => _do(() {
    final b = h.beds.where((x) => x.id == bed).firstOrNull ?? (throw const _No('not_found'));
    if (b.state != BedState.cleaning) throw const _No('not_cleaning');
    b.state = BedState.free;
    return true;
  });

  @override
  Future<OsAnswer<bool>> askMove(String move) => _do(() {
    _may({OsRole.reception, OsRole.doctor});
    final m = h.moves.where((x) => x.id == move).firstOrNull ?? (throw const _No('not_found'));
    if (m.state != MoveState.suggested) throw const _No('already_asked');
    m.state = MoveState.asked;
    return true;
  });

  @override
  Future<OsAnswer<bool>> acceptMove(String move) => _do(() {
    _may({OsRole.doctor});
    final m = h.moves.where((x) => x.id == move).firstOrNull ?? (throw const _No('not_found'));
    if (m.state != MoveState.patientYes) throw const _No('patient_not_yet');
    m.state = MoveState.accepted;
    return true;
  });

  @override
  Future<OsAnswer<bool>> giveDose(String dose) => _do(() {
    _may({OsRole.nurse});
    final d = h.doses.where((x) => x.id == dose).firstOrNull ?? (throw const _No('not_found'));
    if (d.given != null) throw const _No('already_given');
    d
      ..given = DateTime.now()
      ..givenBy = h.me;
    return true;
  });

  @override
  Future<OsAnswer<bool>> signHandover(String admission, String recommendation) => _do(() {
    _may({OsRole.nurse});
    if (recommendation.trim().isEmpty) throw const _No('field_invalid:recommendation');
    final s = h.handovers.putIfAbsent(admission, () => OsHandover(admission, ''));
    s
      ..recommendation = recommendation.trim()
      ..signed = DateTime.now()
      ..signedBy = h.me;
    return true;
  });

  bool otApproved = false;

  @override
  Future<OsAnswer<bool>> approveOt() => _do(() {
    _may({OsRole.ot});
    otApproved = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> issueIndent(String indent) => _do(() {
    _may({OsRole.pharmacy});
    final i = h.indents.where((x) => x.id == indent).firstOrNull ?? (throw const _No('not_found'));
    i.issued = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> finaliseBill(String admission) => _do(() {
    _may({OsRole.billing});
    final b = h.bills[admission] ?? (throw const _No('not_found'));
    b.finalised = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> sendClaim(String claim) => _do(() {
    _may({OsRole.insurance});
    final c = h.claims.where((x) => x.id == claim).firstOrNull ?? (throw const _No('not_found'));
    if (c.sent != null) throw const _No('already_sent');
    c.sent = DateTime.now();
    return true;
  });

  @override
  Future<OsAnswer<bool>> approveReorder(String item) => _do(() {
    _may({});
    final s = h.stock.where((x) => x.name == item).firstOrNull ?? (throw const _No('not_found'));
    s.approved = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> erToBed(String patient, String bed) => _do(() {
    _may({OsRole.er, OsRole.doctor, OsRole.nurse});
    final p = h.er.where((x) => x.id == patient).firstOrNull ?? (throw const _No('not_found'));
    final b = h.beds.where((x) => x.id == bed).firstOrNull ?? (throw const _No('not_found'));
    if (b.state != BedState.free) throw const _No('bed_taken');
    b.state = BedState.occupied;
    p.bed = b.label;
    return true;
  });

  @override
  Future<OsAnswer<bool>> replyEnquiry(String enquiry, {DateTime? followUp}) => _do(() {
    _may({OsRole.reception});
    final q = h.enquiries.where((x) => x.id == enquiry).firstOrNull ?? (throw const _No('not_found'));
    q
      ..state = EnquiryState.replied
      ..repliedAt = DateTime.now()
      ..followUp = followUp;
    return true;
  });

  @override
  Future<OsAnswer<bool>> sendConsent(String consent) => _do(() {
    _may({OsRole.reception, OsRole.doctor});
    final k = h.consents.where((x) => x.id == consent).firstOrNull ?? (throw const _No('not_found'));
    if (k.sent != null) throw const _No('already_sent');
    k.sent = DateTime.now();
    return true;
  });

  @override
  Future<OsAnswer<bool>> answerComplaint(String complaint, String words) => _do(() {
    _may({OsRole.reception});
    if (words.trim().isEmpty) throw const _No('field_invalid:answer');
    final c = h.complaints.where((x) => x.id == complaint).firstOrNull ?? (throw const _No('not_found'));
    c
      ..acknowledged ??= DateTime.now()
      ..answered = DateTime.now()
      ..answer = words.trim();
    return true;
  });

  @override
  Future<OsAnswer<bool>> reportStudy(String study) => _do(() {
    _may({OsRole.radiology});
    final s = h.studies.where((x) => x.id == study).firstOrNull ?? (throw const _No('not_found'));
    s.reported = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> sendEstimate(String estimate) => _do(() {
    _may({OsRole.billing, OsRole.reception, OsRole.insurance});
    final e = h.estimates.where((x) => x.id == estimate).firstOrNull ?? (throw const _No('not_found'));
    if (e.sent != null) throw const _No('already_sent');
    e.sent = DateTime.now();
    return true;
  });

  @override
  Future<OsAnswer<bool>> checkIn(String deskCode) => _do(() {
    final code = deskCode.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (code != h.deskCode) throw const _No('code_wrong');
    if (h.attendance.any((a) => a.name == h.me)) throw const _No('already_in');
    h.attendance.add(OsAttendance(h.me, role, DateTime.now()));
    return true;
  });
}

class _No implements Exception {
  const _No(this.word);
  final String word;
}

/// India's 24 December 2026 at [h]:[m].
DateTime _at(int h, [int m = 0, int day = 24]) => DateTime(2026, 12, day, h, m);

/// The sample hospital, as [role] sees it.
OsHospital sampleHospital(OsRole role) {
  final admissions = [
    OsAdmission(
      id: 'a1',
      name: 'Kamla Ben Patel',
      age: 68,
      ward: 'Ward 2',
      bed: '2-04',
      doctor: 'Dr Anjali Mehta',
      dept: 'General medicine',
      reason: 'Fever and weakness for 5 days; fluids and watch',
      admitted: _at(11, 30, 21),
      expectedHome: _at(12),
      payer: 'Kavach Health',
      done: {Blocker.summary: _at(9, 40), Blocker.medicines: _at(10, 5)},
    ),
    OsAdmission(
      id: 'a2',
      name: 'Rakesh Shah',
      age: 54,
      ward: 'Ward 3',
      bed: '3-01',
      doctor: 'Dr Vikram Desai',
      dept: 'Orthopaedics',
      reason: 'Right knee replacement, 23 Dec',
      admitted: _at(8, 0, 22),
      expectedHome: _at(12, 0, 26),
      payer: 'Kavach Health',
    ),
    OsAdmission(
      id: 'a3',
      name: 'Meera Joshi',
      age: 31,
      ward: 'Ward 1',
      bed: '1-02',
      doctor: 'Dr Neha Iyer',
      dept: 'Obstetrics',
      reason: 'Delivered 23 Dec; mother and baby well',
      admitted: _at(6, 10, 23),
      expectedHome: _at(12),
      payer: 'Self',
      done: {Blocker.summary: _at(9), Blocker.medicines: _at(9, 30), Blocker.bill: _at(10)},
    ),
    OsAdmission(
      id: 'a4',
      name: 'Imran Khan',
      age: 45,
      ward: 'ICU',
      bed: 'ICU-2',
      doctor: 'Dr Anjali Mehta',
      dept: 'General medicine',
      reason: 'Chest pain; watched in the ICU',
      admitted: _at(4, 20),
      expectedHome: _at(12, 0, 28),
      payer: 'Self',
    ),
    OsAdmission(
      id: 'a5',
      name: 'Sunita Rao',
      age: 72,
      ward: 'Ward 2',
      bed: '2-01',
      doctor: 'Dr Anjali Mehta',
      dept: 'General medicine',
      reason: 'Breathless; on oxygen',
      admitted: _at(22, 0, 20),
      expectedHome: _at(12, 0, 25),
      payer: 'PM-JAY',
    ),
  ];
  final beds = [
    OsBed('b1', 'Ward 1', '1-01', BedState.free),
    OsBed('b2', 'Ward 1', '1-02', BedState.occupied, admission: 'a3'),
    OsBed('b3', 'Ward 1', '1-03', BedState.cleaning),
    OsBed('b4', 'Ward 2', '2-01', BedState.occupied, admission: 'a5'),
    OsBed('b5', 'Ward 2', '2-02', BedState.free),
    OsBed('b6', 'Ward 2', '2-03', BedState.free),
    OsBed('b7', 'Ward 2', '2-04', BedState.occupied, admission: 'a1'),
    OsBed('b8', 'Ward 3', '3-01', BedState.occupied, admission: 'a2'),
    OsBed('b9', 'Ward 3', '3-02', BedState.blocked),
    OsBed('b10', 'Ward 3', '3-03', BedState.free),
    OsBed('b11', 'ICU', 'ICU-1', BedState.free),
    OsBed('b12', 'ICU', 'ICU-2', BedState.occupied, admission: 'a4'),
  ];
  return OsHospital(
    name: 'Sahyog Hospital',
    city: 'Ahmedabad',
    deskCode: 'SAHY4P',
    role: role,
    me: MemoryApneDoctorsOsService.nameFor(role),
    departments: const ['General medicine', 'Orthopaedics', 'Obstetrics', 'General surgery', 'Emergency', 'Radiology'],
    beds: beds,
    admissions: admissions,
    queues: [
      OsQueue('Dr Anjali Mehta', 'General medicine', 14, 8),
      OsQueue('Dr Karan Shah', 'General medicine', 3, 8),
      OsQueue('Dr Vikram Desai', 'Orthopaedics', 6, 12),
      OsQueue('Dr Neha Iyer', 'Obstetrics', 4, 15),
    ],
    moves: [
      OsMove('m1', 'Ravi Kumar', 19, 'Dr Anjali Mehta', 'Dr Karan Shah', 50, 10, MoveState.suggested),
      OsMove('m2', 'Pooja Patel', 21, 'Dr Anjali Mehta', 'Dr Karan Shah', 60, 15, MoveState.patientYes),
    ],
    tokens: [
      OsToken(14, 'Asha Verma', 'Dr Anjali Mehta', 'With the doctor'),
      OsToken(15, 'Ravi Kumar', 'Dr Anjali Mehta', 'Checked in'),
      OsToken(16, 'Hasmukh Modi', 'Dr Karan Shah', 'Waiting', walkIn: true),
      OsToken(7, 'Bharat Joshi', 'Dr Vikram Desai', 'Checked in'),
      OsToken(4, 'Sonal Bhatt', 'Dr Neha Iyer', 'Not here yet'),
    ],
    cases: [
      OsCase('c1', 'OT-1', 'Dr Vikram Desai', 'Left knee replacement', 'Hemlata Trivedi', [
        95,
        110,
        102,
        120,
        98,
      ], CaseState.inTheatre)..start = _at(9),
      OsCase('c2', 'OT-1', 'Dr Vikram Desai', 'Arthroscopy, right knee', 'Arjun Nair', [
        45,
        50,
        40,
        55,
      ], CaseState.planned),
      OsCase('c3', 'OT-2', 'Dr Sameer Gupta', 'Laparoscopic gallbladder removal', 'Farida Shaikh', [
        70,
        65,
        80,
        75,
        60,
      ], CaseState.planned),
      OsCase('c4', 'OT-2', 'Dr Sameer Gupta', 'Hernia repair', 'Mohan Lal', [55, 60, 50], CaseState.planned),
    ],
    er: [
      OsErPatient('e1', 'Dinesh Parmar', 60, 2, _at(10, 5), 'Chest tightness for an hour (the crew’s words)'),
      OsErPatient('e2', 'Kiran Solanki', 24, 4, _at(9, 50), 'Cut on the hand; the bleeding has stopped'),
    ],
    ambulances: [
      OsAmbulanceIn(
        'Jeevan Rath Ambulance',
        8,
        'Man, about 50, fell from a scooter, awake, cut on the forehead (crew’s notes)',
      ),
    ],
    vitals: {
      'a5': [
        OsVitals(at: _at(10), resp: 24, spo2: 93, oxygen: true, systolic: 108, pulse: 104, temp: 37.9),
        OsVitals(at: _at(6), resp: 22, spo2: 94, oxygen: true, systolic: 112, pulse: 98, temp: 37.6),
      ],
      'a1': [OsVitals(at: _at(10, 10), resp: 18, spo2: 97, oxygen: false, systolic: 124, pulse: 88, temp: 37.2)],
      'a4': [OsVitals(at: _at(10, 20), resp: 20, spo2: 96, oxygen: false, systolic: 100, pulse: 92, temp: 36.8)],
    },
    doses: [
      OsDose('d1', 'a5', 'Inj. Ceftriaxone 1 g IV, 12-hourly (Dr Anjali Mehta)', _at(10)),
      OsDose(
        'd2',
        'a1',
        'Tab. Paracetamol 650 mg when fever is over 100 °F, at most 3 a day (Dr Anjali Mehta)',
        _at(14),
      ),
      OsDose('d3', 'a4', 'Tab. Aspirin 75 mg once a day after lunch (Dr Anjali Mehta)', _at(14)),
    ],
    handovers: {},
    samples: [
      OsSample(
        's1',
        'Ward 2',
        'Sunita Rao',
        'Blood gas',
        'Resulted',
        critical: 'pCO2 58 mmHg (the lab’s critical line: 55)',
      ),
      OsSample('s2', 'Ward 3', 'Rakesh Shah', 'Haemoglobin', 'In the lab'),
      OsSample('s3', 'ICU', 'Imran Khan', 'Troponin I', 'Collected'),
      OsSample('s4', 'Ward 1', 'Meera Joshi', 'Complete blood count', 'Asked'),
    ],
    studies: [
      OsStudy('st1', 'Imran Khan', 'Chest X-ray', Urgency.stat, _at(9, 55), 'Dr Anjali Mehta'),
      OsStudy('st2', 'Rakesh Shah', 'X-ray, right knee', Urgency.urgent, _at(8, 30), 'Dr Vikram Desai'),
      OsStudy('st3', 'Kamla Ben Patel', 'Ultrasound, abdomen', Urgency.routine, _at(16, 0, 23), 'Dr Anjali Mehta'),
      OsStudy('st4', 'Sunita Rao', 'Chest X-ray', Urgency.urgent, _at(7), 'Dr Anjali Mehta', reported: true),
    ],
    indents: [
      OsIndent('i1', 'Ward 2', const ['Inj. Ceftriaxone 1 g × 6', 'IV set × 4', 'Normal saline 500 ml × 6']),
      OsIndent('i2', 'OT-1', const ['Inj. Fentanyl 100 mcg × 4 (NDPS)']),
    ],
    ndps: [OsNdps('Inj. Fentanyl 100 mcg', 20, 10, 12), OsNdps('Inj. Morphine 10 mg', 15, 0, 3)],
    bills: {
      'a1': OsBill(
        'a1',
        const [
          OsBillLine('General ward, 3 days', 450000),
          OsBillLine('Doctor’s visits', 300000),
          OsBillLine('Lab tests', 280000),
          OsBillLine('Medicines', 395000),
          OsBillLine('IV fluids and consumables', 160000),
        ],
        1000000,
        insurerPaise: 1200000,
      ),
      'a2': OsBill(
        'a2',
        const [
          OsBillLine('Private room, 2 days', 900000),
          OsBillLine('Knee replacement package', 18500000),
          OsBillLine('Implant', 6500000),
          OsBillLine('Physiotherapy, 2 sessions', 120000),
        ],
        5000000,
        insurerPaise: 20000000,
      ),
      'a3': OsBill('a3', const [OsBillLine('Delivery package', 4500000), OsBillLine('Baby’s care', 300000)], 4800000)
        ..finalised = true,
    },
    claims: [
      OsClaim(
        id: 'cl1',
        admission: 'a1',
        insurer: 'Kavach Health',
        amountPaise: 1200000,
        papers: {...claimPapers}..remove('Itemised bill'),
        policyDays: 400,
        roomPaise: 150000,
        roomLimitPaise: 300000,
        sumLeftPaise: 30000000,
      ),
      OsClaim(
        id: 'cl2',
        admission: 'a2',
        insurer: 'Kavach Health',
        amountPaise: 20000000,
        papers: {...claimPapers}
          ..remove('Itemised bill')
          ..remove('Discharge summary'),
        policyDays: 20,
        roomPaise: 450000,
        roomLimitPaise: 400000,
        sumLeftPaise: 50000000,
        copayPct: 10,
        second: 'Suraksha Group Cover',
      ),
    ],
    referrals: [
      OsReferral(
        'r1',
        true,
        'Bharat Joshi',
        'Dr Hetal Mehta, Sunrise Clinic',
        'Knee pain for a year; your view on surgery',
        true,
        const ['X-ray report', 'Last prescription'],
        'Booked',
      ),
      OsReferral(
        'r2',
        false,
        'Imran Khan',
        'Heart Care Institute, Ahmedabad',
        'Coronary angiography',
        false,
        const [],
        'Waiting for his yes',
      ),
    ],
    staff: [
      OsStaff(
        'Dr Anjali Mehta',
        OsRole.doctor,
        'General medicine',
        Shift.morning,
        council: 'Gujarat Medical Council',
        registration: 'G-24518',
        expires: DateTime(2027, 3, 31),
      ),
      OsStaff(
        'Dr Vikram Desai',
        OsRole.doctor,
        'Orthopaedics',
        Shift.morning,
        council: 'Gujarat Medical Council',
        registration: 'G-19302',
        expires: DateTime(2028, 6, 30),
      ),
      OsStaff(
        'Sister Leela Thomas',
        OsRole.nurse,
        'Ward 2',
        Shift.morning,
        council: 'Gujarat Nursing Council',
        registration: 'GNC-55120',
        expires: DateTime(2027, 1, 10),
      ),
      OsStaff(
        'Nurse Priyanka Solanki',
        OsRole.nurse,
        'Ward 2',
        Shift.evening,
        council: 'Gujarat Nursing Council',
        registration: 'GNC-60231',
        expires: DateTime(2028, 2, 1),
      ),
      OsStaff(
        'Nurse Jaya Iyer',
        OsRole.nurse,
        'ICU',
        Shift.morning,
        council: 'Gujarat Nursing Council',
        registration: 'GNC-48810',
        expires: DateTime(2027, 9, 9),
      ),
      OsStaff(
        'Nurse Rehana Shaikh',
        OsRole.nurse,
        'Ward 1',
        Shift.morning,
        council: 'Gujarat Nursing Council',
        registration: 'GNC-51077',
        expires: DateTime(2027, 5, 20),
      ),
      OsStaff('Komal Shah', OsRole.reception, 'Front desk', Shift.morning),
      OsStaff('Nilesh Joshi', OsRole.billing, 'Billing', Shift.morning),
      OsStaff(
        'Mahesh Dave',
        OsRole.pharmacy,
        'Pharmacy',
        Shift.morning,
        council: 'Gujarat State Pharmacy Council',
        registration: 'GSPC-33410',
        expires: DateTime(2026, 12, 31),
      ),
    ],
    cover: [
      OsCover('Ward 2', 6, beds.where((b) => b.ward == 'Ward 2' && b.state == BedState.occupied).length),
      OsCover('ICU', 1, beds.where((b) => b.ward == 'ICU' && b.state == BedState.occupied).length + 1),
      OsCover('Ward 1', 6, beds.where((b) => b.ward == 'Ward 1' && b.state == BedState.occupied).length),
    ],
    stock: [
      OsStock('Knee implant set, size 3', 'sets', 2, .3, 1),
      OsStock('Laparoscopy kit', 'kits', 4, .5, 2),
      OsStock('IV cannula 20G', 'pieces', 180, 22, 0),
      OsStock('Surgical gloves 7.5', 'pairs', 600, 40, 30),
    ],
    enquiries: [
      OsEnquiry(
        'q1',
        'Rekha Desai',
        EnquiryWay.app,
        'Is knee replacement done here, and how long is the stay?',
        _at(9, 50),
        EnquiryState.open,
        dept: 'Orthopaedics',
      ),
      OsEnquiry(
        'q2',
        'A caller, number ending 4410',
        EnquiryWay.call,
        'Wants an MRI tomorrow morning',
        _at(8, 30),
        EnquiryState.open,
        dept: 'Radiology',
      ),
      OsEnquiry(
        'q3',
        'Sanjay Patel',
        EnquiryWay.whatsapp,
        'Visiting hours for the ICU?',
        _at(8, 5),
        EnquiryState.replied,
      )..repliedAt = _at(8, 12),
      OsEnquiry('q4', 'Farhan Ali', EnquiryWay.walkIn, 'Dr Iyer’s OPD days', _at(9, 15), EnquiryState.booked)
        ..repliedAt = _at(9, 18),
    ],
    consents: [
      OsConsent(
        'k1',
        'Hemlata Trivedi',
        'Surgery: left knee replacement',
        'Dr Vikram Desai',
        sent: _at(8, 10),
        signed: _at(8, 40),
      ),
      OsConsent(
        'k2',
        'Farida Shaikh',
        'Surgery and anaesthesia: laparoscopic gallbladder removal',
        'Dr Sameer Gupta',
        sent: _at(9, 30),
      ),
      OsConsent('k3', 'Arjun Nair', 'Arthroscopy, right knee', 'Dr Vikram Desai'),
    ],
    complaints: [
      OsComplaint(
        'p1',
        'Suresh Mehta',
        'Waited 2 hours past my token’s time and nobody told me why.',
        _at(18, 0, 23),
        acknowledged: _at(18, 30, 23),
      ),
      OsComplaint(
        'p2',
        'Nirmala Shah',
        'The bill had a test that was never done.',
        _at(11, 0, 20),
        acknowledged: _at(12, 0, 20),
        answered: _at(16, 0, 21),
        answer: 'You were right; it’s taken off and refunded.',
      ),
    ],
    history: const [
      [14, 12, 15, 13, 16, 12, 14, 15],
      [12, 11, 13, 12, 14, 10, 12, 13],
      [11, 12, 12, 10, 13, 11, 12, 12],
      [12, 13, 11, 12, 12, 14, 11, 13],
      [13, 12, 14, 13, 15, 12, 13, 14],
      [9, 10, 8, 9, 11, 9, 10, 9],
      [6, 7, 5, 6, 8, 6, 7, 6],
    ],
    tariffs: const [],
    rates: const [
      OsRate('General ward, a day', {
        Payer.cash: 150000,
        Payer.insurer: 200000,
        Payer.corporate: 180000,
        Payer.scheme: 100000,
      }),
      OsRate('Doctor’s visit', {Payer.cash: 50000, Payer.insurer: 70000, Payer.corporate: 60000, Payer.scheme: 30000}),
      OsRate('Knee replacement package', {
        Payer.cash: 18500000,
        Payer.insurer: 21000000,
        Payer.corporate: 19500000,
        Payer.scheme: 8000000,
      }),
    ],
    estimates: [
      OsEstimate(
        'es1',
        'Rekha Desai',
        'Right knee replacement',
        Payer.insurer,
        const [
          OsBillLine('Package: surgery, OT, anaesthesia, 4 days in a ward, routine medicines', 21000000),
          OsBillLine('Implant', 6500000),
          OsBillLine('Physiotherapy, 4 sessions', 240000),
        ],
        daysLow: 3,
        daysHigh: 5,
      ),
    ],
    attendance: [
      OsAttendance('Sister Leela Thomas', OsRole.nurse, _at(6, 55)),
      OsAttendance('Nurse Jaya Iyer', OsRole.nurse, _at(6, 58)),
      OsAttendance('Nurse Rehana Shaikh', OsRole.nurse, _at(7, 12), late: true),
      OsAttendance('Dr Anjali Mehta', OsRole.doctor, _at(8, 45)),
    ],
    audit: [
      OsAudit('Nilesh Joshi', OsRole.billing, 'Kamla Ben Patel', 'Bill', _at(10, 20)),
      OsAudit('Sister Leela Thomas', OsRole.nurse, 'Sunita Rao', 'Vitals and rounds', _at(10, 5)),
      OsAudit('Dr Anjali Mehta', OsRole.doctor, 'Imran Khan', 'Chart', _at(9, 10)),
    ],
    fluids: const [OsFluids('a5', 1800, 1250), OsFluids('a4', 1500, 1600)],
  );
}
