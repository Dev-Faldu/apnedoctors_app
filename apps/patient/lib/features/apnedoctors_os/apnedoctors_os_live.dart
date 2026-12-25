// ApneDoctors OS on the live server (`20261225090000_hospital_os`, `20261225100000_hospital_os_vitals`,
// `20261225120000_hospital_os_work`): the hospital as the reader's role sees it (`hos_board` and `hos_work`), who looked
// for the admin (`hos_audit_list`), and every change the server keeps, each through its own checked function
// (`OsWork`), OPD today (`hos_opd_work`, `20261225140000_hospital_opd`), the desk's tokens (`hos_opd_token`) and
// ambulances coming to the ER (`hos_er_ahead`, `20261225150000_ambulance_er_ahead`). What has no server part yet says it
// switches on soon on the screens, never a sample number.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'apnedoctors_os.dart';

/// The server's role words are the app's own (`admin` … `er`); the owner is the admin.
OsRole osRoleOf(String? w) => OsRole.values.where((r) => r.name == w).firstOrNull ?? OsRole.admin;

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

Avpu _avpu(Object? v) => switch (v) {
  'confused' => Avpu.confused,
  'voice' => Avpu.voice,
  'pain' => Avpu.pain,
  'none' => Avpu.none,
  _ => Avpu.alert,
};

EnquiryWay _way(Object? v) => switch (v) {
  'call' => EnquiryWay.call,
  'walk_in' => EnquiryWay.walkIn,
  'whatsapp' => EnquiryWay.whatsapp,
  _ => EnquiryWay.app,
};

EnquiryState _state(Object? v) => switch (v) {
  'replied' => EnquiryState.replied,
  'booked' => EnquiryState.booked,
  'closed' => EnquiryState.closed,
  _ => EnquiryState.open,
};

BedState _bed(Object? v) => switch (v) {
  'occupied' => BedState.occupied,
  'cleaning' => BedState.cleaning,
  'blocked' => BedState.blocked,
  _ => BedState.free,
};

DateTime? _day(Object? v) {
  final d = v is String ? DateTime.tryParse(v) : null;
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

List<Map<String, dynamic>> _list(Object? v) => [for (final x in (v as List? ?? const [])) (x as Map).cast()];

Urgency _urgency(Object? v) => Urgency.values.where((u) => u.name == v).firstOrNull ?? Urgency.routine;

CaseState _case(Object? v) => switch (v) {
  'in_theatre' => CaseState.inTheatre,
  'done' => CaseState.done,
  _ => CaseState.planned,
};

Shift? _shift(Object? v) => Shift.values.where((x) => x.name == v).firstOrNull;

Payer _payer(Object? v) => Payer.values.where((x) => x.name == v).firstOrNull ?? Payer.cash;

/// The board and the day as the app's hospital: what the server keeps filled in; parts with no server part yet are
/// empty and said as "soon" on their screens.
OsHospital osHospitalFrom(
  Map<String, dynamic> j, {
  Map<String, dynamic> work = const {},
  Map<String, dynamic> stay = const {},
  Map<String, dynamic>? opd,
  List<dynamic> audit = const [],
  List<dynamic> ahead = const [],
  DateTime? now,
}) {
  final role = osRoleOf(j['role'] as String?);
  final t = now ?? DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  final wards = <OsWard>[];
  final beds = <OsBed>[];
  for (final w in (j['wards'] as List? ?? const [])) {
    final ward = (w as Map).cast<String, dynamic>();
    wards.add(OsWard('${ward['id']}', '${ward['name']}'));
    for (final b in (ward['beds'] as List? ?? const [])) {
      final bed = (b as Map).cast<String, dynamic>();
      beds.add(
        OsBed(
          '${bed['id']}',
          '${ward['name']}',
          '${bed['label']}',
          _bed(bed['state']),
          admission: bed['admission'] as String?,
        ),
      );
    }
  }
  final admissions = <OsAdmission>[];
  final admitted = <String>{};
  final vitals = <String, List<OsVitals>>{};
  for (final a in (j['admissions'] as List? ?? const [])) {
    final m = (a as Map).cast<String, dynamic>();
    final done = <Blocker, DateTime?>{for (final b in Blocker.values) b: DateTime(2000)};
    for (final b in (m['blockers'] as List? ?? const [])) {
      final x = (b as Map).cast<String, dynamic>();
      final k = Blocker.values.where((v) => v.name == x['blocker']).firstOrNull;
      if (k != null) done[k] = _at(x['cleared_at']);
    }
    final id = '${m['id']}';
    admissions.add(
      OsAdmission(
        id: id,
        name: '${m['name']}',
        age: (m['age'] as num?)?.toInt() ?? 0,
        ward: '${m['ward']}',
        bed: '${m['bed']}',
        doctor: '${m['doctor']}',
        dept: (m['dept'] as String?) ?? '',
        reason: (m['reason'] as String?) ?? '',
        admitted: _at(m['admitted_at']) ?? DateTime.now(),
        expectedHome: DateTime.tryParse('${m['expected_home']}') ?? DateTime.now(),
        payer: (m['payer'] as String?) ?? 'Self',
        done: done,
      ),
    );
    admitted.add(id);
    if (m['news2'] case final Map<String, dynamic> n when n['resp'] != null) {
      vitals[id] = [
        OsVitals(
          at: _at(n['at']) ?? DateTime.now(),
          resp: (n['resp'] as num).toInt(),
          spo2: (n['spo2'] as num).toInt(),
          oxygen: n['oxygen'] == true,
          systolic: (n['systolic'] as num).toInt(),
          pulse: (n['pulse'] as num).toInt(),
          temp: (n['temp'] as num).toDouble(),
          avpu: _avpu(n['avpu']),
        ),
      ];
    }
  }
  final bills = <String, OsBill>{};
  for (final b in _list(work['bills'])) {
    final id = '${b['admission']}';
    bills[id] = OsBill(
      id,
      [for (final l in _list(b['lines'])) OsBillLine('${l['name']}', _int(l['paise']), id: '${l['id']}')],
      _int(b['deposit']),
      insurerPaise: _int(b['insurer']),
    )..finalised = b['finalised_at'] != null;
  }
  final h = OsHospital(
    name: '${j['name'] ?? ''}',
    city: '${j['city'] ?? ''}',
    deskCode: (j['desk_code'] as String?) ?? '',
    role: role,
    me: '${j['me'] ?? ''}',
    departments: [for (final d in (work['departments'] as List? ?? const [])) '$d'],
    beds: beds,
    admissions: admissions,
    queues: [],
    moves: [],
    tokens: [],
    cases: [
      for (final c in _list(work['ot']))
        OsCase('${c['id']}', '${c['room']}', '${c['surgeon']}', '${c['procedure']}', '${c['patient']}', [
            for (final m in (c['past'] as List? ?? const [])) (m as num).toInt(),
          ], _case(c['state']))
          ..day = _day(c['day'])
          ..start = _at(c['started_at'])
          ..ended = _at(c['ended_at']),
    ],
    er: [
      for (final e in _list(work['er']))
        OsErPatient(
          '${e['id']}',
          '${e['name']}',
          _int(e['age']),
          _int(e['level']),
          _at(e['since']) ?? t,
          (e['words'] as String?) ?? '',
        ),
    ],
    ambulances: [for (final a in ahead) osAmbulanceFrom((a as Map).cast(), t)],
    vitals: vitals,
    doses: [
      for (final d in _list(work['doses']))
        OsDose('${d['id']}', '${d['admission']}', '${d['order']}', _at(d['due']) ?? t)
          ..given = _at(d['given_at'])
          ..givenBy = d['given_by'] as String?,
    ],
    handovers: {
      for (final x in _list(work['handovers']))
        '${x['admission']}': OsHandover('${x['admission']}', '${x['recommendation']}')
          ..signed = _at(x['at'])
          ..signedBy = x['by'] as String?,
    },
    samples: [
      for (final x in _list(work['samples']))
        OsSample(
          '${x['id']}',
          '${x['ward']}',
          '${x['patient']}',
          '${x['test']}',
          '${x['state']}',
          critical: x['critical'] as String?,
          admission: '${x['admission']}',
          seenBy: x['seen_by'] as String?,
        ),
    ],
    studies: [
      for (final x in _list(work['studies']))
        OsStudy(
          '${x['id']}',
          '${x['patient']}',
          '${x['study']}',
          _urgency(x['urgency']),
          _at(x['asked_at']) ?? t,
          '${x['by']}',
          reported: x['reported_at'] != null,
          admission: '${x['admission']}',
        ),
    ],
    indents: [
      for (final x in _list(work['indents']))
        OsIndent(
          '${x['id']}',
          '${x['ward']}',
          [for (final i in (x['items'] as List? ?? const [])) '$i'],
          issued: x['issued_at'] != null,
          issuedBy: x['issued_by'] as String?,
        ),
    ],
    ndps: [
      for (final x in _list(work['ndps']))
        OsNdps(
          '${x['medicine']}',
          _int(x['opening']),
          _int(x['received']),
          _int(x['given']),
          destroyed: _int(x['destroyed']),
        ),
    ],
    bills: bills,
    claims: [
      for (final x in _list(work['claims']))
        OsClaim(
          id: '${x['id']}',
          admission: '${x['admission']}',
          insurer: '${x['insurer']}',
          amountPaise: _int(x['amount']),
          papers: {for (final p in (x['papers'] as List? ?? const [])) '$p'},
          policyDays: today.difference(_day(x['policy_start']) ?? today).inDays,
          roomPaise: _int(x['room']),
          roomLimitPaise: _int(x['room_limit']),
          sumLeftPaise: _int(x['sum_left']),
          accident: x['accident'] == true,
          copayPct: _int(x['copay']),
          second: x['second'] as String?,
        )..sent = _at(x['sent_at']),
    ],
    referrals: [
      for (final x in _list(stay['referrals_out']))
        OsReferral(
          '${x['id']}',
          false,
          '${x['patient']}',
          '${x['to']}',
          '${x['why']}',
          !{'asked', 'patient_no', 'withdrawn'}.contains(x['state']),
          [for (final s in (x['shares'] as List? ?? const [])) '$s'],
          '${x['state']}',
          admission: x['admission'] as String?,
          city: x['city'] as String?,
          answer: x['answer'] as String?,
        ),
      for (final x in _list(stay['referrals_in']))
        OsReferral(
          '${x['id']}',
          true,
          '${x['patient']}',
          '${x['from']}',
          '${x['why']}',
          true,
          [for (final s in (x['shares'] as List? ?? const [])) '$s'],
          '${x['state']}',
          city: x['city'] as String?,
          answer: x['answer'] as String?,
          summary: x['summary'] as String?,
        ),
    ],
    staff: [
      for (final x in _list(work['staff']))
        OsStaff(
          '${x['name']}',
          osRoleOf(x['role'] as String?),
          (x['unit'] as String?) ?? '',
          _shift(x['shift']),
          council: x['council'] as String?,
          registration: x['registration'] as String?,
          expires: _day(x['expires']),
          id: '${x['id']}',
        ),
    ],
    cover: [
      for (final x in _list(work['cover']))
        OsCover('${x['unit']}', _int(x['per_nurse']), _int(x['patients']), ward: '${x['ward']}'),
    ],
    stock: [
      for (final x in _list(work['stock']))
        OsStock(
          '${x['name']}',
          '${x['unit']}',
          _int(x['stock']),
          (x['per_day'] as num?)?.toDouble() ?? 0,
          0,
          id: '${x['id']}',
          approvedQty: (x['approved'] as Map?)?['qty'] as int?,
        )..approved = x['approved'] != null,
    ],
    enquiries: [
      for (final e in (j['enquiries'] as List? ?? const []))
        () {
          final m = (e as Map).cast<String, dynamic>();
          return OsEnquiry(
            '${m['id']}',
            '${m['name']}',
            _way(m['way']),
            '${m['words']}',
            _at(m['asked_at']) ?? DateTime.now(),
            _state(m['state']),
            dept: m['dept'] as String?,
            followUp: _at(m['follow_up']),
          )..repliedAt = _at(m['replied_at']);
        }(),
    ],
    consents: [],
    complaints: [
      for (final x in _list(work['complaints']))
        OsComplaint(
          '${x['id']}',
          '${x['patient']}',
          '${x['words']}',
          _at(x['at']) ?? t,
          acknowledged: _at(x['ack_at']),
          answered: _at(x['answered_at']),
          answer: x['answer'] as String?,
        ),
    ],
    history: [
      for (var d = 0; d < 7; d++)
        [for (final n in ((work['history'] as List?)?.elementAtOrNull(d) as List? ?? const [])) (n as num).toInt()],
    ],
    tariffs: [],
    rates: [
      for (final x in _list(work['rates']))
        OsRate('${x['name']}', {
          Payer.cash: _int(x['cash']),
          Payer.insurer: _int(x['insurer']),
          Payer.corporate: _int(x['corporate']),
          Payer.scheme: _int(x['scheme']),
        }),
    ],
    estimates: [
      for (final x in _list(work['estimates']))
        OsEstimate(
            '${x['id']}',
            '${x['patient']}',
            '${x['procedure']}',
            _payer(x['payer']),
            [for (final l in _list(x['lines'])) OsBillLine('${l['name']}', _int(l['paise']))],
            daysLow: _int(x['low']),
            daysHigh: _int(x['high']),
          )
          ..sent = _at(x['given_at'])
          ..patientYes = _at(x['yes_at']),
    ],
    attendance: [
      for (final t in (j['attendance'] as List? ?? const []))
        () {
          final m = (t as Map).cast<String, dynamic>();
          return OsAttendance('${m['name']}', osRoleOf(m['role'] as String?), _at(m['at']) ?? DateTime.now());
        }(),
    ],
    audit: [
      for (final x in audit)
        () {
          final m = (x as Map).cast<String, dynamic>();
          return OsAudit(
            '${m['who']}',
            osRoleOf(m['role'] as String?),
            '${m['patient']}',
            '${m['what']}',
            _at(m['at']) ?? DateTime.now(),
          );
        }(),
    ],
    fluids: [for (final x in _list(work['fluids'])) OsFluids('${x['admission']}', _int(x['in']), _int(x['out']))],
  );
  h
    ..now = t
    ..today = today
    ..live = true
    ..wards = wards
    ..myUnit = work['my_unit'] as String?
    ..otApproved = {for (final x in _list(work['ot_approved'])) ?_day(x['day']): '${x['by']}'}
    ..complaintDays = _int(work['complaint_days'] ?? 7)
    ..billed = {for (final x in _list(work['billed'])) '${x['dept']}': _int(x['paise'])}
    ..links = {
      for (final x in _list(stay['links']))
        '${x['admission']}': OsStayLink(
          '${x['admission']}',
          '${x['status']}',
          shares: [for (final s in (x['shares'] as List? ?? const [])) '$s'],
          code: x['code'] as String?,
          expires: _at(x['expires_at']),
        ),
    }
    ..summaries = {
      for (final x in _list(stay['summaries']))
        '${x['admission']}': (words: '${x['words']}', by: '${x['by']}', at: _at(x['at']) ?? t),
    }
    ..homeMeds = [
      for (final x in _list(stay['home_meds']))
        OsHomeMed('${x['id']}', '${x['admission']}', '${x['line']}', '${x['by']}', seen: _at(x['seen_at'])),
    ]
    ..forms = [
      for (final x in _list(stay['forms']))
        OsForm(
          '${x['id']}',
          '${x['admission']}',
          '${x['patient']}',
          '${x['title']}',
          '${x['by']}',
          _at(x['at']) ?? t,
          signed: _at(x['signed_at']),
          signedName: x['signed_name'] as String?,
          declined: _at(x['declined_at']),
        ),
    ];
  opdInto(h, opd);
  return h;
}

/// An ambulance coming to this ER as `hos_er_ahead` sends it (AE-03).
OsAmbulanceIn osAmbulanceFrom(Map<String, dynamic> a, DateTime now) {
  final card = a['card'] is Map ? (a['card'] as Map).cast<String, dynamic>() : null;
  List<String> words(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];
  return OsAmbulanceIn(
    id: '${a['id']}',
    service: '${a['service'] ?? 'An ambulance'}',
    vehicle: a['vehicle_reg'] as String?,
    kind: switch (a['vehicle_kind']) {
      'als' => 'Advanced life support',
      'transport' => 'Patient transport',
      'bls' => 'Basic life support',
      _ => null,
    },
    crew: a['crew_name'] as String?,
    name: '${a['name'] ?? ''}',
    age: (a['age'] as num?)?.toInt(),
    note: a['note'] as String?,
    dueAt: _at(a['due_at']) ?? now,
    handedAt: _at(a['handed_at']),
    card: card == null
        ? null
        : (
            blood: card['blood_group'] as String?,
            allergies: words(card['allergies']),
            conditions: words(card['conditions']),
          ),
    cardShared: a['card_shared'] == true,
    als: a['wants'] == 'als',
    seenAt: _at(a['seen_at']),
    seenBy: a['seen_by'] as String?,
  );
}

/// OPD today as `hos_opd_work` sends it (HOP-05): the doctors and their queues, every token, today's asks and the moves
/// worth asking. Null: this reader has no OPD part.
void opdInto(OsHospital h, Map<String, dynamic>? opd) {
  h.opd = opd != null;
  h.queues.clear();
  h.tokens.clear();
  h.moves.clear();
  h.suggestions = [];
  h.opdDepts = [];
  if (opd == null) return;
  h.opdDepts = [for (final d in _list(opd['departments'])) (id: '${d['id']}', name: '${d['name']}')];
  final names = <String, String>{};
  for (final d in _list(opd['doctors'])) {
    names['${d['id']}'] = '${d['name']}';
    h.queues.add(
      OsQueue(
        '${d['name']}',
        (d['department_name'] as String?) ?? '',
        _int(d['waiting']),
        _int(d['minutes']),
        available: d['paused'] != true,
        id: '${d['id']}',
        deptId: d['department'] as String?,
        room: d['room'] as String?,
        mine: d['mine'] == true,
        nowSeeing: (d['now_seeing'] as num?)?.toInt(),
        seen: _int(d['seen']),
      ),
    );
  }
  for (final t in _list(opd['tokens'])) {
    final status = '${t['status']}';
    h.tokens.add(
      OsToken(
        _int(t['token']),
        '${t['name']}',
        names['${t['doctor']}'] ?? '',
        osTokenWords(status),
        walkIn: true,
        id: '${t['id']}',
        doctorId: '${t['doctor']}',
        status: status,
        age: (t['age'] as num?)?.toInt(),
        words: t['words'] as String?,
        onPhone: t['on_phone'] == true,
        code: t['code'] as String?,
        ahead: _int(t['ahead']),
        movedFrom: (t['moved_from'] as num?)?.toInt(),
      ),
    );
  }
  for (final m in _list(opd['moves'])) {
    h.moves.add(
      OsMove(
        '${m['id']}',
        '${m['patient']}',
        _int(m['token']),
        '${m['from']}',
        '${m['to']}',
        _int(m['minutes_now']),
        _int(m['minutes_then']),
        osMoveState(m['state']),
        tokenId: '${m['token_id']}',
        toDoctor: '${m['to_doctor']}',
        onPhone: m['on_phone'] == true,
        mine: m['mine'] == true,
        patientBy: m['patient_by'] as String?,
      ),
    );
  }
  h.suggestions = [
    for (final m in _list(opd['suggestions']))
      OsMove(
        '',
        '${m['patient']}',
        _int(m['token']),
        '${m['from']}',
        '${m['to']}',
        _int(m['minutes_now']),
        _int(m['minutes_then']),
        MoveState.suggested,
        tokenId: '${m['token_id']}',
        toDoctor: '${m['to_doctor']}',
      ),
  ];
}

class SupabaseApneDoctorsOsService implements ApneDoctorsOsService {
  SupabaseApneDoctorsOsService(this.client, this.org);
  final SupabaseClient client;
  final String org;

  Future<OsAnswer<T>> _call<T>(String fn, Map<String, Object?> params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const OsAnswer.no('failed') : OsAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const OsAnswer.no('soon');
      return OsAnswer.no(e.message);
    } catch (_) {
      return const OsAnswer.no('offline');
    }
  }

  @override
  String? open;

  @override
  Future<OsAnswer<OsHospital>> hospital() async {
    // ambulances coming to the ER; a role without the ER's part gets none
    final ahead = _call<List<dynamic>>('hos_er_ahead', {'p_org': org}, (r) => r as List?);
    final results = await Future.wait([
      _call<Map<String, dynamic>>('hos_board', {'p_org': org}, (r) => (r as Map).cast()),
      _call<Map<String, dynamic>>('hos_work', {'p_org': org}, (r) => (r as Map).cast()),
      _call<Map<String, dynamic>>('hos_stay_work', {'p_org': org}, (r) => (r as Map).cast()),
      _call<Map<String, dynamic>?>('hos_opd_work', {'p_org': org}, (r) => r is Map ? r.cast() : <String, dynamic>{}),
    ]);
    final coming = (await ahead).value ?? const [];
    final j = results[0].value;
    if (j == null) return OsAnswer.no(results[0].word ?? 'failed');
    var audit = const <dynamic>[];
    if (j['role'] == 'admin') {
      final a = await _call<List<dynamic>>('hos_audit_list', {'p_org': org}, (r) => r as List?);
      audit = a.value ?? const [];
    }
    return OsAnswer.ok(
      osHospitalFrom(
        j,
        work: results[1].value ?? const {},
        stay: results[2].value ?? const {},
        // an empty map is the server's null: this reader has no OPD part
        opd: switch (results[3].value) {
          final Map<String, dynamic> m when m.isNotEmpty => m,
          _ => null,
        },
        audit: audit,
        ahead: coming,
      ),
    );
  }

  @override
  Future<OsAnswer<bool>> work(OsWork w) => _call(w.fn, {if (w.org) 'p_org': org, ...w.params}, (_) => true);

  @override
  Future<OsAnswer<({String code, DateTime expires})>> stayCode(String admission) =>
      _call('hos_stay_code', {'p_admission': admission}, (r) {
        if (r is! Map || r['code'] is! String) return null;
        return (code: r['code'] as String, expires: _at(r['expires_at']) ?? DateTime.now());
      });

  @override
  Future<OsAnswer<List<({String id, String name, String city})>>> referralPlaces() => _call(
    'hos_referral_places',
    {'p_org': org},
    (r) => [
      for (final x in (r as List? ?? const []))
        (id: '${(x as Map)['id']}', name: '${x['name']}', city: '${x['city'] ?? ''}'),
    ],
  );

  @override
  Future<OsAnswer<bool>> clearBlocker(String admission, Blocker b) =>
      _call('hos_blocker_clear', {'p_admission': admission, 'p_blocker': b.name}, (_) => true);

  @override
  Future<OsAnswer<bool>> bedCleaned(String bed) =>
      _call('hos_bed_state', {'p_bed': bed, 'p_state': 'free'}, (_) => true);

  @override
  Future<OsAnswer<bool>> replyEnquiry(String enquiry, {DateTime? followUp}) => _call('hos_enquiry_reply', {
    'p_enquiry': enquiry,
    'p_state': 'replied',
    'p_follow_up': followUp?.toUtc().toIso8601String(),
  }, (_) => true);

  @override
  Future<OsAnswer<bool>> checkIn(String deskCode) async {
    final r = await _call<Map<String, dynamic>>('hos_attend', {'p_code': deskCode}, (r) => (r as Map).cast());
    if (r.value case final m?) return m['again'] == true ? const OsAnswer.no('already_in') : const OsAnswer.ok(true);
    return OsAnswer.no(r.word ?? 'failed');
  }

  @override
  Future<OsAnswer<bool>> giveDose(String dose) => _call('hos_dose_give', {'p_dose': dose}, (_) => true);

  @override
  Future<OsAnswer<bool>> signHandover(String admission, String recommendation) =>
      _call('hos_handover_sign', {'p_admission': admission, 'p_recommendation': recommendation}, (_) => true);

  @override
  Future<OsAnswer<bool>> approveOt([DateTime? day]) {
    final d = day ?? DateTime.now();
    return _call('hos_ot_approve', {
      'p_org': org,
      'p_day': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
    }, (_) => true);
  }

  @override
  Future<OsAnswer<bool>> issueIndent(String indent) => _call('hos_indent_issue', {'p_indent': indent}, (_) => true);

  @override
  Future<OsAnswer<bool>> finaliseBill(String admission) =>
      _call('hos_bill_finalise', {'p_admission': admission}, (_) => true);

  @override
  Future<OsAnswer<bool>> sendClaim(String claim) => _call('hos_claim_send', {'p_claim': claim}, (_) => true);

  @override
  Future<OsAnswer<bool>> approveReorder(String item, [int? qty]) =>
      _call('hos_reorder_approve', {'p_item': item, 'p_qty': qty ?? 1}, (_) => true);

  @override
  Future<OsAnswer<bool>> erToBed(String patient, String bed, {String? doctor, String? reason, String? payer}) => _call(
    'hos_er_to_bed',
    {'p_er': patient, 'p_bed': bed, 'p_doctor': doctor, 'p_reason': reason, 'p_dept': null, 'p_payer': payer},
    (_) => true,
  );

  @override
  Future<OsAnswer<bool>> answerComplaint(String complaint, String words) =>
      _call('hos_complaint_answer', {'p_complaint': complaint, 'p_answer': words}, (_) => true);

  @override
  Future<OsAnswer<bool>> reportStudy(String study) => _call('hos_study_report', {'p_study': study}, (_) => true);

  @override
  Future<OsAnswer<bool>> sendEstimate(String estimate) =>
      _call('hos_estimate_give', {'p_estimate': estimate}, (_) => true);

  @override
  Future<OsAnswer<OsSlip>> opdToken(String doctor, {required String name, int? age, String? words}) =>
      _call('hos_opd_token', {'p_org': org, 'p_doctor': doctor, 'p_name': name, 'p_age': age, 'p_words': words}, (r) {
        if (r is! Map || r['code'] is! String) return null;
        return (
          id: '${r['id']}',
          token: _int(r['token']),
          code: r['code'] as String,
          doctor: '${r['doctor']}',
          room: r['room'] as String?,
          ahead: _int(r['ahead']),
          minutes: _int(r['minutes']),
        );
      });

  // Consent on the patient's phone is the forms (OS22, `hos_form_send`); the older drawn sample has no server part.
  @override
  Future<OsAnswer<bool>> sendConsent(String consent) async => const OsAnswer.no('soon');
}
