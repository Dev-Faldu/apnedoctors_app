import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;

// Blood banks (deep 14: BB1 stock and cross-match; Pro S20), on `20261224210000_blood_bank` (BB-01–BB-10). The centre's
// own bags as printed, counted by group and component; a verified doctor's cross-match request for a patient from her
// own visits, with their written consent; each step recorded by the centre's staff. We never decide which blood suits
// whom.

/// The eight groups, kept on the server as `A+` … `O-` and written here with a true minus (as on a card).
enum BloodGroup {
  aPos('A+', 'A+'),
  aNeg('A-', 'A−'),
  bPos('B+', 'B+'),
  bNeg('B-', 'B−'),
  abPos('AB+', 'AB+'),
  abNeg('AB-', 'AB−'),
  oPos('O+', 'O+'),
  oNeg('O-', 'O−');

  const BloodGroup(this.key, this.label);
  final String key;
  final String label;

  static BloodGroup? from(Object? k) => values.where((x) => x.key == k).firstOrNull;
}

enum BloodComponent {
  packedRedCells('packed_red_cells', 'Packed red cells'),
  wholeBlood('whole_blood', 'Whole blood'),
  plasma('plasma', 'Plasma'),
  platelets('platelets', 'Platelets'),
  cryo('cryo', 'Cryoprecipitate');

  const BloodComponent(this.key, this.label);
  final String key;
  final String label;

  static BloodComponent from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => packedRedCells);
}

enum BagStatus {
  available('available'),
  reserved('reserved'),
  issued('issued'),
  discarded('discarded');

  const BagStatus(this.key);
  final String key;
  static BagStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => available);
}

enum XmStatus {
  sent('sent'),
  sampleReceived('sample_received'),
  crossMatched('cross_matched'),
  reserved('reserved'),
  short('short'),
  issued('issued'),
  declined('declined'),
  cancelled('cancelled');

  const XmStatus(this.key);
  final String key;
  static XmStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => sent);

  bool get open => this == sent || this == sampleReceived || this == crossMatched || this == short || this == reserved;
}

DateTime? _day(Object? v) => v == null ? null : DateTime.tryParse('$v');

class BloodBag {
  const BloodBag({
    required this.id,
    required this.bagNo,
    required this.group,
    required this.component,
    this.volumeMl,
    required this.collectedOn,
    required this.expiresOn,
    this.status = BagStatus.available,
    this.requestId,
    this.discardedReason,
    this.expired = false,
  });

  factory BloodBag.from(Map<String, dynamic> r) => BloodBag(
    id: '${r['id']}',
    bagNo: '${r['bag_no'] ?? ''}',
    group: BloodGroup.from(r['group']) ?? BloodGroup.oPos,
    component: BloodComponent.from(r['component']),
    volumeMl: (r['volume_ml'] as num?)?.toInt(),
    collectedOn: _day(r['collected_on']) ?? DateTime.utc(2026),
    expiresOn: _day(r['expires_on']) ?? DateTime.utc(2026),
    status: BagStatus.from(r['status']),
    requestId: r['request_id'] as String?,
    discardedReason: r['discarded_reason'] as String?,
    expired: r['expired'] == true,
  );

  final String id;
  final String bagNo;
  final BloodGroup group;
  final BloodComponent component;
  final int? volumeMl;
  final DateTime collectedOn;
  final DateTime expiresOn;
  final BagStatus status;
  final String? requestId;
  final String? discardedReason;
  final bool expired;
}

class BloodCount {
  const BloodCount({required this.group, required this.component, required this.available, this.expiring = 0});

  factory BloodCount.from(Map<String, dynamic> r) => BloodCount(
    group: BloodGroup.from(r['group']) ?? BloodGroup.oPos,
    component: BloodComponent.from(r['component']),
    available: (r['available'] as num?)?.toInt() ?? 0,
    expiring: (r['expiring'] as num?)?.toInt() ?? 0,
  );

  final BloodGroup group;
  final BloodComponent component;
  final int available;

  /// Of those, how many run out within 7 days.
  final int expiring;
}

class BloodStock {
  const BloodStock({
    required this.role,
    this.mayChange = false,
    this.paused = false,
    this.counts = const [],
    this.expired = 0,
    this.bags = const [],
  });

  factory BloodStock.from(Map<String, dynamic> r) => BloodStock(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    mayChange: r['may_change'] == true,
    paused: r['paused'] == true,
    counts: [for (final x in (r['counts'] as List? ?? const [])) BloodCount.from((x as Map).cast())],
    expired: (r['expired'] as num?)?.toInt() ?? 0,
    bags: [for (final x in (r['units'] as List? ?? const [])) BloodBag.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool mayChange;
  final bool paused;
  final List<BloodCount> counts;

  /// Bags still marked available whose date has passed: never counted as available.
  final int expired;
  final List<BloodBag> bags;

  int of(BloodGroup g, BloodComponent c) =>
      counts.where((x) => x.group == g && x.component == c).fold(0, (a, x) => a + x.available);
  int get total => counts.fold(0, (a, x) => a + x.available);
  int get expiring => counts.fold(0, (a, x) => a + x.expiring);
  List<BloodComponent> get components => [
    for (final c in BloodComponent.values)
      if (counts.any((x) => x.component == c)) c,
  ];
}

class XmRequest {
  const XmRequest({
    required this.id,
    this.bank,
    required this.doctor,
    this.registration,
    required this.forName,
    this.age,
    this.group,
    required this.component,
    required this.units,
    required this.neededOn,
    this.urgent = false,
    this.note,
    required this.status,
    this.bankWords,
    this.matchedBy,
    required this.sentAt,
    this.sampleAt,
    this.matchedAt,
    this.reservedAt,
    this.issuedAt,
    this.closedAt,
    this.heldTill,
    this.bags = const [],
  });

  factory XmRequest.from(Map<String, dynamic> r) => XmRequest(
    id: '${r['id']}',
    bank: r['bank'] as String?,
    doctor: '${r['doctor'] ?? ''}',
    registration: r['registration'] as String?,
    forName: '${r['for_name'] ?? ''}',
    age: (r['age'] as num?)?.toInt(),
    group: BloodGroup.from(r['group']),
    component: BloodComponent.from(r['component']),
    units: (r['units'] as num?)?.toInt() ?? 1,
    neededOn: _day(r['needed_on']) ?? DateTime.utc(2026),
    urgent: r['urgent'] == true,
    note: r['note'] as String?,
    status: XmStatus.from(r['status']),
    bankWords: r['bank_words'] as String?,
    matchedBy: r['matched_by'] as String?,
    sentAt: _day(r['sent_at']) ?? DateTime.utc(2026),
    sampleAt: _day(r['sample_at']),
    matchedAt: _day(r['matched_at']),
    reservedAt: _day(r['reserved_at']),
    issuedAt: _day(r['issued_at']),
    closedAt: _day(r['closed_at']),
    heldTill: _day(r['held_till']),
    bags: [for (final x in (r['bags'] as List? ?? const [])) BloodBag.from((x as Map).cast())],
  );

  final String id;
  final String? bank;
  final String doctor;
  final String? registration;
  final String forName;
  final int? age;

  /// As the doctor knows it, or null: the centre groups the sample.
  final BloodGroup? group;
  final BloodComponent component;
  final int units;
  final DateTime neededOn;
  final bool urgent;

  /// The doctor's own words.
  final String? note;
  final XmStatus status;

  /// The centre's own words when short or declined.
  final String? bankWords;
  final String? matchedBy;
  final DateTime sentAt;
  final DateTime? sampleAt;
  final DateTime? matchedAt;
  final DateTime? reservedAt;
  final DateTime? issuedAt;
  final DateTime? closedAt;
  final DateTime? heldTill;
  final List<BloodBag> bags;
}

class XmBoard {
  const XmBoard({required this.role, this.paused = false, this.requests = const []});

  factory XmBoard.from(Map<String, dynamic> r) => XmBoard(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    paused: r['paused'] == true,
    requests: [for (final x in (r['requests'] as List? ?? const [])) XmRequest.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool paused;
  final List<XmRequest> requests;

  List<XmRequest> get open => [
    for (final q in requests)
      if (q.status.open) q,
  ];
}

/// A blood centre as a doctor finds it: by name, with what's on its shelf now.
class BloodCentre {
  const BloodCentre({required this.id, required this.name, this.city, this.counts = const []});

  factory BloodCentre.from(Map<String, dynamic> r) => BloodCentre(
    id: '${r['id']}',
    name: '${r['name'] ?? ''}',
    city: r['city'] as String?,
    counts: [for (final x in (r['counts'] as List? ?? const [])) BloodCount.from((x as Map).cast())],
  );

  final String id;
  final String name;
  final String? city;
  final List<BloodCount> counts;

  int of(BloodGroup g, BloodComponent c) =>
      counts.where((x) => x.group == g && x.component == c).fold(0, (a, x) => a + x.available);
}

class XmAsk {
  const XmAsk({
    required this.bank,
    required this.visit,
    this.group,
    required this.component,
    required this.units,
    required this.neededOn,
    this.urgent = false,
    this.note,
    this.consent = false,
  });

  final String bank;
  final String visit;
  final BloodGroup? group;
  final BloodComponent component;
  final int units;
  final DateTime neededOn;
  final bool urgent;
  final String? note;

  /// Their written consent to transfusion is taken (NBTC).
  final bool consent;
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

abstract class BloodBankService {
  // the centre
  Future<MAnswer<BloodStock>> stock(String org);
  Future<MAnswer<String>> addBag(
    String org, {
    required String bagNo,
    required BloodGroup group,
    required BloodComponent component,
    int? volumeMl,
    required DateTime collectedOn,
    required DateTime expiresOn,
  });
  Future<MAnswer<bool>> discard(String bag, String reason);
  Future<MAnswer<XmBoard>> board(String org);

  /// sample, matched, reserve (with [bags]), short, issue or decline (with [words]).
  Future<MAnswer<XmRequest>> step(String request, String step, {String? words, List<String>? bags});

  // the doctor
  Future<MAnswer<List<BloodCentre>>> centres();
  Future<MAnswer<XmRequest>> send(XmAsk ask);
  Future<MAnswer<List<XmRequest>>> mine();
  Future<MAnswer<bool>> cancel(String request);
}

class SupabaseBloodBankService implements BloodBankService {
  SupabaseBloodBankService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(
        e.message == 'field_invalid' && (e.details ?? '') != '' ? 'field_invalid:${e.details}' : e.message,
      );
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  static Map<String, dynamic> _map(Object? raw) => (raw as Map? ?? const {}).cast();

  @override
  Future<MAnswer<BloodStock>> stock(String org) =>
      _call('blood_stock', {'p_org': org}, (r) => BloodStock.from(_map(r)));

  @override
  Future<MAnswer<String>> addBag(
    String org, {
    required String bagNo,
    required BloodGroup group,
    required BloodComponent component,
    int? volumeMl,
    required DateTime collectedOn,
    required DateTime expiresOn,
  }) => _call('blood_unit_add', {
    'p_org': org,
    'p_bag': bagNo,
    'p_group': group.key,
    'p_component': component.key,
    'p_volume': volumeMl,
    'p_collected': _date(collectedOn),
    'p_expires': _date(expiresOn),
  }, (r) => '$r');

  @override
  Future<MAnswer<bool>> discard(String bag, String reason) =>
      _call('blood_unit_discard', {'p_unit': bag, 'p_reason': reason}, (_) => true);

  @override
  Future<MAnswer<XmBoard>> board(String org) =>
      _call('blood_requests_board', {'p_org': org}, (r) => XmBoard.from(_map(r)));

  @override
  Future<MAnswer<XmRequest>> step(String request, String step, {String? words, List<String>? bags}) => _call(
    'blood_request_step',
    {'p_request': request, 'p_step': step, 'p_words': words, 'p_units': bags},
    (r) => XmRequest.from(_map(r)),
  );

  @override
  Future<MAnswer<List<BloodCentre>>> centres() => _call(
    'blood_banks',
    null,
    (r) => [for (final x in (r as List? ?? const [])) BloodCentre.from((x as Map).cast())],
  );

  @override
  Future<MAnswer<XmRequest>> send(XmAsk a) => _call('blood_request_send', {
    'p_org': a.bank,
    'p_visit': a.visit,
    'p_group': a.group?.key,
    'p_component': a.component.key,
    'p_units': a.units,
    'p_needed_on': _date(a.neededOn),
    'p_urgent': a.urgent,
    'p_note': a.note,
    'p_consent': a.consent,
  }, (r) => XmRequest.from(_map(r)));

  @override
  Future<MAnswer<List<XmRequest>>> mine() => _call(
    'my_blood_requests',
    null,
    (r) => [for (final x in (r as List? ?? const [])) XmRequest.from((x as Map).cast())],
  );

  @override
  Future<MAnswer<bool>> cancel(String request) => _call('blood_request_cancel', {'p_request': request}, (_) => true);
}

final bloodBankServiceProvider = Provider<BloodBankService>(
  (ref) => SupabaseBloodBankService(ref.watch(supabaseProvider)),
);

/// Reads a date as printed on a bag: 12/01/2027, 12-01-2027, 12.01.2027, 12 Jan 2027 or 12 January 2027; never a guess.
DateTime? readBagDate(String s) {
  final t = s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final n = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})$').firstMatch(t);
  int? d, m, y;
  if (n != null) {
    d = int.parse(n.group(1)!);
    m = int.parse(n.group(2)!);
    y = int.parse(n.group(3)!);
  } else {
    final w = RegExp(r'^(\d{1,2}) ([a-z]+),? (\d{4})$').firstMatch(t);
    if (w == null) return null;
    const months = [
      'january',
      'february',
      'march',
      'april',
      'may',
      'june',
      'july',
      'august',
      'september',
      'october',
      'november',
      'december',
    ];
    final name = w.group(2)!;
    final i = months.indexWhere(
      (x) => x == name || (name.length == 3 && x.startsWith(name)) || (name == 'sept' && x == 'september'),
    );
    if (i < 0) return null;
    d = int.parse(w.group(1)!);
    m = i + 1;
    y = int.parse(w.group(3)!);
  }
  if (m < 1 || m > 12 || d < 1 || y < 2000 || y > 2100) return null;
  final out = DateTime.utc(y, m, d);
  return out.month == m && out.day == d ? out : null;
}
