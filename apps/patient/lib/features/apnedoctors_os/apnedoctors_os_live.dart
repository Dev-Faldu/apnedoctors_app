// ApneDoctors OS on the live server (`20261225090000_hospital_os`, `20261225100000_hospital_os_vitals`): the hospital as
// the reader's role sees it (`hos_board`), who looked for the admin (`hos_audit_list`), and the changes the server
// keeps today: a blocker cleared by whose it is, a bed cleaned, an enquiry answered, a shift started by the desk code.
// Every other part of OS answers `soon`: the screens say it switches on soon, never a sample number.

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

/// The board as the app's hospital: what the server keeps filled in, every other part empty (said as "soon" on its
/// screen).
OsHospital osHospitalFrom(Map<String, dynamic> j, {List<dynamic> audit = const [], DateTime? now}) {
  final role = osRoleOf(j['role'] as String?);
  final beds = <OsBed>[];
  for (final w in (j['wards'] as List? ?? const [])) {
    final ward = (w as Map).cast<String, dynamic>();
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
  final h = OsHospital(
    name: '${j['name'] ?? ''}',
    city: '${j['city'] ?? ''}',
    deskCode: (j['desk_code'] as String?) ?? '',
    role: role,
    me: '${j['me'] ?? ''}',
    departments: const [],
    beds: beds,
    admissions: admissions,
    queues: [],
    moves: [],
    tokens: [],
    cases: [],
    er: [],
    ambulances: [],
    vitals: vitals,
    doses: [],
    handovers: {},
    samples: [],
    studies: [],
    indents: [],
    ndps: [],
    bills: {},
    claims: [],
    referrals: [],
    staff: [],
    cover: [],
    stock: [],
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
    complaints: [],
    history: List.generate(7, (_) => <int>[]),
    tariffs: [],
    rates: [],
    estimates: [],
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
    fluids: [],
  );
  final t = now ?? DateTime.now();
  h
    ..now = t
    ..today = DateTime(t.year, t.month, t.day);
  return h;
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
  Future<OsAnswer<OsHospital>> hospital() async {
    final board = await _call<Map<String, dynamic>>('hos_board', {'p_org': org}, (r) => (r as Map).cast());
    final j = board.value;
    if (j == null) return OsAnswer.no(board.word ?? 'failed');
    var audit = const <dynamic>[];
    if (j['role'] == 'admin') {
      final a = await _call<List<dynamic>>('hos_audit_list', {'p_org': org}, (r) => r as List?);
      audit = a.value ?? const [];
    }
    return OsAnswer.ok(osHospitalFrom(j, audit: audit));
  }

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

  // The parts of OS with no server part yet.
  static const _soon = OsAnswer<bool>.no('soon');
  @override
  Future<OsAnswer<bool>> askMove(String move) async => _soon;
  @override
  Future<OsAnswer<bool>> acceptMove(String move) async => _soon;
  @override
  Future<OsAnswer<bool>> giveDose(String dose) async => _soon;
  @override
  Future<OsAnswer<bool>> signHandover(String admission, String recommendation) async => _soon;
  @override
  Future<OsAnswer<bool>> approveOt() async => _soon;
  @override
  Future<OsAnswer<bool>> issueIndent(String indent) async => _soon;
  @override
  Future<OsAnswer<bool>> finaliseBill(String admission) async => _soon;
  @override
  Future<OsAnswer<bool>> sendClaim(String claim) async => _soon;
  @override
  Future<OsAnswer<bool>> approveReorder(String item) async => _soon;
  @override
  Future<OsAnswer<bool>> erToBed(String patient, String bed) async => _soon;
  @override
  Future<OsAnswer<bool>> sendConsent(String consent) async => _soon;
  @override
  Future<OsAnswer<bool>> answerComplaint(String complaint, String words) async => _soon;
  @override
  Future<OsAnswer<bool>> reportStudy(String study) async => _soon;
  @override
  Future<OsAnswer<bool>> sendEstimate(String estimate) async => _soon;
}
