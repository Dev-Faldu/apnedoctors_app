import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/backend/kept_reads.dart';

/// In the room and after, and the doctor's pad (docs/product/specs/consult.md). Every medicine, dose and word of advice
/// comes from the doctor; the app stores it, phrases it in plain words from the doctor's own fields, checks it and
/// sends it. It never suggests a medicine or fills a dose.

DateTime? _time(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
String? _text(Object? raw) => raw is String && raw.trim().isNotEmpty ? raw : null;
int? _int(Object? raw) => raw is int ? raw : (raw is num ? raw.toInt() : null);
num? _num(Object? raw) => raw is num ? raw : (raw is String ? num.tryParse(raw) : null);
List<String> _texts(Object? raw) => [
  for (final l in (raw is List ? raw : const [])) ?(l is String && l.trim().isNotEmpty ? l : null),
];

const units = ['tablet', 'capsule', 'ml', 'sachet', 'drop', 'puff', 'application', 'unit'];

String unitWord(String unit, num amount) {
  final one = amount <= 1;
  return switch (unit) {
    'tablet' => one ? 'tablet' : 'tablets',
    'capsule' => one ? 'capsule' : 'capsules',
    'ml' => 'ml',
    'sachet' => one ? 'sachet' : 'sachets',
    'drop' => one ? 'drop' : 'drops',
    'puff' => one ? 'puff' : 'puffs',
    'application' => one ? 'application' : 'applications',
    _ => one ? 'unit' : 'units',
  };
}

/// "½", "1", "1½", "2.5" as people read amounts.
String amountWord(num a) {
  final whole = a.floor();
  final frac = a - whole;
  if ((frac - .5).abs() < .001) return whole == 0 ? '½' : '$whole½';
  if ((frac - .25).abs() < .001) return whole == 0 ? '¼' : '$whole¼';
  if ((frac - .75).abs() < .001) return whole == 0 ? '¾' : '$whole¾';
  if (frac.abs() < .001) return '$whole';
  // any other amount exactly as written, never rounded (0.8 is not 0.75)
  final exact = a.toString();
  return exact.contains('.') ? exact.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : exact;
}

/// One step of a dose that changes (MD7): this amount, for these days, exactly as the doctor wrote it.
@immutable
class RxStep {
  const RxStep(this.amount, this.days);
  final num amount;
  final int days;

  Map<String, Object?> toJson() => {'amount': amount, 'days': days};

  @override
  bool operator ==(Object other) => other is RxStep && other.amount == amount && other.days == days;

  @override
  int get hashCode => Object.hash(amount, days);
}

/// The six sites the body map draws (MD9); the doctor picks the ones to take turns through.
const injectionSites = ['belly_left', 'belly_right', 'thigh_left', 'thigh_right', 'arm_left', 'arm_right'];

/// A site in a sentence: "the left side of your belly".
String siteWord(String site) => switch (site) {
  'belly_left' => 'the left side of your belly',
  'belly_right' => 'the right side of your belly',
  'thigh_left' => 'your left thigh',
  'thigh_right' => 'your right thigh',
  'arm_left' => 'your left upper arm',
  'arm_right' => 'your right upper arm',
  _ => site,
};

/// A site as a label: "Belly, left".
String siteLabel(String site) => switch (site) {
  'belly_left' => 'Belly, left',
  'belly_right' => 'Belly, right',
  'thigh_left' => 'Left thigh',
  'thigh_right' => 'Right thigh',
  'arm_left' => 'Left upper arm',
  'arm_right' => 'Right upper arm',
  _ => site,
};

/// A gap between drops or puffs, as people say it: "30 seconds", "1 minute", "5 minutes".
String gapWord(int seconds) {
  if (seconds < 60) return '$seconds seconds';
  final m = seconds ~/ 60, rest = seconds % 60;
  final mins = m == 1 ? '1 minute' : '$m minutes';
  return rest == 0 ? mins : '$mins $rest seconds';
}

/// The gaps the pad offers (MD8), as the doctor would write them.
const gapChoices = [30, 60, 120, 300, 600, 900];

/// One line of a prescription: the doctor's own fields.
@immutable
class RxItem {
  const RxItem({
    this.id,
    required this.name,
    this.amount = 1,
    this.unit = 'tablet',
    this.schedule = 'fixed',
    this.morning = false,
    this.afternoon = false,
    this.night = false,
    this.whenNeeded,
    this.maxPerDay,
    this.gapHours,
    this.food = 'any',
    this.days,
    this.purpose,
    this.missedNote,
    this.checked = true,
    this.noSwap = false,
    this.steps = const [],
    this.gapSeconds,
    this.sites = const [],
  });
  final String? id;
  final String name;
  final num amount;
  final String unit;

  /// 'fixed' (morning, afternoon, night) or 'needed' (only if …).
  final String schedule;
  final bool morning;
  final bool afternoon;
  final bool night;
  final String? whenNeeded;
  final int? maxPerDay;
  final int? gapHours;

  /// 'after', 'before' or 'any'.
  final String food;

  /// Null: until the doctor says stop.
  final int? days;

  /// "for fever", in the doctor's words.
  final String? purpose;

  /// What the doctor wants done if a dose is missed, in their words (MD-10). Null: they left no note.
  final String? missedNote;

  /// False for a line copied by Repeat last or a template, until the doctor checks it.
  final bool checked;

  /// The doctor's "no substitute" (P18): a pharmacy can't offer another brand of this line (Q4).
  final bool noSwap;

  /// Doses in steps (MD7), 2 to 6, in order; empty for one amount all through. A stepped line's [amount] is its first
  /// step and its [days] the steps' total, as the server keeps them.
  final List<RxStep> steps;

  /// The gap between drops or puffs, in seconds, as the doctor wrote it (MD8). Null: none written.
  final int? gapSeconds;

  /// The sites an injection takes turns through, in the doctor's order (MD9). Empty: not an injection, or none listed.
  final List<String> sites;

  bool get needed => schedule == 'needed';

  /// Doses in steps, at fixed times (MD7).
  bool get stepped => !needed && steps.length >= 2;

  /// Drops or puffs: a gap between them can be written (MD8).
  bool get dropLike => unit == 'drop' || unit == 'puff';

  /// Measured in units or ml: it can be an injection with sites to take turns through (MD9).
  bool get injectable => unit == 'unit' || unit == 'ml';

  /// An injection with sites to take turns through (MD9).
  bool get rotates => injectable && sites.length >= 2;

  /// The step a day of the course falls in (0 is the day it started), the last one after them; null when not stepped.
  int? stepOn(int dayOfCourse) {
    if (!stepped) return null;
    var upto = 0;
    for (final (i, s) in steps.indexed) {
      upto += s.days;
      if (dayOfCourse < upto) return i;
    }
    return steps.length - 1;
  }

  /// The amount for a day of the course, exactly as written: its step's, or the one amount.
  num amountOn(int dayOfCourse) => stepped ? steps[stepOn(dayOfCourse)!].amount : amount;

  RxItem copyWith({
    String? name,
    num? amount,
    String? unit,
    String? schedule,
    bool? morning,
    bool? afternoon,
    bool? night,
    String? whenNeeded,
    int? maxPerDay,
    int? gapHours,
    String? food,
    int? days,
    bool clearDays = false,
    String? purpose,
    bool? noSwap,
    List<RxStep>? steps,
    int? gapSeconds,
    bool clearGap = false,
    List<String>? sites,
  }) => RxItem(
    id: id,
    name: name ?? this.name,
    amount: amount ?? this.amount,
    unit: unit ?? this.unit,
    schedule: schedule ?? this.schedule,
    morning: morning ?? this.morning,
    afternoon: afternoon ?? this.afternoon,
    night: night ?? this.night,
    whenNeeded: whenNeeded ?? this.whenNeeded,
    maxPerDay: maxPerDay ?? this.maxPerDay,
    gapHours: gapHours ?? this.gapHours,
    food: food ?? this.food,
    days: clearDays ? null : (days ?? this.days),
    purpose: purpose ?? this.purpose,
    missedNote: missedNote,
    checked: checked,
    noSwap: noSwap ?? this.noSwap,
    steps: steps ?? this.steps,
    gapSeconds: clearGap ? null : (gapSeconds ?? this.gapSeconds),
    sites: sites ?? this.sites,
  );

  Map<String, Object?> toJson() => {
    'name': name.trim(),
    'amount': amount,
    'unit': unit,
    'schedule': schedule,
    'morning': morning,
    'afternoon': afternoon,
    'night': night,
    'when_needed': needed ? whenNeeded?.trim() : null,
    'max_per_day': needed ? maxPerDay : null,
    'gap_hours': needed ? gapHours : null,
    'food': food,
    'days': days,
    'purpose': (purpose?.trim().isEmpty ?? true) ? null : purpose!.trim(),
    'missed_note': (missedNote?.trim().isEmpty ?? true) ? null : missedNote!.trim(),
    'steps': stepped ? [for (final s in steps) s.toJson()] : null,
    'gap_seconds': dropLike ? gapSeconds : null,
    'sites': injectable ? sites : const <String>[],
  };

  /// The times in a day, in words: "Morning · Night".
  List<String> get timeWords => [if (morning) 'Morning', if (afternoon) 'Afternoon', if (night) 'Night'];

  /// How the patient will read it (P18): exactly what their app shows, made only from the doctor's fields.
  String get howToRead {
    final more = [
      if (dropLike && gapSeconds != null) 'Wait ${gapWord(gapSeconds!)} between ${unit == 'drop' ? 'drops' : 'puffs'}.',
      if (rotates) 'Take turns in this order: ${[for (final s in sites) siteWord(s)].join(', then ')}.',
    ];
    return [_howToRead, ...more].join(' ');
  }

  /// "for 5 days", "for 1 day".
  static String _forDays(int d) => 'for ${d == 1 ? '1 day' : '$d days'}';

  String get _howToRead {
    final take = 'Take ${amountWord(amount)} ${unitWord(unit, amount)}';
    final foodWord = switch (food) {
      'after' => 'after food',
      'before' => 'before food',
      _ => null,
    };
    final length = days == null ? 'Until your doctor says stop.' : 'For ${days == 1 ? '1 day' : '$days days'}.';
    if (needed) {
      final parts = [
        if (maxPerDay != null) 'up to $maxPerDay a day',
        if (gapHours != null) 'at least $gapHours hours apart',
        ?foodWord,
      ];
      final more = parts.isEmpty ? '' : ' ${_cap(parts.join(', '))}.';
      return '$take when ${whenNeeded ?? 'needed'}.$more $length';
    }
    final t = [if (morning) 'morning', if (afternoon) 'afternoon', if (night) 'night'];
    final when = switch (t.length) {
      1 => ' every ${t.first}',
      2 => ' every ${t[0]} and ${t[1]}',
      3 => ' every morning, afternoon and night',
      _ => '',
    };
    if (stepped) {
      // MD7: the steps in order, each its own amount and days, never rounded
      final first = steps.first;
      final rest = [
        for (final s in steps.skip(1)) 'then ${amountWord(s.amount)} ${unitWord(unit, s.amount)} ${_forDays(s.days)}',
      ];
      return 'Take ${amountWord(first.amount)} ${unitWord(unit, first.amount)}$when'
          '${foodWord == null ? '' : ', $foodWord'}, ${_forDays(first.days)}, ${rest.join(', ')}.';
    }
    return '$take$when${foodWord == null ? '' : ', $foodWord'}. $length';
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A line as the server sends it (also used by medicines).
RxItem? rxItemFrom(Object? r) => _item(r);

RxItem? _item(Object? r) {
  if (r is! Map || r['name'] is! String) return null;
  final amount = r['amount'] is num
      ? r['amount'] as num
      : (r['amount'] is String ? num.tryParse(r['amount'] as String) ?? 1 : 1);
  return RxItem(
    id: _text(r['id']),
    name: r['name'] as String,
    amount: amount,
    unit: _text(r['unit']) ?? 'tablet',
    schedule: _text(r['schedule']) ?? 'fixed',
    morning: r['morning'] == true,
    afternoon: r['afternoon'] == true,
    night: r['night'] == true,
    whenNeeded: _text(r['when_needed']),
    maxPerDay: _int(r['max_per_day']),
    gapHours: _int(r['gap_hours']),
    food: _text(r['food']) ?? 'any',
    days: _int(r['days']),
    purpose: _text(r['purpose']),
    missedNote: _text(r['missed_note']),
    checked: r['checked'] != false,
    noSwap: r['no_swap'] == true,
    steps: [
      for (final x in (r['steps'] is List ? r['steps'] as List : const []))
        if (x is Map && _num(x['amount']) != null && _int(x['days']) != null)
          RxStep(_num(x['amount'])!, _int(x['days'])!),
    ],
    gapSeconds: _int(r['gap_seconds']),
    sites: [
      for (final x in (r['sites'] is List ? r['sites'] as List : const []))
        if (x is String && injectionSites.contains(x)) x,
    ],
  );
}

/// The first stated allergy whose word is in a medicine's name (P19). The app can't know drug families, so this only
/// catches the word itself; the allergy band stays on the pad either way.
String? allergyClash(String medicine, List<String> allergies) {
  final m = medicine.toLowerCase();
  for (final a in allergies) {
    final words = a.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.length >= 4);
    if (words.any(m.contains)) return a;
  }
  return null;
}

@immutable
class RxPatient {
  const RxPatient({
    this.name = '',
    this.age,
    this.token,
    this.day,
    this.reason,
    this.allergies = const [],
    this.conditions = const [],
  });
  final String name;
  final int? age;
  final int? token;
  final DateTime? day;
  final String? reason;
  final List<String> allergies;
  final List<String> conditions;
}

@immutable
class RxDoctor {
  const RxDoctor({this.fullName = '', this.speciality, this.council, this.registrationNumber});
  final String fullName;
  final String? speciality;
  final String? council;
  final String? registrationNumber;
}

@immutable
class RxPlace {
  const RxPlace({this.name = '', this.address = '', this.city = '', this.pincode = ''});
  final String name;
  final String address;
  final String city;
  final String pincode;
  String get where => [address, city, pincode].where((s) => s.isNotEmpty).join(', ');
}

/// A prescription: on the doctor's pad while it's written, the patient's plan once signed.
@immutable
class Prescription {
  const Prescription({
    required this.id,
    required this.visitId,
    this.signedAt,
    this.openedAt,
    this.items = const [],
    this.advice = const [],
    this.tests = const [],
    this.reviewDays,
    this.comeBackIf = const [],
    this.note,
    this.allergyKept = const [],
    this.patient = const RxPatient(),
    this.doctor = const RxDoctor(),
    this.place = const RxPlace(),
  });
  final String id;
  final String visitId;
  final DateTime? signedAt;
  final DateTime? openedAt;
  final List<RxItem> items;
  final List<String> advice;
  final List<String> tests;
  final int? reviewDays;
  final List<String> comeBackIf;
  final String? note;
  final List<String> allergyKept;
  final RxPatient patient;
  final RxDoctor doctor;
  final RxPlace place;

  bool get signed => signedAt != null;
  bool get allChecked => items.every((i) => i.checked);
  bool get hasSomething => items.isNotEmpty || tests.isNotEmpty || advice.isNotEmpty;
}

Prescription? prescriptionFrom(Object? raw) {
  if (raw is! Map || raw['id'] is! String || raw['visit_id'] is! String) return null;
  final p = raw['patient'], d = raw['doctor'], pl = raw['place'];
  final card = p is Map && p['card'] is Map ? p['card'] as Map : const {};
  return Prescription(
    id: raw['id'] as String,
    visitId: raw['visit_id'] as String,
    signedAt: _time(raw['signed_at']),
    openedAt: _time(raw['opened_at']),
    items: [for (final i in (raw['items'] is List ? raw['items'] as List : const [])) ?_item(i)],
    advice: _texts(raw['advice']),
    tests: _texts(raw['tests']),
    reviewDays: _int(raw['review_days']),
    comeBackIf: _texts(raw['come_back_if']),
    note: _text(raw['note']),
    allergyKept: _texts(raw['allergy_kept']),
    patient: p is Map
        ? RxPatient(
            name: _text(p['name']) ?? '',
            age: _int(p['age']),
            token: _int(p['token']),
            day: p['day'] is String ? DateTime.tryParse('${p['day']}T00:00:00Z') : null,
            reason: _text(p['reason']),
            allergies: _texts(card['allergies']),
            conditions: _texts(card['conditions']),
          )
        : const RxPatient(),
    doctor: d is Map
        ? RxDoctor(
            fullName: _text(d['full_name']) ?? '',
            speciality: _text(d['speciality']),
            council: _text(d['council']),
            registrationNumber: _text(d['registration_number']),
          )
        : const RxDoctor(),
    place: pl is Map
        ? RxPlace(
            name: _text(pl['name']) ?? '',
            address: _text(pl['address']) ?? '',
            city: _text(pl['city']) ?? '',
            pincode: _text(pl['pincode']) ?? '',
          )
        : const RxPlace(),
  );
}

/// The doctor's brief for one visit (P15).
@immutable
class Brief {
  const Brief({
    required this.visitId,
    required this.token,
    required this.name,
    this.age,
    this.reason,
    this.status = 'booked',
    this.runningLate = false,
    this.checkedIn = false,
    this.allergies = const [],
    this.conditions = const [],
    this.shared = false,
    this.plan,
    this.lastDay,
    this.lastReason,
    this.lastMedicines = const [],
    this.lastCheckin,
    this.taking,
    this.questions = const [],
  });
  final String visitId;
  final int token;
  final String name;
  final int? age;
  final String? reason;
  final String status;
  final bool runningLate;
  final bool checkedIn;
  final List<String> allergies;
  final List<String> conditions;
  final bool shared;

  /// 'draft', 'signed' or null.
  final String? plan;
  final DateTime? lastDay;
  final String? lastReason;
  final List<String> lastMedicines;
  final String? lastCheckin;

  /// Their medicines from you over the last two weeks, as they logged them (MD-12). Null: none to show.
  final Taking? taking;

  /// Questions they saved for you for this visit, as typed, oldest first (READY, `brief_questions`).
  final List<String> questions;
}

/// How someone took a doctor's medicines over two weeks: counts and their own words, nothing added.
@immutable
class Taking {
  const Taking({
    required this.due,
    required this.taken,
    this.skipped = 0,
    this.skippedAt = const {},
    this.notes = const [],
  });
  final int due;
  final int taken;
  final int skipped;
  final Map<String, int> skippedAt;
  final List<(String, String)> notes;
}

Brief? briefFrom(Object? raw, {List<String> questions = const []}) {
  if (raw is! Map || raw['id'] is! String) return null;
  final card = raw['card'];
  final last = raw['last'];
  return Brief(
    visitId: raw['id'] as String,
    token: _int(raw['token']) ?? 0,
    name: _text(raw['visitor_name']) ?? '',
    age: _int(raw['visitor_age']),
    reason: _text(raw['reason']),
    status: _text(raw['status']) ?? 'booked',
    runningLate: raw['running_late'] == true,
    checkedIn: raw['checked_in'] == true,
    allergies: card is Map ? _texts(card['allergies']) : const [],
    conditions: card is Map ? _texts(card['conditions']) : const [],
    shared: card is Map,
    plan: _text(raw['plan']),
    lastDay: last is Map && last['day'] is String ? DateTime.tryParse('${last['day']}T00:00:00Z') : null,
    lastReason: last is Map ? _text(last['reason']) : null,
    lastMedicines: last is Map ? _texts(last['medicines']) : const [],
    lastCheckin: last is Map ? _text(last['checkin']) : null,
    taking: _taking(raw['medicines']),
    questions: questions,
  );
}

/// `brief_questions` as the server sends it: each question's words, as typed.
List<String> briefQuestionsFrom(Object? raw) => [
  if (raw is List)
    for (final q in raw)
      if (q is Map && _text(q['text']) != null) q['text'] as String,
];

Taking? _taking(Object? m) {
  if (m is! Map || _int(m['due']) == null) return null;
  final at = m['skipped_at'];
  return Taking(
    due: _int(m['due'])!,
    taken: _int(m['taken']) ?? 0,
    skipped: _int(m['skipped']) ?? 0,
    skippedAt: {
      if (at is Map)
        for (final e in at.entries)
          if (e.key is String && _int(e.value) != null) e.key as String: _int(e.value)!,
    },
    notes: [
      for (final n in (m['notes'] is List ? m['notes'] as List : const []))
        if (n is Map && n['text'] is String) (_text(n['medicine']) ?? '', n['text'] as String),
    ],
  );
}

@immutable
class RxTemplate {
  const RxTemplate({required this.id, required this.name, this.used = 0, this.medicines = 0, this.tests = 0});
  final String id;
  final String name;
  final int used;
  final int medicines;
  final int tests;
}

List<RxTemplate> templatesFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && r['id'] is String && r['name'] is String)
      RxTemplate(
        id: r['id'] as String,
        name: r['name'] as String,
        used: _int(r['used']) ?? 0,
        medicines: _int(r['medicines']) ?? 0,
        tests: _int(r['tests']) ?? 0,
      ),
];

@immutable
class RxHistoryRow {
  const RxHistoryRow({
    required this.id,
    required this.visitId,
    required this.signedAt,
    required this.name,
    this.age,
    this.opened = false,
    this.medicines = 0,
    this.tests = 0,
    this.advice = 0,
  });
  final String id;
  final String visitId;
  final DateTime signedAt;
  final String name;
  final int? age;
  final bool opened;
  final int medicines;
  final int tests;
  final int advice;
}

List<RxHistoryRow> historyFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && r['id'] is String && _time(r['signed_at']) != null)
      RxHistoryRow(
        id: r['id'] as String,
        visitId: _text(r['visit_id']) ?? '',
        signedAt: _time(r['signed_at'])!,
        name: _text(r['visitor_name']) ?? '',
        age: _int(r['visitor_age']),
        opened: r['opened'] == true,
        medicines: _int(r['medicines']) ?? 0,
        tests: _int(r['tests']) ?? 0,
        advice: _int(r['advice']) ?? 0,
      ),
];

/// The doctor's own words, most used first (P17, P20).
@immutable
class DoctorWords {
  const DoctorWords({
    this.medicines = const [],
    this.tests = const [],
    this.advice = const [],
    this.comeBackIf = const [],
  });
  final List<String> medicines;
  final List<String> tests;
  final List<String> advice;
  final List<String> comeBackIf;
}

DoctorWords wordsFrom(Object? raw) => raw is Map
    ? DoctorWords(
        medicines: _texts(raw['medicines']),
        tests: _texts(raw['tests']),
        advice: _texts(raw['advice']),
        comeBackIf: _texts(raw['come_back_if']),
      )
    : const DoctorWords();

/// A plan with medicines still running (Today).
@immutable
class RunningPlan {
  const RunningPlan({
    required this.visitId,
    required this.signedAt,
    required this.doctor,
    this.forSelf = true,
    this.visitorName = '',
    this.items = const [],
  });
  final String visitId;
  final DateTime signedAt;
  final String doctor;
  final bool forSelf;
  final String visitorName;
  final List<RxItem> items;
}

List<RunningPlan> plansFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && r['visit_id'] is String && _time(r['signed_at']) != null)
      RunningPlan(
        visitId: r['visit_id'] as String,
        signedAt: _time(r['signed_at'])!,
        doctor: _text(r['doctor']) ?? '',
        forSelf: r['for_self'] != false,
        visitorName: _text(r['visitor_name']) ?? '',
        items: [for (final i in (r['items'] is List ? r['items'] as List : const [])) ?_item(i)],
      ),
];

/// A check-in waiting (CI-01).
@immutable
class Checkin {
  const Checkin({
    required this.visitId,
    required this.doctor,
    this.doctorId = '',
    this.forSelf = true,
    this.visitorName = '',
  });
  final String visitId;
  final String doctor;

  /// For "Book an earlier visit" with the same doctor.
  final String doctorId;
  final bool forSelf;
  final String visitorName;
}

List<Checkin> checkinsFrom(Object? raw) => [
  for (final r in (raw is List ? raw : const []))
    if (r is Map && r['visit_id'] is String)
      Checkin(
        visitId: r['visit_id'] as String,
        doctor: _text(r['doctor']) ?? '',
        doctorId: _text(r['doctor_id']) ?? '',
        forSelf: r['for_self'] != false,
        visitorName: _text(r['visitor_name']) ?? '',
      ),
];

/// What a doctor's step on the pad came to: the prescription as it now stands, or the refusal's word and field.
typedef PadResult = ({Prescription? rx, String? word, String? what});

abstract class PadService {
  /// Throws when unreachable.
  Future<Brief?> brief(String visitId);
  Future<PadResult> open(String visitId);
  Future<PadResult> saveItem(String rxId, RxItem item);
  Future<PadResult> removeItem(String itemId);
  Future<PadResult> checkItem(String itemId);

  /// The doctor's "no substitute" on a line, before signing (P18).
  Future<PadResult> noSwap(String itemId, bool on);
  Future<PadResult> saveRest(
    String rxId, {
    required List<String> advice,
    required List<String> tests,
    int? reviewDays,
    required List<String> comeBackIf,
    String? note,
  });
  Future<PadResult> keepAllergy(String rxId, String medicine);
  Future<PadResult> repeatLast(String rxId);
  Future<PadResult> sign(String rxId);
  Future<List<RxTemplate>> templates();
  Future<String?> saveTemplate(String rxId, String name);
  Future<PadResult> useTemplate(String rxId, String templateId);
  Future<List<RxHistoryRow>> history();
  Future<DoctorWords> words();
}

abstract class PlanService {
  /// Shares my card for today's visit (or not). True when something was shared; throws when unreachable.
  Future<bool> share(String visitId, {required bool share});

  /// Null: no plan yet. Throws when unreachable.
  Future<Prescription?> plan(String visitId);
  Future<List<RunningPlan>> plans();
  Future<List<Checkin>> checkins();

  /// Null when kept; otherwise the refusal's word.
  Future<String?> answer(String visitId, String answer);
  Future<String?> heard(String visitId, String heard);
}

class SupabasePadService implements PadService {
  SupabasePadService(SupabaseClient this._client) : _call = null;

  /// For tests: every call goes to [call] with exactly what would reach the server.
  SupabasePadService.withRpc(Future<Object?> Function(String fn, Map<String, Object?> params) call)
    : _client = null,
      _call = call;

  final SupabaseClient? _client;
  final Future<Object?> Function(String fn, Map<String, Object?> params)? _call;

  Future<Object?> _rpc(String fn, Map<String, Object?> params) =>
      (_call?.call(fn, params) ?? _client!.rpc<dynamic>(fn, params: params)).timeout(const Duration(seconds: 15));

  Future<PadResult> _rx(String fn, Map<String, Object?> params) async {
    try {
      final rx = prescriptionFrom(await _rpc(fn, params));
      return (rx: rx, word: rx == null ? 'failed' : null, what: null);
    } on PostgrestException catch (e) {
      return (rx: null, word: e.message, what: e.details is String ? e.details as String : null);
    } catch (_) {
      return (rx: null, word: 'failed', what: null);
    }
  }

  @override
  Future<Brief?> brief(String visitId) async {
    final raw = await _rpc('visit_brief', {'visit_id': visitId});
    if (raw is! Map) return null;
    return briefFrom(raw, questions: briefQuestionsFrom(await _rpc('brief_questions', {'visit_id': visitId})));
  }

  @override
  Future<PadResult> open(String visitId) => _rx('pad_open', {'visit_id': visitId});

  /// A line with its steps, gap and sites, in one go (`pad_save_line`, which checks everything `pad_save_item` does).
  @override
  Future<PadResult> saveItem(String rxId, RxItem item) =>
      _rx('pad_save_line', {'prescription_id': rxId, 'item': item.toJson(), 'item_id': item.id});

  @override
  Future<PadResult> removeItem(String itemId) => _rx('pad_remove_item', {'item_id': itemId});

  @override
  Future<PadResult> checkItem(String itemId) => _rx('pad_check_item', {'item_id': itemId});

  @override
  Future<PadResult> noSwap(String itemId, bool on) => _rx('pad_no_swap', {'item_id': itemId, 'on_': on});

  @override
  Future<PadResult> saveRest(
    String rxId, {
    required List<String> advice,
    required List<String> tests,
    int? reviewDays,
    required List<String> comeBackIf,
    String? note,
  }) => _rx('pad_save_rest', {
    'prescription_id': rxId,
    'advice': advice,
    'tests': tests,
    'review_days': reviewDays,
    'come_back_if': comeBackIf,
    'note': note,
  });

  @override
  Future<PadResult> keepAllergy(String rxId, String medicine) =>
      _rx('pad_keep_allergy', {'prescription_id': rxId, 'medicine': medicine});

  @override
  Future<PadResult> repeatLast(String rxId) => _rx('pad_repeat_last', {'prescription_id': rxId});

  @override
  Future<PadResult> sign(String rxId) => _rx('pad_sign', {'prescription_id': rxId});

  @override
  Future<List<RxTemplate>> templates() async => templatesFrom(await _rpc('my_templates', const {}));

  @override
  Future<String?> saveTemplate(String rxId, String name) async {
    try {
      await _rpc('save_template', {'prescription_id': rxId, 'name': name.trim()});
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<PadResult> useTemplate(String rxId, String templateId) =>
      _rx('use_template', {'prescription_id': rxId, 'template_id': templateId});

  @override
  Future<List<RxHistoryRow>> history() async => historyFrom(await _rpc('my_prescriptions', const {}));

  @override
  Future<DoctorWords> words() async => wordsFrom(await _rpc('my_words', const {}));
}

class SupabasePlanService implements PlanService {
  SupabasePlanService(this._client, {this.kept});
  final SupabaseClient _client;

  /// Where the last answers of `my_plans` and each running plan are kept on this phone for Today (TODAY-02).
  final KeptReads? kept;

  Future<Object?> _rpc(String fn, Map<String, Object?> params) =>
      _client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));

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
  Future<bool> share(String visitId, {required bool share}) async {
    final r = await _rpc('share_for_visit', {'visit_id': visitId, 'share': share});
    return r is Map && r['shared'] == true;
  }

  @override
  Future<Prescription?> plan(String visitId) async {
    final raw = await _rpc('visit_plan', {'visit_id': visitId});
    await kept?.put('visit_plan:$visitId', raw);
    return prescriptionFrom(raw);
  }

  @override
  Future<List<RunningPlan>> plans() async {
    final raw = await _rpc('my_plans', const {});
    await kept?.put('my_plans', raw);
    return plansFrom(raw);
  }

  @override
  Future<List<Checkin>> checkins() async => checkinsFrom(await _rpc('my_checkins', const {}));

  @override
  Future<String?> answer(String visitId, String answer) =>
      _word('answer_checkin', {'visit_id': visitId, 'answer': answer});

  @override
  Future<String?> heard(String visitId, String heard) => _word('visit_heard', {'visit_id': visitId, 'heard': heard});
}

final padServiceProvider = Provider<PadService>((ref) => SupabasePadService(ref.read(supabaseProvider)));
final planServiceProvider = Provider<PlanService>(
  (ref) => SupabasePlanService(ref.read(supabaseProvider), kept: ref.read(keptReadsProvider)),
);
