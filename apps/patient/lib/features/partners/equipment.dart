import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import 'partners.dart' show MAnswer, TeamRole;

export 'partners.dart' show MAnswer;

// Equipment rentals (deep 14: E1 what's free, deposits and returns, each item's cleaning record), on
// `20261224220000_equipment` (EQ-01–EQ-10). The shop's own items as it names them; out only after a cleaning recorded
// since they came back; a patient's rental from the one shop they choose, confirmed with a free item, out with the
// deposit as taken, back with its condition. We never say which equipment a person needs: their doctor does.

enum EqKind {
  oxygenConcentrator('oxygen_concentrator', 'Oxygen concentrator'),
  wheelchair('wheelchair', 'Wheelchair'),
  hospitalBed('hospital_bed', 'Hospital bed'),
  walker('walker', 'Walker'),
  commode('commode', 'Commode chair'),
  airMattress('air_mattress', 'Air mattress'),
  other('other', 'Something else');

  const EqKind(this.key, this.label);
  final String key;
  final String label;

  static EqKind from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => other);
}

enum ItemStatus {
  free('free'),
  held('held'),
  out('out'),
  cleaning('cleaning'),
  repair('repair'),
  retired('retired');

  const ItemStatus(this.key);
  final String key;
  static ItemStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => cleaning);
}

enum RentStatus {
  asked('asked'),
  confirmed('confirmed'),
  out('out'),
  returned('returned'),
  declined('declined'),
  cancelled('cancelled');

  const RentStatus(this.key);
  final String key;
  static RentStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => asked);

  bool get open => this == asked || this == confirmed || this == out;
  bool get cancellable => this == asked || this == confirmed;
}

DateTime? _t(Object? v) => v == null ? null : DateTime.tryParse('$v');
int? _i(Object? v) => (v as num?)?.toInt();

/// A cleaning as recorded: who, what was done in their words, when.
class EqCleaning {
  const EqCleaning({required this.by, required this.how, required this.at});

  static EqCleaning? from(Object? raw) {
    if (raw is! Map) return null;
    return EqCleaning(by: '${raw['by'] ?? ''}', how: '${raw['how'] ?? ''}', at: _t(raw['at']) ?? DateTime.utc(2026));
  }

  final String by;
  final String how;
  final DateTime at;
}

class EqItem {
  const EqItem({
    required this.id,
    required this.kind,
    required this.name,
    this.serial,
    required this.dayPaise,
    required this.depositPaise,
    required this.status,
    this.cleaned,
  });

  factory EqItem.from(Map<String, dynamic> r) => EqItem(
    id: '${r['id']}',
    kind: EqKind.from(r['kind']),
    name: '${r['name'] ?? ''}',
    serial: r['serial'] as String?,
    dayPaise: _i(r['day_paise']) ?? 0,
    depositPaise: _i(r['deposit_paise']) ?? 0,
    status: ItemStatus.from(r['status']),
    cleaned: EqCleaning.from(r['cleaned']),
  );

  final String id;
  final EqKind kind;
  final String name;
  final String? serial;
  final int dayPaise;
  final int depositPaise;
  final ItemStatus status;

  /// The last cleaning recorded.
  final EqCleaning? cleaned;
}

class EqRental {
  const EqRental({
    required this.id,
    this.shop,
    required this.forName,
    required this.kind,
    this.item,
    this.serial,
    this.dayPaise,
    this.depositPaise,
    required this.fromDay,
    required this.days,
    required this.address,
    required this.pincode,
    this.words,
    required this.status,
    this.reason,
    this.depositTaken,
    this.depositBack,
    this.condition,
    this.outBy,
    this.backBy,
    required this.askedAt,
    this.confirmedAt,
    this.outAt,
    this.returnedAt,
    this.cleaned,
  });

  factory EqRental.from(Map<String, dynamic> r) => EqRental(
    id: '${r['id']}',
    shop: r['shop'] as String?,
    forName: '${r['for_name'] ?? ''}',
    kind: EqKind.from(r['kind']),
    item: r['item'] as String?,
    serial: r['serial'] as String?,
    dayPaise: _i(r['day_paise']),
    depositPaise: _i(r['deposit_paise']),
    fromDay: _t(r['from_day']) ?? DateTime.utc(2026),
    days: _i(r['days']) ?? 1,
    address: '${r['address'] ?? ''}',
    pincode: '${r['pincode'] ?? ''}',
    words: r['words'] as String?,
    status: RentStatus.from(r['status']),
    reason: r['reason'] as String?,
    depositTaken: _i(r['deposit_taken']),
    depositBack: _i(r['deposit_back']),
    condition: r['condition'] as String?,
    outBy: r['out_by'] as String?,
    backBy: r['back_by'] as String?,
    askedAt: _t(r['asked_at']) ?? DateTime.utc(2026),
    confirmedAt: _t(r['confirmed_at']),
    outAt: _t(r['out_at']),
    returnedAt: _t(r['returned_at']),
    cleaned: EqCleaning.from(r['cleaned']),
  );

  final String id;
  final String? shop;
  final String forName;
  final EqKind kind;

  /// The item as the shop names it, once confirmed.
  final String? item;
  final String? serial;
  final int? dayPaise;
  final int? depositPaise;
  final DateTime fromDay;
  final int days;
  final String address;
  final String pincode;
  final String? words;
  final RentStatus status;

  /// The shop's words when it declined.
  final String? reason;

  /// Rupees, as the shop recorded them.
  final int? depositTaken;
  final int? depositBack;

  /// The item's condition when it came back, in the shop's words.
  final String? condition;
  final String? outBy;
  final String? backBy;
  final DateTime askedAt;
  final DateTime? confirmedAt;
  final DateTime? outAt;
  final DateTime? returnedAt;

  /// The last cleaning before it went out (or before now, while it's held for them).
  final EqCleaning? cleaned;
}

class EqBoard {
  const EqBoard({required this.role, this.paused = false, this.items = const [], this.rentals = const []});

  factory EqBoard.from(Map<String, dynamic> r) => EqBoard(
    role: TeamRole.from(r['role']) ?? TeamRole.counter,
    paused: r['paused'] == true,
    items: [for (final x in (r['items'] as List? ?? const [])) EqItem.from((x as Map).cast())],
    rentals: [for (final x in (r['rentals'] as List? ?? const [])) EqRental.from((x as Map).cast())],
  );

  final TeamRole role;
  final bool paused;
  final List<EqItem> items;
  final List<EqRental> rentals;

  /// What's still open, what needs a person first: asked, then to hand over, then out; each by the day it starts.
  List<EqRental> get open =>
      [
        for (final r in rentals)
          if (r.status.open) r,
      ]..sort((a, b) {
        final s = a.status.index.compareTo(b.status.index);
        return s != 0 ? s : a.fromDay.compareTo(b.fromDay);
      });
  List<EqItem> get toClean => [
    for (final i in items)
      if (i.status == ItemStatus.cleaning) i,
  ];
  bool get mayRun => role == TeamRole.owner || role == TeamRole.counter;
}

/// A shop as a patient finds it: by name, with what it has free now by kind.
class EqShop {
  const EqShop({required this.id, required this.name, this.city, this.kinds = const []});

  factory EqShop.from(Map<String, dynamic> r) => EqShop(
    id: '${r['id']}',
    name: '${r['name'] ?? ''}',
    city: r['city'] as String?,
    kinds: [
      for (final x in (r['kinds'] as List? ?? const []))
        (
          kind: EqKind.from((x as Map)['kind']),
          free: _i(x['free']) ?? 0,
          dayPaise: _i(x['day_paise']) ?? 0,
          depositPaise: _i(x['deposit_paise']) ?? 0,
        ),
    ],
  );

  final String id;
  final String name;
  final String? city;
  final List<({EqKind kind, int free, int dayPaise, int depositPaise})> kinds;
}

class EqAsk {
  const EqAsk({
    required this.shop,
    required this.kind,
    required this.fromDay,
    required this.days,
    required this.address,
    required this.pincode,
    this.words,
  });
  final String shop;
  final EqKind kind;
  final DateTime fromDay;
  final int days;
  final String address;
  final String pincode;
  final String? words;
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

abstract class EquipmentService {
  // the shop
  Future<MAnswer<EqBoard>> board(String org);
  Future<MAnswer<String>> saveItem(
    String org,
    String? id, {
    required EqKind kind,
    required String name,
    String? serial,
    required int dayPaise,
    required int depositPaise,
    ItemStatus? status,
  });
  Future<MAnswer<EqItem>> clean(String item, String how);

  /// confirm (with [item]), decline (with [words]), out (with [rupees] taken), back ([words] its condition, [rupees]
  /// given back).
  Future<MAnswer<bool>> step(String rental, String step, {String? item, String? words, int? rupees});

  // the patient
  Future<MAnswer<List<EqShop>>> shops();
  Future<MAnswer<EqRental>> ask(EqAsk a);
  Future<MAnswer<List<EqRental>>> mine();
  Future<MAnswer<bool>> cancel(String rental);
}

class SupabaseEquipmentService implements EquipmentService {
  SupabaseEquipmentService(this.client);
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
  Future<MAnswer<EqBoard>> board(String org) => _call('equipment_board', {'p_org': org}, (r) => EqBoard.from(_map(r)));

  @override
  Future<MAnswer<String>> saveItem(
    String org,
    String? id, {
    required EqKind kind,
    required String name,
    String? serial,
    required int dayPaise,
    required int depositPaise,
    ItemStatus? status,
  }) => _call('equipment_item_save', {
    'p_org': org,
    'p_id': id,
    'p_item': {
      'kind': kind.key,
      'name': name,
      'serial': serial,
      'day_paise': dayPaise,
      'deposit_paise': depositPaise,
      if (status != null) 'status': status.key,
    },
  }, (r) => '$r');

  @override
  Future<MAnswer<EqItem>> clean(String item, String how) =>
      _call('equipment_clean', {'p_item': item, 'p_how': how}, (r) => EqItem.from(_map(r)));

  @override
  Future<MAnswer<bool>> step(String rental, String step, {String? item, String? words, int? rupees}) => _call(
    'equipment_step',
    {'p_rental': rental, 'p_step': step, 'p_item': item, 'p_words': words, 'p_rupees': rupees},
    (_) => true,
  );

  @override
  Future<MAnswer<List<EqShop>>> shops() =>
      _call('equipment_shops', null, (r) => [for (final x in (r as List? ?? const [])) EqShop.from((x as Map).cast())]);

  @override
  Future<MAnswer<EqRental>> ask(EqAsk a) => _call('equipment_ask', {
    'p_org': a.shop,
    'p_kind': a.kind.key,
    'p_from': _date(a.fromDay),
    'p_days': a.days,
    'p_address': a.address,
    'p_pincode': a.pincode,
    'p_words': a.words,
  }, (r) => EqRental.from(_map(r)));

  @override
  Future<MAnswer<List<EqRental>>> mine() =>
      _call('my_rentals', null, (r) => [for (final x in (r as List? ?? const [])) EqRental.from((x as Map).cast())]);

  @override
  Future<MAnswer<bool>> cancel(String rental) => _call('equipment_cancel', {'p_rental': rental}, (_) => true);
}

final equipmentServiceProvider = Provider<EquipmentService>(
  (ref) => SupabaseEquipmentService(ref.watch(supabaseProvider)),
);
