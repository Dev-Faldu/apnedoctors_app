import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/backend/kept_reads.dart';
import '../book/book.dart' show BookCopy, istDay;
import '../pad/rx.dart';

// Medicines: your day on a sun arc (docs/product/specs/medicines.md, MD-01–MD-14). A dose only ever comes from a
// doctor; the app places it in your day by your own meal times, records what happened and counts the strip down.

DateTime? _time(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse('${raw.substring(0, 10)}T00:00:00Z') : null;
String? _text(Object? raw) => raw is String && raw.trim().isNotEmpty ? raw : null;
int? _int(Object? raw) => raw is int ? raw : (raw is num ? raw.toInt() : null);
num? _num(Object? raw) => raw is num ? raw : (raw is String ? num.tryParse(raw) : null);

/// The India time of day of a moment, in minutes after midnight.
int istMinute(DateTime t) {
  final ist = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return ist.hour * 60 + ist.minute;
}

/// A moment of an India day as a UTC instant.
DateTime atMinute(DateTime day, int minute) =>
    DateTime.utc(day.year, day.month, day.day).add(Duration(minutes: minute - 330));

enum Slot {
  morning,
  afternoon,
  night,
  needed;

  static Slot? of(Object? raw) {
    for (final s in values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  static const fixed = [morning, afternoon, night];
}

/// A person's day, in minutes after midnight (MD-01). Morning doses sit at breakfast, afternoon at lunch, night at
/// dinner (MD-02).
@immutable
class MedDay {
  const MedDay({
    required this.wake,
    required this.breakfast,
    required this.lunch,
    required this.dinner,
    required this.sleep,
  });
  final int wake;
  final int breakfast;
  final int lunch;
  final int dinner;
  final int sleep;

  static const defaults = MedDay(wake: 420, breakfast: 510, lunch: 810, dinner: 1230, sleep: 1380);

  bool get valid =>
      wake >= 0 && wake < breakfast && breakfast < lunch && lunch < dinner && dinner < sleep && sleep <= 1439;

  int moment(Slot s) => switch (s) {
    Slot.morning => breakfast,
    Slot.afternoon => lunch,
    Slot.night => dinner,
    Slot.needed => wake,
  };

  List<int> get all => [wake, breakfast, lunch, dinner, sleep];

  MedDay withValue(int index, int v) {
    final a = [...all]..[index] = v;
    return MedDay(wake: a[0], breakfast: a[1], lunch: a[2], dinner: a[3], sleep: a[4]);
  }

  @override
  bool operator ==(Object other) => other is MedDay && listEquals(other.all, all);
  @override
  int get hashCode => Object.hashAll(all);
}

MedDay? medDayFrom(Object? raw) {
  if (raw is! Map) return null;
  final v = [
    for (final k in const ['wake', 'breakfast', 'lunch', 'dinner', 'sleep']) _int(raw[k]),
  ];
  if (v.any((x) => x == null)) return null;
  return MedDay(wake: v[0]!, breakfast: v[1]!, lunch: v[2]!, dinner: v[3]!, sleep: v[4]!);
}

/// The strip, as counted.
@immutable
class Stock {
  const Stock({required this.count, required this.left});
  final int count;
  final num left;
}

/// One medicine of a person: a doctor's line from a signed prescription, or one written in their doctor's words.
@immutable
class Medicine {
  const Medicine({
    required this.key,
    required this.item,
    required this.startDay,
    this.source = 'doctor',
    this.doctor,
    this.doctorId,
    this.prescriptionId,
    this.visitId,
    this.startMinute = 0,
    this.endDay,
    this.toldBy,
    this.stock,
  });
  final String key;
  final RxItem item;
  final String source;
  final String? doctor;
  final String? doctorId;
  final String? prescriptionId;
  final String? visitId;
  final DateTime startDay;

  /// The doctor signed at this India minute: the first day's earlier moments aren't due (MD-02).
  final int startMinute;

  /// Null: until the doctor says stop.
  final DateTime? endDay;
  final String? toldBy;
  final Stock? stock;

  bool get fromDoctor => source == 'doctor';
  bool get needed => item.needed;

  /// Who to name as the source: "Asha Rao", or what they said ("Dr Iyer"), or nobody.
  String? get by => doctor ?? toldBy;

  List<Slot> get slots => [
    if (!item.needed && item.morning) Slot.morning,
    if (!item.needed && item.afternoon) Slot.afternoon,
    if (!item.needed && item.night) Slot.night,
  ];

  bool runsOn(DateTime day) => !day.isBefore(startDay) && (endDay == null || !day.isAfter(endDay!));

  /// Due on this day at this moment (MD-02): inside the course, and on the first day only after the signing.
  bool dueAt(DateTime day, Slot s, MedDay d) =>
      runsOn(day) && slots.contains(s) && !(day == startDay && d.moment(s) < startMinute);

  /// Day N of how many ("Day 3 of 5"), or null when it runs until the doctor says stop.
  (int, int)? course(DateTime today) =>
      endDay == null ? null : (today.difference(startDay).inDays + 1, endDay!.difference(startDay).inDays + 1);

  bool doneBy(DateTime today) => endDay != null && today.isAfter(endDay!);

  /// The amount on a day, exactly as the doctor wrote it: that day's step for doses in steps (MD7), else the one amount.
  num amountOn(DateTime day) => item.amountOn(day.difference(startDay).inDays);

  /// The step a day falls in (0-based), or null when it isn't stepped.
  int? stepOn(DateTime day) => item.stepOn(day.difference(startDay).inDays);

  /// "1½ tablets" on that day.
  String doseOn(DateTime day) {
    final a = amountOn(day);
    return '${amountWord(a)} ${unitWord(item.unit, a)}';
  }

  /// Tomorrow's amount when it changes from today's (the evening-before line, MD7); null when nothing changes.
  num? changesTomorrow(DateTime today) {
    if (!item.stepped) return null;
    final tomorrow = today.add(const Duration(days: 1));
    if (!runsOn(tomorrow) || !runsOn(today)) return null;
    final next = amountOn(tomorrow);
    return next == amountOn(today) ? null : next;
  }
}

Medicine? medicineFrom(Object? r) {
  if (r is! Map || r['key'] is! String) return null;
  final item = rxItemFrom(r['item']);
  final start = _date(r['start_day']);
  if (item == null || start == null) return null;
  final st = r['stock'];
  return Medicine(
    key: r['key'] as String,
    item: item,
    source: _text(r['source']) ?? 'doctor',
    doctor: _text(r['doctor']),
    doctorId: _text(r['doctor_id']),
    prescriptionId: _text(r['prescription_id']),
    visitId: _text(r['visit_id']),
    startDay: start,
    startMinute: _int(r['start_minute']) ?? 0,
    endDay: _date(r['end_day']),
    toldBy: _text(r['told_by']),
    stock: st is Map && _int(st['count']) != null
        ? Stock(count: _int(st['count'])!, left: _num(st['left']) ?? 0)
        : null,
  );
}

enum DoseStatus {
  taken,
  skipped,
  later;

  static DoseStatus? of(Object? raw) {
    for (final s in values) {
      if (s.name == raw) return s;
    }
    return null;
  }
}

/// What happened to a dose.
@immutable
class Dose {
  const Dose({
    required this.id,
    required this.key,
    required this.day,
    required this.slot,
    required this.status,
    required this.at,
  });
  final String id;
  final String key;
  final DateTime day;
  final Slot slot;
  final DoseStatus status;

  /// Taken at; for later, until.
  final DateTime at;
}

Dose? doseFrom(Object? r) {
  if (r is! Map || r['id'] is! String || r['key'] is! String) return null;
  final day = _date(r['day']), slot = Slot.of(r['slot']), status = DoseStatus.of(r['status']), at = _time(r['at']);
  if (day == null || slot == null || status == null || at == null) return null;
  return Dose(id: r['id'] as String, key: r['key'] as String, day: day, slot: slot, status: status, at: at);
}

/// Where an injection went (MD9), newest first in [MedsView.sites].
@immutable
class MedSite {
  const MedSite({required this.id, required this.key, required this.site, required this.at, this.doseId});
  final String id;
  final String key;
  final String site;
  final DateTime at;

  /// The dose it marked taken, when it marked one.
  final String? doseId;
}

MedSite? medSiteFrom(Object? r) {
  if (r is! Map || r['id'] is! String || r['key'] is! String || r['site'] is! String) return null;
  final at = _time(r['at']);
  if (at == null) return null;
  return MedSite(
    id: r['id'] as String,
    key: r['key'] as String,
    site: r['site'] as String,
    at: at,
    doseId: _text(r['dose_id']),
  );
}

/// The next site in the doctor's order after the last one given, never the same twice in a row (MD9); the first site
/// when none was given yet; null when the medicine has no sites.
String? nextSite(Medicine m, List<MedSite> log) {
  final sites = m.item.sites;
  if (sites.length < 2) return null;
  final last = lastSite(m, log);
  if (last == null || !sites.contains(last.site)) return sites.first;
  return sites[(sites.indexOf(last.site) + 1) % sites.length];
}

/// The last site given for this medicine.
MedSite? lastSite(Medicine m, List<MedSite> log) {
  for (final s in log) {
    if (s.key == m.key) return s;
  }
  return null;
}

@immutable
class MedNote {
  const MedNote({required this.key, required this.text, required this.at});
  final String key;
  final String text;
  final DateTime at;
}

/// A signed prescription not looked at yet (MD-13).
@immutable
class Arrived {
  const Arrived({required this.prescriptionId, required this.doctor, required this.medicines});
  final String prescriptionId;
  final String doctor;
  final int medicines;
}

@immutable
class MedPerson {
  const MedPerson({required this.id, required this.name});
  final String id;
  final String name;
  String get first => name.split(' ').first;
}

/// Everything the medicines screens show for one person.
@immutable
class MedsView {
  const MedsView({
    required this.today,
    this.person,
    this.people = const [],
    this.day,
    this.medicines = const [],
    this.doses = const [],
    this.arrived = const [],
    this.notes = const [],
    this.sites = const [],
  });
  final DateTime today;

  /// Null: me.
  final MedPerson? person;
  final List<MedPerson> people;

  /// Null until saved; [dayOrDefault] places doses meanwhile.
  final MedDay? day;
  final List<Medicine> medicines;
  final List<Dose> doses;
  final List<Arrived> arrived;
  final List<MedNote> notes;

  /// Where injections went, newest first (MD9).
  final List<MedSite> sites;

  MedDay get dayOrDefault => day ?? MedDay.defaults;

  Medicine? medicine(String key) {
    for (final m in medicines) {
      if (m.key == key) return m;
    }
    return null;
  }

  Dose? dose(String key, DateTime d, Slot s) {
    for (final x in doses) {
      if (x.key == key && x.day == d && x.slot == s) return x;
    }
    return null;
  }

  List<Dose> needed(String key, DateTime d) => [
    for (final x in doses)
      if (x.key == key && x.day == d && x.slot == Slot.needed) x,
  ];

  MedsView withDoses(List<Dose> next) => MedsView(
    today: today,
    person: person,
    people: people,
    day: day,
    medicines: medicines,
    doses: next,
    arrived: arrived,
    notes: notes,
    sites: sites,
  );
}

MedsView medsViewFrom(Object? raw, DateTime fallbackToday) {
  if (raw is! Map) return MedsView(today: fallbackToday);
  final p = raw['person'];
  return MedsView(
    today: _date(raw['today']) ?? fallbackToday,
    person: p is Map && p['id'] is String ? MedPerson(id: p['id'] as String, name: _text(p['name']) ?? '') : null,
    people: [
      for (final x in (raw['people'] is List ? raw['people'] as List : const []))
        if (x is Map && x['id'] is String) MedPerson(id: x['id'] as String, name: _text(x['name']) ?? ''),
    ],
    day: medDayFrom(raw['day']),
    medicines: [for (final m in (raw['medicines'] is List ? raw['medicines'] as List : const [])) ?medicineFrom(m)],
    doses: [for (final d in (raw['doses'] is List ? raw['doses'] as List : const [])) ?doseFrom(d)],
    arrived: [
      for (final a in (raw['arrived'] is List ? raw['arrived'] as List : const []))
        if (a is Map && a['prescription_id'] is String)
          Arrived(
            prescriptionId: a['prescription_id'] as String,
            doctor: _text(a['doctor']) ?? '',
            medicines: _int(a['medicines']) ?? 0,
          ),
    ],
    notes: [
      for (final n in (raw['notes'] is List ? raw['notes'] as List : const []))
        if (n is Map && n['key'] is String && n['text'] is String && _time(n['at']) != null)
          MedNote(key: n['key'] as String, text: n['text'] as String, at: _time(n['at'])!),
    ],
    sites: [for (final x in (raw['sites'] is List ? raw['sites'] as List : const [])) ?medSiteFrom(x)],
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// the day's moments

enum MomentState { upcoming, due, later, done, missed }

/// One moment of a day (breakfast, lunch, dinner) and the medicines due at it.
@immutable
class Moment {
  const Moment({required this.slot, required this.minute, required this.meds, required this.state, this.until});
  final Slot slot;
  final int minute;
  final List<(Medicine, Dose?)> meds;
  final MomentState state;

  /// Later: until when.
  final DateTime? until;

  bool get open => state != MomentState.done;
  int get taken => meds.where((m) => m.$2?.status == DoseStatus.taken).length;
}

/// Today's moments for a person, with what each one is now (MD-01–MD-05, MD-12). A moment is due from an hour before
/// it until the next one begins (the last until sleep); after that, still open means missed.
List<Moment> momentsOn(MedsView v, DateTime day, DateTime now) {
  final d = v.dayOrDefault;
  final today = istDay(now) == day;
  final past = day.isBefore(istDay(now));
  final minute = istMinute(now);
  final out = <Moment>[];
  final slots = [
    for (final s in Slot.fixed)
      if (v.medicines.any((m) => m.dueAt(day, s, d))) s,
  ];
  for (final (i, s) in slots.indexed) {
    final meds = [
      for (final m in v.medicines)
        if (m.dueAt(day, s, d)) (m, v.dose(m.key, day, s)),
    ];
    final m0 = d.moment(s);
    final end = i + 1 < slots.length ? d.moment(slots[i + 1]) : d.sleep;
    final allMarked = meds.every((x) => x.$2 != null && x.$2!.status != DoseStatus.later);
    final laters = [
      for (final x in meds)
        if (x.$2?.status == DoseStatus.later) x.$2!.at,
    ];
    final until = laters.isEmpty ? null : laters.reduce((a, b) => a.isAfter(b) ? a : b);
    final MomentState state;
    if (allMarked) {
      state = MomentState.done;
    } else if (past || (today && minute >= end)) {
      state = MomentState.missed;
    } else if (today && until != null && now.isBefore(until)) {
      state = MomentState.later;
    } else if (today && minute >= m0 - 60) {
      state = MomentState.due;
    } else {
      state = MomentState.upcoming;
    }
    out.add(Moment(slot: s, minute: m0, meds: meds, state: state, until: until));
  }
  return out;
}

/// The moment to show first: a missed one today, else the one due now, else the next to come.
Moment? focusOf(List<Moment> ms) {
  for (final want in const [MomentState.due, MomentState.later, MomentState.missed, MomentState.upcoming]) {
    for (final m in ms) {
      if (m.state == want) return m;
    }
  }
  return null;
}

/// Open moments from earlier days of a running course, newest first (MD-12), up to a week back.
List<(DateTime, Moment)> earlierOpen(MedsView v, DateTime now) {
  final today = istDay(now);
  final out = <(DateTime, Moment)>[];
  for (var i = 1; i <= 7; i++) {
    final day = today.subtract(Duration(days: i));
    for (final m in momentsOn(v, day, now)) {
      if (m.state == MomentState.missed) out.add((day, m));
    }
  }
  return out;
}

/// The amount per moment, as Indian prescriptions write it: "1–0–1", "½–0–½" (a stepped line: that day's step).
String notation(RxItem i, {num? amount}) {
  if (i.needed) return 'when needed';
  String a(bool on) => on ? amountWord(amount ?? i.amount) : '0';
  return '${a(i.morning)}–${a(i.afternoon)}–${a(i.night)}';
}

/// Units a strip can count down.
bool countable(String unit) => const {'tablet', 'capsule', 'sachet', 'puff'}.contains(unit);

/// How many days the strip lasts at the doctor's times (MD-08), or null when it can't be counted. Doses in steps are
/// walked day by day from [today], each day at its own step (MD7).
int? daysLeft(Medicine m, [DateTime? today]) {
  final st = m.stock;
  if (st == null || m.needed || !countable(m.item.unit)) return null;
  if (m.item.stepped && today != null) {
    var left = st.left;
    for (var d = 0; d < 400; d++) {
      final perDay = m.amountOn(today.add(Duration(days: d))) * m.slots.length;
      if (perDay <= 0 || left < perDay) return d;
      left -= perDay;
    }
    return 400;
  }
  final perDay = m.item.amount * m.slots.length;
  if (perDay <= 0) return null;
  return (st.left / perDay).floor();
}

/// How the strip stands against the course: running low, exactly enough, or enough till a day.
enum StockState { unknown, low, enough, exact, ended }

StockState stockState(Medicine m, DateTime today) {
  final left = daysLeft(m, today);
  if (left == null) return StockState.unknown;
  if (m.endDay != null) {
    final remainingDays = m.endDay!.difference(today).inDays + 1;
    if (remainingDays <= 0) return StockState.ended;
    if (left == remainingDays) return StockState.exact;
    if (left >= remainingDays) return StockState.enough;
  }
  return left <= 3 ? StockState.low : StockState.enough;
}

/// The two weeks (MD-15): for each day and moment, how the doses at it stand.
enum GridCell { none, taken, late, skipped, open }

List<(DateTime, Map<Slot, GridCell>)> twoWeeks(MedsView v, DateTime now, {int days = 14}) {
  final today = istDay(now);
  final d = v.dayOrDefault;
  return [
    for (var i = days - 1; i >= 0; i--)
      () {
        final day = today.subtract(Duration(days: i));
        final cells = <Slot, GridCell>{};
        for (final s in Slot.fixed) {
          final due = [
            for (final m in v.medicines)
              if (m.dueAt(day, s, d)) m,
          ];
          if (due.isEmpty || (day == today && istMinute(now) < d.moment(s))) {
            cells[s] = GridCell.none;
            continue;
          }
          final ds = [for (final m in due) v.dose(m.key, day, s)];
          if (ds.any((x) => x == null || x.status == DoseStatus.later)) {
            cells[s] = GridCell.open;
          } else if (ds.any((x) => x!.status == DoseStatus.skipped)) {
            cells[s] = GridCell.skipped;
          } else if (ds.any((x) => x!.at.difference(atMinute(day, d.moment(s))).inMinutes > 120)) {
            cells[s] = GridCell.late;
          } else {
            cells[s] = GridCell.taken;
          }
        }
        return (day, cells);
      }(),
  ];
}

/// A week of moments, counted as the two weeks draws them (WEEKLY): numbers only, never a judging word.
typedef WeekCount = ({int taken, int late, int skipped, int open});

WeekCount weekCount(MedsView v, DateTime now, {int days = 7}) {
  var taken = 0, late = 0, skipped = 0, open = 0;
  for (final (_, cells) in twoWeeks(v, now, days: days)) {
    for (final c in cells.values) {
      switch (c) {
        case GridCell.taken:
          taken++;
        case GridCell.late:
          late++;
        case GridCell.skipped:
          skipped++;
        case GridCell.open:
          open++;
        case GridCell.none:
          break;
      }
    }
  }
  return (taken: taken, late: late, skipped: skipped, open: open);
}

/// Taken of due over the two weeks, counted per medicine and moment (what the doctor sees).
(int, int, Map<Slot, int>) tally(MedsView v, DateTime now) {
  final today = istDay(now);
  final d = v.dayOrDefault;
  var due = 0, taken = 0;
  final skipped = <Slot, int>{};
  for (var i = 13; i >= 0; i--) {
    final day = today.subtract(Duration(days: i));
    for (final s in Slot.fixed) {
      if (day == today && istMinute(now) < d.moment(s)) continue;
      for (final m in v.medicines) {
        if (!m.dueAt(day, s, d)) continue;
        due++;
        final x = v.dose(m.key, day, s);
        if (x?.status == DoseStatus.taken) taken++;
        if (x?.status == DoseStatus.skipped) skipped[s] = (skipped[s] ?? 0) + 1;
      }
    }
  }
  return (due, taken, skipped);
}

/// Every dose of a finished course marked (MD-16): the course is done.
bool courseComplete(MedsView v, Medicine m) {
  if (m.endDay == null || m.needed) return false;
  final d = v.dayOrDefault;
  for (var day = m.startDay; !day.isAfter(m.endDay!); day = day.add(const Duration(days: 1))) {
    for (final s in m.slots) {
      if (!m.dueAt(day, s, d)) continue;
      final x = v.dose(m.key, day, s);
      if (x == null || x.status == DoseStatus.later) return false;
    }
  }
  return true;
}

/// How a course went: taken of due, and how many were taken more than two hours after their moment.
(int, int, int) courseTally(MedsView v, Medicine m) {
  final d = v.dayOrDefault;
  var due = 0, taken = 0, late = 0;
  final end = m.endDay ?? v.today;
  for (var day = m.startDay; !day.isAfter(end); day = day.add(const Duration(days: 1))) {
    for (final s in m.slots) {
      if (!m.dueAt(day, s, d)) continue;
      due++;
      final x = v.dose(m.key, day, s);
      if (x?.status == DoseStatus.taken) {
        taken++;
        if (x!.at.difference(atMinute(day, d.moment(s))).inMinutes > 120) late++;
      }
    }
  }
  return (due, taken, late);
}

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class MedCopy {
  /// MD4-01: the same medicine in two prescriptions.
  static const alsoElsewhere = 'Also in another prescription';
  static String whichCurrent(String doctor, String since, {String? newer}) =>
      'From $doctor, since $since. Which one is current? Ask your doctor.'
      '${newer == null ? '' : ' The newer one is $newer’s.'}';

  static const label = 'YOUR MEDICINES';
  static const doseRule = 'Doses change only when your doctor changes them.';
  static String time(int minute) => BookCopy.time(atMinute(DateTime.utc(2026, 1, 1), minute));
  static String meal(Slot s) => switch (s) {
    Slot.morning => 'Breakfast',
    Slot.afternoon => 'Lunch',
    Slot.night => 'Dinner',
    Slot.needed => 'When needed',
  };
  static String mealLower(Slot s) => meal(s).toLowerCase();
  static String foodWord(String food, Slot s) => switch (food) {
    'after' => 'after ${mealLower(s)}',
    'before' => 'before ${mealLower(s)}',
    _ => 'any time around ${mealLower(s)}',
  };
  static String count(int n, String unit) {
    final word = switch (unit) {
      'tablet' => n == 1 ? 'tablet' : 'tablets',
      'capsule' => n == 1 ? 'capsule' : 'capsules',
      'sachet' => n == 1 ? 'sachet' : 'sachets',
      'puff' => n == 1 ? 'puff' : 'puffs',
      'drop' => n == 1 ? 'drop' : 'drops',
      _ => n == 1 ? 'medicine' : 'medicines',
    };
    return '${_words[n] ?? '$n'} $word';
  }

  static const _words = {1: 'One', 2: 'Two', 3: 'Three', 4: 'Four', 5: 'Five', 6: 'Six'};

  /// What the moment's medicines are, together: "Two tablets", "A tablet and a sachet", "Three medicines".
  static String what(List<(Medicine, Dose?)> meds) {
    final units = {for (final m in meds) m.$1.item.unit};
    if (units.length == 1) return count(meds.length, units.first);
    return count(meds.length, 'medicine');
  }

  static String headline(Moment? focus, List<Moment> all, MedDay d, String? first) {
    final who = first == null ? '' : '$first’s ';
    if (all.isEmpty) return 'nothing due\ntoday.';
    if (focus == null) return 'all done\nfor today.';
    return switch (focus.state) {
      MomentState.due => '$who${mealLower(focus.slot)}\nis due.',
      MomentState.later => 'later, at\n${time(istMinute(focus.until!))}.',
      MomentState.missed => '$who${mealLower(focus.slot)}’s\nis still open.',
      MomentState.upcoming => () {
        final done = all.where((m) => m.state == MomentState.done).length;
        return done == 0 ? 'next,\n${mealLower(focus.slot)}.' : 'done till\n${time(focus.minute)}.';
      }(),
      MomentState.done => 'all done\nfor today.',
    };
  }

  static String sub(Moment? focus, List<Moment> all) {
    if (focus == null) {
      final n = all.fold(0, (s, m) => s + m.taken);
      return all.isEmpty ? 'Your doctors’ medicines appear here, placed in your day.' : 'All $n marked today.';
    }
    final taken = all.where((m) => m.state == MomentState.done).length;
    return '${what(focus.meds)} at ${mealLower(focus.slot)}, ${time(focus.minute)}.'
        '${taken == 0 ? '' : ' $taken of ${all.length} done today.'}';
  }

  static String dayOf((int, int)? c) => c == null ? 'Until your doctor says stop' : 'Day ${c.$1} of ${c.$2}';
  static const taken = 'Taken';
  static const takenNow = 'Taken now';
  static const later = 'Later';
  static String doneLine(Slot s, DateTime at) => '${meal(s)}, done. Taken at ${BookCopy.time(at)}.';
  static String nextLine(Moment? next) => next == null
      ? 'Nothing more today.'
      : 'Next: ${mealLower(next.slot)} at ${time(next.minute)}, ${what(next.meds).toLowerCase()}.';
  static const undo = 'Tapped by mistake? Undo';
  static const laterTitle = 'later, then.';
  static String laterIn(int minutes) => minutes < 60 ? 'In $minutes minutes' : 'In an hour';
  static String laterLine(DateTime until) =>
      'Okay, ${BookCopy.time(until)} then. It waits at the top of your day. Nobody else is told.';
  static const laterNote = 'This phone reminds you then, if its notifications are on. Nobody else is told.';

  // when needed
  static const whenNeeded = 'WHEN NEEDED';
  static const tookOne = 'Took one now';
  static String limits(RxItem i) => [
    if (i.maxPerDay != null) 'at most ${i.maxPerDay} a day',
    if (i.gapHours != null) '${i.gapHours} hours apart',
  ].join(', ');
  static String lastAt(DateTime at) => 'Your last at ${BookCopy.time(at)}.';
  static String overLimit(String? by) =>
      'That’s as many as ${by ?? 'your doctor'} wrote for a day. If you’re unsure, ask your pharmacist or doctor.';
  static String earliest(DateTime at) => 'The gap your doctor wrote ends at ${BookCopy.time(at)}.';

  // missed (MD-12)
  static String missedTitle(Slot s, bool today) => today
      ? 'this ${s == Slot.night ? 'evening' : (s == Slot.morning ? 'morning' : 'afternoon')}’s\nis still open.'
      : 'one from earlier\nis still open.';
  static const happens = 'It happens.';
  static String missedNoteTitle(String? by) => 'What ${by ?? 'your doctor'} said about a missed dose';
  static String noNote(String? by) =>
      '${by ?? 'Your doctor'} didn’t leave a note on this one. Your pharmacist can tell you what to do now.';
  static const tookIt = 'I took it, forgot to tap';
  static const roughly = 'Tell us roughly when';
  static const skip = 'Skip this one';
  static const skipLine = 'It stays in your history as skipped.';
  static const atMoment = 'At the usual time';
  static String hoursAfter(int h) => h == 1 ? 'An hour after' : '$h hours after';
  static const justNow = 'Just now';

  // arrived (MD-13)
  static String arrived(Arrived a) =>
      '${a.doctor} sent ${count(a.medicines, 'medicine').toLowerCase()}. Already placed in your day, by your meal times. Check they look right.';
  static const looksRight = 'Looks right';

  // your day (MD-01)
  static const dayLabel = 'YOUR DAY';
  static String dayTitle(String? first) => first == null ? 'tell us\nyour day.' : 'tell us\n$first’s day.';
  static const dayLede = 'Once. “After lunch” then means your lunch, and moves when it moves.';
  static const dayParts = ['Wake up', 'Breakfast', 'Lunch', 'Dinner', 'Sleep'];
  static const saveDay = 'Save my day';
  static const dayOrder = 'Each one comes after the one before.';
  static const tellDay = 'Tell us your day, once';
  static const tellDayLine = 'So “after lunch” means your lunch. Until then we use 8:30, 1:30 and 8:30.';
  static const changeDay = 'Your day';

  // one medicine (MD-5)
  static String howWrote(Medicine m) => m.fromDoctor
      ? 'How ${m.doctor ?? 'your doctor'} wrote it'
      : (m.toldBy == null ? 'As you wrote it' : 'As ${m.toldBy} told you, written by you');

  /// "1–0–1 · after food · 5 days"; a dose in steps at that day's step, "in 3 steps" (MD7), never the first step's.
  static String notationLine(RxItem i, {num? amount}) => [
    notation(i, amount: amount),
    if (i.stepped) 'in ${i.steps.length} steps',
    switch (i.food) {
      'after' => 'after food',
      'before' => 'before food',
      _ => 'any time',
    },
    if (i.days != null) i.days == 1 ? '1 day' : '${i.days} days',
  ].join(' · ');
  static const missedOne = 'Missed one?';
  static const strip = 'Strip';
  static String left(num n) => '${amountWord(n)} left';
  static const setCount = 'Count what’s left';
  static String enoughTill(DateTime d) => 'Enough till ${BookCopy.date(d)}.';
  static const exact = 'Exactly enough to finish the course.';
  static const low = 'Running low.';
  static String fresh(String? by) =>
      'The course is over. A fresh prescription from ${by ?? 'your doctor'} if you still need it.';
  static const reorderSoon = 'Reordering from a pharmacy comes with pharmacies.';
  static const howGoing = 'How it’s going';
  static String howGoingLine(String? by) =>
      by == null ? 'In your own words, for your next doctor.' : 'Tell $by in your own words. They read it.';
  static const yourWords = 'Your words';
  static const send = 'Send';
  static const sent = 'Sent. They’ll read it.';
  static const stop = 'Stop this one';
  static const stopped = 'Stopped. It stays in your history.';

  // add one (MD-9)
  static const addLabel = 'ADD A MEDICINE';
  static const addTitle = 'in your\ndoctor’s words.';
  static const addLede = 'Write it exactly as your doctor told you. We never fill in a dose.';
  static const name = 'Medicine, as on the strip';
  static const toldByLabel = 'Who told you (optional)';
  static const toldByHint = 'Like “Dr Iyer”.';
  static const asOnPack = 'As on the pack';
  static const add = 'Add it';
  static const addOne = 'Add one you take';

  // two weeks (MD-15)
  static const reportLabel = 'TWO WEEKS';
  static const reportTitle = 'for your\ndoctors.';
  static String reportLine(int taken, int due) => '$taken of $due taken in 2 weeks.';
  static String skippedLine(Map<Slot, int> s) {
    final total = s.values.fold(0, (a, b) => a + b);
    if (total == 0) return 'None skipped.';
    if (s.length == 1) {
      return total == 1
          ? 'One skipped, at ${mealLower(s.keys.first)}.'
          : '$total skipped, all at ${mealLower(s.keys.first)}.';
    }
    return '$total skipped.';
  }

  static const sees =
      'Your doctor sees exactly this at your next visit with them. Nothing is added or explained by us.';
  static const yourNotes = 'YOUR NOTES';
  static const twoWeeks = 'Two weeks';
  static const shareIt = 'Share it';

  // course done (MD-16)
  static String doneTitle(Medicine m) => '${m.item.name.split(' ').first},\ndone.';
  static String doneCount((int, int, int) t, int days) => '${days == 1 ? '1 day' : '$days days'}, ${t.$2} of ${t.$1}.';
  static String doneHow((int, int, int) t) => t.$2 == t.$1
      ? (t.$3 == 0 ? 'Every one on time.' : 'Every one taken.')
      : '${t.$1 - t.$2} not taken. Your doctor sees it as it was.';
  static String doneMoves(String? by) =>
      'It moves to your history.${by == null ? '' : ' $by sees the course is finished.'}';
  static const lovely = 'Lovely';

  // large type (MD-13)
  static const largeType = 'Large type';
  static String largeTitle(String? first, Slot s) =>
      '${first == null ? 'Your' : '$first, your'} ${s == Slot.morning ? 'morning' : (s == Slot.afternoon ? 'afternoon' : 'night')} ${'medicine'}.';
  static const tookItBig = 'I took it';
  static const nothingNow = 'Nothing due right now.';

  // empty and errors
  static const emptyTitle = 'no medicines\nright now.';
  static const emptyLine = 'When a doctor signs a prescription, its medicines land here, placed in your day.';
  static const couldNotLoad = 'Your medicines couldn’t load. Check your connection, then try again.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static String refused(String word) => switch (word) {
    'not_in_course' => 'That day isn’t part of this course.',
    'not_yours_to_stop' => 'Only your doctor can change their medicines.',
    'same_site' => 'That’s where the last one went. Pick another spot.',
    'too_many' => 'That’s as many as we can keep for one person.',
    _ => notSaved,
  };
  static const you = 'You';
}

// ---------------------------------------------------------------------------------------------------------------------
// the service

/// A write's outcome: the dose kept, or the refusal's word.
typedef DoseResult = ({Dose? dose, String? word});

/// Given here (MD9): the site kept (its id, for Undo), or the refusal's word.
typedef SiteResult = ({String? id, String? word});

abstract class MedsService {
  /// Throws when unreachable.
  Future<MedsView> view({String? personId});
  Future<String?> saveDay(String? personId, MedDay day);
  Future<DoseResult> log(String key, DateTime day, Slot slot, DoseStatus status, {DateTime? at});
  Future<String?> undo(String doseId);
  Future<String?> setStock(String key, int count);
  Future<String?> note(String key, String text);
  Future<String?> addOwn(String? personId, RxItem item, {String? toldBy});
  Future<String?> stop(String key);
  Future<void> seen(String prescriptionId);

  /// Where an injection went (MD9); with a moment, its dose is marked taken too, unless it already was.
  Future<SiteResult> site(String key, String site, {DateTime? day, Slot? slot});

  /// Undo, for 12 hours: the site and the dose it marked.
  Future<String?> undoSite(String siteId);
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class SupabaseMedsService implements MedsService {
  SupabaseMedsService(SupabaseClient this._client, {this.kept}) : _call = null;

  /// For tests: every call goes to [call] with exactly what would reach the server.
  SupabaseMedsService.withRpc(Future<Object?> Function(String fn, Map<String, Object?> params) call, {this.kept})
    : _client = null,
      _call = call;

  /// Where the last answer of your own `my_medicines` is kept on this phone for Today (TODAY-02).
  final KeptReads? kept;

  final SupabaseClient? _client;
  final Future<Object?> Function(String fn, Map<String, Object?> params)? _call;

  static const _limit = Duration(seconds: 12);

  Future<Object?> _rpc(String fn, Map<String, Object?> params) =>
      (_call?.call(fn, params) ?? _client!.rpc(fn, params: params)).timeout(_limit);

  Future<String?> _word(String fn, Map<String, Object?> params) async {
    try {
      await _rpc(fn, params);
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<MedsView> view({String? personId}) async {
    final raw = await _rpc('my_medicines', {'person_id': personId});
    if (personId == null) await kept?.put('my_medicines', raw);
    return medsViewFrom(raw, istDay(DateTime.now()));
  }

  @override
  Future<String?> saveDay(String? personId, MedDay d) => _word('save_med_day', {
    'person_id': personId,
    'wake': d.wake,
    'breakfast': d.breakfast,
    'lunch': d.lunch,
    'dinner': d.dinner,
    'sleep': d.sleep,
  });

  @override
  Future<DoseResult> log(String key, DateTime day, Slot slot, DoseStatus status, {DateTime? at}) async {
    try {
      final r = await _rpc('log_dose', {
        'key': key,
        'day': _day(day),
        'slot': slot.name,
        'status': status.name,
        'at': at?.toUtc().toIso8601String(),
      });
      final d = doseFrom(r);
      return (dose: d, word: d == null ? 'failed' : null);
    } on PostgrestException catch (e) {
      return (dose: null, word: e.message);
    } catch (_) {
      return (dose: null, word: 'failed');
    }
  }

  @override
  Future<String?> undo(String doseId) => _word('undo_dose', {'dose_id': doseId});

  @override
  Future<String?> setStock(String key, int count) => _word('set_med_stock', {'key': key, 'count': count});

  @override
  Future<String?> note(String key, String text) => _word('med_note', {'key': key, 'text': text});

  @override
  Future<String?> addOwn(String? personId, RxItem item, {String? toldBy}) =>
      _word('add_own_medicine', {'person_id': personId, 'item': item.toJson(), 'told_by': toldBy});

  @override
  Future<String?> stop(String key) => _word('stop_own_medicine', {'key': key});

  @override
  Future<void> seen(String prescriptionId) async {
    await _word('meds_seen', {'prescription_id': prescriptionId});
  }

  @override
  Future<SiteResult> site(String key, String site, {DateTime? day, Slot? slot}) async {
    try {
      final r = await _rpc('med_site', {
        'key': key,
        'site': site,
        'day': day == null ? null : _day(day),
        'slot': slot?.name,
      });
      final id = r is Map ? _text(r['id']) : null;
      return (id: id, word: id == null ? 'failed' : null);
    } on PostgrestException catch (e) {
      return (id: null, word: e.message);
    } catch (_) {
      return (id: null, word: 'failed');
    }
  }

  @override
  Future<String?> undoSite(String siteId) => _word('med_site_undo', {'site_id': siteId});
}

final medsServiceProvider = Provider<MedsService>(
  (ref) => SupabaseMedsService(ref.read(supabaseProvider), kept: ref.read(keptReadsProvider)),
);
