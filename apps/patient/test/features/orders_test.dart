// The pharmacy's orders on the phone (deep 14 Q3–Q5, deep 04 V15/M4/PICKUP): money and dates as typed from a pack,
// what the server sends read exactly, and the memory pharmacy keeping the deployed migrations' rules
// (20261224140000_pharmacy_orders, 20261224150000_order_total_at_the_door; PO-01–PO-14).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

const _ors = RxItem(id: 'i-ors', name: 'ORS sachet', unit: 'sachet', morning: true, days: 3);
const _azi = RxItem(id: 'i-azi', name: 'Azithral 500 tablet', morning: true, food: 'after', days: 3);

LineCheck _have(String id, {int packs = 2, int mrp = 11900, int price = 11000}) =>
    (id: id, have: true, packs: packs, mrpPaise: mrp, pricePaise: price);

void main() {
  test('OR-01 money as typed from a pack: rupees and paise, written the Indian way', () {
    expect(paiseFrom('85'), 8500);
    expect(paiseFrom('85.5'), 8550);
    expect(paiseFrom('₹ 1,234.50'), 123450);
    expect(paiseFrom('85.555'), isNull);
    expect(paiseFrom('eighty'), isNull);
    expect(paiseFrom(''), isNull);
    expect(rupees(8500), '₹85');
    expect(rupees(8550), '₹85.50');
    expect(rupees(12345600), '₹1,23,456');
    expect(rupees(99), '₹0.99');
  });

  test('OR-02 an expiry as printed on a pack: 06/27, 6 2027, Jun 2027; never a made-up day', () {
    expect(monthFrom('06/27'), '2027-06');
    expect(monthFrom('6 2027'), '2027-06');
    expect(monthFrom('Jun 2027'), '2027-06');
    expect(monthFrom('june-27'), '2027-06');
    expect(monthFrom('13/27'), isNull);
    expect(monthFrom('27'), isNull);
    expect(monthFrom('Juno 27'), isNull);
    expect(codeShown('K7Q4MP'), 'K7Q 4MP');
  });

  test('OR-03 what the server sends is read exactly, the rider’s amount included (PO-14)', () {
    final row = OrgOrderRow.from({
      'id': 'o1',
      'status': 'out',
      'how': 'delivery',
      'sent_at': '2026-12-24T08:00:00Z',
      'for': 'Kiran',
      'lines': 2,
      'address': '12 Park Street',
      'pincode': '380009',
      'total_paise': 4000,
    })!;
    expect(
      (row.status, row.forName, row.lines, row.address, row.totalPaise),
      (OrderStatus.out, 'Kiran', 2, '12 Park Street', 4000),
    );
    final mine = PharmacyOrder.from({
      'id': 'o1',
      'prescription_id': 'rx',
      'status': 'accepted',
      'how': 'pickup',
      'sent_at': '2026-12-24T08:00:00Z',
      'pharmacy': {'id': 'p', 'name': 'Shree Medical'},
      'lines': [
        {
          'id': 'l1',
          'name': 'Azithral 500 tablet',
          'have': true,
          'packs': 2,
          'price_paise': 11000,
          'swap': {
            'name': 'Azee 500 tablet',
            'salt': 'azithromycin',
            'strength': '500 mg',
            'form': 'tablet',
            'mrp_paise': 7000,
            'price_paise': 6500,
            'state': 'asked',
          },
        },
      ],
      'total_paise': 22000,
    })!;
    expect(mine.swapsAsked.single.swap!.name, 'Azee 500 tablet');
    expect(mine.lines.single.given, 'Azithral 500 tablet', reason: 'asked is not yes: what’s written goes');
  });

  group('the memory pharmacy keeps the server’s rules', () {
    late MemoryOrdersService s;
    setUp(() {
      s = MemoryOrdersService.sample()..addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', [_ors, _azi]);
    });

    test('OR-04 sent to one pharmacy, once; a delivery needs an address and a PIN (PO-01–PO-03)', () async {
      expect((await s.send('rx-1', 'o-jan', 'delivery')).word, 'no_delivery');
      expect(
        (await s.send('rx-1', 'o-shree', 'delivery', address: 'Home', pincode: '380009')).word,
        'field_invalid:address',
      );
      expect(
        (await s.send('rx-1', 'o-shree', 'delivery', address: '4 Lake View, Paldi', pincode: '080009')).word,
        'field_invalid:pincode',
      );
      final id = (await s.send('rx-1', 'o-shree', 'pickup')).value!;
      expect((await s.send('rx-1', 'o-jan', 'pickup')).word, 'already_sent');
      final mine = (await s.mine()).value!;
      expect([for (final o in mine) (o.id, o.status, o.pharmacy.name)], [(id, OrderStatus.sent, 'Shree Medical')]);
    });

    test('OR-05 priced per pack, never above the MRP; the total is price times packs (PO-04, PO-13)', () async {
      final id = (await s.send('rx-1', 'o-shree', 'pickup')).value!;
      final lines = (await s.order(id)).value!.lines;
      final soon = clock.now().add(const Duration(hours: 1));
      expect(
        (await s.accept(id, [_have(lines[0].id, mrp: 2000, price: 2100), _have(lines[1].id)], soon)).word,
        'above_mrp',
      );
      expect(
        (await s.accept(id, [_have(lines[0].id, mrp: 2100, price: 2000, packs: 3), _have(lines[1].id)], soon)).ok,
        isTrue,
      );
      expect((await s.mine()).value!.first.totalPaise, 3 * 2000 + 2 * 11000);
    });

    test('OR-06 a swap: the same salt, strength and form; the patient decides; nothing packs while it waits '
        '(PO-06)', () async {
      final id = (await s.send('rx-1', 'o-shree', 'pickup')).value!;
      final lines = (await s.order(id)).value!.lines;
      await s.accept(id, [_have(lines[0].id), _have(lines[1].id)], clock.now().add(const Duration(hours: 1)));
      SwapAsk ask(String strength) => (
        salt: 'azithromycin',
        strength: '500 mg',
        form: 'tablet',
        name: 'Azee 500 tablet',
        swapSalt: 'Azithromycin',
        swapStrength: strength,
        swapForm: 'Tablet',
        mrpPaise: 7000,
        pricePaise: 6500,
      );
      expect((await s.offerSwap(lines[1].id, ask('250 mg'))).word, 'swap_not_same');
      expect((await s.offerSwap(lines[1].id, ask('500mg'))).ok, isTrue, reason: 'spaces and case don’t matter');
      expect((await s.ready(id, const [])).word, 'swap_waiting');
      expect((await s.answerSwap(lines[1].id, false)).ok, isTrue);
      final mine = (await s.mine()).value!.first;
      expect(mine.lines[1].given, 'Azithral 500 tablet');
    });

    test('OR-07 packed with batch and expiry, a one-time code; five wrong tries lock it; H1 fills the register '
        '(PO-08, PO-09)', () async {
      final id = (await s.send('rx-1', 'o-shree', 'pickup')).value!;
      final lines = (await s.order(id)).value!.lines;
      await s.accept(id, [_have(lines[0].id), _have(lines[1].id)], clock.now().add(const Duration(hours: 1)));
      expect(
        (await s.ready(id, [
          (id: lines[0].id, batch: 'OR771', expiry: '2020-01', h1: false),
          (id: lines[1].id, batch: 'B23K9', expiry: '2028-06', h1: true),
        ])).word,
        'expired',
      );
      expect(
        (await s.ready(id, [
          (id: lines[0].id, batch: 'OR771', expiry: '2028-01', h1: false),
          (id: lines[1].id, batch: 'B23K9', expiry: '2028-06', h1: true),
        ])).ok,
        isTrue,
      );
      final code = (await s.mine()).value!.first.code!;
      expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{6}$')));
      final wrong = (await s.handOver(id, 'AAAAAA')).value!;
      expect((wrong.handed, wrong.triesLeft), (false, 4));
      final before = s.register.length;
      final right = (await s.handOver(id, '${code.substring(0, 3).toLowerCase()} ${code.substring(3)}')).value!;
      expect(right.handed, isTrue, reason: 'typed in any case, with a space');
      expect(s.register.length, before + 1);
      expect(s.register.first.drug, 'Azithral 500 tablet');
    });

    test('OR-08 a rider sees only the orders out with them: the address, the items, the amount; never a medicine '
        '(PO-11, PO-14)', () async {
      final rider = MemoryOrdersService.sample(role: TeamRole.delivery, me: 'u-suresh');
      final rows = (await rider.orgOrders('o-shree')).value!.orders;
      expect(
        [for (final r in rows) (r.forName, r.address, r.totalPaise)],
        [('Kiran', '12 Park Street, Navrangpura', 3 * 2000)],
      );
      expect((await rider.order('ord-kiran')).word, 'not_your_part');
      final arjun = MemoryOrdersService.sample(role: TeamRole.delivery, me: 'u-arjun');
      expect((await arjun.orgOrders('o-shree')).value!.orders, isEmpty);
    });
  });
}
