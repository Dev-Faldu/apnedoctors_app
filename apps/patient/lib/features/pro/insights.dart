import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';

/// P10a · insights, your practice (deep 13): counts by week from the verified doctor's own visits
/// (`my_practice_weeks`, deployed 2026-12-24). Counts only: the server never sends a patient's name, age or words.

/// One week, Monday to Sunday in India (this week up to today).
@immutable
class PracticeWeek {
  const PracticeWeek({
    required this.week,
    this.booked = 0,
    this.seen = 0,
    this.missed = 0,
    this.cancelledByPatient = 0,
    this.cancelledByYou = 0,
    this.followUps = 0,
    this.waitMinutes,
  });

  /// The week's Monday (a date, no time).
  final DateTime week;
  final int booked;
  final int seen;
  final int missed;
  final int cancelledByPatient;
  final int cancelledByYou;
  final int followUps;

  /// The middle wait from checking in to the room, in minutes; null when nobody checked in and was seen.
  final int? waitMinutes;

  bool get quiet => booked == 0 && cancelledByPatient == 0 && cancelledByYou == 0;
}

/// Reads `my_practice_weeks()`. Pure; anything malformed is left out.
List<PracticeWeek> practiceWeeksFrom(Object? raw) {
  int n(Object? v) => v is num ? v.toInt() : 0;
  return [
    for (final w in raw is List ? raw : const [])
      if (w is Map && w['week'] is String && DateTime.tryParse(w['week'] as String) != null)
        PracticeWeek(
          week: DateTime.parse(w['week'] as String),
          booked: n(w['booked']),
          seen: n(w['seen']),
          missed: n(w['missed']),
          cancelledByPatient: n(w['cancelled_by_patient']),
          cancelledByYou: n(w['cancelled_by_you']),
          followUps: n(w['follow_ups']),
          waitMinutes: w['wait_minutes'] is num ? (w['wait_minutes'] as num).toInt() : null,
        ),
  ];
}

abstract class InsightsService {
  /// The last [count] weeks, oldest first. Throws when unreachable or refused (`not_a_verified_doctor`).
  Future<List<PracticeWeek>> weeks({int count = 8});
}

class SupabaseInsightsService implements InsightsService {
  SupabaseInsightsService(this._client);
  final SupabaseClient _client;

  @override
  Future<List<PracticeWeek>> weeks({int count = 8}) async => practiceWeeksFrom(
    await _client.rpc<dynamic>('my_practice_weeks', params: {'weeks': count}).timeout(const Duration(seconds: 15)),
  );
}

/// The atlas's and the tests' insights: fixed weeks, or unreachable.
class MemoryInsightsService implements InsightsService {
  MemoryInsightsService({List<PracticeWeek>? weeks, this.offline = false}) : _weeks = weeks ?? const [];
  final List<PracticeWeek> _weeks;
  bool offline;
  int reads = 0;

  @override
  Future<List<PracticeWeek>> weeks({int count = 8}) async {
    reads++;
    if (offline) throw StateError('offline');
    return _weeks.length <= count ? _weeks : _weeks.sublist(_weeks.length - count);
  }
}

final insightsServiceProvider = Provider<InsightsService>((ref) => SupabaseInsightsService(ref.read(supabaseProvider)));
