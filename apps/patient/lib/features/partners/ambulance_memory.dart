import 'package:clock/clock.dart';

import '../book/book.dart' show Here;
import 'ambulance.dart';
import 'homecare_memory.dart' show MemoryHomeCareService;
import 'partners.dart' show MAnswer, TeamRole;

class _Vehicle {
  _Vehicle(this.id, this.registration, this.kind, {this.onDuty, this.at});
  final String id;
  String registration;
  AmbKind kind;
  bool active = true;

  /// The member on duty with it: their id.
  String? onDuty;
  ({double lat, double lng})? at;
  DateTime? seenAt;
}

class _Request {
  _Request({
    required this.id,
    required this.forName,
    required this.phone,
    required this.at,
    this.landmark,
    this.als = false,
    this.card,
    this.mine = false,
    DateTime? requestedAt,
  }) : requestedAt = requestedAt ?? clock.now();
  final String id;
  final String forName;
  final String phone;
  final ({double lat, double lng}) at;
  final String? landmark;
  final bool als;
  final AmbCard? card;
  final bool mine;
  DateTime requestedAt;
  AmbStatus status = AmbStatus.requested;
  bool ours = false;
  String? vehicle;
  String? crew;
  int? eta;
  String? hospital;
  DateTime? acceptedAt, arrivedAt, leftAt, closedAt;

  /// To a hospital on ApneDoctors OS: which, the crew's note, age as told or judged, their minutes; the ER's ready and
  /// when it put them on its board.
  String? hospitalOrg;
  String? erNote;
  int? erAge;
  int? erMinutes;
  DateTime? erSeenAt, erReceivedAt;
}

/// Jeevan Ambulance in Ahmedabad, in memory, keeping the deployed migration's rules (`20261224200000_ambulance`,
/// AM-01–AM-10): its vehicles, a crew on duty, requests near it offered with only how far and what's needed, the
/// first to accept takes it, each step to a hospital; and the patient's own request. Signed in as a member with
/// [role] ([me] is who: 'u-ramesh' drives the basic one, 'u-kiran' is the nurse on the ALS one).
class MemoryAmbulanceService implements AmbulanceService {
  MemoryAmbulanceService({TeamRole role = TeamRole.driver, this.me = 'u-ramesh', this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  factory MemoryAmbulanceService.sample({TeamRole role = TeamRole.driver, String me = 'u-ramesh'}) =>
      MemoryAmbulanceService(role: role, me: me).._seed();

  TeamRole _role;
  TeamRole get role => _role;
  String me;
  bool offline;

  void actAs(TeamRole r, {String? as}) {
    _role = r;
    if (as != null) me = as;
  }

  final calls = <String>[];
  final vehicles = <String, _Vehicle>{};
  final requests = <String, _Request>{};
  final names = <String, String>{'u-ramesh': 'Ramesh Solanki', 'u-kiran': 'Kiran Desai', 'u-hetal': 'Hetal Shah'};

  /// Others nearby taking a request first (the tests set it).
  bool otherServiceTakesIt = false;
  int _n = 0;
  static const org = 'o-amb';
  static const service = 'Jeevan Ambulance';

  /// Hospitals on ApneDoctors OS (made up), the service's own city first, then by name (`ambulance_hospitals`).
  static const hospitalsOnOs = [
    AmbHospital(id: 'h-narmada', name: 'Narmada City Hospital', city: 'Ahmedabad'),
    AmbHospital(id: 'h-sahyog', name: 'Sahyog Hospital', city: 'Ahmedabad'),
    AmbHospital(id: 'h-riverside', name: 'Riverside Care Hospital', city: 'Vadodara'),
  ];

  /// Where the patient is in the atlas: Satellite, Ahmedabad.
  static const homeLat = 23.03012, homeLng = 72.53031;
  static const home = (lat: homeLat, lng: homeLng);

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  double? _km(({double lat, double lng})? a, ({double lat, double lng})? b) => MemoryHomeCareService.km(a, b);

  void _expire() {
    for (final r in requests.values) {
      if (r.status == AmbStatus.requested && clock.now().difference(r.requestedAt) > const Duration(minutes: 10)) {
        r
          ..status = AmbStatus.expired
          ..closedAt = clock.now();
      }
    }
  }

  _Request? _onJob(String vehicle) => requests.values
      .where((r) => r.vehicle == vehicle && r.status.live && r.status != AmbStatus.requested)
      .firstOrNull;

  void _seed() {
    vehicles['va-1'] = _Vehicle('va-1', 'GJ 01 AB 1234', AmbKind.bls, onDuty: 'u-ramesh', at: (lat: 23.04, lng: 72.55))
      ..seenAt = clock.now().subtract(const Duration(seconds: 20));
    vehicles['va-2'] = _Vehicle('va-2', 'GJ 01 CD 5678', AmbKind.als, onDuty: 'u-kiran', at: (lat: 23.07, lng: 72.52))
      ..seenAt = clock.now().subtract(const Duration(seconds: 40));
    vehicles['va-3'] = _Vehicle('va-3', 'GJ 01 EF 9012', AmbKind.transport);
    // waiting near: one any, one advanced
    requests['ar-1'] = _Request(
      id: 'ar-1',
      forName: 'Priya Sharma',
      phone: '919812345678',
      at: home,
      landmark: 'Opposite the Satellite police station',
      card: const AmbCard(bloodGroup: 'B+', allergies: ['Penicillin']),
      requestedAt: clock.now().subtract(const Duration(minutes: 1)),
    );
    requests['ar-2'] = _Request(
      id: 'ar-2',
      forName: 'Gopal Das',
      phone: '919898989898',
      at: (lat: 23.12, lng: 72.58),
      landmark: 'Gate 2, Sun City',
      als: true,
      requestedAt: clock.now().subtract(const Duration(minutes: 3)),
    );
    // the ALS one is on a job
    requests['ar-3'] =
        _Request(
            id: 'ar-3',
            forName: 'Suresh Rana',
            phone: '919876501234',
            at: (lat: 23.05, lng: 72.53),
            landmark: 'Bodakdev, behind the post office',
            requestedAt: clock.now().subtract(const Duration(minutes: 9)),
          )
          ..status = AmbStatus.arrived
          ..ours = true
          ..vehicle = 'va-2'
          ..crew = 'Kiran'
          ..eta = 8
          ..acceptedAt = clock.now().subtract(const Duration(minutes: 8))
          ..arrivedAt = clock.now().subtract(const Duration(minutes: 1));
    // earlier today
    requests['ar-4'] =
        _Request(
            id: 'ar-4',
            forName: 'Lata Joshi',
            phone: '919811112222',
            at: (lat: 23.02, lng: 72.57),
            requestedAt: clock.now().subtract(const Duration(hours: 3)),
          )
          ..status = AmbStatus.handedOver
          ..ours = true
          ..vehicle = 'va-1'
          ..crew = 'Ramesh'
          ..eta = 11
          ..hospital = 'Sterling Hospital, Gurukul'
          ..acceptedAt = clock.now().subtract(const Duration(hours: 3))
          ..arrivedAt = clock.now().subtract(const Duration(hours: 2, minutes: 49))
          ..leftAt = clock.now().subtract(const Duration(hours: 2, minutes: 40))
          ..closedAt = clock.now().subtract(const Duration(hours: 2, minutes: 20));
  }

  /// The patient's own request in [status], with Jeevan's basic ambulance and Ramesh (AMB-mine … in the atlas).
  void patientRequest(AmbStatus status, {bool card = true, bool er = false}) {
    final r = _Request(
      id: 'mine-1',
      forName: 'Priya Sharma',
      phone: '919812345678',
      at: home,
      landmark: 'Opposite the Satellite police station',
      card: card ? const AmbCard(bloodGroup: 'B+', allergies: ['Penicillin']) : null,
      mine: true,
      requestedAt: clock.now().subtract(const Duration(minutes: 2)),
    )..status = status;
    if (status != AmbStatus.requested && status != AmbStatus.expired && status != AmbStatus.cancelled) {
      r
        ..ours = true
        ..vehicle = 'va-1'
        ..crew = 'Ramesh'
        ..eta = 9
        ..acceptedAt = clock.now().subtract(const Duration(minutes: 1));
      requests.remove('ar-1');
    }
    if (const [AmbStatus.arrived, AmbStatus.toHospital, AmbStatus.handedOver].contains(status)) {
      r.arrivedAt = clock.now();
    }
    if (status == AmbStatus.toHospital || status == AmbStatus.handedOver) {
      r
        ..hospital = er ? 'Sahyog Hospital' : 'Sterling Hospital, Gurukul'
        ..leftAt = clock.now();
      if (er) _toldEr(r);
    }
    if (!status.live) r.closedAt = clock.now();
    requests[r.id] = r;
  }

  void _toldEr(_Request r) => r
    ..hospitalOrg = 'h-sahyog'
    ..erNote = 'Fainted at home, awake now, talking, pulse fast'
    ..erAge = 24
    ..erMinutes = 12
    ..erSeenAt = clock.now();

  /// The crew's job [id] on its way to Sahyog Hospital with its ER told and ready (A2-er in the atlas).
  void sampleToEr(String id) {
    final r = requests[id];
    if (r == null) return;
    r
      ..status = AmbStatus.toHospital
      ..hospital = 'Sahyog Hospital'
      ..leftAt = clock.now().subtract(const Duration(minutes: 1));
    _toldEr(r);
  }

  AmbVehicle _vehicle(_Vehicle v) => AmbVehicle(
    id: v.id,
    registration: v.registration,
    kind: v.kind,
    active: v.active,
    onDuty: names[v.onDuty],
    mine: v.onDuty == me,
    seenAt: v.seenAt,
    job: _onJob(v.id)?.id,
  );

  AmbJob _job(_Request r) {
    final v = vehicles[r.vehicle];
    return AmbJob(
      id: r.id,
      forName: r.forName,
      phone: r.phone,
      lat: r.at.lat,
      lng: r.at.lng,
      landmark: r.landmark,
      als: r.als,
      card: r.card,
      status: r.status,
      vehicleId: r.vehicle,
      vehicleReg: v?.registration,
      vehicleKind: v?.kind,
      crewName: r.crew,
      eta: r.eta,
      hospital: r.hospital,
      requestedAt: r.requestedAt,
      acceptedAt: r.acceptedAt,
      arrivedAt: r.arrivedAt,
      leftAt: r.leftAt,
      closedAt: r.closedAt,
      km: _km(v?.at, r.at),
      role: _role,
      erTold: r.hospitalOrg != null,
      erNote: r.erNote,
      erAge: r.erAge,
      erMinutes: r.erMinutes,
      erSeenAt: r.erSeenAt,
      erReceivedAt: r.erReceivedAt,
    );
  }

  // ------------------------------------------------------------------------------------------------------ the service
  @override
  Future<MAnswer<AmbSetup>> setup(String org) => _step('ambulance_setup', () {
    return MAnswer.ok(
      AmbSetup(
        role: _role,
        mayEdit: _role == TeamRole.owner,
        vehicles: [for (final v in vehicles.values) _vehicle(v)]
          ..sort((a, b) => a.registration.compareTo(b.registration)),
      ),
    );
  });

  @override
  Future<MAnswer<String>> saveVehicle(
    String org,
    String? id,
    String registration,
    AmbKind kind, {
    bool active = true,
  }) => _step('ambulance_vehicle_save', () {
    if (_role != TeamRole.owner) return const MAnswer.no('owner_only');
    final reg = registration.toUpperCase().replaceAll(RegExp(r'[\s-]+'), ' ').trim();
    if (!RegExp(r'^[A-Z]{2} ?[0-9]{1,2} ?[A-Z]{0,3} ?[0-9]{1,4}$').hasMatch(reg)) {
      return const MAnswer.no('field_invalid:registration');
    }
    if (vehicles.values.any((v) => v.registration == reg && v.id != id)) return const MAnswer.no('vehicle_exists');
    if (id == null) {
      final v = _Vehicle('va-m${++_n}', reg, kind)..active = active;
      vehicles[v.id] = v;
      return MAnswer.ok(v.id);
    }
    final v = vehicles[id];
    if (v == null) return const MAnswer.no('not_found');
    v
      ..registration = reg
      ..kind = kind
      ..active = active;
    if (!active) v.onDuty = null;
    return MAnswer.ok(v.id);
  });

  @override
  Future<MAnswer<bool>> duty(String vehicle, bool on, {Here? at}) => _step('ambulance_duty', () {
    final v = vehicles[vehicle];
    if (v == null) return const MAnswer.no('not_found');
    if (!const [TeamRole.owner, TeamRole.driver, TeamRole.nurse].contains(_role)) {
      return const MAnswer.no('not_your_part');
    }
    if (on) {
      if (!v.active) return const MAnswer.no('vehicle_off');
      if (at == null) return const MAnswer.no('field_invalid:where');
      if (v.onDuty != null && v.onDuty != me) return const MAnswer.no('vehicle_busy');
      if (vehicles.values.any((x) => x.onDuty == me && x.id != v.id)) return const MAnswer.no('on_duty_elsewhere');
      v
        ..onDuty = me
        ..at = (lat: at.lat, lng: at.lng)
        ..seenAt = clock.now();
    } else {
      if (v.onDuty != me && _role != TeamRole.owner) return const MAnswer.no('not_your_part');
      if (_onJob(v.id) != null) return const MAnswer.no('on_a_job');
      v.onDuty = null;
    }
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> where(String vehicle, Here at) => _step('ambulance_where', () {
    final v = vehicles[vehicle];
    if (v == null || v.onDuty != me) return const MAnswer.no('not_your_part');
    v
      ..at = (lat: at.lat, lng: at.lng)
      ..seenAt = clock.now();
    return const MAnswer.ok(true);
  });

  bool _free(_Vehicle v) => v.active && v.onDuty != null && v.at != null && _onJob(v.id) == null;

  @override
  Future<MAnswer<AmbBoard>> board(String org) => _step('ambulance_board', () {
    _expire();
    final open = <AmbOpen>[];
    for (final r in requests.values.where((r) => r.status == AmbStatus.requested)) {
      final near = [
        for (final v in vehicles.values)
          if (_free(v) && (!r.als || v.kind == AmbKind.als) && (_km(v.at, r.at) ?? 999) <= 30) (v, _km(v.at, r.at)!),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      if (near.isEmpty) continue;
      open.add(AmbOpen(id: r.id, als: r.als, requestedAt: r.requestedAt, km: near.first.$2, vehicle: near.first.$1.id));
    }
    open.sort((a, b) => (a.km ?? 0).compareTo(b.km ?? 0));
    return MAnswer.ok(
      AmbBoard(
        role: _role,
        vehicles: [for (final v in vehicles.values) _vehicle(v)]
          ..sort((a, b) => a.registration.compareTo(b.registration)),
        open: open,
        jobs: [
          for (final r in requests.values.toList()..sort((a, b) => b.requestedAt.compareTo(a.requestedAt)))
            if (r.ours &&
                (r.status.live || clock.now().difference(r.closedAt ?? clock.now()) < const Duration(hours: 12)))
              _job(r),
        ],
      ),
    );
  });

  @override
  Future<MAnswer<AmbJob>> accept(String request, String vehicle, int eta) => _step('ambulance_accept', () {
    _expire();
    final v = vehicles[vehicle];
    if (v == null) return const MAnswer.no('not_found');
    if (!v.active || v.onDuty == null || v.at == null) return const MAnswer.no('vehicle_off');
    if (_onJob(v.id) != null) return const MAnswer.no('on_a_job');
    if (eta < 1 || eta > 180) return const MAnswer.no('field_invalid:eta');
    final r = requests[request];
    if (r == null) return const MAnswer.no('not_found');
    if (r.status != AmbStatus.requested || otherServiceTakesIt) return const MAnswer.no('taken');
    if ((_km(v.at, r.at) ?? 999) > 30) return const MAnswer.no('too_far');
    if (r.als && v.kind != AmbKind.als) return const MAnswer.no('needs_als');
    r
      ..status = AmbStatus.accepted
      ..ours = true
      ..vehicle = v.id
      ..crew = names[v.onDuty]?.split(' ').first
      ..eta = eta
      ..acceptedAt = clock.now();
    return MAnswer.ok(_job(r));
  });

  @override
  Future<MAnswer<AmbJob>> job(String request) => _step('ambulance_job', () {
    final r = requests[request];
    if (r == null || !r.ours) return const MAnswer.no('not_found');
    return MAnswer.ok(_job(r));
  });

  @override
  Future<MAnswer<bool>> step(String request, String step, {String? hospital}) => _step('ambulance_step', () {
    final r = requests[request];
    if (r == null || !r.ours) return const MAnswer.no('not_found');
    switch (step) {
      case 'arrived':
        if (r.status != AmbStatus.accepted) return const MAnswer.no('too_late');
        r
          ..status = AmbStatus.arrived
          ..arrivedAt = clock.now();
      case 'to_hospital':
        if (r.status != AmbStatus.arrived) return const MAnswer.no('not_arrived');
        final h = (hospital ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
        if (h.length < 2 || h.length > 120) return const MAnswer.no('field_invalid:hospital');
        r
          ..status = AmbStatus.toHospital
          ..hospital = h
          ..leftAt = clock.now();
      case 'handed_over':
        if (r.status != AmbStatus.toHospital) return const MAnswer.no('too_early');
        r
          ..status = AmbStatus.handedOver
          ..closedAt = clock.now();
      case 'no_transport':
        if (r.status != AmbStatus.arrived) return const MAnswer.no('not_arrived');
        r
          ..status = AmbStatus.noTransport
          ..closedAt = clock.now();
      default:
        return const MAnswer.no('field_invalid:step');
    }
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<List<AmbHospital>>> hospitals(String org) => _step('ambulance_hospitals', () {
    if (org != MemoryAmbulanceService.org) return const MAnswer.no('not_in_org');
    return const MAnswer.ok(hospitalsOnOs);
  });

  @override
  Future<MAnswer<String>> toEr(String request, String hospital, String note, int? age, int minutes) =>
      _step('ambulance_to_er', () {
        final r = requests[request];
        if (r == null || !r.ours) return const MAnswer.no('not_found');
        if (r.status != AmbStatus.arrived) return const MAnswer.no('not_arrived');
        final h = hospitalsOnOs.where((x) => x.id == hospital).firstOrNull;
        if (h == null) return const MAnswer.no('hospital_unknown');
        final n = note.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (n.length < 2 || n.length > 300) return const MAnswer.no('field_invalid:note');
        if (age != null && (age < 0 || age > 120)) return const MAnswer.no('field_invalid:age');
        if (minutes < 1 || minutes > 180) return const MAnswer.no('field_invalid:minutes');
        r
          ..status = AmbStatus.toHospital
          ..hospital = h.name
          ..hospitalOrg = h.id
          ..erNote = n
          ..erAge = age
          ..erMinutes = minutes
          ..leftAt = clock.now();
        return MAnswer.ok(h.name);
      });

  /// The hospital's ER said it was ready (ApneDoctors OS, `hos_er_ready`); the tests and the atlas call it.
  void erReady(String request) {
    final r = requests[request];
    if (r != null && r.hospitalOrg != null) r.erSeenAt ??= clock.now();
  }

  // ------------------------------------------------------------------------------------------------------ the patient
  @override
  Future<MAnswer<String>> request(Here at, {String? landmark, bool als = false, bool shareCard = false}) =>
      _step('ambulance_request', () {
        _expire();
        if (at.lat < 6 || at.lat > 37 || at.lng < 68 || at.lng > 98) return const MAnswer.no('field_invalid:where');
        final lm = landmark?.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (lm != null && lm.isNotEmpty && (lm.length < 2 || lm.length > 200)) {
          return const MAnswer.no('field_invalid:landmark');
        }
        if (requests.values.any((r) => r.mine && r.status.live)) return const MAnswer.no('already_live');
        final here = (lat: at.lat, lng: at.lng);
        final near = vehicles.values
            .where((v) => _free(v) && (!als || v.kind == AmbKind.als) && (_km(v.at, here) ?? 999) <= 30)
            .length;
        if (near == 0) return const MAnswer.no('none_near');
        final r = _Request(
          id: 'mine-m${++_n}',
          forName: 'Priya Sharma',
          phone: '919812345678',
          at: here,
          landmark: lm == null || lm.isEmpty ? null : lm,
          als: als,
          card: shareCard ? const AmbCard(bloodGroup: 'B+', allergies: ['Penicillin']) : null,
          mine: true,
        );
        requests[r.id] = r;
        return MAnswer.ok(r.id);
      });

  @override
  Future<MAnswer<MyAmb?>> mine() => _step('my_ambulance', () {
    _expire();
    final mine = requests.values.where((r) => r.mine).toList()..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));
    final r = mine.firstOrNull;
    if (r == null) return const MAnswer.ok(null);
    final v = vehicles[r.vehicle];
    return MAnswer.ok(
      MyAmb(
        id: r.id,
        status: r.status,
        als: r.als,
        landmark: r.landmark,
        cardShared: r.card != null,
        service: r.ours ? service : null,
        vehicleReg: v?.registration,
        vehicleKind: v?.kind,
        crewName: r.crew,
        eta: r.eta,
        hospital: r.hospital,
        requestedAt: r.requestedAt,
        acceptedAt: r.acceptedAt,
        arrivedAt: r.arrivedAt,
        leftAt: r.leftAt,
        closedAt: r.closedAt,
        km: r.status == AmbStatus.accepted ? _km(v?.at, r.at) : null,
        seenAt: r.status == AmbStatus.accepted ? v?.seenAt : null,
        erTold: r.hospitalOrg != null,
        erSeenAt: r.erSeenAt,
      ),
    );
  });

  @override
  Future<MAnswer<bool>> cancel(String request) => _step('ambulance_cancel', () {
    final r = requests[request];
    if (r == null || !r.mine) return const MAnswer.no('not_found');
    if (!r.status.cancellable) return const MAnswer.no('too_late');
    r
      ..status = AmbStatus.cancelled
      ..closedAt = clock.now();
    return const MAnswer.ok(true);
  });
}
