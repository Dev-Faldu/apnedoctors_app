import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'tools.dart' show ToolEntry;
import 'who_growth_2006.g.dart';

/// S8, paediatrics' growth and vaccines (deep 12; GR-01 … GR-08 on `20261229100000_pro_tool_growth`). What the tool
/// keeps is hers as she typed it; the z-scores are worked out here from WHO's own tables, each naming its formula and
/// source. Nothing here says what a z-score means.

/// Which WHO chart: girls' or boys'. A child born, never a baby before birth.
enum WhoChart { girls, boys }

/// What a measurement is set against.
enum GrowthKind { weight, length, head }

/// WHO's Box-Cox parameters at one age.
@immutable
class Lms {
  const Lms(this.l, this.m, this.s);

  final double l;
  final double m;
  final double s;

  /// The value at [z] standard deviations: M(1 + LSz)^(1/L), or M·e^(Sz) when L is 0.
  double at(double z) => l == 0 ? m * math.exp(s * z) : m * math.pow(1 + l * s * z, 1 / l);

  /// The z-score of [y]: ((y/M)^L − 1) / (L·S), or ln(y/M)/S when L is 0.
  double z(double y) => l == 0 ? math.log(y / m) / s : (math.pow(y / m, l) - 1) / (l * s);
}

/// The last day WHO's tables here reach: 60 months of 30.4375 days.
const whoLastDay = 1826;

/// The first day WHO sets height (standing) rather than length (lying) against: 2 years.
const whoHeightFrom = 731;

/// WHO's LMS for a table at [days] of age, read between the published rows by straight lines; null outside them.
Lms? whoLms(String table, WhoChart chart, double days) {
  final rows = whoGrowth2006[table]![chart.name]!;
  if (days < rows.first[0] || days > rows.last[0]) return null;
  for (var i = 1; i < rows.length; i++) {
    final b = rows[i];
    if (days <= b[0]) {
      final a = rows[i - 1];
      final t = (days - a[0]) / (b[0] - a[0]);
      double mix(int k) => a[k] + (b[k] - a[k]) * t;
      return Lms(mix(1), mix(2), mix(3));
    }
  }
  return null;
}

/// Weight's z-score with WHO's restricted rule: beyond ±3, the distance between 2 and 3 SD at that age is the unit.
double weightZ(double y, Lms p) {
  final z = p.z(y);
  if (z > 3) {
    final sd3 = p.at(3);
    return 3 + (y - sd3) / (sd3 - p.at(2));
  }
  if (z < -3) {
    final sd3 = p.at(-3);
    return -3 + (y - sd3) / (p.at(-2) - sd3);
  }
  return z;
}

/// Days between a date of birth and a day measured, both India days.
int ageDays(DateTime born, DateTime on) =>
    DateTime.utc(on.year, on.month, on.day).difference(DateTime.utc(born.year, born.month, born.day)).inDays;

/// S8's own fields, as the server checks them (`private.pro_tool_entry_ok`): nothing kept that the tool doesn't name.
bool growthEntryOk(String kind, Map<String, Object?> d, DateTime today) {
  bool only(Set<String> keys) => d.keys.every(keys.contains);
  bool inRange(String k, double lo, double hi) => d[k] is num && (d[k]! as num) >= lo && (d[k]! as num) <= hi;
  switch (kind) {
    case 'child':
      if (d.length != 2 || d['born_on'] is! String || !const {'girls', 'boys'}.contains(d['chart'])) return false;
      final b = d['born_on']! as String;
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(b)) return false;
      final born = DateTime.tryParse(b);
      // a real day (no 30 February), born, and young enough for a paediatrician's charts
      if (born == null || born.toIso8601String().substring(0, 10) != b) return false;
      final day = DateTime.utc(born.year, born.month, born.day);
      return !day.isAfter(today) && day.isAfter(DateTime.utc(today.year - 19, today.month, today.day));
    case 'measure':
      if (!only({'weight_kg', 'length_cm', 'how', 'head_cm'})) return false;
      if (!d.containsKey('weight_kg') && !d.containsKey('length_cm') && !d.containsKey('head_cm')) return false;
      if (d.containsKey('length_cm') != d.containsKey('how')) return false;
      if (d.containsKey('how') && !const {'lying', 'standing'}.contains(d['how'])) return false;
      if (d.containsKey('weight_kg') && !inRange('weight_kg', 0.3, 150)) return false;
      if (d.containsKey('length_cm') && !inRange('length_cm', 30, 200)) return false;
      if (d.containsKey('head_cm') && !inRange('head_cm', 20, 70)) return false;
      return true;
    case 'vaccine':
      final n = d['name'];
      return only({'name', 'from'}) &&
          n is String &&
          n.trim().length >= 2 &&
          n.trim().length <= 80 &&
          const {'card', 'here'}.contains(d['from']);
  }
  return false;
}

/// S8's one setting, as the server checks it: the national schedule or IAP's.
bool growthPrefsOk(String tool, Map<String, Object?> p) =>
    tool == 'S8' && p.length == 1 && const {'uip', 'iap2023'}.contains(p['schedule']);

/// One z-score, the value it was set against and the table's name.
@immutable
class GrowthZ {
  const GrowthZ({required this.z, required this.used, required this.table, this.note});

  final double z;

  /// The value set against the table: as measured, or with WHO's 0.7 cm for how a length was taken.
  final double used;

  /// 'weight', 'length', 'height' or 'head'.
  final String table;

  /// Said under the z: when WHO's 0.7 cm was added or taken off, or when a weight in a baby's first days sits
  /// between WHO's weekly rows (checked against WHO's by-day values: up to 0.14 there, under 0.05 after).
  final String? note;
}

/// The z-score of a measurement on the WHO Child Growth Standards (2006), or null after 5 years or before birth.
/// Length before 2 years, height from 2 years; one measured the other way gets WHO's 0.7 cm.
GrowthZ? whoZ(GrowthKind kind, WhoChart chart, int days, double value, {bool lying = true}) {
  if (days < 0 || days > whoLastDay || value <= 0) return null;
  switch (kind) {
    case GrowthKind.weight:
      final p = whoLms('weight', chart, days.toDouble());
      if (p == null) return null;
      return GrowthZ(
        z: weightZ(value, p),
        used: value,
        table: 'weight',
        note: days >= 1 && days <= 5 ? GrowthWords.firstDays : null,
      );
    case GrowthKind.head:
      final p = whoLms('head', chart, days.toDouble());
      return p == null ? null : GrowthZ(z: p.z(value), used: value, table: 'head');
    case GrowthKind.length:
      final asLength = days < whoHeightFrom;
      final table = asLength ? 'length' : 'height';
      final p = whoLms(table, chart, days.toDouble());
      if (p == null) return null;
      var used = value;
      String? note;
      if (asLength && !lying) {
        used = value + 0.7;
        note = GrowthWords.addedLying;
      } else if (!asLength && lying) {
        used = value - 0.7;
        note = GrowthWords.tookStanding;
      }
      return GrowthZ(z: p.z(used), used: used, table: table, note: note);
  }
}

/// The child as on their card: born on, and which WHO chart.
@immutable
class GrowthChild {
  const GrowthChild({required this.id, required this.born, required this.chart});

  final String id;
  final DateTime born;
  final WhoChart chart;
}

/// One measurement as she typed it.
@immutable
class GrowthMeasure {
  const GrowthMeasure({required this.id, required this.at, this.weightKg, this.lengthCm, this.lying, this.headCm});

  final String id;
  final DateTime at;
  final double? weightKg;
  final double? lengthCm;

  /// How the length was taken: lying (true) or standing (false).
  final bool? lying;
  final double? headCm;

  double? value(GrowthKind k) => switch (k) {
    GrowthKind.weight => weightKg,
    GrowthKind.length => lengthCm,
    GrowthKind.head => headCm,
  };
}

/// A dose as on their card or given here.
@immutable
class GrowthDose {
  const GrowthDose({required this.id, required this.name, required this.at, required this.fromCard});

  final String id;
  final String name;
  final DateTime at;
  final bool fromCard;
}

/// A struck entry, with her reason: it stays.
@immutable
class GrowthStruck {
  const GrowthStruck({required this.id, required this.what, required this.reason, required this.at});

  final String id;
  final String what;
  final String reason;
  final DateTime at;
}

DateTime? _day(Object? v) {
  final d = v is String ? DateTime.tryParse(v) : null;
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

double? _num(Object? v) => v is num ? v.toDouble() : null;

/// An India day from an instant.
DateTime _india(DateTime t) {
  final u = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(u.year, u.month, u.day);
}

/// Everything S8 keeps about one child, read from the tool's entries.
@immutable
class GrowthRecord {
  const GrowthRecord({this.child, this.measures = const [], this.doses = const [], this.struck = const []});

  factory GrowthRecord.from(List<ToolEntry> entries) {
    GrowthChild? child;
    final measures = <GrowthMeasure>[];
    final doses = <GrowthDose>[];
    final struck = <GrowthStruck>[];
    final byMade = [...entries]..sort((a, b) => a.madeAt.compareTo(b.madeAt));
    for (final e in byMade) {
      final d = e.data;
      if (e.struckAt != null) {
        struck.add(
          GrowthStruck(id: e.id, what: GrowthWords.entryWhat(e), reason: e.struckReason ?? '', at: e.struckAt!),
        );
        continue;
      }
      switch (e.kind) {
        case 'child':
          final born = _day(d['born_on']);
          final chart = WhoChart.values.where((c) => c.name == d['chart']).firstOrNull;
          if (born != null && chart != null) child = GrowthChild(id: e.id, born: born, chart: chart);
        case 'measure':
          measures.add(
            GrowthMeasure(
              id: e.id,
              at: _india(e.at),
              weightKg: _num(d['weight_kg']),
              lengthCm: _num(d['length_cm']),
              lying: d['how'] == null ? null : d['how'] == 'lying',
              headCm: _num(d['head_cm']),
            ),
          );
        case 'vaccine':
          if (d['name'] case final String n) {
            doses.add(GrowthDose(id: e.id, name: n, at: _india(e.at), fromCard: d['from'] == 'card'));
          }
      }
    }
    measures.sort((a, b) => a.at.compareTo(b.at));
    doses.sort((a, b) => b.at.compareTo(a.at));
    struck.sort((a, b) => b.at.compareTo(a.at));
    return GrowthRecord(child: child, measures: measures, doses: doses, struck: struck);
  }

  final GrowthChild? child;

  /// Oldest first.
  final List<GrowthMeasure> measures;

  /// Newest first.
  final List<GrowthDose> doses;
  final List<GrowthStruck> struck;

  /// The measurements that have a value of this kind, oldest first.
  List<GrowthMeasure> of(GrowthKind k) => [
    for (final m in measures)
      if (m.value(k) != null) m,
  ];

  /// The z-score of one measurement of this kind, or null (no date of birth, after 5 years, before birth).
  GrowthZ? zOf(GrowthMeasure m, GrowthKind k) {
    final c = child;
    final v = m.value(k);
    if (c == null || v == null) return null;
    return whoZ(k, c.chart, ageDays(c.born, m.at), v, lying: m.lying ?? true);
  }
}

/// Every word S8 says. No word anywhere says what a z-score means.
abstract final class GrowthWords {
  static const title = 'Growth and vaccines';
  static const weight = 'Weight';
  static const length = 'Length or height';
  static const head = 'Head';

  static String chip(GrowthKind k) => switch (k) {
    GrowthKind.weight => weight,
    GrowthKind.length => length,
    GrowthKind.head => head,
  };

  // a number never parts from its unit, nor z from its value
  static String z(double v) => 'z\u00A0${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)}';

  static String value(GrowthKind k, double v) => switch (k) {
    GrowthKind.weight => '${_trim(v, 2)}\u00A0kg',
    _ => '${_trim(v, 1)}\u00A0cm',
  };

  static String _trim(double v, int places) {
    var s = v.toStringAsFixed(places);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return s;
  }

  static String chartName(WhoChart c) => c == WhoChart.girls ? 'girls' : 'boys';

  /// The standard and table, named.
  static String standard(WhoChart c, String table) => switch (table) {
    'weight' => 'WHO Child Growth Standards (2006), ${chartName(c)}, weight for age, 0–5 years',
    'length' => 'WHO Child Growth Standards (2006), ${chartName(c)}, length for age, 0–2 years',
    'height' => 'WHO Child Growth Standards (2006), ${chartName(c)}, height for age, 2–5 years',
    _ => 'WHO Child Growth Standards (2006), ${chartName(c)}, head circumference for age, 0–5 years',
  };

  static const formula =
      'z = ((value ÷ M)^L − 1) ÷ (L × S), with L, M and S from WHO’s published tables (weekly to 13 weeks, then '
      'monthly), read between rows by straight lines.';
  static const weightRule = 'Beyond ±3, WHO’s rule: the distance between 2 and 3 SD at that age is the unit.';
  static const addedLying = 'Measured standing before 2 years: 0.7 cm added, as WHO does.';
  static const tookStanding = 'Measured lying from 2 years: 0.7 cm taken off, as WHO does.';
  static const firstDays =
      'Days 1 to 5: read between WHO’s weekly rows, this can differ from WHO’s day-by-day value by up to 0.15.';
  static const after5 = 'After 5 years: the WHO 2007 reference and the IAP 2015 charts switch on soon.';
  static const beforeBirth = 'Measured before the date of birth on file. Check one of them.';
  static const noZ = 'No z-score until the date of birth is on file.';

  static const born = 'Date of birth, as on their card';
  static const whichChart = 'Which WHO chart';
  static const girls = 'Girls';
  static const boys = 'Boys';
  static const setBorn = 'Add the date of birth';
  static const setBornLine =
      'As on their card. Every z-score is worked out from it, so nothing is shown until it’s here.';
  static const save = 'Save';
  static const changeBorn = 'Change';

  static String who(String name, GrowthChild? c, DateTime today) =>
      c == null ? name : '$name · ${age(ageDays(c.born, today))} · ${chartName(c.chart)}’ chart';

  /// Age the way a paediatrician says it.
  static String age(int days) {
    if (days < 0) return 'not born yet';
    if (days == 0) return 'born today';
    if (days < 14) return days == 1 ? '1 day' : '$days days';
    if (days < 91) return '${days ~/ 7} weeks';
    final months = (days / 30.4375).floor();
    if (months < 12) return '$months months';
    final y = months ~/ 12, m = months % 12;
    final ys = y == 1 ? '1 year' : '$y years';
    return m == 0 ? ys : '$ys ${m == 1 ? '1 month' : '$m months'}';
  }

  static const measure = 'Add a measurement';
  static const measureTitle = 'What you measured';
  static const weightField = 'Weight (kg)';
  static const lengthField = 'Length or height (cm)';
  static const headField = 'Head circumference (cm)';
  static const lying = 'Lying';
  static const standing = 'Standing';
  static const measuredOnLabel = 'Measured on';
  static String measuredWhen(String day, String age) => 'Measured $day, at $age';
  static const today = 'Today';
  static const atLeastOne = 'Type at least one measurement.';
  static const howTaken = 'Say whether the length was taken lying or standing.';
  static String outOfRange(String what) => '$what is outside what can be typed here. Check it.';
  static const beforeBornField = 'That day is before the date of birth on file.';

  static const latest = 'The latest';
  static const every = 'Every measurement';
  static const firstLine = 'The first measurement. The line draws from the next one.';
  static const none = 'Nothing measured yet. Add the first measurement.';

  static const vaccines = 'Vaccines';
  static const schedulePick = 'Which timetable do you follow? Every dose recorded here stays as written either way.';
  static const iapChip = 'IAP 2023';
  static const uipChip = 'National (UIP)';
  static const uipSoon =
      'The national schedule switches on soon: its current official copy couldn’t be read here yet. Every dose '
      'recorded stays as written.';
  static const iapTitle = 'IAP’s 2023 timetable';
  static const iapAll = 'The whole timetable';
  static const iapNot = 'Not matched to the doses recorded. Read it beside their card.';
  static const iapNotes = 'Its comments and footnotes aren’t shown here. Read them in the timetable itself.';
  static const timetable = 'Timetable';
  static const changeTimetable = 'Change';
  static String iapBegan(String day) => 'Began $day';
  static String iapBegins(String day) => 'Begins $day';
  static String iapAge(String age) => age == 'Birth' ? 'At birth' : 'From $age';
  static const recordDose = 'Record a dose';
  static const doseTitle = 'A dose';
  static const doseName = 'Vaccine and dose, as written';
  static const doseHint = 'MR, dose 2';
  static const fromCard = 'From their card';
  static const givenHere = 'Given here';
  static const givenOn = 'Given on';
  static const nameShort = 'Write the vaccine and its dose, as on the card.';
  static String doseLine(GrowthDose d, String day) => '$day · ${d.fromCard ? 'from their card' : 'given here'}';
  static const noDoses = 'No dose recorded yet.';

  static const askCard = 'Ask for the vaccination card';
  static String cardNote(String first, String doctor) =>
      'Namaste, please bring $first’s vaccination card to the next visit so it can be recorded. $doctor'.trim();
  static const tooSoon = 'You wrote to them from this tool in the last three days.';
  static String asked(String time) => 'Asked at $time, in their conversation with you.';
  static const send = 'Send';
  static const noteTitle = 'Your note';
  static const noteLine = 'It goes to their conversation with you, through whoever manages them.';

  static const struck = 'Struck';
  static const strikeIt = 'Strike it';
  static const reading = 'Reading their growth and doses…';
  static const thisChild = 'This child';
  static const noneOfKind = 'Nothing of this kind measured yet.';
  static const bornSection = 'Date of birth';
  static String chartLine(WhoChart c) => 'As on their card · WHO ${chartName(c)}’ charts';
  static const dayWheel = 'Day';
  static const monthWheel = 'Month';
  static const yearWheel = 'Year';

  /// One measurement's values, one a line, each with its z-score where there is one.
  static String measureLine(GrowthRecord r, GrowthMeasure m) => [
    for (final k in GrowthKind.values)
      if (m.value(k) case final v?)
        [
          [
            k == GrowthKind.head ? 'Head ${value(k, v)}' : value(k, v),
            if (k == GrowthKind.length && m.lying != null) m.lying! ? 'lying' : 'standing',
          ].join(', '),
          if (r.zOf(m, k) case final z?) GrowthWords.z(z.z),
        ].join(' · '),
  ].join('\n');

  /// One value's table, as a line under it in the entry's sheet.
  static String zLine(WhoChart c, GrowthZ z) => '${GrowthWords.z(z.z)} · ${standard(c, z.table)}';
  static const notRight = 'Not right? Strike it';
  static String doseWhat(GrowthDose d, String day) => '${d.name}, $day';

  static String measureWhat(GrowthMeasure m, String day) => [
    day,
    for (final k in GrowthKind.values)
      if (m.value(k) case final v?) k == GrowthKind.head ? 'head ${value(k, v)}' : value(k, v),
  ].join(', ');
  static const strikeTitle = 'Strike this';
  static const strikeLine = 'It stays, marked struck, with your reason.';
  static const reasonHint = 'Wrong child, typed wrong…';
  static String struckLine(GrowthStruck s) => '${s.what} · ${s.reason}';

  static const rule =
      'z-scores from WHO’s published tables. Nothing here says what a number means. A z-score names its table and '
      'formula.';
  static const open = 'Open from a child’s page';
  static const openLine = 'Growth and vaccines open for one child, from their page in your patients.';
  static const openPatients = 'Open my patients';

  static String entryWhat(ToolEntry e) => switch (e.kind) {
    'child' => 'Date of birth ${e.data['born_on'] ?? ''}',
    'measure' => [
      if (_num(e.data['weight_kg']) case final w?) value(GrowthKind.weight, w),
      if (_num(e.data['length_cm']) case final l?) value(GrowthKind.length, l),
      if (_num(e.data['head_cm']) case final h?) 'head ${value(GrowthKind.head, h)}',
    ].join(', '),
    'vaccine' => '${e.data['name'] ?? ''}',
    _ => e.kind,
  };
}
