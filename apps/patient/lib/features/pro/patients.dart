import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';

/// PLIST · the patient list (deep 11): the verified doctor's own patients from her own visits (`my_patients`,
/// deployed 2026-12-24). One per person she has seen or will see; what needs her comes from its source (a Worse in
/// the next morning's check-in in the last 14 days, a review she set that has come due with nothing booked since).
/// The server never sends a phone number or an account's id; [key] is an opaque handle for this list.

/// Why someone needs her, in the plan's order (PLIST-01). Reports and messages join once they exist.
enum PatientNeed { worse, review }

@immutable
class MyPatient {
  const MyPatient({
    required this.key,
    required this.name,
    this.age,
    this.seen = 0,
    this.lastSeen,
    this.todayToken,
    this.todayStatus,
    this.next,
    this.worseOn,
    this.reviewOn,
  });

  final String key;
  final String name;
  final int? age;

  /// Visits seen (done) with her.
  final int seen;
  final DateTime? lastSeen;

  /// Today's token and where it stands (`booked`, `checked_in`, `called`, `in_room`, `done`, `missed`).
  final int? todayToken;
  final String? todayStatus;

  /// The next visit after today, booked.
  final DateTime? next;
  final DateTime? worseOn;
  final DateTime? reviewOn;

  /// What needs her first: a Worse before a review (PLIST-01).
  PatientNeed? get need => worseOn != null
      ? PatientNeed.worse
      : reviewOn != null
      ? PatientNeed.review
      : null;

  /// "Kamla Sharma, 61", or the name alone when no age was booked.
  String get who => age == null ? name : '$name, $age';
}

DateTime? _day(Object? v) => v is String ? DateTime.tryParse(v) : null;

List<MyPatient> patientsFrom(Object? raw) => [
  for (final p in raw is List ? raw : const [])
    if (p is Map && p['key'] is String && p['name'] is String)
      MyPatient(
        key: p['key'] as String,
        name: p['name'] as String,
        age: (p['age'] as num?)?.toInt(),
        seen: (p['seen'] as num?)?.toInt() ?? 0,
        lastSeen: _day(p['last_seen']),
        todayToken: (p['today_token'] as num?)?.toInt(),
        todayStatus: p['today_status'] as String?,
        next: _day(p['next']),
        worseOn: _day(p['worse_on']),
        reviewOn: _day(p['review_on']),
      ),
];

/// Any case, any part of the name from a word's start, or today's token (PLIST-02).
bool patientMatches(MyPatient p, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final digits = q.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (RegExp(r'^\d+$').hasMatch(digits)) return p.todayToken?.toString() == digits;
  final name = p.name.toLowerCase();
  return name.startsWith(q) || name.split(RegExp(r'\s+')).any((w) => w.startsWith(q));
}

/// Needs her first (a Worse, then a review due, each oldest first), then everyone else as the server sent them (the
/// most recent first).
({List<MyPatient> needs, List<MyPatient> rest}) patientsByNeed(List<MyPatient> all) {
  final needs =
      [
        for (final p in all)
          if (p.need != null) p,
      ]..sort((a, b) {
        final k = a.need!.index.compareTo(b.need!.index);
        if (k != 0) return k;
        final da = a.worseOn ?? a.reviewOn!, db = b.worseOn ?? b.reviewOn!;
        return da.compareTo(db);
      });
  return (
    needs: needs,
    rest: [
      for (final p in all)
        if (p.need == null) p,
    ],
  );
}

abstract class PatientsService {
  /// Her patients, the most recent first. Throws when unreachable or refused (`not_a_verified_doctor`).
  Future<List<MyPatient>> mine();
}

class SupabasePatientsService implements PatientsService {
  SupabasePatientsService(this._client);
  final SupabaseClient _client;

  @override
  Future<List<MyPatient>> mine() async =>
      patientsFrom(await _client.rpc<dynamic>('my_patients').timeout(const Duration(seconds: 15)));
}

/// The atlas's and the tests' list: fixed patients, or unreachable.
class MemoryPatientsService implements PatientsService {
  MemoryPatientsService({List<MyPatient>? patients, this.offline = false}) : _patients = patients ?? const [];
  final List<MyPatient> _patients;
  bool offline;
  int reads = 0;

  @override
  Future<List<MyPatient>> mine() async {
    reads++;
    if (offline) throw StateError('offline');
    return _patients;
  }
}

final patientsServiceProvider = Provider<PatientsService>((ref) => SupabasePatientsService(ref.read(supabaseProvider)));
