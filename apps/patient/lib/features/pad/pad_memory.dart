import 'package:clock/clock.dart';

import '../book/book.dart' show istDay;
import 'rx.dart';

/// The pad in memory, keeping the server's own rules and refusal words (migrations `20261201150000_consult` and
/// `20261202090000_medicines`): for the atlas, the screen tests and the journeys. A prescription opens only for a token
/// that's been called, is in the room or was seen, today or yesterday; a signed one never changes; it signs only with
/// something on it and every copied line checked. Nothing here suggests a medicine or fills a dose.
class MemoryPadService implements PadService {
  MemoryPadService({
    Map<String, PadVisit>? visits,
    this.doctor = PadSample.doctor,
    this.place = PadSample.place,
    this.offline = false,
    DoctorWords? words,
    this.statusOf,
  }) : _visits = visits ?? PadSample.visits(),
       _words = words ?? PadSample.words;

  /// Where each token stands now, when the day lives elsewhere (a journey's day): the server reads the visit itself.
  final String? Function(String visitId)? statusOf;

  String _status(String visitId) => statusOf?.call(visitId) ?? _visits[visitId]!.status;

  final Map<String, PadVisit> _visits;
  final RxDoctor doctor;
  final RxPlace place;
  final DoctorWords _words;

  /// Every read and step fails as if the network were down.
  bool offline;

  final Map<String, _Rx> _rx = {};
  final List<_Template> _templates = [];
  int _ids = 0;

  /// Every step that reached "the server", in order (`pad_sign`, `pad_save_line` …), for tests.
  final List<String> calls = [];

  String _id(String kind) => '$kind-${++_ids}';

  /// A signed prescription already there (an earlier visit), for Repeat last and history.
  void signed(String visitId, List<RxItem> items, {List<String> tests = const [], DateTime? at, bool opened = true}) {
    final r = _Rx(_id('rx'), visitId)
      ..items.addAll([for (final i in items) _withId(i, checked: true)])
      ..tests.addAll(tests)
      ..signedAt = at ?? clock.now().subtract(const Duration(days: 30))
      ..openedAt = opened ? (at ?? clock.now()).add(const Duration(minutes: 20)) : null;
    _rx[r.id] = r;
  }

  /// A prescription set up for an atlas screen, without recording a step: [items] as written (copied ones unchecked
  /// when [copied]), and the rest. Returns it as the server would.
  Prescription seed(
    String visitId, {
    List<RxItem> items = const [],
    bool copied = false,
    List<String> tests = const [],
    List<String> advice = const [],
    int? reviewDays,
    List<String> comeBackIf = const [],
    String? note,
    bool signed = false,
  }) {
    var r = _rx.values.where((x) => x.visitId == visitId).firstOrNull;
    if (r == null) {
      r = _Rx(_id('rx'), visitId);
      _rx[r.id] = r;
    }
    r
      ..items.addAll([for (final i in items) _withId(i, checked: !copied)])
      ..tests = [...tests]
      ..advice = [...advice]
      ..reviewDays = reviewDays
      ..comeBackIf = [...comeBackIf]
      ..note = note
      ..signedAt = signed ? clock.now() : null;
    return _json(r);
  }

  /// A template already saved.
  void template(
    String name,
    List<RxItem> items, {
    int used = 0,
    List<String> tests = const [],
    List<String> advice = const [],
  }) => _templates.add(
    _Template(_id('t'), name, [for (final i in items) _withId(i, checked: true)], tests, used, advice: advice),
  );

  RxItem _withId(RxItem i, {required bool checked, String? id, bool? noSwap}) => RxItem(
    id: id ?? _id('i'),
    name: i.name,
    amount: i.amount,
    unit: i.unit,
    schedule: i.schedule,
    morning: i.morning,
    afternoon: i.afternoon,
    night: i.night,
    whenNeeded: i.whenNeeded,
    maxPerDay: i.maxPerDay,
    gapHours: i.gapHours,
    food: i.food,
    days: i.days,
    purpose: i.purpose,
    missedNote: i.missedNote,
    checked: checked,
    noSwap: noSwap ?? i.noSwap,
    steps: i.steps,
    gapSeconds: i.gapSeconds,
    sites: i.sites,
  );

  PadResult _no(String word, [String? what]) => (rx: null, word: word, what: what);

  Prescription _json(_Rx r) {
    final v = _visits[r.visitId]!;
    return Prescription(
      id: r.id,
      visitId: r.visitId,
      signedAt: r.signedAt,
      openedAt: r.openedAt,
      items: List.unmodifiable(r.items),
      advice: List.unmodifiable(r.advice),
      tests: List.unmodifiable(r.tests),
      reviewDays: r.reviewDays,
      comeBackIf: List.unmodifiable(r.comeBackIf),
      note: r.note,
      allergyKept: List.unmodifiable(r.allergyKept),
      patient: RxPatient(
        name: v.name,
        age: v.age,
        token: v.token,
        day: v.day,
        reason: v.reason,
        allergies: v.shared ? v.allergies : const [],
        conditions: v.shared ? v.conditions : const [],
      ),
      doctor: doctor,
      place: place,
    );
  }

  /// The doctor's own draft (`private.my_draft`).
  (_Rx?, PadResult?) _draft(String rxId) {
    final r = _rx[rxId];
    if (r == null) return (null, _no('not_found'));
    if (r.signedAt != null) return (null, _no('already_signed'));
    return (r, null);
  }

  PadResult _ok(_Rx r) => (rx: _json(r), word: null, what: null);

  Future<PadResult> _step(String fn, PadResult Function() body) async {
    if (offline) return _no('failed');
    calls.add(fn);
    return body();
  }

  @override
  Future<Brief?> brief(String visitId) async {
    if (offline) throw StateError('offline');
    final v = _visits[visitId];
    if (v == null) return null;
    final r = _rx.values.where((x) => x.visitId == visitId).firstOrNull;
    return Brief(
      visitId: visitId,
      token: v.token,
      name: v.name,
      age: v.age,
      reason: v.reason,
      status: _status(visitId),
      checkedIn: v.checkedIn,
      allergies: v.shared ? v.allergies : const [],
      conditions: v.shared ? v.conditions : const [],
      shared: v.shared,
      plan: r == null ? null : (r.signedAt == null ? 'draft' : 'signed'),
      lastDay: v.lastDay,
      lastReason: v.lastReason,
      lastMedicines: v.lastMedicines,
      lastCheckin: v.lastCheckin,
      taking: v.taking,
      questions: v.questions,
    );
  }

  @override
  Future<PadResult> open(String visitId) => _step('pad_open', () {
    final v = _visits[visitId];
    if (v == null) return _no('not_found');
    final had = _rx.values.where((x) => x.visitId == visitId).firstOrNull;
    if (had != null) return _ok(had);
    final today = istDay(clock.now());
    final age = today.difference(v.day).inDays;
    if (!const ['called', 'in_room', 'done'].contains(_status(visitId)) || age < 0 || age > 1) {
      return _no('visit_not_open');
    }
    final r = _Rx(_id('rx'), visitId);
    _rx[r.id] = r;
    return _ok(r);
  });

  /// The server's field checks, in its order (`pad_save_item`).
  static String? fieldIssue(RxItem i) {
    final name = i.name.trim();
    if (name.length < 2 || name.length > 80) return 'name';
    if (i.amount < .25 || i.amount > 50) return 'amount';
    if (!units.contains(i.unit)) return 'unit';
    if (i.schedule != 'fixed' && i.schedule != 'needed') return 'schedule';
    if (i.schedule == 'fixed' && !(i.morning || i.afternoon || i.night)) return 'times';
    final w = i.whenNeeded?.trim() ?? '';
    if (i.schedule == 'needed' && (w.length < 2 || w.length > 80)) return 'when_needed';
    if (!const ['after', 'before', 'any'].contains(i.food)) return 'food';
    final p = i.purpose?.trim() ?? '';
    if (p.isNotEmpty && (p.length < 2 || p.length > 60)) return 'purpose';
    final m = i.missedNote?.trim() ?? '';
    if (m.isNotEmpty && (m.length < 2 || m.length > 200)) return 'missed_note';
    if (i.needed && i.maxPerDay != null && (i.maxPerDay! < 1 || i.maxPerDay! > 12)) return 'max_per_day';
    if (i.needed && i.gapHours != null && (i.gapHours! < 1 || i.gapHours! > 24)) return 'gap_hours';
    if (i.days != null && (i.days! < 1 || i.days! > 90)) return 'days';
    return null;
  }

  /// The server's checks of a line's steps, gap and sites (`pad_save_line`, MX-01–MX-03), first.
  static String? detailIssue(RxItem i) {
    if (i.steps.isNotEmpty) {
      if (i.needed || i.steps.length < 2 || i.steps.length > 6) return 'steps';
      num? prev;
      var total = 0;
      for (final s in i.steps) {
        if (s.amount < .25 || s.amount > 50 || s.days < 1 || s.days > 90 || s.amount == prev) return 'steps';
        prev = s.amount;
        total += s.days;
      }
      if (total > 90) return 'steps';
    }
    if (i.gapSeconds != null && (!i.dropLike || i.gapSeconds! < 15 || i.gapSeconds! > 1800)) return 'gap_seconds';
    if (i.sites.isNotEmpty &&
        (!i.injectable ||
            i.sites.length < 2 ||
            i.sites.length > 6 ||
            i.sites.toSet().length != i.sites.length ||
            !i.sites.every(injectionSites.contains))) {
      return 'sites';
    }
    return null;
  }

  @override
  Future<PadResult> saveItem(String rxId, RxItem item) => _step('pad_save_line', () {
    if (detailIssue(item) case final what?) return _no('field_invalid', what);
    final stepped = item.steps.isNotEmpty;
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    if (fieldIssue(item) case final what?) return _no('field_invalid', what);
    final needed = item.needed;
    final clean = RxItem(
      id: item.id ?? _id('i'),
      name: item.name.trim(),
      // a stepped line's amount is its first step, its days the steps' total, whatever was sent
      amount: stepped ? item.steps.first.amount : item.amount,
      unit: item.unit,
      schedule: item.schedule,
      morning: !needed && item.morning,
      afternoon: !needed && item.afternoon,
      night: !needed && item.night,
      whenNeeded: needed ? item.whenNeeded?.trim() : null,
      maxPerDay: needed ? item.maxPerDay : null,
      gapHours: needed ? item.gapHours : null,
      food: item.food,
      days: stepped ? item.steps.fold<int>(0, (a, s) => a + s.days) : item.days,
      purpose: (item.purpose?.trim().isEmpty ?? true) ? null : item.purpose!.trim(),
      missedNote: (item.missedNote?.trim().isEmpty ?? true) ? null : item.missedNote!.trim(),
      noSwap: item.noSwap,
      steps: item.steps,
      gapSeconds: item.gapSeconds,
      sites: item.sites,
    );
    if (item.id == null) {
      if (r.items.length >= 20) return _no('too_many');
      r.items.add(clean);
    } else {
      final at = r.items.indexWhere((x) => x.id == item.id);
      if (at < 0) return _no('not_found');
      r.items[at] = clean;
    }
    return _ok(r);
  });

  _Rx? _holding(String itemId) => _rx.values.where((r) => r.items.any((i) => i.id == itemId)).firstOrNull;

  @override
  Future<PadResult> removeItem(String itemId) => _step('pad_remove_item', () {
    final held = _holding(itemId);
    if (held == null) return _no('not_found');
    final (r, no) = _draft(held.id);
    if (r == null) return no!;
    r.items.removeWhere((i) => i.id == itemId);
    return _ok(r);
  });

  @override
  Future<PadResult> checkItem(String itemId) => _step('pad_check_item', () {
    final held = _holding(itemId);
    if (held == null) return _no('not_found');
    final (r, no) = _draft(held.id);
    if (r == null) return no!;
    final at = r.items.indexWhere((i) => i.id == itemId);
    r.items[at] = _withId(r.items[at], checked: true, id: itemId);
    return _ok(r);
  });

  @override
  Future<PadResult> noSwap(String itemId, bool on) => _step('pad_no_swap', () {
    final held = _holding(itemId);
    if (held == null) return _no('not_found');
    final (r, no) = _draft(held.id);
    if (r == null) return no!;
    final at = r.items.indexWhere((i) => i.id == itemId);
    r.items[at] = _withId(r.items[at], checked: r.items[at].checked, id: itemId, noSwap: on);
    return _ok(r);
  });

  static List<String> _lines(List<String> raw) {
    final out = <String>[];
    for (final l in raw) {
      final t = l.trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }
    return out;
  }

  @override
  Future<PadResult> saveRest(
    String rxId, {
    required List<String> advice,
    required List<String> tests,
    int? reviewDays,
    required List<String> comeBackIf,
    String? note,
  }) => _step('pad_save_rest', () {
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    final n = note?.trim() ?? '';
    if (reviewDays != null && (reviewDays < 1 || reviewDays > 90)) return _no('field_invalid', 'review_days');
    if (n.length > 600) return _no('field_invalid', 'note');
    final a = _lines(advice), t = _lines(tests), c = _lines(comeBackIf);
    if (a.length > 12) return _no('field_invalid', 'advice');
    if (t.length > 12) return _no('field_invalid', 'tests');
    if (c.length > 8) return _no('field_invalid', 'come_back_if');
    r
      ..advice = a
      ..tests = t
      ..comeBackIf = c
      ..reviewDays = reviewDays
      ..note = n.isEmpty ? null : n;
    return _ok(r);
  });

  @override
  Future<PadResult> keepAllergy(String rxId, String medicine) => _step('pad_keep_allergy', () {
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    final m = medicine.trim();
    if (m.length < 2 || m.length > 80) return _no('field_invalid', 'medicine');
    if (!r.allergyKept.contains(m)) r.allergyKept.add(m);
    return _ok(r);
  });

  @override
  Future<PadResult> repeatLast(String rxId) => _step('pad_repeat_last', () {
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    final who = _visits[r.visitId]!.patientKey;
    final last =
        _rx.values.where((x) => x.signedAt != null && x.id != r.id && _visits[x.visitId]?.patientKey == who).toList()
          ..sort((a, b) => b.signedAt!.compareTo(a.signedAt!));
    if (last.isEmpty) return _no('nothing_to_repeat');
    for (final i in last.first.items) {
      if (r.items.length >= 20) break;
      r.items.add(_withId(i, checked: false));
    }
    return _ok(r);
  });

  @override
  Future<PadResult> sign(String rxId) => _step('pad_sign', () {
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    if (r.items.isEmpty && r.tests.isEmpty && r.advice.isEmpty) return _no('nothing_to_sign');
    if (r.items.any((i) => !i.checked)) return _no('lines_unchecked');
    r.signedAt = clock.now();
    return _ok(r);
  });

  @override
  Future<List<RxTemplate>> templates() async {
    if (offline) throw StateError('offline');
    final all = [..._templates]..sort((a, b) => b.used != a.used ? b.used.compareTo(a.used) : a.name.compareTo(b.name));
    return [
      for (final t in all)
        RxTemplate(id: t.id, name: t.name, used: t.used, medicines: t.items.length, tests: t.tests.length),
    ];
  }

  @override
  Future<String?> saveTemplate(String rxId, String name) async {
    if (offline) return 'failed';
    calls.add('save_template');
    final r = _rx[rxId];
    if (r == null) return 'not_found';
    final n = name.trim();
    if (n.length < 2 || n.length > 40) return 'field_invalid';
    if (_templates.length >= 30) return 'too_many';
    final items = [for (final i in r.items) _withId(i, checked: true)];
    // the same name keeps one template, its body replaced (the server's unique name)
    final same = _templates.where((t) => t.name == n).firstOrNull;
    if (same != null) {
      same
        ..items = items
        ..tests = [...r.tests]
        ..advice = [...r.advice]
        ..comeBackIf = [...r.comeBackIf]
        ..reviewDays = r.reviewDays;
      return null;
    }
    _templates.add(
      _Template(
        _id('t'),
        n,
        items,
        [...r.tests],
        0,
        advice: [...r.advice],
        comeBackIf: [...r.comeBackIf],
        reviewDays: r.reviewDays,
      ),
    );
    return null;
  }

  @override
  Future<PadResult> useTemplate(String rxId, String templateId) => _step('use_template', () {
    final (r, no) = _draft(rxId);
    if (r == null) return no!;
    final t = _templates.where((x) => x.id == templateId).firstOrNull;
    if (t == null) return _no('not_found');
    for (final i in t.items) {
      if (r.items.length >= 20) break;
      r.items.add(_withId(i, checked: false));
    }
    if (r.tests.isEmpty) r.tests = [...t.tests];
    if (r.advice.isEmpty) r.advice = [...t.advice];
    if (r.comeBackIf.isEmpty) r.comeBackIf = [...t.comeBackIf];
    r.reviewDays ??= t.reviewDays;
    t.used++;
    return _ok(r);
  });

  @override
  Future<List<RxHistoryRow>> history() async {
    if (offline) throw StateError('offline');
    final signed = _rx.values.where((r) => r.signedAt != null).toList()
      ..sort((a, b) => b.signedAt!.compareTo(a.signedAt!));
    return [
      for (final r in signed)
        RxHistoryRow(
          id: r.id,
          visitId: r.visitId,
          signedAt: r.signedAt!,
          name: _visits[r.visitId]!.name,
          age: _visits[r.visitId]!.age,
          opened: r.openedAt != null,
          medicines: r.items.length,
          tests: r.tests.length,
          advice: r.advice.length,
        ),
    ];
  }

  @override
  Future<DoctorWords> words() async {
    if (offline) throw StateError('offline');
    return _words;
  }
}

class _Rx {
  _Rx(this.id, this.visitId);
  final String id;
  final String visitId;
  final List<RxItem> items = [];
  List<String> advice = [];
  List<String> tests = [];
  int? reviewDays;
  List<String> comeBackIf = [];
  String? note;
  final List<String> allergyKept = [];
  DateTime? signedAt;
  DateTime? openedAt;
}

class _Template {
  _Template(
    this.id,
    this.name,
    this.items,
    this.tests,
    this.used, {
    this.advice = const [],
    this.comeBackIf = const [],
    this.reviewDays,
  });
  final String id;
  final String name;
  List<RxItem> items;
  List<String> tests;
  List<String> advice;
  List<String> comeBackIf;
  int? reviewDays;
  int used;
}

/// One token as the pad sees it: who, why in their words, what they shared for today, and their last visit with you.
class PadVisit {
  PadVisit({
    required this.token,
    required this.name,
    this.age,
    this.reason,
    this.status = 'in_room',
    required this.day,
    this.checkedIn = true,
    this.shared = true,
    this.allergies = const [],
    this.conditions = const [],
    this.lastDay,
    this.lastReason,
    this.lastMedicines = const [],
    this.lastCheckin,
    this.taking,
    this.questions = const [],
    String? patientKey,
  }) : patientKey = patientKey ?? name;

  final int token;
  final String name;
  final int? age;
  final String? reason;

  /// 'booked', 'checked_in', 'called', 'in_room', 'done' …
  String status;
  final DateTime day;
  final bool checkedIn;
  final bool shared;
  final List<String> allergies;
  final List<String> conditions;
  final DateTime? lastDay;
  final String? lastReason;
  final List<String> lastMedicines;
  final String? lastCheckin;
  final Taking? taking;

  /// Questions they saved for this doctor (READY), as typed.
  final List<String> questions;

  /// The same person across visits (the server matches the patient or the person they manage).
  final String patientKey;
}

/// The atlas's day for Dr Anjali Mehta: Priya in the room, Ananya called in, Rakesh booked, and Priya's visit five
/// weeks ago, signed (ORS). No condition is named; every line is one the doctor wrote.
abstract final class PadSample {
  static const doctor = RxDoctor(
    fullName: 'Anjali Mehta',
    speciality: 'General medicine',
    council: 'Gujarat Medical Council',
    registrationNumber: 'G-24518',
  );
  static const place = RxPlace(
    name: 'Mehta Clinic',
    address: '12 Vastrapur Lake Road',
    city: 'Ahmedabad',
    pincode: '380015',
  );

  static const priya = 'v-priya';
  static const ananya = 'v-ananya';
  static const rakesh = 'v-rakesh';

  /// Priya's visit five weeks ago, signed: Repeat last copies it.
  static const priyaBefore = 'v-priya-before';

  static const ors = RxItem(
    name: 'ORS',
    unit: 'sachet',
    morning: true,
    afternoon: true,
    night: true,
    days: 3,
    purpose: 'for loose motions',
  );

  static DateTime get _today => istDay(clock.now());

  static Map<String, PadVisit> visits() => {
    priya: PadVisit(
      token: 14,
      name: 'Priya Sharma',
      age: 22,
      reason: 'Still tired most afternoons, and dizzy when I stand up fast.',
      day: _today,
      allergies: const ['Penicillin'],
      lastDay: _today.subtract(const Duration(days: 35)),
      lastReason: 'Loose motions for two days.',
      lastMedicines: const ['ORS'],
      lastCheckin: 'better',
      taking: const Taking(due: 9, taken: 9),
      questions: const ['Can I keep going to the gym?'],
    ),
    ananya: PadVisit(
      token: 15,
      name: 'Ananya Iyer',
      age: 34,
      reason: 'A cough for a week, worse at night.',
      status: 'called',
      day: _today,
      allergies: const ['Sulfa'],
    ),
    rakesh: PadVisit(
      token: 17,
      name: 'Rakesh Gupta',
      age: 45,
      status: 'booked',
      day: _today,
      checkedIn: false,
      shared: false,
    ),
    priyaBefore: PadVisit(
      token: 6,
      name: 'Priya Sharma',
      age: 22,
      reason: 'Loose motions for two days.',
      status: 'done',
      day: _today.subtract(const Duration(days: 35)),
    ),
  };

  /// What Dr Mehta writes often (`my_words`): her own earlier lines, never a list of ours.
  static const words = DoctorWords(
    medicines: ['Paracetamol 500 mg', 'ORS', 'Cetirizine 10 mg', 'Pantoprazole 40 mg'],
    tests: ['Complete blood count', 'Serum ferritin', 'Thyroid profile (TSH)'],
    advice: ['Drink plenty of water', 'Eat breakfast every day', 'Rest for two days'],
    comeBackIf: ['You faint', 'Fever for more than three days', 'Blood in the stool'],
  );

  /// The pad as the atlas opens it: Priya's earlier ORS signed, one template; [empty] has neither, nor any words.
  static MemoryPadService pad({bool offline = false, bool empty = false}) {
    final s = MemoryPadService(offline: offline, words: empty ? const DoctorWords() : words);
    if (!empty) {
      s
        ..signed(priyaBefore, const [ors], at: _today.subtract(const Duration(days: 35)).add(const Duration(hours: 5)))
        ..template('Loose motions, adult', const [ors], used: 6);
    }
    return s;
  }
}
