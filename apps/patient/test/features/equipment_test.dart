// Equipment rentals on the phone (deep 14: E1 what's free, deposits and returns, each item's cleaning record): what the
// server sends read as sent, and the memory service keeping the deployed migration's rules
// (`20261224220000_equipment`, EQ-01–EQ-10): an item goes out only after a cleaning recorded since it last came back; a
// rental confirmed with a free item of its kind (held), out with the deposit as taken, back with its condition (never
// more back than taken); a rider sees only what's confirmed or out; cancel or decline frees a held item; what goes with
// the patient's account.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/partners/equipment.dart';
import 'package:apnedoctors/features/partners/equipment_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart' show TeamRole;

/// 9:30 am in India, 24 December 2026.
final _morning = DateTime.utc(2026, 12, 24, 4);

Future<T> _at<T>(DateTime t, Future<T> Function() body) => withClock(Clock.fixed(t), body);

const _org = MemoryEquipmentService.org;

EqAsk _ask({EqKind kind = EqKind.wheelchair, int start = 1, int days = 7, String pin = '380054'}) => EqAsk(
  shop: _org,
  kind: kind,
  fromDay: istDay(clock.now()).add(Duration(days: start)),
  days: days,
  address: '14 Sunrise Park, Bodakdev, Ahmedabad',
  pincode: pin,
  words: 'For my grandmother.',
);

void main() {
  test('EQF-01 the board as the server sends it: items with their last cleaning, rentals by what needs a person', () {
    final b = EqBoard.from({
      'role': 'counter',
      'paused': false,
      'items': [
        {
          'id': 'i1',
          'kind': 'oxygen_concentrator',
          'name': '5 L oxygen concentrator',
          'serial': 'OC-5L-0021',
          'day_paise': 35000,
          'deposit_paise': 1000000,
          'status': 'free',
          'cleaned': {'by': 'Meena', 'how': 'Wiped with 70% alcohol', 'at': '2026-12-23T10:00:00Z'},
        },
        {
          'id': 'i2',
          'kind': 'hospital_bed',
          'name': '2-crank bed',
          'day_paise': 15000,
          'deposit_paise': 500000,
          'status': 'cleaning',
        },
      ],
      'rentals': [
        {
          'id': 'r-out',
          'for_name': 'Hemant Shah',
          'kind': 'oxygen_concentrator',
          'from_day': '2026-12-16',
          'days': 30,
          'address': '5 Gulmohar Society',
          'pincode': '380015',
          'status': 'out',
          'deposit_taken': 10000,
          'asked_at': '2026-12-15T10:00:00Z',
        },
        {
          'id': 'r-asked',
          'for_name': 'Rakesh Patel',
          'kind': 'oxygen_concentrator',
          'from_day': '2026-12-25',
          'days': 14,
          'address': '22 Shanti Nagar',
          'pincode': '380013',
          'status': 'asked',
          'asked_at': '2026-12-24T03:00:00Z',
        },
      ],
    });
    expect(b.role, TeamRole.counter);
    expect(b.items.first.cleaned!.how, 'Wiped with 70% alcohol');
    expect(b.items.first.kind, EqKind.oxygenConcentrator);
    expect(b.toClean.single.id, 'i2');
    expect([for (final r in b.open) r.id], ['r-asked', 'r-out'], reason: 'asked first, whatever the day');
    expect(b.mayRun, isTrue);
  });

  test('EQF-02 an item goes out only after a cleaning recorded in their words; a free one needs none', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample();
      expect((await s.clean('it-1', 'Again')).word, 'not_to_clean');
      expect((await s.clean('it-4', ' ')).word, 'field_invalid:how');
      s.actAs(TeamRole.delivery);
      expect((await s.clean('it-4', 'Frame disinfected')).word, 'not_your_part');
      s.actAs(TeamRole.counter);
      final i = (await s.clean('it-4', 'Frame and rails disinfected')).value!;
      expect(i.status, ItemStatus.free);
      expect((i.cleaned!.by, i.cleaned!.how), ('Meena', 'Frame and rails disinfected'));
    });
  });

  test('EQF-03 only the owner adds an item; a new one waits to be cleaned; one serial once', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample();
      Future<MAnswer<String>> add(String? serial) => s.saveItem(
        _org,
        null,
        kind: EqKind.walker,
        name: 'Walker',
        serial: serial,
        dayPaise: 3000,
        depositPaise: 50000,
      );
      expect((await add('WK-1')).word, 'owner_only');
      s.actAs(TeamRole.owner);
      final id = (await add('wk-1')).value!;
      expect(s.items[id]!.status, ItemStatus.cleaning);
      expect(s.items[id]!.serial, 'WK-1');
      expect((await add('WK-1')).word, 'item_exists');
      expect(
        (await s.saveItem(_org, null, kind: EqKind.walker, name: 'W', dayPaise: 0, depositPaise: 0)).word,
        'field_invalid:name',
      );
    });
  });

  test('EQF-04 a rental is confirmed only with a free item of its kind, which is then held', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample();
      expect((await s.step('rent-1', 'confirm', item: 'it-4')).word, 'item_unavailable', reason: 'not cleaned');
      expect((await s.step('rent-1', 'confirm', item: 'it-3')).word, 'item_unavailable', reason: 'a wheelchair');
      s.actAs(TeamRole.delivery);
      expect((await s.step('rent-1', 'confirm', item: 'it-1')).word, 'not_your_part');
      s.actAs(TeamRole.counter);
      expect((await s.step('rent-1', 'confirm', item: 'it-1')).ok, isTrue);
      expect(s.items['it-1']!.status, ItemStatus.held);
      expect((await s.step('rent-1', 'confirm', item: 'it-1')).word, 'too_late');
    });
  });

  test(
    'EQF-05 out with the deposit as taken; back with its condition, never more back than taken; then to clean',
    () async {
      await _at(_morning, () async {
        final s = MemoryEquipmentService.sample();
        await s.step('rent-1', 'confirm', item: 'it-1');
        s.actAs(TeamRole.delivery);
        s.staffName = 'Suresh';
        expect((await s.step('rent-1', 'back', rupees: 0)).word, 'not_out');
        expect((await s.step('rent-1', 'out', rupees: -1)).word, 'field_invalid:deposit');
        expect((await s.step('rent-1', 'out', rupees: 10000)).ok, isTrue);
        expect(s.items['it-1']!.status, ItemStatus.out);
        expect((await s.step('rent-1', 'back', words: 'Fine', rupees: 12000)).word, 'field_invalid:deposit_back');
        expect((await s.step('rent-1', 'back', words: 'Working, a scratch', rupees: 9500)).ok, isTrue);
        expect(s.items['it-1']!.status, ItemStatus.cleaning, reason: 'cleaned again before anyone else gets it');
        expect(
          (await s.board(_org)).value!.rentals.any((x) => x.id == 'rent-1'),
          isFalse,
          reason: 'back: off the rider’s list',
        );
        s.actAs(TeamRole.counter);
        final r = (await s.board(_org)).value!.rentals.firstWhere((x) => x.id == 'rent-1');
        expect(
          (r.status, r.depositTaken, r.depositBack, r.condition, r.outBy, r.backBy),
          (RentStatus.returned, 10000, 9500, 'Working, a scratch', 'Suresh', 'Suresh'),
        );
      });
    },
  );

  test('EQF-06 a rider sees only what is confirmed or out, and no items', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample(role: TeamRole.delivery);
      final b = (await s.board(_org)).value!;
      expect(b.items, isEmpty);
      expect([for (final r in b.rentals) r.id], ['rent-2']);
      expect(b.mayRun, isFalse);
    });
  });

  test('EQF-07 the patient asks one shop, once per kind; declined or cancelled frees a held item', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample();
      expect((await s.ask(_ask(kind: EqKind.walker))).word, 'field_invalid:kind', reason: 'the shop has none');
      expect((await s.ask(_ask(start: 15))).word, 'field_invalid:day');
      expect((await s.ask(_ask(days: 91))).word, 'field_invalid:days');
      expect((await s.ask(_ask(pin: '08005'))).word, 'field_invalid:pincode');
      final r = (await s.ask(_ask())).value!;
      expect((await s.ask(_ask())).word, 'already_asked');
      await s.step(r.id, 'confirm', item: 'it-3');
      expect(s.items['it-3']!.status, ItemStatus.held);
      expect((await s.cancel(r.id)).ok, isTrue);
      expect(s.items['it-3']!.status, ItemStatus.free);
      final r2 = (await s.ask(_ask())).value!;
      await s.step(r2.id, 'confirm', item: 'it-3');
      expect((await s.step(r2.id, 'decline')).word, 'field_invalid:words');
      expect((await s.step(r2.id, 'decline', words: 'All out this week.')).ok, isTrue);
      expect(s.items['it-3']!.status, ItemStatus.free);
      final mine = (await s.mine()).value!;
      expect(mine.firstWhere((x) => x.id == r2.id).reason, 'All out this week.');
      s.careConsent = false;
      expect((await s.ask(_ask(kind: EqKind.oxygenConcentrator))).word, 'consent_needed');
    });
  });

  test('EQF-08 the patient sees the item and its last cleaning before it went out; too late once it is out', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample()..patientRental(RentStatus.out);
      final r = (await s.mine()).value!.single;
      expect((r.item, r.serial, r.depositTaken), ('Folding wheelchair', 'WC-07', 2000));
      expect(r.cleaned!.how, 'Washed, seat and arms disinfected');
      expect((await s.cancel(r.id)).word, 'too_late');
    });
  });

  test('EQF-09 with the account: a rental not out goes; one out waits for the item to come back, then goes', () async {
    await _at(_morning, () async {
      final s = MemoryEquipmentService.sample();
      final held = (await s.ask(_ask(kind: EqKind.oxygenConcentrator))).value!;
      await s.step(held.id, 'confirm', item: 'it-1');
      s.patientRental(RentStatus.out);
      s.accountGone();
      expect(s.rentals.containsKey(held.id), isFalse);
      expect(s.items['it-1']!.status, ItemStatus.free);
      expect((await s.mine()).value, isEmpty);
      expect(s.rentals['mine-1']!.accountGone, isTrue);
      expect((await s.step('mine-1', 'back', words: 'Fine', rupees: 2000)).ok, isTrue);
      expect(s.rentals.containsKey('mine-1'), isFalse);
      expect(s.items['it-3']!.status, ItemStatus.cleaning);
    });
  });
}
