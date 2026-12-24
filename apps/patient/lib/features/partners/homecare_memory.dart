import 'dart:math' as math;

import 'package:clock/clock.dart';

import '../book/book.dart' show ist, istDay;
import 'homecare.dart';
import 'partners.dart' show MAnswer, TeamRole;

class _Nurse {
  _Nurse(this.id, this.name, {this.woman = false, this.services = const [], this.registration, this.base});
  final String id;
  final String name;
  final bool woman;
  List<String> services;
  String? registration;
  ({double lat, double lng})? base;
}

class _Visit {
  _Visit({
    required this.id,
    required this.org,
    required this.forName,
    required this.service,
    required this.day,
    required this.slot,
    required this.address,
    required this.pincode,
    this.area,
    this.wantsWoman = false,
    this.words,
    this.rxDoctor,
    this.rxLines = const [],
    this.mine = false,
  });
  final String id;
  final String org;
  final String forName;
  final CareService service;
  final DateTime day;
  final String slot;
  final String address;
  final String pincode;
  final ({double lat, double lng})? area;
  final bool wantsWoman;
  final String? words;
  final String? rxDoctor;
  final List<String> rxLines;
  final bool mine;
  CareStatus status = CareStatus.requested;
  String? nurse, code, declinedReason;
  int codeTries = 0;
  DateTime requestedAt = clock.now();
  DateTime? onWayAt, arrivedAt, doneAt;
  VisitNote? note;
}

/// A home care agency as the server keeps it, in memory, with the server's own rules and refusal words (HC-01–HC-10):
/// for the atlas, the screen tests and the journeys. [role] is the agency member signed in; a nurse is Meena unless
/// [nurse] says otherwise. The patient is always "you".
class MemoryHomeCareService implements HomeCareService {
  MemoryHomeCareService({TeamRole role = TeamRole.owner, this.nurse = 'n-meena', this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  /// CareNest Home Nursing in Ahmedabad: four services in its own words, three nurses (Meena and Sunita, women; Rohit),
  /// a day of visits in every state for HC1 and HC2, and Arogya Care at Home with one service.
  factory MemoryHomeCareService.sample({
    TeamRole role = TeamRole.owner,
    String nurse = 'n-meena',
    bool offline = false,
  }) {
    final s = MemoryHomeCareService(role: role, nurse: nurse, offline: offline);
    s._seed();
    return s;
  }

  TeamRole _role;
  TeamRole get role => _role;

  /// Signs in as the agency's member with [r]; a nurse as [as] (the journeys move between the counter and a nurse).
  void actAs(TeamRole r, {String? as}) {
    _role = r;
    if (as != null) nurse = as;
  }

  String nurse;
  bool offline;

  /// Every function called, in order (the tests read it).
  final calls = <String>[];

  final agencyNames = <String, ({String name, String city})>{};
  final services = <String, List<CareService>>{};
  final nurses = <String, List<_Nurse>>{};
  final visits = <String, _Visit>{};

  /// Prescriptions this phone's patient can send: id → (doctor, whose, the advice as written).
  final prescriptions = <String, ({String doctor, String forName, List<String> advice})>{};
  int _n = 0;
  String _id(String p) => '$p-m${++_n}';

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  void addPrescription(String id, String doctor, String forName, List<String> advice) =>
      prescriptions[id] = (doctor: doctor, forName: forName, advice: advice);

  bool get _coordinates => _role == TeamRole.owner || _role == TeamRole.counter;
  static const _org = 'o-care';

  static String _code() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random();
    return List.generate(6, (_) => a[r.nextInt(a.length)]).join();
  }

  /// Kilometres as the crow flies, one decimal (as the server's `hc_km`).
  static double? km(({double lat, double lng})? a, ({double lat, double lng})? b) {
    if (a == null || b == null) return null;
    double rad(double d) => d * math.pi / 180;
    final h =
        math.pow(math.sin(rad(b.lat - a.lat) / 2), 2) +
        math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(rad(b.lng - a.lng) / 2), 2);
    return (2 * 6371 * math.asin(math.sqrt(h)) * 10).round() / 10;
  }

  _Nurse? _nurse(String org, String? id) => (nurses[org] ?? const []).where((n) => n.id == id).firstOrNull;

  int _visitsOf(String nurseId, String org, DateTime day) => visits.values
      .where(
        (x) =>
            x.nurse == nurseId &&
            x.org == org &&
            x.day == day &&
            const [CareStatus.confirmed, CareStatus.onWay, CareStatus.arrived, CareStatus.done].contains(x.status),
      )
      .length;

  bool _busy(String nurseId, _Visit v) => visits.values.any(
    (x) =>
        x.nurse == nurseId &&
        x.id != v.id &&
        x.day == v.day &&
        x.slot == v.slot &&
        const [CareStatus.confirmed, CareStatus.onWay, CareStatus.arrived].contains(x.status),
  );

  /// HC1's rules: her service, a woman when asked, free then; nearest (unknown last), fewest visits, by name.
  List<CareCandidate> _candidates(_Visit v) {
    final got = [
      for (final n in nurses[v.org] ?? const <_Nurse>[])
        if (n.services.contains(v.service.id) && (!v.wantsWoman || n.woman) && !_busy(n.id, v))
          CareCandidate(
            userId: n.id,
            name: n.name,
            woman: n.woman,
            km: km(n.base, v.area),
            visits: _visitsOf(n.id, v.org, v.day),
          ),
    ];
    got.sort((a, b) {
      final ka = a.km ?? double.infinity, kb = b.km ?? double.infinity;
      if (ka != kb) return ka.compareTo(kb);
      if (a.visits != b.visits) return a.visits.compareTo(b.visits);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return got;
  }

  CareVisit _row(_Visit v, {bool open = false}) {
    final mine = v.nurse == nurse && _role == TeamRole.nurse;
    final counter = _role == TeamRole.counter;
    final n = _nurse(v.org, v.nurse);
    return CareVisit(
      id: v.id,
      forName: v.forName,
      serviceId: v.service.id,
      name: v.service.name,
      minutes: v.service.minutes,
      pricePaise: v.service.pricePaise,
      day: v.day,
      slot: v.slot,
      status: v.status,
      pincode: v.pincode,
      address: v.address,
      wantsWoman: v.wantsWoman,
      words: v.words,
      rxDoctor: counter ? null : v.rxDoctor,
      rxLines: counter ? const [] : v.rxLines,
      nurseId: v.nurse,
      nurse: n?.name,
      declinedReason: v.declinedReason,
      kmKnown: v.area != null,
      proposal: v.status == CareStatus.requested && _coordinates ? _candidates(v).firstOrNull : null,
      noteSigned: v.note?.signed ?? false,
      noteStarted: v.note != null,
      role: _role,
      mine: mine,
      candidates: open && _coordinates && (v.status == CareStatus.requested || v.status == CareStatus.confirmed)
          ? _candidates(v)
          : null,
      codeLocked: (v.status == CareStatus.confirmed || v.status == CareStatus.onWay) && v.codeTries >= 5,
      maySign: mine && _nurse(v.org, nurse)?.registration != null,
      note: open && (mine || (_role == TeamRole.owner && (v.note?.signed ?? false))) ? v.note : null,
    );
  }

  _Visit? _find(String id) => visits[id];

  // --------------------------------------------------------------------------------------------------- the sample day
  void _seed() {
    agencyNames[_org] = (name: 'CareNest Home Nursing', city: 'Ahmedabad');
    agencyNames['o-arogya'] = (name: 'Arogya Care at Home', city: 'Ahmedabad');
    services[_org] = [
      const CareService(id: 'sv-nurse', name: 'Nursing visit', also: ['Nurse at home'], minutes: 60, pricePaise: 80000),
      const CareService(id: 'sv-dress', name: 'Wound dressing', also: ['Dressing'], minutes: 30, pricePaise: 50000),
      const CareService(
        id: 'sv-physio',
        name: 'Physiotherapy at home',
        also: ['Physio'],
        minutes: 45,
        pricePaise: 70000,
      ),
      const CareService(id: 'sv-inj', name: 'Injection at home', minutes: 15, pricePaise: 20000),
    ];
    services['o-arogya'] = [const CareService(id: 'sv-a-nurse', name: 'Nursing visit', minutes: 60, pricePaise: 60000)];
    nurses[_org] = [
      _Nurse(
        'n-meena',
        'Meena Patel',
        woman: true,
        services: ['sv-nurse', 'sv-dress', 'sv-inj'],
        registration: 'GNC 55120',
        base: (lat: 23.04, lng: 72.55),
      ),
      _Nurse(
        'n-rohit',
        'Rohit Shah',
        services: ['sv-nurse', 'sv-inj'],
        registration: 'GNC 61204',
        base: (lat: 23.03, lng: 72.53),
      ),
      _Nurse(
        'n-sunita',
        'Sunita Rao',
        woman: true,
        services: ['sv-dress', 'sv-physio'],
        base: (lat: 23.12, lng: 72.58),
      ),
    ];
    nurses['o-arogya'] = [];
    final today = istDay(clock.now());
    final sv = {for (final s in services[_org]!) s.id: s};
    const home = (lat: 23.03, lng: 72.53);
    _Visit visit(
      String id,
      String who,
      String service,
      String slot,
      CareStatus status, {
      String? nurse,
      bool woman = false,
      String? words,
      String address = '12, Shanti Kunj, Satellite Road',
    }) {
      final v = _Visit(
        id: id,
        org: _org,
        forName: who,
        service: sv[service]!,
        day: today,
        slot: slot,
        address: '$address, Ahmedabad',
        pincode: '380015',
        area: home,
        wantsWoman: woman,
        words: words,
      )..status = status;
      v.nurse = nurse;
      if (status == CareStatus.confirmed || status == CareStatus.onWay) v.code = 'K7PM3Q';
      return visits[id] = v;
    }

    visit('hv-1', 'Kamla Sharma', 'sv-nurse', '07-09', CareStatus.done, nurse: 'n-meena', words: 'Check her sugar')
      ..doneAt = clock.now()
      ..note = VisitNote(
        bpSys: 132,
        bpDia: 84,
        pulse: 78,
        sugar: 168,
        sugarWhen: SugarWhen.afterFood,
        care: 'Checked her sugar and blood pressure. Gave her evening tablets as written.',
        notes: 'She asked for the next visit at the same time.',
        writtenAt: clock.now(),
        signedAt: clock.now(),
        signer: 'Meena Patel',
        signerRegistration: 'GNC 55120',
      );
    visit(
      'hv-2',
      'Anil Mehta',
      'sv-dress',
      '09-11',
      CareStatus.arrived,
      nurse: 'n-meena',
      words: 'The dressing on my knee',
      address: '4, Neel Kamal Society, Vastrapur',
    ).note = const VisitNote(
      pulse: 82,
      care: 'Dressing changed on the left knee.',
    );
    visit('hv-3', 'Farida Khan', 'sv-inj', '11-13', CareStatus.confirmed, nurse: 'n-rohit');
    visit(
      'hv-4',
      'Priya Sharma',
      'sv-nurse',
      '13-15',
      CareStatus.requested,
      woman: true,
      words: 'After my operation, someone to check my stitches',
    );
    visit('hv-5', 'Gopal Das', 'sv-physio', '15-17', CareStatus.requested, words: 'Exercises for my shoulder');
    visit('hv-6', 'Lata Joshi', 'sv-nurse', '07-09', CareStatus.declined).declinedReason =
        'We don\'t reach Gandhinagar yet.';
  }

  /// The patient's visit in [status] with Meena, for the atlas (HCARE-mine and its states).
  void patientVisit(CareStatus status) {
    final v = _Visit(
      id: 'mine-1',
      org: _org,
      forName: 'Priya Sharma',
      service: services[_org]!.first,
      day: istDay(clock.now()).add(const Duration(days: 1)),
      slot: '09-11',
      address: '12, Shanti Kunj, Satellite Road, Ahmedabad',
      pincode: '380015',
      area: (lat: 23.03, lng: 72.53),
      wantsWoman: true,
      words: 'After my operation, someone to check my stitches',
      rxDoctor: 'Asha Rao',
      rxLines: const ['Keep the wound dry', 'Change the dressing every second day'],
      mine: true,
    )..status = status;
    if (status != CareStatus.requested && status != CareStatus.declined) v.nurse = 'n-meena';
    if (status == CareStatus.confirmed || status == CareStatus.onWay) v.code = 'H4TR8W';
    if (status == CareStatus.declined) v.declinedReason = 'No woman nurse is free that morning. Try the afternoon.';
    if (status == CareStatus.done) {
      v.doneAt = clock.now();
      v.note = VisitNote(
        bpSys: 118,
        bpDia: 76,
        pulse: 72,
        tempC: 37.1,
        spo2: 98,
        care: 'Checked the stitches and changed the dressing. The wound is dry.',
        notes: 'Next dressing on Saturday.',
        writtenAt: clock.now(),
        signedAt: clock.now(),
        signer: 'Meena Patel',
        signerRegistration: 'GNC 55120',
      );
    }
    visits[v.id] = v;
  }

  // ------------------------------------------------------------------------------------------------------ the agency
  @override
  Future<MAnswer<CareSetup>> setup(String org) => _step('homecare_setup', () {
    if (!agencyNames.containsKey(org)) return const MAnswer.no('not_in_org');
    return MAnswer.ok(
      CareSetup(
        role: _role,
        mayEdit: _role == TeamRole.owner,
        services: [...?services[org]],
        nurses: [
          for (final n in nurses[org] ?? const <_Nurse>[])
            if (_coordinates || n.id == nurse)
              CareNurse(
                userId: n.id,
                name: n.name,
                woman: n.woman,
                services: n.services,
                registration: n.registration,
                hasBase: n.base != null,
              ),
        ],
      ),
    );
  });

  @override
  Future<MAnswer<String>> saveService(String org, String? id, CareService s) => _step('homecare_service_save', () {
    if (_role != TeamRole.owner) return const MAnswer.no('not_your_part');
    final name = s.name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2 || name.length > 80) return const MAnswer.no('field_invalid:name');
    if (s.minutes < 15 || s.minutes > 480) return const MAnswer.no('field_invalid:minutes');
    if (s.pricePaise < 0 || s.pricePaise > 10000000) return const MAnswer.no('field_invalid:price');
    final list = services.putIfAbsent(org, () => []);
    if (list.any((x) => x.name.toLowerCase() == name.toLowerCase() && x.id != id)) {
      return const MAnswer.no('service_exists');
    }
    final saved = CareService(
      id: id ?? _id('sv'),
      name: name,
      also: s.also,
      minutes: s.minutes,
      pricePaise: s.pricePaise,
      active: s.active,
    );
    final i = list.indexWhere((x) => x.id == id);
    if (id != null && i < 0) return const MAnswer.no('not_found');
    i < 0 ? list.add(saved) : list[i] = saved;
    return MAnswer.ok(saved.id);
  });

  @override
  Future<MAnswer<bool>> saveNurse(String org, String user, {required List<String> services, String? registration}) =>
      _step('homecare_staff_save', () {
        if (_role != TeamRole.owner) return const MAnswer.no('not_your_part');
        final n = _nurse(org, user);
        if (n == null) return const MAnswer.no('not_found');
        final reg = registration?.trim();
        if (reg != null && reg.isNotEmpty && !RegExp(r'^[A-Za-z0-9/ .-]{3,40}$').hasMatch(reg)) {
          return const MAnswer.no('field_invalid:registration');
        }
        n
          ..services = services.toSet().toList()
          ..registration = reg == null || reg.isEmpty ? null : reg;
        return const MAnswer.ok(true);
      });

  @override
  Future<MAnswer<CareDay>> day(String org, DateTime day) => _step('org_homecare_day', () {
    if (!agencyNames.containsKey(org)) return const MAnswer.no('not_in_org');
    final d = istDay(day);
    final list =
        visits.values
            .where(
              (v) =>
                  v.org == org &&
                  v.day == d &&
                  v.status != CareStatus.cancelled &&
                  (_coordinates || (v.nurse == nurse && _role == TeamRole.nurse)),
            )
            .toList()
          ..sort((a, b) => a.slot != b.slot ? a.slot.compareTo(b.slot) : a.requestedAt.compareTo(b.requestedAt));
    return MAnswer.ok(
      CareDay(
        role: _role,
        day: d,
        visits: [for (final v in list) _row(v)],
        nurses: _coordinates
            ? [
                for (final n in nurses[org] ?? const <_Nurse>[])
                  CareDayNurse(userId: n.id, name: n.name, woman: n.woman, visits: _visitsOf(n.id, org, d)),
              ]
            : const [],
      ),
    );
  });

  @override
  Future<MAnswer<CareVisit>> visit(String id) => _step('homecare_visit', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    if (!_coordinates && !(v.nurse == nurse && _role == TeamRole.nurse)) return const MAnswer.no('not_your_part');
    return MAnswer.ok(_row(v, open: true));
  });

  @override
  Future<MAnswer<String>> assign(String id, String nurseId) => _step('homecare_assign', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    if (!_coordinates) return const MAnswer.no('not_your_part');
    if (v.status != CareStatus.requested && v.status != CareStatus.confirmed) return const MAnswer.no('too_late');
    final n = _nurse(v.org, nurseId);
    if (n == null) return const MAnswer.no('not_found');
    if (!n.services.contains(v.service.id)) return const MAnswer.no('not_her_service');
    if (v.wantsWoman && !n.woman) return const MAnswer.no('woman_asked');
    if (_busy(n.id, v)) return const MAnswer.no('nurse_busy');
    if (v.nurse != n.id || v.code == null) {
      v
        ..code = _code()
        ..codeTries = 0;
    }
    v
      ..nurse = n.id
      ..status = CareStatus.confirmed;
    return MAnswer.ok(n.name);
  });

  @override
  Future<MAnswer<bool>> decline(String id, String reason) => _step('homecare_decline', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    if (!_coordinates) return const MAnswer.no('not_your_part');
    if (v.status != CareStatus.requested && v.status != CareStatus.confirmed) return const MAnswer.no('too_late');
    final why = reason.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (why.length < 2 || why.length > 300) return const MAnswer.no('reason_needed');
    v
      ..status = CareStatus.declined
      ..declinedReason = why
      ..code = null;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<CareStatus>> step(String id, String step, {String? code}) => _step('homecare_step', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    final hers = v.nurse == nurse && _role == TeamRole.nurse;
    switch (step) {
      case 'on_way':
        if (!hers) return const MAnswer.no('not_your_part');
        if (v.status != CareStatus.confirmed) return const MAnswer.no('too_late');
        v
          ..status = CareStatus.onWay
          ..onWayAt = clock.now();
      case 'arrived':
        if (!hers) return const MAnswer.no('not_your_part');
        if (v.status != CareStatus.confirmed && v.status != CareStatus.onWay) return const MAnswer.no('too_late');
        if (v.codeTries >= 5) return const MAnswer.no('code_locked');
        final typed = (code ?? '').toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
        if (typed != v.code) {
          final left = math.max(0, 4 - v.codeTries);
          v.codeTries++;
          return MAnswer.no('wrong_code:$left');
        }
        v
          ..status = CareStatus.arrived
          ..arrivedAt = clock.now()
          ..onWayAt ??= clock.now();
      case 'missed':
        if (!_coordinates && !hers) return const MAnswer.no('not_your_part');
        if (v.status != CareStatus.confirmed && v.status != CareStatus.onWay) return const MAnswer.no('too_late');
        final now = ist(clock.now());
        final today = istDay(clock.now());
        final starts = int.tryParse(v.slot.split('-').first) ?? 7;
        if (v.day.isAfter(today) || (v.day == today && now.hour < starts)) return const MAnswer.no('too_early');
        v
          ..status = CareStatus.missed
          ..code = null;
      default:
        return const MAnswer.no('field_invalid:step');
    }
    return MAnswer.ok(v.status);
  });

  @override
  Future<MAnswer<bool>> saveNote(String id, VisitNote n) => _step('homecare_note_save', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    if (!(v.nurse == nurse && _role == TeamRole.nurse)) return const MAnswer.no('not_your_part');
    if (v.status != CareStatus.arrived) return const MAnswer.no('not_arrived');
    if (v.note?.signed ?? false) return const MAnswer.no('already_signed');
    if ((n.bpSys == null) != (n.bpDia == null)) return const MAnswer.no('field_invalid:bp');
    if (n.bpSys != null &&
        (n.bpSys! < 50 || n.bpSys! > 260 || n.bpDia! < 30 || n.bpDia! > 160 || n.bpDia! >= n.bpSys!)) {
      return const MAnswer.no('field_invalid:bp');
    }
    if (n.pulse != null && (n.pulse! < 20 || n.pulse! > 250)) return const MAnswer.no('field_invalid:pulse');
    if (n.tempC != null && (n.tempC! < 30 || n.tempC! > 45)) return const MAnswer.no('field_invalid:temp');
    if (n.spo2 != null && (n.spo2! < 50 || n.spo2! > 100)) return const MAnswer.no('field_invalid:spo2');
    if (n.sugar != null && (n.sugar! < 20 || n.sugar! > 700 || n.sugarWhen == null)) {
      return const MAnswer.no('field_invalid:sugar');
    }
    String? words(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
    final care = words(n.care), notes = words(n.notes);
    if (care != null && (care.length < 2 || care.length > 2000)) return const MAnswer.no('field_invalid:care');
    if (notes != null && (notes.length < 2 || notes.length > 2000)) return const MAnswer.no('field_invalid:notes');
    v.note = VisitNote(
      bpSys: n.bpSys,
      bpDia: n.bpDia,
      pulse: n.pulse,
      tempC: n.tempC == null ? null : (n.tempC! * 10).round() / 10,
      spo2: n.spo2,
      sugar: n.sugar,
      sugarWhen: n.sugar == null ? null : n.sugarWhen,
      care: care,
      notes: notes,
      writtenAt: clock.now(),
    );
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> signNote(String id) => _step('homecare_note_sign', () {
    final v = _find(id);
    if (v == null) return const MAnswer.no('not_found');
    if (!(v.nurse == nurse && _role == TeamRole.nurse)) return const MAnswer.no('not_your_part');
    if (v.note?.signed ?? false) return const MAnswer.no('already_signed');
    if (v.status != CareStatus.arrived) return const MAnswer.no('not_arrived');
    final n = v.note;
    if (n == null || n.care == null) return const MAnswer.no('care_needed');
    final me = _nurse(v.org, nurse);
    if (me?.registration == null) return const MAnswer.no('registration_needed');
    v
      ..note = VisitNote(
        bpSys: n.bpSys,
        bpDia: n.bpDia,
        pulse: n.pulse,
        tempC: n.tempC,
        spo2: n.spo2,
        sugar: n.sugar,
        sugarWhen: n.sugarWhen,
        care: n.care,
        notes: n.notes,
        writtenAt: n.writtenAt,
        signedAt: clock.now(),
        signer: me!.name,
        signerRegistration: me.registration,
      )
      ..status = CareStatus.done
      ..doneAt = clock.now()
      ..code = null;
    return const MAnswer.ok(true);
  });

  // ------------------------------------------------------------------------------------------------------ the patient
  @override
  Future<MAnswer<List<CareAgency>>> agencies([String? query]) => _step('homecare_agencies', () {
    final q = query?.trim().toLowerCase() ?? '';
    final got =
        [
            for (final e in agencyNames.entries)
              if ((services[e.key] ?? const []).any((s) => s.active))
                CareAgency(
                  id: e.key,
                  name: e.value.name,
                  city: e.value.city,
                  womanNurse: (nurses[e.key] ?? const <_Nurse>[]).any((n) => n.woman),
                  services: [
                    for (final s in services[e.key]!)
                      if (s.active) s,
                  ],
                ),
          ].where((a) {
            if (q.isEmpty) return true;
            return a.name.toLowerCase().contains(q) ||
                (a.city ?? '').toLowerCase().contains(q) ||
                a.services.any(
                  (s) => s.name.toLowerCase().contains(q) || s.also.any((x) => x.toLowerCase().contains(q)),
                );
          }).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return MAnswer.ok(got);
  });

  @override
  Future<MAnswer<String>> ask(CareAsk a) => _step('homecare_request', () {
    String? org;
    CareService? s;
    for (final e in services.entries) {
      for (final x in e.value) {
        if (x.id == a.service && x.active) (org, s) = (e.key, x);
      }
    }
    if (org == null || s == null) return const MAnswer.no('agency_unavailable');
    final today = istDay(clock.now());
    final d = istDay(a.day);
    if (!labSlots.contains(a.slot) || d.difference(today).inDays > 14) return const MAnswer.no('field_invalid:slot');
    if (slotPast(d, a.slot)) return const MAnswer.no('slot_past');
    final addr = a.address.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (addr.length < 10 || addr.length > 200) return const MAnswer.no('field_invalid:address');
    final pin = a.pincode.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(pin)) return const MAnswer.no('field_invalid:pincode');
    final words = a.words?.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (words != null && words.isNotEmpty && (words.length < 2 || words.length > 300)) {
      return const MAnswer.no('field_invalid:words');
    }
    final rx = a.prescription == null ? null : prescriptions[a.prescription];
    if (a.prescription != null && rx == null) return const MAnswer.no('not_found');
    if (visits.values.any((x) => x.mine && x.service.id == s!.id && x.day == d && x.slot == a.slot && x.status.live)) {
      return const MAnswer.no('already_requested');
    }
    double? round(double? x) => x == null ? null : (x * 100).round() / 100;
    final v = _Visit(
      id: _id('hv'),
      org: org,
      forName: rx?.forName ?? 'Priya Sharma',
      service: s,
      day: d,
      slot: a.slot,
      address: addr,
      pincode: pin,
      area: a.lat == null || a.lng == null ? null : (lat: round(a.lat)!, lng: round(a.lng)!),
      wantsWoman: a.wantsWoman,
      words: words == null || words.isEmpty ? null : words,
      rxDoctor: rx?.doctor,
      rxLines: rx?.advice ?? const [],
      mine: true,
    );
    visits[v.id] = v;
    return MAnswer.ok(v.id);
  });

  @override
  Future<MAnswer<List<MyCareVisit>>> mine() => _step('my_homecare', () {
    final list = visits.values.where((v) => v.mine).toList()
      ..sort((a, b) => a.day != b.day ? b.day.compareTo(a.day) : b.slot.compareTo(a.slot));
    return MAnswer.ok([
      for (final v in list)
        MyCareVisit(
          id: v.id,
          agency: agencyNames[v.org]?.name ?? '',
          orgId: v.org,
          forName: v.forName,
          name: v.service.name,
          minutes: v.service.minutes,
          pricePaise: v.service.pricePaise,
          day: v.day,
          slot: v.slot,
          address: v.address,
          wantsWoman: v.wantsWoman,
          words: v.words,
          rxDoctor: v.rxDoctor,
          rxLines: v.rxLines,
          status: v.status,
          nurse: const [CareStatus.confirmed, CareStatus.onWay, CareStatus.arrived, CareStatus.done].contains(v.status)
              ? _nurse(v.org, v.nurse)?.name.split(' ').first
              : null,
          code: v.status == CareStatus.confirmed || v.status == CareStatus.onWay ? v.code : null,
          codeLocked: (v.status == CareStatus.confirmed || v.status == CareStatus.onWay) && v.codeTries >= 5,
          declinedReason: v.declinedReason,
          requestedAt: v.requestedAt,
          onWayAt: v.onWayAt,
          arrivedAt: v.arrivedAt,
          doneAt: v.doneAt,
          note: (v.note?.signed ?? false) ? v.note : null,
        ),
    ]);
  });

  @override
  Future<MAnswer<bool>> cancel(String id) => _step('homecare_cancel', () {
    final v = _find(id);
    if (v == null || !v.mine) return const MAnswer.no('not_found');
    if (!v.status.cancellable) return const MAnswer.no('too_late');
    v.status = CareStatus.cancelled;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<String>> newCode(String id) => _step('homecare_new_code', () {
    final v = _find(id);
    if (v == null || !v.mine) return const MAnswer.no('not_found');
    if (v.status != CareStatus.confirmed && v.status != CareStatus.onWay) return const MAnswer.no('too_late');
    v
      ..code = _code()
      ..codeTries = 0;
    return MAnswer.ok(v.code!);
  });
}
