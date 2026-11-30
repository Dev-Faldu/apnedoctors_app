import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import 'pro.dart' show ProField;

/// PR9 · a verified doctor's practice and hours (docs/product/specs/book.md): what patients will see, and when they
/// can book. The rules are the server's (`save_my_practice`, `save_my_hours`), checked here first so nothing is sent
/// that would be refused.

/// What patients see about the practice.
@immutable
class Practice {
  const Practice({
    required this.feeRupees,
    required this.clinicName,
    required this.address,
    required this.city,
    required this.pincode,
    this.about,
    required this.languages,
    required this.visitMinutes,
    this.department = 'general',
    this.followUpDays = 0,
    this.room,
    this.facilities = const [],
    this.deskCode,
    this.lat,
    this.lng,
  });
  final int feeRupees;
  final String clinicName;
  final String address;
  final String city;
  final String pincode;
  final String? about;
  final List<String> languages;
  final int visitMinutes;

  /// The kind of doctor patients look for (a key of the server's list: general, children, women …).
  final String department;

  /// Free follow-ups within this many days (0: none).
  final int followUpDays;
  final String? room;

  /// What's on site (keys: lab, pharmacy, xray, parking, wheelchair, emergency).
  final List<String> facilities;

  /// Set by the server: the clinic's desk code, and its location once the doctor gave it.
  final String? deskCode;
  final double? lat;
  final double? lng;
}

/// One time in a day the doctor sees patients, in minutes after midnight (India time).
@immutable
class HoursRange {
  const HoursRange(this.weekday, this.starts, this.ends);

  /// 1 Monday … 7 Sunday.
  final int weekday;
  final int starts;
  final int ends;

  HoursRange copyWith({int? starts, int? ends}) => HoursRange(weekday, starts ?? this.starts, ends ?? this.ends);

  Map<String, Object> toJson() => {'weekday': weekday, 'starts': clock24(starts), 'ends': clock24(ends)};

  @override
  bool operator ==(Object other) =>
      other is HoursRange && other.weekday == weekday && other.starts == starts && other.ends == ends;

  @override
  int get hashCode => Object.hash(weekday, starts, ends);
}

/// Their practice (null until saved) and their week's hours.
@immutable
class MyPractice {
  const MyPractice({this.practice, this.hours = const []});
  final Practice? practice;
  final List<HoursRange> hours;

  /// Patients can find them once both are in.
  bool get ready => practice != null && hours.isNotEmpty;
}

/// "09:30" for the server.
String clock24(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// "9:30 am", as people read it.
String clock12(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  final hour = h % 12 == 0 ? 12 : h % 12;
  return '$hour:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

int? _minutes(Object? raw) {
  if (raw is! String) return null;
  final m = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])$').firstMatch(raw);
  return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
}

/// Reads `my_practice()`. Pure; anything it can't read is left out.
MyPractice myPracticeFrom(Object? raw) {
  if (raw is! Map) return const MyPractice();
  final p = raw['practice'];
  Practice? practice;
  if (p is Map && p['fee_rupees'] is int && p['clinic_name'] is String && p['visit_minutes'] is int) {
    practice = Practice(
      feeRupees: p['fee_rupees'] as int,
      clinicName: p['clinic_name'] as String,
      address: p['address'] is String ? p['address'] as String : '',
      city: p['city'] is String ? p['city'] as String : '',
      pincode: p['pincode'] is String ? p['pincode'] as String : '',
      about: p['about'] is String ? p['about'] as String : null,
      languages: [
        for (final l in (p['languages'] is List ? p['languages'] as List : const [])) ?(l is String ? l : null),
      ],
      visitMinutes: p['visit_minutes'] as int,
      department: p['department'] is String ? p['department'] as String : 'general',
      followUpDays: p['follow_up_days'] is int ? p['follow_up_days'] as int : 0,
      room: p['room'] is String ? p['room'] as String : null,
      facilities: [
        for (final f in (p['facilities'] is List ? p['facilities'] as List : const [])) ?(f is String ? f : null),
      ],
      deskCode: p['desk_code'] is String ? p['desk_code'] as String : null,
      lat: p['lat'] is num ? (p['lat'] as num).toDouble() : null,
      lng: p['lng'] is num ? (p['lng'] as num).toDouble() : null,
    );
  }
  return MyPractice(
    practice: practice,
    hours: [
      for (final h in (raw['hours'] is List ? raw['hours'] as List : const []))
        if (h is Map && h['weekday'] is int && _minutes(h['starts']) != null && _minutes(h['ends']) != null)
          HoursRange(h['weekday'] as int, _minutes(h['starts'])!, _minutes(h['ends'])!),
    ],
  );
}

/// The languages a practice can offer (the server's own list).
const practiceLanguages = [
  'English',
  'Hindi',
  'Gujarati',
  'Marathi',
  'Bengali',
  'Tamil',
  'Telugu',
  'Kannada',
  'Malayalam',
  'Punjabi',
  'Urdu',
];

/// How long a visit can be.
const visitLengths = [10, 15, 20, 30];

/// The practice's fields, with the server's rules.
const practiceFields = [
  ProField(
    'fee_rupees',
    'Fee for a visit (₹)',
    r'^([0-9]{1,4}|10000)$',
    'From 0 to 10,000. 0 means free.',
    digits: true,
    max: 5,
  ),
  ProField('clinic_name', 'Clinic name', r'^.{2,80}$', 'The name on your board.', max: 80),
  ProField('address', 'Address', r'^.{5,160}$', 'The street and area, so patients can find you.', max: 160),
  ProField('city', 'City', r'^.{2,40}$', 'The city your clinic is in.', max: 40),
  ProField('pincode', 'PIN code', r'^[1-9][0-9]{5}$', 'A PIN code is 6 digits.', digits: true, max: 6),
  ProField(
    'room',
    'Room (optional)',
    r'^.{1,40}$',
    'Keep it to 40 letters.',
    required: false,
    hint: 'Where patients go when it’s their turn, like “Room 2, first floor”.',
    max: 40,
  ),
  ProField(
    'about',
    'About you (optional)',
    r'^[\s\S]{1,300}$',
    'Keep it to 300 letters.',
    required: false,
    hint: 'How patients will read you. Up to 300 letters.',
    max: 300,
    lines: 4,
  ),
];

/// What's wrong with a week's hours for [visitMinutes]-long visits, as the weekday it's on (1–7), or null when they
/// can be saved. The server's own rule (PR-45, PR-46). Pure.
int? hoursProblem(List<HoursRange> hours, int visitMinutes) {
  for (final h in hours) {
    final quarter = h.starts % 15 == 0 && h.ends % 15 == 0;
    if (h.weekday < 1 || h.weekday > 7 || !quarter || h.starts < 0 || h.ends > 23 * 60 + 45) return h.weekday;
    if (h.ends - h.starts < visitMinutes) return h.weekday;
  }
  for (var d = 1; d <= 7; d++) {
    final day = [
      for (final h in hours)
        if (h.weekday == d) h,
    ];
    if (day.length > 2) return d;
    if (day.length == 2 && day[0].starts < day[1].ends && day[1].starts < day[0].ends) return d;
  }
  return null;
}

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// "Mon–Sat", "Mon, Wed, Fri", "No days yet": the days a practice is open, short.
String openDays(List<HoursRange> hours) {
  final days = {for (final h in hours) h.weekday}.toList()..sort();
  if (days.isEmpty) return 'No days yet';
  const short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final runs = <List<int>>[];
  for (final d in days) {
    if (runs.isNotEmpty && runs.last.last == d - 1) {
      runs.last.add(d);
    } else {
      runs.add([d]);
    }
  }
  return runs
      .map((r) => r.length >= 3 ? '${short[r.first - 1]}–${short[r.last - 1]}' : r.map((d) => short[d - 1]).join(', '))
      .join(', ');
}

/// The words of PR9.
abstract final class PracticeCopy {
  static const tile = 'YOUR PRACTICE';
  static const notReady = 'Add your fee, your clinic and your hours. Patients can find you once they’re in.';
  static const setUp = 'Set up your practice';
  static const change = 'Change it';
  static String summary(MyPractice m) {
    final p = m.practice!;
    final fee = p.feeRupees == 0 ? 'Free' : '₹${p.feeRupees}';
    return '$fee · ${p.clinicName}, ${p.city} · ${openDays(m.hours)}';
  }

  static const noHours = 'No hours yet, so patients can’t book you.';
  static const bookingNext = 'Patients can find you and book your free times.';

  static const kind = 'The kind of doctor patients look for';
  static const followUp = 'Free follow-up';
  static String followUpDays(int d) => d == 0 ? 'None' : 'Within $d days';
  static const onSite = 'What’s at your clinic';
  static const location = 'YOUR CLINIC ON THE MAP';
  static const noLocation =
      'Patients nearby see you first when they sort by distance. Stand in your clinic and tap below, '
      'once.';
  static const hasLocation = 'Your clinic is on the map.';
  static const useLocation = 'I’m at my clinic now: use this location';
  static const locating = 'Finding where you are';
  static const locationFailed =
      'We couldn’t get your location. Check that location is on for ApneDoctors, then try '
      'again.';
  static const deskCode = 'YOUR DESK CODE';
  static String deskLine(String code) =>
      'Print $code on a card at reception. Patients type it to check in. It never asks for money.';

  static const practice = 'your\npractice.';
  static const practiceLede = 'What patients see before they book you.';
  static const languages = 'Languages you speak';
  static const visit = 'How long a visit is';
  static String minutes(int m) => '$m min';
  static const next = 'Save and set your hours';
  static const saving = 'Saving';

  static const hours = 'your\nhours.';
  static const hoursLede = 'When patients can book you, in India time. A morning and an evening, if you keep both.';
  static const closed = 'Closed';
  static const from = 'From';
  static const to = 'To';
  static const addEvening = 'Add evening hours';
  static const remove = 'Remove';
  static const sameEveryWeekday = 'Same every weekday';
  static const saveHours = 'Save hours';
  static const saved = 'Saved.';
  static String dayProblem(int weekday, int visit) =>
      '${weekdays[weekday - 1]}: each time needs to be at least $visit minutes, and the two can’t overlap.';
  static const pickLanguage = 'Pick at least one language.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const couldNotLoad = 'Your practice couldn’t load just now.';
  static const tryAgain = 'Try again';
}

/// What saving came to.
sealed class PracticeSave {
  const PracticeSave();
}

class PracticeSaved extends PracticeSave {
  const PracticeSaved();
}

/// The server refused it: [word], naming [what] (a field, or a weekday for hours).
class PracticeRefused extends PracticeSave {
  const PracticeRefused(this.word, {this.what});
  final String word;
  final String? what;
}

abstract class PracticeService {
  /// Their practice and hours. Throws when unreachable.
  Future<MyPractice> mine();
  Future<PracticeSave> save(Practice p);
  Future<PracticeSave> saveHours(List<HoursRange> hours);

  /// The doctor, standing in their clinic, gives it its location.
  Future<PracticeSave> setLocation(double lat, double lng);
}

class SupabasePracticeService implements PracticeService {
  SupabasePracticeService(this._client);
  final SupabaseClient _client;

  @override
  Future<MyPractice> mine() async =>
      myPracticeFrom(await _client.rpc<dynamic>('my_practice').timeout(const Duration(seconds: 10)));

  @override
  Future<PracticeSave> save(Practice p) => _call('save_my_practice', {
    'fee_rupees': p.feeRupees,
    'clinic_name': p.clinicName.trim(),
    'address': p.address.trim(),
    'city': p.city.trim(),
    'pincode': p.pincode.trim(),
    'about': p.about?.trim(),
    'languages': p.languages,
    'visit_minutes': p.visitMinutes,
    'department': p.department,
    'follow_up_days': p.followUpDays,
    'room': (p.room?.trim().isEmpty ?? true) ? null : p.room!.trim(),
    'facilities': p.facilities,
  });

  @override
  Future<PracticeSave> setLocation(double lat, double lng) => _call('set_my_clinic_location', {'lat': lat, 'lng': lng});

  @override
  Future<PracticeSave> saveHours(List<HoursRange> hours) => _call('save_my_hours', {
    'hours': [for (final h in hours) h.toJson()],
  });

  Future<PracticeSave> _call(String fn, Map<String, Object?> params) async {
    try {
      await _client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 15));
      return const PracticeSaved();
    } on PostgrestException catch (e) {
      return PracticeRefused(e.message, what: e.details is String ? e.details as String : null);
    } catch (_) {
      return const PracticeRefused('failed');
    }
  }
}

final practiceServiceProvider = Provider<PracticeService>((ref) => SupabasePracticeService(ref.read(supabaseProvider)));
