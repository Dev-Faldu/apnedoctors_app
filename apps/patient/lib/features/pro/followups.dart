import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../partners/lab.dart' show LabResult;
import 'machines.dart' show MAnswer;

/// WATCH, LETTERS, PPAGE (deep 11) and R14, R8 (deep 06) on `20261227090000_followups_letters` (FL-01 … FL-12):
/// the doctor's follow-ups (the next morning's check-ins of her own visits, as answered), her letters and
/// certificates (the facts are the visit's own record in the server's words; every judgement is a blank only she
/// fills; signing waits for each), one patient's page (only her own visits, the card only while shared, her own
/// medicines' doses and reports; every open kept), and the patient's side: their signed letters and who looked.

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
DateTime? _day(Object? v) => v is String ? DateTime.tryParse(v) : null;
String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int? _int(Object? v) => v is num ? v.toInt() : null;

// ------------------------------------------------------------------------------------------------------------ WATCH

/// How they answered the next morning's check-in; [none] once asked and not answered (asked once, never again).
enum CheckAnswer { worse, same, better, none }

CheckAnswer _answer(Object? v) => switch (v) {
  'worse' => CheckAnswer.worse,
  'same' => CheckAnswer.same,
  'better' => CheckAnswer.better,
  _ => CheckAnswer.none,
};

@immutable
class WatchItem {
  const WatchItem({
    required this.key,
    required this.visitId,
    required this.name,
    this.age,
    required this.visitDay,
    required this.askedOn,
    required this.answer,
    this.answeredAt,
  });

  factory WatchItem.from(Map<String, dynamic> r) => WatchItem(
    key: '${r['key']}',
    visitId: '${r['visit']}',
    name: '${r['name']}',
    age: _int(r['age']),
    visitDay: _day(r['visit_day']) ?? DateTime(2026),
    askedOn: _day(r['asked_on']) ?? DateTime(2026),
    answer: _answer(r['answer']),
    answeredAt: _at(r['answered_at']),
  );

  /// The person on her list (`my_patients`' key), to open their page.
  final String key;
  final String visitId;
  final String name;
  final int? age;
  final DateTime visitDay;
  final DateTime askedOn;
  final CheckAnswer answer;
  final DateTime? answeredAt;

  String get who => age == null ? name : '$name, $age';
}

// ---------------------------------------------------------------------------------------------------------- LETTERS

enum LetterKind { referral, fitness }

LetterKind? _kind(Object? v) => switch (v) {
  'referral' => LetterKind.referral,
  'fitness' => LetterKind.fitness,
  _ => null,
};

/// Where a fact of the letter came from (the server's own words from the visit's record).
enum LetterSource { visit, booking, prescription }

LetterSource _source(Object? v) => switch (v) {
  'booking' => LetterSource.booking,
  'prescription' => LetterSource.prescription,
  _ => LetterSource.visit,
};

typedef LetterLine = ({String text, LetterSource source});

@immutable
class DoctorLetter {
  const DoctorLetter({
    required this.id,
    required this.kind,
    required this.to,
    required this.lines,
    required this.blanks,
    required this.needs,
    this.signedAt,
    this.openedAt,
    required this.createdAt,
    required this.visitId,
    required this.visitDay,
    this.token,
    required this.aboutName,
    this.aboutAge,
    this.aboutKey,
    this.personId,
    this.forSelf = true,
    required this.doctorName,
    this.speciality,
    this.council,
    this.registration,
    required this.placeName,
    this.placeCity,
  });

  static DoctorLetter? from(Object? raw) {
    if (raw is! Map) return null;
    final r = raw.cast<String, dynamic>();
    final kind = _kind(r['kind']);
    if (kind == null || r['id'] is! String) return null;
    final visit = (r['visit'] as Map?)?.cast<String, dynamic>() ?? const {};
    final about = (r['about'] as Map?)?.cast<String, dynamic>() ?? const {};
    final doctor = (r['doctor'] as Map?)?.cast<String, dynamic>() ?? const {};
    final place = (r['place'] as Map?)?.cast<String, dynamic>() ?? const {};
    return DoctorLetter(
      id: r['id'] as String,
      kind: kind,
      to: '${r['to']}',
      lines: [
        for (final l in (r['lines'] as List? ?? const []))
          if (l is Map && l['text'] is String) (text: l['text'] as String, source: _source(l['source'])),
      ],
      blanks: {
        for (final e in ((r['blanks'] as Map?) ?? const {}).entries)
          if (e.value is String) '${e.key}': e.value as String,
      },
      needs: [for (final k in (r['needs'] as List? ?? const [])) '$k'],
      signedAt: _at(r['signed_at']),
      openedAt: _at(r['opened_at']),
      createdAt: _at(r['created_at']) ?? clock.now(),
      visitId: '${visit['id']}',
      visitDay: _day(visit['day']) ?? DateTime(2026),
      token: _int(visit['token']),
      aboutName: '${about['name']}',
      aboutAge: _int(about['age']),
      aboutKey: _s(about['key']),
      personId: _s(about['person_id']),
      forSelf: about['for_self'] != false,
      doctorName: '${doctor['name']}',
      speciality: _s(doctor['speciality']),
      council: _s(doctor['council']),
      registration: _s(doctor['registration']),
      placeName: '${place['name']}',
      placeCity: _s(place['city']),
    );
  }

  final String id;
  final LetterKind kind;

  /// Who it's for, as she typed it ("Dr Suresh Iyer, Shalby Hospital").
  final String to;
  final List<LetterLine> lines;

  /// Her words for each judgement, by its key.
  final Map<String, String> blanks;

  /// Every judgement this kind asks of her, in order.
  final List<String> needs;
  final DateTime? signedAt;
  final DateTime? openedAt;
  final DateTime createdAt;
  final String visitId;
  final DateTime visitDay;
  final int? token;
  final String aboutName;
  final int? aboutAge;

  /// The person on her list (the doctor's side only).
  final String? aboutKey;

  /// Someone the patient manages, or null for themselves (the patient's side only).
  final String? personId;
  final bool forSelf;
  final String doctorName;
  final String? speciality;
  final String? council;
  final String? registration;
  final String placeName;
  final String? placeCity;

  bool get signed => signedAt != null;

  /// The blanks still to write, in order (LETTERS-02).
  List<String> get open => [
    for (final k in needs)
      if (!blanks.containsKey(k)) k,
  ];

  String get about => aboutAge == null ? aboutName : '$aboutName, $aboutAge';

  DoctorLetter copyWith({Map<String, String>? blanks, DateTime? signedAt, DateTime? openedAt}) => DoctorLetter(
    id: id,
    kind: kind,
    to: to,
    lines: lines,
    blanks: blanks ?? this.blanks,
    needs: needs,
    signedAt: signedAt ?? this.signedAt,
    openedAt: openedAt ?? this.openedAt,
    createdAt: createdAt,
    visitId: visitId,
    visitDay: visitDay,
    token: token,
    aboutName: aboutName,
    aboutAge: aboutAge,
    aboutKey: aboutKey,
    personId: personId,
    forSelf: forSelf,
    doctorName: doctorName,
    speciality: speciality,
    council: council,
    registration: registration,
    placeName: placeName,
    placeCity: placeCity,
  );
}

/// The words of letters, both sides. A letter states only what she confirms.
abstract final class LetterCopy {
  static String kind(LetterKind k) => switch (k) {
    LetterKind.referral => 'Referral',
    LetterKind.fitness => 'Fitness certificate',
  };

  /// The label of each judgement she writes.
  static String blank(String key) => switch (key) {
    'reason' => 'Why I’m referring them',
    'fit_from' => 'Fit to return to work or study from',
    'restrictions' => 'Restrictions, if any',
    _ => key,
  };

  static String blankHint(String key) => switch (key) {
    'reason' => 'In your words',
    'fit_from' => 'A date, in your words',
    'restrictions' => 'In your words, or “None”',
    _ => 'In your words',
  };

  /// Where a fact came from: on her side, and on the patient's.
  static String source(LetterSource s, {bool doctor = true}) => switch (s) {
    LetterSource.visit => doctor ? 'Your visit' : 'The visit',
    LetterSource.booking => doctor ? 'Their booking' : 'Your booking',
    LetterSource.prescription => doctor ? 'Your prescription' : 'The prescription',
  };

  static String toDefault(LetterKind k) => switch (k) {
    LetterKind.referral => '',
    LetterKind.fitness => 'To whom it may concern',
  };

  /// Every refusal in words, where it was asked.
  static String refused(String? word) => switch (word) {
    'not_seen' => 'A letter is written once they’re in the room or seen.',
    'too_many' => 'Five letters is the most for one visit.',
    'letter_signed' => 'This letter is signed. A signed letter never changes.',
    'blanks_open' => 'Write every blank before you sign.',
    'field_invalid' => 'Check what you typed: 2 to 300 letters.',
    'not_found' || 'visit_not_open' => 'That isn’t yours to change.',
    'off' => 'Letters switch on soon.',
    _ => 'Can’t reach ApneDoctors. Try again.',
  };
}

// ------------------------------------------------------------------------------------------------------------ PPAGE

typedef PageCard = ({List<String> allergies, List<String> conditions});

@immutable
class PageVisit {
  const PageVisit({
    required this.id,
    required this.day,
    this.token,
    required this.status,
    this.reason,
    this.signedAt,
    this.medicines = const [],
    this.tests = const [],
    this.reviewDays,
    this.checkin,
    this.answeredAt,
  });

  final String id;
  final DateTime day;
  final int? token;
  final String status;

  /// Their words when they booked, for her only.
  final String? reason;

  /// Her own plan, when signed.
  final DateTime? signedAt;
  final List<String> medicines;
  final List<String> tests;
  final int? reviewDays;

  /// The next morning's check-in, once asked.
  final CheckAnswer? checkin;
  final DateTime? answeredAt;
}

typedef PageDose = ({DateTime day, String slot, String status});

@immutable
class PageReport {
  const PageReport({
    required this.id,
    required this.lab,
    required this.signedAt,
    this.signer,
    this.note,
    this.notedAt,
    this.results = const [],
  });

  final String id;
  final String lab;
  final DateTime signedAt;
  final String? signer;
  final String? note;
  final DateTime? notedAt;
  final List<LabResult> results;
}

@immutable
class PatientPage {
  const PatientPage({
    required this.key,
    required this.name,
    this.age,
    this.since,
    this.card,
    this.cardDay,
    this.reviewOn,
    this.visits = const [],
    this.dosesDue = 0,
    this.dosesTaken = 0,
    this.dosesSkipped = 0,
    this.doses = const [],
    this.reports = const [],
  });

  static PatientPage? from(Object? raw) {
    if (raw is! Map || raw['key'] is! String) return null;
    final r = raw.cast<String, dynamic>();
    final card = r['card'];
    final doses = (r['doses'] as Map?)?.cast<String, dynamic>();
    List<String> list(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];
    return PatientPage(
      key: r['key'] as String,
      name: '${r['name']}',
      age: _int(r['age']),
      since: _day(r['since']),
      card: card is Map ? (allergies: list(card['allergies']), conditions: list(card['conditions'])) : null,
      cardDay: _day(r['card_day']),
      reviewOn: _day(r['review_on']),
      visits: [
        for (final v in (r['visits'] as List? ?? const []))
          if (v is Map)
            PageVisit(
              id: '${v['id']}',
              day: _day(v['day']) ?? DateTime(2026),
              token: _int(v['token']),
              status: '${v['status']}',
              reason: _s(v['reason']),
              signedAt: _at((v['plan'] as Map?)?['signed_at']),
              medicines: list((v['plan'] as Map?)?['medicines']),
              tests: list((v['plan'] as Map?)?['tests']),
              reviewDays: _int((v['plan'] as Map?)?['review_days']),
              checkin: v['checkin'] is Map ? _answer((v['checkin'] as Map)['answer']) : null,
              answeredAt: v['checkin'] is Map ? _at((v['checkin'] as Map)['answered_at']) : null,
            ),
      ],
      dosesDue: _int(doses?['due']) ?? 0,
      dosesTaken: _int(doses?['taken']) ?? 0,
      dosesSkipped: _int(doses?['skipped']) ?? 0,
      doses: [
        for (final d in (doses?['slots'] as List? ?? const []))
          if (d is Map)
            (day: _day(d['day']) ?? DateTime(2026), slot: '${d['slot']}', status: '${d['status'] ?? 'open'}'),
      ],
      reports: [
        for (final o in (r['reports'] as List? ?? const []))
          if (o is Map)
            PageReport(
              id: '${o['id']}',
              lab: '${o['lab']}',
              signedAt: _at(o['signed_at']) ?? clock.now(),
              signer: _s(o['signer']),
              note: _s(o['note']),
              notedAt: _at(o['noted_at']),
              results: [for (final x in (o['results'] as List? ?? const [])) LabResult.from((x as Map).cast())],
            ),
      ],
    );
  }

  final String key;
  final String name;
  final int? age;

  /// Their first visit she saw.
  final DateTime? since;

  /// Their card, only on the day they shared it with her (and the day after).
  final PageCard? card;
  final DateTime? cardDay;

  /// A review she set that has come due with nothing booked since.
  final DateTime? reviewOn;
  final List<PageVisit> visits;
  final int dosesDue;
  final int dosesTaken;
  final int dosesSkipped;
  final List<PageDose> doses;
  final List<PageReport> reports;

  String get who => age == null ? name : '$name, $age';
  String get first => name.split(' ').first;

  /// The dose grid: per moment of the day (only those she wrote), per day, 1 taken, 3 skipped, 0 not marked (as `DoseGrid` draws them).
  List<(String, List<int>)> grid(DateTime today) {
    final days = [for (var i = 13; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
    const order = ['morning', 'afternoon', 'night'];
    return [
      for (final slot in order)
        if (doses.any((d) => d.slot == slot))
          (
            '${slot[0].toUpperCase()}${slot.substring(1)}',
            [
              for (final day in days)
                switch (doses.where((d) => d.slot == slot && _sameDay(d.day, day)).map((d) => d.status).firstOrNull) {
                  'taken' => 1,
                  'skipped' => 3,
                  _ => 0,
                },
            ],
          ),
    ];
  }
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

@immutable
class DoctorLook {
  const DoctorLook({required this.doctor, this.speciality, required this.at});
  final String doctor;
  final String? speciality;
  final DateTime at;
}

// ---------------------------------------------------------------------------------------------------------- service

abstract class FollowupsService {
  // the doctor's side
  Future<MAnswer<List<WatchItem>>> watch();
  Future<MAnswer<List<DoctorLetter>>> letters();
  Future<MAnswer<DoctorLetter>> draft(String visit, LetterKind kind, String to);
  Future<MAnswer<DoctorLetter>> fill(String letter, String key, String text);
  Future<MAnswer<DoctorLetter>> sign(String letter);
  Future<MAnswer<bool>> delete(String letter);
  Future<MAnswer<PatientPage>> page(String key);

  // the patient's side
  Future<MAnswer<List<DoctorLetter>>> myLetters(String? person);
  Future<MAnswer<bool>> opened(String letter);
  Future<MAnswer<List<DoctorLook>>> looks(String? person);
}

String _wire(LetterKind k) => k.name;

class SupabaseFollowupsService implements FollowupsService {
  SupabaseFollowupsService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions).
  SupabaseFollowupsService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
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

  List<DoctorLetter> _letters(Object? r) => [for (final x in (r is List ? r : const [])) ?DoctorLetter.from(x)];

  @override
  Future<MAnswer<List<WatchItem>>> watch() => _call('doctor_watch', null, (r) {
    if (r is! List) return null;
    return [
      for (final x in r)
        if (x is Map) WatchItem.from(x.cast()),
    ];
  });

  @override
  Future<MAnswer<List<DoctorLetter>>> letters() => _call('doctor_letters', null, (r) => r is List ? _letters(r) : null);

  @override
  Future<MAnswer<DoctorLetter>> draft(String visit, LetterKind kind, String to) =>
      _call('letter_draft', {'p_visit': visit, 'p_kind': _wire(kind), 'p_to': to}, DoctorLetter.from);

  @override
  Future<MAnswer<DoctorLetter>> fill(String letter, String key, String text) =>
      _call('letter_fill', {'p_letter': letter, 'p_key': key, 'p_text': text}, DoctorLetter.from);

  @override
  Future<MAnswer<DoctorLetter>> sign(String letter) => _call('letter_sign', {'p_letter': letter}, DoctorLetter.from);

  @override
  Future<MAnswer<bool>> delete(String letter) => _call('letter_delete', {'p_letter': letter}, (_) => true);

  @override
  Future<MAnswer<PatientPage>> page(String key) => _call('doctor_patient_page', {'p_key': key}, PatientPage.from);

  @override
  Future<MAnswer<List<DoctorLetter>>> myLetters(String? person) =>
      _call('my_letters', {'p_person': person}, (r) => r is List ? _letters(r) : null);

  @override
  Future<MAnswer<bool>> opened(String letter) => _call('letter_opened', {'p_letter': letter}, (_) => true);

  @override
  Future<MAnswer<List<DoctorLook>>> looks(String? person) => _call('my_doctor_looks', {'p_person': person}, (r) {
    if (r is! List) return null;
    return [
      for (final x in r)
        if (x is Map)
          DoctorLook(doctor: '${x['doctor']}', speciality: _s(x['speciality']), at: _at(x['at']) ?? clock.now()),
    ];
  });
}

/// The atlas's and the tests' stand-in, keeping the server's rules: a letter's blanks are only its kind's, signing
/// waits for each, a signed letter never changes; the patient reads only signed letters about whoever is open.
class MemoryFollowupsService implements FollowupsService {
  MemoryFollowupsService({
    List<WatchItem>? watch,
    List<DoctorLetter>? letters,
    Map<String, PatientPage>? pages,
    List<DoctorLook>? looks,
    Map<String, DoctorLetter>? seen,
    this.offline = false,
  }) : _seen = seen ?? {},
       _watch = watch ?? const [],
       _letters = letters ?? [],
       _pages = pages ?? {},
       _looks = looks ?? [];

  /// The visits she has seen, each as a letter's facts would start (the server writes them from the visit).
  final Map<String, DoctorLetter> _seen;
  final List<WatchItem> _watch;
  final List<DoctorLetter> _letters;
  final Map<String, PatientPage> _pages;
  final List<DoctorLook> _looks;
  bool offline;

  /// Each call by its server function's name, in order (the journeys check what reached the server).
  final calls = <String>[];

  Future<MAnswer<T>> _go<T>(String fn, MAnswer<T> Function() run) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return run();
  }

  int _find(String id) => _letters.indexWhere((l) => l.id == id);

  @override
  Future<MAnswer<List<WatchItem>>> watch() => _go('doctor_watch', () => MAnswer.ok(List.of(_watch)));

  @override
  Future<MAnswer<List<DoctorLetter>>> letters() => _go('doctor_letters', () {
    final all = List.of(_letters)
      ..sort((a, b) {
        if (a.signed != b.signed) return a.signed ? 1 : -1;
        return b.createdAt.compareTo(a.createdAt);
      });
    return MAnswer.ok(all);
  });

  @override
  Future<MAnswer<DoctorLetter>> draft(String visit, LetterKind kind, String to) => _go('letter_draft', () {
    final t = to.trim();
    if (t.length < 2 || t.length > 120) return const MAnswer.no('field_invalid');
    final like = _seen[visit];
    if (like == null) return const MAnswer.no('not_seen');
    if (_letters.where((l) => l.visitId == visit).length >= 5) return const MAnswer.no('too_many');
    final l = DoctorLetter(
      id: 'letter-${_letters.length + 1}',
      kind: kind,
      to: t,
      lines: kind == LetterKind.referral ? like.lines : [like.lines.first],
      blanks: const {},
      needs: kind == LetterKind.referral ? const ['reason'] : const ['fit_from', 'restrictions'],
      createdAt: clock.now(),
      visitId: visit,
      visitDay: like.visitDay,
      token: like.token,
      aboutName: like.aboutName,
      aboutAge: like.aboutAge,
      aboutKey: like.aboutKey,
      doctorName: like.doctorName,
      speciality: like.speciality,
      council: like.council,
      registration: like.registration,
      placeName: like.placeName,
      placeCity: like.placeCity,
    );
    _letters.add(l);
    return MAnswer.ok(l);
  });

  @override
  Future<MAnswer<DoctorLetter>> fill(String letter, String key, String text) => _go('letter_fill', () {
    final i = _find(letter);
    if (i < 0) return const MAnswer.no('not_found');
    final l = _letters[i];
    if (l.signed) return const MAnswer.no('letter_signed');
    final w = text.trim();
    if (!l.needs.contains(key) || w.length < 2 || w.length > 300) return const MAnswer.no('field_invalid');
    return MAnswer.ok(_letters[i] = l.copyWith(blanks: {...l.blanks, key: w}));
  });

  @override
  Future<MAnswer<DoctorLetter>> sign(String letter) => _go('letter_sign', () {
    final i = _find(letter);
    if (i < 0) return const MAnswer.no('not_found');
    final l = _letters[i];
    if (l.signed) return const MAnswer.no('letter_signed');
    if (l.open.isNotEmpty) return const MAnswer.no('blanks_open');
    return MAnswer.ok(_letters[i] = l.copyWith(signedAt: clock.now()));
  });

  @override
  Future<MAnswer<bool>> delete(String letter) => _go('letter_delete', () {
    final i = _find(letter);
    if (i < 0) return const MAnswer.no('not_found');
    if (_letters[i].signed) return const MAnswer.no('letter_signed');
    _letters.removeAt(i);
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<PatientPage>> page(String key) => _go('doctor_patient_page', () {
    final p = _pages[key];
    if (p == null) return const MAnswer.no('not_your_patient');
    _looks.insert(0, DoctorLook(doctor: _letters.firstOrNull?.doctorName ?? 'Your doctor', at: clock.now()));
    return MAnswer.ok(p);
  });

  @override
  Future<MAnswer<List<DoctorLetter>>> myLetters(String? person) => _go('my_letters', () {
    return MAnswer.ok([
      for (final l in _letters.reversed)
        if (l.signed && (person == null ? l.forSelf : l.personId == person)) l,
    ]);
  });

  @override
  Future<MAnswer<bool>> opened(String letter) => _go('letter_opened', () {
    final i = _find(letter);
    if (i < 0 || !_letters[i].signed) return const MAnswer.no('not_found');
    _letters[i] = _letters[i].copyWith(openedAt: _letters[i].openedAt ?? clock.now());
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<List<DoctorLook>>> looks(String? person) => _go('my_doctor_looks', () => MAnswer.ok(List.of(_looks)));
}

final followupsServiceProvider = Provider<FollowupsService>(
  (ref) => SupabaseFollowupsService(ref.read(supabaseProvider)),
);

/// The atlas's sample: Dr Anjali Mehta's follow-ups and letters, Priya Sharma's page and her own letters.
MemoryFollowupsService sampleFollowups({bool quiet = false, bool none = false}) {
  final now = clock.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime ago(int d) => today.subtract(Duration(days: d));
  const doctor = (
    name: 'Anjali Mehta',
    speciality: 'General medicine',
    council: 'Gujarat Medical Council',
    registration: 'G-24518',
    place: 'Mehta Clinic',
    city: 'Ahmedabad',
  );
  DoctorLetter letter(
    String id,
    LetterKind kind,
    String to, {
    required String name,
    required int age,
    required String key,
    required int day,
    required List<LetterLine> lines,
    Map<String, String> blanks = const {},
    bool signed = false,
  }) => DoctorLetter(
    id: id,
    kind: kind,
    to: to,
    lines: lines,
    blanks: blanks,
    needs: kind == LetterKind.referral ? const ['reason'] : const ['fit_from', 'restrictions'],
    signedAt: signed ? now.subtract(const Duration(hours: 2)) : null,
    createdAt: now.subtract(Duration(days: day)),
    visitId: 'visit-$id',
    visitDay: ago(day),
    token: 4,
    aboutName: name,
    aboutAge: age,
    aboutKey: key,
    doctorName: doctor.name,
    speciality: doctor.speciality,
    council: doctor.council,
    registration: doctor.registration,
    placeName: doctor.place,
    placeCity: doctor.city,
  );
  String seenOn(String who, int d) {
    final day = ago(d);
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', //
      'November', 'December',
    ];
    return 'I saw $who on ${day.day} ${months[day.month - 1]} ${day.year} at ${doctor.place}, ${doctor.city}.';
  }

  final priya = letter(
    'priya-ref',
    LetterKind.referral,
    'Dr Suresh Iyer, Shalby Hospital, Ahmedabad',
    name: 'Priya Sharma',
    age: 22,
    key: 'priya',
    day: 1,
    lines: [
      (text: seenOn('Priya Sharma, 22', 1), source: LetterSource.visit),
      (text: 'In their words when they booked: “Tired for two weeks”', source: LetterSource.booking),
      (text: 'Medicines I prescribed that day: Ferrous sulphate 200 mg tablet.', source: LetterSource.prescription),
      (text: 'Tests I asked for: CBC, Ferritin.', source: LetterSource.prescription),
    ],
  );
  final arjun = letter(
    'arjun-fit',
    LetterKind.fitness,
    'For his employer',
    name: 'Arjun Nair',
    age: 38,
    key: 'arjun',
    day: 3,
    lines: [(text: seenOn('Arjun Nair, 38', 3), source: LetterSource.visit)],
    blanks: const {'fit_from': 'Monday, 4 January 2027', 'restrictions': 'None'},
    signed: true,
  );
  return MemoryFollowupsService(
    seen: {priya.visitId: priya, arjun.visitId: arjun},
    watch: [
      if (!quiet)
        WatchItem(
          key: 'meera',
          visitId: 'v-meera',
          name: 'Meera Joshi',
          age: 29,
          visitDay: ago(1),
          askedOn: today,
          answer: CheckAnswer.worse,
          answeredAt: now.subtract(const Duration(hours: 2)),
        ),
      WatchItem(
        key: 'arjun',
        visitId: 'v-arjun',
        name: 'Arjun Nair',
        age: 38,
        visitDay: ago(4),
        askedOn: ago(3),
        answer: CheckAnswer.same,
        answeredAt: ago(3).add(const Duration(hours: 9)),
      ),
      WatchItem(
        key: 'priya',
        visitId: 'v-priya',
        name: 'Priya Sharma',
        age: 22,
        visitDay: ago(6),
        askedOn: ago(5),
        answer: CheckAnswer.better,
        answeredAt: ago(5).add(const Duration(hours: 8)),
      ),
      WatchItem(
        key: 'farida',
        visitId: 'v-farida',
        name: 'Farida Begum',
        age: 52,
        visitDay: ago(2),
        askedOn: ago(1),
        answer: CheckAnswer.none,
      ),
    ],
    letters: none ? [] : [priya, arjun],
    pages: {
      'priya': PatientPage(
        key: 'priya',
        name: 'Priya Sharma',
        age: 22,
        since: ago(40),
        card: (allergies: const ['Penicillin'], conditions: const []),
        cardDay: ago(1),
        visits: [
          PageVisit(
            id: 'visit-priya-ref',
            day: ago(1),
            token: 4,
            status: 'done',
            reason: 'Tired for two weeks',
            signedAt: ago(1).add(const Duration(hours: 11)),
            medicines: const ['Ferrous sulphate 200 mg tablet'],
            tests: const ['CBC', 'Ferritin'],
            reviewDays: 21,
          ),
          PageVisit(
            id: 'visit-priya-old',
            day: ago(40),
            token: 9,
            status: 'done',
            signedAt: ago(40).add(const Duration(hours: 11)),
            medicines: const ['ORS sachet'],
            checkin: CheckAnswer.better,
            answeredAt: ago(39).add(const Duration(hours: 8)),
          ),
        ],
        dosesDue: 2,
        dosesTaken: 1,
        doses: [(day: ago(1), slot: 'night', status: 'taken'), (day: today, slot: 'night', status: 'open')],
        reports: [
          PageReport(
            id: 'report-priya',
            lab: 'Sterling Lab',
            signedAt: now.subtract(const Duration(hours: 2)),
            signer: 'Dr Neha Shah, MD (Pathology)',
            results: [
              LabResult(
                id: 'r1',
                lineId: 'l1',
                name: 'Haemoglobin',
                value: '10.9',
                unit: 'g/dL',
                range: '12.0–15.5',
                flag: 'L',
                at: now,
              ),
              LabResult(
                id: 'r2',
                lineId: 'l2',
                name: 'Ferritin',
                value: '9',
                unit: 'ng/mL',
                range: '15–150',
                flag: 'L',
                at: now,
              ),
            ],
          ),
        ],
      ),
    },
    looks: [
      DoctorLook(doctor: 'Anjali Mehta', speciality: 'General medicine', at: now.subtract(const Duration(hours: 3))),
    ],
  );
}
