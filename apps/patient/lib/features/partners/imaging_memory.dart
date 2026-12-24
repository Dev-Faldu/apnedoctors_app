import 'package:clock/clock.dart';

import '../book/book.dart' show ist, istDay;
import 'imaging.dart';
import 'partners.dart' show MAnswer, TeamRole;

/// A scan as the server keeps it, in memory.
class _Scan {
  _Scan({
    required this.id,
    required this.org,
    required this.prescription,
    required this.forName,
    required this.written,
    required this.study,
    required this.room,
    required this.startsAt,
    this.pregnant,
    this.mine = false,
    this.doctor = 'Asha Rao',
    this.doctorMine = false,
  });
  final String id;
  final String org;
  final String prescription;
  final String forName;
  final String written;
  final ScanStudy study;
  final ScanRoom room;
  final DateTime startsAt;
  final bool? pregnant;
  final bool mine;
  final String doctor;
  final bool doctorMine;
  ScanStatus status = ScanStatus.booked;
  DateTime? arrivedAt, scannedAt, reportedAt, signedAt, notedAt;
  String? findings, impression, viewerUrl, studyUid, signer, signerRegistration, note;
  DateTime get endsAt => startsAt.add(Duration(minutes: study.minutes));
  bool get released =>
      status == ScanStatus.signed &&
      (notedAt != null || (signedAt != null && !clock.now().isBefore(signedAt!.add(const Duration(hours: 24)))));
}

class _FormF {
  _FormF(this.id, this.booking, this.woman, this.age, this.indication, this.scanOn, this.declaredAt);
  final String id;
  String? booking;
  final String woman;
  int? age;
  String indication;
  int? weeks;
  final DateTime scanOn;
  final DateTime declaredAt;
  String? result;
  DateTime? signedAt, filedAt;
  String? signer, signerRegistration, filedRef;
}

/// A scan centre as the server keeps it, in memory, with the server's own rules and refusal words (IM-01–IM-10): for
/// the atlas, the screen tests and the journeys. [role] is the centre member signed in; [doctorMe] makes this phone the
/// referring doctor (Dr Asha Rao). The patient is always "you".
class MemoryImagingService implements ImagingService {
  MemoryImagingService({TeamRole role = TeamRole.owner, this.doctorMe = false, this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  /// Clearview Imaging in Ahmedabad (PCPNDT and AERB as typed), its two rooms and three studies, its team (Vikram the
  /// owner, Dr Kavya Desai the radiologist, Nikhil a technician, Meena at the counter), a day of scans in every state
  /// for I1–I3, Kamla's prescription from Dr Asha Rao (USG abdomen, Chest X-ray) and Priya's (USG obstetric).
  factory MemoryImagingService.sample({TeamRole role = TeamRole.owner, bool doctorMe = false, bool offline = false}) {
    final s = MemoryImagingService(role: role, doctorMe: doctorMe, offline: offline);
    s._seed();
    return s;
  }

  TeamRole _role;
  TeamRole get role => _role;

  /// Signs in as the centre's member with [r] (the journeys move between the counter, the room and the radiologist).
  void actAs(TeamRole r) => _role = r;
  final bool doctorMe;
  bool offline;

  /// Every function called, in order (the tests read it).
  final calls = <String>[];

  final known = <String, ({String name, String city, String? pcpndt, String? aerb})>{};
  final rooms = <String, List<ScanRoom>>{};
  final studies = <String, List<ScanStudy>>{};
  final radiologists = <String, List<String>>{};
  final scans = <String, _Scan>{};
  final forms = <String, _FormF>{};

  /// Prescriptions this phone's patient can book from: id → (doctor, whose, the scans written).
  final prescriptions = <String, ({String doctor, String forName, List<String> written})>{};
  int _n = 0;
  String _id(String p) => '$p-m${++_n}';

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  void addPrescription(String id, String doctor, String forName, List<String> written) =>
      prescriptions[id] = (doctor: doctor, forName: forName, written: written);

  bool get _reads => _role == TeamRole.owner || _role == TeamRole.radiologist;
  bool get _signs => _role == TeamRole.radiologist;
  static const _signer = (name: 'Kavya Desai', registration: 'Gujarat Medical Council G-31877');

  static final _sexWords = RegExp(
    r'\b(male|female|boy|girl|son|daughter|sex|gender|xx|xy|ladka|ladki)\b',
    caseSensitive: false,
  );

  /// India's wall-clock [h]:[m] on [day] (a UTC date), as an instant.
  static DateTime _at(DateTime day, int h, int m) =>
      DateTime.utc(day.year, day.month, day.day, h, m).subtract(const Duration(hours: 5, minutes: 30));

  static int _mins(String hhmm) {
    final p = hhmm.split(':');
    return (int.tryParse(p.first) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  // --------------------------------------------------------------------------------------------------- the sample day
  void _seed() {
    known['o-scan'] = (name: 'Clearview Imaging', city: 'Ahmedabad', pcpndt: 'GJ/PNDT/AHD/0412', aerb: 'AERB-R-81107');
    known['o-vision'] = (name: 'Vision Scans', city: 'Ahmedabad', pcpndt: 'GJ/PNDT/AHD/0977', aerb: null);
    const all = [1, 2, 3, 4, 5, 6, 7];
    rooms['o-scan'] = const [
      ScanRoom(id: 'rm-usg', kind: ScanKind.ultrasound, name: 'USG 1', days: all, opens: '08:00', closes: '20:00'),
      ScanRoom(id: 'rm-xr', kind: ScanKind.xray, name: 'X-ray 1', days: all, opens: '08:00', closes: '20:00'),
    ].toList();
    rooms['o-vision'] = const [
      ScanRoom(id: 'rm-v1', kind: ScanKind.ultrasound, name: 'Room A', days: all, opens: '09:00', closes: '18:00'),
    ].toList();
    studies['o-scan'] = const [
      ScanStudy(
        id: 'st-usg',
        kind: ScanKind.ultrasound,
        name: 'USG whole abdomen',
        also: ['USG abdomen', 'Ultrasound abdomen'],
        minutes: 20,
        pricePaise: 120000,
        prep: 'Come with a full bladder: drink 4 glasses of water an hour before, and don’t pass urine.',
      ),
      ScanStudy(
        id: 'st-obs',
        kind: ScanKind.ultrasound,
        name: 'Obstetric ultrasound',
        also: ['USG obstetric', 'Pregnancy scan'],
        minutes: 30,
        pricePaise: 150000,
        reportHours: 6,
      ),
      ScanStudy(
        id: 'st-cxr',
        kind: ScanKind.xray,
        name: 'X-ray chest PA',
        also: ['Chest X-ray', 'CXR', 'X-ray chest'],
        minutes: 10,
        pricePaise: 45000,
        prep: 'Take off any jewellery and anything metal above the waist.',
        reportHours: 4,
      ),
    ].toList();
    studies['o-vision'] = const [
      ScanStudy(
        id: 'st-v-usg',
        kind: ScanKind.ultrasound,
        name: 'Abdomen ultrasound',
        also: ['USG abdomen'],
        minutes: 30,
        pricePaise: 100000,
      ),
    ].toList();
    radiologists['o-scan'] = ['Kavya Desai'];
    radiologists['o-vision'] = [];
    addPrescription('rx-kamla-scan', 'Asha Rao', 'Kamla Sharma', const ['USG abdomen', 'Chest X-ray']);
    addPrescription('rx-priya-scan', 'Neha Joshi', 'Priya Sharma', const ['USG obstetric']);

    final today = istDay(clock.now());
    final usg = rooms['o-scan']![0], xr = rooms['o-scan']![1];
    final st = {for (final t in studies['o-scan']!) t.id: t};
    _Scan add(String id, String who, String written, String study, ScanRoom room, int h, int m, {bool? pregnant}) =>
        scans[id] = _Scan(
          id: id,
          org: 'o-scan',
          prescription: 'rx-$id',
          forName: who,
          written: written,
          study: st[study]!,
          room: room,
          startsAt: _at(today, h, m),
          pregnant: pregnant,
          doctorMine: doctorMe,
        );
    final now = clock.now();
    add('sc-1', 'Ravi Patel', 'USG abdomen', 'st-usg', usg, 9, 0)
      ..status = ScanStatus.signed
      ..arrivedAt = _at(today, 8, 52)
      ..scannedAt = _at(today, 9, 18)
      ..reportedAt = _at(today, 9, 40)
      ..signedAt = now.subtract(const Duration(minutes: 50))
      ..signer = _signer.name
      ..signerRegistration = _signer.registration
      ..findings =
          'Liver normal in size (13.8 cm) with normal echotexture. Gall bladder well distended, no calculi. CBD 4 mm. '
          'Pancreas and spleen normal. Both kidneys normal in size, no calculus or hydronephrosis.'
      ..impression = 'No abnormality seen in the abdomen.'
      ..viewerUrl = 'https://pacs.clearview.example/study/1.2.840.113619.2.55.3'
      ..studyUid = '1.2.840.113619.2.55.3';
    add('sc-2', 'Anita Shah', 'USG obstetric', 'st-obs', usg, 9, 30, pregnant: true)
      ..status = ScanStatus.scanned
      ..arrivedAt = _at(today, 9, 22)
      ..scannedAt = _at(today, 9, 58);
    forms['sc-2'] = _FormF(
      'ff-2',
      'sc-2',
      'Anita Shah',
      27,
      'USG obstetric',
      today,
      _at(today.subtract(const Duration(days: 1)), 18, 4),
    )..weeks = 20;
    add('sc-3', 'Meera Iyer', 'X-ray chest', 'st-cxr', xr, 10, 0)
      ..status = ScanStatus.scanned
      ..arrivedAt = _at(today, 9, 55)
      ..scannedAt = _at(today, 10, 6)
      ..reportedAt = _at(today, 10, 20)
      ..findings = 'Lung fields clear. Heart size normal. Both costophrenic angles clear. Bony cage normal.';
    add('sc-4', 'Suresh Rana', 'Chest X-ray', 'st-cxr', xr, 11, 0)
      ..status = ScanStatus.arrived
      ..arrivedAt = _at(today, 10, 54);
    add('sc-5', 'Farida Khan', 'USG abdomen', 'st-usg', usg, 11, 0);
    add('sc-6', 'Deepa Nair', 'Pregnancy scan', 'st-obs', usg, 16, 0, pregnant: true);
    forms['sc-6'] = _FormF(
      'ff-6',
      'sc-6',
      'Deepa Nair',
      31,
      'Pregnancy scan',
      today,
      _at(today.subtract(const Duration(days: 2)), 20, 11),
    );
    add('sc-7', 'Gopal Desai', 'X-ray chest', 'st-cxr', xr, 8, 30).status = ScanStatus.missed;
    // a Form F signed yesterday, still to file with the state
    final yday = today.subtract(const Duration(days: 1));
    final old = scans['sc-0'] =
        _Scan(
            id: 'sc-0',
            org: 'o-scan',
            prescription: 'rx-sc-0',
            forName: 'Lata Verma',
            written: 'USG obstetric',
            study: st['st-obs']!,
            room: usg,
            startsAt: _at(yday, 15, 0),
            pregnant: true,
          )
          ..status = ScanStatus.signed
          ..scannedAt = _at(yday, 15, 25)
          ..signedAt = _at(yday, 16, 10)
          ..signer = _signer.name
          ..signerRegistration = _signer.registration
          ..findings =
              'Single live intrauterine pregnancy. Cardiac activity present. Liquor adequate. Placenta posterior.'
          ..impression = 'Single live intrauterine pregnancy of about 24 weeks.';
    forms['sc-0'] =
        _FormF(
            'ff-0',
            old.id,
            'Lata Verma',
            29,
            'USG obstetric',
            yday,
            _at(yday.subtract(const Duration(days: 1)), 9, 30),
          )
          ..weeks = 24
          ..result = 'Single live intrauterine pregnancy of about 24 weeks. No anomaly seen.'
          ..signedAt = _at(yday, 16, 5)
          ..signer = _signer.name
          ..signerRegistration = _signer.registration;
  }

  /// The patient's own scan in [status] for the screens: Kamla's USG abdomen at Clearview, tomorrow at 10:00 when still
  /// to come; signed this morning, with or without the doctor's note.
  String patientScan(ScanStatus status, {bool noted = false, bool released = false, bool xray = false}) {
    final today = istDay(clock.now());
    final st = {for (final t in studies['o-scan']!) t.id: t};
    final later = status == ScanStatus.booked || status == ScanStatus.cancelled;
    final s = scans['mine-1'] = _Scan(
      id: 'mine-1',
      org: 'o-scan',
      prescription: 'rx-kamla-scan',
      forName: 'Kamla Sharma',
      written: xray ? 'Chest X-ray' : 'USG abdomen',
      study: st[xray ? 'st-cxr' : 'st-usg']!,
      room: rooms['o-scan']![xray ? 1 : 0],
      startsAt: later ? _at(today.add(const Duration(days: 1)), 10, 0) : _at(today, 9, 40),
      pregnant: xray ? null : false,
      mine: true,
    )..status = status;
    final now = clock.now();
    if (status.index >= ScanStatus.arrived.index && status != ScanStatus.cancelled) s.arrivedAt = _at(today, 9, 34);
    if (status == ScanStatus.scanned || status == ScanStatus.signed) s.scannedAt = _at(today, 9, 58);
    if (status == ScanStatus.signed) {
      s
        ..signedAt = released && !noted
            ? now.subtract(const Duration(hours: 25))
            : now.subtract(const Duration(hours: 1))
        ..signer = _signer.name
        ..findings =
            'Liver normal in size (14.1 cm) with mildly increased echotexture. Gall bladder normal, no calculi. '
            'CBD 4 mm. Pancreas, spleen and both kidneys normal.'
        ..impression = 'Mildly increased liver echotexture. Rest of the abdomen normal.'
        ..viewerUrl = 'https://pacs.clearview.example/study/1.2.840.113619.2.55.9';
      if (noted) {
        s
          ..notedAt = now.subtract(const Duration(minutes: 20))
          ..note = 'Nothing to worry about. Cut down on fried food and we’ll talk at your follow-up on Monday.';
      }
    }
    return s.id;
  }

  // ------------------------------------------------------------------------------------------------------- the centre
  @override
  Future<MAnswer<ScanSetup>> setup(String org) => _step('imaging_setup', () {
    if (!known.containsKey(org)) return const MAnswer.no('not_in_org');
    return MAnswer.ok(
      ScanSetup(
        role: _role,
        rooms: [...?rooms[org]],
        studies: [...?studies[org]],
        radiologists: [...?radiologists[org]],
      ),
    );
  });

  @override
  Future<MAnswer<String>> saveRoom(String org, String? id, ScanRoom room) => _step('imaging_room_save', () {
    if (!_reads) return const MAnswer.no('not_your_part');
    final name = room.name.trim();
    if (name.isEmpty || name.length > 40) return const MAnswer.no('field_invalid:name');
    if (room.days.isEmpty) return const MAnswer.no('field_invalid:days');
    if (_mins(room.opens) >= _mins(room.closes)) return const MAnswer.no('field_invalid:hours');
    final list = rooms.putIfAbsent(org, () => []);
    if (list.any((r) => r.id != id && r.name.toLowerCase() == name.toLowerCase())) {
      return const MAnswer.no('room_exists');
    }
    final saved = ScanRoom(
      id: id ?? _id('rm'),
      kind: room.kind,
      name: name,
      days: room.days,
      opens: room.opens,
      closes: room.closes,
      active: room.active,
    );
    final i = list.indexWhere((r) => r.id == saved.id);
    i < 0 ? list.add(saved) : list[i] = saved;
    return MAnswer.ok(saved.id);
  });

  @override
  Future<MAnswer<String>> saveStudy(String org, String? id, ScanStudy study) => _step('imaging_study_save', () {
    if (!_reads) return const MAnswer.no('not_your_part');
    final name = study.name.trim();
    if (name.length < 2 || name.length > 80) return const MAnswer.no('field_invalid:name');
    if (study.minutes < 5 || study.minutes > 120) return const MAnswer.no('field_invalid:minutes');
    if (study.pricePaise < 0 || study.pricePaise > 10000000) return const MAnswer.no('field_invalid:price');
    final list = studies.putIfAbsent(org, () => []);
    if (list.any((t) => t.id != id && t.name.toLowerCase() == name.toLowerCase())) {
      return const MAnswer.no('study_exists');
    }
    final saved = ScanStudy(
      id: id ?? _id('st'),
      kind: study.kind,
      name: name,
      also: study.also,
      minutes: study.minutes,
      pricePaise: study.pricePaise,
      prep: study.prep,
      reportHours: study.reportHours,
      active: study.active,
    );
    final i = list.indexWhere((t) => t.id == saved.id);
    i < 0 ? list.add(saved) : list[i] = saved;
    return MAnswer.ok(saved.id);
  });

  ScanRow _row(_Scan s) {
    final f = forms[s.id];
    return ScanRow(
      id: s.id,
      forName: s.forName,
      name: s.study.name,
      kind: s.study.kind,
      written: s.written,
      startsAt: s.startsAt,
      endsAt: s.endsAt,
      status: s.status,
      pregnant: s.pregnant == true,
      formF: s.pregnant == true && f != null
          ? (f.filedAt != null ? FormFState.filed : (f.signedAt != null ? FormFState.signed : FormFState.ready))
          : null,
      reported: s.findings != null,
    );
  }

  @override
  Future<MAnswer<ScanDay>> day(String org, DateTime day) => _step('org_imaging_day', () {
    if (!known.containsKey(org)) return const MAnswer.no('not_in_org');
    final d = DateTime.utc(day.year, day.month, day.day);
    final mine = scans.values.where((s) => s.org == org && !s.mine);
    return MAnswer.ok(
      ScanDay(
        role: _role,
        day: d,
        radiologists: [...?radiologists[org]],
        rooms: [
          for (final r in rooms[org] ?? const <ScanRoom>[])
            ScanDayRoom(
              id: r.id,
              kind: r.kind,
              name: r.name,
              open: r.active && r.days.contains(d.weekday),
              opens: r.opens,
              closes: r.closes,
              bookings: [
                for (final s
                    in mine.where((s) => s.room.id == r.id && istDay(s.startsAt) == d).toList()
                      ..sort((a, b) => a.startsAt.compareTo(b.startsAt)))
                  _row(s),
              ],
            ),
        ],
        toSign: mine.where((s) => s.status == ScanStatus.scanned).length,
        formFToFile: forms.values.where((f) => f.signedAt != null && f.filedAt == null).length,
      ),
    );
  });

  @override
  Future<MAnswer<ScanBooking>> booking(String id) => _step('imaging_booking', () {
    final s = scans[id];
    if (s == null) return const MAnswer.no('not_found');
    return MAnswer.ok(
      ScanBooking(
        row: _row(s),
        role: _role,
        prep: s.study.prep,
        pricePaise: s.study.pricePaise,
        room: s.room.name,
        doctor: s.doctor,
        arrivedAt: s.arrivedAt,
        scannedAt: s.scannedAt,
        reportedAt: s.reportedAt,
        signedAt: s.signedAt,
        signer: s.signer,
        signerRegistration: s.signerRegistration,
        noted: s.notedAt != null,
        findings: _reads ? s.findings : null,
        impression: _reads ? s.impression : null,
        viewerUrl: _reads ? s.viewerUrl : null,
        studyUid: _reads ? s.studyUid : null,
        maySign: _signs,
      ),
    );
  });

  @override
  Future<MAnswer<ScanStatus>> step(String id, String step) => _step('imaging_step', () {
    final s = scans[id];
    if (s == null) return const MAnswer.no('not_found');
    final now = clock.now();
    switch (step) {
      case 'arrived':
        if (s.status != ScanStatus.booked) return const MAnswer.no('too_late');
        s
          ..status = ScanStatus.arrived
          ..arrivedAt = now;
      case 'scanned':
        if (_role == TeamRole.counter) return const MAnswer.no('not_your_part');
        if (s.status != ScanStatus.arrived) return const MAnswer.no('not_arrived');
        s
          ..status = ScanStatus.scanned
          ..scannedAt = now;
      case 'missed':
        if (s.status != ScanStatus.booked || s.startsAt.isAfter(now)) return const MAnswer.no('too_early');
        s.status = ScanStatus.missed;
        if (forms[id]?.signedAt == null) forms.remove(id);
      default:
        return const MAnswer.no('field_invalid:step');
    }
    return MAnswer.ok(s.status);
  });

  FormF _form(_FormF f, _Scan s) => FormF(
    id: f.id,
    woman: f.woman,
    age: f.age,
    referrer: s.doctor,
    referrerRegistration: 'Gujarat Medical Council G-24518',
    indication: f.indication,
    weeks: f.weeks,
    scanOn: f.scanOn,
    declaredAt: f.declaredAt,
    result: f.result,
    signedAt: f.signedAt,
    signer: f.signer,
    signerRegistration: f.signerRegistration,
    filedAt: f.filedAt,
    filedRef: f.filedRef,
    maySign: _signs,
  );

  @override
  Future<MAnswer<FormF>> formF(String booking) => _step('imaging_form_f', () {
    final s = scans[booking], f = forms[booking];
    if (s == null) return const MAnswer.no('not_found');
    if (f == null) return const MAnswer.no('no_form_f');
    if (_role == TeamRole.counter && f.signedAt == null) return const MAnswer.no('not_your_part');
    return MAnswer.ok(_form(f, s));
  });

  @override
  Future<MAnswer<bool>> saveFormF(String booking, {required String indication, int? weeks, int? age, String? result}) =>
      _step('imaging_form_f_save', () {
        if (_role == TeamRole.counter) return const MAnswer.no('not_your_part');
        final f = forms[booking];
        if (f == null) return const MAnswer.no('no_form_f');
        if (f.signedAt != null) return const MAnswer.no('already_signed');
        if (weeks != null && (weeks < 4 || weeks > 42)) return const MAnswer.no('field_invalid:weeks');
        if (age != null && (age < 10 || age > 60)) return const MAnswer.no('field_invalid:age');
        final ind = indication.trim(), res = result?.trim();
        if (ind.length < 2 || ind.length > 300) return const MAnswer.no('field_invalid:indication');
        if (res != null && res.isNotEmpty && (res.length < 2 || res.length > 1000)) {
          return const MAnswer.no('field_invalid:result');
        }
        if (_sexWords.hasMatch(ind) || _sexWords.hasMatch(res ?? '')) return const MAnswer.no('sex_words');
        f
          ..indication = ind
          ..result = (res == null || res.isEmpty) ? null : res
          ..weeks = weeks
          ..age = age ?? f.age;
        return const MAnswer.ok(true);
      });

  @override
  Future<MAnswer<bool>> signFormF(String booking) => _step('imaging_form_f_sign', () {
    final s = scans[booking], f = forms[booking];
    if (!_signs) return const MAnswer.no('not_your_part');
    if (s == null) return const MAnswer.no('not_found');
    if (f == null) return const MAnswer.no('no_form_f');
    if (f.signedAt != null) return const MAnswer.no('already_signed');
    if (s.status != ScanStatus.scanned && s.status != ScanStatus.signed) return const MAnswer.no('not_scanned');
    if (f.weeks == null || f.age == null || f.result == null) return const MAnswer.no('form_f_incomplete');
    f
      ..signedAt = clock.now()
      ..signer = _signer.name
      ..signerRegistration = _signer.registration;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> filedFormF(String booking, String ref) => _step('imaging_form_f_filed', () {
    if (_role == TeamRole.technician) return const MAnswer.no('not_your_part');
    final f = forms[booking];
    if (f == null) return const MAnswer.no('no_form_f');
    if (f.signedAt == null) return const MAnswer.no('not_signed');
    final r = ref.trim();
    if (r.length < 2 || r.length > 60) return const MAnswer.no('field_invalid:ref');
    f
      ..filedAt = clock.now()
      ..filedRef = r;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> saveReport(String booking, String findings, String? impression, String? url, String? uid) =>
      _step('imaging_report_save', () {
        if (!_reads) return const MAnswer.no('not_your_part');
        final s = scans[booking];
        if (s == null) return const MAnswer.no('not_found');
        if (s.status != ScanStatus.scanned) {
          return MAnswer.no(s.status == ScanStatus.signed ? 'already_signed' : 'not_scanned');
        }
        final fi = findings.trim(), im = impression?.trim(), vu = url?.trim(), su = uid?.trim();
        if (fi.length < 2 || fi.length > 4000) return const MAnswer.no('field_invalid:findings');
        if (im != null && im.isNotEmpty && im.length < 2) return const MAnswer.no('field_invalid:impression');
        if (vu != null && vu.isNotEmpty && !RegExp(r'^https://\S+$').hasMatch(vu)) {
          return const MAnswer.no('field_invalid:viewer_url');
        }
        if (su != null && su.isNotEmpty && !RegExp(r'^[0-9]+(\.[0-9]+)*$').hasMatch(su)) {
          return const MAnswer.no('field_invalid:study_uid');
        }
        if (s.pregnant == true && (_sexWords.hasMatch(fi) || _sexWords.hasMatch(im ?? ''))) {
          return const MAnswer.no('sex_words');
        }
        s
          ..findings = fi
          ..impression = (im == null || im.isEmpty) ? null : im
          ..viewerUrl = (vu == null || vu.isEmpty) ? null : vu
          ..studyUid = (su == null || su.isEmpty) ? null : su
          ..reportedAt = clock.now();
        return const MAnswer.ok(true);
      });

  @override
  Future<MAnswer<bool>> sign(String booking) => _step('imaging_sign', () {
    if (!_signs) return const MAnswer.no('not_your_part');
    final s = scans[booking];
    if (s == null) return const MAnswer.no('not_found');
    if (s.status != ScanStatus.scanned) {
      return MAnswer.no(s.status == ScanStatus.signed ? 'already_signed' : 'not_scanned');
    }
    if (s.findings == null) return const MAnswer.no('report_missing');
    if (s.pregnant == true && forms[booking]?.signedAt == null) return const MAnswer.no('form_f_first');
    s
      ..status = ScanStatus.signed
      ..signedAt = clock.now()
      ..signer = _signer.name
      ..signerRegistration = _signer.registration;
    return const MAnswer.ok(true);
  });

  // ------------------------------------------------------------------------------------------------------ the patient
  ScanStudy? _match(String org, String written) {
    final w = written.trim().toLowerCase();
    for (final t in studies[org] ?? const <ScanStudy>[]) {
      if (!t.active) continue;
      if (t.name.toLowerCase() == w || t.also.any((a) => a.toLowerCase() == w)) return t;
    }
    return null;
  }

  @override
  Future<MAnswer<List<ScanCentre>>> centres(String prescription, {String? query}) => _step('imaging_centres', () {
    final p = prescriptions[prescription];
    if (p == null) return const MAnswer.no('not_found');
    final q = query?.trim().toLowerCase() ?? '';
    final out = <ScanCentre>[];
    for (final e in known.entries) {
      final c = e.value;
      if (q.isNotEmpty && !c.name.toLowerCase().contains(q) && !c.city.toLowerCase().contains(q)) continue;
      final found = [
        for (final w in p.written)
          if (_match(e.key, w) case final t?) (written: w, study: t),
      ];
      if (found.isEmpty) continue;
      out.add(ScanCentre(id: e.key, name: c.name, city: c.city, pcpndt: c.pcpndt, aerb: c.aerb, scans: found));
    }
    int total(ScanCentre c) => c.scans.fold(0, (a, s) => a + s.study.pricePaise);
    out.sort((a, b) {
      final n = b.scans.length.compareTo(a.scans.length);
      return n != 0 ? n : total(a).compareTo(total(b));
    });
    return MAnswer.ok(out);
  });

  List<ScanSlot> _free(ScanStudy t, DateTime day) {
    final org = studies.entries.firstWhere((e) => e.value.any((x) => x.id == t.id)).key;
    final d = DateTime.utc(day.year, day.month, day.day);
    final soon = clock.now().add(const Duration(minutes: 30));
    final out = <ScanSlot>[];
    for (final r in rooms[org] ?? const <ScanRoom>[]) {
      if (!r.active || r.kind != t.kind || !r.days.contains(d.weekday)) continue;
      final open = _mins(r.opens), close = _mins(r.closes);
      for (var m = open; m + t.minutes <= close; m += t.minutes) {
        final at = _at(d, m ~/ 60, m % 60), end = at.add(Duration(minutes: t.minutes));
        if (at.isBefore(soon)) continue;
        final clash = scans.values.any(
          (s) => s.room.id == r.id && s.status.live && s.startsAt.isBefore(end) && at.isBefore(s.endsAt),
        );
        if (!clash) out.add((roomId: r.id, room: r.name, startsAt: at));
      }
    }
    out.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return out;
  }

  @override
  Future<MAnswer<List<ScanSlot>>> slots(String study, DateTime day) => _step('imaging_slots', () {
    final t = studies.values.expand((l) => l).where((x) => x.id == study && x.active).firstOrNull;
    if (t == null) return const MAnswer.no('not_found');
    final today = istDay(clock.now()), d = DateTime.utc(day.year, day.month, day.day);
    if (d.isBefore(today) || d.difference(today).inDays > 14) return const MAnswer.no('field_invalid:day');
    return MAnswer.ok(_free(t, d));
  });

  @override
  Future<MAnswer<String>> book({
    required String prescription,
    required String written,
    required String study,
    required String room,
    required DateTime startsAt,
    bool? pregnant,
    bool declared = false,
  }) => _step('imaging_book', () {
    final p = prescriptions[prescription];
    if (p == null) return const MAnswer.no('not_found');
    final w = written.trim();
    if (w.isEmpty || !p.written.any((x) => x.trim().toLowerCase() == w.toLowerCase())) {
      return const MAnswer.no('not_on_prescription');
    }
    final t = studies.values.expand((l) => l).where((x) => x.id == study && x.active).firstOrNull;
    if (t == null) return const MAnswer.no('centre_unavailable');
    if (t.kind == ScanKind.ultrasound) {
      if (pregnant == null) return const MAnswer.no('pregnant_asked');
      if (pregnant && !declared) return const MAnswer.no('declaration_needed');
    }
    final org = studies.entries.firstWhere((e) => e.value.contains(t)).key;
    final rm = rooms[org]?.where((r) => r.id == room && r.kind == t.kind && r.active).firstOrNull;
    final d = istDay(startsAt);
    if (rm == null || !_free(t, d).any((f) => f.roomId == rm.id && f.startsAt.isAtSameMomentAs(startsAt))) {
      return const MAnswer.no('slot_taken');
    }
    if (scans.values.any(
      (s) => s.prescription == prescription && s.written.toLowerCase() == w.toLowerCase() && s.status.live,
    )) {
      return const MAnswer.no('already_booked');
    }
    final s = scans[_id('sc')] = _Scan(
      id: 'sc-m$_n',
      org: org,
      prescription: prescription,
      forName: p.forName,
      written: w,
      study: t,
      room: rm,
      startsAt: startsAt,
      pregnant: t.kind == ScanKind.ultrasound ? pregnant : null,
      mine: true,
      doctor: p.doctor,
    );
    if (s.pregnant == true) {
      forms[s.id] = _FormF(_id('ff'), s.id, p.forName, null, w, d, clock.now());
    }
    return MAnswer.ok(s.id);
  });

  @override
  Future<MAnswer<List<ScanMine>>> mine() => _step('my_imaging', () {
    final list = scans.values.where((s) => s.mine).toList()..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    return MAnswer.ok([
      for (final s in list)
        ScanMine(
          id: s.id,
          prescription: s.prescription,
          status: s.status,
          forName: s.forName,
          written: s.written,
          name: s.study.name,
          kind: s.study.kind,
          pricePaise: s.study.pricePaise,
          prep: s.study.prep,
          startsAt: s.startsAt,
          room: s.room.name,
          pregnant: s.pregnant,
          arrivedAt: s.arrivedAt,
          scannedAt: s.scannedAt,
          signedAt: s.signedAt,
          signer: s.signer,
          centre: known[s.org]?.name ?? '',
          city: known[s.org]?.city,
          doctor: s.doctor,
          released: s.released,
          releaseAt: s.status == ScanStatus.signed && s.notedAt == null
              ? s.signedAt?.add(const Duration(hours: 24))
              : null,
          findings: s.released ? s.findings : null,
          impression: s.released ? s.impression : null,
          viewerUrl: s.released ? s.viewerUrl : null,
          note: s.released ? s.note : null,
        ),
    ]);
  });

  @override
  Future<MAnswer<bool>> cancel(String booking) => _step('imaging_cancel', () {
    final s = scans[booking];
    if (s == null || !s.mine) return const MAnswer.no('not_found');
    if (s.status != ScanStatus.booked || !clock.now().isBefore(s.startsAt)) return const MAnswer.no('too_late');
    s.status = ScanStatus.cancelled;
    if (forms[booking]?.signedAt == null) forms.remove(booking);
    return const MAnswer.ok(true);
  });

  // ---------------------------------------------------------------------------------------------- the referring doctor
  @override
  Future<MAnswer<List<ScanReport>>> myReports() => _step('my_imaging_reports', () {
    final list = scans.values.where((s) => (s.doctorMine || s.mine) && s.status == ScanStatus.signed).toList()
      ..sort((a, b) => (b.signedAt ?? b.startsAt).compareTo(a.signedAt ?? a.startsAt));
    final now = clock.now();
    return MAnswer.ok([
      for (final s in list)
        ScanReport(
          id: s.id,
          forName: s.forName,
          name: s.study.name,
          kind: s.study.kind,
          written: s.written,
          centre: known[s.org]?.name ?? '',
          signedAt: s.signedAt,
          signer: s.signer,
          findings: s.findings,
          impression: s.impression,
          viewerUrl: s.viewerUrl,
          note: s.note,
          waitsForNote: s.notedAt == null && s.signedAt != null && now.difference(s.signedAt!).inHours < 24,
        ),
    ]);
  });

  @override
  Future<MAnswer<bool>> note(String booking, String note) => _step('imaging_note', () {
    final s = scans[booking];
    if (s == null || s.status != ScanStatus.signed) return const MAnswer.no('not_found');
    final n = note.trim();
    if (n.length < 2 || n.length > 1000) return const MAnswer.no('field_invalid:note');
    if (s.pregnant == true && _sexWords.hasMatch(n)) return const MAnswer.no('sex_words');
    s
      ..note = n
      ..notedAt = clock.now();
    return const MAnswer.ok(true);
  });

  /// India's time of [t], for the screens' tests.
  static DateTime india(DateTime t) => ist(t);
}
