import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart' show ist;
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;

/// Lab orders (deep 06: M6, M7, DOOR, JOURNEY, REPORT, R16, R17; deep 14: L1–L6, COLROUTE, QFLAG, CHAIN), as
/// `20261224170000_lab_orders` keeps them. A patient sends the tests their doctor wrote to the one lab they choose; a
/// test matches only the lab's own words; the same code at the door; tubes with their barcodes, checked on arrival;
/// results from the lab's machines or typed as printed, never judged; the director's delta line and Westgard's rules
/// hold for a person; a critical value goes up the chain every 15 minutes nobody sees it; the pathologist signs; the
/// patient sees what the release rule lets through.

enum LabStatus {
  sent,
  accepted,
  collected,
  recollect,
  received,
  testing,
  signed,
  declined,
  cancelled;

  static LabStatus from(Object? s) => switch (s) {
    'accepted' => accepted,
    'collected' => collected,
    'recollect' => recollect,
    'received' => received,
    'testing' => testing,
    'signed' => signed,
    'declined' => declined,
    'cancelled' => cancelled,
    _ => sent,
  };

  String get wire => switch (this) {
    sent => 'sent',
    accepted => 'accepted',
    collected => 'collected',
    recollect => 'recollect',
    received => 'received',
    testing => 'testing',
    signed => 'signed',
    declined => 'declined',
    cancelled => 'cancelled',
  };

  /// Still moving (one live order per prescription).
  bool get live => this != signed && this != declined && this != cancelled;

  /// The sample can still be taken (cancel, a new code).
  bool get beforeSample => this == sent || this == accepted || this == recollect;
}

/// The day's windows, as the server keeps them.
const labSlots = ['07-09', '09-11', '11-13', '13-15', '15-17', '17-19'];

/// "7–9 am", "11 am–1 pm", "1–3 pm".
String slotLabel(String slot) {
  final parts = slot.split('-');
  if (parts.length != 2) return slot;
  final a = int.tryParse(parts[0]) ?? 0;
  final b = int.tryParse(parts[1]) ?? 0;
  String h(int x) => '${x == 0 || x == 12 ? 12 : x % 12}';
  String m(int x) => x < 12 ? 'am' : 'pm';
  return m(a) == m(b) ? '${h(a)}–${h(b)} ${m(b)}' : '${h(a)} ${m(a)}–${h(b)} ${m(b)}';
}

/// When [slot] starts and ends on [day], India's wall clock (UTC-flagged).
({DateTime from, DateTime to}) slotTimes(DateTime day, String slot) {
  final parts = slot.split('-');
  final a = int.tryParse(parts.first) ?? 7;
  final b = int.tryParse(parts.last) ?? a + 2;
  return (from: DateTime.utc(day.year, day.month, day.day, a), to: DateTime.utc(day.year, day.month, day.day, b));
}

/// Whether [slot] on [day] has already ended in India (the server refuses it as `slot_past`).
bool slotPast(DateTime day, String slot, [DateTime? now]) {
  final n = ist(now ?? clock.now());
  return !slotTimes(day, slot).to.isAfter(DateTime.utc(n.year, n.month, n.day, n.hour, n.minute));
}

/// M6-02: the time to stop eating, worked out from the window's start and the lab's own fasting hours.
DateTime? fastFrom(DateTime day, String slot, int hours) =>
    hours <= 0 ? null : slotTimes(day, slot).from.subtract(Duration(hours: hours));

/// Whether the lab's own mark says a value is in its range: no mark, or N (we never judge a value).
bool labInRange(String? flag) {
  final f = (flag ?? '').trim().toUpperCase();
  return f.isEmpty || f == 'N';
}

/// A test's words as the lab compares them: case, spaces, dots and dashes don't count.
String testKey(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s.\-]'), '');

// --------------------------------------------------------------------------------------------------------- the models

class LabTest {
  const LabTest({
    required this.id,
    required this.name,
    this.also = const [],
    required this.pricePaise,
    required this.tube,
    this.fastingHours = 0,
    this.home = true,
    this.reportHours = 24,
    this.code,
    this.deltaPct,
    this.criticalLow,
    this.criticalHigh,
    this.criticalUnit,
    this.active = true,
    this.qcHeld = false,
  });

  factory LabTest.from(Map<String, dynamic> r) => LabTest(
    id: '${r['id']}',
    name: '${r['name']}',
    also: [for (final a in (r['also'] as List? ?? const [])) '$a'],
    pricePaise: _int(r['price_paise']) ?? 0,
    tube: '${r['tube'] ?? ''}',
    fastingHours: _int(r['fasting_hours']) ?? 0,
    home: r['home'] != false,
    reportHours: _int(r['report_hours']) ?? 24,
    code: _s(r['code']),
    deltaPct: _int(r['delta_pct']),
    criticalLow: _num(r['critical_low']),
    criticalHigh: _num(r['critical_high']),
    criticalUnit: _s(r['critical_unit']),
    active: r['active'] != false,
    qcHeld: r['qc_held'] == true,
  );

  final String id;
  final String name;
  final List<String> also;
  final int pricePaise;
  final String tube;
  final int fastingHours;
  final bool home;
  final int reportHours;
  final String? code;
  final int? deltaPct;
  final num? criticalLow;
  final num? criticalHigh;
  final String? criticalUnit;
  final bool active;
  final bool qcHeld;

  bool names(String written) =>
      testKey(name) == testKey(written) && testKey(written).isNotEmpty ||
      also.any((a) => testKey(a) == testKey(written) && testKey(written).isNotEmpty);

  Map<String, Object?> toJson() => {
    'name': name,
    'also': also,
    'price_paise': pricePaise,
    'tube': tube,
    'fasting_hours': fastingHours,
    'home': home,
    'report_hours': reportHours,
    'code': code,
    'delta_pct': deltaPct,
    'critical_low': criticalLow,
    'critical_high': criticalHigh,
    'critical_unit': criticalUnit,
    'active': active,
  };

  LabTest copy({
    String? name,
    List<String>? also,
    int? pricePaise,
    String? tube,
    int? fastingHours,
    bool? home,
    int? reportHours,
    String? code,
    int? deltaPct,
    num? criticalLow,
    num? criticalHigh,
    String? criticalUnit,
    bool? active,
    bool? qcHeld,
    bool clearCritical = false,
  }) => LabTest(
    id: id,
    name: name ?? this.name,
    also: also ?? this.also,
    pricePaise: pricePaise ?? this.pricePaise,
    tube: tube ?? this.tube,
    fastingHours: fastingHours ?? this.fastingHours,
    home: home ?? this.home,
    reportHours: reportHours ?? this.reportHours,
    code: code ?? this.code,
    deltaPct: deltaPct ?? this.deltaPct,
    criticalLow: clearCritical ? null : criticalLow ?? this.criticalLow,
    criticalHigh: clearCritical ? null : criticalHigh ?? this.criticalHigh,
    criticalUnit: clearCritical ? null : criticalUnit ?? this.criticalUnit,
    active: active ?? this.active,
    qcHeld: qcHeld ?? this.qcHeld,
  );
}

class LabLine {
  const LabLine({
    required this.id,
    this.written,
    this.testId,
    this.name,
    this.pricePaise,
    this.tube,
    this.fastingHours,
    this.canDo,
  });

  factory LabLine.from(Map<String, dynamic> r) => LabLine(
    id: '${r['id']}',
    written: _s(r['written']),
    testId: _s(r['test_id']),
    name: _s(r['name']),
    pricePaise: _int(r['price_paise']),
    tube: _s(r['tube']),
    fastingHours: _int(r['fasting_hours']),
    canDo: r['can_do'] as bool?,
  );

  final String id;

  /// The doctor's own words (null when booked without a doctor).
  final String? written;
  final String? testId;

  /// The lab's name for it, once matched.
  final String? name;
  final int? pricePaise;
  final String? tube;
  final int? fastingHours;

  /// Null until the lab checks (or a match by the lab's own words).
  final bool? canDo;

  /// The words to show: the lab's, else the doctor's.
  String get title => name ?? written ?? '';
}

class LabSample {
  const LabSample({
    required this.id,
    required this.barcode,
    required this.tube,
    required this.collectedAt,
    this.receivedAt,
    this.replacedAt,
    this.volumeOk,
    this.rightTube,
    this.haemolysed,
    this.rejected,
    this.rejectedWords,
  });

  factory LabSample.from(Map<String, dynamic> r) => LabSample(
    id: '${r['id']}',
    barcode: '${r['barcode']}',
    tube: '${r['tube']}',
    collectedAt: _at(r['collected_at']) ?? clock.now(),
    receivedAt: _at(r['received_at']),
    replacedAt: _at(r['replaced_at']),
    volumeOk: r['volume_ok'] as bool?,
    rightTube: r['right_tube'] as bool?,
    haemolysed: r['haemolysed'] as bool?,
    rejected: _s(r['rejected']),
    rejectedWords: _s(r['rejected_words']),
  );

  final String id;
  final String barcode;
  final String tube;
  final DateTime collectedAt;
  final DateTime? receivedAt;
  final DateTime? replacedAt;
  final bool? volumeOk;
  final bool? rightTube;
  final bool? haemolysed;
  final String? rejected;
  final String? rejectedWords;

  /// Waiting at the lab's desk (not yet checked, not one already re-collected).
  bool get waiting => receivedAt == null && replacedAt == null;
}

class LabResult {
  const LabResult({
    required this.id,
    required this.lineId,
    required this.name,
    required this.value,
    this.unit,
    this.range,
    this.flag,
    this.source = 'typed',
    required this.at,
    this.held = false,
    this.heldPct,
    this.heldFrom,
    this.releasedAt,
    this.critical = false,
  });

  factory LabResult.from(Map<String, dynamic> r) => LabResult(
    id: '${r['id']}',
    lineId: '${r['line_id']}',
    name: '${r['name']}',
    value: '${r['value']}',
    unit: _s(r['unit']),
    range: _s(r['range']),
    flag: _s(r['flag']),
    source: '${r['source'] ?? 'typed'}',
    at: _at(r['at']) ?? clock.now(),
    held: r['held'] == true,
    heldPct: _int(r['held_pct']),
    heldFrom: _s(r['held_from']),
    releasedAt: _at(r['released_at']),
    critical: r['critical'] == true,
  );

  final String id;
  final String lineId;
  final String name;
  final String value;
  final String? unit;
  final String? range;
  final String? flag;
  final String source;
  final DateTime at;
  final bool held;
  final int? heldPct;
  final String? heldFrom;
  final DateTime? releasedAt;
  final bool critical;

  bool get inRange => labInRange(flag);
  bool get fromMachine => source == 'machine';
}

/// M6: one lab a patient can send to, with what it does of the doctor's tests in its own words.
class LabChoice {
  const LabChoice({
    required this.id,
    required this.name,
    this.city,
    this.nabl,
    this.home = false,
    this.tests = const [],
  });

  factory LabChoice.from(Map<String, dynamic> r) => LabChoice(
    id: '${r['id']}',
    name: '${r['name']}',
    city: _s(r['city']),
    nabl: _s(r['nabl']),
    home: r['home'] == true,
    tests: [
      for (final t in (r['tests'] as List? ?? const []))
        if (t is Map)
          (
            written: '${t['written']}',
            name: _s(t['name']),
            pricePaise: _int(t['price_paise']),
            home: t['home'] as bool?,
            fastingHours: _int(t['fasting_hours']) ?? 0,
            reportHours: _int(t['report_hours']),
          ),
    ],
  );

  final String id;
  final String name;
  final String? city;
  final String? nabl;
  final bool home;
  final List<({String written, String? name, int? pricePaise, bool? home, int fastingHours, int? reportHours})> tests;

  int get does => tests.where((t) => t.name != null).length;
  int get totalPaise => tests.fold(0, (s, t) => s + (t.pricePaise ?? 0));

  /// Every test it does in its own words can be collected at home.
  bool get homeForAll => home && tests.where((t) => t.name != null).every((t) => t.home != false);
  int get fastingHours => tests.where((t) => t.name != null).fold(0, (m, t) => t.fastingHours > m ? t.fastingHours : m);
}

/// The patient's own lab order (`my_lab_orders`).
class LabOrderMine {
  const LabOrderMine({
    required this.id,
    this.prescriptionId,
    required this.status,
    required this.how,
    required this.day,
    required this.slot,
    this.address,
    this.pincode,
    required this.forName,
    this.declinedReason,
    this.declinedWords,
    this.code,
    this.codeLocked = false,
    this.collector,
    this.onWayAt,
    required this.sentAt,
    this.acceptedAt,
    this.collectedAt,
    this.receivedAt,
    this.testingAt,
    this.signedAt,
    this.signer,
    required this.lab,
    this.doctor,
    this.note,
    this.notedAt,
    this.lines = const [],
    this.totalPaise = 0,
    this.rejected = const [],
    this.results = const [],
    this.waiting = 0,
    this.releaseAt,
  });

  factory LabOrderMine.from(Map<String, dynamic> r) {
    final lab = (r['lab'] as Map?)?.cast<String, dynamic>() ?? const {};
    return LabOrderMine(
      id: '${r['id']}',
      prescriptionId: _s(r['prescription_id']),
      status: LabStatus.from(r['status']),
      how: '${r['how'] ?? 'lab'}',
      day: _day(r['day']) ?? DateTime.utc(2026),
      slot: '${r['slot'] ?? '07-09'}',
      address: _s(r['address']),
      pincode: _s(r['pincode']),
      forName: '${r['for'] ?? ''}',
      declinedReason: _s(r['declined_reason']),
      declinedWords: _s(r['declined_words']),
      code: _s(r['code']),
      codeLocked: r['code_locked'] == true,
      collector: _s(r['collector']),
      onWayAt: _at(r['on_way_at']),
      sentAt: _at(r['sent_at']) ?? clock.now(),
      acceptedAt: _at(r['accepted_at']),
      collectedAt: _at(r['collected_at']),
      receivedAt: _at(r['received_at']),
      testingAt: _at(r['testing_at']),
      signedAt: _at(r['signed_at']),
      signer: _s(r['signer']),
      lab: (id: '${lab['id'] ?? ''}', name: '${lab['name'] ?? ''}', city: _s(lab['city']), nabl: _s(lab['nabl'])),
      doctor: _s(r['doctor']),
      note: _s(r['note']),
      notedAt: _at(r['noted_at']),
      lines: [for (final l in (r['lines'] as List? ?? const [])) LabLine.from((l as Map).cast())],
      totalPaise: _int(r['total_paise']) ?? 0,
      rejected: [
        for (final x in (r['rejected'] as List? ?? const []))
          if (x is Map) (tube: '${x['tube']}', why: '${x['why']}', words: _s(x['words'])),
      ],
      results: [for (final x in (r['results'] as List? ?? const [])) LabResult.from((x as Map).cast())],
      waiting: _int(r['waiting']) ?? 0,
      releaseAt: _at(r['release_at']),
    );
  }

  final String id;
  final String? prescriptionId;
  final LabStatus status;
  final String how;
  final DateTime day;
  final String slot;
  final String? address;
  final String? pincode;
  final String forName;
  final String? declinedReason;
  final String? declinedWords;
  final String? code;
  final bool codeLocked;
  final String? collector;
  final DateTime? onWayAt;
  final DateTime sentAt;
  final DateTime? acceptedAt;
  final DateTime? collectedAt;
  final DateTime? receivedAt;
  final DateTime? testingAt;
  final DateTime? signedAt;
  final String? signer;
  final ({String id, String name, String? city, String? nabl}) lab;
  final String? doctor;
  final String? note;
  final DateTime? notedAt;
  final List<LabLine> lines;
  final int totalPaise;
  final List<({String tube, String why, String? words})> rejected;
  final List<LabResult> results;
  final int waiting;
  final DateTime? releaseAt;

  bool get atHome => how == 'home';
  bool get self => prescriptionId == null;
  int get fastingHours =>
      lines.where((l) => l.canDo == true).fold(0, (m, l) => (l.fastingHours ?? 0) > m ? l.fastingHours! : m);

  /// JOURNEY: Collected → At the lab → Testing → Signed off, each with its time once it has happened.
  List<({String step, DateTime? at})> get journey => [
    (step: 'Collected', at: collectedAt),
    (step: 'At the lab', at: receivedAt),
    (step: 'Testing', at: testingAt),
    (step: 'Signed off', at: signedAt),
  ];
}

/// L1, L2, COLROUTE: one visit as the lab's list shows it. A collector's carries the code and the tubes, never a test.
class LabVisit {
  const LabVisit({
    required this.id,
    required this.status,
    required this.how,
    required this.day,
    required this.slot,
    required this.forName,
    this.address,
    this.pincode,
    this.code,
    this.onWayAt,
    this.collectorId,
    this.collector,
    this.tests = 0,
    this.toMatch = 0,
    this.self = false,
    this.held = 0,
    this.critical = false,
    this.totalPaise = 0,
    this.tubes = const [],
    this.fastingHours,
    this.sentAt,
    this.collectedAt,
    this.receivedAt,
    this.signedAt,
  });

  factory LabVisit.from(Map<String, dynamic> r) => LabVisit(
    id: '${r['id']}',
    status: LabStatus.from(r['status']),
    how: '${r['how'] ?? 'lab'}',
    day: _day(r['day']) ?? DateTime.utc(2026),
    slot: '${r['slot'] ?? '07-09'}',
    forName: '${r['for'] ?? ''}',
    address: _s(r['address']),
    pincode: _s(r['pincode']),
    code: _s(r['code']),
    onWayAt: _at(r['on_way_at']),
    collectorId: _s(r['collector_id']),
    collector: _s(r['collector']),
    tests: _int(r['tests']) ?? 0,
    toMatch: _int(r['to_match']) ?? 0,
    self: r['self'] == true,
    held: _int(r['held']) ?? 0,
    critical: r['critical'] == true,
    totalPaise: _int(r['total_paise']) ?? 0,
    tubes: [for (final t in (r['tubes'] as List? ?? const [])) '$t'],
    fastingHours: _int(r['fasting_hours']),
    sentAt: _at(r['sent_at']),
    collectedAt: _at(r['collected_at']),
    receivedAt: _at(r['received_at']),
    signedAt: _at(r['signed_at']),
  );

  final String id;
  final LabStatus status;
  final String how;
  final DateTime day;
  final String slot;
  final String forName;
  final String? address;
  final String? pincode;
  final String? code;
  final DateTime? onWayAt;
  final String? collectorId;
  final String? collector;
  final int tests;
  final int toMatch;
  final bool self;
  final int held;
  final bool critical;
  final int totalPaise;
  final List<String> tubes;
  final int? fastingHours;
  final DateTime? sentAt;
  final DateTime? collectedAt;
  final DateTime? receivedAt;
  final DateTime? signedAt;

  bool get atHome => how == 'home';

  /// L2: a home visit whose window has ended and nothing was taken (late ones first).
  bool late([DateTime? now]) =>
      atHome && (status == LabStatus.accepted || status == LabStatus.recollect) && slotPast(day, slot, now);
}

class LabOrgOrders {
  const LabOrgOrders({required this.role, required this.today, this.orders = const [], this.team = const []});

  factory LabOrgOrders.from(Map<String, dynamic> r) => LabOrgOrders(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    today: _day(r['today']) ?? DateTime.utc(2026),
    orders: [for (final o in (r['orders'] as List? ?? const [])) LabVisit.from((o as Map).cast())],
    team: [
      for (final m in (r['team'] as List? ?? const []))
        if (m is Map) (id: '${m['id']}', name: '${m['name']}', role: TeamRole.from(m['role']) ?? TeamRole.collector),
    ],
  );

  final TeamRole role;
  final DateTime today;
  final List<LabVisit> orders;
  final List<({String id, String name, TeamRole role})> team;

  List<LabVisit> get toCheck => orders.where((o) => o.status == LabStatus.sent).toList();
  List<LabVisit> get homeToday =>
      orders
          .where(
            (o) =>
                o.atHome &&
                o.day == today &&
                (o.status == LabStatus.accepted || o.status == LabStatus.recollect || o.status == LabStatus.collected),
          )
          .toList()
        ..sort((a, b) => a.slot.compareTo(b.slot));
  List<LabVisit> get atDesk => orders.where((o) => o.status == LabStatus.collected).toList();
  List<LabVisit> get inProcess =>
      orders.where((o) => o.status == LabStatus.received || o.status == LabStatus.testing).toList();
  List<LabVisit> get criticalOpen => orders.where((o) => o.critical).toList();
}

/// L3, L4, L6: one order for the lab.
class LabOrgOrder {
  const LabOrgOrder({
    required this.id,
    required this.role,
    required this.status,
    required this.how,
    required this.day,
    required this.slot,
    required this.forName,
    this.address,
    this.pincode,
    this.self = false,
    this.doctor,
    this.collectorId,
    this.onWayAt,
    this.collectedAt,
    this.receivedAt,
    this.signedAt,
    this.signer,
    this.note,
    this.declinedReason,
    this.code,
    this.lines = const [],
    this.totalPaise = 0,
    this.samples = const [],
    this.results = const [],
    this.qcHeld = const [],
    this.tubes = const [],
    this.fastingHours,
  });

  factory LabOrgOrder.from(Map<String, dynamic> r) => LabOrgOrder(
    id: '${r['id']}',
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    status: LabStatus.from(r['status']),
    how: '${r['how'] ?? 'lab'}',
    day: _day(r['day']) ?? DateTime.utc(2026),
    slot: '${r['slot'] ?? '07-09'}',
    forName: '${r['for'] ?? ''}',
    address: _s(r['address']),
    pincode: _s(r['pincode']),
    self: r['self'] == true,
    doctor: _s(r['doctor']),
    collectorId: _s(r['collector_id']),
    onWayAt: _at(r['on_way_at']),
    collectedAt: _at(r['collected_at']),
    receivedAt: _at(r['received_at']),
    signedAt: _at(r['signed_at']),
    signer: _s(r['signer']),
    note: _s(r['note']),
    declinedReason: _s(r['declined_reason']),
    code: _s(r['code']),
    lines: [for (final l in (r['lines'] as List? ?? const [])) LabLine.from((l as Map).cast())],
    totalPaise: _int(r['total_paise']) ?? 0,
    samples: [for (final s in (r['samples'] as List? ?? const [])) LabSample.from((s as Map).cast())],
    results: [for (final x in (r['results'] as List? ?? const [])) LabResult.from((x as Map).cast())],
    qcHeld: [for (final q in (r['qc_held'] as List? ?? const [])) '$q'],
    tubes: [for (final t in (r['tubes'] as List? ?? const [])) '$t'],
    fastingHours: _int(r['fasting_hours']),
  );

  final String id;
  final TeamRole role;
  final LabStatus status;
  final String how;
  final DateTime day;
  final String slot;
  final String forName;
  final String? address;
  final String? pincode;
  final bool self;
  final String? doctor;
  final String? collectorId;
  final DateTime? onWayAt;
  final DateTime? collectedAt;
  final DateTime? receivedAt;
  final DateTime? signedAt;
  final String? signer;
  final String? note;
  final String? declinedReason;
  final String? code;
  final List<LabLine> lines;
  final int totalPaise;
  final List<LabSample> samples;
  final List<LabResult> results;
  final List<String> qcHeld;
  final List<String> tubes;
  final int? fastingHours;

  bool get atHome => how == 'home';
  List<LabResult> resultsOf(String line) => results.where((r) => r.lineId == line).toList();

  /// L6: what still stands between the report and the pathologist's signature, in the server's words.
  String? get notReady {
    if (status != LabStatus.received && status != LabStatus.testing) return 'too_late';
    if (lines.any((l) => l.canDo == true && resultsOf(l.id).isEmpty)) return 'results_missing';
    if (results.any((r) => r.held)) return 'results_held';
    if (qcHeld.isNotEmpty) return 'qc_held';
    return null;
  }
}

/// QFLAG: one test's control runs.
class QcTest {
  const QcTest({required this.testId, required this.name, this.held = false, this.runs = const []});

  factory QcTest.from(Map<String, dynamic> r) => QcTest(
    testId: '${r['test_id']}',
    name: '${r['name']}',
    held: r['held'] == true,
    runs: [
      for (final q in (r['runs'] as List? ?? const []))
        if (q is Map)
          (
            id: '${q['id']}',
            level: _int(q['level']) ?? 1,
            value: _num(q['value']) ?? 0,
            mean: _num(q['mean']) ?? 0,
            sd: _num(q['sd']) ?? 1,
            rule: _s(q['rule']),
            at: _at(q['at']) ?? clock.now(),
          ),
    ],
  );

  final String testId;
  final String name;
  final bool held;
  final List<({String id, int level, num value, num mean, num sd, String? rule, DateTime at})> runs;
}

/// Westgard's rules a run broke, over its own level's earlier runs (newest first) and the other level's latest run
/// within the hour: the same as the server's (LB-08). 1-2s is a warning only.
String? westgard(num value, num mean, num sd, List<num> earlierZ, {num? otherZ}) {
  final z = (value - mean) / sd;
  final zs = [z, ...earlierZ];
  bool all(int n, bool Function(num v) t) => zs.length >= n && zs.take(n).every(t);
  if (z.abs() > 3) return '1-3s';
  if (all(2, (v) => v > 2) || all(2, (v) => v < -2)) return '2-2s';
  if (otherZ != null && ((z > 2 && otherZ < -2) || (z < -2 && otherZ > 2))) return 'R-4s';
  if (all(4, (v) => v > 1) || all(4, (v) => v < -1)) return '4-1s';
  if (all(10, (v) => v > 0) || all(10, (v) => v < 0)) return '10x';
  if (z.abs() > 2) return '1-2s';
  return null;
}

bool westgardRejects(String? rule) => rule != null && rule != '1-2s';

/// CHAIN: a critical value, as the lab and the doctor see it.
class LabCritical {
  const LabCritical({
    required this.id,
    required this.orderId,
    required this.step,
    required this.stepAt,
    this.ackedAt,
    this.ackedName,
    required this.createdAt,
    required this.forName,
    required this.lab,
    this.test,
    required this.result,
    this.phone,
    this.log = const [],
  });

  factory LabCritical.from(Map<String, dynamic> r) => LabCritical(
    id: '${r['id']}',
    orderId: '${r['order_id']}',
    step: '${r['step']}',
    stepAt: _at(r['step_at']) ?? clock.now(),
    ackedAt: _at(r['acked_at']),
    ackedName: _s(r['acked_name']),
    createdAt: _at(r['created_at']) ?? clock.now(),
    forName: '${r['for'] ?? ''}',
    lab: '${r['lab'] ?? ''}',
    test: _s(r['test']),
    result: LabResult.from(((r['result'] as Map?) ?? const {}).cast()),
    phone: _s(r['phone']),
    log: [
      for (final x in (r['log'] as List? ?? const []))
        if (x is Map) (kind: '${x['kind']}', step: '${x['step']}', who: _s(x['who']), at: _at(x['at']) ?? clock.now()),
    ],
  );

  final String id;
  final String orderId;

  /// doctor, pathologist, owner, patient.
  final String step;
  final DateTime stepAt;
  final DateTime? ackedAt;
  final String? ackedName;
  final DateTime createdAt;
  final String forName;
  final String lab;
  final String? test;
  final LabResult result;

  /// The patient's number, only at the last step, still open, to those who call.
  final String? phone;
  final List<({String kind, String step, String? who, DateTime at})> log;

  bool get open => ackedAt == null;

  /// When it goes to the next person if nobody sees it (none at the last step).
  DateTime? get nextAt => open && step != 'patient' ? stepAt.add(chainStep) : null;
}

/// CHAIN: 15 minutes at each step.
const chainStep = Duration(minutes: 15);

/// R17 for the doctor: a report of tests she ordered.
class LabReport {
  const LabReport({
    required this.id,
    required this.status,
    required this.forName,
    required this.lab,
    required this.sentAt,
    this.signedAt,
    this.signer,
    this.note,
    this.notedAt,
    this.lines = const [],
    this.results = const [],
  });

  factory LabReport.from(Map<String, dynamic> r) => LabReport(
    id: '${r['id']}',
    status: LabStatus.from(r['status']),
    forName: '${r['for'] ?? ''}',
    lab: '${r['lab'] ?? ''}',
    sentAt: _at(r['sent_at']) ?? clock.now(),
    signedAt: _at(r['signed_at']),
    signer: _s(r['signer']),
    note: _s(r['note']),
    notedAt: _at(r['noted_at']),
    lines: [for (final l in (r['lines'] as List? ?? const [])) LabLine.from((l as Map).cast())],
    results: [for (final x in (r['results'] as List? ?? const [])) LabResult.from((x as Map).cast())],
  );

  final String id;
  final LabStatus status;
  final String forName;
  final String lab;
  final DateTime sentAt;
  final DateTime? signedAt;
  final String? signer;
  final String? note;
  final DateTime? notedAt;
  final List<LabLine> lines;
  final List<LabResult> results;

  bool get waitsForNote => status == LabStatus.signed && note == null;
}

/// What the pad of a tube looks like when it's collected (DOOR, L3).
typedef LabTube = ({String barcode, String tube});

// -------------------------------------------------------------------------------------------------------- the service

abstract class LabService {
  // the patient (M6 … R17)
  Future<MAnswer<List<LabChoice>>> labs({String? prescription, String? query});
  Future<MAnswer<List<LabTest>>> testsOf(String lab);
  Future<MAnswer<String>> send({
    String? prescription,
    required String lab,
    required String how,
    required DateTime day,
    required String slot,
    String? address,
    String? pincode,
    List<String>? tests,
  });
  Future<MAnswer<List<LabOrderMine>>> mine();
  Future<MAnswer<bool>> cancel(String order);
  Future<MAnswer<String>> newCode(String order);

  // the lab (L1 … L6, COLROUTE, QFLAG, CHAIN)
  Future<MAnswer<({TeamRole role, List<LabTest> tests})>> catalogue(String org);
  Future<MAnswer<LabTest>> saveTest(String org, String? id, LabTest test);
  Future<MAnswer<LabOrgOrders>> orgOrders(String org);
  Future<MAnswer<LabOrgOrder>> order(String order);
  Future<MAnswer<bool>> accept(String order, Map<String, String?> lines, DateTime day, String slot);
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]);
  Future<MAnswer<bool>> assign(String order, String collector);
  Future<MAnswer<bool>> onWay(String order);
  Future<MAnswer<({bool collected, int triesLeft})>> collect(String order, List<LabTube> tubes, {String? code});
  Future<MAnswer<LabStatus>> receive(
    String sample, {
    required bool volumeOk,
    required bool rightTube,
    required bool haemolysed,
    String? rejected,
    String? words,
  });
  Future<MAnswer<LabResult>> saveResult(
    String line, {
    required String name,
    required String value,
    String? unit,
    String? range,
    String? flag,
  });
  Future<MAnswer<int>> pull(String order);
  Future<MAnswer<bool>> release(String result);
  Future<MAnswer<({String? rule, bool held})>> qcAdd(String test, int level, num value, num mean, num sd);
  Future<MAnswer<List<QcTest>>> qc(String org);
  Future<MAnswer<bool>> sign(String order);
  Future<MAnswer<List<LabCritical>>> criticals(String org);

  // the doctor (L5, R17) and anyone in the chain
  Future<MAnswer<List<LabCritical>>> myCriticals();
  Future<MAnswer<bool>> seen(String critical);
  Future<MAnswer<List<LabReport>>> myReports();
  Future<MAnswer<bool>> note(String order, String note);
}

class SupabaseLabService implements LabService {
  SupabaseLabService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      if (missing) return const MAnswer.no('off');
      return MAnswer.no(
        e.message == 'field_invalid' && (e.details ?? '') != '' ? 'field_invalid:${e.details}' : e.message,
      );
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) f) => [
    for (final x in (raw as List? ?? const [])) f((x as Map).cast()),
  ];

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<MAnswer<List<LabChoice>>> labs({String? prescription, String? query}) =>
      _call('order_labs', {'p_prescription': prescription, 'p_query': query}, (r) => _list(r, LabChoice.from));

  @override
  Future<MAnswer<List<LabTest>>> testsOf(String lab) =>
      _call('lab_tests_of', {'p_org': lab}, (r) => _list(r, LabTest.from));

  @override
  Future<MAnswer<String>> send({
    String? prescription,
    required String lab,
    required String how,
    required DateTime day,
    required String slot,
    String? address,
    String? pincode,
    List<String>? tests,
  }) => _call('lab_send', {
    'p_prescription': prescription,
    'p_org': lab,
    'p_how': how,
    'p_day': _date(day),
    'p_slot': slot,
    'p_address': address,
    'p_pincode': pincode,
    'p_tests': tests,
  }, (r) => r is Map ? '${r['id']}' : null);

  @override
  Future<MAnswer<List<LabOrderMine>>> mine() => _call('my_lab_orders', null, (r) => _list(r, LabOrderMine.from));

  @override
  Future<MAnswer<bool>> cancel(String order) => _call('lab_cancel', {'p_order': order}, (_) => true);

  @override
  Future<MAnswer<String>> newCode(String order) =>
      _call('lab_new_code', {'p_order': order}, (r) => r is Map ? '${r['code']}' : null);

  @override
  Future<MAnswer<({TeamRole role, List<LabTest> tests})>> catalogue(String org) =>
      _call('lab_catalogue', {'p_org': org}, (r) {
        if (r is! Map) return null;
        return (role: TeamRole.from(r['role']) ?? TeamRole.counter, tests: _list(r['tests'], LabTest.from));
      });

  @override
  Future<MAnswer<LabTest>> saveTest(String org, String? id, LabTest test) => _call('lab_test_save', {
    'p_org': org,
    'p_id': id,
    'p_test': test.toJson(),
  }, (r) => r is Map ? LabTest.from(r.cast()) : null);

  @override
  Future<MAnswer<LabOrgOrders>> orgOrders(String org) =>
      _call('org_lab_orders', {'p_org': org}, (r) => r is Map ? LabOrgOrders.from(r.cast()) : null);

  @override
  Future<MAnswer<LabOrgOrder>> order(String order) =>
      _call('org_lab_order', {'p_order': order}, (r) => r is Map ? LabOrgOrder.from(r.cast()) : null);

  @override
  Future<MAnswer<bool>> accept(String order, Map<String, String?> lines, DateTime day, String slot) =>
      _call('lab_accept', {
        'p_order': order,
        'p_lines': [
          for (final e in lines.entries) {'id': e.key, 'test_id': e.value},
        ],
        'p_day': _date(day),
        'p_slot': slot,
      }, (_) => true);

  @override
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]) =>
      _call('lab_decline', {'p_order': order, 'p_reason': reason, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<bool>> assign(String order, String collector) =>
      _call('lab_assign', {'p_order': order, 'p_collector': collector}, (_) => true);

  @override
  Future<MAnswer<bool>> onWay(String order) => _call('lab_on_way', {'p_order': order}, (_) => true);

  @override
  Future<MAnswer<({bool collected, int triesLeft})>> collect(String order, List<LabTube> tubes, {String? code}) =>
      _call('lab_collect', {
        'p_order': order,
        'p_tubes': [
          for (final t in tubes) {'barcode': t.barcode, 'tube': t.tube},
        ],
        'p_code': code,
      }, (r) => r is Map ? (collected: r['collected'] == true, triesLeft: _int(r['tries_left']) ?? 5) : null);

  @override
  Future<MAnswer<LabStatus>> receive(
    String sample, {
    required bool volumeOk,
    required bool rightTube,
    required bool haemolysed,
    String? rejected,
    String? words,
  }) => _call('lab_receive', {
    'p_sample': sample,
    'p_volume_ok': volumeOk,
    'p_right_tube': rightTube,
    'p_haemolysed': haemolysed,
    'p_rejected': rejected,
    'p_words': words,
  }, (r) => r is Map ? LabStatus.from(r['order_status']) : null);

  @override
  Future<MAnswer<LabResult>> saveResult(
    String line, {
    required String name,
    required String value,
    String? unit,
    String? range,
    String? flag,
  }) => _call('lab_result_save', {
    'p_line': line,
    'p_name': name,
    'p_value': value,
    'p_unit': unit,
    'p_range': range,
    'p_flag': flag,
  }, (r) => r is Map ? LabResult.from(r.cast()) : null);

  @override
  Future<MAnswer<int>> pull(String order) =>
      _call('lab_pull', {'p_order': order}, (r) => r is Map ? _int(r['pulled']) ?? 0 : null);

  @override
  Future<MAnswer<bool>> release(String result) => _call('lab_release', {'p_result': result}, (_) => true);

  @override
  Future<MAnswer<({String? rule, bool held})>> qcAdd(String test, int level, num value, num mean, num sd) => _call(
    'lab_qc_add',
    {'p_test': test, 'p_level': level, 'p_value': value, 'p_mean': mean, 'p_sd': sd},
    (r) => r is Map ? (rule: _s(r['rule']), held: r['held'] == true) : null,
  );

  @override
  Future<MAnswer<List<QcTest>>> qc(String org) => _call('org_lab_qc', {'p_org': org}, (r) => _list(r, QcTest.from));

  @override
  Future<MAnswer<bool>> sign(String order) => _call('lab_sign', {'p_order': order}, (_) => true);

  @override
  Future<MAnswer<List<LabCritical>>> criticals(String org) =>
      _call('org_criticals', {'p_org': org}, (r) => _list(r, LabCritical.from));

  @override
  Future<MAnswer<List<LabCritical>>> myCriticals() => _call('my_criticals', null, (r) => _list(r, LabCritical.from));

  @override
  Future<MAnswer<bool>> seen(String critical) => _call('critical_seen', {'p_critical': critical}, (_) => true);

  @override
  Future<MAnswer<List<LabReport>>> myReports() => _call('my_lab_reports', null, (r) => _list(r, LabReport.from));

  @override
  Future<MAnswer<bool>> note(String order, String note) =>
      _call('lab_note', {'p_order': order, 'p_note': note}, (_) => true);
}

final labServiceProvider = Provider<LabService>((ref) => SupabaseLabService(ref.watch(supabaseProvider)));

// ------------------------------------------------------------------------------------------------------------ readers

String? _s(Object? v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');

DateTime? _at(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

DateTime? _day(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}
