// A patient's own hospital stay (deep 07 Y7, Y8a, Y8b, HOME; deep 15 OS12, OS16, OS22, OS26), on
// `20261225130000_hospital_stay` (HST-01 … HST-14). An admission is the hospital's record; it reaches the patient's
// account only after the desk gives them a one-time code and they say yes, choosing what they see: where things are
// (the steps), the bill, the discharge summary as the doctor signed it, the home medicines as the doctor wrote them.
// Forms to sign, referrals that wait for their yes, and who in the hospital opened their stay always show.
//
// Copy, never interpret: the summary and each medicine are shown exactly as written; no step names a condition.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/machines.dart' show MAnswer;

export '../pro/machines.dart' show MAnswer;

/// What the patient chooses to see of a stay.
enum StayShare {
  steps('steps', 'Where things are', 'Ward, bed, the doctor, theatre and the steps to going home'),
  bill('bill', 'The bill', 'Each line, deposits and the insurer’s share'),
  summary('summary', 'The discharge summary', 'Exactly as the doctor signed it'),
  medicines('medicines', 'Medicines for home', 'Each one as the doctor wrote it');

  const StayShare(this.key, this.label, this.line);
  final String key;
  final String label;
  final String line;

  static StayShare? of(Object? k) => values.where((s) => s.key == k).firstOrNull;
}

/// One step on the way home that the hospital keeps (`hos_blockers`), in words that name no condition.
enum StayBlocker {
  summary('summary', 'Discharge summary written'),
  medicines('medicines', 'Medicines for home ready'),
  bill('bill', 'Bill settled'),
  insurance('insurance', 'Insurer’s approval'),
  transport('transport', 'Ride home arranged');

  const StayBlocker(this.key, this.label);
  final String key;
  final String label;

  static StayBlocker? of(Object? k) => values.where((s) => s.key == k).firstOrNull;
}

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
DateTime? _day(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
List<Map<String, dynamic>> _list(Object? v) => [for (final x in (v is List ? v : const [])) (x as Map).cast()];

class StayTheatre {
  const StayTheatre({required this.day, required this.state, this.startedAt, this.endedAt});
  final DateTime day;

  /// planned, in_theatre or done (the OT list's own states; cancelled cases never reach the patient).
  final String state;
  final DateTime? startedAt;
  final DateTime? endedAt;

  static StayTheatre from(Map<String, dynamic> m) => StayTheatre(
    day: _day(m['day']) ?? DateTime(2026),
    state: '${m['state']}',
    startedAt: _at(m['started_at']),
    endedAt: _at(m['ended_at']),
  );
}

class StaySteps {
  const StaySteps({required this.admittedAt, this.dischargedAt, this.theatre = const [], this.blockers = const []});
  final DateTime admittedAt;
  final DateTime? dischargedAt;
  final List<StayTheatre> theatre;
  final List<({StayBlocker blocker, DateTime? clearedAt})> blockers;

  bool get readyToGo => blockers.isNotEmpty && blockers.every((b) => b.clearedAt != null);

  static StaySteps from(Map<String, dynamic> m) => StaySteps(
    admittedAt: _at(m['admitted_at']) ?? DateTime(2026),
    dischargedAt: _at(m['discharged_at']),
    theatre: [for (final t in _list(m['theatre'])) StayTheatre.from(t)],
    blockers: [
      for (final b in _list(m['blockers']))
        if (StayBlocker.of(b['blocker']) case final k?) (blocker: k, clearedAt: _at(b['cleared_at'])),
    ],
  );
}

class StayBill {
  const StayBill({this.lines = const [], this.depositPaise = 0, this.insurerPaise = 0, this.finalisedAt});
  final List<({String name, int paise})> lines;
  final int depositPaise;
  final int insurerPaise;
  final DateTime? finalisedAt;

  int get totalPaise => lines.fold(0, (a, l) => a + l.paise);

  /// What's left after the deposit and the insurer's share; never below zero (anything over is the hospital's to return).
  int get leftPaise => (totalPaise - depositPaise - insurerPaise).clamp(0, 1 << 62);

  static StayBill from(Map<String, dynamic> m) => StayBill(
    lines: [for (final l in _list(m['lines'])) (name: '${l['name']}', paise: _int(l['paise']))],
    depositPaise: _int(m['deposit']),
    insurerPaise: _int(m['insurer']),
    finalisedAt: _at(m['finalised_at']),
  );
}

class StayMed {
  const StayMed({required this.id, required this.line, required this.by, this.seenAt});
  final String id;

  /// Exactly as the doctor wrote it.
  final String line;
  final String by;
  final DateTime? seenAt;
}

class StayForm {
  const StayForm({
    required this.id,
    required this.title,
    required this.words,
    required this.by,
    required this.at,
    this.signedAt,
    this.signedName,
    this.declinedAt,
  });
  final String id;
  final String title;
  final String words;
  final String by;
  final DateTime at;
  final DateTime? signedAt;
  final String? signedName;
  final DateTime? declinedAt;

  bool get open => signedAt == null && declinedAt == null;

  StayForm answered({String? name, required DateTime at}) => StayForm(
    id: id,
    title: title,
    words: words,
    by: by,
    at: this.at,
    signedAt: name == null ? null : at,
    signedName: name,
    declinedAt: name == null ? at : null,
  );

  static StayForm from(Map<String, dynamic> m) => StayForm(
    id: '${m['id']}',
    title: '${m['title']}',
    words: '${m['words']}',
    by: '${m['by']}',
    at: _at(m['at']) ?? DateTime(2026),
    signedAt: _at(m['signed_at']),
    signedName: _text(m['signed_name']),
    declinedAt: _at(m['declined_at']),
  );
}

/// A referral to another hospital: asked (waits for the patient), sent (they said yes), patient_no, accepted, declined,
/// withdrawn.
class StayReferral {
  const StayReferral({
    required this.id,
    required this.to,
    this.city,
    required this.why,
    required this.shares,
    required this.state,
    required this.by,
    required this.at,
    this.answer,
  });
  final String id;
  final String to;
  final String? city;
  final String why;

  /// summary and/or vitals: what goes to the other hospital on a yes.
  final List<String> shares;
  final String state;
  final String by;
  final DateTime at;
  final String? answer;

  bool get waiting => state == 'asked';

  StayReferral withState(String s) =>
      StayReferral(id: id, to: to, city: city, why: why, shares: shares, state: s, by: by, at: at, answer: answer);

  static StayReferral from(Map<String, dynamic> m) => StayReferral(
    id: '${m['id']}',
    to: '${m['to']}',
    city: _text(m['city']),
    why: '${m['why']}',
    shares: [for (final s in (m['shares'] is List ? m['shares'] as List : const [])) '$s'],
    state: '${m['state']}',
    by: '${m['by']}',
    at: _at(m['at']) ?? DateTime(2026),
    answer: _text(m['answer']),
  );
}

/// One open of the stay by someone in the hospital (`hos_audit`, kept and never changed).
typedef StayLook = ({String name, String role, String what, DateTime at});

class Stay {
  const Stay({
    required this.id,
    this.person,
    this.personName,
    required this.shares,
    required this.hospital,
    this.city,
    required this.name,
    required this.status,
    required this.admittedAt,
    this.expectedHome,
    this.dischargedAt,
    this.ward,
    this.bed,
    this.doctor,
    this.steps,
    this.bill,
    this.summary,
    this.medicines,
    this.forms = const [],
    this.referrals = const [],
    this.looked = const [],
  });
  final String id;

  /// Someone the account manages; null for the account's own stay.
  final String? person;
  final String? personName;
  final Set<StayShare> shares;
  final String hospital;
  final String? city;

  /// The name as the desk typed it.
  final String name;

  /// admitted or discharged.
  final String status;
  final DateTime admittedAt;
  final DateTime? expectedHome;
  final DateTime? dischargedAt;
  final String? ward;
  final String? bed;
  final String? doctor;
  final StaySteps? steps;
  final StayBill? bill;
  final ({String words, String by, DateTime at})? summary;
  final List<StayMed>? medicines;
  final List<StayForm> forms;
  final List<StayReferral> referrals;
  final List<StayLook> looked;

  bool get home => status == 'discharged';
  bool get needsYou =>
      forms.any((f) => f.open) || referrals.any((r) => r.waiting) || (medicines?.any((m) => m.seenAt == null) ?? false);

  static Stay from(Map<String, dynamic> m) {
    final summary = m['summary'] is Map ? (m['summary'] as Map).cast<String, dynamic>() : null;
    return Stay(
      id: '${m['id']}',
      person: _text(m['person']),
      personName: _text(m['person_name']),
      shares: {for (final s in (m['shares'] is List ? m['shares'] as List : const [])) ?StayShare.of(s)},
      hospital: '${m['hospital']}',
      city: _text(m['city']),
      name: '${m['name']}',
      status: '${m['status']}',
      admittedAt: _at(m['admitted_at']) ?? DateTime(2026),
      expectedHome: _day(m['expected_home']),
      dischargedAt: _at(m['discharged_at']),
      ward: _text(m['ward']),
      bed: _text(m['bed']),
      doctor: _text(m['doctor']),
      steps: m['steps'] is Map ? StaySteps.from((m['steps'] as Map).cast()) : null,
      bill: m['bill'] is Map ? StayBill.from((m['bill'] as Map).cast()) : null,
      summary: summary == null
          ? null
          : (words: '${summary['words']}', by: '${summary['by']}', at: _at(summary['at']) ?? DateTime(2026)),
      medicines: m['medicines'] is List
          ? [
              for (final x in _list(m['medicines']))
                StayMed(id: '${x['id']}', line: '${x['line']}', by: '${x['by']}', seenAt: _at(x['seen_at'])),
            ]
          : null,
      forms: [for (final f in _list(m['forms'])) StayForm.from(f)],
      referrals: [for (final r in _list(m['referrals'])) StayReferral.from(r)],
      looked: [
        for (final l in _list(m['looked']))
          (name: '${l['name']}', role: '${l['role']}', what: '${l['what']}', at: _at(l['at']) ?? DateTime(2026)),
      ],
    );
  }
}

typedef StayPreview = ({String hospital, String? city, String name, DateTime admittedAt, String status});

/// A code typed the way a person types it: any case, spaces and dashes (the server reads it the same way).
String stayCodeOf(String typed) => typed.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

abstract class StayService {
  Future<MAnswer<StayPreview>> preview(String code);
  Future<MAnswer<String>> join(String code, String? person, Set<StayShare> shares);
  Future<MAnswer<List<Stay>>> mine();
  Future<MAnswer<bool>> setShares(String link, Set<StayShare> shares);
  Future<MAnswer<bool>> end(String link);
  Future<MAnswer<bool>> medsSeen(String link);
  Future<MAnswer<bool>> answerForm(String form, {required bool sign, String? name});
  Future<MAnswer<bool>> answerReferral(String referral, {required bool yes});
}

class SupabaseStayService implements StayService {
  SupabaseStayService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions).
  SupabaseStayService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
    : client = null;

  final SupabaseClient? client;
  final Future<Object?> Function(String fn, Map<String, Object?>? params)? rpc;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await (rpc?.call(fn, params) ?? client!.rpc<dynamic>(fn, params: params)).timeout(
        const Duration(seconds: 12),
      );
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<StayPreview>> preview(String code) => _call('stay_preview', {'p_code': code}, (r) {
    if (r is! Map) return null;
    return (
      hospital: '${r['hospital']}',
      city: _text(r['city']),
      name: '${r['name']}',
      admittedAt: _at(r['admitted_at']) ?? DateTime(2026),
      status: '${r['status']}',
    );
  });

  @override
  Future<MAnswer<String>> join(String code, String? person, Set<StayShare> shares) => _call('stay_join', {
    'p_code': code,
    'p_person': person,
    'p_shares': [for (final s in shares) s.key],
  }, (r) => r == null ? null : '$r');

  @override
  Future<MAnswer<List<Stay>>> mine() => _call('my_stays', null, (r) => [for (final m in _list(r)) Stay.from(m)]);

  @override
  Future<MAnswer<bool>> setShares(String link, Set<StayShare> shares) => _call('stay_shares', {
    'p_link': link,
    'p_shares': [for (final s in shares) s.key],
  }, (_) => true);

  @override
  Future<MAnswer<bool>> end(String link) => _call('stay_end', {'p_link': link}, (_) => true);

  @override
  Future<MAnswer<bool>> medsSeen(String link) => _call('stay_meds_seen', {'p_link': link}, (_) => true);

  @override
  Future<MAnswer<bool>> answerForm(String form, {required bool sign, String? name}) =>
      _call('stay_form_answer', {'p_form': form, 'p_sign': sign, 'p_name': name}, (_) => true);

  @override
  Future<MAnswer<bool>> answerReferral(String referral, {required bool yes}) =>
      _call('stay_referral_answer', {'p_referral': referral, 'p_yes': yes}, (_) => true);
}

final stayServiceProvider = Provider<StayService>((ref) => SupabaseStayService(ref.watch(supabaseProvider)));

/// The server's rules in memory, for the atlas and the screen tests: one waiting code, Ba's stay at Sahyog Hospital
/// once linked (or already linked with [sample]).
class MemoryStayService implements StayService {
  MemoryStayService({this.now, this.code = 'SHY7K2MQ', this.codeExpired = false, this.used = false});

  /// Ba (Kamla Sharma) in Ward 2, bed 2-01 at Sahyog Hospital, linked by Priya through her, sharing everything; with
  /// [home], discharged with her summary signed and home medicines written.
  factory MemoryStayService.sample({DateTime? now, bool home = false, bool waiting = true}) {
    final s = MemoryStayService(now: now, used: true);
    s.stays.add(sampleStay(now ?? DateTime.now(), home: home, waiting: waiting));
    return s;
  }

  final DateTime? now;
  final String code;
  final bool codeExpired;
  bool used;
  final List<Stay> stays = [];
  final List<String> calls = [];

  DateTime get _now => now ?? DateTime.now();

  @override
  Future<MAnswer<StayPreview>> preview(String typed) async {
    calls.add('preview');
    final c = stayCodeOf(typed);
    if (c != code) return const MAnswer.no('code_wrong');
    if (used) return const MAnswer.no('code_used');
    if (codeExpired) return const MAnswer.no('code_expired');
    return MAnswer.ok((
      hospital: 'Sahyog Hospital',
      city: 'Ahmedabad',
      name: 'Kamla Sharma',
      admittedAt: _now.subtract(const Duration(days: 2)),
      status: 'admitted',
    ));
  }

  @override
  Future<MAnswer<String>> join(String typed, String? person, Set<StayShare> shares) async {
    calls.add('join');
    final p = await preview(typed);
    if (!p.ok) return MAnswer.no(p.word!);
    used = true;
    final base = sampleStay(_now, waiting: false);
    final s = _with(base, id: 'stay-1', person: person, personName: person == null ? null : 'Ba', shares: shares);
    stays.add(s);
    return const MAnswer.ok('stay-1');
  }

  @override
  Future<MAnswer<List<Stay>>> mine() async {
    calls.add('mine');
    return MAnswer.ok([for (final s in stays) _with(s, shares: s.shares)]);
  }

  int _find(String id) => stays.indexWhere((s) => s.id == id);

  @override
  Future<MAnswer<bool>> setShares(String link, Set<StayShare> shares) async {
    calls.add('shares');
    final i = _find(link);
    if (i < 0) return const MAnswer.no('not_found');
    stays[i] = _with(stays[i], shares: shares);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> end(String link) async {
    calls.add('end');
    final i = _find(link);
    if (i < 0) return const MAnswer.no('not_found');
    stays.removeAt(i);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> medsSeen(String link) async {
    calls.add('meds_seen');
    final i = _find(link);
    if (i < 0) return const MAnswer.no('not_found');
    final s = stays[i];
    if (!s.shares.contains(StayShare.medicines)) return const MAnswer.no('not_shared');
    _full[s.id] = [for (final m in _meds(s)) StayMed(id: m.id, line: m.line, by: m.by, seenAt: m.seenAt ?? _now)];
    stays[i] = _with(s, shares: s.shares);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> answerForm(String form, {required bool sign, String? name}) async {
    calls.add('form');
    for (var i = 0; i < stays.length; i++) {
      final s = stays[i];
      final j = s.forms.indexWhere((f) => f.id == form);
      if (j < 0) continue;
      if (!s.forms[j].open) return const MAnswer.no('already_answered');
      final n = name?.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (sign && (n == null || n.length < 2 || n.length > 80 || RegExp(r'[0-9]').hasMatch(n))) {
        return const MAnswer.no('field_invalid:name');
      }
      final forms = [...s.forms]..[j] = s.forms[j].answered(name: sign ? n : null, at: _now);
      stays[i] = _with(s, shares: s.shares, forms: forms);
      return const MAnswer.ok(true);
    }
    return const MAnswer.no('not_found');
  }

  @override
  Future<MAnswer<bool>> answerReferral(String referral, {required bool yes}) async {
    calls.add('referral');
    for (var i = 0; i < stays.length; i++) {
      final s = stays[i];
      final j = s.referrals.indexWhere((r) => r.id == referral);
      if (j < 0) continue;
      if (!s.referrals[j].waiting) return const MAnswer.no('already_answered');
      final refs = [...s.referrals]..[j] = s.referrals[j].withState(yes ? 'sent' : 'patient_no');
      stays[i] = _with(s, shares: s.shares, referrals: refs);
      return const MAnswer.ok(true);
    }
    return const MAnswer.no('not_found');
  }

  // Everything the hospital keeps for a stay; what the patient sees is cut by their shares, as `stay_json` does.
  final Map<String, List<StayMed>> _full = {};
  final Map<String, Stay> _whole = {};

  List<StayMed> _meds(Stay s) => _full[s.id] ?? _whole[s.id]?.medicines ?? s.medicines ?? const [];

  Stay _with(
    Stay s, {
    String? id,
    String? person,
    String? personName,
    required Set<StayShare> shares,
    List<StayForm>? forms,
    List<StayReferral>? referrals,
  }) {
    final key = id ?? s.id;
    final whole = _whole.putIfAbsent(key, () => s);
    bool on(StayShare x) => shares.contains(x);
    return Stay(
      id: key,
      person: person ?? s.person,
      personName: personName ?? s.personName,
      shares: shares,
      hospital: whole.hospital,
      city: whole.city,
      name: whole.name,
      status: whole.status,
      admittedAt: whole.admittedAt,
      expectedHome: whole.expectedHome,
      dischargedAt: whole.dischargedAt,
      ward: on(StayShare.steps) ? whole.ward : null,
      bed: on(StayShare.steps) ? whole.bed : null,
      doctor: on(StayShare.steps) ? whole.doctor : null,
      steps: on(StayShare.steps) ? whole.steps : null,
      bill: on(StayShare.bill) ? whole.bill : null,
      summary: on(StayShare.summary) ? whole.summary : null,
      medicines: on(StayShare.medicines) ? (_full[key] ?? whole.medicines ?? const []) : null,
      forms: forms ?? s.forms,
      referrals: referrals ?? s.referrals,
      looked: whole.looked,
    );
  }
}

/// Ba's stay at Sahyog Hospital, as the hospital keeps it: admitted two days ago after a fall, X-ray done, theatre
/// planned or done, a form and a referral waiting (with [waiting]); with [home], discharged today.
Stay sampleStay(DateTime now, {bool home = false, bool waiting = true}) {
  final admitted = DateTime(now.year, now.month, now.day, 10, 15).subtract(const Duration(days: 2));
  final day = DateTime(now.year, now.month, now.day);
  final cleared = home ? now.subtract(const Duration(hours: 2)) : null;
  return Stay(
    id: 'stay-1',
    person: 'ba',
    personName: 'Ba',
    shares: StayShare.values.toSet(),
    hospital: 'Sahyog Hospital',
    city: 'Ahmedabad',
    name: 'Kamla Sharma',
    status: home ? 'discharged' : 'admitted',
    admittedAt: admitted,
    expectedHome: home ? day : day.add(const Duration(days: 1)),
    dischargedAt: home ? now.subtract(const Duration(minutes: 40)) : null,
    ward: 'Ward 2',
    bed: '2-01',
    doctor: 'Dr Asha Rao',
    steps: StaySteps(
      admittedAt: admitted,
      dischargedAt: home ? now.subtract(const Duration(minutes: 40)) : null,
      theatre: [
        StayTheatre(
          day: day.subtract(const Duration(days: 1)),
          state: 'done',
          startedAt: admitted.add(const Duration(hours: 26)),
          endedAt: admitted.add(const Duration(hours: 27, minutes: 20)),
        ),
      ],
      blockers: [
        (blocker: StayBlocker.summary, clearedAt: home ? cleared : now.subtract(const Duration(hours: 1))),
        (blocker: StayBlocker.medicines, clearedAt: cleared),
        (blocker: StayBlocker.bill, clearedAt: cleared),
        (blocker: StayBlocker.transport, clearedAt: cleared),
      ],
    ),
    bill: StayBill(
      lines: const [
        (name: 'General ward bed, 2 days', paise: 520000),
        (name: 'Theatre and anaesthesia', paise: 1850000),
        (name: 'X-ray, right hip', paise: 90000),
        (name: 'Medicines and supplies', paise: 236000),
      ],
      depositPaise: 1000000,
      finalisedAt: cleared,
    ),
    summary: (
      words:
          'Admitted after a fall at home. X-ray showed a fracture of the right hip. Operated on the next day under '
          'spinal anaesthesia; recovered well. Walking with a frame and support. Review in the clinic after 2 weeks, '
          'stitches out then. Come back straight away if there is fever, the wound is red or leaking, or new pain.',
      by: 'Dr Asha Rao',
      at: now.subtract(const Duration(hours: 1)),
    ),
    medicines: [
      StayMed(id: 'm1', line: 'Tab. Paracetamol 650 mg, when in pain, at most 3 a day, 5 days', by: 'Dr Asha Rao'),
      StayMed(id: 'm2', line: 'Tab. Calcium 500 mg with vitamin D, once a day after lunch, 30 days', by: 'Dr Asha Rao'),
    ],
    forms: [
      if (waiting)
        StayForm(
          id: 'f1',
          title: 'Photos of the wound for her record',
          words:
              'I agree that the ward may take photos of the wound to keep in Kamla Sharma’s record at Sahyog Hospital. '
              'They are seen only by the team caring for her and are not shared outside the hospital.',
          by: 'Pooja at the desk',
          at: now.subtract(const Duration(minutes: 30)),
        ),
      StayForm(
        id: 'f0',
        title: 'Consent for surgery and anaesthesia',
        words:
            'I agree to the operation on the right hip and to spinal anaesthesia. The doctor explained what will be '
            'done, why, and the risks, in a language I understand, and answered my questions.',
        by: 'Dr Asha Rao',
        at: admitted.add(const Duration(hours: 3)),
        signedAt: admitted.add(const Duration(hours: 4)),
        signedName: 'Priya Sharma',
      ),
    ],
    referrals: [
      if (waiting)
        StayReferral(
          id: 'r1',
          to: 'Narmada Heart Institute',
          city: 'Vadodara',
          why: 'A heart rhythm check before she goes home',
          shares: const ['summary'],
          state: 'asked',
          by: 'Dr Asha Rao',
          at: now.subtract(const Duration(hours: 3)),
        ),
    ],
    looked: [
      (name: 'Dr Asha Rao', role: 'doctor', what: 'opened', at: now.subtract(const Duration(hours: 1))),
      (name: 'Sunita', role: 'nurse', what: 'opened', at: now.subtract(const Duration(hours: 2, minutes: 10))),
      (name: 'Kiran', role: 'billing', what: 'opened', at: now.subtract(const Duration(hours: 5))),
    ],
  );
}
