// ApneDoctors OS in memory: a sample hospital (Sahyog Hospital, Ahmedabad) and the rules the server will keep, so every
// screen is drawn on real behaviour before it is connected. Each role sees and changes only its part.

import 'apnedoctors_os.dart';

class MemoryApneDoctorsOsService implements ApneDoctorsOsService {
  MemoryApneDoctorsOsService({this.role = OsRole.admin, this.offline = false}) : h = sampleHospital(role) {
    h.wards = [
      for (final w in {for (final b in h.beds) b.ward}) OsWard('w-$w', w),
    ];
    // Kamla Ben linked her stay to her own account on her phone; her summary is signed and one medicine written.
    h.links['a1'] = OsStayLink('a1', 'linked', shares: const ['steps', 'summary', 'medicines']);
    h.summaries['a1'] = (
      words:
          'Admitted with fever and weakness for 5 days. Given fluids and watched; settled. Home with rest and fluids. '
          'Review in the clinic after a week.',
      by: 'Dr Anjali Mehta',
      at: DateTime(2026, 12, 24, 9, 40),
    );
    h.homeMeds.add(
      OsHomeMed('m-a1', 'a1', 'Tab. Paracetamol 500 mg, when feverish, at most 3 a day, 3 days', 'Dr Anjali Mehta'),
    );
    for (final t in h.tokens) {
      _words[t.id] = t.words;
      _codes[t.id] = _code();
    }
    for (final q in h.queues) {
      if (q.doctor == h.me) h.queues[h.queues.indexOf(q)] = _mineCopy(q);
    }
    for (final m in h.moves) {
      if (h.queues.any((q) => q.id == m.toDoctor && q.mine)) h.moves[h.moves.indexOf(m)] = _mineMove(m);
    }
    _opdSync();
  }

  static OsQueue _mineCopy(OsQueue q) => OsQueue(
    q.doctor,
    q.dept,
    q.waiting,
    q.minutesEach,
    id: q.id,
    deptId: q.deptId,
    room: q.room,
    mine: true,
    available: q.available,
  );
  static OsMove _mineMove(OsMove m) => OsMove(
    m.id,
    m.patient,
    m.token,
    m.from,
    m.to,
    m.minutesNow,
    m.minutesThen,
    m.state,
    tokenId: m.tokenId,
    toDoctor: m.toDoctor,
    onPhone: m.onPhone,
    mine: true,
    patientBy: m.patientBy,
  );

  @override
  String? open;
  var _n = 0;
  String _id(String kind) => '$kind-${++_n}';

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

  // ------------------------------------------------------------------------------------------------------------ OPD

  /// Who may read why a patient came and the slip's code; the queues, the asks and the moves worth asking, worked out
  /// again after every change (HOP-05).
  final Map<String, String?> _words = {};

  /// Ambulances already put on the ER board (AE-05: they're never received twice).
  final Set<String> _received = {};
  final Map<String, String?> _codes = {};

  void _opdSync() {
    final desk = {OsRole.admin, OsRole.reception, OsRole.er}.contains(role);
    h.opd = desk || role == OsRole.doctor || role == OsRole.nurse;
    h.opdDepts = [for (final d in h.departments) (id: d, name: d)];
    for (final q in h.queues) {
      final open = h.tokens.where((t) => t.doctorId == q.id && t.open).toList();
      q
        ..waiting = open.length
        ..seen = h.tokens.where((t) => t.doctorId == q.id && t.status == 'seen').length
        ..nowSeeing = _top(q.id, 'in_room') ?? _top(q.id, 'called');
    }
    for (final t in h.tokens) {
      final q = _queue(t.doctorId);
      t
        ..state = osTokenWords(t.status)
        ..ahead = h.tokens.where((x) => x.doctorId == t.doctorId && x.number < t.number && x.open).length
        ..words = desk || q.mine ? _words[t.id] : null
        ..code = desk && {'waiting', 'called', 'missed'}.contains(t.status) ? _codes[t.id] : null;
    }
    h.suggestions = [];
    if (role != OsRole.admin && role != OsRole.reception) return;
    final live = h.queues.where((q) => q.available).toList();
    for (final l in live) {
      final others = [
        for (final s in live)
          if (s.id != l.id && s.deptId == l.deptId && l.waitMinutes - s.waitMinutes >= 20) s,
      ]..sort((a, b) => a.waitMinutes.compareTo(b.waitMinutes));
      final s = others.firstOrNull;
      if (s == null) continue;
      final t =
          (h.tokens
                  .where((t) => t.doctorId == l.id && t.status == 'waiting' && !h.moves.any((m) => m.tokenId == t.id))
                  .toList()
                ..sort((a, b) => b.number.compareTo(a.number)))
              .firstOrNull;
      if (t == null || t.ahead * l.minutesEach <= s.waitMinutes) continue;
      h.suggestions.add(
        OsMove(
          '',
          t.name,
          t.number,
          l.doctor,
          s.doctor,
          t.ahead * l.minutesEach,
          s.waitMinutes,
          MoveState.suggested,
          tokenId: t.id,
          toDoctor: s.id,
        ),
      );
    }
  }

  OsQueue _queue(Object? id) => h.queues.where((q) => q.id == id).firstOrNull ?? (throw const _No('not_found'));
  OsToken _token(Object? id) => h.tokens.where((t) => t.id == id).firstOrNull ?? (throw const _No('not_found'));
  OsMove _move(Object? id) => h.moves.where((m) => m.id == id).firstOrNull ?? (throw const _No('not_found'));
  void _withdraw(String token) {
    for (final m in h.moves.where((m) => m.tokenId == token)) {
      if (m.state == MoveState.asked || m.state == MoveState.patientYes) m.state = MoveState.withdrawn;
    }
  }

  int? _top(String doctor, [String? status]) {
    int? n;
    for (final t in h.tokens) {
      if (t.doctorId == doctor && (status == null || t.status == status) && (n == null || t.number > n)) n = t.number;
    }
    return n;
  }

  int _next(String doctor) => (_top(doctor) ?? 0) + 1;

  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  String _code() {
    var n = 977 * (_codes.length + 31) + 1234567;
    return List.generate(6, (_) {
      final c = _alphabet[n % 32];
      n = n ~/ 32 + 7;
      return c;
    }).join();
  }

  @override
  Future<OsAnswer<OsSlip>> opdToken(String doctor, {required String name, int? age, String? words}) => _do(() {
    _may({OsRole.reception, OsRole.er});
    final q = _queue(doctor);
    if (!q.available) throw const _No('opd_paused');
    final n = _w(name, 2, 60);
    if (age != null && (age < 0 || age > 130)) throw const _No('field_invalid');
    final w = (words ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (w.length > 200) throw const _No('field_invalid');
    final t = OsToken(_next(q.id), n, q.doctor, 'Waiting', walkIn: true, id: _id('t'), doctorId: q.id, age: age);
    _words[t.id] = w.isEmpty ? null : w;
    _codes[t.id] = _code();
    h.tokens.add(t);
    _opdSync();
    return (
      id: t.id,
      token: t.number,
      code: _codes[t.id]!,
      doctor: q.doctor,
      room: q.room,
      ahead: t.ahead,
      minutes: t.ahead * q.minutesEach,
    );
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
  Future<OsAnswer<bool>> approveOt([DateTime? day]) => _do(() {
    _may({OsRole.ot});
    otApproved = true;
    h.otApproved[day ?? h.today] = h.me;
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
  Future<OsAnswer<bool>> approveReorder(String item, [int? qty]) => _do(() {
    _may({});
    final s = h.stock.where((x) => x.id == item).firstOrNull ?? (throw const _No('not_found'));
    s.approved = true;
    return true;
  });

  @override
  Future<OsAnswer<bool>> erToBed(String patient, String bed, {String? doctor, String? reason, String? payer}) =>
      _do(() {
        _may({OsRole.er, OsRole.doctor});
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

  OsAdmission _adm(Object? id) => h.admission('$id') ?? (throw const _No('not_found'));

  String _w(Object? v, int min, int max) {
    final t = '${v ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.length < min || t.length > max) throw const _No('field_invalid');
    return t;
  }

  int _i(Object? v, int min, int max) {
    final n = v is num ? v.toInt() : null;
    if (n == null || n < min || n > max) throw const _No('field_invalid');
    return n;
  }

  DateTime _d(Object? v) => DateTime.tryParse('$v') ?? (throw const _No('field_invalid'));

  /// The same rules as the server's functions (20261225120000_hospital_os_work), on the sample hospital.
  @override
  Future<OsAnswer<bool>> work(OsWork w) => _do(() {
    final p = w.params;
    switch (w.fn) {
      case 'hos_ward_save':
        _may({});
        final n = _w(p['p_name'], 1, 60);
        if (h.wards.any((x) => x.name.toLowerCase() == n.toLowerCase())) throw const _No('ward_exists');
        h.wards.add(OsWard(_id('w'), n));
      case 'hos_bed_add':
        _may({});
        final ward = h.wards.where((x) => x.id == p['p_ward']).firstOrNull ?? (throw const _No('not_found'));
        final l = _w(p['p_label'], 1, 20);
        if (h.beds.any((b) => b.ward == ward.name && b.label.toUpperCase() == l.toUpperCase())) {
          throw const _No('bed_exists');
        }
        h.beds.add(OsBed(_id('b'), ward.name, l, BedState.free));
      case 'hos_dept_save':
        _may({});
        final n = _w(p['p_name'], 2, 60);
        if (h.departments.any((d) => d.toLowerCase() == n.toLowerCase())) throw const _No('dept_exists');
        h.departments.add(n);
      case 'hos_rate_save':
        _may({});
        final n = _w(p['p_name'], 2, 80);
        h.rates
          ..removeWhere((r) => r.name.toLowerCase() == n.toLowerCase())
          ..add(
            OsRate(n, {
              Payer.cash: _i(p['p_cash'], 0, 1 << 40),
              Payer.insurer: _i(p['p_insurer'], 0, 1 << 40),
              Payer.corporate: _i(p['p_corporate'], 0, 1 << 40),
              Payer.scheme: _i(p['p_scheme'], 0, 1 << 40),
            }),
          );
      case 'hos_admit':
        _may({OsRole.reception, OsRole.er, OsRole.doctor});
        final b = h.beds.where((x) => x.id == p['p_bed']).firstOrNull ?? (throw const _No('not_found'));
        final name = _w(p['p_name'], 2, 80);
        final age = _i(p['p_age'], 0, 120);
        final why = _w(p['p_reason'], 2, 300);
        final doc = _w(p['p_doctor'], 2, 80);
        final home = _d(p['p_expected']);
        if (home.isBefore(h.today)) throw const _No('field_invalid');
        if (b.state != BedState.free) throw const _No('bed_taken');
        final id = _id('a');
        final payer = '${p['p_payer'] ?? 'Self'}'.trim().isEmpty ? 'Self' : '${p['p_payer']}'.trim();
        h.admissions.add(
          OsAdmission(
            id: id,
            name: name,
            age: age,
            ward: b.ward,
            bed: b.label,
            doctor: doc,
            dept: '${p['p_dept'] ?? ''}',
            reason: why,
            admitted: DateTime.now(),
            expectedHome: home,
            payer: payer,
          ),
        );
        b
          ..state = BedState.occupied
          ..admission = id;
      case 'hos_vitals_add':
        _may({OsRole.nurse, OsRole.doctor, OsRole.er});
        final a = _adm(p['p_admission']);
        h.vitals[a.id] = [
          OsVitals(
            at: DateTime.now(),
            resp: _i(p['p_resp'], 0, 80),
            spo2: _i(p['p_spo2'], 50, 100),
            oxygen: p['p_oxygen'] == true,
            systolic: _i(p['p_systolic'], 40, 300),
            pulse: _i(p['p_pulse'], 20, 250),
            temp: (p['p_temp'] as num?)?.toDouble() ?? (throw const _No('field_invalid')),
            avpu: Avpu.values.where((x) => x.name == p['p_avpu']).firstOrNull ?? Avpu.alert,
          ),
          ...?h.vitals[a.id],
        ];
      case 'hos_expected_home':
        _may({OsRole.doctor});
        _adm(p['p_admission']).expectedHome = _d(p['p_day']);
      case 'hos_discharge':
        _may({OsRole.doctor});
        final a = _adm(p['p_admission']);
        if (!a.readyToGo) throw const _No('still_held');
        h.admissions.remove(a);
        for (final b in h.beds.where((b) => b.admission == a.id)) {
          b
            ..state = BedState.cleaning
            ..admission = null;
        }
      case 'hos_dose_add':
        _may({OsRole.doctor});
        final a = _adm(p['p_admission']);
        h.doses.add(OsDose(_id('d'), a.id, _w(p['p_order'], 2, 300), _d(p['p_due']).toLocal()));
      case 'hos_fluid_add':
        _may({OsRole.nurse, OsRole.doctor, OsRole.er});
        final a = _adm(p['p_admission']);
        final i = _i(p['p_in'], 0, 20000), o = _i(p['p_out'], 0, 20000);
        if (i + o == 0) throw const _No('field_invalid');
        final old = h.fluids.where((f) => f.admission == a.id).firstOrNull;
        h.fluids
          ..remove(old)
          ..add(OsFluids(a.id, (old?.inMl ?? 0) + i, (old?.outMl ?? 0) + o));
      case 'hos_ot_case_add':
        _may({OsRole.ot, OsRole.doctor});
        final day = _d(p['p_day']);
        h.cases.add(
          OsCase(
            _id('c'),
            _w(p['p_room'], 1, 40),
            _w(p['p_surgeon'], 2, 80),
            _w(p['p_procedure'], 2, 120),
            _w(p['p_patient'], 2, 80),
            const [],
            CaseState.planned,
          )..day = day,
        );
        h.otApproved.remove(DateTime(day.year, day.month, day.day));
        otApproved = false;
      case 'hos_ot_case_state':
        _may({OsRole.ot});
        final c = h.cases.where((x) => x.id == p['p_case']).firstOrNull ?? (throw const _No('not_found'));
        final to = p['p_state'];
        if (c.state == CaseState.planned && to == 'in_theatre') {
          c
            ..state = CaseState.inTheatre
            ..start = DateTime.now();
        } else if (c.state == CaseState.inTheatre && to == 'done') {
          c
            ..state = CaseState.done
            ..ended = DateTime.now();
        } else if (c.state == CaseState.planned && to == 'cancelled') {
          h.cases.remove(c);
        } else {
          throw const _No('case_state');
        }
      case 'hos_sample_add':
        _may({OsRole.doctor, OsRole.er});
        final a = _adm(p['p_admission']);
        h.samples.add(
          OsSample(_id('s'), '${a.ward}, bed ${a.bed}', a.name, _w(p['p_test'], 2, 120), 'ordered', admission: a.id),
        );
      case 'hos_sample_state':
        final to = '${p['p_state']}';
        _may(to == 'collected' ? {OsRole.lab, OsRole.nurse} : {OsRole.lab});
        final x = h.samples.where((s) => s.id == p['p_sample']).firstOrNull ?? (throw const _No('not_found'));
        const next = {'ordered': 'collected', 'collected': 'received', 'received': 'resulted'};
        if (next[x.state] != to) throw const _No('sample_state');
        x.state = to;
      case 'hos_sample_critical':
        _may({OsRole.lab});
        final x = h.samples.where((s) => s.id == p['p_sample']).firstOrNull ?? (throw const _No('not_found'));
        if (x.state != 'received' && x.state != 'resulted') throw const _No('sample_state');
        final v = _w(p['p_value'], 1, 200);
        h.samples[h.samples.indexOf(x)] = OsSample(
          x.id,
          x.ward,
          x.patient,
          x.test,
          'resulted',
          critical: v,
          admission: x.admission,
        );
      case 'hos_sample_seen':
        _may({OsRole.doctor, OsRole.er});
        final x = h.samples.where((s) => s.id == p['p_sample']).firstOrNull ?? (throw const _No('not_found'));
        if (x.critical == null) throw const _No('already_seen');
        h.samples[h.samples.indexOf(x)] = OsSample(
          x.id,
          x.ward,
          x.patient,
          x.test,
          x.state,
          admission: x.admission,
          seenBy: h.me,
        );
      case 'hos_study_add':
        _may({OsRole.doctor, OsRole.er});
        final a = _adm(p['p_admission']);
        h.studies.add(
          OsStudy(
            _id('st'),
            a.name,
            _w(p['p_study'], 2, 120),
            Urgency.values.where((u) => u.name == p['p_urgency']).firstOrNull ?? (throw const _No('field_invalid')),
            DateTime.now(),
            h.me,
            admission: a.id,
          ),
        );
      case 'hos_indent_add':
        _may({OsRole.nurse, OsRole.doctor});
        final items = [
          for (final i in (p['p_items'] as List? ?? const []))
            if ('$i'.trim().isNotEmpty) '$i'.trim(),
        ];
        if (items.isEmpty) throw const _No('field_invalid');
        h.indents.add(OsIndent(_id('i'), _w(p['p_ward'], 1, 60), items));
      case 'hos_ndps_move':
        _may({OsRole.pharmacy});
        final m = _w(p['p_medicine'], 2, 120);
        final q = _i(p['p_qty'], 1, 100000);
        final kind = '${p['p_kind']}';
        final i = h.ndps.indexWhere((n) => n.medicine.toLowerCase() == m.toLowerCase());
        final n = i < 0 ? null : h.ndps[i];
        switch (kind) {
          case 'opening':
            if (n != null) throw const _No('already_opened');
            h.ndps.add(OsNdps(m, q, 0, 0));
          case 'received':
            final x = OsNdps(
              n?.medicine ?? m,
              n?.opening ?? 0,
              (n?.received ?? 0) + q,
              n?.given ?? 0,
              destroyed: n?.destroyed ?? 0,
            );
            i < 0 ? h.ndps.add(x) : h.ndps[i] = x;
          case 'given' || 'destroyed':
            if (kind == 'given') _w(p['p_patient'], 2, 80);
            if (n == null || n.balance < q) throw const _No('ndps_short');
            h.ndps[i] = OsNdps(
              n.medicine,
              n.opening,
              n.received,
              n.given + (kind == 'given' ? q : 0),
              destroyed: n.destroyed + (kind == 'destroyed' ? q : 0),
            );
          default:
            throw const _No('field_invalid');
        }
      case 'hos_bill_line_add' || 'hos_deposit_add':
        _may({OsRole.billing});
        final a = _adm(p['p_admission']);
        final b = h.bills[a.id] ??= OsBill(a.id, [], 0);
        if (b.finalised) throw const _No('bill_final');
        if (w.fn == 'hos_bill_line_add') {
          b.lines.add(OsBillLine(_w(p['p_name'], 2, 120), _i(p['p_paise'], 1, 1 << 40), id: _id('l')));
        } else {
          h.bills[a.id] = OsBill(
            a.id,
            b.lines,
            b.depositPaise + _i(p['p_paise'], 1, 1 << 40),
            insurerPaise: b.insurerPaise,
          );
        }
      case 'hos_bill_line_remove':
        _may({OsRole.billing});
        final b =
            h.bills.values.where((b) => b.lines.any((l) => l.id == p['p_line'])).firstOrNull ??
            (throw const _No('not_found'));
        if (b.finalised) throw const _No('bill_final');
        b.lines.removeWhere((l) => l.id == p['p_line']);
      case 'hos_bill_insurer':
        _may({OsRole.insurance});
        final a = _adm(p['p_admission']);
        if (!a.insured) throw const _No('not_insured');
        final b = h.bills[a.id] ??= OsBill(a.id, [], 0);
        if (b.finalised) throw const _No('bill_final');
        b.insurerPaise = _i(p['p_paise'], 0, 1 << 40);
      case 'hos_claim_save':
        _may({OsRole.insurance});
        final a = _adm(p['p_admission']);
        if (!a.insured) throw const _No('not_insured');
        final old = h.claims.where((c) => c.admission == a.id).firstOrNull;
        if (old?.sent != null) throw const _No('already_sent');
        h.claims
          ..remove(old)
          ..add(
            OsClaim(
              id: old?.id ?? _id('k'),
              admission: a.id,
              insurer: a.payer,
              amountPaise: h.bills[a.id]?.totalPaise ?? 0,
              papers: old?.papers ?? {},
              policyDays: h.today.difference(_d(p['p_policy_start'])).inDays,
              roomPaise: _i(p['p_room'], 0, 1 << 40),
              roomLimitPaise: _i(p['p_room_limit'], 0, 1 << 40),
              sumLeftPaise: _i(p['p_sum_left'], 0, 1 << 40),
              accident: p['p_accident'] == true,
              copayPct: _i(p['p_copay'], 0, 100),
              second: (p['p_second'] as String?)?.trim().isEmpty ?? true ? null : '${p['p_second']}'.trim(),
            ),
          );
      case 'hos_claim_paper':
        _may({OsRole.insurance});
        final c = h.claims.where((x) => x.id == p['p_claim']).firstOrNull ?? (throw const _No('not_found'));
        final paper = '${p['p_paper']}';
        if (!claimPapers.contains(paper)) throw const _No('paper_unknown');
        if (c.sent != null) throw const _No('already_sent');
        p['p_on'] == true ? c.papers.add(paper) : c.papers.remove(paper);
      case 'hos_store_item_add':
        _may({OsRole.pharmacy, OsRole.ot});
        final n = _w(p['p_name'], 2, 80);
        if (h.stock.any((x) => x.name.toLowerCase() == n.toLowerCase())) throw const _No('item_exists');
        h.stock.add(OsStock(n, _w(p['p_unit'], 1, 20), _i(p['p_stock'], 0, 10000000), 0, 0, id: _id('it')));
      case 'hos_store_move':
        _may({OsRole.pharmacy, OsRole.ot});
        final i = h.stock.indexWhere((x) => x.id == p['p_item']);
        if (i < 0) throw const _No('not_found');
        final x = h.stock[i];
        final q = _i(p['p_qty'], 0, 10000000);
        final kind = '${p['p_kind']}';
        if (kind == 'used' && q > x.stock) throw const _No('not_enough');
        final stock = switch (kind) {
          'received' => x.stock + q,
          'used' => x.stock - q,
          'counted' => q,
          _ => throw const _No('field_invalid'),
        };
        h.stock[i] = OsStock(x.name, x.unit, stock, x.perDay, x.planned, id: x.id, approvedQty: x.approvedQty)
          ..approved = x.approved;
      case 'hos_er_add':
        _may({OsRole.er, OsRole.doctor, OsRole.nurse, OsRole.reception});
        h.er.add(
          OsErPatient(
            _id('e'),
            _w(p['p_name'], 2, 80),
            _i(p['p_age'], 0, 120),
            _i(p['p_level'], 1, 5),
            DateTime.now(),
            _w(p['p_words'], 2, 300),
          ),
        );
      case 'hos_er_ready':
        _may({OsRole.er, OsRole.doctor, OsRole.nurse});
        if (_received.contains(p['p_request'])) throw const _No('already_received');
        final a = h.ambulances.where((x) => x.id == p['p_request']).firstOrNull ?? (throw const _No('not_found'));
        if (a.seenAt == null) {
          a
            ..seenAt = DateTime.now()
            ..seenBy = nameFor(role);
        }
      case 'hos_er_receive':
        _may({OsRole.er, OsRole.doctor, OsRole.nurse, OsRole.reception});
        if (_received.contains(p['p_request'])) throw const _No('already_received');
        final a = h.ambulances.where((x) => x.id == p['p_request']).firstOrNull ?? (throw const _No('not_found'));
        final name = (p['p_name'] as String?)?.trim().replaceAll(RegExp(r'\s+'), ' ');
        final age = (p['p_age'] as int?) ?? a.age ?? (throw const _No('field_invalid'));
        h.er.add(
          OsErPatient(
            _id('e'),
            _w(name == null || name.isEmpty ? a.name : name, 2, 80),
            _i(age, 0, 120),
            _i(p['p_level'], 1, 5),
            DateTime.now(),
            a.note ?? 'Brought by ${a.service}',
          ),
        );
        h.ambulances.remove(a);
        _received.add(a.id);
      case 'hos_er_left':
        _may({OsRole.er, OsRole.doctor});
        final e = h.er.where((x) => x.id == p['p_er']).firstOrNull ?? (throw const _No('not_found'));
        h.er.remove(e);
      case 'hos_staff_save':
        _may({});
        final i = h.staff.indexWhere((x) => (x.id ?? x.name) == p['p_member']);
        if (i < 0) throw const _No('not_member');
        final x = h.staff[i];
        h.staff[i] = OsStaff(
          x.name,
          x.role,
          '${p['p_unit'] ?? ''}',
          x.shift,
          council: p['p_council'] as String?,
          registration: p['p_registration'] as String?,
          expires: p['p_expires'] == null ? null : _d(p['p_expires']),
          id: x.id,
        );
      case 'hos_roster_set':
        _may({});
        final x =
            h.staff.where((x) => (x.id ?? x.name) == p['p_member']).firstOrNull ?? (throw const _No('not_member'));
        x.shift = Shift.values.where((s) => s.name == p['p_shift']).firstOrNull;
      case 'hos_cover_set':
        _may({});
        final ward = h.wards.where((x) => x.id == p['p_ward']).firstOrNull ?? (throw const _No('not_found'));
        final n = _i(p['p_per_nurse'], 1, 30);
        final patients = h.admissions.where((a) => a.ward == ward.name).length;
        h.cover
          ..removeWhere((c) => c.unit == ward.name)
          ..add(OsCover(ward.name, n, patients, ward: ward.id));
      case 'hos_complaint_add':
        _may({OsRole.reception});
        h.complaints.add(OsComplaint(_id('q'), _w(p['p_patient'], 2, 80), _w(p['p_words'], 5, 1000), DateTime.now()));
      case 'hos_complaint_ack':
        _may({OsRole.reception});
        final c = h.complaints.where((x) => x.id == p['p_complaint']).firstOrNull ?? (throw const _No('not_found'));
        if (c.acknowledged != null) throw const _No('already_acknowledged');
        c.acknowledged = DateTime.now();
      case 'hos_estimate_save':
        _may({OsRole.billing, OsRole.reception, OsRole.insurance});
        final lines = [
          for (final l in (p['p_lines'] as List? ?? const []))
            OsBillLine(_w((l as Map)['name'], 2, 120), _i(l['paise'], 1, 1 << 40)),
        ];
        final low = _i(p['p_low'], 0, 120), high = _i(p['p_high'], 0, 120);
        if (lines.isEmpty || high < low) throw const _No('field_invalid');
        h.estimates.insert(
          0,
          OsEstimate(
            _id('x'),
            _w(p['p_patient'], 2, 80),
            _w(p['p_procedure'], 2, 120),
            Payer.values.where((x) => x.name == p['p_payer']).firstOrNull ?? (throw const _No('field_invalid')),
            lines,
            daysLow: low,
            daysHigh: high,
          ),
        );
      case 'hos_estimate_yes':
        _may({OsRole.billing, OsRole.reception, OsRole.insurance});
        final e = h.estimates.where((x) => x.id == p['p_estimate']).firstOrNull ?? (throw const _No('not_found'));
        if (e.sent == null) throw const _No('not_given');
        if (e.patientYes != null) throw const _No('already_yes');
        e.patientYes = DateTime.now();
      case 'hos_enquiry_add':
        _may({OsRole.reception});
        h.enquiries.add(
          OsEnquiry(
            _id('n'),
            _w(p['p_name'], 1, 80),
            switch (p['p_way']) {
              'call' => EnquiryWay.call,
              'walk_in' => EnquiryWay.walkIn,
              'whatsapp' => EnquiryWay.whatsapp,
              _ => EnquiryWay.app,
            },
            _w(p['p_words'], 2, 500),
            DateTime.now(),
            EnquiryState.open,
            dept: p['p_dept'] as String?,
          ),
        );
      // ---- the patient's stay (20261225130000_hospital_stay)
      case 'hos_summary_sign':
        _may({OsRole.doctor});
        final a = _adm(p['p_admission']);
        final words = '${p['p_words'] ?? ''}'.trim();
        if (words.length < 10 || words.length > 8000) throw const _No('field_invalid');
        if (h.summaries.containsKey(a.id)) throw const _No('already_signed');
        h.summaries[a.id] = (words: words, by: h.me, at: DateTime.now());
        a.done[Blocker.summary] ??= DateTime.now();
      case 'hos_home_med_add':
        _may({OsRole.doctor});
        final a = _adm(p['p_admission']);
        final line = _w(p['p_line'], 2, 300);
        if (h.homeMeds.where((m) => m.admission == a.id).length >= 30) throw const _No('too_many');
        h.homeMeds.add(OsHomeMed(_id('m'), a.id, line, h.me));
      case 'hos_home_med_remove':
        _may({OsRole.doctor});
        final m = h.homeMeds.where((x) => x.id == p['p_med']).firstOrNull ?? (throw const _No('not_found'));
        if (m.seen != null) throw const _No('already_seen');
        h.homeMeds.remove(m);
      case 'hos_form_send':
        _may({OsRole.reception, OsRole.doctor});
        final a = _adm(p['p_admission']);
        final title = _w(p['p_title'], 2, 120);
        final words = '${p['p_words'] ?? ''}'.trim();
        if (words.length < 20 || words.length > 8000) throw const _No('field_invalid');
        if (h.links[a.id]?.status != 'linked') throw const _No('not_linked');
        if (h.forms.where((f) => f.admission == a.id && f.signed == null && f.declined == null).length >= 5) {
          throw const _No('too_many');
        }
        h.forms.add(OsForm(_id('f'), a.id, a.name, title, h.me, DateTime.now()));
      case 'hos_referral_add':
        _may({OsRole.doctor});
        final a = _adm(p['p_admission']);
        final why = _w(p['p_why'], 2, 300);
        final shares = [for (final x in (p['p_shares'] as List? ?? const [])) '$x'];
        if (!shares.every((x) => x == 'summary' || x == 'vitals')) throw const _No('field_invalid');
        if (h.links[a.id]?.status != 'linked') throw const _No('not_linked');
        final to = _places.where((x) => x.id == p['p_to']).firstOrNull ?? (throw const _No('hospital_unavailable'));
        if (h.referrals.any(
          (r) => !r.incoming && r.admission == a.id && r.other == to.name && (r.state == 'asked' || r.state == 'sent'),
        )) {
          throw const _No('already_asked');
        }
        h.referrals.add(
          OsReferral(_id('r'), false, a.name, to.name, why, false, shares, 'asked', admission: a.id, city: to.city),
        );
      case 'hos_referral_answer':
        _may({OsRole.doctor, OsRole.reception});
        final r =
            h.referrals.where((x) => x.id == p['p_referral'] && x.incoming).firstOrNull ??
            (throw const _No('not_found'));
        if (r.state != 'sent') throw const _No('referral_state');
        final accept = p['p_accept'] == true;
        final words = '${p['p_words'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (!accept && (words.length < 2 || words.length > 500)) throw const _No('field_invalid:answer');
        r
          ..state = accept ? 'accepted' : 'declined'
          ..answer = words.isEmpty ? null : words;
      case 'hos_referral_withdraw':
        _may({OsRole.doctor});
        final r =
            h.referrals.where((x) => x.id == p['p_referral'] && !x.incoming).firstOrNull ??
            (throw const _No('not_found'));
        if (r.state != 'asked' && r.state != 'sent') throw const _No('referral_state');
        r.state = 'withdrawn';
      case 'hos_ot_book':
        _may({OsRole.ot, OsRole.doctor});
        final a = _adm(p['p_admission']);
        final day = _d(p['p_day']);
        h.cases.add(
          OsCase(
              _id('c'),
              _w(p['p_room'], 1, 40),
              _w(p['p_surgeon'], 2, 80),
              _w(p['p_procedure'], 2, 120),
              a.name,
              const [],
              CaseState.planned,
            )
            ..day = day
            ..admission = a.id,
        );
        h.otApproved.remove(DateTime(day.year, day.month, day.day));
        otApproved = false;
      // OPD, as 20261225140000_hospital_opd keeps it (HOP-01 … HOP-09)
      case 'hos_opd_doctor_save':
        _may({});
        final who = h.staff.where((x) => (x.id ?? x.name) == p['p_member']).firstOrNull;
        if (who == null || who.role != OsRole.doctor) throw const _No('not_a_doctor');
        final dept = p['p_department'] as String?;
        if (dept != null && !h.departments.contains(dept)) throw const _No('not_found');
        final minutes = _i(p['p_minutes'], 3, 60);
        final room = '${p['p_room'] ?? ''}'.trim();
        if (room.length > 40) throw const _No('field_invalid');
        final old = h.queues.where((q) => q.doctor == who.name).firstOrNull;
        h.queues
          ..remove(old)
          ..add(
            OsQueue(
              who.name,
              dept ?? '',
              old?.waiting ?? 0,
              minutes,
              id: old?.id ?? _id('q'),
              deptId: dept,
              room: room.isEmpty ? null : room,
              mine: who.name == h.me,
              available: old?.available ?? true,
            ),
          );
      case 'hos_opd_pause':
        final q = _queue(p['p_doctor']);
        if (role != OsRole.admin && role != OsRole.reception && !(role == OsRole.doctor && q.mine)) {
          throw const _No('not_your_part');
        }
        q.available = p['p_paused'] != true;
      case 'hos_opd_doctor_remove':
        _may({});
        final q = _queue(p['p_doctor']);
        if (h.tokens.any((t) => t.doctorId == q.id && t.open)) throw const _No('tokens_waiting');
        h.queues.remove(q);
      case 'hos_opd_step':
        final t = _token(p['p_token']);
        final q = _queue(t.doctorId);
        final to = '${p['p_to']}';
        if (role == OsRole.doctor && !q.mine) throw const _No('not_your_queue');
        if (!(role == OsRole.admin ||
            (role == OsRole.doctor && q.mine) ||
            (role == OsRole.reception && const {'called', 'missed', 'waiting', 'cancelled'}.contains(to)))) {
          throw const _No('not_your_part');
        }
        final from = t.status;
        final ok = switch (to) {
          'called' => from == 'waiting',
          'in_room' => from == 'waiting' || from == 'called',
          'seen' => from == 'called' || from == 'in_room',
          'missed' => from == 'waiting' || from == 'called',
          'waiting' => from == 'missed',
          'cancelled' => from == 'waiting' || from == 'called' || from == 'missed',
          _ => false,
        };
        if (!ok) throw const _No('step_invalid');
        t.status = to;
        if (to != 'waiting') _withdraw(t.id);
      case 'hos_opd_move_ask':
        _may({OsRole.reception});
        final t = _token(p['p_token']);
        final from = _queue(t.doctorId);
        final to = _queue(p['p_to']);
        if (t.status != 'waiting') throw const _No('token_not_waiting');
        if (to.id == from.id) throw const _No('same_doctor');
        if (to.deptId != from.deptId) throw const _No('not_same_department');
        if (!to.available) throw const _No('opd_paused');
        if (h.moves.any((m) => m.tokenId == t.id && m.state == MoveState.patientNo)) throw const _No('said_no');
        if (h.moves.any((m) => m.tokenId == t.id && (m.state == MoveState.asked || m.state == MoveState.patientYes))) {
          throw const _No('already_asked');
        }
        final now = t.ahead * from.minutesEach;
        final then = to.waitMinutes;
        if (then >= now) throw const _No('not_sooner');
        h.moves.insert(
          0,
          OsMove(
            _id('mv'),
            t.name,
            t.number,
            from.doctor,
            to.doctor,
            now,
            then,
            MoveState.asked,
            tokenId: t.id,
            toDoctor: to.id,
            onPhone: t.onPhone,
            mine: to.mine,
          ),
        );
      case 'hos_opd_move_desk':
        _may({OsRole.reception});
        final m = _move(p['p_move']);
        if (_token(m.tokenId).onPhone) throw const _No('ask_on_phone');
        if (m.state != MoveState.asked) throw const _No('already_answered');
        m
          ..state = p['p_yes'] == true ? MoveState.patientYes : MoveState.patientNo
          ..patientBy = 'desk';
      case 'hos_opd_move_decide':
        final m = _move(p['p_move']);
        final to = _queue(m.toDoctor);
        if (role != OsRole.doctor || !to.mine) throw const _No('not_your_queue');
        if (m.state != MoveState.asked && m.state != MoveState.patientYes) throw const _No('already_answered');
        if (p['p_accept'] != true) {
          m.state = MoveState.declined;
        } else {
          if (m.state != MoveState.patientYes) throw const _No('patient_not_yet');
          final t = _token(m.tokenId);
          if (t.status != 'waiting') throw const _No('token_not_waiting');
          final nt = OsToken(
            _next(to.id),
            t.name,
            to.doctor,
            'Waiting',
            walkIn: true,
            id: _id('t'),
            doctorId: to.id,
            age: t.age,
            onPhone: t.onPhone,
            movedFrom: t.number,
          );
          _words[nt.id] = _words[t.id];
          _codes[nt.id] = _codes.remove(t.id);
          t.status = 'moved';
          h.tokens.add(nt);
          m.state = MoveState.accepted;
        }
      case 'hos_opd_move_withdraw':
        _may({OsRole.reception});
        final m = _move(p['p_move']);
        if (m.state != MoveState.asked && m.state != MoveState.patientYes) throw const _No('already_answered');
        m.state = MoveState.withdrawn;
      default:
        throw const _No('soon');
    }
    _opdSync();
    return true;
  });

  /// Other hospitals on ApneDoctors OS in the sample, by name.
  static const _places = [
    (id: 'h-narmada', name: 'Narmada Heart Institute', city: 'Vadodara'),
    (id: 'h-sterling', name: 'Sterling Hospital', city: 'Ahmedabad'),
  ];

  @override
  Future<OsAnswer<({String code, DateTime expires})>> stayCode(String admission) => _do(() {
    _may({OsRole.reception, OsRole.doctor, OsRole.nurse, OsRole.er, OsRole.billing});
    final a = _adm(admission);
    final l = h.links[a.id];
    if (l?.status == 'linked') throw const _No('already_linked');
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final seed = DateTime.now().microsecondsSinceEpoch + ++_n;
    final code = [for (var i = 0; i < 8; i++) alphabet[(seed ~/ (i + 1) * 7 + i * 13) % 32]].join();
    final expires = DateTime.now().add(const Duration(hours: 24));
    h.links[a.id] = OsStayLink(a.id, 'waiting', code: code, expires: expires);
    return (code: code, expires: expires);
  });

  @override
  Future<OsAnswer<List<({String id, String name, String city})>>> referralPlaces() => _do(() {
    _may({OsRole.doctor, OsRole.reception});
    return [..._places];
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
    departments: ['General medicine', 'Orthopaedics', 'Obstetrics', 'General surgery', 'Emergency', 'Radiology'],
    beds: beds,
    admissions: admissions,
    queues: [
      OsQueue('Dr Karan Shah', 'General medicine', 0, 8, id: 'q1', deptId: 'General medicine', room: 'Room 5'),
      OsQueue('Dr Anjali Mehta', 'General medicine', 0, 8, id: 'q2', deptId: 'General medicine', room: 'Room 4'),
      OsQueue('Dr Vikram Desai', 'Orthopaedics', 0, 12, id: 'q3', deptId: 'Orthopaedics', room: 'Room 2'),
      OsQueue('Dr Neha Iyer', 'Obstetrics', 0, 15, id: 'q4', deptId: 'Obstetrics', room: 'Room 7'),
    ],
    // Pooja Patel follows token 20 on her phone and said yes to Dr Mehta; it waits for Dr Mehta to accept.
    moves: [
      OsMove(
        'm2',
        'Pooja Patel',
        20,
        'Dr Karan Shah',
        'Dr Anjali Mehta',
        104,
        24,
        MoveState.patientYes,
        tokenId: 't-q1-20',
        toDoctor: 'q2',
        onPhone: true,
        patientBy: 'phone',
      ),
    ],
    tokens: [
      ..._sampleTokens('q1', 'Dr Karan Shah', seen: 6, inRoom: 7, upTo: 20),
      ..._sampleTokens('q2', 'Dr Anjali Mehta', seen: 7, missed: 8, inRoom: 9, upTo: 11),
      ..._sampleTokens('q3', 'Dr Vikram Desai', seen: 3, inRoom: 4, upTo: 9),
      ..._sampleTokens('q4', 'Dr Neha Iyer', seen: 2, called: 3, upTo: 6),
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
        id: 'ar-9',
        service: 'Jeevan Ambulance',
        vehicle: 'GJ 01 AB 1234',
        kind: 'Basic life support',
        crew: 'Ramesh',
        name: 'Mohan Patel',
        age: 50,
        note: 'Fell from a scooter, awake, cut on the forehead, bleeding stopped',
        dueAt: _at(10, 38),
        card: (blood: 'O+', allergies: ['Penicillin'], conditions: const []),
        cardShared: true,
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
        'resulted',
        critical: 'pCO2 58 mmHg (the lab’s critical line: 55)',
        admission: 'a5',
      ),
      OsSample('s2', 'Ward 3', 'Rakesh Shah', 'Haemoglobin', 'received', admission: 'a2'),
      OsSample('s3', 'ICU', 'Imran Khan', 'Troponin I', 'collected', admission: 'a4'),
      OsSample('s4', 'Ward 1', 'Meera Joshi', 'Complete blood count', 'ordered', admission: 'a3'),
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
        [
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
        [
          OsBillLine('Private room, 2 days', 900000),
          OsBillLine('Knee replacement package', 18500000),
          OsBillLine('Implant', 6500000),
          OsBillLine('Physiotherapy, 2 sessions', 120000),
        ],
        5000000,
        insurerPaise: 20000000,
      ),
      'a3': OsBill('a3', [OsBillLine('Delivery package', 4500000), OsBillLine('Baby’s care', 300000)], 4800000)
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
    rates: [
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
    fluids: [OsFluids('a5', 1800, 1250), OsFluids('a4', 1500, 1600)],
  );
}

/// A doctor's sample OPD day: seen up to [seen], then the one in the room or called, the rest waiting.
List<OsToken> _sampleTokens(
  String q,
  String doctor, {
  required int seen,
  int? missed,
  int? inRoom,
  int? called,
  required int upTo,
}) {
  const names = [
    'Asha Verma',
    'Ravi Kumar',
    'Hasmukh Modi',
    'Bharat Joshi',
    'Sonal Bhatt',
    'Meena Desai',
    'Kiran Rao',
    'Farah Khan',
    'Jignesh Shah',
    'Lata Iyer',
    'Mohan Das',
    'Nisha Gupta',
    'Prakash Jain',
    'Rekha Nair',
    'Sanjay Mehra',
    'Tara Singh',
    'Usha Pillai',
    'Vivek Menon',
    'Ravi Kumar',
    'Pooja Patel',
  ];
  const words = ['Fever since Monday', 'Cough for a week', 'Knee hurts on the stairs', 'Report to show', null];
  final offset = {'q1': 0, 'q2': 7, 'q3': 3, 'q4': 11}[q] ?? 0;
  return [
    for (var n = 1; n <= upTo; n++)
      OsToken(
        n,
        q == 'q1' && n >= 19 ? names[n - 1] : names[(n + offset) % 18],
        doctor,
        '',
        walkIn: true,
        id: 't-$q-$n',
        doctorId: q,
        status: n <= seen
            ? 'seen'
            : n == missed
            ? 'missed'
            : n == inRoom
            ? 'in_room'
            : n == called
            ? 'called'
            : 'waiting',
        age: 18 + (n * 7 + offset * 3) % 60,
        words: words[(n + offset) % words.length],
        onPhone: (q == 'q1' && n == 20) || n % 5 == 0,
      ),
  ];
}
