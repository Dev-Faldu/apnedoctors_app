import 'package:clock/clock.dart';

import '../book/book.dart' show istDay;
import 'bloodbank.dart';
import 'partners.dart' show MAnswer, TeamRole;

class _Bag {
  _Bag(this.id, this.org, this.bagNo, this.group, this.component, this.collectedOn, this.expiresOn, {this.volumeMl});
  final String id;
  final String org;
  final String bagNo;
  final BloodGroup group;
  final BloodComponent component;
  final DateTime collectedOn;
  final DateTime expiresOn;
  final int? volumeMl;
  BagStatus status = BagStatus.available;
  String? request;
  String? reason;
  DateTime changedAt = clock.now();
}

class _Req {
  _Req({
    required this.id,
    required this.org,
    required this.forName,
    this.age,
    this.group,
    required this.component,
    required this.units,
    required this.neededOn,
    this.urgent = false,
    this.note,
    this.doctor = 'Anjali Mehta',
    this.mine = true,
    DateTime? sentAt,
  }) : sentAt = sentAt ?? clock.now();
  final String id;
  final String org;
  final String forName;
  final int? age;
  final BloodGroup? group;
  final BloodComponent component;
  final int units;
  final DateTime neededOn;
  final bool urgent;
  final String? note;
  final String doctor;

  /// Sent by the doctor signed in (the Pro side).
  final bool mine;
  XmStatus status = XmStatus.sent;
  String? words;
  String? matchedBy;
  DateTime sentAt;
  DateTime? sampleAt, matchedAt, reservedAt, issuedAt, closedAt;
}

/// Red Cross Blood Centre in Ahmedabad, in memory, keeping the deployed migration's rules (`20261224210000_blood_bank`,
/// BB-01–BB-10): its bags as printed, counted by group and component; Dr Anjali Mehta's cross-match requests; each step
/// by the centre's staff; the doctor's own side. Signed in as a member with [role] (a technician, Neha Joshi, by default).
class MemoryBloodBankService implements BloodBankService {
  MemoryBloodBankService({TeamRole role = TeamRole.technician, this.doctorMe = true, this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  factory MemoryBloodBankService.sample({TeamRole role = TeamRole.technician}) =>
      MemoryBloodBankService(role: role).._seed();

  TeamRole _role;
  TeamRole get role => _role;

  /// The signed-in person is a verified doctor (the Pro side).
  bool doctorMe;
  bool offline;
  void actAs(TeamRole r) => _role = r;

  static const org = 'o-blood';
  static const name = 'Red Cross Blood Centre';
  final calls = <String>[];
  final bags = <String, _Bag>{};
  final requests = <String, _Req>{};
  final centreNames = <String, String>{org: name, 'o-prathama': 'Prathama Blood Centre'};

  /// The doctor's visits a request can be for: id → (name, age).
  final visits = <String, (String, int?)>{'v-meera': ('Meera Shah', 29), 'v-ravi': ('Ravi Kumar', 41)};
  int _n = 0;
  String staffName = 'Neha Joshi';

  DateTime get _today => istDay(clock.now());

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  void _seed() {
    final t = _today;
    DateTime d(int days) => t.add(Duration(days: days));
    void bag(String no, BloodGroup g, BloodComponent c, int expiresIn, {int collected = 5, int? ml = 350}) {
      final id = 'bag-${++_n}';
      bags[id] = _Bag(id, org, no, g, c, d(-collected), d(expiresIn), volumeMl: ml);
    }

    const prbc = BloodComponent.packedRedCells;
    bag('RC-24-00117', BloodGroup.bPos, prbc, 24);
    bag('RC-24-00118', BloodGroup.bPos, prbc, 31);
    bag('RC-24-00121', BloodGroup.bPos, prbc, 3);
    bag('RC-24-00122', BloodGroup.oPos, prbc, 18);
    bag('RC-24-00123', BloodGroup.oPos, prbc, 26);
    bag('RC-24-00124', BloodGroup.oNeg, prbc, 12);
    bag('RC-24-00125', BloodGroup.aPos, prbc, 20);
    bag('RC-24-00126', BloodGroup.aPos, prbc, 9);
    bag('RC-24-00127', BloodGroup.abPos, prbc, 15);
    bag('RC-24-00131', BloodGroup.oPos, BloodComponent.platelets, 2, collected: 2, ml: 60);
    bag('RC-24-00132', BloodGroup.bPos, BloodComponent.platelets, 4, collected: 1, ml: 60);
    bag('RC-24-00133', BloodGroup.aPos, BloodComponent.plasma, 300, collected: 20, ml: 200);
    // run out on the shelf: counted apart, never as available
    bag('RC-24-00099', BloodGroup.bNeg, prbc, -1, collected: 40);
    requests['xr-1'] =
        _Req(
            id: 'xr-1',
            org: org,
            forName: 'Fatima Shaikh',
            age: 34,
            group: BloodGroup.bPos,
            component: prbc,
            units: 2,
            neededOn: d(1),
            note: 'Hb 6.8 this morning. Day care tomorrow, bed 4.',
            sentAt: clock.now().subtract(const Duration(hours: 2)),
          )
          ..status = XmStatus.sampleReceived
          ..sampleAt = clock.now().subtract(const Duration(minutes: 50));
    requests['xr-2'] = _Req(
      id: 'xr-2',
      org: org,
      forName: 'Ravi Kumar',
      age: 41,
      group: BloodGroup.oPos,
      component: BloodComponent.platelets,
      units: 1,
      neededOn: d(0),
      urgent: true,
      note: 'Platelets 18,000 on today’s count.',
      sentAt: clock.now().subtract(const Duration(minutes: 20)),
    );
    final short =
        _Req(
            id: 'xr-3',
            org: org,
            forName: 'Lata Joshi',
            age: 58,
            group: BloodGroup.aPos,
            component: prbc,
            units: 2,
            neededOn: d(1),
            doctor: 'Nandini Rao',
            mine: false,
            sentAt: clock.now().subtract(const Duration(hours: 5)),
          )
          ..status = XmStatus.short
          ..words = 'One unit of A+ is cross-matched. The second comes from the regional bank tomorrow morning.'
          ..matchedBy = 'Neha Joshi'
          ..sampleAt = clock.now().subtract(const Duration(hours: 4))
          ..matchedAt = clock.now().subtract(const Duration(hours: 3))
          ..reservedAt = clock.now().subtract(const Duration(hours: 3));
    requests['xr-3'] = short;
    final a = bags.values.firstWhere((b) => b.bagNo == 'RC-24-00126');
    a
      ..status = BagStatus.reserved
      ..request = 'xr-3';
    requests['xr-4'] =
        _Req(
            id: 'xr-4',
            org: org,
            forName: 'Gopal Das',
            age: 66,
            group: BloodGroup.oPos,
            component: prbc,
            units: 1,
            neededOn: d(-1),
            sentAt: clock.now().subtract(const Duration(days: 1, hours: 4)),
          )
          ..status = XmStatus.issued
          ..matchedBy = 'Neha Joshi'
          ..sampleAt = clock.now().subtract(const Duration(days: 1, hours: 3))
          ..matchedAt = clock.now().subtract(const Duration(days: 1, hours: 2))
          ..reservedAt = clock.now().subtract(const Duration(days: 1, hours: 2))
          ..issuedAt = clock.now().subtract(const Duration(days: 1))
          ..closedAt = clock.now().subtract(const Duration(days: 1));
    final given = _Bag('bag-${++_n}', org, 'RC-24-00090', BloodGroup.oPos, prbc, d(-12), d(20))
      ..status = BagStatus.issued
      ..request = 'xr-4';
    bags[given.id] = given;
  }

  bool _expired(_Bag b) => b.expiresOn.isBefore(_today);

  BloodBag _bag(_Bag b) => BloodBag(
    id: b.id,
    bagNo: b.bagNo,
    group: b.group,
    component: b.component,
    volumeMl: b.volumeMl,
    collectedOn: b.collectedOn,
    expiresOn: b.expiresOn,
    status: b.status,
    requestId: b.request,
    discardedReason: b.reason,
    expired: _expired(b),
  );

  XmRequest _req(_Req q) => XmRequest(
    id: q.id,
    bank: centreNames[q.org],
    doctor: q.doctor,
    registration: q.doctor == 'Anjali Mehta' ? 'G-24518' : 'G-31877',
    forName: q.forName,
    age: q.age,
    group: q.group,
    component: q.component,
    units: q.units,
    neededOn: q.neededOn,
    urgent: q.urgent,
    note: q.note,
    status: q.status,
    bankWords: q.words,
    matchedBy: q.matchedBy,
    sentAt: q.sentAt,
    sampleAt: q.sampleAt,
    matchedAt: q.matchedAt,
    reservedAt: q.reservedAt,
    issuedAt: q.issuedAt,
    closedAt: q.closedAt,
    heldTill: q.status == XmStatus.reserved || q.status == XmStatus.short
        ? DateTime.utc(q.neededOn.year, q.neededOn.month, q.neededOn.day, 12, 30)
        : null,
    bags: [
      for (final b in bags.values.where((b) => b.request == q.id).toList()..sort((a, b) => a.bagNo.compareTo(b.bagNo)))
        _bag(b),
    ],
  );

  List<BloodCount> _counts(String o) {
    final out = <(BloodGroup, BloodComponent), (int, int)>{};
    for (final b in bags.values) {
      if (b.org != o || b.status != BagStatus.available || _expired(b)) continue;
      final k = (b.group, b.component);
      final soon = !b.expiresOn.isAfter(_today.add(const Duration(days: 7)));
      final (n, s) = out[k] ?? (0, 0);
      out[k] = (n + 1, s + (soon ? 1 : 0));
    }
    final list =
        [
          for (final e in out.entries)
            BloodCount(group: e.key.$1, component: e.key.$2, available: e.value.$1, expiring: e.value.$2),
        ]..sort(
          (a, b) => a.component.key == b.component.key
              ? a.group.key.compareTo(b.group.key)
              : a.component.key.compareTo(b.component.key),
        );
    return list;
  }

  bool get _changes => _role == TeamRole.owner || _role == TeamRole.technician;

  // ------------------------------------------------------------------------------------------------------- the centre
  @override
  Future<MAnswer<BloodStock>> stock(String o) => _step('blood_stock', () {
    final list =
        bags.values
            .where(
              (b) =>
                  b.org == o &&
                  (b.status == BagStatus.available ||
                      b.status == BagStatus.reserved ||
                      clock.now().difference(b.changedAt) < const Duration(days: 30)),
            )
            .toList()
          ..sort(
            (a, b) => a.expiresOn == b.expiresOn ? a.bagNo.compareTo(b.bagNo) : a.expiresOn.compareTo(b.expiresOn),
          );
    return MAnswer.ok(
      BloodStock(
        role: _role,
        mayChange: _changes,
        counts: _counts(o),
        expired: bags.values.where((b) => b.org == o && b.status == BagStatus.available && _expired(b)).length,
        bags: [for (final b in list) _bag(b)],
      ),
    );
  });

  @override
  Future<MAnswer<String>> addBag(
    String o, {
    required String bagNo,
    required BloodGroup group,
    required BloodComponent component,
    int? volumeMl,
    required DateTime collectedOn,
    required DateTime expiresOn,
  }) => _step('blood_unit_add', () {
    if (!_changes) return const MAnswer.no('not_your_part');
    final no = bagNo.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (no.length < 3 || no.length > 30) return const MAnswer.no('field_invalid:bag');
    if (volumeMl != null && (volumeMl < 10 || volumeMl > 600)) return const MAnswer.no('field_invalid:volume');
    if (collectedOn.isAfter(_today)) return const MAnswer.no('field_invalid:collected');
    if (expiresOn.isBefore(collectedOn)) return const MAnswer.no('field_invalid:expires');
    if (expiresOn.isBefore(_today)) return const MAnswer.no('expired');
    if (bags.values.any((b) => b.org == o && b.bagNo == no)) return const MAnswer.no('unit_exists');
    final id = 'bag-${++_n}';
    bags[id] = _Bag(id, o, no, group, component, collectedOn, expiresOn, volumeMl: volumeMl);
    return MAnswer.ok(id);
  });

  @override
  Future<MAnswer<bool>> discard(String bag, String reason) => _step('blood_unit_discard', () {
    final b = bags[bag];
    if (b == null) return const MAnswer.no('not_found');
    if (!_changes) return const MAnswer.no('not_your_part');
    if (b.status != BagStatus.available) return const MAnswer.no('not_available');
    final w = reason.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (w.length < 2 || w.length > 120) return const MAnswer.no('field_invalid:reason');
    b
      ..status = BagStatus.discarded
      ..reason = w
      ..changedAt = clock.now();
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<XmBoard>> board(String o) => _step('blood_requests_board', () {
    final list =
        requests.values
            .where(
              (q) =>
                  q.org == o &&
                  (q.status.open || clock.now().difference(q.closedAt ?? clock.now()) < const Duration(days: 14)),
            )
            .toList()
          ..sort((a, b) {
            if (a.status.open != b.status.open) return a.status.open ? -1 : 1;
            if (a.urgent != b.urgent) return a.urgent ? -1 : 1;
            final n = a.neededOn.compareTo(b.neededOn);
            return n != 0 ? n : a.sentAt.compareTo(b.sentAt);
          });
    return MAnswer.ok(XmBoard(role: _role, requests: [for (final q in list) _req(q)]));
  });

  void _free(String id) {
    for (final b in bags.values.where((b) => b.request == id && b.status == BagStatus.reserved)) {
      b
        ..status = BagStatus.available
        ..request = null
        ..changedAt = clock.now();
    }
  }

  @override
  Future<MAnswer<XmRequest>> step(String request, String step, {String? words, List<String>? bags}) =>
      _step('blood_request_step', () {
        final q = requests[request];
        if (q == null) return const MAnswer.no('not_found');
        if (_role == TeamRole.counter && step != 'sample') return const MAnswer.no('not_your_part');
        final w = (words ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
        final said = w.isEmpty ? null : w;
        if (said != null && (said.length < 2 || said.length > 300)) return const MAnswer.no('field_invalid:words');
        switch (step) {
          case 'sample':
            if (q.status != XmStatus.sent) return const MAnswer.no('too_late');
            q
              ..status = XmStatus.sampleReceived
              ..sampleAt = clock.now();
          case 'matched':
            if (q.status != XmStatus.sampleReceived) return const MAnswer.no('no_sample');
            q
              ..status = XmStatus.crossMatched
              ..matchedAt = clock.now()
              ..matchedBy = staffName;
          case 'reserve':
            if (q.status != XmStatus.crossMatched && q.status != XmStatus.short) return const MAnswer.no('not_matched');
            final picked = bags ?? const <String>[];
            if (picked.isEmpty) return const MAnswer.no('field_invalid:units');
            if (picked.toSet().length != picked.length ||
                picked.any((id) {
                  final b = this.bags[id];
                  return b == null ||
                      b.org != q.org ||
                      b.status != BagStatus.available ||
                      _expired(b) ||
                      b.component != q.component;
                })) {
              return const MAnswer.no('unit_unavailable');
            }
            final held = this.bags.values.where((b) => b.request == q.id && b.status == BagStatus.reserved).length;
            if (held + picked.length > q.units) return const MAnswer.no('too_many');
            if (held + picked.length < q.units && said == null) return const MAnswer.no('field_invalid:words');
            for (final id in picked) {
              this.bags[id]!
                ..status = BagStatus.reserved
                ..request = q.id
                ..changedAt = clock.now();
            }
            final full = held + picked.length == q.units;
            q
              ..status = full ? XmStatus.reserved : XmStatus.short
              ..words = full ? null : said
              ..reservedAt = clock.now();
          case 'short':
            if (q.status != XmStatus.sampleReceived && q.status != XmStatus.crossMatched) {
              return const MAnswer.no('too_late');
            }
            if (said == null) return const MAnswer.no('field_invalid:words');
            q
              ..status = XmStatus.short
              ..words = said;
          case 'issue':
            if (q.status != XmStatus.reserved) return const MAnswer.no('not_reserved');
            for (final b in this.bags.values.where((b) => b.request == q.id && b.status == BagStatus.reserved)) {
              b
                ..status = BagStatus.issued
                ..changedAt = clock.now();
            }
            q
              ..status = XmStatus.issued
              ..issuedAt = clock.now()
              ..closedAt = clock.now();
          case 'decline':
            if (!const [
              XmStatus.sent,
              XmStatus.sampleReceived,
              XmStatus.crossMatched,
              XmStatus.short,
            ].contains(q.status)) {
              return const MAnswer.no('too_late');
            }
            if (said == null) return const MAnswer.no('field_invalid:words');
            _free(q.id);
            q
              ..status = XmStatus.declined
              ..words = said
              ..closedAt = clock.now();
          default:
            return const MAnswer.no('field_invalid:step');
        }
        return MAnswer.ok(_req(q));
      });

  // ------------------------------------------------------------------------------------------------------- the doctor
  @override
  Future<MAnswer<List<BloodCentre>>> centres() => _step('blood_banks', () {
    if (!doctorMe) return const MAnswer.no('not_a_verified_doctor');
    final list = [
      for (final e in centreNames.entries)
        BloodCentre(id: e.key, name: e.value, city: 'Ahmedabad', counts: _counts(e.key)),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return MAnswer.ok(list);
  });

  @override
  Future<MAnswer<XmRequest>> send(XmAsk a) => _step('blood_request_send', () {
    if (!doctorMe) return const MAnswer.no('not_a_verified_doctor');
    final v = visits[a.visit];
    if (v == null || !centreNames.containsKey(a.bank)) return const MAnswer.no('not_found');
    if (!a.consent) return const MAnswer.no('consent_needed');
    if (a.units < 1 || a.units > 4) return const MAnswer.no('field_invalid:units');
    final day = DateTime.utc(a.neededOn.year, a.neededOn.month, a.neededOn.day);
    if (day.isBefore(_today) || day.isAfter(_today.add(const Duration(days: 14)))) {
      return const MAnswer.no('field_invalid:day');
    }
    final w = (a.note ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (w.isNotEmpty && (w.length < 2 || w.length > 300)) return const MAnswer.no('field_invalid:note');
    final q = _Req(
      id: 'xr-m${++_n}',
      org: a.bank,
      forName: v.$1,
      age: v.$2,
      group: a.group,
      component: a.component,
      units: a.units,
      neededOn: day,
      urgent: a.urgent,
      note: w.isEmpty ? null : w,
    );
    requests[q.id] = q;
    return MAnswer.ok(_req(q));
  });

  @override
  Future<MAnswer<List<XmRequest>>> mine() => _step('my_blood_requests', () {
    if (!doctorMe) return const MAnswer.no('not_a_verified_doctor');
    final list = requests.values.where((q) => q.mine).toList()
      ..sort((a, b) {
        if (a.status.open != b.status.open) return a.status.open ? -1 : 1;
        final n = a.neededOn.compareTo(b.neededOn);
        return n != 0 ? n : b.sentAt.compareTo(a.sentAt);
      });
    return MAnswer.ok([for (final q in list) _req(q)]);
  });

  @override
  Future<MAnswer<bool>> cancel(String request) => _step('blood_request_cancel', () {
    final q = requests[request];
    if (!doctorMe) return const MAnswer.no('not_a_verified_doctor');
    if (q == null || !q.mine) return const MAnswer.no('not_found');
    if (const [XmStatus.issued, XmStatus.declined, XmStatus.cancelled].contains(q.status)) {
      return const MAnswer.no('too_late');
    }
    _free(q.id);
    q
      ..status = XmStatus.cancelled
      ..closedAt = clock.now();
    return const MAnswer.ok(true);
  });
}
