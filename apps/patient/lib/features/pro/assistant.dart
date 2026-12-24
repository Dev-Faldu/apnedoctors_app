// The doctor's assistant (deep 13, PAI1 and PAILOG): answers about her own day and weeks by fixed rules on the phone
// (no model sees her patients), one thing it does with her yes (pause new bookings till the end of today, and take them
// again), and its log on the server (`pro_log`, `my_pro_log`: fixed codes only, never her words). Anything else she
// asks is said honestly: it switches on with ApneDoctors' private AI.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart';
import 'insights.dart';

/// What the assistant can answer by itself.
enum ProAsk {
  next('Who’s next?'),
  waiting('How many are waiting?'),
  seenToday('How many have I seen today?'),
  followUps('Follow-ups this week?'),
  missed('Who didn’t come this week?'),
  wait('How long is the wait this week?');

  const ProAsk(this.label);
  final String label;

  ProDid get logged => switch (this) {
    next => ProDid.answeredNext,
    waiting => ProDid.answeredWaiting,
    seenToday => ProDid.answeredSeenToday,
    followUps => ProDid.answeredFollowUps,
    missed => ProDid.answeredMissed,
    wait => ProDid.answeredWait,
  };
}

/// What the log keeps: fixed codes, as the server allows them.
enum ProDid {
  answeredNext('answered_next', 'Answered who’s next'),
  answeredWaiting('answered_waiting', 'Answered how many are waiting'),
  answeredSeenToday('answered_seen_today', 'Answered how many you’ve seen today'),
  answeredFollowUps('answered_follow_ups', 'Answered this week’s follow-ups'),
  answeredMissed('answered_missed', 'Answered who didn’t come this week'),
  answeredWait('answered_wait', 'Answered this week’s wait'),
  paused('paused_bookings', 'Paused new bookings till the end of the day'),
  resumed('took_bookings_again', 'Took bookings again');

  const ProDid(this.wire, this.words);
  final String wire;
  final String words;

  static ProDid? from(Object? w) {
    for (final d in values) {
      if (d.wire == w) return d;
    }
    return null;
  }
}

@immutable
class ProLogEntry {
  const ProLogEntry(this.did, this.at);
  final ProDid did;
  final DateTime at;
}

List<ProLogEntry> proLogFrom(Object? raw) => [
  for (final r in raw is List ? raw : const [])
    if (r is Map && ProDid.from(r['what']) != null && r['at'] is String && DateTime.tryParse(r['at'] as String) != null)
      ProLogEntry(ProDid.from(r['what'])!, DateTime.parse(r['at'] as String)),
];

/// The words she typed, matched to what the assistant can answer; null when it can't (said honestly).
ProAsk? proAskFrom(String typed) {
  final t = typed.toLowerCase().replaceAll(RegExp('[’‘]'), "'");
  bool has(String p) => RegExp(p).hasMatch(t);
  if (has(r"didn'?t come|no[- ]?show|missed|absent")) return ProAsk.missed;
  if (has(r'follow[- ]?ups?')) return ProAsk.followUps;
  if (has(r'\bnext\b')) return ProAsk.next;
  if (has(r'\bwait(ing)?\b.*\b(how many|count|people|patients)\b|\b(how many|who)\b.*\bwaiting\b|\bqueue\b')) {
    return ProAsk.waiting;
  }
  if (has(r'\bwait|how long')) return ProAsk.wait;
  if (has(r'\b(seen|saw|see)\b.*\btoday\b|\btoday\b.*\b(seen|saw)\b|\bdone today\b')) return ProAsk.seenToday;
  return null;
}

/// Whether the words ask it to pause new bookings, or to take them again.
bool asksToPause(String typed) =>
    RegExp(r'\b(pause|stop|hold|close)\b.*\bbook|\bno (more|new) (bookings|patients)\b').hasMatch(typed.toLowerCase());

bool asksToResume(String typed) =>
    RegExp(r'\b(resume|restart|open|take|start)\b.*\bbookings?\b.*\b(again|back)?').hasMatch(typed.toLowerCase()) &&
    !asksToPause(typed);

/// The answer, from her day as read and her weeks as read, in fixed sentences. Names only her own patients, to her.
String proAnswer(ProAsk ask, {MyDay? day, List<PracticeWeek>? weeks}) {
  String plural(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';
  final visits = day?.visits ?? const <DayVisit>[];
  final week = weeks == null || weeks.isEmpty ? null : weeks.last;
  switch (ask) {
    case ProAsk.next:
      if (day == null) return 'I can’t read today yet.';
      final open = [
        for (final v in visits)
          if (const {
            VisitStatus.inRoom,
            VisitStatus.called,
            VisitStatus.checkedIn,
            VisitStatus.booked,
          }.contains(v.status))
            v,
      ];
      int rank(DayVisit v) => switch (v.status) {
        VisitStatus.inRoom => 0,
        VisitStatus.called => 1,
        VisitStatus.checkedIn => 2,
        _ => 3,
      };
      open.sort((a, b) => rank(a) != rank(b) ? rank(a).compareTo(rank(b)) : a.token.compareTo(b.token));
      if (open.isEmpty) return 'Nobody’s waiting. Everyone booked today has been seen.';
      final v = open.first;
      final who = [v.visitorName, if (v.visitorAge != null) '${v.visitorAge}'].join(', ');
      final where = switch (v.status) {
        VisitStatus.inRoom => 'in your room now',
        VisitStatus.called => 'called in',
        VisitStatus.checkedIn => 'here, checked in',
        _ => 'booked, not here yet',
      };
      return 'Token ${v.token}, $who, $where.';
    case ProAsk.waiting:
      if (day == null) return 'I can’t read today yet.';
      final here = visits.where((v) => v.status == VisitStatus.checkedIn).length;
      final booked = visits.where((v) => v.status == VisitStatus.booked).length;
      return '${plural(here, 'person is', 'people are')} here and waiting. ${plural(booked, 'more is', 'more are')} booked '
          'and not here yet.';
    case ProAsk.seenToday:
      if (day == null) return 'I can’t read today yet.';
      final seen = visits.where((v) => v.status == VisitStatus.done).length;
      final missed = visits.where((v) => v.status == VisitStatus.missed).length;
      return 'You’ve seen ${plural(seen, 'person', 'people')} today'
          '${missed == 0 ? '' : ', and ${plural(missed, 'person', 'people')} didn’t come'}.';
    case ProAsk.followUps:
      if (week == null) return 'I can’t read this week yet.';
      return week.followUps == 0
          ? 'No follow-ups seen this week yet.'
          : '${plural(week.followUps, 'follow-up', 'follow-ups')} seen this week.';
    case ProAsk.missed:
      if (week == null) return 'I can’t read this week yet.';
      return week.missed == 0
          ? 'Everyone booked this week came, so far.'
          : '${plural(week.missed, 'person', 'people')} didn’t come this week. The names are in your day.';
    case ProAsk.wait:
      if (week == null) return 'I can’t read this week yet.';
      final m = week.waitMinutes;
      return m == null
          ? 'Nobody’s been checked in and seen this week yet, so there’s no wait to tell.'
          : 'The middle wait this week, from checking in to your room, is about $m minutes.';
  }
}

/// The end of today in India, for "pause till the end of today".
DateTime endOfIndiaDay([DateTime? now]) {
  final ist = istDay(now ?? clock.now());
  // midnight IST is 18:30 UTC the day before
  return DateTime.utc(ist.year, ist.month, ist.day + 1).subtract(const Duration(hours: 5, minutes: 30));
}

abstract class ProAssistantService {
  /// Notes one thing the assistant answered or did. Null when kept; otherwise the refusal's word.
  Future<String?> log(ProDid did);

  /// Her log, newest first.
  Future<List<ProLogEntry>> mine();
}

class SupabaseProAssistantService implements ProAssistantService {
  SupabaseProAssistantService(this._client);
  final SupabaseClient _client;

  @override
  Future<String?> log(ProDid did) async {
    try {
      await _client.rpc<dynamic>('pro_log', params: {'what': did.wire}).timeout(const Duration(seconds: 15));
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } on Object {
      return 'failed';
    }
  }

  @override
  Future<List<ProLogEntry>> mine() async =>
      proLogFrom(await _client.rpc<dynamic>('my_pro_log').timeout(const Duration(seconds: 15)));
}

/// The server's log in memory (the atlas, tests).
class MemoryProAssistantService implements ProAssistantService {
  MemoryProAssistantService({List<ProLogEntry>? log, this.offline = false}) : entries = [...?log];
  final List<ProLogEntry> entries;
  bool offline;

  @override
  Future<String?> log(ProDid did) async {
    if (offline) return 'failed';
    entries.insert(0, ProLogEntry(did, clock.now()));
    return null;
  }

  @override
  Future<List<ProLogEntry>> mine() async {
    if (offline) throw StateError('offline');
    return List.unmodifiable(entries);
  }
}

final proAssistantServiceProvider = Provider<ProAssistantService>(
  (ref) => SupabaseProAssistantService(ref.read(supabaseProvider)),
);
