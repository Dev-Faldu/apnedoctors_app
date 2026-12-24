import 'package:apnedoctors/features/pad/rx.dart';

/// Meera Shah, 34, token 3, allergic to penicillin (her card, shared for today).
const meera = RxPatient(
  name: 'Meera Shah',
  age: 34,
  token: 3,
  reason: 'Fever since two days, body ache',
  allergies: ['Penicillin'],
  conditions: ['Asthma'],
);

const ashaDoctor = RxDoctor(
  fullName: 'Asha Rao',
  speciality: 'General medicine',
  council: 'Gujarat Medical Council',
  registrationNumber: 'G-12345',
);

const raoPlace = RxPlace(
  name: 'Rao Clinic',
  address: '12 Station Road, Navrangpura',
  city: 'Ahmedabad',
  pincode: '380009',
);

/// Paracetamol when needed, as a doctor would write it.
const paracetamol = RxItem(
  id: 'item-1',
  name: 'Paracetamol 650 mg',
  schedule: 'needed',
  whenNeeded: 'temperature above 100°F',
  maxPerDay: 3,
  gapHours: 6,
  food: 'after',
  days: 3,
  purpose: 'for fever',
);

/// A fixed one, at night.
const cetirizine = RxItem(
  id: 'item-2',
  name: 'Cetirizine 10 mg',
  night: true,
  food: 'any',
  days: 5,
  purpose: 'for the runny nose',
);

Prescription rxOf({
  String id = 'rx-1',
  String visitId = 'visit-1',
  List<RxItem> items = const [],
  List<String> tests = const [],
  List<String> advice = const [],
  int? reviewDays,
  List<String> comeBackIf = const [],
  String? note,
  List<String> kept = const [],
  DateTime? signedAt,
  DateTime? openedAt,
  RxPatient patient = meera,
}) => Prescription(
  id: id,
  visitId: visitId,
  items: items,
  tests: tests,
  advice: advice,
  reviewDays: reviewDays,
  comeBackIf: comeBackIf,
  note: note,
  allergyKept: kept,
  signedAt: signedAt,
  openedAt: openedAt,
  patient: patient,
  doctor: ashaDoctor,
  place: raoPlace,
);

/// A signed plan: two medicines, a test, advice, a week's review, signs to watch for, a note.
Prescription signedPlan({String visitId = 'visit-1', DateTime? at}) => rxOf(
  visitId: visitId,
  items: const [paracetamol, cetirizine],
  tests: const ['CBC'],
  advice: const ['Drink plenty of water', 'Rest for two days'],
  reviewDays: 7,
  comeBackIf: const ['Fever above 103°F', 'Trouble breathing'],
  note: 'Viral, most likely. Come back if it isn’t better in three days.',
  signedAt: at ?? DateTime.utc(2026, 12, 1, 6, 11),
);

/// The doctor's pad on a pretend server: every rule the migration enforces that the screens depend on.
class FakePadService implements PadService {
  FakePadService({
    Map<String, Prescription>? rx,
    this.brief_,
    this.templates_ = const [],
    this.history_ = const [],
    this.words_ = const DoctorWords(),
    this.lastLines = const [],
    this.unreachable = false,
  }) : rx = {...?rx};

  final Map<String, Prescription> rx;
  final Brief? brief_;
  List<RxTemplate> templates_;
  final List<RxHistoryRow> history_;
  final DoctorWords words_;

  /// The doctor's last signed lines for this person (Repeat last).
  final List<RxItem> lastLines;

  /// The lines inside each template, by id.
  final Map<String, List<RxItem>> templateLines = {};
  bool unreachable;
  String? refuseOpen;
  final calls = <String>[];
  var _n = 10;

  Prescription _byId(String id) => rx.values.firstWhere((r) => r.id == id);

  PadResult _ok(Prescription p) {
    rx[p.visitId] = p;
    return (rx: p, word: null, what: null);
  }

  PadResult _no(String word, [String? what]) => (rx: null, word: word, what: what);

  Prescription _copy(
    Prescription p, {
    List<RxItem>? items,
    List<String>? tests,
    List<String>? advice,
    int? reviewDays,
    bool clearReview = false,
    List<String>? comeBackIf,
    String? note,
    List<String>? kept,
    DateTime? signedAt,
  }) => Prescription(
    id: p.id,
    visitId: p.visitId,
    items: items ?? p.items,
    tests: tests ?? p.tests,
    advice: advice ?? p.advice,
    reviewDays: clearReview ? null : (reviewDays ?? p.reviewDays),
    comeBackIf: comeBackIf ?? p.comeBackIf,
    note: note ?? p.note,
    allergyKept: kept ?? p.allergyKept,
    signedAt: signedAt ?? p.signedAt,
    openedAt: p.openedAt,
    patient: p.patient,
    doctor: p.doctor,
    place: p.place,
  );

  RxItem _withId(RxItem i, String id, {required bool checked, bool? noSwap}) => RxItem(
    id: id,
    name: i.name.trim(),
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
  );

  @override
  Future<PadResult> noSwap(String itemId, bool on) async {
    calls.add('noSwap');
    final p = rx.values.firstWhere((r) => r.items.any((i) => i.id == itemId));
    return _ok(
      _copy(
        p,
        items: [for (final i in p.items) i.id == itemId ? _withId(i, i.id!, checked: i.checked, noSwap: on) : i],
      ),
    );
  }

  @override
  Future<Brief?> brief(String visitId) async {
    calls.add('brief');
    if (unreachable) throw StateError('unreachable');
    return brief_;
  }

  @override
  Future<PadResult> open(String visitId) async {
    calls.add('open');
    if (unreachable) return _no('failed');
    if (refuseOpen != null) return _no(refuseOpen!);
    return _ok(rx[visitId] ?? rxOf(id: 'rx-$visitId', visitId: visitId));
  }

  @override
  Future<PadResult> saveItem(String rxId, RxItem item) async {
    calls.add('saveItem');
    final p = _byId(rxId);
    if (p.signed) return _no('already_signed');
    if (item.name.trim().length < 2) return _no('field_invalid', 'name');
    final items = [...p.items];
    final at = items.indexWhere((x) => x.id != null && x.id == item.id);
    if (at >= 0) {
      items[at] = _withId(item, item.id!, checked: true);
    } else {
      items.add(_withId(item, 'item-${_n++}', checked: true));
    }
    return _ok(_copy(p, items: items));
  }

  @override
  Future<PadResult> removeItem(String itemId) async {
    calls.add('removeItem');
    final p = rx.values.firstWhere((r) => r.items.any((i) => i.id == itemId));
    return _ok(
      _copy(
        p,
        items: [
          for (final i in p.items)
            if (i.id != itemId) i,
        ],
      ),
    );
  }

  @override
  Future<PadResult> checkItem(String itemId) async {
    calls.add('checkItem');
    final p = rx.values.firstWhere((r) => r.items.any((i) => i.id == itemId));
    return _ok(_copy(p, items: [for (final i in p.items) i.id == itemId ? _withId(i, i.id!, checked: true) : i]));
  }

  @override
  Future<PadResult> saveRest(
    String rxId, {
    required List<String> advice,
    required List<String> tests,
    int? reviewDays,
    required List<String> comeBackIf,
    String? note,
  }) async {
    calls.add('saveRest');
    if (unreachable) return _no('failed');
    final p = _byId(rxId);
    if (p.signed) return _no('already_signed');
    return _ok(
      _copy(
        p,
        advice: advice,
        tests: tests,
        reviewDays: reviewDays,
        clearReview: reviewDays == null,
        comeBackIf: comeBackIf,
        note: note,
      ),
    );
  }

  @override
  Future<PadResult> keepAllergy(String rxId, String medicine) async {
    calls.add('keepAllergy');
    final p = _byId(rxId);
    return _ok(_copy(p, kept: [...p.allergyKept, medicine]));
  }

  @override
  Future<PadResult> repeatLast(String rxId) async {
    calls.add('repeatLast');
    final p = _byId(rxId);
    if (lastLines.isEmpty) return _no('nothing_to_repeat');
    return _ok(_copy(p, items: [...p.items, for (final i in lastLines) _withId(i, 'item-${_n++}', checked: false)]));
  }

  @override
  Future<PadResult> sign(String rxId) async {
    calls.add('sign');
    final p = _byId(rxId);
    if (p.signed) return _no('already_signed');
    if (!p.hasSomething) return _no('nothing_to_sign');
    if (!p.allChecked) return _no('lines_unchecked');
    return _ok(_copy(p, signedAt: DateTime.utc(2026, 12, 1, 6, 11)));
  }

  @override
  Future<List<RxTemplate>> templates() async {
    calls.add('templates');
    if (unreachable) throw StateError('unreachable');
    return templates_;
  }

  @override
  Future<String?> saveTemplate(String rxId, String name) async {
    calls.add('saveTemplate');
    final p = _byId(rxId);
    final id = 'tpl-${_n++}';
    templateLines[id] = p.items;
    templates_ = [
      ...templates_,
      RxTemplate(id: id, name: name.trim(), medicines: p.items.length, tests: p.tests.length),
    ];
    return null;
  }

  @override
  Future<PadResult> useTemplate(String rxId, String templateId) async {
    calls.add('useTemplate');
    final p = _byId(rxId);
    final lines = templateLines[templateId] ?? const [];
    return _ok(_copy(p, items: [...p.items, for (final i in lines) _withId(i, 'item-${_n++}', checked: false)]));
  }

  @override
  Future<List<RxHistoryRow>> history() async {
    calls.add('history');
    if (unreachable) throw StateError('unreachable');
    return history_;
  }

  @override
  Future<DoctorWords> words() async => words_;
}

/// The patient's side of the plan on a pretend server.
class FakePlanService implements PlanService {
  FakePlanService({
    Map<String, Prescription>? byVisit,
    this.running = const [],
    this.checkins_ = const [],
    this.cardHasSomething = true,
    this.unreachable = false,
  }) : byVisit = {...?byVisit};

  /// The prescription for each visit as the patient would read it.
  final Map<String, Prescription> byVisit;
  final List<RunningPlan> running;
  List<Checkin> checkins_;

  /// Whether my card has allergies or conditions to share (SH-01) or nothing (nothing_to_share).
  final bool cardHasSomething;
  bool unreachable;
  final shares = <(String, bool)>[];
  final answers = <(String, String)>[];
  final heards = <(String, String)>[];
  final opened = <String>[];

  @override
  Future<bool> share(String visitId, {required bool share}) async {
    if (unreachable) throw StateError('unreachable');
    shares.add((visitId, share));
    return share && cardHasSomething;
  }

  @override
  Future<Prescription?> plan(String visitId) async {
    if (unreachable) throw StateError('unreachable');
    final p = byVisit[visitId];
    if (p != null && p.signed) opened.add(visitId);
    return p;
  }

  @override
  Future<List<RunningPlan>> plans() async {
    if (unreachable) throw StateError('unreachable');
    return running;
  }

  @override
  Future<List<Checkin>> checkins() async {
    if (unreachable) throw StateError('unreachable');
    return checkins_;
  }

  @override
  Future<String?> answer(String visitId, String answer) async {
    if (unreachable) return 'failed';
    if (answers.any((a) => a.$1 == visitId)) return 'already_answered';
    answers.add((visitId, answer));
    checkins_ = [
      for (final c in checkins_)
        if (c.visitId != visitId) c,
    ];
    return null;
  }

  @override
  Future<String?> heard(String visitId, String heard) async {
    if (heards.any((a) => a.$1 == visitId)) return 'already_answered';
    heards.add((visitId, heard));
    return null;
  }
}
