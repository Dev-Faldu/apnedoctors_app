// The stand-in Pro desk: the atlas shows each Pro screen with it, the screen tests and the journeys drive it. It keeps
// the server's own rules and refusals (migration 20261209090000_pro_in_depth and the ones before it), so a screen that
// works here works on the live desk. Sample people only: Dr Asha Rao and her patients; every medicine as she wrote it.
import 'dart:typed_data';

import 'package:clock/clock.dart';

import '../../features/book/book.dart';
import '../../features/launch/launch_state.dart' show ProStatus;
import '../../features/pad/rx.dart';
import '../../features/pro/doctor.dart';
import '../../features/pro/practice.dart';
import '../../features/pro/pro.dart';
import '../../features/pro/pro_desk.dart';

/// Where the sample doctor is (the atlas opens each Pro screen at its own stage).
enum ProStage { fresh, draft, review, fix, no, approved, verified }

/// A picker that hands over a small sample file (the atlas and tests never open the camera or the files app).
class SamplePicker implements DocPicker {
  const SamplePicker({this.cancel = false});
  final bool cancel;

  static final _bytes = Uint8List.fromList(List.filled(2048, 7));

  @override
  Future<PickedDoc?> chooseFile() async => cancel ? null : PickedDoc(name: 'scan.pdf', bytes: _bytes);

  @override
  Future<PickedDoc?> takePhoto({bool front = false}) async =>
      cancel ? null : PickedDoc(name: front ? 'selfie.jpg' : 'photo.jpg', bytes: _bytes);
}

class SampleProDesk implements ProDesk {
  SampleProDesk([ProStage stage = ProStage.verified]) {
    _set(stage);
  }

  /// Every call fails as if the phone were offline.
  bool off = false;

  /// Calls made, in order (`save`, `upload:degree`, `submit`, `setup`, `advance:in_room`, `ask_back` …).
  final calls = <String>[];

  ProApplication? _app;
  MyDoctor? _doc;

  /// The application as the server holds it now (for tests).
  ProApplication? get app => _app;
  int _decisions = 12;
  DateTime? _pausedUntil;
  final _status = <String, VisitStatus>{};
  final _askedBack = <String, DateTime>{};
  @override
  late final SamplePadService pad = SamplePadService(this);

  void _set(ProStage s) {
    const details = {
      'profession': 'doctor',
      'full_name': 'Asha Rao',
      'council': 'Gujarat Medical Council',
      'registration_number': 'G-12345',
      'registration_year': '2012',
      'qualifications': 'MBBS, MD (Medicine)',
      'speciality': 'General medicine',
    };
    final all = ProDoc.forKind(ProKind.doctor).toSet();
    _app = switch (s) {
      ProStage.fresh => null,
      ProStage.draft => const ProApplication(id: 'app-1', kind: ProKind.doctor, details: {'profession': 'doctor'}),
      ProStage.review => ProApplication(
        id: 'app-1',
        kind: ProKind.doctor,
        status: ProStatus.checking,
        details: details,
        documents: all,
      ),
      ProStage.fix => ProApplication(
        id: 'app-1',
        kind: ProKind.doctor,
        status: ProStatus.needsChanges,
        details: details,
        documents: all,
        fixFields: const ['degree', 'registration_year'],
        reason:
            'Your degree photo is cut off at the bottom, and the year on your certificate is 2011. Take the degree '
            'again with all four corners in view, and check the year.',
      ),
      ProStage.no => ProApplication(
        id: 'app-1',
        kind: ProKind.doctor,
        status: ProStatus.rejected,
        details: details,
        documents: all,
        reason: 'We couldn’t find this registration in the Gujarat Medical Council’s register.',
      ),
      ProStage.approved || ProStage.verified => ProApplication(
        id: 'app-1',
        kind: ProKind.doctor,
        status: ProStatus.approved,
        details: details,
        documents: all,
      ),
    };
    _doc = s == ProStage.approved || s == ProStage.verified
        ? MyDoctor(
            fullName: 'Asha Rao',
            id: 'doc-asha',
            council: 'Gujarat Medical Council',
            registrationNumber: 'G-12345',
            registrationYear: '2012',
            speciality: 'General medicine',
            qualifications: 'MBBS, MD (Medicine)',
            setup: s == ProStage.verified
                ? ProSetup(practises: const ['opd', 'video'], briefAt: '08:30', setUpAt: DateTime.utc(2026, 12, 20))
                : null,
          )
        : null;
  }

  Future<T> _go<T>(String call, T Function() then) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (off) throw StateError('offline');
    calls.add(call);
    return then();
  }

  // ---- getting in ----

  @override
  Future<ProApplication?> application() => _go('application', () => _app);

  @override
  Future<ProSave> saveApplication(Map<String, String?> details) async {
    try {
      return await _go('save', () {
        final app = _app;
        if (app != null && !app.open) return const ProSaveRefused('application_locked');
        for (final e in details.entries) {
          if (app != null && app.status == ProStatus.needsChanges && !app.fixFields.contains(e.key)) {
            if ((app.details[e.key] ?? '') != (e.value ?? '').trim()) {
              return ProSaveRefused('field_locked', field: e.key);
            }
          }
          final f = proFields[ProKind.doctor]!.where((f) => f.key == e.key).firstOrNull;
          final v = (e.value ?? '').trim();
          if (f != null && v.isNotEmpty && !f.regex.hasMatch(v)) return ProSaveRefused('field_invalid', field: e.key);
        }
        final next = {
          ...?app?.details,
          for (final e in details.entries)
            if ((e.value ?? '').trim().isNotEmpty) e.key: e.value!.trim(),
        };
        _app = (app ?? const ProApplication(id: 'app-1', kind: ProKind.doctor)).copyWith(details: next);
        return const ProSaved('app-1');
      });
    } catch (_) {
      return const ProSaveRefused('failed');
    }
  }

  @override
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file) async {
    if (file.problem case final p?) return p;
    try {
      return await _go('upload:${doc.server}', () {
        final app = _app;
        if (app == null) return ProCopy.uploadFailed;
        if (!app.open || (app.status == ProStatus.needsChanges && !app.fixFields.contains(doc.server))) {
          return ProCopy.locked;
        }
        _app = app.copyWith(
          documents: {...app.documents, doc},
          fresh: app.status == ProStatus.needsChanges ? {...app.fresh, doc} : app.fresh,
        );
        return null;
      });
    } catch (_) {
      return ProCopy.uploadFailed;
    }
  }

  @override
  Future<ProSubmit> submit(String applicationId) async {
    try {
      return await _go('submit', () {
        final app = _app;
        if (app == null) return const ProSubmitRefused('not_found');
        if (!app.open) return const ProSubmitRefused('application_locked');
        for (final f in proFields[ProKind.doctor]!) {
          if (f.required && (app.details[f.key] ?? '').trim().isEmpty) {
            return ProSubmitRefused('field_missing', what: f.key);
          }
        }
        for (final d in ProDoc.forKind(ProKind.doctor)) {
          if (!app.documents.contains(d)) return ProSubmitRefused('document_missing', what: d.server);
        }
        _app = app.copyWith(status: ProStatus.submitted);
        return const ProSubmitted();
      });
    } catch (_) {
      return const ProSubmitRefused('failed');
    }
  }

  @override
  Future<ReviewTime> reviewTime() async {
    try {
      return await _go(
        'review_time',
        () => ReviewTime(decisions: _decisions, medianHours: _decisions >= 5 ? 26 : null),
      );
    } catch (_) {
      return const ReviewTime();
    }
  }

  /// For tests: how many decisions the review time is made from.
  set decisions(int n) => _decisions = n;

  /// For tests and the atlas: a person decided.
  void decide(ProStatus status, {String? reason, List<String> fix = const []}) {
    final app = _app;
    if (app == null) return;
    _app = ProApplication(
      id: app.id,
      kind: app.kind,
      status: status,
      details: app.details,
      documents: app.documents,
      reason: reason,
      fixFields: fix,
    );
    if (status == ProStatus.approved) {
      _doc = MyDoctor(
        fullName: app.details['full_name'] ?? 'Asha Rao',
        id: 'doc-1',
        council: app.details['council'],
        registrationNumber: app.details['registration_number'],
        registrationYear: app.details['registration_year'],
        speciality: app.details['speciality'],
        profession: app.details['profession'] ?? 'doctor',
        qualifications: app.details['qualifications'],
      );
    }
  }

  @override
  Future<MyDoctor?> me() async {
    try {
      return await _go('me', () => _doc);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> saveSetup({required List<String> practises, Set<String> toolsOff = const {}, String? briefAt}) async {
    try {
      return await _go('setup', () {
        final d = _doc;
        if (d == null) return 'not_a_verified_doctor';
        if (practises.isEmpty) return 'practise_needed';
        if (briefAt != null && (briefAt.compareTo('05:00') < 0 || briefAt.compareTo('12:00') > 0)) return 'brief_time';
        _doc = MyDoctor(
          fullName: d.fullName,
          online: d.online,
          id: d.id,
          council: d.council,
          registrationNumber: d.registrationNumber,
          registrationYear: d.registrationYear,
          speciality: d.speciality,
          profession: d.profession,
          qualifications: d.qualifications,
          setup: ProSetup(
            practises: practises.toSet().toList(),
            toolsOff: toolsOff,
            briefAt: briefAt,
            setUpAt: clock.now(),
          ),
        );
        return null;
      });
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<bool> here(bool online) async {
    try {
      return await _go('here:$online', () => _doc != null);
    } catch (_) {
      return false;
    }
  }

  // ---- the day ----

  static DateTime _at(int hour, int minute) {
    final d = istDay(clock.now());
    return DateTime.utc(d.year, d.month, d.day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));
  }

  List<DayVisit> _visits() {
    DayVisit v(
      String id,
      int token,
      String name,
      int age,
      String reason,
      VisitStatus s, {
      bool follow = false,
      bool shared = false,
      String? plan,
    }) => DayVisit(
      id: id,
      token: token,
      startsAt: _at(9 + (token - 1) ~/ 4, ((token - 1) % 4) * 15),
      endsAt: _at(9 + token ~/ 4, (token % 4) * 15),
      visitorName: name,
      visitorAge: age,
      reason: reason,
      status: _status[id] ?? s,
      followUp: follow,
      shared: shared,
      plan: plan,
    );
    return [
      v('v1', 1, 'Meera Iyer', 34, 'A cough for a week', VisitStatus.done, plan: 'signed'),
      v('v2', 2, 'Kamla Sharma', 61, 'Still dizzy in the mornings', VisitStatus.inRoom, follow: true, shared: true),
      v('v3', 3, 'Ravi Patel', 47, 'Back for my review', VisitStatus.checkedIn, follow: true),
      v('v4', 4, 'Ananya Desai', 22, 'Headaches when I study late', VisitStatus.booked),
      v('v5', 5, 'Savitaben Shah', 78, 'My knees hurt on the stairs', VisitStatus.booked),
    ];
  }

  @override
  Future<MyDay> day(DateTime day) => _go(
    'day',
    () => MyDay(
      placeName: 'Rao Clinic',
      city: 'Ahmedabad',
      deskCode: 'RAOC7K',
      pausedUntil: _pausedUntil != null && _pausedUntil!.isAfter(clock.now()) ? _pausedUntil : null,
      visitMinutes: 15,
      visits: _doc == null ? const [] : _visits(),
    ),
  );

  @override
  Future<String?> advance(String visitId, VisitStatus to) async {
    try {
      return await _go('advance:${to.wire}', () {
        final now = _visits().where((v) => v.id == visitId).firstOrNull;
        if (now == null) return 'visit_not_open';
        _status[visitId] = to;
        return null;
      });
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<String?> pause(DateTime? until) async {
    try {
      return await _go('pause', () {
        _pausedUntil = until;
        return null;
      });
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<MorningBrief?> brief({DateTime? day}) async {
    try {
      return await _go('brief', () {
        final today = istDay(clock.now());
        return MorningBrief(
          day: today,
          patients: [
            for (final v in _visits())
              BriefPatient(
                visitId: v.id,
                token: v.token,
                startsAt: v.startsAt,
                status: v.status,
                name: v.visitorName,
                age: v.visitorAge,
                reason: v.reason,
                followUp: v.followUp,
                lastDay: v.followUp ? today.subtract(Duration(days: v.id == 'v2' ? 6 : 21)) : null,
                worse: v.id == 'v2',
                unopened: v.id == 'v3',
                doses: v.id == 'v2' ? const DosesKept(due: 28, taken: 19, skipped: 3) : null,
              ),
          ],
          worse: [
            BriefWorse(
              visitId: 'p-kamla',
              name: 'Kamla Sharma',
              day: today.subtract(const Duration(days: 6)),
              answeredAt: clock.now().subtract(const Duration(days: 5)),
              askedBackAt: _askedBack['p-kamla'],
            ),
          ],
        );
      });
    } catch (_) {
      return null;
    }
  }

  Practice _practice = const Practice(
    feeRupees: 500,
    clinicName: 'Rao Clinic',
    address: '12 Law Garden Road',
    city: 'Ahmedabad',
    pincode: '380006',
    about: 'Twelve years of general medicine. I listen first.',
    languages: ['English', 'Hindi', 'Gujarati'],
    visitMinutes: 15,
    followUpDays: 7,
    room: 'Room 2',
    facilities: ['pharmacy', 'wheelchair'],
    deskCode: 'RAOC7K',
  );
  var _hours = const [
    HoursRange(1, 540, 780),
    HoursRange(2, 540, 780),
    HoursRange(3, 540, 780),
    HoursRange(4, 540, 780),
    HoursRange(5, 540, 780),
    HoursRange(6, 540, 720),
  ];

  @override
  Future<MyPractice> practice() => _go('practice', () => MyPractice(practice: _practice, hours: _hours));

  @override
  Future<PracticeSave> savePractice(Practice p) async {
    try {
      return await _go('save_practice', () {
        _practice = p;
        return const PracticeSaved();
      });
    } catch (_) {
      return const PracticeRefused('failed');
    }
  }

  @override
  Future<PracticeSave> saveHours(List<HoursRange> hours) async {
    try {
      return await _go('save_hours', () {
        _hours = hours;
        return const PracticeSaved();
      });
    } catch (_) {
      return const PracticeRefused('failed');
    }
  }

  // ---- patients ----

  List<ProPatient> _patients() {
    final today = istDay(clock.now());
    return [
      ProPatient(
        visitId: 'p-kamla',
        name: 'Kamla Sharma',
        age: 61,
        visits: 3,
        lastDay: today.subtract(const Duration(days: 6)),
        next: NextVisit(visitId: 'v2', day: today, token: 2),
        needs: [PatientNeed(NeedKind.worse, visitId: 'p-kamla', at: clock.now().subtract(const Duration(days: 5)))],
      ),
      ProPatient(
        visitId: 'p-ravi',
        name: 'Ravi Patel',
        age: 47,
        visits: 2,
        lastDay: today.subtract(const Duration(days: 21)),
        needs: [PatientNeed(NeedKind.reviewDue, visitId: 'p-ravi', due: today.subtract(const Duration(days: 7)))],
      ),
      ProPatient(visitId: 'p-meera', name: 'Meera Iyer', age: 34, visits: 1, lastDay: today),
      ProPatient(
        visitId: 'p-ba',
        name: 'Savitaben Shah',
        age: 78,
        forSelf: false,
        visits: 4,
        lastDay: today.subtract(const Duration(days: 40)),
      ),
    ];
  }

  @override
  Future<List<ProPatient>?> patients({String? q}) async {
    try {
      return await _go('patients', () {
        final needle = (q ?? '').trim().toLowerCase();
        if (needle.length > 60) return <ProPatient>[];
        return [
          for (final p in _patients())
            if (needle.isEmpty || p.name.toLowerCase().contains(needle)) p,
        ];
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PatientPage?> patientPage(String visitId) async {
    try {
      return await _go('page', () {
        final p = _patients().where((p) => p.visitId == visitId).firstOrNull ?? _patients().first;
        final today = istDay(clock.now());
        return PatientPage(
          patient: p,
          card: p.visitId == 'p-kamla'
              ? const SharedCard(allergies: ['Penicillin'], conditions: ['Sugar, for ten years'])
              : null,
          history: [
            PageVisit(
              visitId: '${p.visitId}-1',
              day: p.lastDay ?? today,
              token: 3,
              status: VisitStatus.done,
              reason: p.visitId == 'p-kamla' ? 'Dizzy when I stand up' : 'A check-up',
              checkin: p.worse ? 'worse' : 'better',
              heard: 'yes',
              plan: PagePlan(
                signedAt: (p.lastDay ?? today).add(const Duration(hours: 5)),
                opened: true,
                medicines: const [
                  RxItem(
                    name: 'ORS sachet',
                    unit: 'sachet',
                    morning: true,
                    night: true,
                    days: 3,
                    purpose: 'for the weakness',
                  ),
                ],
                tests: const ['Blood sugar, fasting'],
                advice: const ['Stand up slowly, holding something.'],
                reviewDays: 7,
              ),
            ),
          ],
        );
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<WatchRow>?> watchlist() async {
    try {
      return await _go('watch', () {
        final today = istDay(clock.now());
        return [
          WatchRow(
            visitId: 'p-kamla',
            name: 'Kamla Sharma',
            age: 61,
            day: today.subtract(const Duration(days: 6)),
            reason: 'Dizzy when I stand up',
            dueOn: today.subtract(const Duration(days: 5)),
            answer: 'worse',
            answeredAt: clock.now().subtract(const Duration(days: 5)),
            askedBackAt: _askedBack['p-kamla'],
            next: NextVisit(visitId: 'v2', day: today, token: 2),
          ),
          WatchRow(
            visitId: 'v1',
            name: 'Meera Iyer',
            age: 34,
            day: today,
            reason: 'A cough for a week',
            dueOn: today.add(const Duration(days: 1)),
          ),
          WatchRow(
            visitId: 'p-arjun',
            name: 'Arjun Mehta',
            age: 29,
            day: today.subtract(const Duration(days: 3)),
            reason: 'Fever since Sunday',
            dueOn: today.subtract(const Duration(days: 2)),
            answer: 'better',
            answeredAt: clock.now().subtract(const Duration(days: 2)),
            askedBackAt: _askedBack['p-arjun'],
          ),
        ];
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> askBack(String visitId, {String? note}) async {
    try {
      return await _go('ask_back', () {
        if (_askedBack.containsKey(visitId)) return 'asked_already';
        final n = (note ?? '').trim();
        if (n.isNotEmpty && (n.length < 2 || n.length > 300)) return 'note_length';
        if (visitId == 'v1') return 'visit_not_seen';
        _askedBack[visitId] = clock.now();
        return null;
      });
    } catch (_) {
      return 'failed';
    }
  }
}

/// The pad, in memory, with the server's rules: lines in the doctor's words only, every line checked before signing,
/// the allergy noted only when kept, nothing signed twice.
class SamplePadService implements PadService {
  SamplePadService(this._desk);
  final SampleProDesk _desk;

  final _rx = <String, Prescription>{};
  final _templates = <RxTemplate>[const RxTemplate(id: 't1', name: 'Cough and cold', used: 4, medicines: 2, tests: 0)];
  var _n = 0;

  Future<T> _go<T>(String call, T Function() then) => _desk._go(call, then);

  PadResult _ok(Prescription rx) => (rx: rx, word: null, what: null);
  PadResult _no(String word, [String? what]) => (rx: null, word: word, what: what);

  Prescription _copy(
    Prescription r, {
    List<RxItem>? items,
    DateTime? signedAt,
    List<String>? advice,
    List<String>? tests,
    int? reviewDays,
    List<String>? comeBackIf,
    String? note,
    List<String>? allergyKept,
  }) => Prescription(
    id: r.id,
    visitId: r.visitId,
    signedAt: signedAt ?? r.signedAt,
    items: items ?? r.items,
    advice: advice ?? r.advice,
    tests: tests ?? r.tests,
    reviewDays: reviewDays ?? r.reviewDays,
    comeBackIf: comeBackIf ?? r.comeBackIf,
    note: note ?? r.note,
    allergyKept: allergyKept ?? r.allergyKept,
    patient: r.patient,
    doctor: r.doctor,
    place: r.place,
  );

  Prescription? _byId(String rxId) => _rx.values.where((r) => r.id == rxId).firstOrNull;

  @override
  Future<Brief?> brief(String visitId) async {
    try {
      return await _go('pad_brief', () {
        final v = _desk._visits().where((v) => v.id == visitId).firstOrNull ?? _desk._visits()[1];
        final kamla = v.id == 'v2';
        return Brief(
          visitId: v.id,
          token: v.token,
          name: v.visitorName,
          age: v.visitorAge,
          reason: v.reason,
          status: v.status.wire,
          checkedIn: v.status != VisitStatus.booked,
          allergies: kamla ? const ['Penicillin'] : const [],
          conditions: kamla ? const ['Sugar, for ten years'] : const [],
          shared: v.shared,
          lastDay: v.followUp ? istDay(clock.now()).subtract(const Duration(days: 6)) : null,
          lastReason: v.followUp ? 'Dizzy when I stand up' : null,
          lastMedicines: v.followUp ? const ['ORS sachet'] : const [],
          lastCheckin: kamla ? 'worse' : null,
          taking: kamla ? const Taking(due: 28, taken: 19, skipped: 3) : null,
        );
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PadResult> open(String visitId) async {
    try {
      return await _go('pad_open', () {
        final v = _desk._visits().where((v) => v.id == visitId).firstOrNull;
        if (v == null) return _no('visit_not_open');
        final fresh = !_rx.containsKey(visitId);
        final rx = _rx[visitId] ??= Prescription(
          id: 'rx-$visitId',
          visitId: visitId,
          patient: RxPatient(
            name: v.visitorName,
            age: v.visitorAge,
            token: v.token,
            day: istDay(clock.now()),
            reason: v.reason,
            allergies: v.shared && v.id == 'v2' ? const ['Penicillin'] : const [],
          ),
          doctor: const RxDoctor(
            fullName: 'Asha Rao',
            speciality: 'General medicine',
            council: 'Gujarat Medical Council',
            registrationNumber: 'G-12345',
          ),
          place: const RxPlace(name: 'Rao Clinic', address: '12 Law Garden Road', city: 'Ahmedabad', pincode: '380006'),
        );
        // Meera was seen this morning: her paper is already signed, in the doctor's own words
        if (fresh && visitId == 'v1') {
          _rx[visitId] = _copy(
            rx,
            items: const [
              RxItem(
                name: 'ORS sachet',
                unit: 'sachet',
                morning: true,
                night: true,
                days: 3,
                purpose: 'for the weakness',
              ),
            ],
            advice: const ['Drink water through the day'],
            signedAt: clock.now().subtract(const Duration(hours: 1)),
          );
        }
        return _ok(_rx[visitId]!);
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> saveItem(String rxId, RxItem item) async {
    try {
      return await _go('pad_save', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        if (r.signed) return _no('already_signed');
        if (item.name.trim().length < 2) return _no('field_invalid', 'name');
        if (!item.needed && !item.morning && !item.afternoon && !item.night) return _no('field_invalid', 'when');
        final saved = RxItem(
          id: item.id ?? 'i${++_n}',
          name: item.name.trim(),
          amount: item.amount,
          unit: item.unit,
          schedule: item.schedule,
          morning: item.morning,
          afternoon: item.afternoon,
          night: item.night,
          whenNeeded: item.whenNeeded,
          maxPerDay: item.maxPerDay,
          gapHours: item.gapHours,
          food: item.food,
          days: item.days,
          purpose: item.purpose,
          missedNote: item.missedNote,
        );
        final items = [
          for (final i in r.items)
            if (i.id != saved.id) i,
        ];
        final at = r.items.indexWhere((i) => i.id == saved.id);
        at < 0 ? items.add(saved) : items.insert(at, saved);
        return _ok(_rx[r.visitId] = _copy(r, items: items));
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> removeItem(String itemId) async {
    try {
      return await _go('pad_remove', () {
        final r = _rx.values.where((r) => r.items.any((i) => i.id == itemId)).firstOrNull;
        if (r == null) return _no('not_found');
        if (r.signed) return _no('already_signed');
        return _ok(
          _rx[r.visitId] = _copy(
            r,
            items: [
              for (final i in r.items)
                if (i.id != itemId) i,
            ],
          ),
        );
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> checkItem(String itemId) async {
    try {
      return await _go('pad_check', () {
        final r = _rx.values.where((r) => r.items.any((i) => i.id == itemId)).firstOrNull;
        if (r == null) return _no('not_found');
        return _ok(
          _rx[r.visitId] = _copy(
            r,
            items: [
              for (final i in r.items)
                if (i.id == itemId)
                  RxItem(
                    id: i.id,
                    name: i.name,
                    amount: i.amount,
                    unit: i.unit,
                    schedule: i.schedule,
                    morning: i.morning,
                    afternoon: i.afternoon,
                    night: i.night,
                    whenNeeded: i.whenNeeded,
                    maxPerDay: i.maxPerDay,
                    gapHours: i.gapHours,
                    food: i.food,
                    days: i.days,
                    purpose: i.purpose,
                    missedNote: i.missedNote,
                  )
                else
                  i,
            ],
          ),
        );
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> saveRest(
    String rxId, {
    required List<String> advice,
    required List<String> tests,
    int? reviewDays,
    required List<String> comeBackIf,
    String? note,
  }) async {
    try {
      return await _go('pad_rest', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        if (r.signed) return _no('already_signed');
        return _ok(
          _rx[r.visitId] = _copy(
            r,
            advice: advice,
            tests: tests,
            reviewDays: reviewDays,
            comeBackIf: comeBackIf,
            note: note,
          ),
        );
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> keepAllergy(String rxId, String medicine) async {
    try {
      return await _go('pad_keep_allergy', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        return _ok(_rx[r.visitId] = _copy(r, allergyKept: {...r.allergyKept, medicine}.toList()));
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> repeatLast(String rxId) async {
    try {
      return await _go('pad_repeat', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        if (r.patient.name != 'Kamla Sharma') return _no('nothing_to_repeat');
        // copied from her last, each line unchecked until the doctor checks it again
        return _ok(
          _rx[r.visitId] = _copy(
            r,
            items: [
              ...r.items,
              RxItem(
                id: 'i${++_n}',
                name: 'ORS sachet',
                unit: 'sachet',
                morning: true,
                night: true,
                days: 3,
                purpose: 'for the weakness',
                checked: false,
              ),
            ],
          ),
        );
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<PadResult> sign(String rxId) async {
    try {
      return await _go('pad_sign', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        if (r.signed) return _no('already_signed');
        if (!r.hasSomething) return _no('nothing_to_sign');
        if (!r.allChecked) return _no('lines_unchecked');
        return _ok(_rx[r.visitId] = _copy(r, signedAt: clock.now()));
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<List<RxTemplate>> templates() => _go('templates', () => List.of(_templates));

  @override
  Future<String?> saveTemplate(String rxId, String name) async {
    try {
      return await _go('save_template', () {
        if (name.trim().length < 2) return 'field_invalid';
        final r = _byId(rxId);
        _templates.add(
          RxTemplate(id: 't${++_n}', name: name.trim(), medicines: r?.items.length ?? 0, tests: r?.tests.length ?? 0),
        );
        return null;
      });
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<PadResult> useTemplate(String rxId, String templateId) async {
    try {
      return await _go('use_template', () {
        final r = _byId(rxId);
        if (r == null) return _no('not_found');
        return _ok(
          _rx[r.visitId] = _copy(
            r,
            items: [
              ...r.items,
              RxItem(
                id: 'i${++_n}',
                name: 'Paracetamol 500 mg',
                whenNeeded: 'fever over 100°F',
                schedule: 'needed',
                maxPerDay: 3,
                gapHours: 6,
                checked: false,
              ),
              RxItem(
                id: 'i${++_n}',
                name: 'Steam inhalation',
                unit: 'time',
                morning: true,
                night: true,
                days: 5,
                checked: false,
              ),
            ],
          ),
        );
      });
    } catch (_) {
      return _no('failed');
    }
  }

  @override
  Future<List<RxHistoryRow>> history() => _go(
    'history',
    () => [
      for (final r in _rx.values)
        if (r.signedAt != null)
          RxHistoryRow(
            id: r.id,
            visitId: r.visitId,
            signedAt: r.signedAt!,
            name: r.patient.name,
            age: r.patient.age,
            medicines: r.items.length,
            tests: r.tests.length,
            advice: r.advice.length,
          ),
      RxHistoryRow(
        id: 'rx-old',
        visitId: 'v1',
        signedAt: clock.now().subtract(const Duration(hours: 2)),
        name: 'Meera Iyer',
        age: 34,
        opened: true,
        medicines: 2,
        advice: 1,
      ),
    ],
  );

  @override
  Future<DoctorWords> words() => _go(
    'words',
    () => const DoctorWords(
      medicines: ['Paracetamol 500 mg', 'ORS sachet', 'Cetirizine 10 mg'],
      tests: ['Blood sugar, fasting', 'Complete blood count', 'Thyroid profile'],
      advice: ['Drink plenty of water.', 'Rest for two days.', 'Stand up slowly, holding something.'],
      comeBackIf: ['Fever above 102°F for two days', 'Fainting', 'Trouble breathing'],
    ),
  );
}
