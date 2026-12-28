// S9, OB-GYN's pregnancy line (deep 12; `20261229110000_pro_tool_pregnancy`, PG-01 … PG-07): how she dated the
// pregnancy, the stops on her plan at their weeks, each stop marked done on its day with what was filed, the line
// closed. The weeks are worked out here from the due date she set (40 weeks less the days to it), the formula named.
// Under the PCPNDT Act no tool records or shows the baby's sex: there is no field for it, and words that would tell it
// are refused here and on the server. Nothing here says what a result means.

import 'package:flutter/foundation.dart';

import '../book/book.dart' show BookCopy;
import '../partners/imaging.dart' show tellsSex;
import 'tools.dart' show ToolEntry;

export '../partners/imaging.dart' show tellsSex;

DateTime _d(DateTime t) => DateTime.utc(t.year, t.month, t.day);

/// A day as the server keeps it ('2026-08-04'), or null for anything that isn't a real day.
DateTime? isoDay(Object? v) {
  if (v is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) return null;
  final d = DateTime.tryParse(v);
  if (d == null || d.toIso8601String().substring(0, 10) != v) return null;
  return DateTime.utc(d.year, d.month, d.day);
}

/// Naegele's rule: the due date is the first day of the last period plus 280 days.
DateTime naegele(DateTime lmp) => _d(lmp).add(const Duration(days: 280));

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

/// S9's own fields, as the server checks them (`private.pro_tool_entry_ok`): nothing kept that the tool doesn't name.
bool pregnancyEntryOk(String kind, Map<String, Object?> d, DateTime today) {
  bool only(Set<String> keys) => d.keys.every(keys.contains);
  bool whole(Object? v) => v is num && v == v.roundToDouble();
  switch (kind) {
    case 'pregnancy':
      if (d.length != 3 || !const {'lmp', 'scan'}.contains(d['dated_by'])) return false;
      final dated = isoDay(d['dated_on']);
      final due = isoDay(d['due_on']);
      if (dated == null || due == null) return false;
      final gap = due.difference(dated).inDays;
      final t = _d(today);
      return !dated.isAfter(t) &&
          !due.isBefore(t.subtract(const Duration(days: 60))) &&
          (d['dated_by'] == 'lmp' ? gap >= 250 && gap <= 310 : gap >= 7 && gap <= 280);
    case 'stop':
      if (!only({'week', 'until_week', 'kind', 'what'})) return false;
      final w = d['week'];
      final what = d['what'];
      if (!whole(w) || (w! as num) < 4 || (w as num) > 42) return false;
      if (!const {'visit', 'scan', 'test'}.contains(d['kind']) || what is! String) return false;
      if (d.containsKey('until_week')) {
        final u = d['until_week'];
        if (!whole(u) || (u! as num) <= w || (u as num) > 42) return false;
      }
      final t = what.trim();
      return t.length >= 2 && t.length <= 80 && !tellsSex(what);
    case 'done':
      if (!only({'stop', 'filed'}) || d['stop'] is! String || !_uuid.hasMatch(d['stop']! as String)) return false;
      if (d.containsKey('filed')) {
        final f = d['filed'];
        return f is String && f.trim().isNotEmpty && f.trim().length <= 300 && !tellsSex(f);
      }
      return true;
    case 'closed':
      return d.isEmpty;
  }
  return false;
}

enum StopKind { visit, scan, test }

/// Where a stop on her plan stands today.
enum StopState { done, now, ahead, passed }

/// How she dated the pregnancy, and the due date as she set it.
@immutable
class PregDating {
  const PregDating({
    required this.id,
    required this.byScan,
    required this.datedOn,
    required this.dueOn,
    required this.madeAt,
  });

  final String id;
  final bool byScan;
  final DateTime datedOn;
  final DateTime dueOn;
  final DateTime madeAt;

  /// Days of the pregnancy on [today]: 280 less the days to the due date.
  int days(DateTime today) => 280 - _d(dueOn).difference(_d(today)).inDays;

  /// The due date is exactly Naegele's from the first day of the last period.
  bool get byNaegele => !byScan && dueOn == naegele(datedOn);

  /// The first day of week [w] (w weeks and 0 days).
  DateTime weekStart(int w) => _d(dueOn).subtract(Duration(days: 280 - w * 7));
}

/// A stop on her plan, at a week or a window of weeks, in her words.
@immutable
class PregStop {
  const PregStop({
    required this.id,
    required this.week,
    this.until,
    required this.kind,
    required this.what,
    required this.madeAt,
  });

  final String id;
  final int week;
  final int? until;
  final StopKind kind;
  final String what;
  final DateTime madeAt;

  int get last => until ?? week;
}

/// A stop done on a day, with what was filed, in her words.
@immutable
class PregDone {
  const PregDone({required this.id, required this.stopId, required this.on, this.filed});

  final String id;
  final String stopId;
  final DateTime on;
  final String? filed;
}

/// One pregnancy line as her entries make it: everything since the last time she closed a line.
@immutable
class PregnancyRecord {
  const PregnancyRecord({this.dating, this.stops = const [], this.done = const {}, this.closedOn});

  factory PregnancyRecord.from(List<ToolEntry> entries) {
    final live = [
      for (final e in entries)
        if (!e.struck) e,
    ]..sort((a, b) => a.madeAt.compareTo(b.madeAt));
    final closes = [
      for (final e in live)
        if (e.kind == 'closed') e,
    ];
    final closedAt = closes.lastOrNull?.madeAt;
    final line = [
      for (final e in live)
        if (closedAt == null || e.madeAt.isAfter(closedAt)) e,
    ];
    PregDating? dating;
    final stops = <PregStop>[];
    final done = <String, PregDone>{};
    for (final e in line) {
      final d = e.data;
      switch (e.kind) {
        case 'pregnancy':
          final dated = isoDay(d['dated_on']);
          final due = isoDay(d['due_on']);
          if (dated != null && due != null) {
            dating = PregDating(
              id: e.id,
              byScan: d['dated_by'] == 'scan',
              datedOn: dated,
              dueOn: due,
              madeAt: e.madeAt,
            );
          }
        case 'stop':
          final kind = StopKind.values.where((k) => k.name == d['kind']).firstOrNull;
          if (d['week'] is num && kind != null && d['what'] is String) {
            stops.add(
              PregStop(
                id: e.id,
                week: (d['week'] as num).toInt(),
                until: d['until_week'] is num ? (d['until_week'] as num).toInt() : null,
                kind: kind,
                what: (d['what'] as String).trim(),
                madeAt: e.madeAt,
              ),
            );
          }
        case 'done':
          if (d['stop'] is String) {
            done[d['stop'] as String] = PregDone(
              id: e.id,
              stopId: d['stop'] as String,
              on: e.at,
              filed: d['filed'] is String ? (d['filed'] as String).trim() : null,
            );
          }
      }
    }
    stops.sort((a, b) => a.week != b.week ? a.week.compareTo(b.week) : a.madeAt.compareTo(b.madeAt));
    final ids = {for (final s in stops) s.id};
    done.removeWhere((k, _) => !ids.contains(k));
    // a line closed and nothing new started since
    final closed = closedAt != null && line.isEmpty ? closes.last.at : null;
    return PregnancyRecord(dating: dating, stops: stops, done: done, closedOn: closed);
  }

  final PregDating? dating;

  /// Her plan, by week.
  final List<PregStop> stops;

  /// The done mark of each stop, by the stop's id.
  final Map<String, PregDone> done;

  /// The day she closed the line, while nothing new has started since.
  final DateTime? closedOn;

  bool get closed => closedOn != null;

  StopState stateOf(PregStop s, DateTime today) {
    if (done.containsKey(s.id)) return StopState.done;
    final d = dating;
    if (d == null) return StopState.ahead;
    final days = d.days(today);
    if (days < s.week * 7) return StopState.ahead;
    if (days <= s.last * 7 + 6) return StopState.now;
    return StopState.passed;
  }

  /// Stops whose weeks have passed and that aren't marked done.
  List<PregStop> passed(DateTime today) => [
    for (final s in stops)
      if (stateOf(s, today) == StopState.passed) s,
  ];
}

String _dm(DateTime d) => '${d.day} ${BookCopy.chipMonth(d)}';
String _dmy(DateTime d) => '${d.day} ${BookCopy.chipMonth(d)} ${d.year}';

/// Her own words with their first letter made small, unless they start with a short name in capitals (NT, OGTT).
String _small(String s) => s.length > 1 && s[1] == s[1].toLowerCase() && s[0] != s[0].toLowerCase()
    ? '${s[0].toLowerCase()}${s.substring(1)}'
    : s;

abstract final class PregnancyWords {
  static const title = 'Pregnancy line';
  static const openLine = 'The pregnancy line opens for one patient, from their page in your patients.';
  static const reading = 'Reading the pregnancy line';
  static const thisPatient = 'This patient';

  static String weeks(int days) {
    if (days < 0) return 'Before week 1 by this due date';
    final w = days ~/ 7;
    final r = days % 7;
    final ws = w == 1 ? '1 week' : '$w weeks';
    return r == 0 ? '$ws today' : '$ws ${r == 1 ? '1 day' : '$r days'} today';
  }

  static String dated(PregDating d) => d.byScan
      ? 'Dated by a scan on ${_dmy(d.datedOn)} · due ${_dmy(d.dueOn)}'
      : 'Dated from the last period, ${_dmy(d.datedOn)} · due ${_dmy(d.dueOn)}';
  static const formula = 'Weeks from the due date: 40 weeks less the days to it.';
  static const byRule = 'Due date by Naegele’s rule: the first day of the last period + 280 days.';
  static const asSet = 'Due date as you set it.';

  static const setTitle = 'How is this pregnancy dated?';
  static const setLine = 'Every week here is worked out from the due date, so nothing is shown until it’s set.';
  static const addDating = 'Add the dating';
  static const byLmp = 'Last period';
  static const byScan = 'Dating scan';
  static const lmpDay = 'First day of the last period';
  static const scanDay = 'Day of the scan';
  static const dueDay = 'Due date';
  static String dueByRule(DateTime d) => 'Due ${_dmy(d)} by Naegele’s rule. Change it for her cycle if you need to.';
  static const useRule = 'Use Naegele’s';
  static const dueWrong = 'That due date doesn’t follow from the day above. Check both.';

  static const key = 'One bead a week. Bigger beads are stops on your plan: filled once done, a ring while to come.';
  static const passedTitle = 'Past its weeks, not marked done';
  static String passedLine(PregStop s, PregDating d) =>
      'Week ${s.last} ended ${_dm(d.weekStart(s.last + 1).subtract(const Duration(days: 1)))}.';
  static String wrote(String first, DateTime at) => 'You wrote to $first on ${_dm(at)}.';
  static String writeAgain(DateTime at) =>
      'One note in three days: you can write again from ${_dm(at.add(const Duration(days: 3)))}.';
  static const remind = 'Remind';
  static const offer = 'Offer a time';

  static String stopTitle(PregStop s) =>
      s.until == null ? 'Week ${s.week} · ${s.what}' : 'Weeks ${s.week}–${s.until} · ${s.what}';
  static String stopLine(PregStop s, StopState st, PregnancyRecord r) {
    final d = r.dating;
    final done = r.done[s.id];
    return switch (st) {
      StopState.done => done?.filed == null ? 'Done ${_dmy(done!.on)}' : 'Done ${_dmy(done!.on)} · ${done.filed}',
      StopState.now when d != null => 'Now, to ${_dm(d.weekStart(s.last + 1).subtract(const Duration(days: 1)))}',
      StopState.ahead when d != null => 'From ${_dm(d.weekStart(s.week))}',
      StopState.passed when d != null =>
        'Ended ${_dm(d.weekStart(s.last + 1).subtract(const Duration(days: 1)))} · not marked done',
      _ => kindWord(s.kind),
    };
  }

  static String kindWord(StopKind k) => switch (k) {
    StopKind.visit => 'A visit',
    StopKind.scan => 'A scan',
    StopKind.test => 'A test',
  };

  static const plan = 'Your plan';
  static const noStops = 'No stops on the plan yet. Add each visit, scan and test at its week.';
  static const addStop = 'Add a stop';
  static const atWeek = 'At week';
  static const window = 'A window of weeks';
  static const untilWeek = 'Until week';
  static const what = 'What it is, in your words';
  static const whatHint = 'Anomaly scan';
  static const whatShort = 'Write what it is in 2 to 80 letters.';
  static const markDone = 'Mark it done';
  static const doneOn = 'The day it happened';
  static const filed = 'What was filed (optional)';
  static const filedHint = 'As filed. Nothing here says what it means.';
  static const filedLong = 'Keep it to 300 letters.';
  static const sexRefused = 'Under the PCPNDT Act, words that could tell the baby’s sex can’t be kept here.';
  static const save = 'Save';
  static const doneWrong = 'The done mark isn’t right';
  static const stopWrong = 'This stop isn’t right';

  static const dating = 'How it’s dated';
  static const change = 'Change';
  static const close = 'Close this line';
  static const closeAsk = 'Close the pregnancy line?';
  static const closeLine =
      'The line and its plan stay as they are. No reason is asked or kept. A new line can start later.';
  static const closeIt = 'Close the line';
  static String closedOn(DateTime d) => 'This line was closed on ${_dmy(d)}.';
  static const newLine = 'Start a new line';

  static const law =
      'Under the PCPNDT Act no tool here records or shows the baby’s sex. There is no field for it, and words that '
      'would tell it are refused.';
  static const rule = 'Every stop is from your plan; results as filed. Nothing here says what a result means.';

  /// Her note about the stops passed, drafted from her own words and hers to change.
  static String draft(String first, List<PregStop> passed, String? doctor, {String? offer}) {
    final what = [for (final s in passed) 'the ${_small(s.what)} at week ${s.week}'];
    final list = what.length == 1 ? what.first : '${what.sublist(0, what.length - 1).join(', ')} and ${what.last}';
    final when = offer == null
        ? 'Please book a time with me in the app.'
        : '$offer is free, or pick any time in the app.';
    final sign = doctor == null || doctor.isEmpty ? '' : ' $doctor';
    return 'Namaste $first, $list on your plan ${what.length == 1 ? 'hasn’t' : 'haven’t'} happened yet, as far as '
        'I know. $when$sign';
  }
}
