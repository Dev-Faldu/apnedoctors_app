import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/practice.dart' show HoursRange, Practice, clock12, myPracticeFrom;

/// Find and book (docs/product/specs/book.md, FB1–FB5, PR10): verified doctors, their free times, booking for yourself
/// or someone else, your visits, and the doctor's day. Clinic visits; the fee is paid at the clinic. The rules are the
/// server's (`find_doctors`, `doctor_page`, `doctor_free_times`, `book_visit`, `my_visits`, `cancel_visit`,
/// `move_visit`, `my_day`, `mark_visit`).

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
List<String> _texts(Object? raw) => [for (final l in (raw is List ? raw : const [])) ?(l is String ? l : null)];

/// A doctor in the search results (FB1).
@immutable
class FoundDoctor {
  const FoundDoctor({
    required this.id,
    required this.fullName,
    this.speciality,
    required this.clinicName,
    required this.city,
    required this.feeRupees,
    this.languages = const [],
    this.online = false,
    this.nextFree,
  });
  final String id;
  final String fullName;
  final String? speciality;
  final String clinicName;
  final String city;
  final int feeRupees;
  final List<String> languages;
  final bool online;

  /// The soonest free time in the next 14 days, or null.
  final DateTime? nextFree;
}

/// Reads `find_doctors()`. Pure; a row it can't read is left out.
List<FoundDoctor> foundFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && r['id'] is String && r['full_name'] is String && r['fee_rupees'] is int)
      FoundDoctor(
        id: r['id'] as String,
        fullName: r['full_name'] as String,
        speciality: _text(r['speciality']),
        clinicName: _text(r['clinic_name']) ?? '',
        city: _text(r['city']) ?? '',
        feeRupees: r['fee_rupees'] as int,
        languages: _texts(r['languages']),
        online: r['online'] == true,
        nextFree: _time(r['next_free']),
      ),
];

/// One doctor's page (FB2): who they are, as verified, their practice and their week.
@immutable
class DoctorProfile {
  const DoctorProfile({
    required this.id,
    required this.fullName,
    this.speciality,
    this.council,
    this.registrationNumber,
    this.own = false,
    this.online = false,
    required this.practice,
    this.hours = const [],
  });
  final String id;
  final String fullName;
  final String? speciality;
  final String? council;
  final String? registrationNumber;

  /// Their own page (a doctor looking at how patients see them): no booking.
  final bool own;
  final bool online;
  final Practice practice;
  final List<HoursRange> hours;
}

/// Reads `doctor_page()`; null when the doctor can't be booked (FB-06).
DoctorProfile? doctorFrom(Object? raw) {
  if (raw is! Map || raw['id'] is! String || raw['full_name'] is! String) return null;
  final mine = myPracticeFrom({'practice': raw['practice'], 'hours': raw['hours']});
  if (mine.practice == null) return null;
  return DoctorProfile(
    id: raw['id'] as String,
    fullName: raw['full_name'] as String,
    speciality: _text(raw['speciality']),
    council: _text(raw['council']),
    registrationNumber: _text(raw['registration_number']),
    own: raw['own'] == true,
    online: raw['online'] == true,
    practice: mine.practice!,
    hours: mine.hours,
  );
}

/// Free times from `doctor_free_times()`, soonest first.
List<DateTime> timesFrom(Object? raw) => [for (final t in (raw is List ? raw : const [])) ?_time(t)]..sort();

enum VisitStatus {
  booked,
  arrived,
  done,
  missed,
  cancelled;

  static VisitStatus? of(Object? raw) => switch (raw) {
    'booked' => booked,
    'arrived' => arrived,
    'done' => done,
    'missed' => missed,
    'cancelled' => cancelled,
    _ => null,
  };
}

/// The doctor of a visit, and where to go.
@immutable
class VisitDoctor {
  const VisitDoctor({
    required this.id,
    required this.fullName,
    this.speciality,
    this.clinicName = '',
    this.address = '',
    this.city = '',
    this.pincode = '',
  });
  final String id;
  final String fullName;
  final String? speciality;
  final String clinicName;
  final String address;
  final String city;
  final String pincode;

  String get where => [address, city, pincode].where((s) => s.isNotEmpty).join(', ');
}

/// A visit as the patient sees it (FB4, FB5).
@immutable
class Visit {
  const Visit({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    this.forSelf = true,
    required this.visitorName,
    this.visitorAge,
    this.reason,
    required this.feeRupees,
    required this.status,
    this.cancelledBy,
    required this.doctor,
  });
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool forSelf;
  final String visitorName;
  final int? visitorAge;
  final String? reason;
  final int feeRupees;
  final VisitStatus status;

  /// 'patient' or 'doctor'.
  final String? cancelledBy;
  final VisitDoctor doctor;

  /// Booked and still to come: it can be changed or cancelled.
  bool open(DateTime now) => status == VisitStatus.booked && startsAt.isAfter(now);
}

Visit? _visit(Object? r) {
  if (r is! Map || r['id'] is! String || r['fee_rupees'] is! int) return null;
  final starts = _time(r['starts_at']), ends = _time(r['ends_at']), status = VisitStatus.of(r['status']);
  final d = r['doctor'];
  if (starts == null || ends == null || status == null || d is! Map || d['id'] is! String) return null;
  return Visit(
    id: r['id'] as String,
    startsAt: starts,
    endsAt: ends,
    forSelf: r['for_self'] != false,
    visitorName: _text(r['visitor_name']) ?? '',
    visitorAge: r['visitor_age'] is int ? r['visitor_age'] as int : null,
    reason: _text(r['reason']),
    feeRupees: r['fee_rupees'] as int,
    status: status,
    cancelledBy: _text(r['cancelled_by']),
    doctor: VisitDoctor(
      id: d['id'] as String,
      fullName: _text(d['full_name']) ?? '',
      speciality: _text(d['speciality']),
      clinicName: _text(d['clinic_name']) ?? '',
      address: _text(d['address']) ?? '',
      city: _text(d['city']) ?? '',
      pincode: _text(d['pincode']) ?? '',
    ),
  );
}

/// Reads one visit (`book_visit`, `cancel_visit`, `move_visit`).
Visit? visitFrom(Object? raw) => _visit(raw);

/// Reads `my_visits()`, in the server's order (coming up first, soonest first; then the rest, newest first).
List<Visit> visitsFrom(Object? raw) => [for (final r in (raw is List ? raw : const [])) ?_visit(r)];

/// One visit on the doctor's day (PR10).
@immutable
class DayVisit {
  const DayVisit({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.visitorName,
    this.visitorAge,
    this.reason,
    required this.status,
    this.cancelledBy,
  });
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final String visitorName;
  final int? visitorAge;
  final String? reason;
  final VisitStatus status;
  final String? cancelledBy;

  DayVisit withStatus(VisitStatus s) => DayVisit(
    id: id,
    startsAt: startsAt,
    endsAt: endsAt,
    visitorName: visitorName,
    visitorAge: visitorAge,
    reason: reason,
    status: s,
    cancelledBy: cancelledBy,
  );
}

/// Reads `my_day()`, by time.
List<DayVisit> dayFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map &&
        r['id'] is String &&
        _time(r['starts_at']) != null &&
        _time(r['ends_at']) != null &&
        VisitStatus.of(r['status']) != null)
      DayVisit(
        id: r['id'] as String,
        startsAt: _time(r['starts_at'])!,
        endsAt: _time(r['ends_at'])!,
        visitorName: _text(r['visitor_name']) ?? '',
        visitorAge: r['visitor_age'] is int ? r['visitor_age'] as int : null,
        reason: _text(r['reason']),
        status: VisitStatus.of(r['status'])!,
        cancelledBy: _text(r['cancelled_by']),
      ),
]..sort((a, b) => a.startsAt.compareTo(b.startsAt));

/// What the doctor can mark next on a visit, on [today] (an India day), at [now] (PR-53, PR-54). The server's rule.
List<VisitStatus> marksFor(DayVisit v, DateTime now) {
  final onToday = istDay(v.startsAt) == istDay(now);
  final started = !v.startsAt.isAfter(now);
  return switch (v.status) {
    VisitStatus.booked => [if (onToday) VisitStatus.arrived, if (started) VisitStatus.missed],
    VisitStatus.arrived => [if (onToday) VisitStatus.done],
    VisitStatus.missed => [if (onToday) VisitStatus.arrived],
    VisitStatus.done || VisitStatus.cancelled => const [],
  };
}

/// The days patients can book: today and the next 13 (India days), with the doctor's open weekdays marked.
List<DateTime> bookingDays(DateTime now) {
  final today = istDay(now);
  return [for (var i = 0; i < 14; i++) today.add(Duration(days: i))];
}

/// The words of find and book.
abstract final class BookCopy {
  // FB1
  static const findLabel = 'FIND CARE';
  static const find = 'find a\ndoctor.';
  static const findLede =
      'Every doctor here is checked by a person at ApneDoctors: their council registration, '
      'their documents and their face.';
  static const search = 'Name, speciality or clinic';
  static const allCities = 'Every city';
  static const noneYet = 'no doctors\nyet.';
  static const noneYetWhy =
      'Doctors join once we’ve checked them. The first ones are being checked now. Look again '
      'soon.';
  static const noMatch = 'No verified doctor matches that yet. Try a name, a speciality like “skin”, or another city.';
  static const couldNotLoad = 'Doctors couldn’t load just now. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const hereNow = 'Here now';
  static String fee(int rupees) => rupees == 0 ? 'Free' : '₹$rupees';
  static String nextFree(DateTime? t, DateTime now) =>
      t == null ? 'No free times in the next 2 weeks' : 'Next free: ${when(t, now)}';

  // dates and times, in India time
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const longWeekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  /// "9:30 am".
  static String time(DateTime t) {
    final i = ist(t);
    return clock12(i.hour * 60 + i.minute);
  }

  /// "Today", "Tomorrow", or "Tue 3 Dec".
  static String day(DateTime t, DateTime now) {
    final d = istDay(t), today = istDay(now);
    final diff = d.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  }

  /// "Tue 3 Dec", never "Today".
  static String date(DateTime t) {
    final d = istDay(t);
    return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  }

  /// A day chip's two lines: "Tue" and "3".
  static String chipWeekday(DateTime day, DateTime now) => istDay(now) == day ? 'Today' : _weekdays[day.weekday - 1];
  static String chipMonth(DateTime day) => _months[day.month - 1];

  /// "Today, 9:30 am".
  static String when(DateTime t, DateTime now) => '${day(t, now)}, ${time(t)}';

  // FB2
  static const doctorLabel = 'THE DOCTOR';
  static const verified = 'Verified by ApneDoctors';
  static String registered(String? council, String? number) =>
      council == null || number == null ? 'Registration checked by a person' : 'Registered with $council · $number';
  static const practice = 'THE PRACTICE';
  static String visitLength(int m) => '$m-minute visits';
  static const speaks = 'Speaks';
  static const about = 'ABOUT';
  static const week = 'THEIR WEEK';
  static const closed = 'Closed';
  static const pickTime = 'PICK A TIME';
  static const indiaTime = 'Times are India time.';
  static const noTimesThatDay = 'No free times this day. Try another.';
  static const closedThatDay = 'They don’t see patients this day.';
  static const loadingTimes = 'Finding free times';
  static const couldNotLoadTimes = 'Free times couldn’t load. Try again.';
  static const pickATime = 'Pick a time';
  static String bookAt(DateTime t, DateTime now) => 'Book ${when(t, now)}';
  static String moveTo(DateTime t, DateTime now) => 'Move to ${when(t, now)}';
  static const own = 'This is your practice, as patients see it. You can’t book yourself.';
  static const gone = 'This doctor can’t take bookings right now.';
  static const couldNotLoadDoctor = 'This doctor’s page couldn’t load. Check your connection, then try again.';

  // FB3
  static const bookLabel = 'BOOK';
  static const who = 'who’s\nvisiting?';
  static const me = 'Me';
  static const someoneElse = 'Someone else';
  static const theirName = 'Their full name';
  static const theirNameHint = 'As the doctor should call them.';
  static const theirAge = 'Their age';
  static const reason = 'What’s it about? (optional)';
  static const reasonHint = 'In your own words, for the doctor. Up to 200 letters. Only the doctor reads it.';
  static const nameNeeded = 'Their full name, 2 letters or more.';
  static const ageNeeded = 'Their age, from 0 to 120.';
  static const reasonLong = 'Keep it to 200 letters.';
  static const payAtClinic = 'Pay at the clinic';
  static String feeLine(int rupees) =>
      rupees == 0 ? 'This visit is free.' : '₹$rupees, paid at the clinic. Nothing is paid in the app.';
  static String feeTitle(int rupees) => rupees == 0 ? 'Free visit' : '₹$rupees, paid at the clinic';
  static const nothingInApp = 'Nothing is paid in the app.';
  static const teenNote = 'Take a parent or a grown-up you trust with you to the visit.';
  static const book = 'Book this time';
  static const booking = 'Booking';

  /// What a refusal means, and what to do next.
  static String refused(String word) => switch (word) {
    'time_taken' => 'Someone just took that time. Go back and pick another.',
    'time_invalid' => 'That time isn’t free any more. Go back and pick another.',
    'already_booked' => 'You already have a visit with this doctor that day. Change that one instead.',
    'too_many' => 'You have 5 visits coming up. Cancel one before booking another.',
    'consent_needed' => 'Agree to your rules in You first; care needs your yes.',
    'doctor_unavailable' => gone,
    'own_practice' => own,
    'visit_not_open' => 'This visit can’t change now: it has started, or it was cancelled.',
    _ => 'That didn’t go through. Check your connection, then try again.',
  };

  // FB4
  static const booked = 'you’re\nbooked.';
  static const bookedLabel = 'BOOKED';
  static String forWhom(Visit v) =>
      v.forSelf ? 'For you' : 'For ${v.visitorName}${v.visitorAge == null ? '' : ', ${v.visitorAge}'}';
  static const yourVisits = 'See your visits';
  static const backToToday = 'Back to Today';
  static const bookedNote = 'It’s in your visits in Care. If plans change, change the time or cancel there.';

  // FB5
  static const careLabel = 'CARE';
  static const visits = 'your\nvisits.';
  static const comingUp = 'COMING UP';
  static const earlier = 'EARLIER';
  static const noVisits = 'No visits yet. When you book one, it’s here, with the time and where to go.';
  static const findADoctor = 'Find a doctor';
  static const couldNotLoadVisits = 'Your visits couldn’t load. Check your connection, then try again.';
  static String status(Visit v) => switch (v.status) {
    VisitStatus.booked => 'Booked',
    VisitStatus.arrived => 'At the clinic',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Missed',
    VisitStatus.cancelled => v.cancelledBy == 'doctor' ? 'Cancelled by the doctor' : 'Cancelled',
  };

  // the visit
  static const visitLabel = 'YOUR VISIT';
  static const where = 'WHERE';
  static const yourWords = 'IN YOUR WORDS';
  static const change = 'Change the time';
  static const cancel = 'Cancel this visit';
  static const cancelTitle = 'cancel\nthis visit?';
  static String cancelWhy(Visit v, DateTime now) =>
      '${v.doctor.fullName}, ${when(v.startsAt, now)}. The time goes back to other patients.';
  static const yesCancel = 'Yes, cancel it';
  static const keep = 'Keep it';
  static const cancelled = 'Cancelled. The time is free for someone else now.';
  static const moved = 'Moved. The new time is below.';
  static const doctorCancelled = 'The doctor cancelled this visit. Book another time when you’re ready.';
}

/// What booking, moving or cancelling came to.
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

abstract class BookService {
  /// Throws when unreachable.
  Future<List<FoundDoctor>> find({String? query, String? city});

  /// Null when they can't be booked. Throws when unreachable.
  Future<DoctorProfile?> doctor(String id);

  /// Throws when unreachable.
  Future<List<DateTime>> freeTimes(String doctorId, DateTime day);

  Future<BookResult> book({
    required String doctorId,
    required DateTime startsAt,
    bool forSelf = true,
    String? visitorName,
    int? visitorAge,
    String? reason,
  });

  /// Throws when unreachable.
  Future<List<Visit>> visits();
  Future<BookResult> cancel(String visitId);
  Future<BookResult> move(String visitId, DateTime startsAt);

  /// The doctor's day. Throws when unreachable.
  Future<List<DayVisit>> day(DateTime day);

  /// Null when marked; otherwise the refusal's word.
  Future<String?> mark(String visitId, VisitStatus status);
}

class SupabaseBookService implements BookService {
  SupabaseBookService(this._client);
  final SupabaseClient _client;

  static const _read = Duration(seconds: 10);
  static const _write = Duration(seconds: 15);

  Future<Object?> _rpc(String fn, Map<String, Object?> params, Duration limit) =>
      _client.rpc<dynamic>(fn, params: params).timeout(limit);

  @override
  Future<List<FoundDoctor>> find({String? query, String? city}) async =>
      foundFrom(await _rpc('find_doctors', {'q': query, 'city': city}, _read));

  @override
  Future<DoctorProfile?> doctor(String id) async => doctorFrom(await _rpc('doctor_page', {'doctor_id': id}, _read));

  @override
  Future<List<DateTime>> freeTimes(String doctorId, DateTime day) async =>
      timesFrom(await _rpc('doctor_free_times', {'doctor_id': doctorId, 'day': dayKey(day)}, _read));

  @override
  Future<BookResult> book({
    required String doctorId,
    required DateTime startsAt,
    bool forSelf = true,
    String? visitorName,
    int? visitorAge,
    String? reason,
  }) => _visitCall('book_visit', {
    'doctor_id': doctorId,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'for_self': forSelf,
    'visitor_name': forSelf ? null : visitorName?.trim(),
    'visitor_age': forSelf ? null : visitorAge,
    'reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
  });

  @override
  Future<List<Visit>> visits() async => visitsFrom(await _rpc('my_visits', const {}, _read));

  @override
  Future<BookResult> cancel(String visitId) => _visitCall('cancel_visit', {'visit_id': visitId});

  @override
  Future<BookResult> move(String visitId, DateTime startsAt) =>
      _visitCall('move_visit', {'visit_id': visitId, 'starts_at': startsAt.toUtc().toIso8601String()});

  @override
  Future<List<DayVisit>> day(DateTime day) async => dayFrom(await _rpc('my_day', {'day': dayKey(day)}, _read));

  @override
  Future<String?> mark(String visitId, VisitStatus status) async {
    try {
      await _rpc('mark_visit', {'visit_id': visitId, 'status': status.name}, _write);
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

final bookServiceProvider = Provider<BookService>((ref) => SupabaseBookService(ref.read(supabaseProvider)));

/// The clock the booking screens read "now" from. Tests set their own.
final bookClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
