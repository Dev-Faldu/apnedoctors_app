// A pharmacy's stock on the phone (deep 14: Q6, EXPIRY, PAI4, Q7): what the server sends read as sent, the guess made
// only from the shop's own sales and said as a guess, the expiry radar by the last day a pack can go out, the memory
// shop keeping the deployed migration's rules (PS-01–PS-09), and the words a list carries to a distributor.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;
import 'package:apnedoctors/features/partners/stock.dart';

StockBatch _b(
  String name, {
  String batch = 'B1',
  DateTime? expiry,
  int packs = 10,
  int sold = 0,
  DateTime? since,
  int? line,
  String? dist,
}) => StockBatch(
  id: '$name-$batch',
  name: name,
  batch: batch,
  expiry: expiry ?? DateTime(2027, 6),
  packs: packs,
  since: since ?? DateTime(2026, 11, 1),
  sold28: sold,
  reorderAt: line,
  distributor: dist,
);

void main() {
  final today = DateTime(2026, 12, 24);

  test('SF-01 what the server sends is read as sent: batches, the packs promised by medicine, the lists', () {
    final v = StockView.from({
      'today': '2026-12-24',
      'role': 'counter',
      'rows': [
        {
          'id': 's1',
          'name': 'Azithral 500 tablet',
          'key': 'azithral500tablet',
          'batch': 'B23K9',
          'expiry': '2027-06-01',
          'packs': 6,
          'mrp_paise': 11900,
          'distributor': 'Shah Pharma',
          'reorder_at': null,
          'h1': true,
          'since': '2026-11-14',
          'sold_28': 28,
          'moves': [
            {'delta': -2, 'reason': 'order', 'at': '2026-12-24T04:30:00Z'},
          ],
        },
      ],
      'waiting': [
        {'key': 'azithral500tablet', 'packs': 2},
      ],
      'lists': [
        {
          'id': 'l1',
          'kind': 'reorder',
          'distributor': 'Shah Pharma',
          'lines': [
            {'name': 'ORS sachet', 'packs': 30},
          ],
          'approved_at': '2026-12-21T05:00:00Z',
        },
      ],
    });
    expect(v.role, TeamRole.counter);
    expect(v.keeps, isFalse);
    final b = v.rows.single;
    expect(
      (b.name, b.batch, b.packs, b.mrpPaise, b.h1, b.sold28),
      ('Azithral 500 tablet', 'B23K9', 6, 11900, true, 28),
    );
    expect(b.expiry, DateTime(2027, 6));
    expect(b.moves.single.reason, StockReason.order);
    expect(v.waiting, {'azithral500tablet': 2});
    expect(v.lists.single.lines, const [StockLine('ORS sachet', 30)]);
    expect(stockKey('Azithral 500  Tablet.'), 'azithral500tablet');
  });

  test('SF-02 the guess is only from the shop\'s own sales, and only when there\'s enough to say', () {
    StockMedicine one(StockBatch b, {int waiting = 0}) =>
        medicinesOf(StockView(today: today, role: TeamRole.owner, rows: [b], waiting: {b.key: waiting})).single;
    // in stock under a week: no guess, whatever sold
    expect(one(_b('A', sold: 9, since: today.subtract(const Duration(days: 5)))).daysLeft, isNull);
    // 2 packs gone in 4 weeks: not enough
    expect(one(_b('A', sold: 2)).daysLeft, isNull);
    // 28 in 4 weeks is 1 a day: 6 on the shelf, 2 promised, about 4 days, running low, two weeks is 10 more
    final azi = one(_b('A', packs: 6, sold: 28), waiting: 2);
    expect((azi.perDay, azi.free, azi.daysLeft, azi.low, azi.suggested), (1.0, 4, 4, true, 10));
    // a fortnight's worth isn't low
    expect(one(_b('B', packs: 40, sold: 28)).low, isFalse);
    // the owner's own line makes it low without a guess, and then nothing is filled in
    final lined = one(_b('C', packs: 5, line: 5));
    expect((lined.daysLeft, lined.low, lined.suggested), (null, true, null));
    // promised more than kept
    final short = one(_b('D', packs: 1, sold: 28), waiting: 3);
    expect((short.free, short.daysLeft, short.low), (-2, 0, true));
    // a batch past its last day doesn't count as stock
    final gone = medicinesOf(
      StockView(
        today: today,
        role: TeamRole.owner,
        rows: [
          _b('E', batch: 'OLD', expiry: DateTime(2026, 12), packs: 3),
          _b('E', batch: 'NEW', expiry: DateTime(2027, 9), packs: 4),
        ],
      ),
    ).single;
    expect((gone.packs, gone.past, gone.firstOut(today)?.batch), (4, 3, 'NEW'));
  });

  test('SF-03 the radar counts to the last day a pack can go out, and drafts a return per distributor', () {
    // an order won't take a pack in its expiry month, so Jan 2027 goes out by 31 Dec
    final jan = _b('A', expiry: DateTime(2027, 1), dist: 'Shah Pharma');
    expect(jan.lastDay, DateTime(2026, 12, 31));
    expect(jan.daysLeft(today), 7);
    final dec = _b('B', expiry: DateTime(2026, 12), dist: 'Medplus');
    expect(dec.gone(today), isTrue);
    final mar = _b('C', expiry: DateTime(2027, 3), dist: 'Medplus');
    expect(mar.daysLeft(today), 66);
    final far = _b('D', expiry: DateTime(2027, 9));
    final empty = _b('E', expiry: DateTime(2027, 1), packs: 0);
    final v = StockView(today: today, role: TeamRole.owner, rows: [far, mar, jan, dec, empty]);
    final r = expiryRadar(v);
    expect([for (final b in r.gone) b.name], ['B']);
    expect([for (final b in r.soon) b.name], ['A']);
    expect([for (final b in r.later) b.name], ['C']);
    final returns = returnDrafts(v);
    expect([for (final d in returns) d.distributor], ['Medplus', 'Shah Pharma']);
    expect([for (final b in returns.first.batches) b.name], ['B', 'C']);
  });

  test('SF-04 the memory shop keeps the server\'s rules for who keeps stock and how', () async {
    final owner = MemoryOrdersService.sample();
    final add = await owner.stockSave('o-shree', (
      id: null,
      name: 'Pan 40 tablet',
      batch: 'p40a',
      expiry: DateTime(2028, 2),
      packs: 12,
      mrpPaise: 15500,
      distributor: ' Shah Pharma ',
      reorderAt: null,
      h1: false,
    ));
    expect(
      (add.value?.batch, add.value?.distributor, add.value?.moves.single.reason),
      ('P40A', 'Shah Pharma', StockReason.received),
    );
    // never twice, never expired
    final twice = await owner.stockSave('o-shree', (
      id: null,
      name: 'pan 40  Tablet',
      batch: 'P40A',
      expiry: DateTime(2028, 2),
      packs: 1,
      mrpPaise: null,
      distributor: null,
      reorderAt: null,
      h1: false,
    ));
    expect(twice.word, 'stock_exists');
    final now = clock.now();
    final old = await owner.stockSave('o-shree', (
      id: null,
      name: 'Old thing',
      batch: 'X1',
      expiry: DateTime(now.year, now.month),
      packs: 1,
      mrpPaise: null,
      distributor: null,
      reorderAt: null,
      h1: false,
    ));
    expect(old.word, 'expired');
    // counted again: the difference is kept
    final id = add.value!.id;
    final counted = await owner.stockSave('o-shree', (
      id: id,
      name: 'Pan 40 tablet',
      batch: 'P40A',
      expiry: DateTime(2028, 2),
      packs: 9,
      mrpPaise: 15500,
      distributor: 'Shah Pharma',
      reorderAt: 4,
      h1: false,
    ));
    expect((counted.value?.packs, counted.value?.moves.first.delta, counted.value?.reorderAt), (9, -3, 4));
    expect((await owner.stockMove(id, 10, StockReason.sold)).word, 'not_enough');
    expect((await owner.stockMove(id, 1, StockReason.order)).word, 'reason_wrong');
    // the counter records a sale, nothing else; a rider has no part in stock
    owner.role = TeamRole.counter;
    expect((await owner.stockMove(id, 2, StockReason.sold)).value?.packs, 7);
    expect((await owner.stockMove(id, 1, StockReason.damaged)).word, 'not_your_part');
    expect((await owner.stockRemove(id)).word, 'not_your_part');
    owner.role = TeamRole.delivery;
    expect((await owner.orgStock('o-shree')).word, 'not_your_part');
  });

  test('SF-05 handing an order over takes its packs off the same batch, never below none', () async {
    final s = MemoryOrdersService.sample();
    final before = (await s.orgStock('o-shree')).value!;
    final azi = before.rows.firstWhere((r) => r.batch == 'B23K9');
    expect((azi.packs, before.waiting['azithral500tablet']), (6, 2));
    final r = await s.handOver('ord-anil', 'k7q-4mp');
    expect(r.value?.handed, isTrue);
    final after = (await s.orgStock('o-shree')).value!;
    final now = after.rows.firstWhere((r) => r.batch == 'B23K9');
    expect(now.packs, 4);
    expect(now.moves.first.reason, StockReason.order);
    expect(after.waiting['azithral500tablet'], isNull);
    // the handover is a sale too: 30 gone in 4 weeks now, a little over 1 a day, so 4 free last about 3 days
    final m = medicinesOf(after).firstWhere((m) => m.key == 'azithral500tablet');
    expect((m.sold, m.free, m.daysLeft), (30, 4, 3));
  });

  test('SF-06 only the owner approves a list, kept as approved, and its words name nothing but the list', () async {
    final s = MemoryOrdersService.sample(role: TeamRole.pharmacist);
    expect(
      (await s.stockApprove('o-shree', 'reorder', 'Shah Pharma', const [StockLine('Azithral 500 tablet', 10)])).word,
      'owner_only',
    );
    s.role = TeamRole.owner;
    expect(
      (await s.stockApprove('o-shree', 'reorder', null, const [StockLine('Azithral 500 tablet', 0)])).word,
      'lines_needed',
    );
    expect(
      (await s.stockApprove('o-shree', 'return', null, const [StockLine('Calpol 650 tablet', 3)])).word,
      'lines_needed',
    );
    final x = (await s.stockApprove('o-shree', 'return', 'Medplus', const [
      StockLine('Calpol 650 tablet', 3, batch: 'cp12'),
    ])).value!;
    expect(x.lines.single.batch, 'CP12');
    expect(
      listText(
        kind: 'return',
        shop: 'Shree Medical',
        distributor: 'Medplus',
        lines: x.lines,
        by: 'the owner',
        at: DateTime(2026, 12, 24, 11),
      ),
      'Return from Shree Medical, for Medplus\n1. Calpol 650 tablet, batch CP12: 3 packs\n'
      'Approved by the owner on Thu 24 Dec.',
    );
    expect((await s.orgStock('o-shree')).value!.lists.first.kind, 'return');
  });

  test('SF-07 money is what patients paid for orders handed over, by India\'s week, for the owner only', () async {
    // midweek noon in India: the sample hands Sunita's order over 4 hours before now, so just after midnight on a
    // Monday it would fall in last week
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 23, 6, 30)), () async {
      final s = MemoryOrdersService.sample();
      final m = (await s.orgMoney('o-shree')).value!;
      expect(m.weeks.length, 8);
      expect(m.weeks.first.from.weekday, DateTime.monday);
      // this week: Sunita's order, 2 packs of ORS at ₹20
      expect((m.weeks.first.orders, m.weeks.first.paidPaise), (1, 4000));
      expect(m.weeks.skip(1).every((w) => w.orders > 0), isTrue);
      s.role = TeamRole.pharmacist;
      expect((await s.orgMoney('o-shree')).word, 'owner_only');
    });
    expect(MoneyWeek(from: today, paidPaise: 324000).paid, '₹3,240');
  });
}
