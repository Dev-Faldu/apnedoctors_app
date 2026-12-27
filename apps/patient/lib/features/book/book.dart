import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/backend/kept_reads.dart';
import '../pro/practice.dart' show HoursRange, clock12, myPracticeFrom;
import 'messages.dart';

export 'messages.dart';

/// The care journey, as the canvas has it (docs/product/specs/book.md: FC, BK, VD, CR, PT): which kind of doctor,
/// places near you with their live wait, the place, the doctor, who it's for, a token (your place in line), the visit
/// day (check in with the desk code, your place live, your turn), your care, and the doctor's Today. The rules are the
/// server's (migration 20261201120000_find_and_book).

// ---------------------------------------------------------------------------------------------------------------------
// time in India

/// India time for a moment: the same instant shifted by +5:30, read with .hour, .day and so on (no DST in India).
DateTime ist(DateTime t) => t.toUtc().add(const Duration(hours: 5, minutes: 30));

/// An India day (its date at midnight, UTC-flagged so nothing shifts it).
DateTime istDay(DateTime t) {
  final i = ist(t);
  return DateTime.utc(i.year, i.month, i.day);
}

/// "2026-12-03", how the server names a day.
String dayKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

DateTime? _time(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
String? _text(Object? raw) => raw is String && raw.trim().isNotEmpty ? raw : null;
int? _int(Object? raw) => raw is int ? raw : (raw is num ? raw.toInt() : null);
double? _num(Object? raw) => raw is num ? raw.toDouble() : null;
List<String> _texts(Object? raw) => [for (final l in (raw is List ? raw : const [])) ?(l is String ? l : null)];
int? _minutes(Object? raw) {
  if (raw is! String) return null;
  final m = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])').firstMatch(raw);
  return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
}

/// Kilometres between two points (haversine). Worked out on the phone: the person's location never leaves it (FC-03).
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

// ---------------------------------------------------------------------------------------------------------------------
// kinds of doctor

/// The kinds of doctor, in plain words (FC-01). The line says what each is for, never what anyone has. A doctor should
/// look these over before launch (open question in memory).
enum Department {
  general('general', 'General medicine', 'Fever, cough, body ache and most everyday problems.'),
  children('children', 'Children', 'Babies and children.'),
  women('women', 'Women’s health', 'Periods, pregnancy and women’s health.'),
  skin('skin', 'Skin', 'Skin, hair and nails.'),
  bones('bones', 'Bones and joints', 'Bones, joints, back and sprains.'),
  eyes('eyes', 'Eyes', 'Eyes and sight.'),
  ent('ent', 'Ear, nose, throat', 'Ears, nose and throat.'),
  teeth('teeth', 'Teeth', 'Teeth and gums.'),
  mind('mind', 'Mind', 'Stress, mood, sleep and worries.'),
  other('other', 'Other specialists', 'When a doctor has sent you to one.');

  const Department(this.key, this.label, this.line);
  final String key;
  final String label;
  final String line;

  static Department? of(Object? raw) {
    for (final d in values) {
      if (d.key == raw) return d;
    }
    return null;
  }
}

/// What was typed as plain words, without the ones that say nothing about where to go ("and", "the", "since").
List<String> typedWords(String typed) => [
  for (final w in typed.toLowerCase().split(RegExp(r'[^a-z]+')))
    if (w.length >= 3 && !_filler.contains(w)) w,
];

const _filler = {
  'and',
  'the',
  'for',
  'with',
  'have',
  'has',
  'had',
  'since',
  'from',
  'very',
  'not',
  'but',
  'her',
  'his',
  'its',
  'was',
  'are',
  'got',
  'get',
  'some',
  'lot',
  'bit',
  'day',
  'days',
  'week',
  'weeks',
  'feel',
  'feeling',
  'like',
  'also',
  'too',
  'all',
  'any',
  'can',
  'cant',
  'dont',
  'what',
  'when',
  'how',
  'this',
  'that',
  'there',
  'want',
  'need',
  'lately',
};

/// A kind's own words, and the everyday words people use for it (ours, never a condition's name).
Set<String> kindWords(Department d) => {
  for (final w in '${d.label} ${d.line}'.toLowerCase().split(RegExp(r'[^a-z]+')))
    if (w.length >= 3 && !_filler.contains(w)) ...{w, if (w.endsWith('s')) w.substring(0, w.length - 1)},
  ...?_everyday[d],
};

const _everyday = {
  Department.general: {'cold', 'cough', 'temperature', 'headache', 'tired', 'vomiting', 'loose'},
  Department.skin: {'rash', 'itch', 'itching', 'acne', 'pimple', 'pimples', 'hair'},
  Department.mind: {
    'anxious',
    'anxiety',
    'panic',
    'sad',
    'low',
    'stressed',
    'lonely',
    'overthinking',
    'worried',
    'worry',
    'mood',
    'sleep',
    'angry',
    'anger',
    'focus',
  },
  Department.women: {'period', 'pregnant', 'pregnancy', 'breast', 'vaginal'},
  Department.eyes: {'eye', 'vision', 'blurry'},
  Department.teeth: {'tooth', 'toothache', 'gum'},
  Department.ent: {'ear', 'throat', 'nose', 'sinus'},
  Department.bones: {'bone', 'joint', 'knee', 'back', 'sprain', 'shoulder'},
  Department.children: {'baby', 'child', 'kid', 'son', 'daughter'},
};

bool _fits(Set<String> kind, String w) =>
    kind.contains(w) || (w.length > 3 && w.endsWith('s') && kind.contains(w.substring(0, w.length - 1)));

/// F3-01, T4: the kinds of doctor that fit what was typed, from our own words only (never a diagnosis); when more than
/// one fits, general medicine first. Nothing meaningful typed: none.
List<Department> kindsTyped(String typed, [Iterable<Department> from = Department.values]) {
  final words = typedWords(typed);
  if (words.isEmpty) return const [];
  final out = [
    for (final d in from)
      if (words.any((w) => _fits(kindWords(d), w))) d,
  ];
  out.sort((a, b) => (a == Department.general ? 0 : 1) - (b == Department.general ? 0 : 1));
  return out;
}

/// F3-03: a private topic, for which a woman doctor is offered.
bool privateWords(String typed) => typedWords(typed).any(
  const {
    'period',
    'periods',
    'pregnant',
    'pregnancy',
    'breast',
    'vaginal',
    'sex',
    'sexual',
    'private',
    'discharge',
    'contraception',
  }.contains,
);

/// A kind of doctor with how many doctors there are, and how many are still in today.
@immutable
class DepartmentCount {
  const DepartmentCount(this.department, {this.doctors = 0, this.today = 0});
  final Department department;
  final int doctors;
  final int today;
}

List<DepartmentCount> departmentsFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && Department.of(r['key']) != null)
      DepartmentCount(Department.of(r['key'])!, doctors: _int(r['doctors']) ?? 0, today: _int(r['today']) ?? 0),
];

/// What a place can have on site (BK-01).
enum Facility {
  lab('lab', 'Lab'),
  pharmacy('pharmacy', 'Pharmacy'),
  xray('xray', 'X-ray'),
  parking('parking', 'Parking'),
  wheelchair('wheelchair', 'Wheelchair access'),
  emergency('emergency', 'Emergency 24 hours');

  const Facility(this.key, this.label);
  final String key;
  final String label;

  static Facility? of(Object? raw) {
    for (final f in values) {
      if (f.key == raw) return f;
    }
    return null;
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// doctors and places

/// A doctor's queue today.
@immutable
class DoctorToday {
  const DoctorToday({
    this.nowSeeing,
    this.waiting = 0,
    this.waitMinutes = 0,
    this.inToday = false,
    this.inFrom,
    this.inTill,
    this.seen = 0,
    this.booked = 0,
    this.note,
  });
  final int? nowSeeing;
  final int waiting;
  final int waitMinutes;

  /// Their last time today hasn't ended.
  final bool inToday;

  /// Minutes after midnight their day starts (F2-01), or null when they're closed today.
  final int? inFrom;

  /// Minutes after midnight their day ends, or null when they're closed today.
  final int? inTill;

  /// What the doctor said about the queue (V6-01, V6-02): stepped out, or an emergency came in.
  final QueueNote? note;

  /// F2-01: nobody seen yet and their day hasn't started at [now] (India's wall clock minutes): "Starts at 10:00".
  bool notStarted(DateTime now) {
    final from = inFrom;
    if (from == null || nowSeeing != null) return false;
    final india = now.toUtc().add(const Duration(hours: 5, minutes: 30));
    return india.hour * 60 + india.minute < from;
  }

  final int seen;
  final int booked;
}

DoctorToday _today(Object? r) => r is Map
    ? DoctorToday(
        nowSeeing: _int(r['now_seeing']),
        waiting: _int(r['waiting']) ?? 0,
        waitMinutes: _int(r['wait_minutes']) ?? 0,
        inToday: r['in_today'] == true,
        inFrom: _minutes(r['in_from']),
        inTill: _minutes(r['in_till']),
        seen: _int(r['seen']) ?? 0,
        booked: _int(r['booked']) ?? 0,
        note: queueNoteFrom(r['note']),
      )
    : const DoctorToday();

/// What a doctor said about their queue (V6-01, V6-02), as everyone waiting reads it. Nothing about an emergency
/// itself is ever said.
enum QueueNoteKind { steppedOut, emergency }

@immutable
class QueueNote {
  const QueueNote(this.kind, this.at);
  final QueueNoteKind kind;
  final DateTime at;
}

QueueNote? queueNoteFrom(Object? r) {
  if (r is! Map) return null;
  final at = _time(r['at']);
  final kind = switch (r['note']) {
    'stepped_out' => QueueNoteKind.steppedOut,
    'emergency' => QueueNoteKind.emergency,
    _ => null,
  };
  return at == null || kind == null ? null : QueueNote(kind, at);
}

/// A token: a doctor's numbered time.
@immutable
class TokenTime {
  const TokenTime(this.token, this.at, {this.free = true});
  final int token;
  final DateTime at;
  final bool free;
}

TokenTime? _token(Object? r) => r is Map && _int(r['token']) != null && _time(r['at']) != null
    ? TokenTime(_int(r['token'])!, _time(r['at'])!, free: r['free'] != false)
    : null;

/// A bookable doctor, as a row in a place.
@immutable
class DoctorRow {
  const DoctorRow({
    required this.id,
    required this.fullName,
    this.speciality,
    this.department = Department.general,
    required this.feeRupees,
    this.languages = const [],
    this.visitMinutes = 15,
    this.woman = false,
    this.since,
    this.online = false,
    this.pausedUntil,
    this.today = const DoctorToday(),
    this.nextFree,
  });
  final String id;
  final String fullName;
  final String? speciality;
  final Department department;
  final int feeRupees;
  final List<String> languages;
  final int visitMinutes;
  final bool woman;

  /// The year they registered (years seeing patients come from it).
  final int? since;
  final bool online;
  final DateTime? pausedUntil;
  final DoctorToday today;
  final TokenTime? nextFree;
}

DoctorRow? _doctorRow(Object? r) {
  if (r is! Map || r['id'] is! String || r['full_name'] is! String || _int(r['fee_rupees']) == null) return null;
  return DoctorRow(
    id: r['id'] as String,
    fullName: r['full_name'] as String,
    speciality: _text(r['speciality']),
    department: Department.of(r['department']) ?? Department.other,
    feeRupees: _int(r['fee_rupees'])!,
    languages: _texts(r['languages']),
    visitMinutes: _int(r['visit_minutes']) ?? 15,
    woman: r['woman'] == true,
    since: _int(r['since']),
    online: r['online'] == true,
    pausedUntil: _time(r['paused_until']),
    today: _today(r['today']),
    nextFree: _token(r['next_free']),
  );
}

/// A place's address and location.
@immutable
class PlaceInfo {
  const PlaceInfo({
    required this.id,
    required this.name,
    this.kind = 'clinic',
    this.address = '',
    this.city = '',
    this.pincode = '',
    this.lat,
    this.lng,
    this.facilities = const [],
  });
  final String id;
  final String name;
  final String kind;
  final String address;
  final String city;
  final String pincode;
  final double? lat;
  final double? lng;
  final List<Facility> facilities;

  String get where => [address, city, pincode].where((s) => s.isNotEmpty).join(', ');

  /// A maps link for directions: the location when the doctor set it, else the address.
  Uri get directions => lat != null && lng != null
      ? Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng')
      : Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$name, $where'});

  double? kmFrom(Here? here) =>
      here == null || lat == null || lng == null ? null : distanceKm(here.lat, here.lng, lat!, lng!);
}

PlaceInfo? _placeInfo(Object? r) => r is Map && r['id'] is String && r['name'] is String
    ? PlaceInfo(
        id: r['id'] as String,
        name: r['name'] as String,
        kind: _text(r['kind']) ?? 'clinic',
        address: _text(r['address']) ?? '',
        city: _text(r['city']) ?? '',
        pincode: _text(r['pincode']) ?? '',
        lat: _num(r['lat']),
        lng: _num(r['lng']),
        facilities: [for (final f in (r['facilities'] is List ? r['facilities'] as List : const [])) ?Facility.of(f)],
      )
    : null;

/// A place with its bookable doctors (FC-04, BK-01).
@immutable
class Place {
  const Place(this.info, this.doctors);
  final PlaceInfo info;
  final List<DoctorRow> doctors;

  List<DoctorRow> get inToday => [
    for (final d in doctors)
      if (d.today.inToday) d,
  ];
  bool get openNow => inToday.isNotEmpty;

  /// Minutes after midnight the last doctor in today leaves.
  int? get openTill =>
      inToday.map((d) => d.today.inTill).whereType<int>().fold<int?>(null, (a, b) => a == null || b > a ? b : a);

  /// The doctor in today with the shortest wait (BK-01: "~18 min wait right now").
  DoctorRow? get shortest {
    final open = [...inToday]..sort((a, b) => a.today.waitMinutes.compareTo(b.today.waitMinutes));
    return open.isEmpty ? null : open.first;
  }

  int get feeMin => doctors.map((d) => d.feeRupees).fold(1 << 30, math.min);
  int get feeMax => doctors.map((d) => d.feeRupees).fold(0, math.max);

  /// The soonest free token here.
  TokenTime? get nextFree {
    TokenTime? best;
    for (final d in doctors) {
      final t = d.nextFree;
      if (t != null && (best == null || t.at.isBefore(best.at))) best = t;
    }
    return best;
  }

  Set<String> get languages => {for (final d in doctors) ...d.languages};
  bool get womanDoctor => doctors.any((d) => d.woman);
}

Place? _place(Object? r) {
  final info = _placeInfo(r);
  if (info == null || r is! Map) return null;
  return Place(info, [for (final d in (r['doctors'] is List ? r['doctors'] as List : const [])) ?_doctorRow(d)]);
}

/// Reads `find_places()`. Pure; a row it can't read is left out.
List<Place> placesFrom(Object? raw) => [for (final r in (raw is List ? raw : const [])) ?_place(r)];

/// Reads `place_page()`; null when nobody there can be booked.
Place? placeFrom(Object? raw) => _place(raw);

/// A place the code on its desk or poster found (V4, G18; `place_lookup`): its name and address, and how many of its
/// doctors can be booked in the app.
@immutable
class CodePlace {
  const CodePlace({required this.id, required this.name, required this.address, required this.city, this.doctors = 0});
  final String id;
  final String name;
  final String address;
  final String city;
  final int doctors;
}

/// What a code turned out to be, as the server read it (PC-01–PC-05).
sealed class CodeLookup {
  const CodeLookup();
}

class CodeFound extends CodeLookup {
  const CodeFound(this.place);
  final CodePlace place;
}

/// One character off exactly one place's code: offered with the place, never taken without a yes (PC-02).
class CodeNear extends CodeLookup {
  const CodeNear(this.place, this.code, this.at);
  final CodePlace place;

  /// The place's own code, and where it differs from what was typed.
  final String code;
  final int at;
}

class CodeNone extends CodeLookup {
  const CodeNone();
}

/// Five codes in a row matched nothing: a wait before the next try (PC-04).
class CodeWait extends CodeLookup {
  const CodeWait(this.seconds);
  final int seconds;
}

CodePlace? _codePlace(Object? r) => r is Map && r['id'] is String
    ? CodePlace(
        id: r['id'] as String,
        name: '${r['name'] ?? ''}',
        address: '${r['address'] ?? ''}',
        city: '${r['city'] ?? ''}',
        doctors: _int(r['doctors']) ?? 0,
      )
    : null;

/// The server's answer to `place_lookup`, read as it sends it; anything it doesn't recognise matches nothing.
CodeLookup codeLookupFrom(Object? raw) {
  if (raw is! Map) return const CodeNone();
  final place = _codePlace(raw['place']);
  return switch (raw['kind']) {
    'found' when place != null => CodeFound(place),
    'near' when place != null && raw['code'] is String && _int(raw['at']) != null => CodeNear(
      place,
      raw['code'] as String,
      _int(raw['at'])!,
    ),
    'wait' => CodeWait(_int(raw['seconds']) ?? 60),
    _ => const CodeNone(),
  };
}

/// X5: how far behind the doctor is running for this token, in about-five-minute steps: the turn the live queue works
/// out against the token's own time, once it's 20 minutes or more and the token is still to come. Null otherwise.
int? doctorLateBy(Visit v, QueueLive live) {
  if (v.status != VisitStatus.booked && v.status != VisitStatus.checkedIn) return null;
  final m = live.turnAt.difference(v.startsAt).inMinutes;
  return m >= 20 ? (m / 5).round() * 5 : null;
}

/// A doctor this person can save a question for (READY, `my_questions`): one with a visit for them, and its next.
@immutable
class AskDoctor {
  const AskDoctor({required this.id, required this.name, this.next});
  final String id;
  final String name;

  /// Their next visit still to come, or null.
  final DateTime? next;
}

/// A question saved for the doctor's brief, as typed; asked once a visit with that doctor is seen after it.
@immutable
class SavedQuestion {
  const SavedQuestion({
    required this.id,
    required this.doctorId,
    required this.doctor,
    required this.text,
    required this.at,
    this.askedAt,
  });
  final String id;
  final String doctorId;
  final String doctor;
  final String text;
  final DateTime at;
  final DateTime? askedAt;
}

@immutable
class QuestionsView {
  const QuestionsView({this.doctors = const [], this.questions = const []});
  final List<AskDoctor> doctors;

  /// Newest first.
  final List<SavedQuestion> questions;
}

/// `my_questions` as the server sends it; a row it can't read is left out.
QuestionsView questionsFrom(Object? raw) {
  if (raw is! Map) return const QuestionsView();
  final ds = raw['doctors'], qs = raw['questions'];
  return QuestionsView(
    doctors: [
      if (ds is List)
        for (final d in ds)
          if (d is Map && d['id'] is String && d['name'] is String)
            AskDoctor(id: d['id'] as String, name: d['name'] as String, next: _time(d['next'])),
    ],
    questions: [
      if (qs is List)
        for (final q in qs)
          if (q is Map &&
              q['id'] is String &&
              q['doctor_id'] is String &&
              _text(q['text']) != null &&
              _time(q['at']) != null)
            SavedQuestion(
              id: q['id'] as String,
              doctorId: q['doctor_id'] as String,
              doctor: _text(q['doctor']) ?? '',
              text: q['text'] as String,
              at: _time(q['at'])!,
              askedAt: _time(q['asked_at']),
            ),
    ],
  );
}

/// One doctor's page (BK-02).
@immutable
class DoctorProfile {
  const DoctorProfile({
    required this.row,
    this.council,
    this.registrationNumber,
    this.own = false,
    this.about,
    this.room,
    this.followUpDays = 0,
    required this.place,
    this.hours = const [],
  });
  final DoctorRow row;
  final String? council;
  final String? registrationNumber;
  final bool own;
  final String? about;
  final String? room;
  final int followUpDays;
  final PlaceInfo place;
  final List<HoursRange> hours;

  String get id => row.id;
  String get fullName => row.fullName;
}

/// Reads `doctor_page()`; null when the doctor can't be booked.
DoctorProfile? doctorFrom(Object? raw) {
  final row = _doctorRow(raw);
  if (row == null || raw is! Map) return null;
  final place = _placeInfo(raw['place']);
  if (place == null) return null;
  return DoctorProfile(
    row: row,
    council: _text(raw['council']),
    registrationNumber: _text(raw['registration_number']),
    own: raw['own'] == true,
    about: _text(raw['about']),
    room: _text(raw['room']),
    followUpDays: _int(raw['follow_up_days']) ?? 0,
    place: place,
    hours: myPracticeFrom({'hours': raw['hours']}).hours,
  );
}

/// Reads `doctor_tokens()`, by token.
List<TokenTime> tokensFrom(Object? raw) =>
    [for (final t in (raw is List ? raw : const [])) ?_token(t)]..sort((a, b) => a.token.compareTo(b.token));

// ---------------------------------------------------------------------------------------------------------------------
// people I manage

const relations = ['mother', 'father', 'grandmother', 'grandfather', 'child', 'partner', 'sibling', 'other'];

String relationLabel(String r) => switch (r) {
  'mother' => 'Mother',
  'father' => 'Father',
  'grandmother' => 'Grandmother',
  'grandfather' => 'Grandfather',
  'child' => 'Child',
  'partner' => 'Partner',
  'sibling' => 'Brother or sister',
  _ => 'Someone else',
};

@immutable
class Person {
  const Person({required this.id, required this.name, required this.relation, required this.birthYear, this.age});
  final String id;
  final String name;
  final String relation;
  final int birthYear;
  final int? age;
}

Person? personFrom(Object? r) => r is Map && r['id'] is String && r['name'] is String && _int(r['birth_year']) != null
    ? Person(
        id: r['id'] as String,
        name: r['name'] as String,
        relation: _text(r['relation']) ?? 'other',
        birthYear: _int(r['birth_year'])!,
        age: _int(r['age']),
      )
    : null;

List<Person> peopleFrom(Object? raw) => [for (final r in (raw is List ? raw : const [])) ?personFrom(r)];

// ---------------------------------------------------------------------------------------------------------------------
// visits

enum VisitStatus {
  booked,
  checkedIn,
  called,
  inRoom,
  done,
  missed,
  cancelled;

  String get wire => switch (this) {
    checkedIn => 'checked_in',
    inRoom => 'in_room',
    _ => name,
  };

  static VisitStatus? of(Object? raw) {
    for (final s in values) {
      if (s.wire == raw) return s;
    }
    return null;
  }

  /// Still to happen (or happening).
  bool get open => this == booked || this == checkedIn || this == called || this == inRoom;
}

/// A bead on the day's string: one token and where it stands.
enum BeadState { seen, now, waiting, you, gone }

@immutable
class Bead {
  const Bead(this.token, this.state);
  final int token;
  final BeadState state;
}

/// Where a visit stands in line today (VD-03).
@immutable
class QueueLive {
  const QueueLive({
    this.nowSeeing,
    required this.ahead,
    required this.waitMinutes,
    required this.turnAt,
    required this.beThereBy,
    required this.asOf,
    this.beads = const [],
    this.note,
  });
  final int? nowSeeing;
  final int ahead;
  final int waitMinutes;
  final DateTime turnAt;
  final DateTime beThereBy;
  final DateTime asOf;
  final List<Bead> beads;

  /// The doctor stepped out, or an emergency came in (V6-01, V6-02).
  final QueueNote? note;
}

QueueLive? _live(Object? r) {
  if (r is! Map) return null;
  final turn = _time(r['turn_at']), by = _time(r['be_there_by']), asOf = _time(r['as_of']);
  if (turn == null || by == null || asOf == null) return null;
  return QueueLive(
    nowSeeing: _int(r['now_seeing']),
    ahead: _int(r['ahead']) ?? 0,
    waitMinutes: _int(r['wait_minutes']) ?? 0,
    turnAt: turn,
    beThereBy: by,
    asOf: asOf,
    note: queueNoteFrom(r['note']),
    beads: [
      for (final b in (r['beads'] is List ? r['beads'] as List : const []))
        if (b is Map && _int(b['token']) != null)
          Bead(
            _int(b['token'])!,
            BeadState.values.firstWhere((s) => s.name == b['state'], orElse: () => BeadState.waiting),
          ),
    ],
  );
}

/// The doctor of a visit.
@immutable
class VisitDoctor {
  const VisitDoctor({
    required this.id,
    required this.fullName,
    this.speciality,
    this.department,
    this.room,
    this.followUpDays = 0,
  });
  final String id;
  final String fullName;
  final String? speciality;
  final Department? department;
  final String? room;
  final int followUpDays;
}

/// A visit (a token) as the patient sees it.
@immutable
class Visit {
  const Visit({
    required this.id,
    required this.token,
    required this.startsAt,
    required this.endsAt,
    this.personId,
    this.forSelf = true,
    required this.visitorName,
    this.visitorAge,
    this.reason,
    required this.feeRupees,
    this.followUp = false,
    required this.status,
    this.cancelledBy,
    this.runningLate = false,
    required this.doctor,
    required this.place,
    this.live,
    this.inRoomAt,
    this.shared = false,
    this.shareDeclined = false,
    this.plan,
  });
  final String id;
  final int token;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? personId;
  final bool forSelf;
  final String visitorName;
  final int? visitorAge;
  final String? reason;
  final int feeRupees;
  final bool followUp;
  final VisitStatus status;
  final String? cancelledBy;
  final bool runningLate;
  final VisitDoctor doctor;
  final PlaceInfo place;
  final QueueLive? live;

  /// When the doctor started the consult (RM-01).
  final DateTime? inRoomAt;

  /// My card shared for today (SH-01), or "Not this time" said (SH-02).
  final bool shared;
  final bool shareDeclined;

  /// The doctor's prescription for this visit: null (none yet), 'draft' or 'signed' (PL-01, PL-02).
  final String? plan;

  /// The sharing ask still to answer (V5): checked in today, nothing said yet.
  bool get askToShare => status == VisitStatus.checkedIn && !shared && !shareDeclined;

  bool isToday(DateTime now) => istDay(startsAt) == istDay(now);

  /// Can still be moved or cancelled by the patient (CR-02).
  bool canCancel(DateTime now) =>
      (status == VisitStatus.booked || status == VisitStatus.checkedIn) && !istDay(startsAt).isBefore(istDay(now));
  bool canMove(DateTime now) => status == VisitStatus.booked && startsAt.isAfter(now);

  /// Still coming (Care's "next").
  bool upcoming(DateTime now) => status.open && !istDay(startsAt).isBefore(istDay(now));
}

Visit? visitFrom(Object? r) {
  if (r is! Map || r['id'] is! String || _int(r['token']) == null || _int(r['fee_rupees']) == null) return null;
  final starts = _time(r['starts_at']), ends = _time(r['ends_at']), status = VisitStatus.of(r['status']);
  final d = r['doctor'];
  final place = _placeInfo(r['place']);
  if (starts == null || ends == null || status == null || d is! Map || d['id'] is! String || place == null) {
    return null;
  }
  return Visit(
    id: r['id'] as String,
    token: _int(r['token'])!,
    startsAt: starts,
    endsAt: ends,
    personId: _text(r['person_id']),
    forSelf: r['for_self'] != false,
    visitorName: _text(r['visitor_name']) ?? '',
    visitorAge: _int(r['visitor_age']),
    reason: _text(r['reason']),
    feeRupees: _int(r['fee_rupees'])!,
    followUp: r['follow_up'] == true,
    status: status,
    cancelledBy: _text(r['cancelled_by']),
    runningLate: r['running_late'] == true,
    inRoomAt: _time(r['in_room_at']),
    shared: r['shared'] == true,
    shareDeclined: r['share_declined'] == true,
    plan: _text(r['plan']),
    doctor: VisitDoctor(
      id: d['id'] as String,
      fullName: _text(d['full_name']) ?? '',
      speciality: _text(d['speciality']),
      department: Department.of(d['department']),
      room: _text(d['room']),
      followUpDays: _int(d['follow_up_days']) ?? 0,
    ),
    place: place,
    live: _live(r['live']),
  );
}

/// Reads `my_visits()`, in the server's order (still to come first, soonest first; then the rest, newest first).
List<Visit> visitsFrom(Object? raw) => [for (final r in (raw is List ? raw : const [])) ?visitFrom(r)];

// ---------------------------------------------------------------------------------------------------------------------
// the doctor's day

@immutable
class DayVisit {
  const DayVisit({
    required this.id,
    required this.token,
    required this.startsAt,
    required this.endsAt,
    required this.visitorName,
    this.visitorAge,
    this.reason,
    required this.status,
    this.cancelledBy,
    this.runningLate = false,
    this.followUp = false,
    this.inRoomAt,
    this.calledAt,
    this.shared = false,
    this.plan,
  });
  final String id;
  final int token;
  final DateTime startsAt;
  final DateTime endsAt;
  final String visitorName;
  final int? visitorAge;
  final String? reason;
  final VisitStatus status;
  final String? cancelledBy;
  final bool runningLate;
  final bool followUp;
  final DateTime? inRoomAt;

  /// When the doctor called them in (their phone showed it was their turn).
  final DateTime? calledAt;

  /// Their card shared for today (SH-01).
  final bool shared;

  /// The prescription: null, 'draft' or 'signed'.
  final String? plan;

  DayVisit withStatus(VisitStatus s) => DayVisit(
    id: id,
    token: token,
    startsAt: startsAt,
    endsAt: endsAt,
    visitorName: visitorName,
    visitorAge: visitorAge,
    reason: reason,
    status: s,
    cancelledBy: cancelledBy,
    runningLate: runningLate,
    followUp: followUp,
    inRoomAt: s == VisitStatus.inRoom ? (inRoomAt ?? DateTime.now()) : inRoomAt,
    calledAt: s == VisitStatus.called ? (calledAt ?? DateTime.now()) : calledAt,
    shared: shared,
    plan: plan,
  );
}

@immutable
class MyDay {
  const MyDay({
    this.placeName = '',
    this.city = '',
    this.deskCode,
    this.pausedUntil,
    this.visitMinutes = 15,
    this.visits = const [],
    this.note,
  });
  final String placeName;
  final String city;
  final String? deskCode;
  final DateTime? pausedUntil;
  final int visitMinutes;
  final List<DayVisit> visits;

  /// What they told everyone waiting (V6-01, V6-02), while it holds.
  final QueueNote? note;

  MyDay copyWith({
    List<DayVisit>? visits,
    DateTime? pausedUntil,
    bool clearPause = false,
    QueueNote? note,
    bool clearNote = false,
  }) => MyDay(
    placeName: placeName,
    city: city,
    deskCode: deskCode,
    pausedUntil: clearPause ? null : (pausedUntil ?? this.pausedUntil),
    visitMinutes: visitMinutes,
    visits: visits ?? this.visits,
    note: clearNote ? null : (note ?? this.note),
  );
}

/// Reads `my_day()`.
MyDay myDayFrom(Object? raw) {
  if (raw is! Map) return const MyDay();
  final p = raw['place'];
  return MyDay(
    placeName: p is Map ? _text(p['name']) ?? '' : '',
    city: p is Map ? _text(p['city']) ?? '' : '',
    deskCode: p is Map ? _text(p['desk_code']) : null,
    pausedUntil: _time(raw['paused_until']),
    visitMinutes: _int(raw['visit_minutes']) ?? 15,
    note: queueNoteFrom(raw['note']),
    visits: [
      for (final r in (raw['visits'] is List ? raw['visits'] as List : const []))
        if (r is Map &&
            r['id'] is String &&
            _int(r['token']) != null &&
            _time(r['starts_at']) != null &&
            _time(r['ends_at']) != null &&
            VisitStatus.of(r['status']) != null)
          DayVisit(
            id: r['id'] as String,
            token: _int(r['token'])!,
            startsAt: _time(r['starts_at'])!,
            endsAt: _time(r['ends_at'])!,
            visitorName: _text(r['visitor_name']) ?? '',
            visitorAge: _int(r['visitor_age']),
            reason: _text(r['reason']),
            status: VisitStatus.of(r['status'])!,
            cancelledBy: _text(r['cancelled_by']),
            runningLate: r['running_late'] == true,
            followUp: r['follow_up'] == true,
            inRoomAt: _time(r['in_room_at']),
            calledAt: _time(r['called_at']),
            shared: r['shared'] == true,
            plan: _text(r['plan']),
          ),
    ]..sort((a, b) => a.token.compareTo(b.token)),
  );
}

/// What the doctor can do next with a token, now (PT-03). The server's rule.
List<VisitStatus> nextFor(DayVisit v, DateTime now) {
  final onToday = istDay(v.startsAt) == istDay(now);
  final started = !v.startsAt.isAfter(now);
  return switch (v.status) {
    VisitStatus.booked || VisitStatus.checkedIn => [if (onToday) VisitStatus.called, if (started) VisitStatus.missed],
    VisitStatus.called => [if (onToday) VisitStatus.inRoom, if (started) VisitStatus.missed],
    VisitStatus.inRoom => [if (onToday) VisitStatus.done],
    VisitStatus.missed => [if (onToday) VisitStatus.called],
    VisitStatus.done || VisitStatus.cancelled => const [],
  };
}

/// The days patients can book: today and the next 13 (India days).
List<DateTime> bookingDays(DateTime now) {
  final today = istDay(now);
  return [for (var i = 0; i < 14; i++) today.add(Duration(days: i))];
}

// ---------------------------------------------------------------------------------------------------------------------
// where the person is (on the phone only)

/// The person's location, kept on the phone to sort by distance.
@immutable
class Here {
  const Here(this.lat, this.lng);
  final double lat;
  final double lng;
}

/// Asks the phone for its location at first use (FC-03). Null when they say no or it can't be had.
abstract class LocationSource {
  Future<Here?> here();

  /// The phone's settings for this app, where location is turned back on (LP-02); false when they can't open.
  Future<bool> settings() async => false;
}

class DeviceLocation implements LocationSource {
  const DeviceLocation();

  @override
  Future<Here?> here() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)),
      );
      return Here(pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> settings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}

final locationSourceProvider = Provider<LocationSource>((ref) => const DeviceLocation());

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class BookCopy {
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const longWeekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  /// "9:30 am".
  static String time(DateTime t) {
    final i = ist(t);
    return clock12(i.hour * 60 + i.minute);
  }

  /// "Today", "Tomorrow", "Yesterday", or "Tue 3 Dec".
  static String day(DateTime t, DateTime now) {
    final d = istDay(t), today = istDay(now);
    final diff = d.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  }

  /// [day] inside a sentence: "today", "tomorrow" and "yesterday" lowercase, a date as written ("Needed Fri 26 Dec").
  static String dayInLine(DateTime t, DateTime now) {
    final w = day(t, now);
    return w == 'Today' || w == 'Tomorrow' || w == 'Yesterday' ? w.toLowerCase() : w;
  }

  /// "Tue 3 Dec", never "Today".
  static String date(DateTime t) {
    final d = istDay(t);
    return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  }

  static String chipWeekday(DateTime day, DateTime now) => istDay(now) == day ? 'Today' : _weekdays[day.weekday - 1];
  static String chipMonth(DateTime day) => _months[day.month - 1];

  /// "Today, 9:30 am".
  static String when(DateTime t, DateTime now) => '${day(t, now)}, ${time(t)}';
  static String fee(int rupees) => rupees == 0 ? 'Free' : '₹$rupees';
  static String feeRange(int a, int b) => a == b ? fee(a) : '₹$a–$b';
  static String km(double k) => k < 1 ? '${(k * 1000).round()} m' : '${k.toStringAsFixed(k < 10 ? 1 : 0)} km';

  /// "about 18 min · 2 ahead", "No one waiting".
  static String wait(DoctorToday t) =>
      t.waiting == 0 ? 'No one waiting' : 'about ${t.waitMinutes} min · ${t.waiting} ahead';

  static const veryUnwell = 'Very unwell right now?';
  static const call108 = 'Call 108';

  // FC-01 where to start
  static const findLabel = 'FIND CARE';
  static const whichKind = 'which kind\nof doctor?';
  static const whichKindLede = 'This only picks the kind of doctor. It isn’t a diagnosis. The doctor decides.';
  static const notSure = 'Not sure?';
  static const notSureLine =
      'Start with General medicine. They see most everyday problems, and send you on if you '
      'need a specialist.';
  static String freeToday(int n, int all) =>
      n > 0 ? '$n in today' : (all > 0 ? '$all ${all == 1 ? 'doctor' : 'doctors'}' : 'No doctors yet');
  static const couldNotLoad = 'This couldn’t load just now. Check your connection, then try again.';
  static const tryAgain = 'Try again';

  // FC-02 places near you
  static const places = 'places\nnear you.';
  static const neverPaid = 'Sorted by shortest wait or distance, never by who pays.';
  static const shortestWait = 'Shortest wait';
  static const nearest = 'Nearest';
  static const findingYou = 'Finding where you are';
  static const noLocation = 'We couldn’t find where you are, so these are by wait. Your location stays on this phone.';
  static const filters = 'Filters';
  static const openNow = 'Open now';
  static const under = 'Under';
  static const womanDoctor = 'A woman doctor';
  static const wheelchair = 'Wheelchair access';
  static const labOnSite = 'Lab on site';
  static const speaks = 'Speaks';
  static const clearFilters = 'Clear the filters';
  static const typeCode = 'Have a place’s code? Type it';
  static String inArea(String name, String pin) => 'Places in $name $pin. No location used.';
  static const everywhere = 'Show everywhere';
  static const nothingMatches = 'Nothing matches those filters.';
  static const nobodyYet = 'no doctors\nhere yet.';
  static const nobodyYetWhy =
      'Doctors join once a person at ApneDoctors has checked their registration. The first '
      'ones are being checked now. Look again soon.';
  static const nobodyOpen = 'nobody’s open\nright now.';
  static const nobodyOpenWhy = 'Get a token for when they open next.';
  static String openTill(int m) => 'Open now · till ${clock12(m)}';
  static String opensAt(TokenTime t, DateTime now) => 'Opens ${when(t.at, now)}';
  static const noTimes = 'No free times in the next 2 weeks';
  static String inToday(int n) => n == 1 ? '1 doctor in today' : '$n doctors in today';
  static String waitRightNow(DoctorToday t) =>
      t.waiting == 0 ? 'No one waiting right now' : 'about ${t.waitMinutes} min wait right now';

  // BK-01 the place
  static const placeLabel = 'THE PLACE';
  static const directions = 'Directions';
  static const inTodayLabel = 'IN TODAY · SHORTEST WAIT FIRST';
  static const laterLabel = 'NOT IN TODAY';
  static String inTill(int m) => 'In till ${clock12(m)}';
  static String nextAt(TokenTime? t, DateTime now) => t == null ? noTimes : 'Next: ${when(t.at, now)}';
  static String visitFee(int rupees) => rupees == 0 ? 'Free visit' : '₹$rupees visit';
  static String years(int? since, DateTime now) {
    if (since == null) return '';
    final y = istDay(now).year - since;
    return y <= 0 ? 'Registered this year' : '$y yrs';
  }

  static String backAt(DateTime t, DateTime now) => 'Taking new bookings again ${when(t, now)}';

  // BK-02 the doctor
  static const doctorLabel = 'THE DOCTOR';
  static const checked = 'Registration checked';
  static String registered(String? council, String? number) =>
      council == null || number == null ? 'Checked by a person at ApneDoctors' : '$council · $number';
  static String todayAt(String place) => 'TODAY AT ${place.toUpperCase()}';
  static String nowSeeing(int? n) => n == null ? 'Not started yet' : 'Now seeing $n';
  static String ahead(int n) => n == 0 ? 'No one ahead' : (n == 1 ? '1 ahead' : '$n ahead');
  static const visitFeeLabel = 'Visit fee';
  static const followUpLabel = 'Free follow-up';
  static String followUp(int days) => days == 0 ? 'Not offered' : 'Within $days days';
  static const roomLabel = 'Room';
  static const noStars =
      'We don’t show star ratings for doctors. Facts help you choose; ratings don’t tell you who '
      'listens.';
  static const pickTime = 'PICK A TIME';
  static const indiaTime = 'Times are India time.';
  static const yourMedicines = 'Your medicines';
  static const yourMedicinesLine = 'In your day, by your meal times.';
  static const yourRecords = 'Your records';
  static const yourRecordsLine = 'Visits, papers, vaccines and readings, in one place.';
  static String tokenNo(int n) => 'token $n';
  static const taken = 'taken';
  static const noTimesThatDay = 'No free times this day. Try another.';
  static const closedThatDay = 'They don’t see patients this day.';
  static String nextToken(TokenTime t, DateTime now) => 'Next token: ${when(t.at, now)}';
  static const pickATime = 'Pick a time';
  static String takeToken(int n) => 'Take token $n';
  static String moveTo(TokenTime t, DateTime now) => 'Move to ${when(t.at, now)} · token ${t.token}';
  static const own = 'This is your practice, as patients see it. You can’t book yourself.';
  static const gone = 'This doctor can’t take bookings right now.';
  static const about = 'ABOUT';
  static const week = 'THEIR WEEK';
  static const closed = 'Closed';

  // BK-04 who
  static const bookLabel = 'BOOK';
  static const who = 'who’s this\nvisit for?';
  static const whoLede = 'Their details go with the token, not yours.';
  static String meLine(int? age) => age == null ? 'On this phone' : '$age · on this phone';
  static String managedLine(Person p) => '${p.age ?? ''} · you manage their profile'.replaceFirst(RegExp(r'^ · '), '');
  static const addSomeone = 'Add a family member';
  static const addSomeoneLine = 'Ba, a child, anyone you book for';
  static const adultsOnly = 'Only adults can add family members.';
  static const addTitle = 'add a family\nmember.';
  static const theirName = 'Their name';
  static const relation = 'They are your';
  static const bornIn = 'Year they were born';
  static const bornHint = 'Four digits, like 1952.';
  static const nameNeeded = 'Their name, 2 letters or more.';
  static String yearNeeded(int now) => 'A year from ${now - 120} to $now.';
  static const add = 'Add them';
  static String continueWith(String name) => 'Continue with $name';

  // BK-05 confirm
  static const confirm = 'confirm your\ntoken.';
  static String forWhom(String name) => 'for $name';
  static String inLine(int ahead) => switch (ahead) {
    0 => 'First in line',
    1 => '2nd in line',
    2 => '3rd in line',
    _ => '${ahead + 1}th in line',
  };
  static const yourTurn = 'your turn';
  static const beThereBy = 'be there by';
  static const visitFeeRow = 'Visit fee';
  static const bookingFee = 'Booking fee';
  static const toPay = 'To pay at the desk';
  static const payAtDesk = 'Pay at the desk';
  static const payAtDeskLine = 'Cash or card when you arrive. Nothing is paid in the app.';
  static const followUpFree = 'A follow-up within the doctor’s window: free.';
  static const reason = 'What’s it about? (optional)';
  static const reasonHint = 'In your own words, for the doctor. Up to 200 letters. Only the doctor reads it.';
  static const reasonLong = 'Keep it to 200 letters.';
  static const teenNote = 'Take a parent or a grown-up you trust with you to the visit.';
  static String getToken(int n) => 'Get token $n';
  static const booking = 'Getting your token';

  /// What a refusal means, and what to do next.
  static String refused(String word) => switch (word) {
    'time_taken' => 'Someone just took that token. Go back and pick another.',
    'time_invalid' => 'That time isn’t free any more. Go back and pick another.',
    'doctor_paused' => 'The doctor has paused new bookings for now. Pick a later time.',
    'already_booked' => 'There’s already a token with this doctor that day for them. Change that one instead.',
    'too_many' => 'You have 5 tokens coming up. Cancel one before taking another.',
    'consent_needed' => 'Agree to your rules in You first; care needs your yes.',
    'doctor_unavailable' => gone,
    'own_practice' => own,
    'not_found' => 'That person isn’t on your list any more.',
    'adults_only' => adultsOnly,
    'visit_not_open' => 'This token can’t change now.',
    'not_today' => 'You can check in on the day of your visit.',
    'wrong_code' => 'That’s not this place’s code. Check the card at the desk and try again.',
    _ => 'That didn’t go through. Check your connection, then try again.',
  };

  // READY getting ready for the next visit
  static const readyTitle = 'Getting ready';
  static const readyLine = 'Save questions for your doctor. They read them in your brief.';
  static String readyFor(String doctor, String day, String time) => 'For your visit with $doctor, $day at $time.';
  static String noNext(String doctor) => 'No visit with $doctor booked yet. Your questions wait for the next one.';
  static const you = 'You';
  static const reading = 'Reading…';
  static const cantReach = 'Can’t reach ApneDoctors. Check your connection.';
  static const noDoctors = 'Questions go to a doctor you’ve seen or booked.';
  static const findDoctor = 'Find a doctor';
  static String yourQuestions(String doctor) => 'Your questions for $doctor';
  static const noQuestions = 'None yet. Anything you want to remember to ask.';
  static const questionHint = 'Write a question for the visit';
  static const saveQuestion = 'Save question';
  static const deleteQuestion = 'Delete';
  static String questionRule(String doctor) =>
      '$doctor sees these in your brief for the visit. For anything urgent, call 112 or 108.';
  static String savedOn(DateTime t) => 'Saved ${date(t)}';
  static String askedOn(DateTime t) => 'Asked at your visit on ${date(t)}';
  static const askedBefore = 'Asked before';
  static const bringToVisit = 'Bring to the visit';
  static const doses = 'Your doses, two weeks';
  static const dosesLine = 'As you marked them';
  static const readings = 'Your readings';
  static const readingsLine = 'As you typed them';
  static String saveFor(String doctor) => 'Save a question for $doctor';
  static String questionRefused(String word) => switch (word) {
    'field_invalid' => 'A question needs 3 to 300 letters.',
    'too_many' => 'Ten questions are waiting for this doctor. Delete one first.',
    'not_your_doctor' => noDoctors,
    'already_asked' => 'That one was asked at your visit already.',
    'not_found' => 'That’s gone already.',
    'parent_needed' => 'A parent’s okay comes first for messages to doctors.',
    'consent_needed' => 'Agree to your rules in You first; care needs your yes.',
    _ => 'That didn’t go through. Check your connection, then try again.',
  };

  // X5 the doctor is running late, X7 a code from another place's desk
  static String doctorLate(String doctor, int minutes) => '$doctor is running about $minutes min late.';
  static const doctorLateLine = 'Your turn moves with them. Change your token if that doesn’t suit you.';
  static String otherDesk(String there, String yours) => 'This is $there’s desk. Your token is at $yours.';

  // BK-06 your token
  static const youreIn = 'you’re in.';
  static const tokenLabel = 'TOKEN';
  static String forLine(Visit v) => 'For ${v.visitorName} with ${v.doctor.fullName}';
  static String steps1(DateTime by) => 'Be there by ${time(by)}.';
  static const steps2 = 'At the desk, type the code on the ApneDoctors card. That’s your check-in.';
  static const followPlace = 'Follow my place';
  static const done = 'Done';

  // VD visit day
  static const visitLabel = 'YOUR TOKEN';
  static String minutesAway(int m) => m <= 0 ? 'now' : 'about $m min';
  static const keptLine = 'Your token stays yours while you travel.';
  static const bring = 'Bring along';
  static const bringList = 'Old reports · medicine strips · water';
  static const runningLate = 'Running late';
  static const toldLate = 'The doctor can see you’re running late.';
  static const imHere = 'I’m here';
  static const checkInTitle = 'type the\ndesk code.';
  static String checkInLede(String place) =>
      'Six letters and numbers, on the ApneDoctors card at the reception desk of $place.';
  static const codeLabel = 'Desk code';
  static const codeHint = 'Codes only ever check you in. They never ask for money.';
  static const checkIn = 'Check in';
  static const checkingIn = 'Checking in';
  static const checkedIn = 'Checked in. Your place is live below.';
  static String liveAsOf(DateTime t) => 'Live · as of ${time(t)}';
  static const yourToken = 'Your token';
  static String nowSeeingBig(int? n) => n == null ? 'Not started' : '$n';
  static const nowSeeingLabel = 'Now seeing';
  static const aheadLabel = 'ahead of you';
  static String aboutMin(int m) => m == 0 ? 'any minute' : '~$m min';
  static const yourTurnTitle = 'it’s your\nturn.';
  static String yourTurnName(String first) => first.isEmpty ? 'it’s your\nturn.' : 'it’s your\nturn, $first.';
  static String room(String? r) => r ?? 'Go to the doctor’s room';
  static const goingIn = 'I’m going in';
  static const seenTitle = 'all done.\ngo rest.';
  static const seenLine = 'What the doctor writes will arrive here once prescriptions are in the app.';
  static const missedTitle = 'we missed\nyou.';
  static const missedLine = 'The doctor marked this token as didn’t come. Book another time when you’re ready.';
  static const bookAgain = 'Book again';
  static String bookAgainFree(int days) => 'Book again (free within $days days)';
  static const cancelledTitle = 'cancelled.';
  static const doctorCancelled =
      'Sorry, the doctor had to cancel this token. You paid nothing in the app, so there’s nothing to refund. Book '
      'another time when you’re ready.';

  /// F12-01: before the yes, what cancelling costs: the fee is paid at the desk, so nothing in the app.
  static const cancelNothingPaid = 'You paid nothing in the app, so there’s nothing to lose or refund.';

  /// F3-02: words about the mind that aren't a crisis.
  static const mindLine =
      'A psychiatrist or psychologist is the kind of doctor for this. ApneDoctors Mind is coming soon. To talk to '
      'someone now, Tele-MANAS is free, any time.';

  /// F3-03: a woman doctor for a private topic.
  static const womenOnly = 'Only women doctors';
  static const womenOnlyLine = 'This choice stays on this phone.';
  static const womenOnlyTeen = 'This choice stays on this phone. Nobody else sees it.';
  static const womenOnlyOn = 'Showing women doctors only.';
  static const showEveryone = 'Show every doctor';
  static const noWomenHere = 'No women doctors here yet.';

  /// F2-01: their day hasn't started.
  static String startsAt(int minutes) => 'Starts at ${clock12(minutes)}';

  /// F5-01: no free token in the 14 days that can be booked.
  static String fullyBooked(DateTime now) {
    final till = istDay(now).add(const Duration(days: 13));
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return 'No free tokens till ${till.day} ${months[till.month - 1]}';
  }

  static const findOthers = 'Find others like them';

  /// V6-01: the doctor stepped out; the clock pauses.
  static String steppedOut(String doctor, DateTime at) => '$doctor stepped out at ${time(at)}';
  static const steppedOutTitle = 'Stepped out';
  static const steppedOutLine = 'Your place stays. Times wait until they’re back.';

  /// V6-02: an emergency was taken first; never who or why.
  static const emergency = 'An emergency came in. Times have moved.';
  static const emergencyLine = 'Your place in line stays the same.';
  static const change = 'Move it';
  static const cancel = 'Cancel the token';
  static const cancelTitle = 'cancel this\ntoken?';
  static String cancelWhy(Visit v, DateTime now) =>
      'Token ${v.token} with ${v.doctor.fullName}, ${when(v.startsAt, now)}. It goes back to other patients.';
  static const yesCancel = 'Yes, cancel it';
  static const keep = 'Keep it';
  static const cancelled = 'Cancelled. The token is free for someone else now.';
  static const moved = 'Moved. Your new token is below.';

  // CR your care
  static const careLabel = 'CARE';
  static const yourCare = 'your\ncare.';
  static const everyone = 'Everyone';
  static const next = 'NEXT';
  static const yourDoctors = 'YOUR DOCTORS';
  static const pastVisits = 'PAST VISITS';
  static const noVisits = 'No visits yet. When you take a token, it’s here, with your place in line.';
  static const findADoctor = 'Find a doctor';
  static String status(Visit v) => switch (v.status) {
    VisitStatus.booked => 'Booked',
    VisitStatus.checkedIn => 'Checked in',
    VisitStatus.called => 'Your turn',
    VisitStatus.inRoom => 'With the doctor',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    VisitStatus.cancelled => v.cancelledBy == 'doctor' ? 'Cancelled by the doctor' : 'Cancelled',
  };
}

// ---------------------------------------------------------------------------------------------------------------------
// the service

/// What booking, moving, cancelling or checking in came to.
sealed class BookResult {
  const BookResult();
}

class BookDone extends BookResult {
  const BookDone(this.visit);
  final Visit visit;
}

/// The server refused it: [word], naming [what] (a field).
class BookRefused extends BookResult {
  const BookRefused(this.word, {this.what});
  final String word;
  final String? what;
}

/// Adding a family member: the person, or the refusal's word and field.
typedef PersonResult = ({Person? person, String? word, String? what});

abstract class BookService {
  /// Throws when unreachable (every read below too).
  Future<List<DepartmentCount>> departments();
  Future<List<Place>> places({Department? department, String? query});
  Future<Place?> place(String id);

  /// The place a desk or poster code belongs to, read the way it was meant (V4, G18).
  Future<CodeLookup> lookupCode(String code);

  /// READY: the doctors this person can save a question for, and their questions (null: the person on this phone).
  Future<QuestionsView> questions({String? person});

  /// Null when saved; otherwise the refusal's word.
  Future<String?> saveQuestion(String doctorId, String text, {String? person});
  Future<String?> deleteQuestion(String id);

  /// MSG, the patient's side: the doctors who have seen this person, one conversation (marks the doctor's read), and
  /// sending one as typed (null when sent; otherwise the refusal's word).
  Future<List<MsgDoctor>> msgDoctors({String? person});
  Future<MsgThread?> msgThread(String doctorId, {String? person});
  Future<String?> msgSend(String doctorId, String text, {String? person});

  /// MSG, the doctor's side: their conversations, one (marks the patient's read), a reply they type, and whether they
  /// take messages and how quickly they usually reply.
  Future<DoctorMsgs> doctorMsgs();
  Future<DoctorMsgThread?> doctorMsgThread(String threadId);
  Future<String?> doctorReply(String threadId, String text);
  Future<String?> doctorSetMessages({required bool on, required int hours});
  Future<DoctorProfile?> doctor(String id);
  Future<List<TokenTime>> tokens(String doctorId, DateTime day);
  Future<List<Person>> people();
  Future<PersonResult> savePerson({required String name, required String relation, required int birthYear});
  Future<BookResult> book({required String doctorId, required DateTime startsAt, String? personId, String? reason});
  Future<List<Visit>> visits();
  Future<Visit?> live(String visitId);
  Future<BookResult> checkIn(String visitId, String code);
  Future<BookResult> runningLate(String visitId);
  Future<BookResult> cancel(String visitId);
  Future<BookResult> move(String visitId, DateTime startsAt);

  // the doctor
  Future<MyDay> day(DateTime day);

  /// Null when done; otherwise the refusal's word.
  Future<String?> advance(String visitId, VisitStatus to);

  /// Pause new bookings until [until], or take patients again (null). Null when done; otherwise the refusal's word.
  Future<String?> pause(DateTime? until);

  /// V6-01, V6-02: tell everyone waiting that you stepped out, or that an emergency came in; null: back, or it's over.
  Future<String?> queueNote(QueueNoteKind? note);
}

class SupabaseBookService implements BookService {
  SupabaseBookService(SupabaseClient this._client, {this.kept}) : _call = null;

  /// Every call through [call] instead of a client (tests check each against the deployed functions).
  SupabaseBookService.withRpc(Future<Object?> Function(String fn, Map<String, Object?> params) call, {this.kept})
    : _client = null,
      _call = call;

  /// Where the last answer of `my_visits` is kept on this phone for Today (TODAY-02).
  final KeptReads? kept;

  final SupabaseClient? _client;
  final Future<Object?> Function(String fn, Map<String, Object?> params)? _call;

  static const _read = Duration(seconds: 10);
  static const _write = Duration(seconds: 15);

  Future<Object?> _rpc(String fn, Map<String, Object?> params, [Duration limit = _read]) =>
      (_call?.call(fn, params) ?? _client!.rpc<dynamic>(fn, params: params)).timeout(limit);

  @override
  Future<List<DepartmentCount>> departments() async => departmentsFrom(await _rpc('care_departments', const {}));

  @override
  Future<List<Place>> places({Department? department, String? query}) async =>
      placesFrom(await _rpc('find_places', {'department': department?.key, 'q': query}));

  @override
  Future<Place?> place(String id) async => placeFrom(await _rpc('place_page', {'place_id': id}));

  @override
  Future<CodeLookup> lookupCode(String code) async => codeLookupFrom(await _rpc('place_lookup', {'p_code': code}));

  @override
  Future<QuestionsView> questions({String? person}) async =>
      questionsFrom(await _rpc('my_questions', {'p_person': person}));

  @override
  Future<String?> saveQuestion(String doctorId, String text, {String? person}) =>
      _word('save_question', {'p_doctor': doctorId, 'p_text': text, 'p_person': person});

  @override
  Future<String?> deleteQuestion(String id) => _word('delete_question', {'p_id': id});

  @override
  Future<List<MsgDoctor>> msgDoctors({String? person}) async =>
      msgDoctorsFrom(await _rpc('msg_doctors', {'p_person': person}));

  @override
  Future<MsgThread?> msgThread(String doctorId, {String? person}) async =>
      msgThreadFrom(await _rpc('msg_thread', {'p_doctor': doctorId, 'p_person': person}));

  @override
  Future<String?> msgSend(String doctorId, String text, {String? person}) =>
      _word('msg_send', {'p_doctor': doctorId, 'p_text': text, 'p_person': person});

  @override
  Future<DoctorMsgs> doctorMsgs() async => doctorMsgsFrom(await _rpc('doctor_threads', const {}));

  @override
  Future<DoctorMsgThread?> doctorMsgThread(String threadId) async =>
      doctorMsgThreadFrom(await _rpc('doctor_thread', {'p_thread': threadId}));

  @override
  Future<String?> doctorReply(String threadId, String text) =>
      _word('doctor_reply', {'p_thread': threadId, 'p_text': text});

  @override
  Future<String?> doctorSetMessages({required bool on, required int hours}) =>
      _word('doctor_set_messages', {'p_on': on, 'p_hours': hours});

  @override
  Future<DoctorProfile?> doctor(String id) async => doctorFrom(await _rpc('doctor_page', {'doctor_id': id}));

  @override
  Future<List<TokenTime>> tokens(String doctorId, DateTime day) async =>
      tokensFrom(await _rpc('doctor_tokens', {'doctor_id': doctorId, 'day': dayKey(day)}));

  @override
  Future<List<Person>> people() async => peopleFrom(await _rpc('my_people', const {}));

  @override
  Future<PersonResult> savePerson({required String name, required String relation, required int birthYear}) async {
    try {
      final p = personFrom(
        await _rpc('save_person', {'name': name.trim(), 'relation': relation, 'birth_year': birthYear}, _write),
      );
      return (person: p, word: p == null ? 'failed' : null, what: null);
    } on PostgrestException catch (e) {
      return (person: null, word: e.message, what: e.details is String ? e.details as String : null);
    } catch (_) {
      return (person: null, word: 'failed', what: null);
    }
  }

  @override
  Future<BookResult> book({required String doctorId, required DateTime startsAt, String? personId, String? reason}) =>
      _visitCall('book_visit', {
        'doctor_id': doctorId,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'person_id': personId,
        'reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
      });

  @override
  Future<List<Visit>> visits() async {
    final raw = await _rpc('my_visits', const {});
    await kept?.put('my_visits', raw);
    return visitsFrom(raw);
  }

  @override
  Future<Visit?> live(String visitId) async => visitFrom(await _rpc('visit_live', {'visit_id': visitId}));

  @override
  Future<BookResult> checkIn(String visitId, String code) =>
      _visitCall('check_in', {'visit_id': visitId, 'code': code});

  @override
  Future<BookResult> runningLate(String visitId) => _visitCall('running_late', {'visit_id': visitId});

  @override
  Future<BookResult> cancel(String visitId) => _visitCall('cancel_visit', {'visit_id': visitId});

  @override
  Future<BookResult> move(String visitId, DateTime startsAt) =>
      _visitCall('move_visit', {'visit_id': visitId, 'starts_at': startsAt.toUtc().toIso8601String()});

  @override
  Future<MyDay> day(DateTime day) async => myDayFrom(await _rpc('my_day', {'day': dayKey(day)}));

  @override
  Future<String?> advance(String visitId, VisitStatus to) =>
      _word('advance_visit', {'visit_id': visitId, 'to_status': to.wire});

  @override
  Future<String?> pause(DateTime? until) => _word('set_bookings_paused', {'until': until?.toUtc().toIso8601String()});

  @override
  Future<String?> queueNote(QueueNoteKind? note) => _word('set_queue_note', {
    'note': switch (note) {
      QueueNoteKind.steppedOut => 'stepped_out',
      QueueNoteKind.emergency => 'emergency',
      null => null,
    },
  });

  Future<String?> _word(String fn, Map<String, Object?> params) async {
    try {
      await _rpc(fn, params, _write);
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  Future<BookResult> _visitCall(String fn, Map<String, Object?> params) async {
    try {
      final v = visitFrom(await _rpc(fn, params, _write));
      return v == null ? const BookRefused('failed') : BookDone(v);
    } on PostgrestException catch (e) {
      return BookRefused(e.message, what: e.details is String ? e.details as String : null);
    } catch (_) {
      return const BookRefused('failed');
    }
  }
}

final bookServiceProvider = Provider<BookService>(
  (ref) => SupabaseBookService(ref.read(supabaseProvider), kept: ref.read(keptReadsProvider)),
);

/// The clock the care screens read "now" from. Tests set their own.
final bookClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
