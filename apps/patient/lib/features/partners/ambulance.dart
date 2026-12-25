import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart' show Here;
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;

// Ambulances (deep 14: A1 a request from SOS, A2 on the way), on `20261224200000_ambulance` (AM-01–AM-10). A patient's
// SOS can also ask for a partner ambulance, never instead of 112 or 108; on-duty crews within 30 km see only how far
// and what's needed until the first to accept takes it with their own estimate; then each step to the hospital.

enum AmbKind {
  bls('bls', 'Basic life support'),
  als('als', 'Advanced life support'),
  transport('transport', 'Patient transport');

  const AmbKind(this.key, this.label);
  final String key;
  final String label;

  static AmbKind from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => bls);
}

enum AmbStatus {
  requested('requested'),
  accepted('accepted'),
  arrived('arrived'),
  toHospital('to_hospital'),
  handedOver('handed_over'),
  noTransport('no_transport'),
  cancelled('cancelled'),
  expired('expired');

  const AmbStatus(this.key);
  final String key;

  static AmbStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => requested);

  /// Still moving: asked, taken, there, or on the way to a hospital.
  bool get live => this == requested || this == accepted || this == arrived || this == toHospital;

  /// The patient can still call it off (before the crew arrives).
  bool get cancellable => this == requested || this == accepted;
}

/// The medical ID as it went with a request, only when the patient turned it on.
class AmbCard {
  const AmbCard({this.bloodGroup, this.allergies = const [], this.conditions = const []});

  factory AmbCard.from(Map<String, dynamic> r) => AmbCard(
    bloodGroup: r['blood_group'] as String?,
    allergies: [for (final x in (r['allergies'] as List? ?? const [])) '$x'],
    conditions: [for (final x in (r['conditions'] as List? ?? const [])) '$x'],
  );

  final String? bloodGroup;
  final List<String> allergies;
  final List<String> conditions;
}

class AmbVehicle {
  const AmbVehicle({
    required this.id,
    required this.registration,
    this.kind = AmbKind.bls,
    this.active = true,
    this.onDuty,
    this.mine = false,
    this.seenAt,
    this.job,
  });

  factory AmbVehicle.from(Map<String, dynamic> r) => AmbVehicle(
    id: '${r['id']}',
    registration: '${r['registration'] ?? ''}',
    kind: AmbKind.from(r['kind']),
    active: r['active'] != false,
    onDuty: r['on_duty'] as String?,
    mine: r['mine'] == true,
    seenAt: DateTime.tryParse('${r['seen_at'] ?? ''}'),
    job: r['job'] as String?,
  );

  final String id;
  final String registration;
  final AmbKind kind;
  final bool active;

  /// Who is on duty with it, as named in the team.
  final String? onDuty;

  /// The caller is on duty with it.
  final bool mine;
  final DateTime? seenAt;

  /// The job it's on, if any.
  final String? job;
}

class AmbSetup {
  const AmbSetup({required this.role, this.mayEdit = false, this.vehicles = const []});

  factory AmbSetup.from(Map<String, dynamic> r) => AmbSetup(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    mayEdit: r['may_edit'] == true,
    vehicles: [for (final x in (r['vehicles'] as List? ?? const [])) AmbVehicle.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool mayEdit;
  final List<AmbVehicle> vehicles;
}

/// A request waiting near one of the service's on-duty vehicles: only how far and what's needed (A1).
class AmbOpen {
  const AmbOpen({required this.id, this.als = false, required this.requestedAt, this.km, this.vehicle});

  factory AmbOpen.from(Map<String, dynamic> r) => AmbOpen(
    id: '${r['id']}',
    als: r['wants'] == 'als',
    requestedAt: DateTime.tryParse('${r['requested_at'] ?? ''}') ?? DateTime.utc(2026),
    km: (r['km'] as num?)?.toDouble() ?? double.tryParse('${r['km'] ?? ''}'),
    vehicle: r['vehicle'] as String?,
  );

  final String id;

  /// Advanced life support was asked for.
  final bool als;
  final DateTime requestedAt;
  final double? km;

  /// The service's nearest free vehicle on duty.
  final String? vehicle;
}

/// A request the service has taken: who, where, their words, their number, the medical ID if shared (A1, A2).
class AmbJob {
  const AmbJob({
    required this.id,
    required this.forName,
    this.phone,
    required this.lat,
    required this.lng,
    this.landmark,
    this.als = false,
    this.card,
    required this.status,
    this.vehicleId,
    this.vehicleReg,
    this.vehicleKind,
    this.crewName,
    this.eta,
    this.hospital,
    required this.requestedAt,
    this.acceptedAt,
    this.arrivedAt,
    this.leftAt,
    this.closedAt,
    this.km,
    this.role,
    this.erTold = false,
    this.erNote,
    this.erAge,
    this.erMinutes,
    this.erSeenAt,
    this.erReceivedAt,
  });

  factory AmbJob.from(Map<String, dynamic> r) => AmbJob(
    id: '${r['id']}',
    forName: '${r['for_name'] ?? ''}',
    phone: r['phone'] as String?,
    lat: _num(r['lat']) ?? 0,
    lng: _num(r['lng']) ?? 0,
    landmark: r['landmark'] as String?,
    als: r['wants'] == 'als',
    card: r['card'] is Map ? AmbCard.from((r['card'] as Map).cast()) : null,
    status: AmbStatus.from(r['status']),
    vehicleId: r['vehicle_id'] as String?,
    vehicleReg: r['vehicle_reg'] as String?,
    vehicleKind: r['vehicle_kind'] == null ? null : AmbKind.from(r['vehicle_kind']),
    crewName: r['crew_name'] as String?,
    eta: (r['eta_minutes'] as num?)?.toInt(),
    hospital: r['hospital'] as String?,
    requestedAt: DateTime.tryParse('${r['requested_at'] ?? ''}') ?? DateTime.utc(2026),
    acceptedAt: DateTime.tryParse('${r['accepted_at'] ?? ''}'),
    arrivedAt: DateTime.tryParse('${r['arrived_at'] ?? ''}'),
    leftAt: DateTime.tryParse('${r['left_at'] ?? ''}'),
    closedAt: DateTime.tryParse('${r['closed_at'] ?? ''}'),
    km: _num(r['km']),
    role: TeamRole.from(r['role']),
    erTold: r['er_told'] == true,
    erNote: r['er_note'] as String?,
    erAge: (r['er_age'] as num?)?.toInt(),
    erMinutes: (r['er_minutes'] as num?)?.toInt(),
    erSeenAt: DateTime.tryParse('${r['er_seen_at'] ?? ''}'),
    erReceivedAt: DateTime.tryParse('${r['er_received_at'] ?? ''}'),
  );

  final String id;
  final String forName;

  /// Their number, as the account has it (91…), so the crew can call.
  final String? phone;
  final double lat;
  final double lng;
  final String? landmark;
  final bool als;
  final AmbCard? card;
  final AmbStatus status;
  final String? vehicleId;
  final String? vehicleReg;
  final AmbKind? vehicleKind;
  final String? crewName;

  /// The crew's own estimate of minutes when they took it; never one of ours.
  final int? eta;
  final String? hospital;
  final DateTime requestedAt;
  final DateTime? acceptedAt;
  final DateTime? arrivedAt;
  final DateTime? leftAt;
  final DateTime? closedAt;

  /// From the vehicle's last place, as the crow flies.
  final double? km;
  final TeamRole? role;

  /// Going to a hospital on ApneDoctors OS: its ER was told, with the crew's own note, how old as told or judged, and
  /// their own minutes to get there; when the ER said it was ready, and when it put them on its board.
  final bool erTold;
  final String? erNote;
  final int? erAge;
  final int? erMinutes;
  final DateTime? erSeenAt;
  final DateTime? erReceivedAt;
}

/// A hospital on ApneDoctors OS a crew can take someone to: by name and city, never by who pays.
class AmbHospital {
  const AmbHospital({required this.id, required this.name, this.city});
  factory AmbHospital.from(Map<String, dynamic> r) =>
      AmbHospital(id: '${r['id']}', name: '${r['name'] ?? ''}', city: r['city'] as String?);
  final String id;
  final String name;
  final String? city;
}

class AmbBoard {
  const AmbBoard({
    required this.role,
    this.paused = false,
    this.vehicles = const [],
    this.open = const [],
    this.jobs = const [],
  });

  factory AmbBoard.from(Map<String, dynamic> r) => AmbBoard(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    paused: r['paused'] == true,
    vehicles: [for (final x in (r['vehicles'] as List? ?? const [])) AmbVehicle.from((x as Map).cast())],
    open: [for (final x in (r['open'] as List? ?? const [])) AmbOpen.from((x as Map).cast())],
    jobs: [for (final x in (r['jobs'] as List? ?? const [])) AmbJob.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool paused;
  final List<AmbVehicle> vehicles;
  final List<AmbOpen> open;
  final List<AmbJob> jobs;

  /// The vehicle the caller is on duty with.
  AmbVehicle? get mine => vehicles.where((v) => v.mine).firstOrNull;
  List<AmbJob> get live => [
    for (final j in jobs)
      if (j.status.live) j,
  ];
}

/// The patient's own request as it moves (A2).
class MyAmb {
  const MyAmb({
    required this.id,
    required this.status,
    this.als = false,
    this.landmark,
    this.cardShared = false,
    this.service,
    this.vehicleReg,
    this.vehicleKind,
    this.crewName,
    this.eta,
    this.hospital,
    required this.requestedAt,
    this.acceptedAt,
    this.arrivedAt,
    this.leftAt,
    this.closedAt,
    this.km,
    this.seenAt,
    this.erTold = false,
    this.erSeenAt,
  });

  factory MyAmb.from(Map<String, dynamic> r) => MyAmb(
    id: '${r['id']}',
    status: AmbStatus.from(r['status']),
    als: r['wants'] == 'als',
    landmark: r['landmark'] as String?,
    cardShared: r['card_shared'] == true,
    service: r['service'] as String?,
    vehicleReg: r['vehicle_reg'] as String?,
    vehicleKind: r['vehicle_kind'] == null ? null : AmbKind.from(r['vehicle_kind']),
    crewName: r['crew_name'] as String?,
    eta: (r['eta_minutes'] as num?)?.toInt(),
    hospital: r['hospital'] as String?,
    requestedAt: DateTime.tryParse('${r['requested_at'] ?? ''}') ?? DateTime.utc(2026),
    acceptedAt: DateTime.tryParse('${r['accepted_at'] ?? ''}'),
    arrivedAt: DateTime.tryParse('${r['arrived_at'] ?? ''}'),
    leftAt: DateTime.tryParse('${r['left_at'] ?? ''}'),
    closedAt: DateTime.tryParse('${r['closed_at'] ?? ''}'),
    km: _num(r['km']),
    seenAt: DateTime.tryParse('${r['seen_at'] ?? ''}'),
    erTold: r['er_told'] == true,
    erSeenAt: DateTime.tryParse('${r['er_seen_at'] ?? ''}'),
  );

  final String id;
  final AmbStatus status;
  final bool als;
  final String? landmark;
  final bool cardShared;
  final String? service;
  final String? vehicleReg;
  final AmbKind? vehicleKind;
  final String? crewName;
  final int? eta;
  final String? hospital;
  final DateTime requestedAt;
  final DateTime? acceptedAt;
  final DateTime? arrivedAt;
  final DateTime? leftAt;
  final DateTime? closedAt;

  /// How far the vehicle is, as the crow flies, only while it's coming; as of [seenAt].
  final double? km;
  final DateTime? seenAt;

  /// The hospital's emergency room on ApneDoctors OS was told they're coming, and said it was ready at [erSeenAt].
  final bool erTold;
  final DateTime? erSeenAt;
}

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

abstract class AmbulanceService {
  // the service
  Future<MAnswer<AmbSetup>> setup(String org);
  Future<MAnswer<String>> saveVehicle(String org, String? id, String registration, AmbKind kind, {bool active = true});
  Future<MAnswer<bool>> duty(String vehicle, bool on, {Here? at});
  Future<MAnswer<bool>> where(String vehicle, Here at);
  Future<MAnswer<AmbBoard>> board(String org);
  Future<MAnswer<AmbJob>> accept(String request, String vehicle, int eta);
  Future<MAnswer<AmbJob>> job(String request);

  /// arrived, to_hospital (with [hospital]), handed_over or no_transport.
  Future<MAnswer<bool>> step(String request, String step, {String? hospital});

  /// Hospitals on ApneDoctors OS, the service's own city first, then by name.
  Future<MAnswer<List<AmbHospital>>> hospitals(String org);

  /// With them, to a hospital on ApneDoctors OS: its ER is told, with the crew's [note], [age] as told or judged
  /// (optional) and their own [minutes]. Answers the hospital's name.
  Future<MAnswer<String>> toEr(String request, String hospital, String note, int? age, int minutes);

  // the patient
  Future<MAnswer<String>> request(Here at, {String? landmark, bool als = false, bool shareCard = false});
  Future<MAnswer<MyAmb?>> mine();
  Future<MAnswer<bool>> cancel(String request);
}

class SupabaseAmbulanceService implements AmbulanceService {
  SupabaseAmbulanceService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions).
  SupabaseAmbulanceService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
    : client = null;

  final SupabaseClient? client;
  final Future<Object?> Function(String fn, Map<String, Object?>? params)? rpc;

  Future<Object?> _rpc(String fn, Map<String, Object?>? params) =>
      rpc?.call(fn, params) ?? client!.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await _rpc(fn, params);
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

  @override
  Future<MAnswer<AmbSetup>> setup(String org) =>
      _call('ambulance_setup', {'p_org': org}, (r) => AmbSetup.from(_map(r)));

  @override
  Future<MAnswer<String>> saveVehicle(
    String org,
    String? id,
    String registration,
    AmbKind kind, {
    bool active = true,
  }) => _call('ambulance_vehicle_save', {
    'p_org': org,
    'p_id': id,
    'p_registration': registration,
    'p_kind': kind.key,
    'p_active': active,
  }, (r) => '$r');

  @override
  Future<MAnswer<bool>> duty(String vehicle, bool on, {Here? at}) =>
      _call('ambulance_duty', {'p_vehicle': vehicle, 'p_on': on, 'p_lat': at?.lat, 'p_lng': at?.lng}, (_) => true);

  @override
  Future<MAnswer<bool>> where(String vehicle, Here at) =>
      _call('ambulance_where', {'p_vehicle': vehicle, 'p_lat': at.lat, 'p_lng': at.lng}, (_) => true);

  @override
  Future<MAnswer<AmbBoard>> board(String org) =>
      _call('ambulance_board', {'p_org': org}, (r) => AmbBoard.from(_map(r)));

  @override
  Future<MAnswer<AmbJob>> accept(String request, String vehicle, int eta) => _call('ambulance_accept', {
    'p_request': request,
    'p_vehicle': vehicle,
    'p_eta': eta,
  }, (r) => AmbJob.from(_map(r)));

  @override
  Future<MAnswer<AmbJob>> job(String request) =>
      _call('ambulance_job', {'p_request': request}, (r) => AmbJob.from(_map(r)));

  @override
  Future<MAnswer<bool>> step(String request, String step, {String? hospital}) =>
      _call('ambulance_step', {'p_request': request, 'p_step': step, 'p_hospital': hospital}, (_) => true);

  @override
  Future<MAnswer<List<AmbHospital>>> hospitals(String org) => _call('ambulance_hospitals', {
    'p_org': org,
  }, (r) => [for (final x in (r as List? ?? const [])) AmbHospital.from((x as Map).cast())]);

  @override
  Future<MAnswer<String>> toEr(String request, String hospital, String note, int? age, int minutes) => _call(
    'ambulance_to_er',
    {'p_request': request, 'p_hospital': hospital, 'p_note': note, 'p_age': age, 'p_minutes': minutes},
    (r) => '$r',
  );

  @override
  Future<MAnswer<String>> request(Here at, {String? landmark, bool als = false, bool shareCard = false}) =>
      _call('ambulance_request', {
        'p_lat': at.lat,
        'p_lng': at.lng,
        'p_landmark': landmark,
        'p_wants': als ? 'als' : 'any',
        'p_share_card': shareCard,
      }, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<MyAmb?>> mine() async {
    try {
      final raw = await _rpc('my_ambulance', null);
      return MAnswer.ok(raw is Map ? MyAmb.from(raw.cast()) : null);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<bool>> cancel(String request) => _call('ambulance_cancel', {'p_request': request}, (_) => true);
}

final ambulanceServiceProvider = Provider<AmbulanceService>(
  (ref) => SupabaseAmbulanceService(ref.watch(supabaseProvider)),
);
