import 'package:clock/clock.dart';

import '../book/book.dart' show istDay;
import 'equipment.dart';
import 'partners.dart' show MAnswer, TeamRole;

class _Item {
  _Item(this.id, this.org, this.kind, this.name, this.serial, this.dayPaise, this.depositPaise, this.status);
  final String id;
  final String org;
  EqKind kind;
  String name;
  String? serial;
  int dayPaise;
  int depositPaise;
  ItemStatus status;
  final cleanings = <EqCleaning>[];
}

class _Rental {
  _Rental({
    required this.id,
    required this.org,
    required this.forName,
    required this.kind,
    required this.fromDay,
    required this.days,
    this.address = '14 Sunrise Park, Bodakdev, Ahmedabad',
    this.pincode = '380054',
    this.words,
    this.mine = false,
    DateTime? askedAt,
  }) : askedAt = askedAt ?? clock.now();
  final String id;
  final String org;
  final String forName;
  final EqKind kind;
  final DateTime fromDay;
  final int days;
  final String address;
  final String pincode;
  final String? words;

  /// Asked by the person signed in (the patient's side); null once their account went.
  bool mine;
  bool accountGone = false;
  RentStatus status = RentStatus.asked;
  String? item;
  String? reason, condition, outBy, backBy;
  int? depositTaken, depositBack;
  final DateTime askedAt;
  DateTime? confirmedAt, outAt, returnedAt, closedAt;
}

/// Sahara Medical Rentals in Ahmedabad, in memory, keeping the deployed migration's rules (`20261224220000_equipment`,
/// EQ-01–EQ-10): items as the shop names them, out only after a cleaning recorded since they came back; a rental
/// confirmed with a free item of its kind (held), out with the deposit as taken, back with its condition; the patient's
/// own rentals. Signed in as [role] (the counter, Meena, by default).
class MemoryEquipmentService implements EquipmentService {
  MemoryEquipmentService({TeamRole role = TeamRole.counter, this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  factory MemoryEquipmentService.sample({TeamRole role = TeamRole.counter}) =>
      MemoryEquipmentService(role: role).._seed();

  TeamRole _role;
  TeamRole get role => _role;
  bool offline;
  void actAs(TeamRole r) => _role = r;

  static const org = 'o-rent';
  static const name = 'Sahara Medical Rentals';
  String staffName = 'Meena';
  final calls = <String>[];
  final items = <String, _Item>{};
  final rentals = <String, _Rental>{};
  final shopNames = <String, String>{org: name, 'o-asha': 'Asha Equipment'};
  int _n = 0;

  DateTime get _today => istDay(clock.now());

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  void _seed() {
    final now = clock.now();
    _Item item(
      String id,
      EqKind k,
      String n,
      String s,
      int day,
      int dep,
      ItemStatus st, {
      String? cleanedHow,
      int ago = 1,
    }) {
      final i = _Item(id, org, k, n, s, day, dep, st);
      if (cleanedHow != null) {
        i.cleanings.add(
          EqCleaning(
            by: 'Meena',
            how: cleanedHow,
            at: now.subtract(Duration(days: ago)),
          ),
        );
      }
      return items[id] = i;
    }

    item(
      'it-1',
      EqKind.oxygenConcentrator,
      '5 L oxygen concentrator',
      'OC-5L-0021',
      35000,
      1000000,
      ItemStatus.free,
      cleanedHow: 'Wiped with 70% alcohol, filter and tubing changed',
    );
    item(
      'it-2',
      EqKind.oxygenConcentrator,
      '5 L oxygen concentrator',
      'OC-5L-0022',
      35000,
      1000000,
      ItemStatus.out,
      cleanedHow: 'Wiped with 70% alcohol, filter changed',
      ago: 9,
    );
    item(
      'it-3',
      EqKind.wheelchair,
      'Folding wheelchair',
      'WC-07',
      8000,
      200000,
      ItemStatus.free,
      cleanedHow: 'Washed, seat and arms disinfected',
      ago: 3,
    );
    item(
      'it-4',
      EqKind.hospitalBed,
      '2-crank hospital bed',
      'HB-03',
      15000,
      500000,
      ItemStatus.cleaning,
      cleanedHow: 'Frame and rails disinfected, mattress cover washed',
      ago: 40,
    );
    item('it-5', EqKind.airMattress, 'Air mattress with pump', 'AM-11', 6000, 150000, ItemStatus.repair);
    final asked = _Rental(
      id: 'rent-1',
      org: org,
      forName: 'Rakesh Patel',
      kind: EqKind.oxygenConcentrator,
      fromDay: _today.add(const Duration(days: 1)),
      days: 14,
      address: '22 Shanti Nagar, Naranpura, Ahmedabad',
      pincode: '380013',
      words: 'For my mother after her discharge tomorrow. Third floor, no lift.',
      askedAt: now.subtract(const Duration(minutes: 40)),
    );
    rentals[asked.id] = asked;
    final out =
        _Rental(
            id: 'rent-2',
            org: org,
            forName: 'Hemant Shah',
            kind: EqKind.oxygenConcentrator,
            fromDay: _today.subtract(const Duration(days: 8)),
            days: 30,
            address: '5 Gulmohar Society, Satellite, Ahmedabad',
            pincode: '380015',
            askedAt: now.subtract(const Duration(days: 9)),
          )
          ..status = RentStatus.out
          ..item = 'it-2'
          ..depositTaken = 10000
          ..outBy = 'Suresh'
          ..confirmedAt = now.subtract(const Duration(days: 9))
          ..outAt = now.subtract(const Duration(days: 8));
    rentals[out.id] = out;
    final back =
        _Rental(
            id: 'rent-3',
            org: org,
            forName: 'Lata Joshi',
            kind: EqKind.hospitalBed,
            fromDay: _today.subtract(const Duration(days: 21)),
            days: 21,
            address: '9 Parimal Garden, Ellisbridge, Ahmedabad',
            pincode: '380006',
            askedAt: now.subtract(const Duration(days: 22)),
          )
          ..status = RentStatus.returned
          ..item = 'it-4'
          ..depositTaken = 5000
          ..depositBack = 5000
          ..condition = 'Fine. One wheel stiff.'
          ..outBy = 'Suresh'
          ..backBy = 'Suresh'
          ..confirmedAt = now.subtract(const Duration(days: 22))
          ..outAt = now.subtract(const Duration(days: 21))
          ..returnedAt = now.subtract(const Duration(hours: 3))
          ..closedAt = now.subtract(const Duration(hours: 3));
    rentals[back.id] = back;
  }

  /// Priya's own rental of the wheelchair, moved to [status] (the patient's side in the atlas).
  void patientRental(RentStatus status) {
    final now = clock.now();
    final r = _Rental(
      id: 'mine-1',
      org: org,
      forName: 'Priya Sharma',
      kind: EqKind.wheelchair,
      fromDay: _today.add(const Duration(days: 1)),
      days: 7,
      words: 'For my grandmother, Ba. Ground floor.',
      mine: true,
      askedAt: now.subtract(const Duration(hours: 2)),
    );
    rentals[r.id] = r;
    if (status == RentStatus.asked) return;
    if (status == RentStatus.declined) {
      r
        ..status = status
        ..reason = 'All our wheelchairs are out this week. Try Asha Equipment.'
        ..closedAt = now;
      return;
    }
    if (status == RentStatus.cancelled) {
      r
        ..status = status
        ..closedAt = now;
      return;
    }
    items['it-3']!.status = ItemStatus.held;
    r
      ..status = RentStatus.confirmed
      ..item = 'it-3'
      ..confirmedAt = now.subtract(const Duration(hours: 1));
    if (status == RentStatus.confirmed) return;
    items['it-3']!.status = ItemStatus.out;
    r
      ..status = RentStatus.out
      ..depositTaken = 2000
      ..outBy = 'Suresh'
      ..outAt = now.subtract(const Duration(minutes: 30));
    if (status == RentStatus.out) return;
    items['it-3']!.status = ItemStatus.cleaning;
    r
      ..status = RentStatus.returned
      ..condition = 'Fine.'
      ..depositBack = 2000
      ..backBy = 'Suresh'
      ..returnedAt = now
      ..closedAt = now;
  }

  EqItem _item(_Item i) => EqItem(
    id: i.id,
    kind: i.kind,
    name: i.name,
    serial: i.serial,
    dayPaise: i.dayPaise,
    depositPaise: i.depositPaise,
    status: i.status,
    cleaned: i.cleanings.isEmpty ? null : i.cleanings.last,
  );

  EqRental _rental(_Rental r) {
    final i = r.item == null ? null : items[r.item];
    final before = r.outAt ?? clock.now();
    final cleaned = i?.cleanings.where((c) => !c.at.isAfter(before)).lastOrNull;
    return EqRental(
      id: r.id,
      shop: shopNames[r.org],
      forName: r.forName,
      kind: r.kind,
      item: i?.name,
      serial: i?.serial,
      dayPaise: i?.dayPaise,
      depositPaise: i?.depositPaise,
      fromDay: r.fromDay,
      days: r.days,
      address: r.address,
      pincode: r.pincode,
      words: r.words,
      status: r.status,
      reason: r.reason,
      depositTaken: r.depositTaken,
      depositBack: r.depositBack,
      condition: r.condition,
      outBy: r.outBy,
      backBy: r.backBy,
      askedAt: r.askedAt,
      confirmedAt: r.confirmedAt,
      outAt: r.outAt,
      returnedAt: r.returnedAt,
      cleaned: cleaned,
    );
  }

  String? _words(String? w) {
    final t = (w ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.isEmpty ? null : t;
  }

  // ---------------------------------------------------------------------------------------------------------- the shop
  @override
  Future<MAnswer<EqBoard>> board(String o) => _step('equipment_board', () {
    final rider = _role == TeamRole.delivery;
    final list =
        rentals.values
            .where(
              (r) =>
                  r.org == o &&
                  (!rider || r.status == RentStatus.confirmed || r.status == RentStatus.out) &&
                  (r.status.open || clock.now().difference(r.closedAt ?? clock.now()) < const Duration(days: 14)),
            )
            .toList()
          ..sort((a, b) {
            if (a.status.open != b.status.open) return a.status.open ? -1 : 1;
            final d = a.fromDay.compareTo(b.fromDay);
            return d != 0 ? d : a.askedAt.compareTo(b.askedAt);
          });
    final its = items.values.where((i) => i.org == o && i.status != ItemStatus.retired).toList()
      ..sort((a, b) {
        final k = a.kind.index.compareTo(b.kind.index);
        return k != 0 ? k : '${a.name}${a.serial}'.compareTo('${b.name}${b.serial}');
      });
    return MAnswer.ok(
      EqBoard(
        role: _role,
        items: rider ? const [] : [for (final i in its) _item(i)],
        rentals: [for (final r in list) _rental(r)],
      ),
    );
  });

  @override
  Future<MAnswer<String>> saveItem(
    String o,
    String? id, {
    required EqKind kind,
    required String name,
    String? serial,
    required int dayPaise,
    required int depositPaise,
    ItemStatus? status,
  }) => _step('equipment_item_save', () {
    if (_role != TeamRole.owner) return const MAnswer.no('owner_only');
    final n = _words(name);
    if (n == null || n.length < 2 || n.length > 80) return const MAnswer.no('field_invalid:name');
    final s = _words(serial)?.toUpperCase();
    if (s != null && (s.length < 2 || s.length > 40)) return const MAnswer.no('field_invalid:serial');
    if (dayPaise < 0 || dayPaise > 10000000 || depositPaise < 0 || depositPaise > 50000000) {
      return const MAnswer.no('field_invalid:price');
    }
    if (s != null && items.values.any((i) => i.org == o && i.serial?.toUpperCase() == s && i.id != id)) {
      return const MAnswer.no('item_exists');
    }
    if (id == null) {
      final nid = 'it-m${++_n}';
      items[nid] = _Item(nid, o, kind, n, s, dayPaise, depositPaise, ItemStatus.cleaning);
      return MAnswer.ok(nid);
    }
    final i = items[id];
    if (i == null || i.org != o) return const MAnswer.no('not_found');
    if (status != null && !const [ItemStatus.repair, ItemStatus.retired, ItemStatus.cleaning].contains(status)) {
      return const MAnswer.no('field_invalid:status');
    }
    if (status != null && status != i.status && (i.status == ItemStatus.held || i.status == ItemStatus.out)) {
      return const MAnswer.no('item_busy');
    }
    i
      ..kind = kind
      ..name = n
      ..serial = s
      ..dayPaise = dayPaise
      ..depositPaise = depositPaise
      ..status = status ?? i.status;
    return MAnswer.ok(i.id);
  });

  @override
  Future<MAnswer<EqItem>> clean(String item, String how) => _step('equipment_clean', () {
    final i = items[item];
    if (i == null) return const MAnswer.no('not_found');
    if (_role != TeamRole.owner && _role != TeamRole.counter) return const MAnswer.no('not_your_part');
    if (i.status != ItemStatus.cleaning && i.status != ItemStatus.repair) return const MAnswer.no('not_to_clean');
    final h = _words(how);
    if (h == null || h.length < 2 || h.length > 300) return const MAnswer.no('field_invalid:how');
    i
      ..cleanings.add(EqCleaning(by: staffName, how: h, at: clock.now()))
      ..status = ItemStatus.free;
    return MAnswer.ok(_item(i));
  });

  @override
  Future<MAnswer<bool>> step(String rental, String step, {String? item, String? words, int? rupees}) =>
      _step('equipment_step', () {
        final r = rentals[rental];
        if (r == null) return const MAnswer.no('not_found');
        if ((step == 'confirm' || step == 'decline') && _role != TeamRole.owner && _role != TeamRole.counter) {
          return const MAnswer.no('not_your_part');
        }
        final w = _words(words);
        if (w != null && w.length > 300) return const MAnswer.no('field_invalid:words');
        final now = clock.now();
        switch (step) {
          case 'confirm':
            if (r.status != RentStatus.asked) return const MAnswer.no('too_late');
            final i = items[item];
            if (i == null || i.org != r.org || i.status != ItemStatus.free || i.kind != r.kind) {
              return const MAnswer.no('item_unavailable');
            }
            i.status = ItemStatus.held;
            r
              ..status = RentStatus.confirmed
              ..item = i.id
              ..confirmedAt = now;
          case 'decline':
            if (r.status != RentStatus.asked && r.status != RentStatus.confirmed) return const MAnswer.no('too_late');
            if (w == null || w.length < 2) return const MAnswer.no('field_invalid:words');
            _release(r);
            r
              ..status = RentStatus.declined
              ..reason = w
              ..closedAt = now;
          case 'out':
            if (r.status != RentStatus.confirmed) return const MAnswer.no('not_confirmed');
            if (rupees == null || rupees < 0 || rupees > 500000) return const MAnswer.no('field_invalid:deposit');
            items[r.item]?.status = ItemStatus.out;
            r
              ..status = RentStatus.out
              ..depositTaken = rupees
              ..outAt = now
              ..outBy = staffName;
          case 'back':
            if (r.status != RentStatus.out) return const MAnswer.no('not_out');
            if (rupees == null || rupees < 0 || rupees > (r.depositTaken ?? 0)) {
              return const MAnswer.no('field_invalid:deposit_back');
            }
            items[r.item]?.status = ItemStatus.cleaning;
            if (r.accountGone) {
              rentals.remove(r.id);
              return const MAnswer.ok(true);
            }
            r
              ..status = RentStatus.returned
              ..condition = w
              ..depositBack = rupees
              ..returnedAt = now
              ..closedAt = now
              ..backBy = staffName;
          default:
            return const MAnswer.no('field_invalid:step');
        }
        return const MAnswer.ok(true);
      });

  void _release(_Rental r) {
    final i = items[r.item];
    if (i != null && i.status == ItemStatus.held) i.status = ItemStatus.free;
  }

  // ------------------------------------------------------------------------------------------------------- the patient
  @override
  Future<MAnswer<List<EqShop>>> shops() => _step('equipment_shops', () {
    final out = <EqShop>[];
    for (final e in shopNames.entries) {
      final its = items.values.where((i) => i.org == e.key && i.status != ItemStatus.retired).toList();
      if (its.isEmpty) continue;
      out.add(
        EqShop(
          id: e.key,
          name: e.value,
          city: 'Ahmedabad',
          kinds: [
            for (final k in EqKind.values)
              if (its.any((i) => i.kind == k))
                (
                  kind: k,
                  free: its.where((i) => i.kind == k && i.status == ItemStatus.free).length,
                  dayPaise: its.where((i) => i.kind == k).map((i) => i.dayPaise).reduce((a, b) => a < b ? a : b),
                  depositPaise: its
                      .where((i) => i.kind == k)
                      .map((i) => i.depositPaise)
                      .reduce((a, b) => a < b ? a : b),
                ),
          ],
        ),
      );
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return MAnswer.ok(out);
  });

  /// The patient has agreed to care (consent_needed otherwise).
  bool careConsent = true;

  @override
  Future<MAnswer<EqRental>> ask(EqAsk a) => _step('equipment_ask', () {
    if (!careConsent) return const MAnswer.no('consent_needed');
    if (!shopNames.containsKey(a.shop)) return const MAnswer.no('shop_unavailable');
    if (!items.values.any((i) => i.org == a.shop && i.kind == a.kind && i.status != ItemStatus.retired)) {
      return const MAnswer.no('field_invalid:kind');
    }
    final day = DateTime.utc(a.fromDay.year, a.fromDay.month, a.fromDay.day);
    if (day.isBefore(_today) || day.isAfter(_today.add(const Duration(days: 14)))) {
      return const MAnswer.no('field_invalid:day');
    }
    if (a.days < 1 || a.days > 90) return const MAnswer.no('field_invalid:days');
    final addr = _words(a.address);
    if (addr == null || addr.length < 10 || addr.length > 200) return const MAnswer.no('field_invalid:address');
    final pin = a.pincode.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(pin)) return const MAnswer.no('field_invalid:pincode');
    final w = _words(a.words);
    if (w != null && (w.length < 2 || w.length > 300)) return const MAnswer.no('field_invalid:words');
    if (rentals.values.any(
      (r) =>
          r.mine &&
          r.org == a.shop &&
          r.kind == a.kind &&
          (r.status == RentStatus.asked || r.status == RentStatus.confirmed),
    )) {
      return const MAnswer.no('already_asked');
    }
    final r = _Rental(
      id: 'mine-${++_n + 1}',
      org: a.shop,
      forName: 'Priya Sharma',
      kind: a.kind,
      fromDay: day,
      days: a.days,
      address: addr,
      pincode: pin,
      words: w,
      mine: true,
    );
    rentals[r.id] = r;
    return MAnswer.ok(_rental(r));
  });

  @override
  Future<MAnswer<List<EqRental>>> mine() => _step('my_rentals', () {
    final list = rentals.values.where((r) => r.mine).toList()
      ..sort((a, b) {
        if (a.status.open != b.status.open) return a.status.open ? -1 : 1;
        return b.askedAt.compareTo(a.askedAt);
      });
    return MAnswer.ok([for (final r in list) _rental(r)]);
  });

  @override
  Future<MAnswer<bool>> cancel(String rental) => _step('equipment_cancel', () {
    final r = rentals[rental];
    if (r == null || !r.mine) return const MAnswer.no('not_found');
    if (!r.status.cancellable) return const MAnswer.no('too_late');
    _release(r);
    r
      ..status = RentStatus.cancelled
      ..closedAt = clock.now();
    return const MAnswer.ok(true);
  });

  /// The patient's account went: a rental not out goes too; one out waits for the item to come back (EQ-09).
  void accountGone() {
    for (final r in rentals.values.where((r) => r.mine).toList()) {
      if (r.status == RentStatus.out) {
        r
          ..mine = false
          ..accountGone = true;
      } else {
        _release(r);
        rentals.remove(r.id);
      }
    }
  }
}
