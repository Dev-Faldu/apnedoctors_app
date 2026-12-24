import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;
export 'lab.dart' show labSlots, slotLabel, slotPast;

/// Home care (deep 14: HC1 shifts, HC2 the visit note), as `20261224190000_home_care` keeps it. An agency's own
/// services in its own words and its nurses (what each does, her registration as printed, roughly where she starts).
/// A patient asks the one agency they choose for a service in a window, at their address, a woman nurse if they want
/// one, in their own words, and what their doctor wrote only if they say so. The rules propose a nurse (her service, a
/// woman when asked, free then, nearest, fewest visits) and a person confirms; nothing is placed by itself. A nurse
/// sees only her own visits; the patient's code at the door; her note in her words, signed with her registration, then
/// the patient sees it. The counter never reads a note.

enum CareStatus {
  requested,
  confirmed,
  onWay,
  arrived,
  done,
  declined,
  cancelled,
  missed;

  static CareStatus from(Object? s) => switch (s) {
    'confirmed' => confirmed,
    'on_way' => onWay,
    'arrived' => arrived,
    'done' => done,
    'declined' => declined,
    'cancelled' => cancelled,
    'missed' => missed,
    _ => requested,
  };

  bool get live => this == requested || this == confirmed || this == onWay || this == arrived;

  /// The patient can still call it off (before she leaves).
  bool get cancellable => this == requested || this == confirmed;
}

/// When a sugar reading was taken, as she said it.
enum SugarWhen {
  fasting('fasting', 'Fasting'),
  afterFood('after_food', 'After food'),
  random('random', 'Any time');

  const SugarWhen(this.key, this.label);
  final String key;
  final String label;

  static SugarWhen? from(Object? s) => switch (s) {
    'fasting' => fasting,
    'after_food' => afterFood,
    'random' => random,
    _ => null,
  };
}

class CareService {
  const CareService({
    required this.id,
    required this.name,
    this.also = const [],
    required this.minutes,
    required this.pricePaise,
    this.active = true,
  });

  factory CareService.from(Map<String, dynamic> r) => CareService(
    id: '${r['id']}',
    name: '${r['name'] ?? ''}',
    also: [for (final x in (r['also'] as List? ?? const [])) '$x'],
    minutes: (r['minutes'] as num?)?.toInt() ?? 60,
    pricePaise: (r['price_paise'] as num?)?.toInt() ?? 0,
    active: r['active'] != false,
  );

  final String id;
  final String name;
  final List<String> also;
  final int minutes;
  final int pricePaise;
  final bool active;

  Map<String, Object?> json() => {
    'name': name,
    'also': also,
    'minutes': minutes,
    'price_paise': pricePaise,
    'active': active,
  };
}

class CareNurse {
  const CareNurse({
    required this.userId,
    required this.name,
    this.woman = false,
    this.services = const [],
    this.registration,
    this.hasBase = false,
  });

  factory CareNurse.from(Map<String, dynamic> r) => CareNurse(
    userId: '${r['user_id']}',
    name: '${r['name'] ?? ''}',
    woman: r['woman'] == true,
    services: [for (final x in (r['services'] as List? ?? const [])) '$x'],
    registration: r['registration'] as String?,
    hasBase: r['has_base'] == true,
  );

  final String userId;
  final String name;
  final bool woman;
  final List<String> services;
  final String? registration;
  final bool hasBase;
}

class CareSetup {
  const CareSetup({required this.role, this.mayEdit = false, this.services = const [], this.nurses = const []});

  factory CareSetup.from(Map<String, dynamic> r) => CareSetup(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    mayEdit: r['may_edit'] == true,
    services: [for (final x in (r['services'] as List? ?? const [])) CareService.from((x as Map).cast())],
    nurses: [for (final x in (r['nurses'] as List? ?? const [])) CareNurse.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool mayEdit;
  final List<CareService> services;
  final List<CareNurse> nurses;
}

/// The nurse the rules would choose, or anyone else who could take it (HC1).
class CareCandidate {
  const CareCandidate({required this.userId, required this.name, this.woman = false, this.km, this.visits = 0});

  factory CareCandidate.from(Map<String, dynamic> r) => CareCandidate(
    userId: '${r['user_id']}',
    name: '${r['name'] ?? ''}',
    woman: r['woman'] == true,
    km: (r['km'] as num?)?.toDouble(),
    visits: (r['visits'] as num?)?.toInt() ?? 0,
  );

  final String userId;
  final String name;
  final bool woman;
  final double? km;
  final int visits;
}

/// What a nurse wrote at the visit (HC2): vitals as the numbers she took, the care she gave, her notes.
class VisitNote {
  const VisitNote({
    this.bpSys,
    this.bpDia,
    this.pulse,
    this.tempC,
    this.spo2,
    this.sugar,
    this.sugarWhen,
    this.care,
    this.notes,
    this.writtenAt,
    this.signedAt,
    this.signer,
    this.signerRegistration,
  });

  factory VisitNote.from(Map<String, dynamic> r) => VisitNote(
    bpSys: (r['bp_sys'] as num?)?.toInt(),
    bpDia: (r['bp_dia'] as num?)?.toInt(),
    pulse: (r['pulse'] as num?)?.toInt(),
    tempC: (r['temp_c'] as num?)?.toDouble(),
    spo2: (r['spo2'] as num?)?.toInt(),
    sugar: (r['sugar'] as num?)?.toInt(),
    sugarWhen: SugarWhen.from(r['sugar_when']),
    care: r['care'] as String?,
    notes: r['notes'] as String?,
    writtenAt: DateTime.tryParse('${r['written_at'] ?? ''}'),
    signedAt: DateTime.tryParse('${r['signed_at'] ?? ''}'),
    signer: r['signer'] as String?,
    signerRegistration: r['signer_registration'] as String?,
  );

  final int? bpSys;
  final int? bpDia;
  final int? pulse;
  final double? tempC;
  final int? spo2;
  final int? sugar;
  final SugarWhen? sugarWhen;
  final String? care;
  final String? notes;
  final DateTime? writtenAt;
  final DateTime? signedAt;
  final String? signer;
  final String? signerRegistration;

  bool get signed => signedAt != null;

  /// The numbers she took, each as she took it ("128/82", "76 a minute"); none of ours.
  List<(String, String)> get vitals => [
    if (bpSys != null && bpDia != null) ('Blood pressure', '$bpSys/$bpDia'),
    if (pulse != null) ('Pulse', '$pulse a minute'),
    if (tempC != null) ('Temperature', '${tempC!.toStringAsFixed(1)} °C'),
    if (spo2 != null) ('Oxygen', '$spo2%'),
    if (sugar != null) ('Sugar', '$sugar mg/dL${sugarWhen == null ? '' : ', ${sugarWhen!.label.toLowerCase()}'}'),
  ];

  Map<String, Object?> json() => {
    'bp_sys': bpSys,
    'bp_dia': bpDia,
    'pulse': pulse,
    'temp_c': tempC,
    'spo2': spo2,
    'sugar': sugar,
    'sugar_when': sugar == null ? null : sugarWhen?.key,
    'care': care,
    'notes': notes,
  };
}

/// One visit as the agency sees it (HC1): on its day, and opened.
class CareVisit {
  const CareVisit({
    required this.id,
    required this.forName,
    this.serviceId,
    required this.name,
    this.minutes = 60,
    this.pricePaise = 0,
    required this.day,
    required this.slot,
    required this.status,
    this.pincode = '',
    this.address = '',
    this.wantsWoman = false,
    this.words,
    this.rxDoctor,
    this.rxLines = const [],
    this.nurseId,
    this.nurse,
    this.declinedReason,
    this.kmKnown = false,
    this.proposal,
    this.noteSigned = false,
    this.noteStarted = false,
    this.role = TeamRole.counter,
    this.mine = false,
    this.candidates,
    this.codeLocked = false,
    this.maySign = false,
    this.note,
  });

  factory CareVisit.from(Map<String, dynamic> r) => CareVisit(
    id: '${r['id']}',
    forName: '${r['for_name'] ?? ''}',
    serviceId: r['service_id'] as String?,
    name: '${r['name'] ?? ''}',
    minutes: (r['minutes'] as num?)?.toInt() ?? 60,
    pricePaise: (r['price_paise'] as num?)?.toInt() ?? 0,
    day: DateTime.tryParse('${r['day']}T00:00:00Z') ?? DateTime.utc(2026),
    slot: '${r['slot'] ?? '09-11'}',
    status: CareStatus.from(r['status']),
    pincode: '${r['pincode'] ?? ''}',
    address: '${r['address'] ?? ''}',
    wantsWoman: r['wants_woman'] == true,
    words: r['words'] as String?,
    rxDoctor: r['rx_doctor'] as String?,
    rxLines: [for (final x in (r['rx_lines'] as List? ?? const [])) '$x'],
    nurseId: r['nurse_id'] as String?,
    nurse: r['nurse'] as String?,
    declinedReason: r['declined_reason'] as String?,
    kmKnown: r['km_known'] == true,
    proposal: r['proposal'] is Map ? CareCandidate.from((r['proposal'] as Map).cast()) : null,
    noteSigned: r['note_signed'] == true,
    noteStarted: r['note_started'] == true,
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    mine: r['mine'] == true,
    candidates: r['candidates'] is List
        ? [for (final x in r['candidates'] as List) CareCandidate.from((x as Map).cast())]
        : null,
    codeLocked: r['code_locked'] == true,
    maySign: r['may_sign'] == true,
    note: r['note'] is Map ? VisitNote.from((r['note'] as Map).cast()) : null,
  );

  final String id;
  final String forName;
  final String? serviceId;
  final String name;
  final int minutes;
  final int pricePaise;
  final DateTime day;
  final String slot;
  final CareStatus status;
  final String pincode;
  final String address;
  final bool wantsWoman;
  final String? words;
  final String? rxDoctor;
  final List<String> rxLines;
  final String? nurseId;
  final String? nurse;
  final String? declinedReason;
  final bool kmKnown;
  final CareCandidate? proposal;
  final bool noteSigned;
  final bool noteStarted;
  final TeamRole role;
  final bool mine;
  final List<CareCandidate>? candidates;
  final bool codeLocked;
  final bool maySign;
  final VisitNote? note;

  /// Still to place with a nurse.
  bool get toPlace => status == CareStatus.requested;
}

class CareDayNurse {
  const CareDayNurse({required this.userId, required this.name, this.woman = false, this.visits = 0});

  factory CareDayNurse.from(Map<String, dynamic> r) => CareDayNurse(
    userId: '${r['user_id']}',
    name: '${r['name'] ?? ''}',
    woman: r['woman'] == true,
    visits: (r['visits'] as num?)?.toInt() ?? 0,
  );

  final String userId;
  final String name;
  final bool woman;
  final int visits;
}

class CareDay {
  const CareDay({required this.role, required this.day, this.visits = const [], this.nurses = const []});

  factory CareDay.from(Map<String, dynamic> r) => CareDay(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    day: DateTime.tryParse('${r['day']}T00:00:00Z') ?? DateTime.utc(2026),
    visits: [for (final x in (r['visits'] as List? ?? const [])) CareVisit.from((x as Map).cast())],
    nurses: [for (final x in (r['nurses'] as List? ?? const [])) CareDayNurse.from((x as Map).cast())],
  );

  final TeamRole role;
  final DateTime day;
  final List<CareVisit> visits;
  final List<CareDayNurse> nurses;

  List<CareVisit> get toPlace => [
    for (final v in visits)
      if (v.toPlace) v,
  ];
}

/// An agency the patient can ask (by name, never by who pays).
class CareAgency {
  const CareAgency({
    required this.id,
    required this.name,
    this.city,
    this.womanNurse = false,
    this.services = const [],
  });

  factory CareAgency.from(Map<String, dynamic> r) => CareAgency(
    id: '${r['id']}',
    name: '${r['name'] ?? ''}',
    city: r['city'] as String?,
    womanNurse: r['woman_nurse'] == true,
    services: [for (final x in (r['services'] as List? ?? const [])) CareService.from((x as Map).cast())],
  );

  final String id;
  final String name;
  final String? city;
  final bool womanNurse;
  final List<CareService> services;
}

/// A home visit as the patient sees it.
class MyCareVisit {
  const MyCareVisit({
    required this.id,
    required this.agency,
    required this.orgId,
    required this.forName,
    required this.name,
    this.minutes = 60,
    this.pricePaise = 0,
    required this.day,
    required this.slot,
    this.address = '',
    this.wantsWoman = false,
    this.words,
    this.rxDoctor,
    this.rxLines = const [],
    required this.status,
    this.nurse,
    this.code,
    this.codeLocked = false,
    this.declinedReason,
    this.requestedAt,
    this.onWayAt,
    this.arrivedAt,
    this.doneAt,
    this.note,
  });

  factory MyCareVisit.from(Map<String, dynamic> r) => MyCareVisit(
    id: '${r['id']}',
    agency: '${r['agency'] ?? ''}',
    orgId: '${r['org_id'] ?? ''}',
    forName: '${r['for_name'] ?? ''}',
    name: '${r['name'] ?? ''}',
    minutes: (r['minutes'] as num?)?.toInt() ?? 60,
    pricePaise: (r['price_paise'] as num?)?.toInt() ?? 0,
    day: DateTime.tryParse('${r['day']}T00:00:00Z') ?? DateTime.utc(2026),
    slot: '${r['slot'] ?? '09-11'}',
    address: '${r['address'] ?? ''}',
    wantsWoman: r['wants_woman'] == true,
    words: r['words'] as String?,
    rxDoctor: r['rx_doctor'] as String?,
    rxLines: [for (final x in (r['rx_lines'] as List? ?? const [])) '$x'],
    status: CareStatus.from(r['status']),
    nurse: r['nurse'] as String?,
    code: r['code'] as String?,
    codeLocked: r['code_locked'] == true,
    declinedReason: r['declined_reason'] as String?,
    requestedAt: DateTime.tryParse('${r['requested_at'] ?? ''}'),
    onWayAt: DateTime.tryParse('${r['on_way_at'] ?? ''}'),
    arrivedAt: DateTime.tryParse('${r['arrived_at'] ?? ''}'),
    doneAt: DateTime.tryParse('${r['done_at'] ?? ''}'),
    note: r['note'] is Map ? VisitNote.from((r['note'] as Map).cast()) : null,
  );

  final String id;
  final String agency;
  final String orgId;
  final String forName;
  final String name;
  final int minutes;
  final int pricePaise;
  final DateTime day;
  final String slot;
  final String address;
  final bool wantsWoman;
  final String? words;
  final String? rxDoctor;
  final List<String> rxLines;
  final CareStatus status;
  final String? nurse;
  final String? code;
  final bool codeLocked;
  final String? declinedReason;
  final DateTime? requestedAt;
  final DateTime? onWayAt;
  final DateTime? arrivedAt;
  final DateTime? doneAt;
  final VisitNote? note;
}

/// What the patient asks for (HCARE).
class CareAsk {
  const CareAsk({
    required this.service,
    required this.day,
    required this.slot,
    required this.address,
    required this.pincode,
    this.lat,
    this.lng,
    this.wantsWoman = false,
    this.words,
    this.prescription,
  });

  final String service;
  final DateTime day;
  final String slot;
  final String address;
  final String pincode;
  final double? lat;
  final double? lng;
  final bool wantsWoman;
  final String? words;
  final String? prescription;
}

abstract class HomeCareService {
  Future<MAnswer<CareSetup>> setup(String org);
  Future<MAnswer<String>> saveService(String org, String? id, CareService service);
  Future<MAnswer<bool>> saveNurse(String org, String user, {required List<String> services, String? registration});
  Future<MAnswer<CareDay>> day(String org, DateTime day);
  Future<MAnswer<CareVisit>> visit(String id);
  Future<MAnswer<String>> assign(String visit, String nurse);
  Future<MAnswer<bool>> decline(String visit, String reason);

  /// `on_way`, `missed`, or `arrived` with the patient's code; an `arrived` with the wrong code answers
  /// `wrong_code:<tries left>`.
  Future<MAnswer<CareStatus>> step(String visit, String step, {String? code});
  Future<MAnswer<bool>> saveNote(String visit, VisitNote note);
  Future<MAnswer<bool>> signNote(String visit);

  Future<MAnswer<List<CareAgency>>> agencies([String? query]);
  Future<MAnswer<String>> ask(CareAsk ask);
  Future<MAnswer<List<MyCareVisit>>> mine();
  Future<MAnswer<bool>> cancel(String visit);
  Future<MAnswer<String>> newCode(String visit);
}

class SupabaseHomeCareService implements HomeCareService {
  SupabaseHomeCareService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(
        e.message == 'field_invalid' && (e.details ?? '') != '' ? 'field_invalid:${e.details}' : e.message,
      );
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  static Map<String, dynamic> _map(Object? raw) => (raw as Map? ?? const {}).cast();

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<MAnswer<CareSetup>> setup(String org) =>
      _call('homecare_setup', {'p_org': org}, (r) => CareSetup.from(_map(r)));

  @override
  Future<MAnswer<String>> saveService(String org, String? id, CareService service) => _call('homecare_service_save', {
    'p_org': org,
    'p_id': id,
    'p_service': service.json(),
  }, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<bool>> saveNurse(String org, String user, {required List<String> services, String? registration}) =>
      _call('homecare_staff_save', {
        'p_org': org,
        'p_user': user,
        'p_staff': {'services': services, 'registration': registration},
      }, (_) => true);

  @override
  Future<MAnswer<CareDay>> day(String org, DateTime day) =>
      _call('org_homecare_day', {'p_org': org, 'p_day': _date(day)}, (r) => CareDay.from(_map(r)));

  @override
  Future<MAnswer<CareVisit>> visit(String id) =>
      _call('homecare_visit', {'p_visit': id}, (r) => CareVisit.from(_map(r)));

  @override
  Future<MAnswer<String>> assign(String visit, String nurse) =>
      _call('homecare_assign', {'p_visit': visit, 'p_nurse': nurse}, (r) => '${_map(r)['nurse'] ?? ''}');

  @override
  Future<MAnswer<bool>> decline(String visit, String reason) =>
      _call('homecare_decline', {'p_visit': visit, 'p_reason': reason}, (_) => true);

  @override
  Future<MAnswer<CareStatus>> step(String visit, String step, {String? code}) async {
    final got = await _call('homecare_step', {'p_visit': visit, 'p_step': step, 'p_code': code}, _map);
    final r = got.value;
    if (r == null) return MAnswer.no(got.word ?? 'failed');
    if (step == 'arrived' && r['arrived'] == false) return MAnswer.no('wrong_code:${r['tries_left'] ?? 0}');
    return MAnswer.ok(CareStatus.from(r['status']));
  }

  @override
  Future<MAnswer<bool>> saveNote(String visit, VisitNote note) =>
      _call('homecare_note_save', {'p_visit': visit, 'p_note': note.json()}, (_) => true);

  @override
  Future<MAnswer<bool>> signNote(String visit) => _call('homecare_note_sign', {'p_visit': visit}, (_) => true);

  @override
  Future<MAnswer<List<CareAgency>>> agencies([String? query]) => _call('homecare_agencies', {
    'p_query': query,
  }, (r) => [for (final x in (r as List? ?? const [])) CareAgency.from((x as Map).cast())]);

  @override
  Future<MAnswer<String>> ask(CareAsk a) => _call('homecare_request', {
    'p_service': a.service,
    'p_day': _date(a.day),
    'p_slot': a.slot,
    'p_address': a.address,
    'p_pincode': a.pincode,
    'p_lat': a.lat,
    'p_lng': a.lng,
    'p_wants_woman': a.wantsWoman,
    'p_words': a.words,
    'p_prescription': a.prescription,
  }, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<List<MyCareVisit>>> mine() => _call(
    'my_homecare',
    null,
    (r) => [for (final x in (r as List? ?? const [])) MyCareVisit.from((x as Map).cast())],
  );

  @override
  Future<MAnswer<bool>> cancel(String visit) => _call('homecare_cancel', {'p_visit': visit}, (_) => true);

  @override
  Future<MAnswer<String>> newCode(String visit) =>
      _call('homecare_new_code', {'p_visit': visit}, (r) => '${_map(r)['code']}');
}

final homeCareServiceProvider = Provider<HomeCareService>(
  (ref) => SupabaseHomeCareService(ref.watch(supabaseProvider)),
);
