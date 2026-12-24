import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;

/// Imaging (deep 14: I1, I2, I3; deep 06: a scan booked from the doctor's prescription), as `20261224180000_imaging`
/// keeps it. A centre's own rooms and studies in its own words; a scan matches only those words; a patient books a free
/// slot in a room of its kind; an ultrasound in pregnancy needs her declaration and fills Form F ahead; the radiologist
/// (a verified doctor in the team) signs Form F, then the report. **The baby's sex is never recorded**: no field, and
/// words that would tell it are refused. Images stay at the centre; the report carries its viewer link. The patient
/// sees the report with the referring doctor's note, or 24 hours after signing.

enum ScanKind {
  ultrasound('Ultrasound'),
  xray('X-ray'),
  ct('CT'),
  mri('MRI');

  const ScanKind(this.label);
  final String label;

  static ScanKind from(Object? s) => switch (s) {
    'xray' => xray,
    'ct' => ct,
    'mri' => mri,
    _ => ultrasound,
  };
}

enum ScanStatus {
  booked,
  arrived,
  scanned,
  signed,
  missed,
  cancelled;

  static ScanStatus from(Object? s) => switch (s) {
    'arrived' => arrived,
    'scanned' => scanned,
    'signed' => signed,
    'missed' => missed,
    'cancelled' => cancelled,
    _ => booked,
  };

  bool get live => this == booked || this == arrived || this == scanned;
}

/// Where a booking's Form F stands (I2).
enum FormFState {
  ready,
  signed,
  filed;

  static FormFState? from(Object? s) => switch (s) {
    'ready' => ready,
    'signed' => signed,
    'filed' => filed,
    _ => null,
  };
}

class ScanRoom {
  const ScanRoom({
    required this.id,
    required this.kind,
    required this.name,
    required this.days,
    required this.opens,
    required this.closes,
    this.active = true,
  });
  final String id;
  final ScanKind kind;
  final String name;

  /// ISO weekdays, 1 Monday … 7 Sunday.
  final List<int> days;
  final String opens;
  final String closes;
  final bool active;

  factory ScanRoom.from(Map<String, dynamic> j) => ScanRoom(
    id: '${j['id']}',
    kind: ScanKind.from(j['kind']),
    name: '${j['name'] ?? ''}',
    days: [for (final d in (j['days'] as List? ?? const [])) _int(d) ?? 0],
    opens: '${j['opens'] ?? ''}',
    closes: '${j['closes'] ?? ''}',
    active: j['active'] != false,
  );

  Map<String, Object?> json() => {'kind': kind.name, 'name': name, 'days': days, 'opens': opens, 'closes': closes};
}

class ScanStudy {
  const ScanStudy({
    required this.id,
    required this.kind,
    required this.name,
    this.also = const [],
    required this.minutes,
    required this.pricePaise,
    this.prep,
    this.reportHours = 24,
    this.active = true,
  });
  final String id;
  final ScanKind kind;
  final String name;
  final List<String> also;
  final int minutes;
  final int pricePaise;
  final String? prep;
  final int reportHours;
  final bool active;

  factory ScanStudy.from(Map<String, dynamic> j) => ScanStudy(
    id: '${j['id']}',
    kind: ScanKind.from(j['kind']),
    name: '${j['name'] ?? ''}',
    also: [for (final a in (j['also'] as List? ?? const [])) '$a'],
    minutes: _int(j['minutes']) ?? 0,
    pricePaise: _int(j['price_paise']) ?? 0,
    prep: _s(j['prep']),
    reportHours: _int(j['report_hours']) ?? 24,
    active: j['active'] != false,
  );

  Map<String, Object?> json() => {
    'kind': kind.name,
    'name': name,
    'also': also,
    'minutes': minutes,
    'price_paise': pricePaise,
    'prep': prep,
    'report_hours': reportHours,
  };
}

/// I1 setup: the centre's rooms and studies, and who may report.
class ScanSetup {
  const ScanSetup({required this.role, this.rooms = const [], this.studies = const [], this.radiologists = const []});
  final TeamRole? role;
  final List<ScanRoom> rooms;
  final List<ScanStudy> studies;
  final List<String> radiologists;

  factory ScanSetup.from(Map<String, dynamic> j) => ScanSetup(
    role: TeamRole.from(j['role']),
    rooms: [for (final x in (j['rooms'] as List? ?? const [])) ScanRoom.from((x as Map).cast())],
    studies: [for (final x in (j['studies'] as List? ?? const [])) ScanStudy.from((x as Map).cast())],
    radiologists: [for (final x in (j['radiologists'] as List? ?? const [])) '$x'],
  );

  bool get mayEdit => role == TeamRole.owner || role == TeamRole.radiologist;
}

/// One booking as the day shows it (never the findings).
class ScanRow {
  const ScanRow({
    required this.id,
    required this.forName,
    required this.name,
    required this.kind,
    required this.written,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    this.pregnant = false,
    this.formF,
    this.reported = false,
  });
  final String id;
  final String forName;
  final String name;
  final ScanKind kind;
  final String written;
  final DateTime startsAt;
  final DateTime endsAt;
  final ScanStatus status;
  final bool pregnant;
  final FormFState? formF;
  final bool reported;

  factory ScanRow.from(Map<String, dynamic> j) => ScanRow(
    id: '${j['id']}',
    forName: '${j['for'] ?? ''}',
    name: '${j['name'] ?? ''}',
    kind: ScanKind.from(j['kind']),
    written: '${j['written'] ?? ''}',
    startsAt: _at(j['starts_at']) ?? DateTime.now(),
    endsAt: _at(j['ends_at']) ?? DateTime.now(),
    status: ScanStatus.from(j['status']),
    pregnant: j['pregnant'] == true,
    formF: FormFState.from(j['form_f']),
    reported: j['reported'] == true,
  );
}

class ScanDayRoom {
  const ScanDayRoom({
    required this.id,
    required this.kind,
    required this.name,
    required this.open,
    required this.opens,
    required this.closes,
    this.bookings = const [],
  });
  final String id;
  final ScanKind kind;
  final String name;
  final bool open;
  final String opens;
  final String closes;
  final List<ScanRow> bookings;

  factory ScanDayRoom.from(Map<String, dynamic> j) => ScanDayRoom(
    id: '${j['id']}',
    kind: ScanKind.from(j['kind']),
    name: '${j['name'] ?? ''}',
    open: j['open'] == true,
    opens: '${j['opens'] ?? ''}',
    closes: '${j['closes'] ?? ''}',
    bookings: [for (final x in (j['bookings'] as List? ?? const [])) ScanRow.from((x as Map).cast())],
  );
}

/// I1: one day, room by room.
class ScanDay {
  const ScanDay({
    required this.role,
    required this.day,
    this.rooms = const [],
    this.radiologists = const [],
    this.toSign = 0,
    this.formFToFile = 0,
  });
  final TeamRole? role;
  final DateTime day;
  final List<ScanDayRoom> rooms;
  final List<String> radiologists;
  final int toSign;
  final int formFToFile;

  factory ScanDay.from(Map<String, dynamic> j) => ScanDay(
    role: TeamRole.from(j['role']),
    day: _day(j['day']) ?? DateTime.now(),
    rooms: [for (final x in (j['rooms'] as List? ?? const [])) ScanDayRoom.from((x as Map).cast())],
    radiologists: [for (final x in (j['radiologists'] as List? ?? const [])) '$x'],
    toSign: _int(j['to_sign']) ?? 0,
    formFToFile: _int(j['form_f_to_file']) ?? 0,
  );

  List<ScanRow> get all => [for (final r in rooms) ...r.bookings]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
}

/// One booking for the centre (I1 → the booking, I3).
class ScanBooking {
  const ScanBooking({
    required this.row,
    required this.role,
    this.prep,
    this.pricePaise = 0,
    this.room,
    this.doctor,
    this.arrivedAt,
    this.scannedAt,
    this.reportedAt,
    this.signedAt,
    this.signer,
    this.signerRegistration,
    this.noted = false,
    this.findings,
    this.impression,
    this.viewerUrl,
    this.studyUid,
    this.maySign = false,
  });
  final ScanRow row;
  final TeamRole? role;
  final String? prep;
  final int pricePaise;
  final String? room;
  final String? doctor;
  final DateTime? arrivedAt;
  final DateTime? scannedAt;
  final DateTime? reportedAt;
  final DateTime? signedAt;
  final String? signer;
  final String? signerRegistration;
  final bool noted;
  final String? findings;
  final String? impression;
  final String? viewerUrl;
  final String? studyUid;

  /// Whether the person reading can sign: a radiologist (or owner) who is a verified doctor.
  final bool maySign;

  factory ScanBooking.from(Map<String, dynamic> j) => ScanBooking(
    row: ScanRow.from(j),
    role: TeamRole.from(j['role']),
    prep: _s(j['prep']),
    pricePaise: _int(j['price_paise']) ?? 0,
    room: _s(j['room']),
    doctor: _s(j['doctor']),
    arrivedAt: _at(j['arrived_at']),
    scannedAt: _at(j['scanned_at']),
    reportedAt: _at(j['reported_at']),
    signedAt: _at(j['signed_at']),
    signer: _s(j['signer']),
    signerRegistration: _s(j['signer_registration']),
    noted: j['noted'] == true,
    findings: _s(j['findings']),
    impression: _s(j['impression']),
    viewerUrl: _s(j['viewer_url']),
    studyUid: _s(j['study_uid']),
    maySign: j['may_sign'] == true,
  );

  String get id => row.id;
  ScanStatus get status => row.status;
}

/// I2: Form F as filled in ahead and as the centre completes it. There is no field for the baby's sex.
class FormF {
  const FormF({
    required this.id,
    required this.woman,
    this.age,
    required this.referrer,
    this.referrerRegistration,
    required this.indication,
    this.weeks,
    required this.scanOn,
    required this.declaredAt,
    this.result,
    this.signedAt,
    this.signer,
    this.signerRegistration,
    this.filedAt,
    this.filedRef,
    this.maySign = false,
  });
  final String id;
  final String woman;
  final int? age;
  final String referrer;
  final String? referrerRegistration;
  final String indication;
  final int? weeks;
  final DateTime scanOn;
  final DateTime declaredAt;
  final String? result;
  final DateTime? signedAt;
  final String? signer;
  final String? signerRegistration;
  final DateTime? filedAt;
  final String? filedRef;
  final bool maySign;

  factory FormF.from(Map<String, dynamic> j) => FormF(
    id: '${j['id']}',
    woman: '${j['woman'] ?? ''}',
    age: _int(j['age']),
    referrer: '${j['referrer'] ?? ''}',
    referrerRegistration: _s(j['referrer_registration']),
    indication: '${j['indication'] ?? ''}',
    weeks: _int(j['weeks']),
    scanOn: _day(j['scan_on']) ?? DateTime.now(),
    declaredAt: _at(j['declared_at']) ?? DateTime.now(),
    result: _s(j['result']),
    signedAt: _at(j['signed_at']),
    signer: _s(j['signer']),
    signerRegistration: _s(j['signer_registration']),
    filedAt: _at(j['filed_at']),
    filedRef: _s(j['filed_ref']),
    maySign: j['may_sign'] == true,
  );

  bool get complete => weeks != null && age != null && result != null;
}

/// A centre for a prescription's scans (the patient's side).
class ScanCentre {
  const ScanCentre({required this.id, required this.name, this.city, this.pcpndt, this.aerb, this.scans = const []});
  final String id;
  final String name;
  final String? city;
  final String? pcpndt;
  final String? aerb;
  final List<({String written, ScanStudy study})> scans;

  factory ScanCentre.from(Map<String, dynamic> j) => ScanCentre(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    city: _s(j['city']),
    pcpndt: _s(j['pcpndt']),
    aerb: _s(j['aerb']),
    scans: [
      for (final x in (j['scans'] as List? ?? const []))
        (written: '${(x as Map)['written'] ?? ''}', study: ScanStudy.from(x.cast())),
    ],
  );
}

typedef ScanSlot = ({String roomId, String room, DateTime startsAt});

/// The patient's own scan.
class ScanMine {
  const ScanMine({
    required this.id,
    required this.prescription,
    required this.status,
    required this.forName,
    required this.written,
    required this.name,
    required this.kind,
    required this.pricePaise,
    this.prep,
    required this.startsAt,
    this.room,
    this.pregnant,
    this.arrivedAt,
    this.scannedAt,
    this.signedAt,
    this.signer,
    required this.centre,
    this.city,
    this.doctor,
    this.released = false,
    this.releaseAt,
    this.findings,
    this.impression,
    this.viewerUrl,
    this.note,
  });
  final String id;
  final String? prescription;
  final ScanStatus status;
  final String forName;
  final String written;
  final String name;
  final ScanKind kind;
  final int pricePaise;
  final String? prep;
  final DateTime startsAt;
  final String? room;
  final bool? pregnant;
  final DateTime? arrivedAt;
  final DateTime? scannedAt;
  final DateTime? signedAt;
  final String? signer;
  final String centre;
  final String? city;
  final String? doctor;
  final bool released;
  final DateTime? releaseAt;
  final String? findings;
  final String? impression;
  final String? viewerUrl;
  final String? note;

  factory ScanMine.from(Map<String, dynamic> j) {
    final c = (j['centre'] as Map? ?? const {}).cast<String, dynamic>();
    return ScanMine(
      id: '${j['id']}',
      prescription: _s(j['prescription_id']),
      status: ScanStatus.from(j['status']),
      forName: '${j['for'] ?? ''}',
      written: '${j['written'] ?? ''}',
      name: '${j['name'] ?? ''}',
      kind: ScanKind.from(j['kind']),
      pricePaise: _int(j['price_paise']) ?? 0,
      prep: _s(j['prep']),
      startsAt: _at(j['starts_at']) ?? DateTime.now(),
      room: _s(j['room']),
      pregnant: j['pregnant'] is bool ? j['pregnant'] as bool : null,
      arrivedAt: _at(j['arrived_at']),
      scannedAt: _at(j['scanned_at']),
      signedAt: _at(j['signed_at']),
      signer: _s(j['signer']),
      centre: '${c['name'] ?? ''}',
      city: _s(c['city']),
      doctor: _s(j['doctor']),
      released: j['released'] == true,
      releaseAt: _at(j['release_at']),
      findings: _s(j['findings']),
      impression: _s(j['impression']),
      viewerUrl: _s(j['viewer_url']),
      note: _s(j['note']),
    );
  }
}

/// A signed scan report for the doctor who asked for it.
class ScanReport {
  const ScanReport({
    required this.id,
    required this.forName,
    required this.name,
    required this.kind,
    required this.written,
    required this.centre,
    this.signedAt,
    this.signer,
    this.findings,
    this.impression,
    this.viewerUrl,
    this.note,
    this.waitsForNote = false,
  });
  final String id;
  final String forName;
  final String name;
  final ScanKind kind;
  final String written;
  final String centre;
  final DateTime? signedAt;
  final String? signer;
  final String? findings;
  final String? impression;
  final String? viewerUrl;
  final String? note;
  final bool waitsForNote;

  factory ScanReport.from(Map<String, dynamic> j) => ScanReport(
    id: '${j['id']}',
    forName: '${j['for'] ?? ''}',
    name: '${j['name'] ?? ''}',
    kind: ScanKind.from(j['kind']),
    written: '${j['written'] ?? ''}',
    centre: '${j['centre'] ?? ''}',
    signedAt: _at(j['signed_at']),
    signer: _s(j['signer']),
    findings: _s(j['findings']),
    impression: _s(j['impression']),
    viewerUrl: _s(j['viewer_url']),
    note: _s(j['note']),
    waitsForNote: j['waits_for_note'] == true,
  );
}

/// Words that would tell a baby's sex (IM-05): the server's own pattern, so the phone says so before sending.
final _sexWords = RegExp(r'\b(male|female|boy|girl|son|daughter|sex|gender|xx|xy|ladka|ladki)\b', caseSensitive: false);
bool tellsSex(String s) => _sexWords.hasMatch(s);

// ------------------------------------------------------------------------------------------------------------ service

abstract class ImagingService {
  // the centre
  Future<MAnswer<ScanSetup>> setup(String org);
  Future<MAnswer<String>> saveRoom(String org, String? id, ScanRoom room);
  Future<MAnswer<String>> saveStudy(String org, String? id, ScanStudy study);
  Future<MAnswer<ScanDay>> day(String org, DateTime day);
  Future<MAnswer<ScanBooking>> booking(String id);
  Future<MAnswer<ScanStatus>> step(String id, String step);
  Future<MAnswer<FormF>> formF(String booking);
  Future<MAnswer<bool>> saveFormF(String booking, {required String indication, int? weeks, int? age, String? result});
  Future<MAnswer<bool>> signFormF(String booking);
  Future<MAnswer<bool>> filedFormF(String booking, String ref);
  Future<MAnswer<bool>> saveReport(String booking, String findings, String? impression, String? url, String? uid);
  Future<MAnswer<bool>> sign(String booking);

  // the patient
  Future<MAnswer<List<ScanCentre>>> centres(String prescription, {String? query});
  Future<MAnswer<List<ScanSlot>>> slots(String study, DateTime day);
  Future<MAnswer<String>> book({
    required String prescription,
    required String written,
    required String study,
    required String room,
    required DateTime startsAt,
    bool? pregnant,
    bool declared = false,
  });
  Future<MAnswer<List<ScanMine>>> mine();
  Future<MAnswer<bool>> cancel(String booking);

  // the referring doctor
  Future<MAnswer<List<ScanReport>>> myReports();
  Future<MAnswer<bool>> note(String booking, String note);
}

class SupabaseImagingService implements ImagingService {
  SupabaseImagingService(this.client);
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

  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) f) => [
    for (final x in (raw as List? ?? const [])) f((x as Map).cast()),
  ];

  static Map<String, dynamic> _map(Object? raw) => (raw as Map? ?? const {}).cast();

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<MAnswer<ScanSetup>> setup(String org) =>
      _call('imaging_setup', {'p_org': org}, (r) => ScanSetup.from(_map(r)));

  @override
  Future<MAnswer<String>> saveRoom(String org, String? id, ScanRoom room) =>
      _call('imaging_room_save', {'p_org': org, 'p_id': id, 'p_room': room.json()}, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<String>> saveStudy(String org, String? id, ScanStudy study) =>
      _call('imaging_study_save', {'p_org': org, 'p_id': id, 'p_study': study.json()}, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<ScanDay>> day(String org, DateTime day) =>
      _call('org_imaging_day', {'p_org': org, 'p_day': _date(day)}, (r) => ScanDay.from(_map(r)));

  @override
  Future<MAnswer<ScanBooking>> booking(String id) =>
      _call('imaging_booking', {'p_booking': id}, (r) => ScanBooking.from(_map(r)));

  @override
  Future<MAnswer<ScanStatus>> step(String id, String step) =>
      _call('imaging_step', {'p_booking': id, 'p_step': step}, (r) => ScanStatus.from(_map(r)['status']));

  @override
  Future<MAnswer<FormF>> formF(String booking) =>
      _call('imaging_form_f', {'p_booking': booking}, (r) => FormF.from(_map(r)));

  @override
  Future<MAnswer<bool>> saveFormF(String booking, {required String indication, int? weeks, int? age, String? result}) =>
      _call('imaging_form_f_save', {
        'p_booking': booking,
        'p_form': {'indication': indication, 'weeks': weeks, 'age': age, 'result': result},
      }, (_) => true);

  @override
  Future<MAnswer<bool>> signFormF(String booking) => _call('imaging_form_f_sign', {'p_booking': booking}, (_) => true);

  @override
  Future<MAnswer<bool>> filedFormF(String booking, String ref) =>
      _call('imaging_form_f_filed', {'p_booking': booking, 'p_ref': ref}, (_) => true);

  @override
  Future<MAnswer<bool>> saveReport(String booking, String findings, String? impression, String? url, String? uid) =>
      _call('imaging_report_save', {
        'p_booking': booking,
        'p_findings': findings,
        'p_impression': impression,
        'p_viewer_url': url,
        'p_study_uid': uid,
      }, (_) => true);

  @override
  Future<MAnswer<bool>> sign(String booking) => _call('imaging_sign', {'p_booking': booking}, (_) => true);

  @override
  Future<MAnswer<List<ScanCentre>>> centres(String prescription, {String? query}) =>
      _call('imaging_centres', {'p_prescription': prescription, 'p_query': query}, (r) => _list(r, ScanCentre.from));

  @override
  Future<MAnswer<List<ScanSlot>>> slots(String study, DateTime day) => _call(
    'imaging_slots',
    {'p_study': study, 'p_day': _date(day)},
    (r) => [
      for (final x in _list(r, (m) => m))
        (roomId: '${x['room_id']}', room: '${x['room'] ?? ''}', startsAt: _at(x['starts_at']) ?? DateTime.now()),
    ],
  );

  @override
  Future<MAnswer<String>> book({
    required String prescription,
    required String written,
    required String study,
    required String room,
    required DateTime startsAt,
    bool? pregnant,
    bool declared = false,
  }) => _call('imaging_book', {
    'p_prescription': prescription,
    'p_written': written,
    'p_study': study,
    'p_room': room,
    'p_starts_at': startsAt.toUtc().toIso8601String(),
    'p_pregnant': pregnant,
    'p_declared': declared,
  }, (r) => '${_map(r)['id']}');

  @override
  Future<MAnswer<List<ScanMine>>> mine() => _call('my_imaging', null, (r) => _list(r, ScanMine.from));

  @override
  Future<MAnswer<bool>> cancel(String booking) => _call('imaging_cancel', {'p_booking': booking}, (_) => true);

  @override
  Future<MAnswer<List<ScanReport>>> myReports() => _call('my_imaging_reports', null, (r) => _list(r, ScanReport.from));

  @override
  Future<MAnswer<bool>> note(String booking, String note) =>
      _call('imaging_note', {'p_booking': booking, 'p_note': note}, (_) => true);
}

final imagingServiceProvider = Provider<ImagingService>((ref) => SupabaseImagingService(ref.watch(supabaseProvider)));

// ------------------------------------------------------------------------------------------------------------ readers

String? _s(Object? v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

DateTime? _at(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

DateTime? _day(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}
