// A pharmacy's stock, its expiry radar, reorder and return drafts, and its money (deep 14: Q6, EXPIRY, PAI4, Q7), as
// `20261224160000_pharmacy_stock` keeps them (deployed 2026-12-24, PS-01–PS-09). The server keeps the facts (each batch
// as printed, every move, the packs promised in open orders, the lists the owner approved, what patients paid by week);
// the guesses are worked out here, from this shop's own sales only, and said as guesses. Nothing here goes to a
// distributor: a list is a draft until the owner approves it, and the owner's phone sends it.

import 'package:flutter/foundation.dart';

import '../book/book.dart' show BookCopy;
import 'orders.dart' show rupees;
import 'partners.dart' show TeamRole;

/// The rules of the guess, in one place (and the words that explain it read these).
abstract final class StockRules {
  /// Sales are read from the last 28 days.
  static const window = 28;

  /// No guess until a medicine has been in stock a week and 3 packs have gone.
  static const minDays = 7;
  static const minSold = 3;

  /// "Running low" at a week left, or at the owner's own line.
  static const lowDays = 7;

  /// A reorder draft covers two weeks of this shop's own sales.
  static const cover = 14;

  /// The expiry radar's two lines.
  static const soon = 30;
  static const later = 90;
}

enum StockReason {
  received,
  sold,
  order,
  returned,
  damaged,
  counted;

  static StockReason from(Object? v) => switch (v) {
    'received' => received,
    'sold' => sold,
    'order' => order,
    'returned' => returned,
    'damaged' => damaged,
    _ => counted,
  };

  String get wire => switch (this) {
    order => 'order',
    _ => name,
  };
}

@immutable
class StockMove {
  const StockMove({required this.delta, required this.reason, required this.at});
  final int delta;
  final StockReason reason;
  final DateTime at;

  factory StockMove.from(Map<String, dynamic> j) => StockMove(
    delta: _int(j['delta']) ?? 0,
    reason: StockReason.from(j['reason']),
    at: _at(j['at']) ?? DateTime(2000),
  );
}

/// One batch on the shelf, as printed on its pack.
@immutable
class StockBatch {
  const StockBatch({
    required this.id,
    required this.name,
    required this.batch,
    required this.expiry,
    required this.packs,
    required this.since,
    this.mrpPaise,
    this.distributor,
    this.reorderAt,
    this.h1 = false,
    this.sold28 = 0,
    this.moves = const [],
  });

  final String id;
  final String name;
  final String batch;

  /// The month printed, as its first day.
  final DateTime expiry;
  final int packs;
  final int? mrpPaise;
  final String? distributor;
  final int? reorderAt;
  final bool h1;

  /// The day it went into stock (India's day).
  final DateTime since;

  /// Packs gone in the last 28 days: sold at the counter and handed over in orders.
  final int sold28;
  final List<StockMove> moves;

  String get key => stockKey(name);

  /// The last day it can go out: orders refuse a pack in its expiry month, so the day before that month begins.
  DateTime get lastDay => DateTime(expiry.year, expiry.month, 0);

  /// Days from [today] to [lastDay]; below 0 once it can't go out any more.
  int daysLeft(DateTime today) => DateTime(
    lastDay.year,
    lastDay.month,
    lastDay.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;

  bool gone(DateTime today) => daysLeft(today) < 0;

  factory StockBatch.from(Map<String, dynamic> j) => StockBatch(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    batch: '${j['batch'] ?? ''}',
    expiry: _day(j['expiry']) ?? DateTime(2000),
    packs: _int(j['packs']) ?? 0,
    mrpPaise: _int(j['mrp_paise']),
    distributor: j['distributor'] as String?,
    reorderAt: _int(j['reorder_at']),
    h1: j['h1'] == true,
    since: _day(j['since']) ?? DateTime(2000),
    sold28: _int(j['sold_28']) ?? 0,
    moves: [for (final m in (j['moves'] as List? ?? const [])) StockMove.from(Map<String, dynamic>.from(m as Map))],
  );
}

/// A line of a reorder or return list: a medicine's name, how many packs, and the batch for a return.
@immutable
class StockLine {
  const StockLine(this.name, this.packs, {this.batch});
  final String name;
  final int packs;
  final String? batch;

  Map<String, Object?> get json => {'name': name, 'packs': packs, 'batch': ?batch};

  factory StockLine.from(Map<String, dynamic> j) =>
      StockLine('${j['name'] ?? ''}', _int(j['packs']) ?? 0, batch: j['batch'] as String?);

  @override
  bool operator ==(Object other) =>
      other is StockLine && other.name == name && other.packs == packs && other.batch == batch;

  @override
  int get hashCode => Object.hash(name, packs, batch);
}

/// A list the owner approved (the owner's phone sent it on).
@immutable
class StockList {
  const StockList({
    required this.id,
    required this.kind,
    required this.lines,
    required this.approvedAt,
    this.distributor,
  });
  final String id;

  /// 'reorder' or 'return'.
  final String kind;
  final String? distributor;
  final List<StockLine> lines;
  final DateTime approvedAt;

  factory StockList.from(Map<String, dynamic> j) => StockList(
    id: '${j['id']}',
    kind: '${j['kind'] ?? 'reorder'}',
    distributor: j['distributor'] as String?,
    lines: [for (final l in (j['lines'] as List? ?? const [])) StockLine.from(Map<String, dynamic>.from(l as Map))],
    approvedAt: _at(j['approved_at']) ?? DateTime(2000),
  );
}

/// `org_stock`: every batch, the packs promised in open orders by medicine, the lists approved, and who is reading.
@immutable
class StockView {
  const StockView({
    required this.today,
    required this.role,
    this.rows = const [],
    this.waiting = const {},
    this.lists = const [],
  });

  final DateTime today;
  final TeamRole role;
  final List<StockBatch> rows;
  final Map<String, int> waiting;
  final List<StockList> lists;

  bool get keeps => role == TeamRole.owner || role == TeamRole.pharmacist;

  factory StockView.from(Map<String, dynamic> j) => StockView(
    today: _day(j['today']) ?? DateTime(2000),
    role: TeamRole.from(j['role']) ?? TeamRole.counter,
    rows: [for (final r in (j['rows'] as List? ?? const [])) StockBatch.from(Map<String, dynamic>.from(r as Map))],
    waiting: {for (final w in (j['waiting'] as List? ?? const [])) '${(w as Map)['key']}': _int(w['packs']) ?? 0},
    lists: [for (final l in (j['lists'] as List? ?? const [])) StockList.from(Map<String, dynamic>.from(l as Map))],
  );
}

/// A medicine's name as a key: case, spaces and dots don't count (the server's `stock_key`).
String stockKey(String name) => name.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');

/// One medicine across its batches, with the guess when there's enough to make one.
@immutable
class StockMedicine {
  const StockMedicine({
    required this.key,
    required this.name,
    required this.batches,
    required this.packs,
    required this.waiting,
    required this.sold,
    this.past = 0,
    required this.days,
    this.reorderAt,
    this.distributor,
  });

  final String key;
  final String name;

  /// Its batches, the first to expire first (first-expiry-first-out).
  final List<StockBatch> batches;

  /// Packs that can still go out (batches past their last day don't count).
  final int packs;

  /// Packs already promised in open orders.
  final int waiting;

  /// Packs still on the shelf from batches past their last day (they can't go out).
  final int past;

  /// Packs gone in the last 28 days, and over how many days that was (at most 28; fewer when it came in later).
  final int sold;
  final int days;
  final int? reorderAt;
  final String? distributor;

  /// Free on the shelf once the open orders go out; below 0 means more promised than kept.
  int get free => packs - waiting;

  /// Packs a day, from this shop's own sales; null until there's enough to say.
  double? get perDay => days >= StockRules.minDays && sold >= StockRules.minSold ? sold / days : null;

  /// About how many days until it runs out at that pace; null when there's no guess.
  int? get daysLeft {
    final r = perDay;
    if (r == null) return null;
    return free <= 0 ? 0 : (free / r).floor();
  }

  bool get belowLine => reorderAt != null && free <= reorderAt!;

  bool get low => (daysLeft != null && daysLeft! <= StockRules.lowDays) || belowLine || (free <= 0 && sold > 0);

  /// Two weeks of its own sales, less what's free; null without a guess (the owner types it then).
  int? get suggested {
    final r = perDay;
    if (r == null) return null;
    final need = (r * StockRules.cover).ceil() - (free > 0 ? free : 0);
    return need < 1 ? 1 : need;
  }

  /// The batch to sell first: the one that can still go out and runs out of date soonest.
  StockBatch? firstOut(DateTime today) =>
      batches.where((b) => b.packs > 0 && !b.gone(today)).fold<StockBatch?>(null, (a, b) => a ?? b);
}

/// Every medicine in [v], running low first, then by name.
List<StockMedicine> medicinesOf(StockView v) {
  final by = <String, List<StockBatch>>{};
  for (final r in v.rows) {
    by.putIfAbsent(r.key, () => []).add(r);
  }
  final out = [
    for (final MapEntry(:key, value: rows) in by.entries)
      () {
        final sorted = [...rows]..sort((a, b) => a.expiry.compareTo(b.expiry));
        final since = sorted.map((r) => r.since).reduce((a, b) => a.isBefore(b) ? a : b);
        final days =
            DateTime(
              v.today.year,
              v.today.month,
              v.today.day,
            ).difference(DateTime(since.year, since.month, since.day)).inDays +
            1;
        final lines = [for (final r in sorted) ?r.reorderAt];
        return StockMedicine(
          key: key,
          name: sorted.last.name,
          batches: sorted,
          packs: sorted.where((r) => !r.gone(v.today)).fold(0, (s, r) => s + r.packs),
          past: sorted.where((r) => r.gone(v.today)).fold(0, (s, r) => s + r.packs),
          waiting: v.waiting[key] ?? 0,
          sold: sorted.fold(0, (s, r) => s + r.sold28),
          days: days.clamp(1, StockRules.window),
          reorderAt: lines.isEmpty ? null : lines.reduce((a, b) => a > b ? a : b),
          distributor: sorted.reversed.map((r) => r.distributor).nonNulls.firstOrNull,
        );
      }(),
  ];
  out.sort((a, b) {
    if (a.low != b.low) return a.low ? -1 : 1;
    if (a.low && b.low) return (a.daysLeft ?? 999).compareTo(b.daysLeft ?? 999);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return out;
}

/// A reorder draft for one distributor: what's running low, each with two weeks of its own sales when there's a guess.
@immutable
class ReorderDraft {
  const ReorderDraft(this.distributor, this.medicines);
  final String? distributor;
  final List<StockMedicine> medicines;
}

/// Reorder drafts from what's running low, one per distributor (the unnamed last).
List<ReorderDraft> reorderDrafts(List<StockMedicine> meds) {
  final by = <String?, List<StockMedicine>>{};
  for (final m in meds.where((m) => m.low)) {
    by.putIfAbsent(m.distributor, () => []).add(m);
  }
  final keys = by.keys.toList()
    ..sort((a, b) => a == null ? 1 : (b == null ? -1 : a.toLowerCase().compareTo(b.toLowerCase())));
  return [for (final k in keys) ReorderDraft(k, by[k]!)];
}

/// The expiry radar: batches with packs that can't go out any more, then within 30 days, then within 90.
({List<StockBatch> gone, List<StockBatch> soon, List<StockBatch> later}) expiryRadar(StockView v) {
  final shelf = [...v.rows.where((r) => r.packs > 0)]..sort((a, b) => a.expiry.compareTo(b.expiry));
  return (
    gone: [...shelf.where((r) => r.gone(v.today))],
    soon: [...shelf.where((r) => !r.gone(v.today) && r.daysLeft(v.today) <= StockRules.soon)],
    later: [...shelf.where((r) => r.daysLeft(v.today) > StockRules.soon && r.daysLeft(v.today) <= StockRules.later)],
  );
}

/// Return drafts: every batch with packs within 90 days or past, one list per distributor (the unnamed last).
List<({String? distributor, List<StockBatch> batches})> returnDrafts(StockView v) {
  final r = expiryRadar(v);
  final by = <String?, List<StockBatch>>{};
  for (final b in [...r.gone, ...r.soon, ...r.later]) {
    by.putIfAbsent(b.distributor, () => []).add(b);
  }
  final keys = by.keys.toList()
    ..sort((a, b) => a == null ? 1 : (b == null ? -1 : a.toLowerCase().compareTo(b.toLowerCase())));
  return [for (final k in keys) (distributor: k, batches: by[k]!)];
}

/// The words the owner's phone sends (WhatsApp or a text): the shop, what, and who approved it. Nothing else.
String listText({
  required String kind,
  required String shop,
  required String? distributor,
  required List<StockLine> lines,
  required String by,
  required DateTime at,
}) {
  final head = kind == 'return' ? 'Return from $shop' : 'Order from $shop';
  return [
    if (distributor != null) '$head, for $distributor' else head,
    for (final (i, l) in lines.indexed)
      '${i + 1}. ${l.name}${l.batch == null ? '' : ', batch ${l.batch}'}: ${l.packs} ${l.packs == 1 ? 'pack' : 'packs'}',
    'Approved by $by on ${BookCopy.date(at)}.',
  ].join('\n');
}

/// `org_money`: one India week (Monday to Sunday) of orders handed over and what patients paid for them.
@immutable
class MoneyWeek {
  const MoneyWeek({required this.from, this.orders = 0, this.pickup = 0, this.delivery = 0, this.paidPaise = 0});
  final DateTime from;
  final int orders;
  final int pickup;
  final int delivery;
  final int paidPaise;

  String get paid => rupees(paidPaise);

  factory MoneyWeek.from(Map<String, dynamic> j) => MoneyWeek(
    from: _day(j['from']) ?? DateTime(2000),
    orders: _int(j['orders']) ?? 0,
    pickup: _int(j['pickup']) ?? 0,
    delivery: _int(j['delivery']) ?? 0,
    paidPaise: _int(j['paid_paise']) ?? 0,
  );
}

/// The last 8 weeks, this week first.
@immutable
class MoneyView {
  const MoneyView({required this.today, this.weeks = const []});
  final DateTime today;
  final List<MoneyWeek> weeks;

  factory MoneyView.from(Map<String, dynamic> j) => MoneyView(
    today: _day(j['today']) ?? DateTime(2000),
    weeks: [for (final w in (j['weeks'] as List? ?? const [])) MoneyWeek.from(Map<String, dynamic>.from(w as Map))],
  );
}

/// What the screens send to save a batch (null [id]: a new one).
typedef StockEdit = ({
  String? id,
  String name,
  String batch,
  DateTime expiry,
  int packs,
  int? mrpPaise,
  String? distributor,
  int? reorderAt,
  bool h1,
});

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));
DateTime? _at(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
DateTime? _day(Object? v) {
  final t = v == null ? null : DateTime.tryParse('$v');
  return t == null ? null : DateTime(t.year, t.month, t.day);
}
