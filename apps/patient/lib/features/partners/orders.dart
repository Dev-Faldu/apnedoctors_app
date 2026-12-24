import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pad/rx.dart' show RxItem, rxItemFrom;
import '../book/book.dart' show ist;
import 'partners.dart' show MAnswer, TeamRole;
import 'stock.dart';

export 'partners.dart' show MAnswer;

/// Pharmacy orders (deep 04: V15, M4, PICKUP; deep 14: Q3, Q4, Q5), as `20261224140000_pharmacy_orders` keeps them.
/// A patient sends a signed prescription to one pharmacy they choose; its pharmacist checks and prices it (never above
/// the MRP); a swap is only ever asked (the same salt, strength and form; never against the doctor's "no substitute")
/// and only the patient decides; packed with batch and expiry; handed over with the patient's one-time code.

enum OrderStatus {
  sent,
  accepted,
  ready,
  out,
  handedOver,
  declined,
  cancelled;

  static OrderStatus from(Object? s) => switch (s) {
    'accepted' => accepted,
    'ready' => ready,
    'out' => out,
    'handed_over' => handedOver,
    'declined' => declined,
    'cancelled' => cancelled,
    _ => sent,
  };

  bool get live => this == sent || this == accepted || this == ready || this == out;
}

/// Money as the pharmacy priced it, in paise; written the Indian way: ₹1,234.50, ₹85 when whole.
String rupees(int paise) {
  final r = paise ~/ 100;
  final p = paise % 100;
  final s = '$r';
  String grouped;
  if (s.length <= 3) {
    grouped = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  return p == 0 ? '₹$grouped' : '₹$grouped.${p.toString().padLeft(2, '0')}';
}

/// Rupees as typed ("85", "85.5", "₹1,234.50") to paise; null when it isn't money.
int? paiseFrom(String typed) {
  final t = typed.replaceAll(RegExp(r'[₹,\s]'), '');
  final m = RegExp(r'^([0-9]{1,6})(?:\.([0-9]{1,2}))?$').firstMatch(t);
  if (m == null) return null;
  final frac = (m.group(2) ?? '').padRight(2, '0');
  return int.parse(m.group(1)!) * 100 + int.parse(frac);
}

/// A month as printed on a pack ("06/27", "6 2027", "Jun 2027") to YYYY-MM; null when it can't be read.
String? monthFrom(String typed) {
  const names = [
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
  final t = typed.trim().toLowerCase();
  final named = RegExp(r'^([a-z]+)\.?[\s/.-]*([0-9]{2}|[0-9]{4})$').firstMatch(t);
  int? month;
  int? year;
  if (named != null) {
    // a month's three letters, its whole name, or "sept"; never a word that only starts like one
    final w = named.group(1)!;
    final i = names.indexWhere((n) => w == n || w == n.substring(0, 3) || (w == 'sept' && n == 'september'));
    if (i < 0) return null;
    month = i + 1;
    year = int.parse(named.group(2)!);
  } else {
    final num = RegExp(r'^([0-9]{1,2})[\s/.-]+([0-9]{2}|[0-9]{4})$').firstMatch(t);
    if (num == null) return null;
    month = int.parse(num.group(1)!);
    year = int.parse(num.group(2)!);
  }
  if (year < 100) year += 2000;
  if (month < 1 || month > 12 || year < 2020 || year > 2099) return null;
  return '$year-${month.toString().padLeft(2, '0')}';
}

/// The six characters as the patient shows them: "K7Q 4MP".
String codeShown(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

@immutable
class OrderSwap {
  const OrderSwap({
    required this.name,
    required this.salt,
    required this.strength,
    required this.form,
    required this.mrpPaise,
    required this.pricePaise,
    required this.state,
  });
  final String name;
  final String salt;
  final String strength;
  final String form;
  final int mrpPaise;
  final int pricePaise;

  /// 'asked', 'yes' or 'no'.
  final String state;

  static OrderSwap? from(Object? raw) {
    if (raw is! Map || raw['name'] is! String) return null;
    return OrderSwap(
      name: raw['name'] as String,
      salt: '${raw['salt'] ?? ''}',
      strength: '${raw['strength'] ?? ''}',
      form: '${raw['form'] ?? ''}',
      mrpPaise: _int(raw['mrp_paise']) ?? 0,
      pricePaise: _int(raw['price_paise']) ?? 0,
      state: '${raw['state'] ?? 'asked'}',
    );
  }
}

@immutable
class OrderLine {
  const OrderLine({
    required this.id,
    required this.name,
    this.itemId,
    this.have,
    this.packs,
    this.mrpPaise,
    this.pricePaise,
    this.batch,
    this.expiry,
    this.h1 = false,
    this.noSwap = false,
    this.swap,
  });
  final String id;
  final String? itemId;

  /// As the doctor wrote it.
  final String name;

  /// Null until the pharmacist checks.
  final bool? have;
  final int? packs;
  final int? mrpPaise;
  final int? pricePaise;
  final String? batch;
  final DateTime? expiry;
  final bool h1;
  final bool noSwap;
  final OrderSwap? swap;

  bool get swapAsked => swap?.state == 'asked';

  /// What's handed over: the swap once said yes to, else as written.
  String get given => swap?.state == 'yes' ? swap!.name : name;
  int? get givenPrice => swap?.state == 'yes' ? swap!.pricePaise : pricePaise;

  static OrderLine? from(Object? raw) {
    if (raw is! Map || raw['id'] == null || raw['name'] is! String) return null;
    return OrderLine(
      id: '${raw['id']}',
      itemId: raw['item_id'] == null ? null : '${raw['item_id']}',
      name: raw['name'] as String,
      have: raw['have'] is bool ? raw['have'] as bool : null,
      packs: _int(raw['packs']),
      mrpPaise: _int(raw['mrp_paise']),
      pricePaise: _int(raw['price_paise']),
      batch: raw['batch'] as String?,
      expiry: DateTime.tryParse('${raw['expiry']}'),
      h1: raw['h1'] == true,
      noSwap: raw['no_swap'] == true,
      swap: OrderSwap.from(raw['swap']),
    );
  }

  OrderLine copy({
    bool? have,
    int? packs,
    int? mrpPaise,
    int? pricePaise,
    String? batch,
    DateTime? expiry,
    bool? h1,
    OrderSwap? swap,
  }) => OrderLine(
    id: id,
    itemId: itemId,
    name: name,
    have: have ?? this.have,
    packs: have == false ? null : (packs ?? this.packs),
    mrpPaise: have == false ? null : (mrpPaise ?? this.mrpPaise),
    pricePaise: have == false ? null : (pricePaise ?? this.pricePaise),
    batch: batch ?? this.batch,
    expiry: expiry ?? this.expiry,
    h1: h1 ?? this.h1,
    noSwap: noSwap,
    swap: swap ?? this.swap,
  );

  static List<OrderLine> list(Object? raw) =>
      raw is List ? [for (final l in raw) ?OrderLine.from(l)] : const <OrderLine>[];
}

@immutable
class Pharmacy {
  const Pharmacy({required this.id, required this.name, this.city, this.delivers = false});
  final String id;
  final String name;
  final String? city;
  final bool delivers;

  static Pharmacy? from(Object? raw) {
    if (raw is! Map || raw['id'] == null || raw['name'] is! String) return null;
    return Pharmacy(
      id: '${raw['id']}',
      name: raw['name'] as String,
      city: raw['city'] as String?,
      delivers: raw['delivers'] == true,
    );
  }
}

/// One order as its patient sees it (V15, M4, PICKUP).
@immutable
class PharmacyOrder {
  const PharmacyOrder({
    required this.id,
    required this.prescriptionId,
    required this.status,
    required this.how,
    required this.pharmacy,
    required this.lines,
    required this.sentAt,
    this.address,
    this.pincode,
    this.readyBy,
    this.declinedReason,
    this.declinedWords,
    this.code,
    this.codeLocked = false,
    this.handedAt,
    this.forName = '',
    this.forSelf = true,
    this.doctor = '',
    this.totalPaise = 0,
  });
  final String id;
  final String prescriptionId;
  final OrderStatus status;

  /// 'pickup' or 'delivery'.
  final String how;
  final String? address;
  final String? pincode;
  final DateTime? readyBy;
  final String? declinedReason;
  final String? declinedWords;

  /// Only once it's ready, only to the patient.
  final String? code;
  final bool codeLocked;
  final DateTime sentAt;
  final DateTime? handedAt;
  final Pharmacy pharmacy;
  final String forName;
  final bool forSelf;
  final String doctor;
  final List<OrderLine> lines;
  final int totalPaise;

  bool get delivery => how == 'delivery';
  List<OrderLine> get swapsAsked => [
    for (final l in lines)
      if (l.swapAsked) l,
  ];
  List<OrderLine> get missing => [
    for (final l in lines)
      if (l.have == false) l,
  ];

  static PharmacyOrder? from(Object? raw) {
    if (raw is! Map || raw['id'] == null) return null;
    final ph = raw['pharmacy'];
    return PharmacyOrder(
      id: '${raw['id']}',
      prescriptionId: '${raw['prescription_id']}',
      status: OrderStatus.from(raw['status']),
      how: '${raw['how'] ?? 'pickup'}',
      address: raw['address'] as String?,
      pincode: raw['pincode'] as String?,
      readyBy: _at(raw['ready_by']),
      declinedReason: raw['declined_reason'] as String?,
      declinedWords: raw['declined_words'] as String?,
      code: raw['code'] as String?,
      codeLocked: raw['code_locked'] == true,
      sentAt: _at(raw['sent_at']) ?? clock.now(),
      handedAt: _at(raw['handed_at']),
      pharmacy: Pharmacy.from(ph) ?? const Pharmacy(id: '', name: 'The pharmacy'),
      forName: '${raw['for'] ?? ''}',
      forSelf: raw['for_self'] != false,
      doctor: '${raw['doctor'] ?? ''}',
      lines: OrderLine.list(raw['lines']),
      totalPaise: _int(raw['total_paise']) ?? 0,
    );
  }
}

/// A row of Q3 (a rider's rows carry the address and the number of packs, never a medicine's name).
@immutable
class OrgOrderRow {
  const OrgOrderRow({
    required this.id,
    required this.status,
    required this.how,
    required this.sentAt,
    required this.forName,
    required this.lines,
    this.readyBy,
    this.swapsWaiting = 0,
    this.address,
    this.pincode,
    this.rider,
    this.handedAt,
    this.totalPaise,
  });
  final String id;
  final OrderStatus status;
  final String how;
  final DateTime sentAt;
  final DateTime? readyBy;

  /// What the patient pays (each line's price times its packs), once priced: the rider collects it at the door (PO-14).
  final int? totalPaise;

  /// The first name only.
  final String forName;
  final int lines;
  final int swapsWaiting;
  final String? address;
  final String? pincode;
  final String? rider;
  final DateTime? handedAt;

  static OrgOrderRow? from(Object? raw) {
    if (raw is! Map || raw['id'] == null) return null;
    return OrgOrderRow(
      id: '${raw['id']}',
      status: OrderStatus.from(raw['status']),
      how: '${raw['how'] ?? 'pickup'}',
      sentAt: _at(raw['sent_at']) ?? clock.now(),
      readyBy: _at(raw['ready_by']),
      forName: '${raw['for'] ?? ''}',
      lines: _int(raw['lines']) ?? 0,
      swapsWaiting: _int(raw['swaps_waiting']) ?? 0,
      address: raw['address'] as String?,
      pincode: raw['pincode'] as String?,
      rider: raw['rider'] as String?,
      handedAt: _at(raw['handed_at']),
      totalPaise: _int(raw['total_paise']),
    );
  }
}

@immutable
class OrgOrders {
  const OrgOrders({required this.role, required this.orders, this.paused = false, this.delivers = false});
  final TeamRole role;
  final bool paused;
  final bool delivers;
  final List<OrgOrderRow> orders;

  static OrgOrders? from(Object? raw) {
    if (raw is! Map) return null;
    return OrgOrders(
      role: TeamRole.from(raw['role']) ?? TeamRole.counter,
      paused: raw['paused'] == true,
      delivers: raw['delivers'] == true,
      orders: [
        if (raw['orders'] case final List l)
          for (final o in l) ?OrgOrderRow.from(o),
      ],
    );
  }
}

/// The prescription as the pharmacist sees it (Q4): the medicines as signed, the doctor and when; never the patient's
/// words to the doctor, their card, the advice or the note.
@immutable
class OrderRx {
  const OrderRx({
    required this.signedAt,
    required this.doctor,
    required this.items,
    this.speciality,
    this.council,
    this.registration,
    this.allergyKept = const [],
  });
  final DateTime signedAt;
  final String doctor;
  final String? speciality;
  final String? council;
  final String? registration;
  final List<RxItem> items;
  final List<String> allergyKept;

  static OrderRx? from(Object? raw) {
    if (raw is! Map) return null;
    final d = raw['doctor'] is Map ? raw['doctor'] as Map : const {};
    return OrderRx(
      signedAt: _at(raw['signed_at']) ?? clock.now(),
      doctor: '${d['full_name'] ?? ''}',
      speciality: d['speciality'] as String?,
      council: d['council'] as String?,
      registration: d['registration_number'] as String?,
      items: [
        if (raw['items'] case final List l)
          for (final i in l) ?rxItemFrom(i),
      ],
      allergyKept: [
        if (raw['allergy_kept'] case final List l)
          for (final a in l) '$a',
      ],
    );
  }
}

@immutable
class OrgOrder {
  const OrgOrder({
    required this.id,
    required this.role,
    required this.status,
    required this.how,
    required this.sentAt,
    required this.patientName,
    required this.lines,
    this.patientAge,
    this.readyBy,
    this.address,
    this.pincode,
    this.rider,
    this.riders = const [],
    this.declinedReason,
    this.declinedWords,
    this.handedAt,
    this.totalPaise = 0,
    this.rx,
  });
  final String id;
  final TeamRole role;
  final OrderStatus status;
  final String how;
  final DateTime sentAt;
  final DateTime? readyBy;
  final String patientName;
  final int? patientAge;
  final String? address;
  final String? pincode;
  final ({String id, String name})? rider;
  final List<({String id, String name})> riders;
  final String? declinedReason;
  final String? declinedWords;
  final DateTime? handedAt;
  final List<OrderLine> lines;
  final int totalPaise;

  /// Only for the owner and the pharmacist.
  final OrderRx? rx;

  bool get delivery => how == 'delivery';
  bool get checksRx => role == TeamRole.owner || role == TeamRole.pharmacist;
  bool get swapWaiting => lines.any((l) => l.swapAsked);

  static OrgOrder? from(Object? raw) {
    if (raw is! Map || raw['id'] == null) return null;
    final p = raw['patient'] is Map ? raw['patient'] as Map : const {};
    ({String id, String name})? person(Object? x) =>
        x is Map && x['id'] != null ? (id: '${x['id']}', name: '${x['name'] ?? ''}') : null;
    return OrgOrder(
      id: '${raw['id']}',
      role: TeamRole.from(raw['role']) ?? TeamRole.counter,
      status: OrderStatus.from(raw['status']),
      how: '${raw['how'] ?? 'pickup'}',
      sentAt: _at(raw['sent_at']) ?? clock.now(),
      readyBy: _at(raw['ready_by']),
      patientName: '${p['name'] ?? ''}',
      patientAge: _int(p['age']),
      address: raw['address'] as String?,
      pincode: raw['pincode'] as String?,
      rider: person(raw['rider']),
      riders: [
        if (raw['riders'] case final List l)
          for (final r in l) ?person(r),
      ],
      declinedReason: raw['declined_reason'] as String?,
      declinedWords: raw['declined_words'] as String?,
      handedAt: _at(raw['handed_at']),
      lines: OrderLine.list(raw['lines']),
      totalPaise: _int(raw['total_paise']) ?? 0,
      rx: OrderRx.from(raw['prescription']),
    );
  }
}

@immutable
class H1Entry {
  const H1Entry({
    required this.at,
    required this.patient,
    required this.prescriber,
    required this.drug,
    this.registration,
    this.packs,
    this.batch,
  });
  final DateTime at;
  final String patient;
  final String prescriber;
  final String? registration;
  final String drug;
  final int? packs;
  final String? batch;

  static H1Entry? from(Object? raw) {
    if (raw is! Map || raw['drug'] is! String) return null;
    return H1Entry(
      at: _at(raw['handed_at']) ?? clock.now(),
      patient: '${raw['patient_name'] ?? ''}',
      prescriber: '${raw['prescriber_name'] ?? ''}',
      registration: raw['prescriber_registration'] as String?,
      drug: raw['drug'] as String,
      packs: _int(raw['packs']),
      batch: raw['batch'] as String?,
    );
  }
}

/// What the pharmacist sets on each line when checking (Q4).
typedef LineCheck = ({String id, bool have, int? packs, int? mrpPaise, int? pricePaise});

/// What the pharmacist keeps on each line when packing (Q5).
typedef LinePack = ({String id, String batch, String expiry, bool h1});

/// A swap as the pharmacist asks it (Q4 → M4).
typedef SwapAsk = ({
  String salt,
  String strength,
  String form,
  String name,
  String swapSalt,
  String swapStrength,
  String swapForm,
  int mrpPaise,
  int pricePaise,
});

abstract class OrdersService {
  // the patient
  Future<MAnswer<List<Pharmacy>>> pharmacies([String? query]);
  Future<MAnswer<String>> send(String prescription, String pharmacy, String how, {String? address, String? pincode});
  Future<MAnswer<List<PharmacyOrder>>> mine();
  Future<MAnswer<bool>> answerSwap(String line, bool yes);
  Future<MAnswer<bool>> cancel(String order);
  Future<MAnswer<String>> newCode(String order);

  // the pharmacy
  Future<MAnswer<OrgOrders>> orgOrders(String org);
  Future<MAnswer<OrgOrder>> order(String order);
  Future<MAnswer<bool>> accept(String order, List<LineCheck> lines, DateTime readyBy);
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]);
  Future<MAnswer<bool>> offerSwap(String line, SwapAsk ask);
  Future<MAnswer<bool>> ready(String order, List<LinePack> lines);
  Future<MAnswer<bool>> sendOut(String order, String rider);

  /// Handed: true; a wrong code: false with the tries left.
  Future<MAnswer<({bool handed, int triesLeft})>> handOver(String order, String code);
  Future<MAnswer<bool>> setDelivers(String org, bool on);
  Future<MAnswer<List<H1Entry>>> h1(String org);

  // ---- stock, lists and money (Q6, EXPIRY, PAI4, Q7)
  Future<MAnswer<StockView>> orgStock(String org);
  Future<MAnswer<StockBatch>> stockSave(String org, StockEdit e);
  Future<MAnswer<StockBatch>> stockMove(String stock, int packs, StockReason reason);
  Future<MAnswer<bool>> stockRemove(String stock);
  Future<MAnswer<StockList>> stockApprove(String org, String kind, String? distributor, List<StockLine> lines);
  Future<MAnswer<MoneyView>> orgMoney(String org);
}

class SupabaseOrdersService implements OrdersService {
  SupabaseOrdersService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      if (missing) return const MAnswer.no('off');
      // a field the server names: "field_invalid:address"
      return MAnswer.no(
        e.message == 'field_invalid' && (e.details ?? '') != '' ? 'field_invalid:${e.details}' : e.message,
      );
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<List<Pharmacy>>> pharmacies([String? query]) => _call('order_pharmacies', {
    'p_query': query,
  }, (raw) => raw is List ? [for (final p in raw) ?Pharmacy.from(p)] : null);

  @override
  Future<MAnswer<String>> send(String prescription, String pharmacy, String how, {String? address, String? pincode}) =>
      _call('send_order', {
        'p_prescription': prescription,
        'p_org': pharmacy,
        'p_how': how,
        'p_address': address,
        'p_pincode': pincode,
      }, (raw) => raw is Map && raw['id'] != null ? '${raw['id']}' : null);

  @override
  Future<MAnswer<List<PharmacyOrder>>> mine() =>
      _call('my_orders', null, (raw) => raw is List ? [for (final o in raw) ?PharmacyOrder.from(o)] : null);

  @override
  Future<MAnswer<bool>> answerSwap(String line, bool yes) =>
      _call('order_answer_swap', {'p_line': line, 'p_yes': yes}, (_) => true);

  @override
  Future<MAnswer<bool>> cancel(String order) => _call('cancel_order', {'p_order': order}, (_) => true);

  @override
  Future<MAnswer<String>> newCode(String order) =>
      _call('order_new_code', {'p_order': order}, (raw) => raw is String ? raw : null);

  @override
  Future<MAnswer<OrgOrders>> orgOrders(String org) => _call('org_orders', {'p_org': org}, OrgOrders.from);

  @override
  Future<MAnswer<OrgOrder>> order(String order) => _call('org_order', {'p_order': order}, OrgOrder.from);

  @override
  Future<MAnswer<bool>> accept(String order, List<LineCheck> lines, DateTime readyBy) => _call('order_accept', {
    'p_order': order,
    'p_lines': [
      for (final l in lines)
        {'id': l.id, 'have': l.have, 'packs': l.packs, 'mrp_paise': l.mrpPaise, 'price_paise': l.pricePaise},
    ],
    'p_ready_by': readyBy.toUtc().toIso8601String(),
  }, (_) => true);

  @override
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]) =>
      _call('order_decline', {'p_order': order, 'p_reason': reason, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<bool>> offerSwap(String line, SwapAsk a) => _call('order_offer_swap', {
    'p_line': line,
    'p_salt': a.salt,
    'p_strength': a.strength,
    'p_form': a.form,
    'p_name': a.name,
    'p_swap_salt': a.swapSalt,
    'p_swap_strength': a.swapStrength,
    'p_swap_form': a.swapForm,
    'p_mrp_paise': a.mrpPaise,
    'p_price_paise': a.pricePaise,
  }, (_) => true);

  @override
  Future<MAnswer<bool>> ready(String order, List<LinePack> lines) => _call('order_ready', {
    'p_order': order,
    'p_lines': [
      for (final l in lines) {'id': l.id, 'batch': l.batch, 'expiry': l.expiry, 'h1': l.h1},
    ],
  }, (_) => true);

  @override
  Future<MAnswer<bool>> sendOut(String order, String rider) =>
      _call('order_send_out', {'p_order': order, 'p_rider': rider}, (_) => true);

  @override
  Future<MAnswer<({bool handed, int triesLeft})>> handOver(String order, String code) =>
      _call('order_hand_over', {'p_order': order, 'p_code': code}, (raw) {
        if (raw is! Map) return null;
        return (handed: raw['handed'] == true, triesLeft: _int(raw['tries_left']) ?? 0);
      });

  @override
  Future<MAnswer<bool>> setDelivers(String org, bool on) =>
      _call('org_set_delivers', {'p_org': org, 'p_on': on}, (_) => true);

  @override
  Future<MAnswer<List<H1Entry>>> h1(String org) =>
      _call('org_h1_register', {'p_org': org}, (raw) => raw is List ? [for (final h in raw) ?H1Entry.from(h)] : null);

  @override
  Future<MAnswer<StockView>> orgStock(String org) => _call('org_stock', {'p_org': org}, (r) {
    return r is Map ? StockView.from(Map<String, dynamic>.from(r)) : null;
  });

  @override
  Future<MAnswer<StockBatch>> stockSave(String org, StockEdit e) => _call('stock_save', {
    'p_org': org,
    'p_id': e.id,
    'p_name': e.name,
    'p_batch': e.batch,
    'p_expiry': '${e.expiry.year}-${e.expiry.month.toString().padLeft(2, '0')}-01',
    'p_packs': e.packs,
    'p_mrp_paise': e.mrpPaise,
    'p_distributor': e.distributor,
    'p_reorder_at': e.reorderAt,
    'p_h1': e.h1,
  }, (r) => r is Map ? StockBatch.from(Map<String, dynamic>.from(r)) : null);

  @override
  Future<MAnswer<StockBatch>> stockMove(String stock, int packs, StockReason reason) => _call('stock_move', {
    'p_stock': stock,
    'p_packs': packs,
    'p_reason': reason.wire,
  }, (r) => r is Map ? StockBatch.from(Map<String, dynamic>.from(r)) : null);

  @override
  Future<MAnswer<bool>> stockRemove(String stock) => _call('stock_remove', {'p_stock': stock}, (_) => true);

  @override
  Future<MAnswer<StockList>> stockApprove(String org, String kind, String? distributor, List<StockLine> lines) =>
      _call('stock_approve', {
        'p_org': org,
        'p_kind': kind,
        'p_distributor': distributor,
        'p_lines': [for (final l in lines) l.json],
      }, (r) => r is Map ? StockList.from(Map<String, dynamic>.from(r)) : null);

  @override
  Future<MAnswer<MoneyView>> orgMoney(String org) =>
      _call('org_money', {'p_org': org}, (r) => r is Map ? MoneyView.from(Map<String, dynamic>.from(r)) : null);
}

final ordersServiceProvider = Provider<OrdersService>((ref) => SupabaseOrdersService(ref.watch(supabaseProvider)));

// --------------------------------------------------------------------------------------------------------- in memory

class _Rx {
  _Rx(this.id, this.doctor, this.forName, this.items, {this.forSelf = true, this.signed = true});
  final String id;
  final String doctor;
  final String forName;
  final bool forSelf;
  final bool signed;
  final List<RxItem> items;
}

class _Order {
  _Order(this.id, this.rx, this.org, this.how, this.lines, {this.address, this.pincode});
  final String id;
  final _Rx rx;
  final String org;
  final String how;
  final String? address;
  final String? pincode;
  final List<OrderLine> lines;
  OrderStatus status = OrderStatus.sent;
  DateTime sentAt = clock.now();
  DateTime? readyBy;
  String? declinedReason;
  String? declinedWords;
  String? code;
  int tries = 0;
  String? rider;
  DateTime? handedAt;
}

class _Stock {
  _Stock(this.id, this.org, this.name, this.batch, this.expiry, this.packs, this.since);
  final String id;
  final String org;
  String name;
  String batch;
  DateTime expiry;
  int packs;
  int? mrp;
  String? distributor;
  int? reorderAt;
  bool h1 = false;
  final DateTime since;
  final moves = <({int delta, StockReason reason, DateTime at})>[];
}

/// The orders as the server keeps them, in memory, with the server's own rules and refusal words: for the atlas, the
/// screen tests and the journeys. [role] is the pharmacy member signed in (the patient is always "you").
class MemoryOrdersService implements OrdersService {
  MemoryOrdersService({this.role = TeamRole.owner, this.me = 'me', this.offline = false});

  /// Shree Medical (delivers) and Jan Aushadhi Kendra in Ahmedabad; Kamla's prescription from Dr Asha Rao (ORS sachet,
  /// Azithral 500 tablet); and Shree Medical's orders in every state, for Q3–Q5.
  factory MemoryOrdersService.sample({TeamRole role = TeamRole.owner, String me = 'me'}) {
    final s = MemoryOrdersService(role: role, me: me);
    s.shops.addAll({
      'o-shree': (name: 'Shree Medical', city: 'Ahmedabad', delivers: true, paused: false),
      'o-jan': (name: 'Jan Aushadhi Kendra, Paldi', city: 'Ahmedabad', delivers: false, paused: false),
    });
    s.riders.addAll({'u-suresh': 'Suresh', 'u-arjun': 'Arjun'});
    const ors = RxItem(
      id: 'i-ors',
      name: 'ORS sachet',
      unit: 'sachet',
      morning: true,
      afternoon: true,
      night: true,
      days: 3,
    );
    const azi = RxItem(id: 'i-azi', name: 'Azithral 500 tablet', morning: true, food: 'after', days: 3);
    s.prescriptions['rx-kamla'] = _Rx('rx-kamla', 'Asha Rao', 'Kamla Sharma', [ors, azi]);
    // Shree Medical's day
    final now = clock.now();
    _Order order(String id, String name, List<RxItem> items, {String how = 'pickup', String? address}) {
      final rx = _Rx('rx-$id', 'Asha Rao', name, items);
      s.prescriptions[rx.id] = rx;
      final o = _Order(
        id,
        rx,
        'o-shree',
        how,
        [for (final (n, i) in items.indexed) OrderLine(id: '$id-l$n', itemId: i.id, name: i.name, noSwap: i.noSwap)],
        address: address,
        pincode: address == null ? null : '380009',
      );
      s.orders[id] = o;
      return o;
    }

    order('ord-ravi', 'Ravi Patel', [ors, azi]).sentAt = now.subtract(const Duration(minutes: 12));
    final meera = order('ord-meera', 'Meera Iyer', [
      const RxItem(id: 'i-dolo', name: 'Dolo 650 tablet', schedule: 'needed', whenNeeded: 'fever', days: 3),
      const RxItem(id: 'i-cet', name: 'Cetirizine 10 mg tablet', night: true, days: 5, noSwap: true),
    ]);
    meera
      ..sentAt = now.subtract(const Duration(minutes: 40))
      ..status = OrderStatus.accepted
      ..readyBy = now.add(const Duration(minutes: 50));
    meera.lines[0] = meera.lines[0]
        .copy(have: true, packs: 1, mrpPaise: 3200, pricePaise: 3000)
        .copy(
          swap: const OrderSwap(
            name: 'Calpol 650 tablet',
            salt: 'paracetamol',
            strength: '650 mg',
            form: 'tablet',
            mrpPaise: 3000,
            pricePaise: 2800,
            state: 'asked',
          ),
        );
    meera.lines[1] = meera.lines[1].copy(have: true, packs: 1, mrpPaise: 4500, pricePaise: 4500);
    final anil = order('ord-anil', 'Anil Shah', [azi]);
    anil
      ..sentAt = now.subtract(const Duration(hours: 1, minutes: 10))
      ..status = OrderStatus.ready
      ..readyBy = now.subtract(const Duration(minutes: 5))
      ..code = 'K7Q4MP';
    anil.lines[0] = anil.lines[0].copy(
      have: true,
      packs: 2,
      mrpPaise: 11900,
      pricePaise: 11000,
      batch: 'B23K9',
      expiry: DateTime(2027, 6),
      h1: true,
    );
    final kiran = order('ord-kiran', 'Kiran Desai', [ors], how: 'delivery', address: '12 Park Street, Navrangpura');
    kiran
      ..sentAt = now.subtract(const Duration(hours: 2))
      ..status = OrderStatus.out
      ..readyBy = now.subtract(const Duration(minutes: 30))
      ..rider = 'u-suresh'
      ..code = 'P3RW8D';
    kiran.lines[0] = kiran.lines[0].copy(
      have: true,
      packs: 3,
      mrpPaise: 2100,
      pricePaise: 2000,
      batch: 'OR771',
      expiry: DateTime(2028, 1),
    );
    final done = order('ord-done', 'Sunita Rao', [ors]);
    done
      ..sentAt = now.subtract(const Duration(hours: 5))
      ..status = OrderStatus.handedOver
      ..handedAt = now.subtract(const Duration(hours: 4));
    done.lines[0] = done.lines[0].copy(
      have: true,
      packs: 2,
      mrpPaise: 2100,
      pricePaise: 2000,
      batch: 'OR771',
      expiry: DateTime(2028, 1),
    );
    s.register.add(
      H1Entry(
        at: now.subtract(const Duration(days: 1)),
        patient: 'Anita Mehta',
        prescriber: 'Asha Rao',
        registration: 'Gujarat Medical Council G-24518',
        drug: 'Azithral 500 tablet',
        packs: 1,
        batch: 'B23K9',
      ),
    );
    s._sampleShelf();
    return s;
  }

  /// Shree Medical's shelf: Azithral running low (about 4 days at its own pace), ORS plenty, a Dolo batch within 90
  /// days, Cetirizine within 30, a Calpol batch past its last day; a reorder approved 3 days ago; and what patients paid
  /// in the weeks before (for Q7).
  void _sampleShelf() {
    final now = clock.now();
    final today = _today;
    DateTime month(int n) => DateTime(today.year, today.month + n);
    _Stock put(
      String id,
      String name,
      String batch,
      DateTime expiry,
      int packs,
      int mrp,
      String? dist, {
      int sold = 0,
    }) {
      final st = _Stock(id, 'o-shree', name, batch, expiry, packs, today.subtract(const Duration(days: 40)))
        ..mrp = mrp
        ..distributor = dist;
      // the sales of the last 4 weeks, spread over them, newest first; received before them all
      for (var k = 0; k < sold; k++) {
        st.moves.add((
          delta: -1,
          reason: k.isEven ? StockReason.sold : StockReason.order,
          at: now.subtract(Duration(hours: 1 + (k * 27 * 24) ~/ (sold < 2 ? 1 : sold - 1))),
        ));
      }
      st.moves.add((delta: packs + sold, reason: StockReason.received, at: now.subtract(const Duration(days: 40))));
      stock[id] = st;
      return st;
    }

    put('st-azi', 'Azithral 500 tablet', 'B23K9', DateTime(2027, 6), 6, 11900, 'Shah Pharma', sold: 28).h1 = true;
    put('st-ors', 'ORS sachet', 'OR771', DateTime(2028, 1), 40, 2100, 'Shah Pharma', sold: 56);
    put('st-dolo', 'Dolo 650 tablet', 'D650A', month(3), 12, 3200, 'Medplus Distributors', sold: 10);
    put('st-cet', 'Cetirizine 10 mg tablet', 'CZ10', month(1), 8, 4500, 'Medplus Distributors', sold: 4);
    put('st-cal', 'Calpol 650 tablet', 'CP12', month(0), 3, 3000, 'Medplus Distributors');
    lists.add(
      StockList(
        id: 'li-1',
        kind: 'reorder',
        distributor: 'Shah Pharma',
        lines: const [StockLine('ORS sachet', 30)],
        approvedAt: now.subtract(const Duration(days: 3)),
      ),
    );
    for (var w = 1; w < 8; w++) {
      for (var k = 0; k < 3 + (w * 5) % 7; k++) {
        paid.add((
          at: now.subtract(Duration(days: 7 * w, hours: k * 5)),
          how: k.isEven ? 'pickup' : 'delivery',
          paise: 18000 + ((w * 37 + k * 53) % 40) * 1000,
        ));
      }
    }
  }

  TeamRole role;
  String me;
  bool offline;
  int _n = 0;

  final shops = <String, ({String name, String? city, bool delivers, bool paused})>{};
  final riders = <String, String>{};
  final prescriptions = <String, _Rx>{};
  final orders = <String, _Order>{};
  final register = <H1Entry>[];
  final calls = <String>[];

  /// The shelf, the lists the owner approved, and what patients paid before these orders (for Q7).
  final stock = <String, _Stock>{};
  final lists = <StockList>[];
  final paid = <({DateTime at, String how, int paise})>[];

  DateTime get _today {
    final i = ist(clock.now());
    return DateTime(i.year, i.month, i.day);
  }

  /// The orders this phone's patient sent (the sample's others are other people's).
  final mineIds = <String>{};

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  /// A prescription for the patient's own V15 (the atlas and tests).
  void addPrescription(
    String id,
    String doctor,
    String forName,
    List<RxItem> items, {
    bool signed = true,
    bool forSelf = true,
  }) => prescriptions[id] = _Rx(id, doctor, forName, items, signed: signed, forSelf: forSelf);

  /// Kamla's own order from her prescription at [shop], moved to [status] as the pharmacy would have moved it (for the
  /// atlas's V15 states): checked with prices (the ORS missing when [missing]), a swap asked on the Azithral when
  /// [swap], packed with its code, on the way, handed over or declined.
  String patientOrder(
    OrderStatus status, {
    String shop = 'o-shree',
    bool swap = false,
    bool missing = false,
    String how = 'pickup',
  }) {
    final rx = prescriptions['rx-kamla']!;
    final id = 'ord-k${++_n}';
    final o = _Order(
      id,
      rx,
      shop,
      how,
      [for (final (n, i) in rx.items.indexed) OrderLine(id: '$id-l$n', itemId: i.id, name: i.name, noSwap: i.noSwap)],
      address: how == 'delivery' ? '12 Park Street, Navrangpura' : null,
      pincode: how == 'delivery' ? '380009' : null,
    );
    final now = clock.now();
    o
      ..status = status
      ..sentAt = now.subtract(const Duration(minutes: 25));
    if (status != OrderStatus.sent && status != OrderStatus.declined) {
      o.readyBy = now.add(const Duration(minutes: 40));
      o.lines[0] = missing
          ? o.lines[0].copy(have: false)
          : o.lines[0].copy(have: true, packs: 3, mrpPaise: 2100, pricePaise: 2000);
      o.lines[1] = o.lines[1].copy(have: true, packs: 1, mrpPaise: 11900, pricePaise: 11000);
      if (swap) {
        o.lines[1] = o.lines[1].copy(
          swap: const OrderSwap(
            name: 'Azee 500 tablet',
            salt: 'azithromycin',
            strength: '500 mg',
            form: 'tablet',
            mrpPaise: 7000,
            pricePaise: 6500,
            state: 'asked',
          ),
        );
      }
    }
    if (status == OrderStatus.ready || status == OrderStatus.out) {
      o.code = 'K7Q4MP';
    }
    if (status == OrderStatus.out) {
      o.rider = 'u-suresh';
    }
    if (status == OrderStatus.handedOver) {
      o.handedAt = now.subtract(const Duration(minutes: 5));
    }
    if (status == OrderStatus.declined) {
      o.declinedReason = 'not_in_stock';
    }
    orders[id] = o;
    mineIds.add(id);
    return id;
  }

  bool get _checks => role == TeamRole.owner || role == TeamRole.pharmacist;
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  String _code() {
    final r = clock.now().microsecondsSinceEpoch + _n++ * 7919;
    return [for (var i = 0; i < 6; i++) _alphabet[(r ~/ (i + 1) * 31 + i * 13) % 32]].join();
  }

  /// Each line's price times its packs: the MRP and the price are per pack, as printed (PO-13).
  int _total(_Order o) =>
      o.lines.where((l) => l.have == true).fold(0, (s, l) => s + (l.givenPrice ?? 0) * (l.packs ?? 0));

  PharmacyOrder _mine(_Order o) {
    final sh = shops[o.org]!;
    return PharmacyOrder(
      id: o.id,
      prescriptionId: o.rx.id,
      status: o.status,
      how: o.how,
      address: o.address,
      pincode: o.pincode,
      readyBy: o.readyBy,
      declinedReason: o.declinedReason,
      declinedWords: o.declinedWords,
      code: o.status == OrderStatus.ready || o.status == OrderStatus.out ? o.code : null,
      codeLocked: (o.status == OrderStatus.ready || o.status == OrderStatus.out) && o.tries >= 5,
      sentAt: o.sentAt,
      handedAt: o.handedAt,
      pharmacy: Pharmacy(id: o.org, name: sh.name, city: sh.city, delivers: sh.delivers),
      forName: o.rx.forName,
      forSelf: o.rx.forSelf,
      doctor: o.rx.doctor,
      lines: List.of(o.lines),
      totalPaise: _total(o),
    );
  }

  @override
  Future<MAnswer<List<Pharmacy>>> pharmacies([String? query]) => _step('order_pharmacies', () {
    final q = query?.trim().toLowerCase() ?? '';
    final out = [
      for (final MapEntry(:key, :value) in shops.entries)
        if (!value.paused &&
            (q.isEmpty || value.name.toLowerCase().contains(q) || (value.city ?? '').toLowerCase().contains(q)))
          Pharmacy(id: key, name: value.name, city: value.city, delivers: value.delivers),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return MAnswer.ok(out);
  });

  @override
  Future<MAnswer<String>> send(
    String prescription,
    String pharmacy,
    String how, {
    String? address,
    String? pincode,
  }) => _step('send_order', () {
    final rx = prescriptions[prescription];
    if (rx == null) return const MAnswer.no('not_found');
    if (!rx.signed) return const MAnswer.no('not_signed');
    final sh = shops[pharmacy];
    if (sh == null) return const MAnswer.no('pharmacy_unavailable');
    if (sh.paused) return const MAnswer.no('pharmacy_paused');
    final addr = address?.trim().replaceAll(RegExp(r'\s+'), ' ');
    final pin = pincode?.replaceAll(RegExp(r'\s'), '');
    if (how == 'delivery') {
      if (!sh.delivers) return const MAnswer.no('no_delivery');
      if (addr == null || addr.length < 10 || addr.length > 200) return const MAnswer.no('field_invalid:address');
      if (pin == null || !RegExp(r'^[1-9][0-9]{5}$').hasMatch(pin)) return const MAnswer.no('field_invalid:pincode');
    }
    if (orders.values.any((o) => o.rx.id == rx.id && o.status.live)) return const MAnswer.no('already_sent');
    final id = 'ord-${++_n}';
    mineIds.add(id);
    orders[id] = _Order(
      id,
      rx,
      pharmacy,
      how,
      [for (final (n, i) in rx.items.indexed) OrderLine(id: '$id-l$n', itemId: i.id, name: i.name, noSwap: i.noSwap)],
      address: how == 'delivery' ? addr : null,
      pincode: how == 'delivery' ? pin : null,
    );
    return MAnswer.ok(id);
  });

  @override
  Future<MAnswer<List<PharmacyOrder>>> mine() => _step('my_orders', () {
    final mine = [for (final id in mineIds) ?orders[id]].map(_mine).toList()
      ..sort((a, b) => (a.status.live == b.status.live) ? b.sentAt.compareTo(a.sentAt) : (a.status.live ? -1 : 1));
    return MAnswer.ok(mine);
  });

  _Order? _patients(String order) => mineIds.contains(order) ? orders[order] : null;

  @override
  Future<MAnswer<bool>> answerSwap(String line, bool yes) => _step('order_answer_swap', () {
    final o = orders.values.where((x) => x.lines.any((l) => l.id == line)).firstOrNull;
    if (o == null || _patients(o.id) == null) return const MAnswer.no('not_found');
    final at = o.lines.indexWhere((l) => l.id == line);
    final l = o.lines[at];
    if (o.status != OrderStatus.accepted || !l.swapAsked) return const MAnswer.no('nothing_asked');
    o.lines[at] = l.copy(
      swap: OrderSwap(
        name: l.swap!.name,
        salt: l.swap!.salt,
        strength: l.swap!.strength,
        form: l.swap!.form,
        mrpPaise: l.swap!.mrpPaise,
        pricePaise: l.swap!.pricePaise,
        state: yes ? 'yes' : 'no',
      ),
    );
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> cancel(String order) => _step('cancel_order', () {
    final o = _patients(order);
    if (o == null) return const MAnswer.no('not_found');
    if (!{OrderStatus.sent, OrderStatus.accepted, OrderStatus.ready}.contains(o.status)) {
      return const MAnswer.no('too_late');
    }
    o
      ..status = OrderStatus.cancelled
      ..code = null;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<String>> newCode(String order) => _step('order_new_code', () {
    final o = _patients(order);
    if (o == null) return const MAnswer.no('not_found');
    if (o.status != OrderStatus.ready && o.status != OrderStatus.out) return const MAnswer.no('not_ready');
    o
      ..code = _code()
      ..tries = 0;
    return MAnswer.ok(o.code!);
  });

  _Order? _org(String order) => orders[order];

  @override
  Future<MAnswer<OrgOrders>> orgOrders(String org) => _step('org_orders', () {
    final sh = shops[org];
    if (sh == null) return const MAnswer.no('not_in_org');
    final rows =
        [
          for (final o in orders.values)
            if (o.org == org &&
                (role != TeamRole.delivery ||
                    (o.rider == me && (o.status == OrderStatus.out || o.status == OrderStatus.handedOver))))
              OrgOrderRow(
                id: o.id,
                status: o.status,
                how: o.how,
                sentAt: o.sentAt,
                readyBy: o.readyBy,
                forName: o.rx.forName.split(' ').first,
                lines: o.lines.length,
                swapsWaiting: o.lines.where((l) => l.swapAsked).length,
                address: role == TeamRole.delivery || o.status == OrderStatus.out ? o.address : null,
                pincode: role == TeamRole.delivery || o.status == OrderStatus.out ? o.pincode : null,
                rider: riders[o.rider],
                handedAt: o.handedAt,
                totalPaise: o.status == OrderStatus.sent || !o.status.live && o.status != OrderStatus.handedOver
                    ? null
                    : _total(o),
              ),
        ]..sort((a, b) {
          final closedA = !a.status.live, closedB = !b.status.live;
          if (closedA != closedB) return closedA ? 1 : -1;
          if (a.readyBy == null && b.readyBy != null) return -1;
          if (b.readyBy == null && a.readyBy != null) return 1;
          final c = (a.readyBy ?? a.sentAt).compareTo(b.readyBy ?? b.sentAt);
          return c != 0 ? c : a.sentAt.compareTo(b.sentAt);
        });
    return MAnswer.ok(OrgOrders(role: role, paused: sh.paused, delivers: sh.delivers, orders: rows));
  });

  @override
  Future<MAnswer<OrgOrder>> order(String order) => _step('org_order', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (role == TeamRole.delivery) return const MAnswer.no('not_your_part');
    return MAnswer.ok(
      OrgOrder(
        id: o.id,
        role: role,
        status: o.status,
        how: o.how,
        sentAt: o.sentAt,
        readyBy: o.readyBy,
        patientName: o.rx.forName,
        address: o.how == 'delivery' ? o.address : null,
        pincode: o.pincode,
        rider: o.rider == null ? null : (id: o.rider!, name: riders[o.rider] ?? ''),
        riders: [for (final MapEntry(:key, :value) in riders.entries) (id: key, name: value)],
        declinedReason: o.declinedReason,
        declinedWords: o.declinedWords,
        handedAt: o.handedAt,
        lines: List.of(o.lines),
        totalPaise: _total(o),
        rx: _checks
            ? OrderRx(
                signedAt: o.sentAt.subtract(const Duration(minutes: 30)),
                doctor: o.rx.doctor,
                speciality: 'General physician',
                council: 'Gujarat Medical Council',
                registration: 'G-24518',
                items: o.rx.items,
              )
            : null,
      ),
    );
  });

  @override
  Future<MAnswer<bool>> accept(String order, List<LineCheck> lines, DateTime readyBy) => _step('order_accept', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (!_checks) return const MAnswer.no('not_your_part');
    if (o.status != OrderStatus.sent && o.status != OrderStatus.accepted) return const MAnswer.no('not_open');
    final now = clock.now();
    if (!readyBy.isAfter(now) || readyBy.isAfter(now.add(const Duration(days: 3)))) {
      return const MAnswer.no('field_invalid:ready_by');
    }
    final next = <OrderLine>[];
    for (final l in o.lines) {
      final c = lines.where((x) => x.id == l.id).firstOrNull;
      if (c == null) return const MAnswer.no('field_invalid:line');
      if (c.have) {
        if (c.packs == null || c.packs! < 1 || c.packs! > 50) return const MAnswer.no('field_invalid:packs');
        if (c.mrpPaise == null || c.mrpPaise! < 1) return const MAnswer.no('field_invalid:mrp');
        if (c.pricePaise == null || c.pricePaise! > c.mrpPaise!) return const MAnswer.no('above_mrp');
      }
      next.add(
        c.have
            ? l.copy(have: true, packs: c.packs, mrpPaise: c.mrpPaise, pricePaise: c.pricePaise)
            : l.copy(have: false),
      );
    }
    if (!next.any((l) => l.have == true)) return const MAnswer.no('nothing_to_give');
    o.lines
      ..clear()
      ..addAll(next);
    o
      ..status = OrderStatus.accepted
      ..readyBy = readyBy;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]) => _step('order_decline', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (!_checks) return const MAnswer.no('not_your_part');
    final w = words?.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (!const ['schedule_x', 'not_in_stock', 'prescription_unclear', 'other'].contains(reason)) {
      return const MAnswer.no('field_invalid:reason');
    }
    if (reason == 'other' && (w == null || w.isEmpty)) return const MAnswer.no('field_invalid:words');
    if (w != null && w.isNotEmpty && (w.length < 2 || w.length > 300)) return const MAnswer.no('field_invalid:words');
    if (o.status != OrderStatus.sent && o.status != OrderStatus.accepted) return const MAnswer.no('not_open');
    o
      ..status = OrderStatus.declined
      ..declinedReason = reason
      ..declinedWords = (w?.isEmpty ?? true) ? null : w
      ..code = null;
    return const MAnswer.ok(true);
  });

  static String _plain(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');

  @override
  Future<MAnswer<bool>> offerSwap(String line, SwapAsk a) => _step('order_offer_swap', () {
    final o = orders.values.where((x) => x.lines.any((l) => l.id == line)).firstOrNull;
    if (o == null) return const MAnswer.no('not_found');
    if (!_checks) return const MAnswer.no('not_your_part');
    if (o.status != OrderStatus.accepted) return const MAnswer.no('not_open');
    final at = o.lines.indexWhere((l) => l.id == line);
    final l = o.lines[at];
    if (l.noSwap) return const MAnswer.no('no_swap');
    if (l.have != true) return const MAnswer.no('field_invalid:line');
    if (l.swap?.state == 'asked' || l.swap?.state == 'yes') return const MAnswer.no('already_asked');
    final name = a.name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2 || name.length > 80 || _plain(name) == _plain(l.name)) {
      return const MAnswer.no('field_invalid:name');
    }
    if (a.salt.trim().isEmpty || a.strength.trim().isEmpty || a.form.trim().isEmpty) {
      return const MAnswer.no('field_invalid:salt');
    }
    if (_plain(a.salt) != _plain(a.swapSalt) ||
        _plain(a.strength) != _plain(a.swapStrength) ||
        _plain(a.form) != _plain(a.swapForm)) {
      return const MAnswer.no('swap_not_same');
    }
    if (a.mrpPaise < 1) return const MAnswer.no('field_invalid:mrp');
    if (a.pricePaise < 0 || a.pricePaise > a.mrpPaise) return const MAnswer.no('above_mrp');
    o.lines[at] = l.copy(
      swap: OrderSwap(
        name: name,
        salt: a.salt.trim(),
        strength: a.strength.trim(),
        form: a.form.trim(),
        mrpPaise: a.mrpPaise,
        pricePaise: a.pricePaise,
        state: 'asked',
      ),
    );
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> ready(String order, List<LinePack> lines) => _step('order_ready', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (!_checks) return const MAnswer.no('not_your_part');
    if (o.status != OrderStatus.accepted) return const MAnswer.no('not_open');
    if (o.lines.any((l) => l.swapAsked)) return const MAnswer.no('swap_waiting');
    final now = clock.now();
    final next = <OrderLine>[];
    for (final l in o.lines) {
      if (l.have != true) {
        next.add(l);
        continue;
      }
      final p = lines.where((x) => x.id == l.id).firstOrNull;
      if (p == null || !RegExp(r'^[A-Za-z0-9/ .-]{2,30}$').hasMatch(p.batch.trim())) {
        return const MAnswer.no('field_invalid:batch');
      }
      final m = RegExp(r'^(20[0-9]{2})-(0[1-9]|1[0-2])$').firstMatch(p.expiry);
      if (m == null) return const MAnswer.no('field_invalid:expiry');
      final e = DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!));
      if (!e.isAfter(DateTime(now.year, now.month))) return const MAnswer.no('expired');
      next.add(l.copy(batch: p.batch.trim(), expiry: e, h1: p.h1));
    }
    o.lines
      ..clear()
      ..addAll(next);
    o
      ..status = OrderStatus.ready
      ..code = _code()
      ..tries = 0;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> sendOut(String order, String rider) => _step('order_send_out', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (role == TeamRole.delivery) return const MAnswer.no('not_your_part');
    if (o.status != OrderStatus.ready || o.how != 'delivery') return const MAnswer.no('not_open');
    if (!riders.containsKey(rider)) return const MAnswer.no('not_a_rider');
    o
      ..status = OrderStatus.out
      ..rider = rider;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<({bool handed, int triesLeft})>> handOver(String order, String code) => _step('order_hand_over', () {
    final o = _org(order);
    if (o == null) return const MAnswer.no('not_found');
    if (o.status == OrderStatus.ready && o.how == 'pickup') {
      if (role == TeamRole.delivery) return const MAnswer.no('not_your_part');
    } else if (o.status == OrderStatus.out) {
      if (!(_checks || (role == TeamRole.delivery && o.rider == me))) return const MAnswer.no('not_your_part');
    } else {
      return const MAnswer.no('not_open');
    }
    if (o.tries >= 5) return const MAnswer.no('code_locked');
    final typed = code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (o.code == null || typed != o.code) {
      o.tries++;
      return MAnswer.ok((handed: false, triesLeft: 5 - o.tries));
    }
    o
      ..status = OrderStatus.handedOver
      ..handedAt = clock.now()
      ..code = null;
    for (final l in o.lines.where((l) => l.have == true && l.h1)) {
      register.insert(
        0,
        H1Entry(
          at: clock.now(),
          patient: o.rx.forName,
          prescriber: o.rx.doctor,
          registration: 'Gujarat Medical Council G-24518',
          drug: l.given,
          packs: l.packs,
          batch: l.batch,
        ),
      );
    }
    // the packs come off the batch of the same name and batch, never below none (PS-04)
    for (final l in o.lines.where((l) => l.have == true && l.packs != null && l.batch != null)) {
      final st = stock.values
          .where((x) => x.org == o.org && stockKey(x.name) == stockKey(l.given) && x.batch == l.batch!.toUpperCase())
          .firstOrNull;
      if (st == null) continue;
      final take = st.packs < l.packs! ? st.packs : l.packs!;
      if (take > 0) {
        st.packs -= take;
        st.moves.insert(0, (delta: -take, reason: StockReason.order, at: clock.now()));
      }
    }
    return const MAnswer.ok((handed: true, triesLeft: 5));
  });

  @override
  Future<MAnswer<bool>> setDelivers(String org, bool on) => _step('org_set_delivers', () {
    final sh = shops[org];
    if (sh == null) return const MAnswer.no('not_in_org');
    if (role != TeamRole.owner) return const MAnswer.no('owner_only');
    shops[org] = (name: sh.name, city: sh.city, delivers: on, paused: sh.paused);
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<List<H1Entry>>> h1(String org) => _step('org_h1_register', () {
    if (!shops.containsKey(org)) return const MAnswer.no('not_in_org');
    if (!_checks) return const MAnswer.no('not_your_part');
    return MAnswer.ok(List.of(register));
  });

  // ---- stock, lists and money: the server's own rules (PS-01 … PS-09)

  String? _stockPart(String org) {
    if (!shops.containsKey(org)) return 'not_in_org';
    if (role == TeamRole.delivery) return 'not_your_part';
    return null;
  }

  StockBatch _batch(_Stock st) {
    final from = clock.now().subtract(const Duration(days: StockRules.window));
    return StockBatch(
      id: st.id,
      name: st.name,
      batch: st.batch,
      expiry: st.expiry,
      packs: st.packs,
      mrpPaise: st.mrp,
      distributor: st.distributor,
      reorderAt: st.reorderAt,
      h1: st.h1,
      since: st.since,
      sold28: st.moves
          .where((m) => (m.reason == StockReason.sold || m.reason == StockReason.order) && m.at.isAfter(from))
          .fold(0, (n, m) => n - m.delta),
      moves: [for (final m in st.moves.take(20)) StockMove(delta: m.delta, reason: m.reason, at: m.at)],
    );
  }

  @override
  Future<MAnswer<StockView>> orgStock(String org) => _step('org_stock', () {
    if (_stockPart(org) case final no?) return MAnswer.no(no);
    final rows = [...stock.values.where((x) => x.org == org)]
      ..sort((a, b) {
        final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return n != 0 ? n : a.expiry.compareTo(b.expiry);
      });
    final waiting = <String, int>{};
    for (final o in orders.values.where(
      (o) =>
          o.org == org &&
          (o.status == OrderStatus.accepted || o.status == OrderStatus.ready || o.status == OrderStatus.out),
    )) {
      for (final l in o.lines.where((l) => l.have == true && l.packs != null)) {
        waiting.update(stockKey(l.given), (n) => n + l.packs!, ifAbsent: () => l.packs!);
      }
    }
    return MAnswer.ok(
      StockView(
        today: _today,
        role: role,
        rows: [for (final st in rows) _batch(st)],
        waiting: waiting,
        lists: [...lists]..sort((a, b) => b.approvedAt.compareTo(a.approvedAt)),
      ),
    );
  });

  @override
  Future<MAnswer<StockBatch>> stockSave(String org, StockEdit e) => _step('stock_save', () {
    if (_stockPart(org) case final no?) return MAnswer.no(no);
    if (role == TeamRole.counter) return const MAnswer.no('not_your_part');
    final name = e.name.trim();
    final batch = e.batch.trim().toUpperCase();
    final expiry = DateTime(e.expiry.year, e.expiry.month);
    if (name.length < 2 || name.length > 80) return const MAnswer.no('name_needed');
    if (!RegExp(r'^[A-Z0-9/ .-]{2,30}$').hasMatch(batch)) return const MAnswer.no('batch_needed');
    if (e.packs < 0 || e.packs > 100000) return const MAnswer.no('packs_needed');
    if (e.mrpPaise != null && (e.mrpPaise! < 1 || e.mrpPaise! > 10000000)) return const MAnswer.no('mrp_wrong');
    if (e.reorderAt != null && (e.reorderAt! < 0 || e.reorderAt! > 100000)) return const MAnswer.no('reorder_wrong');
    final dist = (e.distributor ?? '').trim().isEmpty ? null : e.distributor!.trim();
    bool same(_Stock x) => x.org == org && stockKey(x.name) == stockKey(name) && x.batch == batch && x.id != e.id;
    if (stock.values.any(same)) return const MAnswer.no('stock_exists');
    _Stock st;
    if (e.id == null) {
      final t = _today;
      if (!expiry.isAfter(DateTime(t.year, t.month))) return const MAnswer.no('expired');
      st = _Stock('st-${++_n}', org, name, batch, expiry, e.packs, t);
      if (e.packs > 0) st.moves.add((delta: e.packs, reason: StockReason.received, at: clock.now()));
      stock[st.id] = st;
    } else {
      final got = stock[e.id];
      if (got == null || got.org != org) return const MAnswer.no('not_found');
      st = got;
      final old = st.packs;
      if (e.packs != old) st.moves.insert(0, (delta: e.packs - old, reason: StockReason.counted, at: clock.now()));
      st
        ..name = name
        ..batch = batch
        ..expiry = expiry
        ..packs = e.packs;
    }
    st
      ..mrp = e.mrpPaise
      ..distributor = dist
      ..reorderAt = e.reorderAt
      ..h1 = e.h1;
    return MAnswer.ok(_batch(st));
  });

  @override
  Future<MAnswer<StockBatch>> stockMove(String id, int packs, StockReason reason) => _step('stock_move', () {
    final st = stock[id];
    if (st == null) return const MAnswer.no('not_found');
    if (_stockPart(st.org) case final no?) return MAnswer.no(no);
    if (reason == StockReason.order || reason == StockReason.counted) return const MAnswer.no('reason_wrong');
    if (role == TeamRole.counter && reason != StockReason.sold) return const MAnswer.no('not_your_part');
    if (packs < 1 || packs > 10000) return const MAnswer.no('packs_needed');
    final d = reason == StockReason.received ? packs : -packs;
    if (st.packs + d < 0) return const MAnswer.no('not_enough');
    st.packs += d;
    st.moves.insert(0, (delta: d, reason: reason, at: clock.now()));
    return MAnswer.ok(_batch(st));
  });

  @override
  Future<MAnswer<bool>> stockRemove(String id) => _step('stock_remove', () {
    final st = stock[id];
    if (st == null) return const MAnswer.no('not_found');
    if (_stockPart(st.org) case final no?) return MAnswer.no(no);
    if (role == TeamRole.counter) return const MAnswer.no('not_your_part');
    stock.remove(id);
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<StockList>> stockApprove(String org, String kind, String? distributor, List<StockLine> lines) =>
      _step('stock_approve', () {
        if (_stockPart(org) case final no?) return MAnswer.no(no);
        if (role != TeamRole.owner) return const MAnswer.no('owner_only');
        if (kind != 'reorder' && kind != 'return') return const MAnswer.no('kind_wrong');
        if (lines.isEmpty || lines.length > 50) return const MAnswer.no('lines_needed');
        final kept = <StockLine>[];
        for (final l in lines) {
          final b = l.batch?.trim().toUpperCase();
          if (l.name.trim().length < 2 ||
              l.name.trim().length > 80 ||
              l.packs < 1 ||
              l.packs > 100000 ||
              (kind == 'return' && (b == null || !RegExp(r'^[A-Z0-9/ .-]{2,30}$').hasMatch(b)))) {
            return const MAnswer.no('lines_needed');
          }
          kept.add(StockLine(l.name.trim(), l.packs, batch: kind == 'return' ? b : null));
        }
        final d = (distributor ?? '').trim();
        final x = StockList(
          id: 'li-${++_n}',
          kind: kind,
          distributor: d.isEmpty ? null : d,
          lines: kept,
          approvedAt: clock.now(),
        );
        lists.add(x);
        return MAnswer.ok(x);
      });

  @override
  Future<MAnswer<MoneyView>> orgMoney(String org) => _step('org_money', () {
    if (!shops.containsKey(org)) return const MAnswer.no('not_in_org');
    if (role != TeamRole.owner) return const MAnswer.no('owner_only');
    final today = _today;
    final monday = today.subtract(Duration(days: today.weekday - 1));
    DateTime day(DateTime t) {
      final i = ist(t);
      return DateTime(i.year, i.month, i.day);
    }

    final all = [
      ...paid,
      for (final o in orders.values.where((o) => o.org == org && o.status == OrderStatus.handedOver))
        (at: o.handedAt ?? clock.now(), how: o.how, paise: _total(o)),
    ];
    return MAnswer.ok(
      MoneyView(
        today: today,
        weeks: [
          for (var w = 0; w < 8; w++)
            () {
              final from = DateTime(monday.year, monday.month, monday.day - 7 * w);
              final to = DateTime(from.year, from.month, from.day + 7);
              final inWeek = all.where((x) => !day(x.at).isBefore(from) && day(x.at).isBefore(to)).toList();
              return MoneyWeek(
                from: from,
                orders: inWeek.length,
                pickup: inWeek.where((x) => x.how == 'pickup').length,
                delivery: inWeek.where((x) => x.how == 'delivery').length,
                paidPaise: inWeek.fold(0, (n, x) => n + x.paise),
              );
            }(),
        ],
      ),
    );
  });
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));
DateTime? _at(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
