import 'dart:async';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/pro/practice.dart';

import 'review_driver.dart' show ashaPractice;

/// "Now" in every booking test: Tuesday 1 December 2026, 10:00 am in India.
final bookNow = DateTime.utc(2026, 12, 1, 4, 30);

/// A moment in India time, as the server stores it (UTC).
DateTime indiaTime(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

/// Asha Rao: Monday to Saturday, 9 am to 1 pm, 15-minute visits.
final ashaHours = [for (var d = 1; d <= 6; d++) HoursRange(d, 9 * 60, 13 * 60)];

final ashaDoc = DoctorProfile(
  id: 'doc-ashaDoc',
  fullName: 'Asha Rao',
  speciality: 'General physician',
  council: 'Gujarat Medical Council',
  registrationNumber: 'G-28411',
  practice: ashaPractice,
  hours: ashaHours,
);

final kiranDoc = DoctorProfile(
  id: 'doc-kiranDoc',
  fullName: 'Kiran Desai',
  speciality: 'Skin',
  council: 'Maharashtra Medical Council',
  registrationNumber: 'M-55120',
  online: true,
  practice: const Practice(
    feeRupees: 300,
    clinicName: 'Desai Skin Care',
    address: '4 MG Road, Camp',
    city: 'Pune',
    pincode: '411001',
    languages: ['Marathi', 'English'],
    visitMinutes: 20,
  ),
  hours: [for (var d = 1; d <= 5; d++) HoursRange(d, 17 * 60, 19 * 60)],
);

FoundDoctor foundOf(DoctorProfile d, DateTime? next) => FoundDoctor(
  id: d.id,
  fullName: d.fullName,
  speciality: d.speciality,
  clinicName: d.practice.clinicName,
  city: d.practice.city,
  feeRupees: d.practice.feeRupees,
  languages: d.practice.languages,
  online: d.online,
  nextFree: next,
);

Visit visitOf(
  DoctorProfile d,
  DateTime starts, {
  String id = 'visit-1',
  VisitStatus status = VisitStatus.booked,
  bool forSelf = true,
  String name = 'Priya Sharma',
  int? age = 30,
  String? reason,
  String? cancelledBy,
}) => Visit(
  id: id,
  startsAt: starts,
  endsAt: starts.add(Duration(minutes: d.practice.visitMinutes)),
  forSelf: forSelf,
  visitorName: name,
  visitorAge: age,
  reason: reason,
  feeRupees: d.practice.feeRupees,
  status: status,
  cancelledBy: cancelledBy,
  doctor: VisitDoctor(
    id: d.id,
    fullName: d.fullName,
    speciality: d.speciality,
    clinicName: d.practice.clinicName,
    address: d.practice.address,
    city: d.practice.city,
    pincode: d.practice.pincode,
  ),
);

/// The server's booking rules, in memory: free times from the hours, one visit per time, change and cancel.
class FakeBookService implements BookService {
  FakeBookService({List<DoctorProfile>? doctors, List<Visit>? visits, List<DayVisit>? day, this.now})
    : doctors = doctors ?? [ashaDoc, kiranDoc],
      visits_ = [...?visits],
      day_ = [...?day];

  final List<DoctorProfile> doctors;
  final List<Visit> visits_;
  final List<DayVisit> day_;
  final DateTime? now;
  bool unreachable = false;

  /// The next booking, move or cancel is refused with this word.
  BookRefused? refuse;

  /// The next mark is refused with this word.
  String? refuseMark;
  final finds = <(String?, String?)>[];
  final booked = <({String doctor, DateTime at, bool self, String? name, int? age, String? reason})>[];
  final marked = <(String, VisitStatus)>[];

  /// Times someone else took after the page loaded (FB-12).
  final takenElsewhere = <DateTime>{};

  DateTime get _now => now ?? bookNow;

  @override
  Future<List<FoundDoctor>> find({String? query, String? city}) async {
    if (unreachable) throw TimeoutException('offline');
    finds.add((query, city));
    final q = query?.toLowerCase();
    final found = [
      for (final d in doctors)
        if ((q == null ||
                d.fullName.toLowerCase().contains(q) ||
                (d.speciality?.toLowerCase().contains(q) ?? false) ||
                d.practice.clinicName.toLowerCase().contains(q)) &&
            (city == null || d.practice.city.toLowerCase() == city.toLowerCase()))
          foundOf(d, await _soonest(d)),
    ];
    found.sort((a, b) {
      if (a.nextFree == null) return 1;
      if (b.nextFree == null) return -1;
      return a.nextFree!.compareTo(b.nextFree!);
    });
    return found;
  }

  Future<DateTime?> _soonest(DoctorProfile d) async {
    for (final day in bookingDays(_now)) {
      final t = _free(d, day);
      if (t.isNotEmpty) return t.first;
    }
    return null;
  }

  List<DateTime> _free(DoctorProfile d, DateTime day) {
    final out = <DateTime>[];
    for (final h in d.hours.where((h) => h.weekday == day.weekday)) {
      for (var m = h.starts; m + d.practice.visitMinutes <= h.ends; m += d.practice.visitMinutes) {
        final at = DateTime.utc(
          day.year,
          day.month,
          day.day,
          m ~/ 60,
          m % 60,
        ).subtract(const Duration(hours: 5, minutes: 30));
        if (at.isBefore(_now.add(const Duration(minutes: 30)))) continue;
        if (visits_.any((v) => v.doctor.id == d.id && v.startsAt == at && v.status != VisitStatus.cancelled)) continue;
        out.add(at);
      }
    }
    return out;
  }

  @override
  Future<DoctorProfile?> doctor(String id) async {
    if (unreachable) throw TimeoutException('offline');
    for (final d in doctors) {
      if (d.id == id) return d;
    }
    return null;
  }

  @override
  Future<List<DateTime>> freeTimes(String doctorId, DateTime day) async {
    if (unreachable) throw TimeoutException('offline');
    final d = await doctor(doctorId);
    return d == null ? const [] : _free(d, day);
  }

  BookRefused? _takeRefusal() {
    final r = refuse;
    refuse = null;
    return r;
  }

  @override
  Future<BookResult> book({
    required String doctorId,
    required DateTime startsAt,
    bool forSelf = true,
    String? visitorName,
    int? visitorAge,
    String? reason,
  }) async {
    if (unreachable) return const BookRefused('failed');
    final r = _takeRefusal();
    if (r != null) return r;
    if (takenElsewhere.contains(startsAt)) return const BookRefused('time_taken');
    final d = (await doctor(doctorId))!;
    booked.add((doctor: doctorId, at: startsAt, self: forSelf, name: visitorName, age: visitorAge, reason: reason));
    final v = visitOf(
      d,
      startsAt,
      id: 'visit-${visits_.length + 1}',
      forSelf: forSelf,
      name: forSelf ? 'Priya Sharma' : visitorName!,
      age: forSelf ? 30 : visitorAge,
      reason: (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
    );
    visits_.add(v);
    return BookDone(v);
  }

  @override
  Future<List<Visit>> visits() async {
    if (unreachable) throw TimeoutException('offline');
    final coming = visits_.where((v) => v.open(_now)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final rest = visits_.where((v) => !v.open(_now)).toList()..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    return [...coming, ...rest];
  }

  Visit _with(Visit v, {DateTime? startsAt, VisitStatus? status, String? cancelledBy}) => visitOf(
    doctors.firstWhere((d) => d.id == v.doctor.id),
    startsAt ?? v.startsAt,
    id: v.id,
    status: status ?? v.status,
    forSelf: v.forSelf,
    name: v.visitorName,
    age: v.visitorAge,
    reason: v.reason,
    cancelledBy: cancelledBy ?? v.cancelledBy,
  );

  @override
  Future<BookResult> cancel(String visitId) async {
    if (unreachable) return const BookRefused('failed');
    final r = _takeRefusal();
    if (r != null) return r;
    final i = visits_.indexWhere((v) => v.id == visitId);
    final v = _with(visits_[i], status: VisitStatus.cancelled, cancelledBy: 'patient');
    visits_[i] = v;
    return BookDone(v);
  }

  @override
  Future<BookResult> move(String visitId, DateTime startsAt) async {
    if (unreachable) return const BookRefused('failed');
    final r = _takeRefusal();
    if (r != null) return r;
    final i = visits_.indexWhere((v) => v.id == visitId);
    final v = _with(visits_[i], startsAt: startsAt);
    visits_[i] = v;
    return BookDone(v);
  }

  @override
  Future<List<DayVisit>> day(DateTime day) async {
    if (unreachable) throw TimeoutException('offline');
    return [
      for (final v in day_)
        if (istDay(v.startsAt) == day) v,
    ];
  }

  @override
  Future<String?> mark(String visitId, VisitStatus status) async {
    if (unreachable) return 'failed';
    final r = refuseMark;
    refuseMark = null;
    if (r != null) return r;
    marked.add((visitId, status));
    final i = day_.indexWhere((v) => v.id == visitId);
    if (i >= 0) day_[i] = day_[i].withStatus(status);
    return null;
  }
}
