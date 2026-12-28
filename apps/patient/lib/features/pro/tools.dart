import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/porcelain/riso_icon.dart' show RisoGlyph;
import '../book/book.dart' show istDay;
import 'growth.dart' show growthEntryOk, growthPrefsOk;
import 'pregnancy.dart' show pregnancyEntryOk;
import 'machines.dart' show MAnswer;

/// S3 and the specialty tools (deep 11, deep 12) on `20261229090000_pro_tools` (TL-01 … TL-10): which tools her
/// specialty starts with and her own choices (`my_pro_tools`, `pro_tool_set`), one store for what a tool keeps about
/// her own patients (`pro_tool_entries`, `pro_tool_add`, `pro_tool_strike`; a mistake is struck with her reason and
/// stays), and S7's reviews she set (`doctor_reviews`, `doctor_review_remind`, `my_free_tokens`). Every number a tool
/// works out names its formula and source; no tool judges.

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// A day as the server names it ("2026-12-07"), as an India day: its date at midnight, UTC-flagged like [istDay].
DateTime? _day(Object? v) {
  final d = v is String ? DateTime.tryParse(v) : null;
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

int? _int(Object? v) => v is num ? v.toInt() : null;

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

/// A list of her own (the OT today, reviews due), or one patient's record (growth, the tooth chart).
enum ToolShape { list, patient }

/// One specialty tool: its plan ID, the specialty it belongs to, what it's called and does.
@immutable
class ToolInfo {
  const ToolInfo(this.id, this.specialty, this.name, this.does, this.glyph, {this.shape = ToolShape.patient});

  /// The plan's ID (S4 … S42), the server's `tool`.
  final String id;
  final String specialty;
  final String name;
  final String does;
  final RisoGlyph glyph;
  final ToolShape shape;
}

/// Every specialty tool, in the plan's order of IDs. The server holds which specialties start each one.
const toolCatalogue = <ToolInfo>[
  ToolInfo(
    'S4',
    'Orthopaedics',
    'Today’s OT',
    'Each case’s consent, fitness, implant and tests',
    RisoGlyph.calendar,
    shape: ToolShape.list,
  ),
  ToolInfo(
    'S5',
    'Orthopaedics',
    'Op notes and implants',
    'Your dictation in its parts, implants by barcode',
    RisoGlyph.records,
  ),
  ToolInfo(
    'S6',
    'Orthopaedics',
    'Range of movement',
    'Each joint and direction over time, as measured',
    RisoGlyph.patients,
  ),
  ToolInfo(
    'S7',
    'General medicine',
    'Reviews you set, overdue',
    'Who’s past the review you asked for, with Remind',
    RisoGlyph.calendar,
    shape: ToolShape.list,
  ),
  ToolInfo('S8', 'Paediatrics', 'Growth and vaccines', 'Growth on WHO charts, vaccines due', RisoGlyph.patients),
  ToolInfo(
    'S9',
    'Obstetrics and gynaecology',
    'The pregnancy line',
    'Visits, scans and tests at their week',
    RisoGlyph.calendar,
  ),
  ToolInfo(
    'S10',
    'Geriatrics',
    'One list of every medicine',
    'From every doctor’s shared prescriptions',
    RisoGlyph.capsule,
  ),
  ToolInfo(
    'S11',
    'Endocrinology',
    '14 days of glucose as one day',
    'From a glucose monitor, your target range',
    RisoGlyph.drop,
  ),
  ToolInfo(
    'S12',
    'Pulmonology',
    'Breathing tests, predicted values',
    'From the spirometer, GLI equations',
    RisoGlyph.clock,
  ),
  ToolInfo(
    'S13',
    'Infectious disease',
    'Cultures and your hospital’s rules',
    'Each culture as it grows',
    RisoGlyph.records,
  ),
  ToolInfo('S14', 'Rheumatology', 'The 28-joint count', 'DAS28 and CDAI, each with its formula', RisoGlyph.patients),
  ToolInfo(
    'S15',
    'Cardiology',
    'ECGs, home pressure, stents',
    'Every ECG, readings at home, the stent card',
    RisoGlyph.heart,
  ),
  ToolInfo(
    'S16',
    'Cardiothoracic surgery',
    'The ICU handover',
    'SBAR, written by you',
    RisoGlyph.forward,
    shape: ToolShape.list,
  ),
  ToolInfo('S17', 'Neurology', 'The seizure diary', 'How often, by week or month', RisoGlyph.calendar),
  ToolInfo('S18', 'Neurosurgery', 'Images side by side', 'Scans over time from the hospital', RisoGlyph.records),
  ToolInfo('S19', 'Nephrology', 'Dialysis and kidney numbers', 'Sessions and results over time', RisoGlyph.drop),
  ToolInfo('S20', 'Haematology', 'Counts and transfusions', 'Counts over time, every unit given', RisoGlyph.drop),
  ToolInfo('S21', 'Oncology', 'Cycles and side effects', 'Each cycle, what they logged between', RisoGlyph.calendar),
  ToolInfo('S22', 'Critical care', 'The ICU board', 'Every bed on one board', RisoGlyph.heart, shape: ToolShape.list),
  ToolInfo(
    'S23',
    'General surgery',
    'Before theatre',
    'The pre-op checklist, each tick from what proves it',
    RisoGlyph.records,
    shape: ToolShape.list,
  ),
  ToolInfo(
    'S24',
    'Urology',
    'Stents to come out',
    'Every stent you placed, with its date',
    RisoGlyph.calendar,
    shape: ToolShape.list,
  ),
  ToolInfo('S25', 'ENT', 'The audiogram', 'Hearing by frequency, each ear', RisoGlyph.chat),
  ToolInfo('S26', 'Ophthalmology', 'Vision and pressure', 'Acuity and eye pressure over time', RisoGlyph.patients),
  ToolInfo('S27', 'Plastic surgery', 'Photos at the same angle', 'Before and after, with their yes', RisoGlyph.records),
  ToolInfo('S28', 'Gastroenterology', 'Endoscopy reports', 'Your dictation in standard terms', RisoGlyph.records),
  ToolInfo(
    'S29',
    'Anaesthesia',
    'Pre-anaesthetic checks',
    'Fit or not, in your words',
    RisoGlyph.heart,
    shape: ToolShape.list,
  ),
  ToolInfo(
    'S30',
    'Emergency medicine',
    'The triage board',
    'Who’s here, by level',
    RisoGlyph.heart,
    shape: ToolShape.list,
  ),
  ToolInfo('S31', 'Dermatology', 'Pins and photos', 'Each spot on the body map, over time', RisoGlyph.patients),
  ToolInfo('S32', 'Psychiatry', 'Questionnaires over time', 'PHQ-9 and GAD-7, as scored', RisoGlyph.chat),
  ToolInfo(
    'S33',
    'Physical medicine and rehabilitation',
    'The Barthel Index',
    'Ten items, scored by you',
    RisoGlyph.patients,
  ),
  ToolInfo('S34', 'Sports medicine', 'Return to play', 'Stage by stage, each one yours to clear', RisoGlyph.forward),
  ToolInfo('S35', 'Radiology', 'Dictation to report', 'Your report, signed', RisoGlyph.records, shape: ToolShape.list),
  ToolInfo(
    'S36',
    'Pathology',
    'The sign-off queue',
    'Reports waiting for your signature',
    RisoGlyph.records,
    shape: ToolShape.list,
  ),
  ToolInfo(
    'S37',
    'Dentistry',
    'The tooth chart and plan',
    'Every tooth, the plan sent for their yes',
    RisoGlyph.patients,
  ),
  ToolInfo('S38', 'Ayurveda', 'Prakriti and the pad', 'As the questionnaire scores it', RisoGlyph.records),
  ToolInfo('S39', 'Homoeopathy', 'Case notes and potencies', 'Every remedy and potency, by date', RisoGlyph.records),
  ToolInfo('S40', 'Physiotherapy', 'Exercise plans', 'Sent to them, ticked by them', RisoGlyph.patients),
  ToolInfo('S41', 'Clinical psychology', 'Locked session notes', 'Only you open them', RisoGlyph.lock),
  ToolInfo('S42', 'Optometry', 'Refraction and the optician', 'The power as you wrote it', RisoGlyph.patients),
];

ToolInfo? toolInfo(String id) => toolCatalogue.where((t) => t.id == id).firstOrNull;

/// The tools that run on the live server today; the others say they switch on soon.
const liveTools = {'S7', 'S8', 'S9'};

/// One tool as the server has it for her: hers (her specialty's) or not, on or off, set up as she set it.
@immutable
class ToolState {
  const ToolState({required this.info, required this.own, required this.on, this.prefs});
  final ToolInfo info;
  final bool own;
  final bool on;
  final Map<String, dynamic>? prefs;

  ToolState withOn(bool v) => ToolState(info: info, own: own, on: v, prefs: prefs);
}

/// Her Pro: her specialty as her register entry says, whether a person has approved her, and every tool.
@immutable
class ProTools {
  const ProTools({this.speciality, required this.approved, required this.tools});

  factory ProTools.from(Map<String, dynamic> r) => ProTools(
    speciality: _s(r['speciality']),
    approved: r['approved'] == true,
    tools: [
      for (final t in (r['tools'] is List ? r['tools'] as List : const []))
        if (t is Map && toolInfo('${t['tool']}') != null)
          ToolState(
            info: toolInfo('${t['tool']}')!,
            own: t['own'] == true,
            on: t['on'] == true,
            prefs: t['prefs'] is Map ? (t['prefs'] as Map).cast() : null,
          ),
    ],
  );

  final String? speciality;
  final bool approved;
  final List<ToolState> tools;

  List<ToolState> get own => [
    for (final t in tools)
      if (t.own) t,
  ];
  List<ToolState> get added => [
    for (final t in tools)
      if (!t.own && t.on) t,
  ];
  List<ToolState> get on => [
    for (final t in tools)
      if (t.on) t,
  ];
  bool isOn(String id) => tools.any((t) => t.info.id == id && t.on);

  ProTools withTool(String id, bool v) => ProTools(
    speciality: speciality,
    approved: approved,
    tools: [for (final t in tools) t.info.id == id ? t.withOn(v) : t],
  );
}

/// What a tool keeps about one of her patients, as she entered it; struck with her reason, never changed.
@immutable
class ToolEntry {
  const ToolEntry({
    required this.id,
    required this.kind,
    required this.data,
    required this.at,
    required this.madeAt,
    this.struckAt,
    this.struckReason,
  });

  static ToolEntry? from(Object? r) => r is Map && r['id'] is String && _at(r['at']) != null
      ? ToolEntry(
          id: r['id'] as String,
          kind: '${r['kind']}',
          data: r['data'] is Map ? (r['data'] as Map).cast() : const {},
          at: _at(r['at'])!,
          madeAt: _at(r['made_at']) ?? _at(r['at'])!,
          struckAt: _at(r['struck_at']),
          struckReason: _s(r['struck_reason']),
        )
      : null;

  final String id;
  final String kind;
  final Map<String, dynamic> data;
  final DateTime at;
  final DateTime madeAt;
  final DateTime? struckAt;
  final String? struckReason;

  bool get struck => struckAt != null;
}

/// S7: where a review she set stands.
enum ReviewState { past, upcoming, closed }

ReviewState _state(Object? v) => switch (v) {
  'past' => ReviewState.past,
  'upcoming' => ReviewState.upcoming,
  _ => ReviewState.closed,
};

/// S7: one review she set on a signed prescription, for one person on her list.
@immutable
class ReviewItem {
  const ReviewItem({
    required this.key,
    required this.name,
    this.age,
    required this.state,
    required this.reviewDays,
    required this.setOn,
    required this.reviewOn,
    this.laterDay,
    this.remindedAt,
  });

  static ReviewItem? from(Object? r) =>
      r is Map && r['key'] is String && _int(r['review_days']) != null && _day(r['review_on']) != null
      ? ReviewItem(
          key: r['key'] as String,
          name: '${r['name']}',
          age: _int(r['age']),
          state: _state(r['state']),
          reviewDays: _int(r['review_days'])!,
          setOn: _day(r['set_on']) ?? _day(r['review_on'])!,
          reviewOn: _day(r['review_on'])!,
          laterDay: _day(r['later_day']),
          remindedAt: _at(r['reminded_at']),
        )
      : null;

  final String key;
  final String name;
  final int? age;
  final ReviewState state;
  final int reviewDays;
  final DateTime setOn;
  final DateTime reviewOn;

  /// The visit booked or seen since, which closed it.
  final DateTime? laterDay;
  final DateTime? remindedAt;

  ReviewItem reminded(DateTime at) => ReviewItem(
    key: key,
    name: name,
    age: age,
    state: state,
    reviewDays: reviewDays,
    setOn: setOn,
    reviewOn: reviewOn,
    laterDay: laterDay,
    remindedAt: at,
  );
}

/// One of her free tokens, to offer in a reminder. Nothing is held: they book it themselves.
@immutable
class FreeToken {
  const FreeToken({required this.token, required this.at});
  static FreeToken? from(Object? r) => r is Map && _int(r['token']) != null && _at(r['at']) != null
      ? FreeToken(token: _int(r['token'])!, at: _at(r['at'])!)
      : null;
  final int token;
  final DateTime at;
}

abstract class ToolsService {
  /// TL-01: her specialty and every tool.
  Future<MAnswer<ProTools>> mine();

  /// TL-02: one tool on or off.
  Future<MAnswer<bool>> set(String tool, bool on);

  /// How a tool works for her, as she set it.
  Future<MAnswer<bool>> setPrefs(String tool, Map<String, Object?> prefs);

  /// TL-04: what one tool keeps about one of her patients, newest first.
  Future<MAnswer<List<ToolEntry>>> entries(String key, String tool);

  /// TL-05: keep one entry, measured or given at [at].
  Future<MAnswer<String>> add(String key, String tool, String kind, Map<String, Object?> data, DateTime at);

  /// TL-06: strike her own entry with her reason.
  Future<MAnswer<bool>> strike(String id, String reason);

  /// TL-07: S7's reviews.
  Future<MAnswer<List<ReviewItem>>> reviews();

  /// TL-08: her reminder, in her words; when it went.
  Future<MAnswer<DateTime>> remind(String key, String text);

  /// Her own next free tokens, to offer.
  Future<MAnswer<List<FreeToken>>> freeTokens();

  /// GR-05: her words from a tool to that person's conversation; when it went.
  Future<MAnswer<DateTime>> note(String key, String tool, String text);

  /// When that tool last wrote to that person.
  Future<MAnswer<({DateTime? at})>> lastNote(String key, String tool);
}

final toolsServiceProvider = Provider<ToolsService>((ref) => SupabaseToolsService(ref.watch(supabaseProvider)));

class SupabaseToolsService implements ToolsService {
  SupabaseToolsService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions).
  SupabaseToolsService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
    : client = null;

  final SupabaseClient? client;
  final Future<Object?> Function(String fn, Map<String, Object?>? params)? rpc;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await (rpc?.call(fn, params) ?? client!.rpc<dynamic>(fn, params: params)).timeout(
        const Duration(seconds: 12),
      );
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<ProTools>> mine() =>
      _call('my_pro_tools', null, (r) => r is Map ? ProTools.from(r.cast<String, dynamic>()) : null);

  @override
  Future<MAnswer<bool>> set(String tool, bool on) => _call('pro_tool_set', {'p_tool': tool, 'p_on': on}, (_) => true);

  @override
  Future<MAnswer<bool>> setPrefs(String tool, Map<String, Object?> prefs) =>
      _call('pro_tool_prefs_set', {'p_tool': tool, 'p_prefs': prefs}, (_) => true);

  @override
  Future<MAnswer<List<ToolEntry>>> entries(String key, String tool) => _call('pro_tool_entries', {
    'p_key': key,
    'p_tool': tool,
  }, (r) => r is List ? [for (final x in r) ?ToolEntry.from(x)] : null);

  @override
  Future<MAnswer<String>> add(String key, String tool, String kind, Map<String, Object?> data, DateTime at) => _call(
    'pro_tool_add',
    {'p_key': key, 'p_tool': tool, 'p_kind': kind, 'p_data': data, 'p_at': at.toUtc().toIso8601String()},
    (r) => r is String ? r : null,
  );

  @override
  Future<MAnswer<bool>> strike(String id, String reason) =>
      _call('pro_tool_strike', {'p_id': id, 'p_reason': reason}, (_) => true);

  @override
  Future<MAnswer<List<ReviewItem>>> reviews() =>
      _call('doctor_reviews', null, (r) => r is List ? [for (final x in r) ?ReviewItem.from(x)] : null);

  @override
  Future<MAnswer<DateTime>> remind(String key, String text) =>
      _call('doctor_review_remind', {'p_key': key, 'p_text': text}, _at);

  @override
  Future<MAnswer<List<FreeToken>>> freeTokens() =>
      _call('my_free_tokens', null, (r) => r is List ? [for (final x in r) ?FreeToken.from(x)] : null);

  @override
  Future<MAnswer<DateTime>> note(String key, String tool, String text) =>
      _call('pro_tool_note', {'p_key': key, 'p_tool': tool, 'p_text': text}, _at);

  @override
  Future<MAnswer<({DateTime? at})>> lastNote(String key, String tool) =>
      _call('pro_tool_last_note', {'p_key': key, 'p_tool': tool}, (r) => (at: _at(r)));
}

// -------------------------------------------------------------------------------------------------------- the words

abstract final class ToolWords {
  static const soon = 'Switches on soon';
  static const soonLine = 'This tool switches on soon. What it keeps will be yours, about your own patients.';
  static const yourTools = 'Your tools';
  static const yourToolsLine = 'The tools your specialty starts with, and any you added.';
  static const manage = 'Your Pro, built for you';
  static const manageLine = 'Switch a tool off, or add one from another specialty.';
  static String forSpecialty(String? s) => s == null ? 'For your practice' : 'For ${s.toLowerCase()}';
  static const coreOnly =
      'Your specialty has no tools of its own yet. Every Pro has the core, and you can add any tool.';
  static const reading = 'Reading your tools…';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Your tools couldn’t be read. Try again.';
  static const tryAgain = 'Try again';
  static const notDoctor = 'Only a doctor’s Pro has specialty tools.';
  static const off = 'That tool is off. Switch it on in Your Pro, built for you.';

  static String refusal(String? word) => switch (word) {
    'tool_off' => off,
    'not_your_patient' => 'They aren’t on your list.',
    'not_seen' => 'Only for someone you’ve seen or who is in your day today.',
    'not_due' => 'Their review isn’t due yet, or they’ve booked since.',
    'too_soon' => 'You reminded them in the last three days.',
    'too_many' => 'That’s a lot today. Try again tomorrow.',
    'field_invalid' => 'Something there isn’t right. Check it and try again.',
    'not_a_doctor' => notDoctor,
    'not_a_verified_doctor' => 'Your Pro opens once a person approves you.',
    'off' => soonLine,
    _ => 'That didn’t go through. Check your connection and try again.',
  };

  // S7, on the server
  static String seeAgain(int days) {
    if (days % 30 == 0) {
      final m = days ~/ 30;
      return m == 1 ? 'See again in 1 month' : 'See again in $m months';
    }
    if (days % 7 == 0) {
      final w = days ~/ 7;
      return w == 1 ? 'See again in 1 week' : 'See again in $w weeks';
    }
    return days == 1 ? 'See again in 1 day' : 'See again in $days days';
  }

  static String daysWord(int n) => n == 1 ? '1 day' : '$n days';
}

// -------------------------------------------------------------------------------------- the server's rules, in memory

/// The specialties that start each tool, as the migration seeds them (lower case).
const toolSpecialties = <String, List<String>>{
  'S4': ['orthopaedics', 'orthopedics'],
  'S5': ['orthopaedics', 'orthopedics'],
  'S6': ['orthopaedics', 'orthopedics'],
  'S7': ['general medicine', 'general practice', 'general physician', 'family medicine', 'internal medicine'],
  'S8': ['paediatrics', 'pediatrics'],
  'S9': ['obstetrics and gynaecology', 'obstetrics and gynecology', 'gynaecology', 'ob-gyn'],
  'S10': ['geriatrics', 'geriatric medicine'],
  'S11': ['endocrinology'],
  'S12': ['pulmonology', 'pulmonary medicine', 'respiratory medicine'],
  'S13': ['infectious disease', 'infectious diseases'],
  'S14': ['rheumatology'],
  'S15': ['cardiology'],
  'S16': ['cardiothoracic surgery', 'cardiothoracic and vascular surgery'],
  'S17': ['neurology'],
  'S18': ['neurosurgery'],
  'S19': ['nephrology'],
  'S20': ['haematology', 'hematology', 'clinical haematology'],
  'S21': ['oncology', 'medical oncology'],
  'S22': ['critical care', 'critical care medicine'],
  'S23': ['general surgery'],
  'S24': ['urology'],
  'S25': ['ent', 'otorhinolaryngology'],
  'S26': ['ophthalmology'],
  'S27': ['plastic surgery'],
  'S28': ['gastroenterology'],
  'S29': ['anaesthesia', 'anaesthesiology', 'anesthesiology'],
  'S30': ['emergency medicine'],
  'S31': ['dermatology'],
  'S32': ['psychiatry'],
  'S33': ['physical medicine and rehabilitation', 'rehabilitation'],
  'S34': ['sports medicine'],
  'S35': ['radiology', 'radiodiagnosis'],
  'S36': ['pathology'],
  'S37': ['dentistry'],
  'S38': ['ayurveda'],
  'S39': ['homoeopathy', 'homeopathy'],
  'S40': ['physiotherapy'],
  'S41': ['clinical psychology'],
  'S42': ['optometry'],
};

/// The server's rules in memory, for the atlas and tests: her specialty starts its own tools, her choices win, a
/// reminder once in three days for a review that's due, nothing kept that a tool doesn't name.
class MemoryToolsService implements ToolsService {
  MemoryToolsService({this.speciality = 'General medicine', this.approved = true, List<ReviewItem>? reviews})
    : _reviews = reviews ?? [];

  /// Dr Neha Patel, paediatrics: Myra Joshi's growth and doses, as the atlas draws them. [first] is Myra's first
  /// visit: no date of birth on file yet, nothing measured or recorded.
  factory MemoryToolsService.growth({bool first = false, bool one = false}) {
    final t = MemoryToolsService(speciality: 'Paediatrics');
    if (first) return t;
    final today = istDay(clock.now());
    // 9 am in India that many days before today; never later than now (the server keeps nothing in the future)
    DateTime ago(int d) {
      final t = today.subtract(Duration(days: d)).add(const Duration(hours: 3, minutes: 30));
      return t.isAfter(clock.now()) ? clock.now() : t;
    }

    t.prefs['S8'] = {'schedule': 'iap2023'};
    final born = today.subtract(const Duration(days: 548));
    var n = 0;
    void add(String kind, Map<String, Object?> data, DateTime at) => t._entries
        .putIfAbsent(('myra', 'S8'), () => [])
        .add(ToolEntry(id: 'g${n++}', kind: kind, data: data, at: at, madeAt: at));
    add('child', {'born_on': _isoDay(born), 'chart': 'girls'}, ago(548));
    if (one) {
      add('measure', {'weight_kg': 9.8, 'length_cm': 79.0, 'how': 'lying'}, ago(0));
      return t;
    }
    for (final (d, kg, cm, head) in const [
      (548, 3.0, 49.0, 33.6),
      (487, 5.0, 56.5, 38.0),
      (426, 6.2, 61.0, 40.1),
      (365, 7.0, 64.5, 41.6),
      (274, 7.8, 69.0, 43.2),
      (183, 8.5, 72.5, 44.3),
      (91, 9.2, 76.0, 45.0),
      (0, 9.8, 79.0, 45.6),
    ]) {
      add('measure', {'weight_kg': kg, 'length_cm': cm, 'how': 'lying', 'head_cm': head}, ago(d));
    }
    add('vaccine', {'name': 'BCG', 'from': 'card'}, ago(547));
    add('vaccine', {'name': 'Pentavalent, dose 3', 'from': 'card'}, ago(450));
    add('vaccine', {'name': 'MR, dose 1', 'from': 'here'}, ago(274));
    return t;
  }

  /// Dr Farah Khan, OB-GYN: Sneha Desai's pregnancy line, as the atlas draws it, at 26 weeks 3 days. [first] is a line
  /// not dated yet; [closed] a line she closed three days ago.
  factory MemoryToolsService.pregnancy({bool first = false, bool closed = false}) {
    final t = MemoryToolsService(speciality: 'Obstetrics and Gynaecology');
    if (first) return t;
    final today = istDay(clock.now());
    DateTime ago(int d) {
      final t = today.subtract(Duration(days: d)).add(const Duration(hours: 4, minutes: 30));
      return t.isAfter(clock.now()) ? clock.now() : t;
    }

    String add(String kind, Map<String, Object?> data, DateTime at) {
      final id = memoryId(t._made++);
      t._entries
          .putIfAbsent(('sneha', 'S9'), () => [])
          .add(ToolEntry(id: id, kind: kind, data: data, at: at, madeAt: at));
      return id;
    }

    String iso(DateTime d) => d.toIso8601String().substring(0, 10);
    // 26 weeks 3 days today: due in 95 days, dated by a scan at 8 weeks
    add('pregnancy', {
      'dated_by': 'scan',
      'dated_on': iso(today.subtract(const Duration(days: 129))),
      'due_on': iso(today.add(const Duration(days: 95))),
    }, ago(129));
    final ids = <String>[];
    for (final (week, until, kind, what) in const [
      (8, null, 'scan', 'Dating scan'),
      (10, null, 'visit', 'First visit, booking bloods'),
      (12, null, 'scan', 'NT scan'),
      (16, null, 'visit', 'Visit'),
      (20, null, 'scan', 'Anomaly scan'),
      (24, null, 'visit', 'Visit'),
      (24, 28, 'test', 'Glucose test'),
      (28, null, 'visit', 'Visit'),
      (32, null, 'scan', 'Growth scan'),
      (36, null, 'visit', 'Visit'),
    ]) {
      ids.add(add('stop', {'week': week, 'until_week': ?until, 'kind': kind, 'what': what}, ago(115)));
    }
    for (final (i, days, filed) in const [
      (0, 129, 'Due date set from it'),
      (1, 115, 'Booking bloods filed'),
      (2, 101, 'Report filed'),
      (3, 73, null),
      (4, 45, 'Report filed'),
    ]) {
      add('done', {'stop': ids[i], 'filed': ?filed}, ago(days));
    }
    t.notes[('sneha', 'S9')] = ago(4).add(const Duration(hours: 1, minutes: 12));
    if (closed) add('closed', const {}, ago(3));
    return t;
  }

  /// Dr Anjali Mehta's reviews: Kamla past, Arvind past and reminded, Sana coming up, Ananya closed by booking.
  factory MemoryToolsService.sample({bool none = false}) {
    final today = istDay(clock.now());
    DateTime ago(int d) => today.subtract(Duration(days: d));
    return MemoryToolsService(
      reviews: none
          ? [
              ReviewItem(
                key: 'sana',
                name: 'Sana Shaikh',
                age: 24,
                state: ReviewState.upcoming,
                reviewDays: 14,
                setOn: ago(10),
                reviewOn: ago(10).add(const Duration(days: 14)),
              ),
            ]
          : [
              ReviewItem(
                key: 'kamla',
                name: 'Kamla Devi',
                age: 67,
                state: ReviewState.past,
                reviewDays: 90,
                setOn: ago(111),
                reviewOn: ago(21),
              ),
              ReviewItem(
                key: 'arvind',
                name: 'Arvind Kulkarni',
                age: 55,
                state: ReviewState.past,
                reviewDays: 42,
                setOn: ago(56),
                reviewOn: ago(14),
                remindedAt: ago(13).add(const Duration(hours: 10, minutes: 5)),
              ),
              ReviewItem(
                key: 'sana',
                name: 'Sana Shaikh',
                age: 24,
                state: ReviewState.upcoming,
                reviewDays: 14,
                setOn: ago(10),
                reviewOn: ago(10).add(const Duration(days: 14)),
              ),
              ReviewItem(
                key: 'ananya',
                name: 'Ananya Gupta',
                age: 26,
                state: ReviewState.closed,
                reviewDays: 30,
                setOn: ago(28),
                reviewOn: ago(28).add(const Duration(days: 30)),
                laterDay: today.add(const Duration(days: 2)),
              ),
            ],
    );
  }

  String? speciality;
  bool approved;
  bool unreachable = false;
  final Map<String, bool> choices = {};
  final List<ReviewItem> _reviews;

  /// What went, as sent: the person's key and her words.
  final List<(String, String)> sent = [];

  /// What each tool keeps, by the person's key and the tool.
  final Map<(String, String), List<ToolEntry>> _entries = {};

  /// The keys of people booked but not yet seen (nothing is kept for them).
  final Set<String> unseen = {};

  /// When a tool last wrote to someone, by (key, tool); the words go to [sent].
  final Map<(String, String), DateTime> notes = {};

  /// How many entries the stand-in has made; each id is shaped like the server's.
  var _made = 0;

  bool _own(String tool) => toolSpecialties[tool]!.contains((speciality ?? '').trim().toLowerCase());

  @override
  Future<MAnswer<ProTools>> mine() async {
    if (unreachable) return const MAnswer.no('failed');
    return MAnswer.ok(
      ProTools(
        speciality: speciality,
        approved: approved,
        tools: [
          for (final t in toolCatalogue)
            ToolState(info: t, own: _own(t.id), on: choices[t.id] ?? _own(t.id), prefs: prefs[t.id]?.cast()),
        ],
      ),
    );
  }

  @override
  Future<MAnswer<bool>> set(String tool, bool on) async {
    if (unreachable) return const MAnswer.no('failed');
    if (toolInfo(tool) == null) return const MAnswer.no('field_invalid');
    choices[tool] = on;
    return const MAnswer.ok(true);
  }

  /// How each tool works for her, as she set it.
  final Map<String, Map<String, Object?>> prefs = {};

  @override
  Future<MAnswer<bool>> setPrefs(String tool, Map<String, Object?> prefs) async {
    if (unreachable) return const MAnswer.no('failed');
    if (!growthPrefsOk(tool, prefs)) return const MAnswer.no('field_invalid');
    this.prefs[tool] = {...prefs};
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<List<ToolEntry>>> entries(String key, String tool) async {
    if (unreachable) return const MAnswer.no('failed');
    if (!approved) return const MAnswer.no('not_a_verified_doctor');
    return MAnswer.ok([...?_entries[(key, tool)]]..sort((a, b) => b.at.compareTo(a.at)));
  }

  @override
  Future<MAnswer<String>> add(String key, String tool, String kind, Map<String, Object?> data, DateTime at) async {
    if (unreachable) return const MAnswer.no('failed');
    if (!approved) return const MAnswer.no('not_a_verified_doctor');
    if (!_on(tool)) return const MAnswer.no('tool_off');
    if (unseen.contains(key)) return const MAnswer.no('not_seen');
    final now = clock.now();
    final ok = switch (tool) {
      'S8' => growthEntryOk(kind, data, istDay(now)),
      'S9' => pregnancyEntryOk(kind, data, istDay(now)),
      _ => false,
    };
    if (at.isAfter(now.add(const Duration(minutes: 5))) || !ok) return const MAnswer.no('field_invalid');
    final list = _entries.putIfAbsent((key, tool), () => []);
    final e = ToolEntry(id: memoryId(_made++), kind: kind, data: {...data}, at: at, madeAt: now);
    list.add(e);
    return MAnswer.ok(e.id);
  }

  @override
  Future<MAnswer<bool>> strike(String id, String reason) async {
    if (unreachable) return const MAnswer.no('failed');
    final r = reason.trim();
    if (r.length < 3 || r.length > 200) return const MAnswer.no('field_invalid');
    for (final list in _entries.values) {
      final i = list.indexWhere((e) => e.id == id && e.struckAt == null);
      if (i >= 0) {
        final e = list[i];
        list[i] = ToolEntry(
          id: e.id,
          kind: e.kind,
          data: e.data,
          at: e.at,
          madeAt: e.madeAt,
          struckAt: clock.now(),
          struckReason: r,
        );
        return const MAnswer.ok(true);
      }
    }
    return const MAnswer.no('not_found');
  }

  @override
  Future<MAnswer<DateTime>> note(String key, String tool, String text) async {
    if (unreachable) return const MAnswer.no('failed');
    if (tool != 'S8' && tool != 'S9') return const MAnswer.no('field_invalid');
    if (!_on(tool)) return const MAnswer.no('tool_off');
    if (unseen.contains(key)) return const MAnswer.no('not_seen');
    final t = text.trim();
    if (t.isEmpty || t.length > 1000) return const MAnswer.no('field_invalid');
    final now = clock.now();
    final last = notes[(key, tool)];
    if (last != null && now.difference(last) < const Duration(days: 3)) return const MAnswer.no('too_soon');
    notes[(key, tool)] = now;
    sent.add((key, t));
    return MAnswer.ok(now);
  }

  @override
  Future<MAnswer<({DateTime? at})>> lastNote(String key, String tool) async =>
      unreachable ? const MAnswer.no('failed') : MAnswer.ok((at: notes[(key, tool)]));

  bool _on(String tool) => choices[tool] ?? _own(tool);

  @override
  Future<MAnswer<List<ReviewItem>>> reviews() async {
    if (unreachable) return const MAnswer.no('failed');
    if (!approved) return const MAnswer.no('not_a_verified_doctor');
    const order = {ReviewState.past: 0, ReviewState.upcoming: 1, ReviewState.closed: 2};
    return MAnswer.ok([..._reviews]..sort((a, b) => order[a.state]!.compareTo(order[b.state]!)));
  }

  @override
  Future<MAnswer<DateTime>> remind(String key, String text) async {
    if (unreachable) return const MAnswer.no('failed');
    if (!_on('S7')) return const MAnswer.no('tool_off');
    final i = _reviews.indexWhere((r) => r.key == key);
    if (i < 0) return const MAnswer.no('not_your_patient');
    final r = _reviews[i];
    final now = clock.now();
    if (r.state == ReviewState.closed || r.reviewOn.isAfter(now.add(const Duration(days: 14)))) {
      return const MAnswer.no('not_due');
    }
    final t = text.trim();
    if (t.isEmpty || t.length > 1000) return const MAnswer.no('field_invalid');
    if (r.remindedAt != null && now.difference(r.remindedAt!) < const Duration(days: 3)) {
      return const MAnswer.no('too_soon');
    }
    _reviews[i] = r.reminded(now);
    sent.add((key, t));
    return MAnswer.ok(now);
  }

  @override
  Future<MAnswer<List<FreeToken>>> freeTokens() async {
    if (unreachable) return const MAnswer.no('failed');
    // tomorrow and the day after in India, at these times of India's day
    final d = istDay(clock.now()).add(const Duration(days: 1));
    DateTime at(int days, int h, int m) =>
        DateTime.utc(d.year, d.month, d.day + days, h, m).subtract(const Duration(hours: 5, minutes: 30));
    return MAnswer.ok([
      FreeToken(token: 9, at: at(0, 11, 10)),
      FreeToken(token: 10, at: at(0, 11, 25)),
      FreeToken(token: 3, at: at(1, 9, 40)),
    ]);
  }
}

/// An id shaped like the server's (a UUID), for entries the stand-in makes: S9's done marks name a stop by it.
String memoryId(int n) => '00000000-0000-4000-8000-${n.toRadixString(16).padLeft(12, '0')}';
