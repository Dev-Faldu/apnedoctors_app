// Pro in depth (plan/deep/11 and 13; docs/product/specs/pro.md PRO-01–PRO-14): one desk the Porcelain Pro screens read,
// over the live services that already run (the application, the verified doctor, the practice, the day, the pad) and the
// new ones (migration 20261209090000_pro_in_depth: the review time, how they practise, their patients, a patient's page,
// the watchlist, asking someone back, the morning brief). Pure models and readers first, then the desk.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart';
import '../pad/rx.dart';
import 'doctor.dart';
import 'practice.dart';
import 'pro.dart';

DateTime? _time(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toUtc() : null;

/// "2026-12-21" as an India day (UTC-flagged, like `istDay`).
DateTime? _day(Object? raw) {
  if (raw is! String || raw.length < 10) return null;
  final d = DateTime.tryParse(raw.substring(0, 10));
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

String? _text(Object? raw) => raw is String && raw.trim().isNotEmpty ? raw : null;
int? _int(Object? raw) => raw is int ? raw : (raw is num ? raw.toInt() : null);
List<Object?> _list(Object? raw) => raw is List ? raw : const [];

// ---------------------------------------------------------------------------------------------------------------- P4

/// How long checking takes, from the real decisions (PRO-05): the middle of the last 30, only from 5 of them.
@immutable
class ReviewTime {
  const ReviewTime({this.decisions = 0, this.medianHours});
  final int decisions;
  final int? medianHours;

  /// "Usually about 1 day", or null: never a made-up time.
  String? get line {
    final h = medianHours;
    if (h == null) return null;
    if (h < 1) return 'Usually within an hour';
    if (h < 36) return h == 1 ? 'Usually about an hour' : 'Usually about $h hours';
    final d = (h / 24).round();
    return d == 1 ? 'Usually about 1 day' : 'Usually about $d days';
  }
}

ReviewTime reviewTimeFrom(Object? raw) => raw is Map
    ? ReviewTime(decisions: _int(raw['decisions']) ?? 0, medianHours: _int(raw['median_hours']))
    : const ReviewTime();

// ------------------------------------------------------------------------------------------------------------- PLIST

/// Their next visit with this doctor.
@immutable
class NextVisit {
  const NextVisit({required this.visitId, required this.day, required this.token, this.startsAt});
  final String visitId;
  final DateTime day;
  final int token;
  final DateTime? startsAt;
}

NextVisit? _next(Object? raw) {
  if (raw is! Map) return null;
  final day = _day(raw['day']);
  final token = _int(raw['token']);
  if (day == null || token == null) return null;
  return NextVisit(visitId: _text(raw['visit_id']) ?? '', day: day, token: token, startsAt: _time(raw['starts_at']));
}

enum NeedKind { worse, reviewDue }

/// Why a patient is at the top (PRO-08), from the doctor's own records only.
@immutable
class PatientNeed {
  const PatientNeed(this.kind, {required this.visitId, this.at, this.due});
  final NeedKind kind;
  final String visitId;

  /// When they said worse.
  final DateTime? at;

  /// The day the doctor's own "see again in" came to.
  final DateTime? due;
}

/// One of their patients (the booker, or someone they manage), named as on the latest visit.
@immutable
class ProPatient {
  const ProPatient({
    required this.visitId,
    required this.name,
    this.age,
    this.forSelf = true,
    this.visits = 0,
    this.lastDay,
    this.next,
    this.needs = const [],
  });
  final String visitId;
  final String name;
  final int? age;
  final bool forSelf;

  /// Visits seen.
  final int visits;
  final DateTime? lastDay;
  final NextVisit? next;
  final List<PatientNeed> needs;

  bool get worse => needs.any((n) => n.kind == NeedKind.worse);
}

ProPatient? proPatientFrom(Object? raw) {
  if (raw is! Map || _text(raw['visit_id']) == null || _text(raw['name']) == null) return null;
  return ProPatient(
    visitId: raw['visit_id'] as String,
    name: raw['name'] as String,
    age: _int(raw['age']),
    forSelf: raw['for_self'] != false,
    visits: _int(raw['visits']) ?? 0,
    lastDay: _day(raw['last_day']),
    next: _next(raw['next']),
    needs: [
      for (final n in _list(raw['needs']))
        if (n is Map && _text(n['visit_id']) != null)
          if (n['kind'] == 'worse')
            PatientNeed(NeedKind.worse, visitId: n['visit_id'] as String, at: _time(n['at']))
          else if (n['kind'] == 'review_due')
            PatientNeed(NeedKind.reviewDue, visitId: n['visit_id'] as String, due: _day(n['due'])),
    ],
  );
}

List<ProPatient> proPatientsFrom(Object? raw) => [for (final r in _list(raw)) ?proPatientFrom(r)];

// ------------------------------------------------------------------------------------------------------------- PPAGE

/// A signed plan, as the patient got it (a draft is never shown, PRO-10).
@immutable
class PagePlan {
  const PagePlan({
    this.signedAt,
    this.opened = false,
    this.medicines = const [],
    this.tests = const [],
    this.advice = const [],
    this.reviewDays,
    this.note,
  });
  final DateTime? signedAt;
  final bool opened;
  final List<RxItem> medicines;
  final List<String> tests;
  final List<String> advice;
  final int? reviewDays;
  final String? note;
}

@immutable
class PageVisit {
  const PageVisit({
    required this.visitId,
    required this.day,
    required this.token,
    required this.status,
    this.reason,
    this.followUp = false,
    this.plan,
    this.checkin,
    this.heard,
  });
  final String visitId;
  final DateTime day;
  final int token;
  final VisitStatus status;
  final String? reason;
  final bool followUp;
  final PagePlan? plan;

  /// better, same, worse, or null (not answered or not asked).
  final String? checkin;

  /// How heard they felt (yes, partly, no), kept for the clinic.
  final String? heard;
}

/// What they shared for today's visit (their card's allergies and conditions); null when nothing is shared.
@immutable
class SharedCard {
  const SharedCard({this.allergies = const [], this.conditions = const []});
  final List<String> allergies;
  final List<String> conditions;
}

@immutable
class PatientPage {
  const PatientPage({required this.patient, this.card, this.history = const []});
  final ProPatient patient;
  final SharedCard? card;
  final List<PageVisit> history;
}

List<String> _strings(Object? raw) => [for (final s in _list(raw)) ?_text(s)];

PatientPage? patientPageFrom(Object? raw) {
  final p = proPatientFrom(raw);
  if (p == null || raw is! Map) return null;
  final card = raw['card'];
  return PatientPage(
    patient: p,
    card: card is Map
        ? SharedCard(allergies: _strings(card['allergies']), conditions: _strings(card['conditions']))
        : null,
    history: [
      for (final h in _list(raw['history']))
        if (h is Map && _text(h['visit_id']) != null && _day(h['day']) != null)
          PageVisit(
            visitId: h['visit_id'] as String,
            day: _day(h['day'])!,
            token: _int(h['token']) ?? 0,
            status: VisitStatus.of(h['status']) ?? VisitStatus.booked,
            reason: _text(h['reason']),
            followUp: h['follow_up'] == true,
            checkin: _text(h['checkin']),
            heard: _text(h['heard']),
            plan: h['plan'] is Map
                ? PagePlan(
                    signedAt: _time((h['plan'] as Map)['signed_at']),
                    opened: (h['plan'] as Map)['opened'] == true,
                    medicines: [for (final i in _list((h['plan'] as Map)['medicines'])) ?rxItemFrom(i)],
                    tests: _strings((h['plan'] as Map)['tests']),
                    advice: _strings((h['plan'] as Map)['advice']),
                    reviewDays: _int((h['plan'] as Map)['review_days']),
                    note: _text((h['plan'] as Map)['note']),
                  )
                : null,
          ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------- WATCH

@immutable
class WatchRow {
  const WatchRow({
    required this.visitId,
    required this.name,
    this.age,
    required this.day,
    this.reason,
    this.dueOn,
    this.answer,
    this.answeredAt,
    this.askedBackAt,
    this.next,
  });
  final String visitId;
  final String name;
  final int? age;
  final DateTime day;
  final String? reason;
  final DateTime? dueOn;

  /// better, same, worse; null: not answered yet.
  final String? answer;
  final DateTime? answeredAt;
  final DateTime? askedBackAt;
  final NextVisit? next;

  bool get worse => answer == 'worse';
}

List<WatchRow> watchFrom(Object? raw) => [
  for (final r in _list(raw))
    if (r is Map && _text(r['visit_id']) != null && _text(r['name']) != null && _day(r['day']) != null)
      WatchRow(
        visitId: r['visit_id'] as String,
        name: r['name'] as String,
        age: _int(r['age']),
        day: _day(r['day'])!,
        reason: _text(r['reason']),
        dueOn: _day(r['due_on']),
        answer: _text(r['answer']),
        answeredAt: _time(r['answered_at']),
        askedBackAt: _time(r['asked_back_at']),
        next: _next(r['next']),
      ),
];

// ------------------------------------------------------------------------------------------------------------ MBRIEF

@immutable
class DosesKept {
  const DosesKept({required this.due, required this.taken, required this.skipped});
  final int due;
  final int taken;
  final int skipped;

  /// Neither marked taken nor skipped.
  int get open => due - taken - skipped;
}

@immutable
class BriefPatient {
  const BriefPatient({
    required this.visitId,
    required this.token,
    this.startsAt,
    required this.status,
    required this.name,
    this.age,
    this.reason,
    this.followUp = false,
    this.lastDay,
    this.worse = false,
    this.unopened = false,
    this.doses,
  });
  final String visitId;
  final int token;
  final DateTime? startsAt;
  final VisitStatus status;
  final String name;
  final int? age;
  final String? reason;
  final bool followUp;

  /// Their last visit seen with this doctor; null: new to them.
  final DateTime? lastDay;
  final bool worse;

  /// Their last plan from this doctor, signed and not opened.
  final bool unopened;

  /// The 14 days before, from this doctor's own prescriptions; null when there were none.
  final DosesKept? doses;
}

@immutable
class BriefWorse {
  const BriefWorse({required this.visitId, required this.name, required this.day, this.answeredAt, this.askedBackAt});
  final String visitId;
  final String name;
  final DateTime day;
  final DateTime? answeredAt;
  final DateTime? askedBackAt;
}

@immutable
class MorningBrief {
  const MorningBrief({required this.day, this.patients = const [], this.worse = const []});
  final DateTime day;
  final List<BriefPatient> patients;
  final List<BriefWorse> worse;
}

MorningBrief? morningBriefFrom(Object? raw) {
  if (raw is! Map) return null;
  final day = _day(raw['day']);
  if (day == null) return null;
  return MorningBrief(
    day: day,
    patients: [
      for (final p in _list(raw['patients']))
        if (p is Map && _text(p['visit_id']) != null && _int(p['token']) != null)
          BriefPatient(
            visitId: p['visit_id'] as String,
            token: _int(p['token'])!,
            startsAt: _time(p['starts_at']),
            status: VisitStatus.of(p['status']) ?? VisitStatus.booked,
            name: _text(p['name']) ?? '',
            age: _int(p['age']),
            reason: _text(p['reason']),
            followUp: p['follow_up'] == true,
            lastDay: _day(p['last_day']),
            worse: p['worse'] == true,
            unopened: p['unopened'] == true,
            doses: p['doses'] is Map
                ? DosesKept(
                    due: _int((p['doses'] as Map)['due']) ?? 0,
                    taken: _int((p['doses'] as Map)['taken']) ?? 0,
                    skipped: _int((p['doses'] as Map)['skipped']) ?? 0,
                  )
                : null,
          ),
    ],
    worse: [
      for (final w in _list(raw['worse']))
        if (w is Map && _text(w['visit_id']) != null && _day(w['day']) != null)
          BriefWorse(
            visitId: w['visit_id'] as String,
            name: _text(w['name']) ?? '',
            day: _day(w['day'])!,
            answeredAt: _time(w['answered_at']),
            askedBackAt: _time(w['asked_back_at']),
          ),
    ],
  );
}

// -------------------------------------------------------------------------------------------------------------- desk

/// Everything the Pro screens read and write. The real app's desk talks to the live project; the atlas, the screen
/// tests and the journeys use a stand-in with the same refusals (`SampleProDesk`).
abstract class ProDesk {
  // getting in (P2–P4b)
  /// Their doctor application with its documents; null when there's none. Throws when unreachable.
  Future<ProApplication?> application();
  Future<ProSave> saveApplication(Map<String, String?> details);

  /// Null when attached, else what to tell them.
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file);
  Future<ProSubmit> submit(String applicationId);
  Future<ReviewTime> reviewTime();

  // the verified doctor (S1–S3, P1)
  /// Null when not verified (or unreachable).
  Future<MyDoctor?> me();

  /// Null when kept, else the server's word.
  Future<String?> saveSetup({required List<String> practises, Set<String> toolsOff = const {}, String? briefAt});
  Future<bool> here(bool online);

  // the day (P5, MBRIEF, SCHED)
  Future<MyDay> day(DateTime day);
  Future<String?> advance(String visitId, VisitStatus to);
  Future<String?> pause(DateTime? until);
  Future<MorningBrief?> brief({DateTime? day});
  Future<MyPractice> practice();
  Future<PracticeSave> savePractice(Practice p);
  Future<PracticeSave> saveHours(List<HoursRange> hours);

  // patients (PLIST, PPAGE, WATCH, INBOX)
  /// Null when it couldn't be read.
  Future<List<ProPatient>?> patients({String? q});
  Future<PatientPage?> patientPage(String visitId);
  Future<List<WatchRow>?> watchlist();

  /// Null when the note went, else the server's word.
  Future<String?> askBack(String visitId, {String? note});

  // the pad (P12–P25)
  PadService get pad;
}

/// The live desk: the services already running, and the new functions.
class SupabaseProDesk implements ProDesk {
  SupabaseProDesk(
    this._client, {
    required this.pro,
    required this.doctor,
    required this.practiceService,
    required this.book,
    required this.pad,
  });

  final SupabaseClient _client;
  final ProService pro;
  final DoctorService doctor;
  final PracticeService practiceService;
  final BookService book;
  @override
  final PadService pad;

  static const _timeout = Duration(seconds: 15);

  Future<Object?> _rpc(String fn, [Map<String, Object?> params = const {}]) =>
      _client.rpc<dynamic>(fn, params: params).timeout(_timeout);

  Future<String?> _word(String fn, Map<String, Object?> params) async {
    try {
      await _rpc(fn, params);
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<ProApplication?> application() => pro.mine(ProKind.doctor);

  @override
  Future<ProSave> saveApplication(Map<String, String?> details) => pro.save(ProKind.doctor, details);

  @override
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file) => pro.upload(applicationId, doc, file);

  @override
  Future<ProSubmit> submit(String applicationId) => pro.submit(applicationId);

  @override
  Future<ReviewTime> reviewTime() async {
    try {
      return reviewTimeFrom(await _rpc('pro_review_time'));
    } catch (_) {
      return const ReviewTime();
    }
  }

  @override
  Future<MyDoctor?> me() => doctor.me();

  @override
  Future<String?> saveSetup({required List<String> practises, Set<String> toolsOff = const {}, String? briefAt}) =>
      _word('save_pro_setup', {'practises': practises, 'tools_off': toolsOff.toList(), 'brief_at': briefAt});

  @override
  Future<bool> here(bool online) => doctor.here(online);

  @override
  Future<MyDay> day(DateTime day) => book.day(day);

  @override
  Future<String?> advance(String visitId, VisitStatus to) => book.advance(visitId, to);

  @override
  Future<String?> pause(DateTime? until) => book.pause(until);

  @override
  Future<MorningBrief?> brief({DateTime? day}) async {
    try {
      return morningBriefFrom(await _rpc('morning_brief', {'day': day == null ? null : dayKey(day)}));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<MyPractice> practice() => practiceService.mine();

  @override
  Future<PracticeSave> savePractice(Practice p) => practiceService.save(p);

  @override
  Future<PracticeSave> saveHours(List<HoursRange> hours) => practiceService.saveHours(hours);

  @override
  Future<List<ProPatient>?> patients({String? q}) async {
    try {
      return proPatientsFrom(await _rpc('my_patients', {'q': q}));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PatientPage?> patientPage(String visitId) async {
    try {
      return patientPageFrom(await _rpc('patient_page', {'visit_id': visitId}));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<WatchRow>?> watchlist() async {
    try {
      return watchFrom(await _rpc('my_watchlist'));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> askBack(String visitId, {String? note}) =>
      _word('ask_back', {'visit_id': visitId, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()});
}

final proDeskProvider = Provider<ProDesk>(
  (ref) => SupabaseProDesk(
    ref.read(supabaseProvider),
    pro: ref.read(proServiceProvider),
    doctor: ref.read(doctorServiceProvider),
    practiceService: ref.read(practiceServiceProvider),
    book: ref.read(bookServiceProvider),
    pad: ref.read(padServiceProvider),
  ),
);
