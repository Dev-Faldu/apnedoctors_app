import 'package:clock/clock.dart';

import '../book/book.dart' show istDay;
import 'lab.dart';
import 'partners.dart' show TeamRole;

class _Line {
  _Line(this.id, this.position, {this.written, LabTest? test}) {
    if (test != null) match(test);
  }
  final String id;
  final int position;
  final String? written;
  String? testId;
  String? name;
  int? price;
  String? tube;
  int? fasting;
  bool? canDo;

  void match(LabTest t) {
    testId = t.id;
    name = t.name;
    price = t.pricePaise;
    tube = t.tube;
    fasting = t.fastingHours;
    canDo = true;
  }

  void cant() {
    testId = null;
    name = null;
    price = null;
    tube = null;
    fasting = null;
    canDo = false;
  }

  LabLine get line => LabLine(
    id: id,
    written: written,
    testId: testId,
    name: name,
    pricePaise: price,
    tube: tube,
    fastingHours: fasting,
    canDo: canDo,
  );
}

class _Sample {
  _Sample(this.id, this.barcode, this.tube, this.collectedAt);
  final String id;
  final String barcode;
  final String tube;
  final DateTime collectedAt;
  DateTime? receivedAt;
  DateTime? replacedAt;
  bool? volumeOk;
  bool? rightTube;
  bool? haemolysed;
  String? rejected;
  String? words;

  LabSample get sample => LabSample(
    id: id,
    barcode: barcode,
    tube: tube,
    collectedAt: collectedAt,
    receivedAt: receivedAt,
    replacedAt: replacedAt,
    volumeOk: volumeOk,
    rightTube: rightTube,
    haemolysed: haemolysed,
    rejected: rejected,
    rejectedWords: words,
  );
}

class _Order {
  _Order(
    this.id,
    this.org,
    this.forName,
    this.how,
    this.day,
    this.slot, {
    this.rx,
    this.doctor,
    this.address,
    this.pincode,
    this.patient = 'someone',
  });
  final String id;
  final String org;
  final String? rx;
  final String? doctor;
  final String patient;
  final String forName;
  final String how;
  DateTime day;
  String slot;
  final String? address;
  final String? pincode;
  LabStatus status = LabStatus.sent;
  String? declinedReason;
  String? declinedWords;
  String? code;
  int tries = 0;
  String? collector;
  DateTime? onWayAt;
  DateTime sentAt = clock.now();
  DateTime? acceptedAt;
  DateTime? collectedAt;
  DateTime? receivedAt;
  DateTime? signedAt;
  String? signer;
  String? note;
  DateTime? notedAt;
  final lines = <_Line>[];
  final samples = <_Sample>[];
  final results = <LabResult>[];

  int get total => lines.where((l) => l.canDo == true).fold(0, (s, l) => s + (l.price ?? 0));
  DateTime? get testingAt => results.isEmpty ? null : results.map((r) => r.at).reduce((a, b) => a.isBefore(b) ? a : b);
}

class _Critical {
  _Critical(this.id, this.org, this.order, this.result, this.step, this.stepAt);
  final String id;
  final String org;
  final String order;
  final String result;
  String step;
  DateTime stepAt;
  DateTime? ackedAt;
  String? ackedName;
  final DateTime createdAt = clock.now();
  final log = <({String kind, String step, String? who, DateTime at})>[];
}

class _Qc {
  _Qc(this.id, this.test, this.level, this.value, this.mean, this.sd, this.rule, this.at);
  final String id;
  final String test;
  final int level;
  final num value;
  final num mean;
  final num sd;
  final String? rule;
  final DateTime at;
  num get z => (value - mean) / sd;
}

/// The lab's orders as the server keeps them, in memory, with the server's own rules and refusal words: for the
/// atlas, the screen tests and the journeys. [role] is the lab member signed in, [me] their id; [doctorMe] makes this
/// phone the ordering doctor (Dr Asha Rao) for L5 and R17. The patient is always "you".
class MemoryLabService implements LabService {
  MemoryLabService({TeamRole role = TeamRole.owner, this.me = 'me', this.doctorMe = false, this.offline = false})
    // ignore: prefer_initializing_formals
    : _role = role;

  /// Pathcare Labs (NABL, home collection) and Sunrise Diagnostics in Ahmedabad; Pathcare's tests, team (Anita the
  /// owner, Rakesh the pathologist, Ravi a collector, as in the partners sample) and orders in every state for L1–L6,
  /// COLROUTE, QFLAG and CHAIN; Kamla's prescription from Dr Asha Rao (CBC, Sugar fasting,
  /// Vitamin D) for M6.
  factory MemoryLabService.sample({
    TeamRole role = TeamRole.owner,
    String me = 'me',
    bool doctorMe = false,
    bool offline = false,
  }) {
    final s = MemoryLabService(role: role, me: me, doctorMe: doctorMe, offline: offline);
    s._seed();
    return s;
  }

  TeamRole _role;
  TeamRole get role => _role;

  /// Signs in as the sample lab's member with [r] (the journeys move between the counter, the bench and the pathologist).
  void actAs(TeamRole r) => _role = r;

  /// Who is signed in: [me] when it names someone outside the lab, else the sample member with [role].
  final String me;
  static const _memberIds = {
    TeamRole.owner: 'u-anita',
    TeamRole.pathologist: 'u-rakesh',
    TeamRole.technician: 'u-sunita',
    TeamRole.collector: 'u-ravi',
    TeamRole.counter: 'u-meena',
  };
  String get _self => me == 'me' ? (_memberIds[_role] ?? me) : me;
  final bool doctorMe;
  bool offline;

  /// Every function called, in order (the tests read it).
  final calls = <String>[];

  final labsKnown = <String, ({String name, String city, String? nabl})>{};
  final tests = <String, Map<String, LabTest>>{};
  final team = <String, List<({String id, String name, TeamRole role})>>{};
  final orders = <String, _Order>{};
  final criticalsKept = <String, _Critical>{};
  final qcRuns = <_Qc>[];

  /// What the lab's machines sent, by tube barcode: each reading as printed with the machine's own code.
  final machine =
      <
        String,
        List<({String id, String code, String name, String value, String? unit, String? range, String? flag})>
      >{};
  final _pulled = <String>{};

  /// Prescriptions this phone's patient can send: id → (doctor, whose, the tests written).
  final prescriptions = <String, ({String doctor, String forName, List<String> tests})>{};

  /// The orders this phone's patient sent.
  final mineIds = <String>{};
  int _n = 0;
  // never the sample's own ids (ls-1, lr-2 …)
  String _id(String p) => '$p-m${++_n}';

  DateTime get _today => istDay(clock.now());

  Future<MAnswer<T>> _step<T>(String fn, MAnswer<T> Function() body) async {
    calls.add(fn);
    if (offline) return const MAnswer.no('failed');
    return body();
  }

  void addPrescription(String id, String doctor, String forName, List<String> written) =>
      prescriptions[id] = (doctor: doctor, forName: forName, tests: written);

  // --------------------------------------------------------------------------------------------------- the sample day
  void _seed() {
    labsKnown['o-path'] = (name: 'Pathcare Labs', city: 'Ahmedabad', nabl: 'MC-4411');
    labsKnown['o-sun'] = (name: 'Sunrise Diagnostics', city: 'Ahmedabad', nabl: null);
    tests['o-path'] = {
      for (final t in const [
        LabTest(
          id: 't-cbc',
          name: 'Complete blood count',
          also: ['CBC', 'Haemogram'],
          pricePaise: 35000,
          tube: 'EDTA (purple)',
          reportHours: 6,
          code: 'HGB',
          deltaPct: 20,
        ),
        LabTest(
          id: 't-glu',
          name: 'Glucose, fasting',
          also: ['FBS', 'Sugar fasting', 'Fasting sugar'],
          pricePaise: 12000,
          tube: 'Fluoride (grey)',
          fastingHours: 10,
          reportHours: 6,
          code: 'GLU',
          criticalLow: 40,
          criticalHigh: 450,
          criticalUnit: 'mg/dL',
        ),
        LabTest(
          id: 't-a1c',
          name: 'HbA1c',
          also: ['Glycated haemoglobin'],
          pricePaise: 45000,
          tube: 'EDTA (purple)',
          code: 'A1C',
        ),
        LabTest(id: 't-lipid', name: 'Lipid profile', pricePaise: 60000, tube: 'Serum (yellow)', fastingHours: 12),
        LabTest(
          id: 't-tsh',
          name: 'TSH',
          also: ['Thyroid stimulating hormone'],
          pricePaise: 40000,
          tube: 'Serum (yellow)',
          home: false,
        ),
        LabTest(
          id: 't-vitd',
          name: 'Vitamin D (25-OH)',
          also: ['Vitamin D', 'Vit D'],
          pricePaise: 120000,
          tube: 'Serum (yellow)',
          reportHours: 48,
        ),
      ])
        t.id: t,
    };
    tests['o-sun'] = {
      for (final t in const [
        LabTest(id: 't-sun-cbc', name: 'CBC', pricePaise: 30000, tube: 'EDTA (purple)', reportHours: 12),
        LabTest(id: 't-sun-vitd', name: 'Vitamin D', pricePaise: 99900, tube: 'Serum (yellow)', home: false),
      ])
        t.id: t,
    };
    team['o-path'] = [
      (id: 'u-anita', name: 'Anita Joshi', role: TeamRole.owner),
      (id: 'u-rakesh', name: 'Rakesh Patel', role: TeamRole.pathologist),
      (id: 'u-sunita', name: 'Sunita Patel', role: TeamRole.technician),
      (id: 'u-ravi', name: 'Ravi Mehta', role: TeamRole.collector),
      (id: 'u-kavita', name: 'Kavita Rao', role: TeamRole.collector),
      (id: 'u-meena', name: 'Meena Desai', role: TeamRole.counter),
    ];
    final collector = team['o-path']!.firstWhere((m) => m.name == 'Ravi Mehta').id;
    final now = clock.now();
    final today = _today;
    final cat = tests['o-path']!;

    // still to check: the doctor's words, one the lab must match by hand
    orders['lo-kamla'] =
        _Order(
            'lo-kamla',
            'o-path',
            'Kamla Sharma',
            'home',
            today.add(const Duration(days: 1)),
            '07-09',
            rx: 'rx-kamla',
            doctor: 'Asha Rao',
            address: '12 Park Street, Navrangpura',
            pincode: '380009',
          )
          ..sentAt = now.subtract(const Duration(minutes: 25))
          ..lines.addAll([
            _Line('ll-1', 1, written: 'CBC', test: cat['t-cbc']),
            _Line('ll-2', 2, written: 'Sugar fasting', test: cat['t-glu']),
            _Line('ll-3', 3, written: 'Thyroid profile'),
          ]);
    // two home visits today, given to Ravi
    orders['lo-ravi'] =
        _Order(
            'lo-ravi',
            'o-path',
            'Vikram Patel',
            'home',
            today,
            '09-11',
            rx: 'rx-ravi',
            doctor: 'Asha Rao',
            address: '4 Shanti Kunj, Satellite Road',
            pincode: '380015',
          )
          ..status = LabStatus.accepted
          ..code = 'R4V8PX'
          ..collector = collector
          ..sentAt = now.subtract(const Duration(hours: 20))
          ..acceptedAt = now.subtract(const Duration(hours: 19))
          ..lines.addAll([
            _Line('ll-4', 1, written: 'HbA1c', test: cat['t-a1c']),
            _Line('ll-5', 2, written: 'FBS', test: cat['t-glu']),
          ]);
    orders['lo-kiran'] =
        _Order(
            'lo-kiran',
            'o-path',
            'Kiran Desai',
            'home',
            today,
            '17-19',
            address: '22 Ashram Road, Usmanpura',
            pincode: '380013',
          )
          ..status = LabStatus.accepted
          ..code = 'K2M9TW'
          ..sentAt = now.subtract(const Duration(hours: 5))
          ..acceptedAt = now.subtract(const Duration(hours: 4))
          ..lines.add(_Line('ll-6', 1, test: cat['t-lipid']));
    // at the desk: two tubes to check
    orders['lo-meera'] =
        _Order('lo-meera', 'o-path', 'Meera Iyer', 'lab', today, '07-09', rx: 'rx-meera', doctor: 'Asha Rao')
          ..status = LabStatus.collected
          ..sentAt = now.subtract(const Duration(days: 1))
          ..acceptedAt = now.subtract(const Duration(hours: 23))
          ..collectedAt = now.subtract(const Duration(minutes: 40))
          ..lines.addAll([
            _Line('ll-7', 1, written: 'CBC', test: cat['t-cbc']),
            _Line('ll-8', 2, written: 'Sugar fasting', test: cat['t-glu']),
          ])
          ..samples.addAll([
            _Sample('ls-1', 'PC-260412', 'EDTA (purple)', now.subtract(const Duration(minutes: 40))),
            _Sample('ls-2', 'PC-260413', 'Fluoride (grey)', now.subtract(const Duration(minutes: 40))),
          ]);
    machine['PC-260412'] = [
      (id: 'mr-1', code: 'HGB', name: 'Haemoglobin', value: '13.1', unit: 'g/dL', range: '12.0-15.0', flag: 'N'),
    ];
    machine['PC-260413'] = [
      (id: 'mr-2', code: 'GLU', name: 'Glucose, fasting', value: '96', unit: 'mg/dL', range: '70-99', flag: ''),
    ];
    // in testing: a value held past the director's line, a critical one going up the chain
    final old =
        _Order(
            'lo-anil-old',
            'o-path',
            'Anil Mehta',
            'lab',
            today.subtract(const Duration(days: 30)),
            '07-09',
            rx: 'rx-anil-old',
            doctor: 'Asha Rao',
          )
          ..status = LabStatus.signed
          ..sentAt = now.subtract(const Duration(days: 31))
          ..signedAt = now.subtract(const Duration(days: 30))
          ..signer = 'Rakesh Patel'
          ..lines.add(_Line('ll-9', 1, written: 'CBC', test: cat['t-cbc']));
    old.results.add(
      LabResult(
        id: 'lr-1',
        lineId: 'll-9',
        name: 'Haemoglobin',
        value: '13.0',
        unit: 'g/dL',
        range: '13.0-17.0',
        flag: 'N',
        at: now.subtract(const Duration(days: 30)),
      ),
    );
    orders[old.id] = old;
    final anil = _Order('lo-anil', 'o-path', 'Anil Mehta', 'lab', today, '07-09', rx: 'rx-anil', doctor: 'Asha Rao')
      ..status = LabStatus.testing
      ..sentAt = now.subtract(const Duration(hours: 4))
      ..acceptedAt = now.subtract(const Duration(hours: 4))
      ..collectedAt = now.subtract(const Duration(hours: 2))
      ..receivedAt = now.subtract(const Duration(minutes: 90))
      ..lines.addAll([
        _Line('ll-10', 1, written: 'CBC', test: cat['t-cbc']),
        _Line('ll-11', 2, written: 'FBS', test: cat['t-glu']),
      ])
      ..samples.addAll([
        _Sample('ls-3', 'PC-260401', 'EDTA (purple)', now.subtract(const Duration(hours: 2)))
          ..receivedAt = now.subtract(const Duration(minutes: 90))
          ..volumeOk = true
          ..rightTube = true
          ..haemolysed = false,
        _Sample('ls-4', 'PC-260402', 'Fluoride (grey)', now.subtract(const Duration(hours: 2)))
          ..receivedAt = now.subtract(const Duration(minutes: 90))
          ..volumeOk = true
          ..rightTube = true
          ..haemolysed = false,
      ]);
    anil.results.addAll([
      LabResult(
        id: 'lr-2',
        lineId: 'll-10',
        name: 'Haemoglobin',
        value: '9.8',
        unit: 'g/dL',
        range: '13.0-17.0',
        flag: 'L',
        source: 'machine',
        at: now.subtract(const Duration(minutes: 35)),
        held: true,
        heldPct: 25,
        heldFrom: '13.0',
      ),
      LabResult(
        id: 'lr-3',
        lineId: 'll-11',
        name: 'Glucose, fasting',
        value: '32',
        unit: 'mg/dL',
        range: '70-99',
        flag: 'LL',
        source: 'machine',
        at: now.subtract(const Duration(minutes: 30)),
        critical: true,
      ),
    ]);
    orders[anil.id] = anil;
    final c = _Critical('lc-1', 'o-path', 'lo-anil', 'lr-3', 'pathologist', now.subtract(const Duration(minutes: 13)));
    c.log
      ..add((kind: 'alerted', step: 'doctor', who: 'Asha Rao', at: now.subtract(const Duration(minutes: 30))))
      ..add((kind: 'alerted', step: 'pathologist', who: null, at: now.subtract(const Duration(minutes: 13))));
    criticalsKept[c.id] = c;
    // a tube the lab couldn't use: re-collected free
    orders['lo-farah'] =
        _Order(
            'lo-farah',
            'o-path',
            'Farah Khan',
            'home',
            today,
            '15-17',
            rx: 'rx-farah',
            doctor: 'Asha Rao',
            address: '7 Law Garden, Ellisbridge',
            pincode: '380006',
          )
          ..status = LabStatus.recollect
          ..code = 'F6H3QN'
          ..sentAt = now.subtract(const Duration(days: 1))
          ..collectedAt = now.subtract(const Duration(hours: 6))
          ..lines.add(_Line('ll-12', 1, written: 'Sugar fasting', test: cat['t-glu']))
          ..samples.add(
            _Sample('ls-5', 'PC-260390', 'Fluoride (grey)', now.subtract(const Duration(hours: 6)))
              ..receivedAt = now.subtract(const Duration(hours: 5))
              ..volumeOk = true
              ..rightTube = true
              ..haemolysed = true
              ..rejected = 'haemolysed',
          );
    // signed this morning
    final priya =
        _Order('lo-priya', 'o-path', 'Priya Sharma', 'lab', today, '07-09', rx: 'rx-priya', doctor: 'Asha Rao')
          ..status = LabStatus.signed
          ..sentAt = now.subtract(const Duration(days: 1))
          ..collectedAt = now.subtract(const Duration(hours: 5))
          ..receivedAt = now.subtract(const Duration(hours: 4))
          ..signedAt = now.subtract(const Duration(hours: 1))
          ..signer = 'Rakesh Patel'
          ..lines.add(_Line('ll-13', 1, written: 'CBC', test: cat['t-cbc']));
    priya.results.add(
      LabResult(
        id: 'lr-4',
        lineId: 'll-13',
        name: 'Haemoglobin',
        value: '12.6',
        unit: 'g/dL',
        range: '12.0-15.0',
        flag: 'N',
        at: now.subtract(const Duration(hours: 2)),
      ),
    );
    orders[priya.id] = priya;
    // in testing, every value in and none held: ready for the pathologist to sign
    final sana = _Order('lo-sana', 'o-path', 'Sana Mirza', 'lab', today, '09-11', rx: 'rx-sana', doctor: 'Asha Rao')
      ..status = LabStatus.testing
      ..sentAt = now.subtract(const Duration(days: 1))
      ..collectedAt = now.subtract(const Duration(hours: 4))
      ..receivedAt = now.subtract(const Duration(hours: 3))
      ..lines.add(_Line('ll-14', 1, written: 'FBS', test: cat['t-glu']))
      ..samples.add(
        _Sample('ls-6', 'PC-260401', 'Fluoride (grey)', now.subtract(const Duration(hours: 4)))
          ..receivedAt = now.subtract(const Duration(hours: 3))
          ..volumeOk = true
          ..rightTube = true
          ..haemolysed = false,
      );
    sana.results.add(
      LabResult(
        id: 'lr-5',
        lineId: 'll-14',
        name: 'Glucose, fasting',
        value: '92',
        unit: 'mg/dL',
        range: '70-100',
        flag: 'N',
        source: 'machine',
        at: now.subtract(const Duration(hours: 1)),
      ),
    );
    orders[sana.id] = sana;

    // quality control: glucose's runs pass; TSH broke 2-2s this morning
    var i = 0;
    for (final v in [100.4, 99.1, 101.2, 98.8, 100.6]) {
      qcRuns.add(_Qc('q-${++i}', 't-glu', 1, v, 100, 2, null, now.subtract(Duration(days: 5 - i))));
    }
    qcRuns
      ..add(_Qc('q-${++i}', 't-tsh', 1, 2.42, 2.0, 0.2, '1-2s', now.subtract(const Duration(hours: 3))))
      ..add(_Qc('q-${++i}', 't-tsh', 1, 2.45, 2.0, 0.2, '2-2s', now.subtract(const Duration(hours: 2))));

    addPrescription('rx-kamla', 'Asha Rao', 'Kamla Sharma', const ['CBC', 'Sugar fasting', 'Vitamin D']);
  }

  /// One of the patient's own orders in [status], for M7 … R17 (the atlas and screen tests). [noted] the doctor's note
  /// is in; [day] past 24 hours since signing; [critical] a critical value someone in the chain has seen ([seen]).
  String patientOrder(
    LabStatus status, {
    bool home = true,
    bool self = false,
    bool noted = false,
    bool day = false,
    bool critical = false,
    bool seen = true,
    bool onWay = false,
  }) {
    final now = clock.now();
    final cat = tests['o-path']!;
    final o =
        _Order(
            _id('lo-mine'),
            'o-path',
            'Kamla Sharma',
            home ? 'home' : 'lab',
            onWay ? _today : _today.add(const Duration(days: 1)),
            '07-09',
            rx: self ? null : 'rx-kamla',
            doctor: self ? null : 'Asha Rao',
            patient: 'me',
            address: home ? '12 Park Street, Navrangpura' : null,
            pincode: home ? '380009' : null,
          )
          ..status = status
          ..sentAt = now.subtract(const Duration(hours: 3));
    o.lines.addAll([
      _Line(_id('ll'), 1, written: self ? null : 'CBC', test: cat['t-cbc']),
      _Line(_id('ll'), 2, written: self ? null : 'Sugar fasting', test: cat['t-glu']),
      if (!self) _Line(_id('ll'), 3, written: 'Vitamin D', test: cat['t-vitd']),
    ]);
    if (status.index >= LabStatus.accepted.index && status != LabStatus.declined && status != LabStatus.cancelled) {
      o.acceptedAt = now.subtract(const Duration(hours: 2));
      o.code = 'K7Q4MP';
      o.collector = team['o-path']!.firstWhere((m) => m.name == 'Ravi Mehta').id;
      if (onWay) o.onWayAt = now.subtract(const Duration(minutes: 6));
    }
    if (status == LabStatus.declined) {
      o.declinedReason = 'no_test';
    }
    if (status.index >= LabStatus.collected.index && status.index <= LabStatus.signed.index) {
      o.code = status == LabStatus.recollect ? 'M3X7PD' : null;
      o.collectedAt = now.subtract(const Duration(hours: 2));
      o.samples.add(_Sample(_id('ls'), 'PC-${260500 + _n}', 'EDTA (purple)', o.collectedAt!));
      o.samples.add(
        _Sample(_id('ls'), 'PC-${260600 + _n}', 'Fluoride (grey)', o.collectedAt!)
          ..receivedAt = status == LabStatus.collected ? null : now.subtract(const Duration(minutes: 100))
          ..rejected = status == LabStatus.recollect ? 'haemolysed' : null,
      );
    }
    if (status.index >= LabStatus.received.index && status.index <= LabStatus.signed.index) {
      o.receivedAt = now.subtract(const Duration(minutes: 100));
    }
    if (status == LabStatus.testing || status == LabStatus.signed) {
      final at = now.subtract(const Duration(minutes: 60));
      o.results.addAll([
        LabResult(
          id: _id('lr'),
          lineId: o.lines[0].id,
          name: 'Haemoglobin',
          value: '12.9',
          unit: 'g/dL',
          range: '12.0-15.0',
          flag: 'N',
          source: 'machine',
          at: at,
        ),
        LabResult(
          id: _id('lr'),
          lineId: o.lines[0].id,
          name: 'Platelets',
          value: '240',
          unit: '10^3/µL',
          range: '150-400',
          flag: 'N',
          source: 'machine',
          at: at,
        ),
        LabResult(
          id: _id('lr'),
          lineId: o.lines[1].id,
          name: 'Glucose, fasting',
          value: critical ? '38' : '112',
          unit: 'mg/dL',
          range: '70-99',
          flag: critical ? 'LL' : 'H',
          source: 'machine',
          at: at,
          critical: critical,
        ),
        if (!self)
          LabResult(
            id: _id('lr'),
            lineId: o.lines[2].id,
            name: 'Vitamin D (25-OH)',
            value: '31',
            unit: 'ng/mL',
            range: '30-100',
            flag: 'N',
            at: at,
          ),
      ]);
    }
    if (status == LabStatus.signed) {
      o.signedAt = day ? now.subtract(const Duration(hours: 25)) : now.subtract(const Duration(hours: 2));
      o.signer = 'Rakesh Patel';
      if (noted) {
        o.note = 'Your sugar is a little high. We’ll talk about it at your next visit; nothing to change before then.';
        o.notedAt = now.subtract(const Duration(minutes: 20));
      }
      if (critical) {
        final c = _Critical(
          _id('lc'),
          'o-path',
          o.id,
          o.results[2].id,
          'doctor',
          now.subtract(const Duration(hours: 2)),
        );
        if (seen) {
          c.ackedAt = now.subtract(const Duration(hours: 1, minutes: 50));
          c.ackedName = 'Asha Rao';
        }
        criticalsKept[c.id] = c;
      }
    }
    orders[o.id] = o;
    mineIds.add(o.id);
    return o.id;
  }

  // ------------------------------------------------------------------------------------------------------- helpers
  ({String id, String name, TeamRole role})? _member(String org) => team[org]?.where((m) => m.id == _self).firstOrNull;

  MAnswer<TeamRole>? _roleIn(String org) {
    if (!labsKnown.containsKey(org)) return const MAnswer.no('not_found');
    final m = _member(org);
    if (m == null) return const MAnswer.no('not_in_org');
    return MAnswer.ok(m.role);
  }

  bool _may(TeamRole r, List<TeamRole> roles) => roles.contains(r);

  String? _match(String org, String written) {
    final hits = (tests[org]?.values ?? const <LabTest>[]).where((t) => t.active && t.names(written)).toList();
    return hits.length == 1 ? hits.single.id : null;
  }

  bool _qcHeld(String test) {
    final last = <int, _Qc>{};
    for (final q in qcRuns.where((q) => q.test == test)) {
      if (last[q.level] == null || q.at.isAfter(last[q.level]!.at)) last[q.level] = q;
    }
    return last.values.any((q) => westgardRejects(q.rule));
  }

  bool _released(_Order o, LabResult r) {
    if (o.status != LabStatus.signed) return false;
    if (o.rx == null) return true;
    if (!r.critical && r.inRange) return true;
    final open = o.note != null || !o.signedAt!.isAfter(clock.now().subtract(const Duration(hours: 24)));
    if (!open) return false;
    if (!r.critical) return true;
    return criticalsKept.values.any((c) => c.result == r.id && c.ackedAt != null);
  }

  String _code() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final t = clock.now().microsecondsSinceEpoch + _n * 7919;
    return [for (var i = 0; i < 6; i++) a[(t ~/ (i + 3) + i * 13) % 32]].join();
  }

  LabOrderMine _mine(_Order o) {
    final lab = labsKnown[o.org]!;
    final signed = o.status == LabStatus.signed;
    return LabOrderMine(
      id: o.id,
      prescriptionId: o.rx,
      status: o.status,
      how: o.how,
      day: o.day,
      slot: o.slot,
      address: o.address,
      pincode: o.pincode,
      forName: o.forName,
      declinedReason: o.declinedReason,
      declinedWords: o.declinedWords,
      code: o.status == LabStatus.accepted || o.status == LabStatus.recollect ? o.code : null,
      codeLocked: (o.status == LabStatus.accepted || o.status == LabStatus.recollect) && o.tries >= 5,
      collector: team[o.org]?.where((m) => m.id == o.collector).firstOrNull?.name,
      onWayAt: o.onWayAt,
      sentAt: o.sentAt,
      acceptedAt: o.acceptedAt,
      collectedAt: o.collectedAt,
      receivedAt: o.receivedAt,
      testingAt: o.testingAt,
      signedAt: o.signedAt,
      signer: o.signer,
      lab: (id: o.org, name: lab.name, city: lab.city, nabl: lab.nabl),
      doctor: o.doctor,
      note: o.note,
      notedAt: o.notedAt,
      lines: [for (final l in o.lines) l.line],
      totalPaise: o.total,
      rejected: [
        if (o.status == LabStatus.recollect)
          for (final s in o.samples.where((s) => s.rejected != null && s.replacedAt == null))
            (tube: s.tube, why: s.rejected!, words: s.words),
      ],
      results: signed
          ? [
              for (final r in o.results)
                if (_released(o, r)) r,
            ]
          : const [],
      waiting: signed ? o.results.where((r) => !_released(o, r)).length : 0,
      releaseAt: signed && o.rx != null && o.note == null ? o.signedAt!.add(const Duration(hours: 24)) : null,
    );
  }

  LabVisit _visit(_Order o, TeamRole r) {
    final tubes = {for (final l in o.lines.where((l) => l.canDo == true)) l.tube!}.toList();
    final fasting = o.lines.where((l) => l.canDo == true).fold<int>(0, (m, l) => (l.fasting ?? 0) > m ? l.fasting! : m);
    if (r == TeamRole.collector) {
      return LabVisit(
        id: o.id,
        status: o.status,
        how: o.how,
        day: o.day,
        slot: o.slot,
        forName: o.forName,
        address: o.address,
        pincode: o.pincode,
        code: o.code,
        onWayAt: o.onWayAt,
        collectorId: o.collector,
        tubes: tubes,
        fastingHours: fasting,
      );
    }
    return LabVisit(
      id: o.id,
      status: o.status,
      how: o.how,
      day: o.day,
      slot: o.slot,
      forName: o.forName,
      address: o.address,
      pincode: o.pincode,
      onWayAt: o.onWayAt,
      collectorId: o.collector,
      collector: team[o.org]?.where((m) => m.id == o.collector).firstOrNull?.name,
      tests: o.lines.length,
      toMatch: o.lines.where((l) => l.canDo == null).length,
      self: o.rx == null,
      held: o.results.where((x) => x.held).length,
      critical: criticalsKept.values.any((c) => c.order == o.id && c.ackedAt == null),
      totalPaise: o.total,
      sentAt: o.sentAt,
      collectedAt: o.collectedAt,
      receivedAt: o.receivedAt,
      signedAt: o.signedAt,
    );
  }

  LabCritical _critical(_Critical c, bool phone) {
    final o = orders[c.order]!;
    final r = o.results.firstWhere((x) => x.id == c.result);
    return LabCritical(
      id: c.id,
      orderId: c.order,
      step: c.step,
      stepAt: c.stepAt,
      ackedAt: c.ackedAt,
      ackedName: c.ackedName,
      createdAt: c.createdAt,
      forName: o.forName,
      lab: labsKnown[o.org]!.name,
      test: o.lines.firstWhere((l) => l.id == r.lineId).name,
      result: r,
      phone: phone && c.step == 'patient' && c.ackedAt == null ? '919876543210' : null,
      log: List.of(c.log),
    );
  }

  /// A result kept with the lab's own delta line and critical list; a critical one starts the chain.
  MAnswer<LabResult> _keep(
    _Order o,
    _Line l,
    String name,
    String value,
    String? unit,
    String? range,
    String? flag,
    String source,
  ) {
    final t = tests[o.org]?[l.testId];
    final nm = name.trim();
    if (o.results.any((x) => x.lineId == l.id && x.name.toLowerCase() == nm.toLowerCase() && x.critical)) {
      return const MAnswer.no('critical_kept');
    }
    o.results.removeWhere((x) => x.lineId == l.id && x.name.toLowerCase() == nm.toLowerCase());
    final v = num.tryParse(value.trim());
    final crit =
        v != null &&
        t?.criticalUnit != null &&
        testKey(unit ?? '') == testKey(t!.criticalUnit!) &&
        ((t.criticalLow != null && v < t.criticalLow!) || (t.criticalHigh != null && v > t.criticalHigh!));
    var r = LabResult(
      id: _id('lr'),
      lineId: l.id,
      name: nm,
      value: value.trim(),
      unit: _blank(unit),
      range: _blank(range),
      flag: _blank(flag),
      source: source,
      at: clock.now(),
      critical: crit,
    );
    if (v != null && t?.deltaPct != null) {
      final earlier =
          orders.values
              .where(
                (z) =>
                    z.org == o.org &&
                    z.id != o.id &&
                    z.status == LabStatus.signed &&
                    z.patient == o.patient &&
                    z.forName.toLowerCase() == o.forName.toLowerCase(),
              )
              .toList()
            ..sort((a, b) => b.signedAt!.compareTo(a.signedAt!));
      LabResult? last;
      for (final z in earlier) {
        last = z.results.where((x) {
          final line = z.lines.firstWhere((y) => y.id == x.lineId);
          return line.testId == t!.id &&
              x.name.toLowerCase() == r.name.toLowerCase() &&
              (x.unit ?? '').toLowerCase() == (r.unit ?? '').toLowerCase() &&
              num.tryParse(x.value) != null;
        }).firstOrNull;
        if (last != null) break;
      }
      final lv = last == null ? null : num.tryParse(last.value);
      if (lv != null && lv != 0) {
        final pct = ((v - lv).abs() / lv.abs() * 100);
        if (pct >= t!.deltaPct!) {
          r = LabResult(
            id: r.id,
            lineId: r.lineId,
            name: r.name,
            value: r.value,
            unit: r.unit,
            range: r.range,
            flag: r.flag,
            source: r.source,
            at: r.at,
            held: true,
            heldPct: pct.round(),
            heldFrom: last!.value,
            critical: r.critical,
          );
        }
      }
    }
    o.results.add(r);
    if (crit) {
      final first = o.rx != null ? 'doctor' : 'pathologist';
      final c = _Critical(_id('lc'), o.org, o.id, r.id, first, clock.now());
      c.log.add((kind: 'alerted', step: first, who: first == 'doctor' ? o.doctor : null, at: clock.now()));
      criticalsKept[c.id] = c;
    }
    if (o.status == LabStatus.received) o.status = LabStatus.testing;
    return MAnswer.ok(r);
  }

  /// CHAIN, every minute on the server: a critical value nobody has seen for 15 minutes goes to the next person.
  int runChain([DateTime? at]) {
    final now = at ?? clock.now();
    var n = 0;
    for (final c in criticalsKept.values) {
      if (c.ackedAt != null || c.step == 'patient' || now.difference(c.stepAt) < chainStep) continue;
      c.step = switch (c.step) {
        'doctor' => 'pathologist',
        'pathologist' => 'owner',
        _ => 'patient',
      };
      c.stepAt = now;
      c.log.add((kind: 'alerted', step: c.step, who: null, at: now));
      n++;
    }
    return n;
  }

  // ----------------------------------------------------------------------------------------------------- the patient
  @override
  Future<MAnswer<List<LabChoice>>> labs({String? prescription, String? query}) => _step('order_labs', () {
    final written = prescription == null ? const <String>[] : prescriptions[prescription]?.tests;
    if (written == null) return const MAnswer.no('not_found');
    final q = (query ?? '').trim().toLowerCase();
    final list =
        [
          for (final e in labsKnown.entries)
            if (q.isEmpty || e.value.name.toLowerCase().contains(q) || e.value.city.toLowerCase().contains(q))
              LabChoice(
                id: e.key,
                name: e.value.name,
                city: e.value.city,
                nabl: e.value.nabl,
                home: tests[e.key]!.values.any((t) => t.active && t.home),
                tests: [
                  for (final w in written)
                    () {
                      final t = tests[e.key]![_match(e.key, w)];
                      return (
                        written: w,
                        name: t?.name,
                        pricePaise: t?.pricePaise,
                        home: t?.home,
                        fastingHours: t?.fastingHours ?? 0,
                        reportHours: t?.reportHours,
                      );
                    }(),
                ],
              ),
        ]..sort((a, b) {
          final c = b.does.compareTo(a.does);
          if (c != 0) return c;
          final p = a.totalPaise.compareTo(b.totalPaise);
          return p != 0 ? p : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    return MAnswer.ok(list);
  });

  @override
  Future<MAnswer<List<LabTest>>> testsOf(String lab) => _step('lab_tests_of', () {
    return MAnswer.ok(
      (tests[lab]?.values ?? const <LabTest>[]).where((t) => t.active).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    );
  });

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
  }) => _step('lab_send', () {
    final rx = prescription == null ? null : prescriptions[prescription];
    if (prescription != null && rx == null) return const MAnswer.no('not_found');
    if (rx != null && rx.tests.isEmpty) return const MAnswer.no('no_tests');
    if (rx == null && (tests == null || tests.isEmpty || tests.length > 12)) return const MAnswer.no('no_tests');
    if (!labsKnown.containsKey(lab)) return const MAnswer.no('lab_unavailable');
    if (how != 'home' && how != 'lab') return const MAnswer.no('field_invalid:how');
    if (!labSlots.contains(slot) || day.isAfter(_today.add(const Duration(days: 14)))) {
      return const MAnswer.no('field_invalid:slot');
    }
    if (slotPast(day, slot)) return const MAnswer.no('slot_past');
    final addr = (address ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    final pin = (pincode ?? '').replaceAll(RegExp(r'\s'), '');
    if (how == 'home') {
      if (addr.length < 10 || addr.length > 200) return const MAnswer.no('field_invalid:address');
      if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(pin)) return const MAnswer.no('field_invalid:pincode');
    }
    if (prescription != null && orders.values.any((o) => o.rx == prescription && o.patient == 'me' && o.status.live)) {
      return const MAnswer.no('already_sent');
    }
    final o = _Order(
      _id('lo'),
      lab,
      rx?.forName ?? 'You',
      how,
      day,
      slot,
      rx: prescription,
      doctor: rx?.doctor,
      patient: 'me',
      address: how == 'home' ? addr : null,
      pincode: how == 'home' ? pin : null,
    );
    final cat = this.tests[lab]!;
    if (rx != null) {
      var i = 0;
      for (final w in rx.tests) {
        final m = _match(lab, w);
        o.lines.add(_Line(_id('ll'), ++i, written: w, test: m == null ? null : cat[m]));
      }
    } else {
      final picked = cat.values.where((t) => t.active && tests!.contains(t.id)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (picked.length != tests!.length) return const MAnswer.no('test_unavailable');
      var i = 0;
      for (final t in picked) {
        o.lines.add(_Line(_id('ll'), ++i, test: t));
      }
    }
    orders[o.id] = o;
    mineIds.add(o.id);
    return MAnswer.ok(o.id);
  });

  @override
  Future<MAnswer<List<LabOrderMine>>> mine() => _step('my_lab_orders', () {
    final list = [for (final id in mineIds) orders[id]!]
      ..sort((a, b) {
        final da = !a.status.live ? 1 : 0;
        final db = !b.status.live ? 1 : 0;
        return da != db ? da - db : b.sentAt.compareTo(a.sentAt);
      });
    return MAnswer.ok([for (final o in list) _mine(o)]);
  });

  @override
  Future<MAnswer<bool>> cancel(String order) => _step('lab_cancel', () {
    final o = mineIds.contains(order) ? orders[order] : null;
    if (o == null) return const MAnswer.no('not_found');
    if (!o.status.beforeSample) return const MAnswer.no('too_late');
    o
      ..status = LabStatus.cancelled
      ..code = null;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<String>> newCode(String order) => _step('lab_new_code', () {
    final o = mineIds.contains(order) ? orders[order] : null;
    if (o == null) return const MAnswer.no('not_found');
    if (o.status != LabStatus.accepted && o.status != LabStatus.recollect) return const MAnswer.no('too_late');
    o
      ..code = _code()
      ..tries = 0;
    return MAnswer.ok(o.code!);
  });

  // --------------------------------------------------------------------------------------------------------- the lab
  @override
  Future<MAnswer<({TeamRole role, List<LabTest> tests})>> catalogue(String org) => _step('lab_catalogue', () {
    final r = _roleIn(org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (r.value == TeamRole.collector) return const MAnswer.no('not_your_part');
    final list = [for (final t in tests[org]!.values) t.copy(qcHeld: _qcHeld(t.id))]
      ..sort(
        (a, b) => a.active != b.active ? (a.active ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    return MAnswer.ok((role: r.value!, tests: list));
  });

  @override
  Future<MAnswer<LabTest>> saveTest(String org, String? id, LabTest test) => _step('lab_test_save', () {
    final r = _roleIn(org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist])) return const MAnswer.no('not_your_part');
    final name = test.name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2 || name.length > 80) return const MAnswer.no('field_invalid:name');
    if (test.also.length > 8) return const MAnswer.no('field_invalid:also');
    if (test.pricePaise < 0 || test.pricePaise > 10000000) return const MAnswer.no('field_invalid:price');
    if (test.tube.trim().length < 2 || test.tube.trim().length > 40) return const MAnswer.no('field_invalid:tube');
    if (test.fastingHours < 0 ||
        test.fastingHours > 16 ||
        test.reportHours < 1 ||
        test.reportHours > 720 ||
        (test.deltaPct != null && (test.deltaPct! < 1 || test.deltaPct! > 1000))) {
      return const MAnswer.no('field_invalid:hours');
    }
    final crit = test.criticalLow != null || test.criticalHigh != null;
    if (crit != (test.criticalUnit != null) ||
        (test.criticalLow != null && test.criticalHigh != null && test.criticalLow! >= test.criticalHigh!)) {
      return const MAnswer.no('field_invalid:critical');
    }
    if (tests[org]!.values.any((t) => t.name.toLowerCase() == name.toLowerCase() && t.id != id)) {
      return const MAnswer.no('test_exists');
    }
    if (id != null && !tests[org]!.containsKey(id)) return const MAnswer.no('not_found');
    final kept = LabTest(
      id: id ?? _id('t'),
      name: name,
      also: [
        for (final a in test.also)
          if (a.trim().isNotEmpty) a.trim(),
      ],
      pricePaise: test.pricePaise,
      tube: test.tube.trim(),
      fastingHours: test.fastingHours,
      home: test.home,
      reportHours: test.reportHours,
      code: _blank(test.code),
      deltaPct: test.deltaPct,
      criticalLow: test.criticalLow,
      criticalHigh: test.criticalHigh,
      criticalUnit: _blank(test.criticalUnit),
      active: id == null ? true : test.active,
    );
    tests[org]![kept.id] = kept;
    return MAnswer.ok(kept.copy(qcHeld: _qcHeld(kept.id)));
  });

  @override
  Future<MAnswer<LabOrgOrders>> orgOrders(String org) => _step('org_lab_orders', () {
    final r = _roleIn(org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    final cutoff = clock.now().subtract(const Duration(days: 7));
    final list =
        orders.values.where((o) {
          if (o.org != org) return false;
          if (r.value == TeamRole.collector &&
              (o.collector != _self ||
                  !(o.status == LabStatus.accepted ||
                      o.status == LabStatus.recollect ||
                      o.status == LabStatus.collected))) {
            return false;
          }
          return o.status.live || (o.signedAt ?? o.sentAt).isAfter(cutoff);
        }).toList()..sort((a, b) {
          final s = (a.status == LabStatus.sent ? 0 : 1) - (b.status == LabStatus.sent ? 0 : 1);
          if (s != 0) return s;
          final d = a.day.compareTo(b.day);
          if (d != 0) return d;
          final t = a.slot.compareTo(b.slot);
          return t != 0 ? t : a.sentAt.compareTo(b.sentAt);
        });
    return MAnswer.ok(
      LabOrgOrders(
        role: r.value!,
        today: _today,
        orders: [for (final o in list) _visit(o, r.value!)],
        team: r.value == TeamRole.collector
            ? const []
            : [
                for (final m in team[org]!)
                  if (m.role == TeamRole.collector || m.role == TeamRole.owner || m.role == TeamRole.technician) m,
              ],
      ),
    );
  });

  @override
  Future<MAnswer<LabOrgOrder>> order(String order) => _step('org_lab_order', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    final tubes = {for (final l in o.lines.where((l) => l.canDo == true)) l.tube!}.toList();
    final fasting = o.lines.where((l) => l.canDo == true).fold<int>(0, (m, l) => (l.fasting ?? 0) > m ? l.fasting! : m);
    if (r.value == TeamRole.collector) {
      if (o.collector != _self) return const MAnswer.no('not_your_part');
      return MAnswer.ok(
        LabOrgOrder(
          id: o.id,
          role: r.value!,
          status: o.status,
          how: o.how,
          day: o.day,
          slot: o.slot,
          forName: o.forName,
          address: o.address,
          pincode: o.pincode,
          code: o.code,
          onWayAt: o.onWayAt,
          tubes: tubes,
          fastingHours: fasting,
          samples: [for (final s in o.samples) s.sample],
        ),
      );
    }
    return MAnswer.ok(
      LabOrgOrder(
        id: o.id,
        role: r.value!,
        status: o.status,
        how: o.how,
        day: o.day,
        slot: o.slot,
        forName: o.forName,
        address: o.address,
        pincode: o.pincode,
        self: o.rx == null,
        doctor: o.doctor,
        collectorId: o.collector,
        onWayAt: o.onWayAt,
        collectedAt: o.collectedAt,
        receivedAt: o.receivedAt,
        signedAt: o.signedAt,
        signer: o.signer,
        note: o.note,
        declinedReason: o.declinedReason,
        lines: [for (final l in o.lines) l.line],
        totalPaise: o.total,
        samples: [for (final s in o.samples) s.sample],
        results: List.of(o.results),
        qcHeld: {for (final l in o.lines.where((l) => l.canDo == true && _qcHeld(l.testId!))) l.name!}.toList(),
      ),
    );
  });

  @override
  Future<MAnswer<bool>> accept(String order, Map<String, String?> lines, DateTime day, String slot) =>
      _step('lab_accept', () {
        final o = orders[order];
        if (o == null) return const MAnswer.no('not_found');
        final r = _roleIn(o.org)!;
        if (!r.ok) return MAnswer.no(r.word!);
        if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician, TeamRole.counter])) {
          return const MAnswer.no('not_your_part');
        }
        if (o.status != LabStatus.sent) return const MAnswer.no('already_answered');
        if (!labSlots.contains(slot) || day.isAfter(_today.add(const Duration(days: 14)))) {
          return const MAnswer.no('field_invalid:slot');
        }
        if (slotPast(day, slot)) return const MAnswer.no('slot_past');
        final cat = tests[o.org]!;
        for (final e in lines.entries) {
          if (!o.lines.any((l) => l.id == e.key)) return const MAnswer.no('not_found');
          if (e.value != null && cat[e.value]?.active != true) return const MAnswer.no('test_unavailable');
        }
        final undo = {for (final l in o.lines) l.id: (l.testId, l.canDo)};
        for (final e in lines.entries) {
          final l = o.lines.firstWhere((x) => x.id == e.key);
          e.value == null ? l.cant() : l.match(cat[e.value]!);
        }
        String? refuse;
        if (o.lines.any((l) => l.canDo == null)) {
          refuse = 'lines_needed';
        } else if (!o.lines.any((l) => l.canDo == true)) {
          refuse = 'nothing_to_do';
        } else if (o.how == 'home' && o.lines.any((l) => l.canDo == true && cat[l.testId]?.home == false)) {
          refuse = 'not_home';
        }
        if (refuse != null) {
          for (final l in o.lines) {
            final u = undo[l.id]!;
            if (u.$1 != null) {
              l.match(cat[u.$1]!);
            } else {
              l.cant();
              l.canDo = u.$2;
            }
          }
          return MAnswer.no(refuse);
        }
        o
          ..status = LabStatus.accepted
          ..day = day
          ..slot = slot
          ..acceptedAt = clock.now()
          ..code = _code()
          ..tries = 0;
        return const MAnswer.ok(true);
      });

  @override
  Future<MAnswer<bool>> decline(String order, String reason, [String? words]) => _step('lab_decline', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (r.value == TeamRole.collector) return const MAnswer.no('not_your_part');
    if (o.status != LabStatus.sent && o.status != LabStatus.accepted) return const MAnswer.no('too_late');
    final w = (words ?? '').trim();
    if (!const ['no_test', 'no_home', 'slot_full', 'other'].contains(reason) ||
        (reason == 'other' && w.isEmpty) ||
        (w.isNotEmpty && (w.length < 2 || w.length > 300))) {
      return const MAnswer.no('field_invalid:reason');
    }
    o
      ..status = LabStatus.declined
      ..declinedReason = reason
      ..declinedWords = w.isEmpty ? null : w
      ..code = null;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> assign(String order, String collector) => _step('lab_assign', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (r.value == TeamRole.collector) return const MAnswer.no('not_your_part');
    if (o.how != 'home' || !(o.status == LabStatus.accepted || o.status == LabStatus.recollect)) {
      return const MAnswer.no('too_late');
    }
    final m = team[o.org]!.where((x) => x.id == collector).firstOrNull;
    if (m == null || !const [TeamRole.collector, TeamRole.owner, TeamRole.technician].contains(m.role)) {
      return const MAnswer.no('not_a_collector');
    }
    o
      ..collector = collector
      ..onWayAt = null;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> onWay(String order) => _step('lab_on_way', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    if (o.collector != _self || !(o.status == LabStatus.accepted || o.status == LabStatus.recollect)) {
      return const MAnswer.no('not_your_part');
    }
    o.onWayAt = clock.now();
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<({bool collected, int triesLeft})>> collect(String order, List<LabTube> tubes, {String? code}) =>
      _step('lab_collect', () {
        final o = orders[order];
        if (o == null) return const MAnswer.no('not_found');
        final r = _roleIn(o.org)!;
        if (!r.ok) return MAnswer.no(r.word!);
        if (!(o.status == LabStatus.accepted || o.status == LabStatus.recollect)) return const MAnswer.no('too_late');
        if (o.how == 'home') {
          if (o.collector != _self && !_may(r.value!, [TeamRole.owner, TeamRole.pathologist])) {
            return const MAnswer.no('not_your_part');
          }
        } else {
          if (r.value == TeamRole.collector) return const MAnswer.no('not_your_part');
          if (o.tries >= 5) return const MAnswer.no('code_locked');
          final typed = (code ?? '').toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
          if (typed != o.code) {
            o.tries++;
            return MAnswer.ok((collected: false, triesLeft: (5 - o.tries).clamp(0, 5)));
          }
        }
        if (tubes.isEmpty || tubes.length > 12) return const MAnswer.no('tubes_needed');
        for (final t in tubes) {
          final bc = t.barcode.trim();
          if (!RegExp(r'^[A-Za-z0-9-]{4,30}$').hasMatch(bc) || t.tube.trim().length < 2) {
            return const MAnswer.no('field_invalid:barcode');
          }
          if (orders.values.any((x) => x.org == o.org && x.samples.any((s) => s.barcode == bc.toUpperCase()))) {
            return const MAnswer.no('barcode_used');
          }
        }
        for (final s in o.samples.where((s) => s.rejected != null && s.replacedAt == null)) {
          s.replacedAt = clock.now();
        }
        for (final t in tubes) {
          o.samples.add(_Sample(_id('ls'), t.barcode.trim().toUpperCase(), t.tube.trim(), clock.now()));
        }
        o
          ..status = LabStatus.collected
          ..collectedAt = clock.now()
          ..code = null;
        return const MAnswer.ok((collected: true, triesLeft: 5));
      });

  @override
  Future<MAnswer<LabStatus>> receive(
    String sample, {
    required bool volumeOk,
    required bool rightTube,
    required bool haemolysed,
    String? rejected,
    String? words,
  }) => _step('lab_receive', () {
    final o = orders.values.where((x) => x.samples.any((s) => s.id == sample)).firstOrNull;
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician])) {
      return const MAnswer.no('not_your_part');
    }
    final s = o.samples.firstWhere((x) => x.id == sample);
    if (o.status != LabStatus.collected || s.receivedAt != null) return const MAnswer.no('too_late');
    final w = (words ?? '').trim();
    if (rejected != null &&
            (!const ['volume', 'tube', 'haemolysed', 'too_old', 'other'].contains(rejected) ||
                (rejected == 'other' && w.isEmpty)) ||
        (w.isNotEmpty && (w.length < 2 || w.length > 200))) {
      return const MAnswer.no('field_invalid:rejected');
    }
    s
      ..receivedAt = clock.now()
      ..volumeOk = volumeOk
      ..rightTube = rightTube
      ..haemolysed = haemolysed
      ..rejected = rejected
      ..words = w.isEmpty ? null : w;
    if (o.samples.every((x) => x.receivedAt != null)) {
      if (o.samples.any((x) => x.rejected != null && x.replacedAt == null)) {
        o
          ..status = LabStatus.recollect
          ..code = _code()
          ..tries = 0
          ..onWayAt = null;
      } else {
        o
          ..status = LabStatus.received
          ..receivedAt = clock.now();
      }
    }
    return MAnswer.ok(o.status);
  });

  @override
  Future<MAnswer<LabResult>> saveResult(
    String line, {
    required String name,
    required String value,
    String? unit,
    String? range,
    String? flag,
  }) => _step('lab_result_save', () {
    final o = orders.values.where((x) => x.lines.any((l) => l.id == line)).firstOrNull;
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician])) {
      return const MAnswer.no('not_your_part');
    }
    final l = o.lines.firstWhere((x) => x.id == line);
    if (!(o.status == LabStatus.received || o.status == LabStatus.testing) || l.canDo != true) {
      return const MAnswer.no('too_late');
    }
    if (name.trim().isEmpty ||
        name.trim().length > 120 ||
        value.trim().isEmpty ||
        value.trim().length > 200 ||
        (unit ?? '').length > 40 ||
        (range ?? '').length > 60 ||
        (flag ?? '').length > 10) {
      return const MAnswer.no('field_invalid:value');
    }
    return _keep(o, l, name, value, unit, range, flag, 'typed');
  });

  @override
  Future<MAnswer<int>> pull(String order) => _step('lab_pull', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician])) {
      return const MAnswer.no('not_your_part');
    }
    if (!(o.status == LabStatus.received || o.status == LabStatus.testing)) return const MAnswer.ok(0);
    var n = 0;
    for (final s in o.samples.where((s) => s.rejected == null && s.receivedAt != null)) {
      for (final m
          in machine[s.barcode] ??
              const <
                ({String id, String code, String name, String value, String? unit, String? range, String? flag})
              >[]) {
        if (_pulled.contains(m.id)) continue;
        final l = o.lines
            .where(
              (x) =>
                  x.canDo == true &&
                  testKey(tests[o.org]![x.testId]?.code ?? '') == testKey(m.code) &&
                  testKey(m.code).isNotEmpty,
            )
            .firstOrNull;
        if (l == null) continue;
        if (_keep(o, l, m.name, m.value, m.unit, m.range, m.flag, 'machine').ok) {
          _pulled.add(m.id);
          n++;
        }
      }
    }
    return MAnswer.ok(n);
  });

  @override
  Future<MAnswer<bool>> release(String result) => _step('lab_release', () {
    final o = orders.values.where((x) => x.results.any((y) => y.id == result)).firstOrNull;
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist])) return const MAnswer.no('not_your_part');
    final i = o.results.indexWhere((y) => y.id == result);
    final x = o.results[i];
    if (!x.held) return const MAnswer.no('not_held');
    o.results[i] = LabResult(
      id: x.id,
      lineId: x.lineId,
      name: x.name,
      value: x.value,
      unit: x.unit,
      range: x.range,
      flag: x.flag,
      source: x.source,
      at: x.at,
      heldPct: x.heldPct,
      heldFrom: x.heldFrom,
      releasedAt: clock.now(),
      critical: x.critical,
    );
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<({String? rule, bool held})>> qcAdd(String test, int level, num value, num mean, num sd) =>
      _step('lab_qc_add', () {
        final org = tests.entries.where((e) => e.value.containsKey(test)).firstOrNull?.key;
        if (org == null) return const MAnswer.no('not_found');
        final r = _roleIn(org)!;
        if (!r.ok) return MAnswer.no(r.word!);
        if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician])) {
          return const MAnswer.no('not_your_part');
        }
        if (level < 1 || level > 3 || sd <= 0) return const MAnswer.no('field_invalid:qc');
        final same = qcRuns.where((q) => q.test == test && q.level == level).toList()
          ..sort((a, b) => b.at.compareTo(a.at));
        final now = clock.now();
        final other =
            qcRuns
                .where((q) => q.test == test && q.level != level && now.difference(q.at) < const Duration(hours: 1))
                .toList()
              ..sort((a, b) => b.at.compareTo(a.at));
        final rule = westgard(value, mean, sd, [
          for (final q in same.take(9)) q.z,
        ], otherZ: other.isEmpty ? null : other.first.z);
        qcRuns.add(_Qc(_id('q'), test, level, value, mean, sd, rule, now));
        return MAnswer.ok((rule: rule, held: _qcHeld(test)));
      });

  @override
  Future<MAnswer<List<QcTest>>> qc(String org) => _step('org_lab_qc', () {
    final r = _roleIn(org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (!_may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.technician])) {
      return const MAnswer.no('not_your_part');
    }
    final list = [
      for (final t in tests[org]!.values.where((t) => t.active))
        QcTest(
          testId: t.id,
          name: t.name,
          held: _qcHeld(t.id),
          runs: [
            for (final q in (qcRuns.where((q) => q.test == t.id).toList()..sort((a, b) => b.at.compareTo(a.at))).take(
              20,
            ))
              (id: q.id, level: q.level, value: q.value, mean: q.mean, sd: q.sd, rule: q.rule, at: q.at),
          ],
        ),
    ]..sort((a, b) => a.held != b.held ? (a.held ? -1 : 1) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return MAnswer.ok(list);
  });

  @override
  Future<MAnswer<bool>> sign(String order) => _step('lab_sign', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    final r = _roleIn(o.org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (r.value != TeamRole.pathologist) return const MAnswer.no('not_your_part');
    if (!(o.status == LabStatus.received || o.status == LabStatus.testing)) return const MAnswer.no('too_late');
    if (o.lines.any((l) => l.canDo == true && !o.results.any((x) => x.lineId == l.id))) {
      return const MAnswer.no('results_missing');
    }
    if (o.results.any((x) => x.held)) return const MAnswer.no('results_held');
    if (o.lines.any((l) => l.canDo == true && _qcHeld(l.testId!))) return const MAnswer.no('qc_held');
    o
      ..status = LabStatus.signed
      ..signedAt = clock.now()
      ..signer = _member(o.org)?.name;
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<List<LabCritical>>> criticals(String org) => _step('org_criticals', () {
    final r = _roleIn(org)!;
    if (!r.ok) return MAnswer.no(r.word!);
    if (r.value == TeamRole.collector) return const MAnswer.no('not_your_part');
    final phone = _may(r.value!, [TeamRole.owner, TeamRole.pathologist, TeamRole.counter]);
    final list = criticalsKept.values.where((c) => c.org == org).toList()
      ..sort(
        (a, b) => a.ackedAt == null && b.ackedAt != null
            ? -1
            : a.ackedAt != null && b.ackedAt == null
            ? 1
            : b.createdAt.compareTo(a.createdAt),
      );
    return MAnswer.ok([for (final c in list) _critical(c, phone)]);
  });

  // ------------------------------------------------------------------------------------------------------ the doctor
  @override
  Future<MAnswer<List<LabCritical>>> myCriticals() => _step('my_criticals', () {
    if (!doctorMe) return const MAnswer.ok([]);
    final list = criticalsKept.values.where((c) => orders[c.order]?.doctor == 'Asha Rao').toList()
      ..sort((a, b) => (a.ackedAt == null ? 0 : 1) - (b.ackedAt == null ? 0 : 1));
    return MAnswer.ok([for (final c in list) _critical(c, false)]);
  });

  @override
  Future<MAnswer<bool>> seen(String critical) => _step('critical_seen', () {
    final c = criticalsKept[critical];
    if (c == null) return const MAnswer.no('not_found');
    String? who;
    var kind = 'seen';
    if (doctorMe && orders[c.order]?.doctor == 'Asha Rao') {
      who = 'Asha Rao';
    } else {
      final m = _member(c.org);
      final ok =
          m != null &&
          ((m.role == TeamRole.pathologist && c.step != 'doctor') ||
              (m.role == TeamRole.owner && (c.step == 'owner' || c.step == 'patient')) ||
              (m.role == TeamRole.counter && c.step == 'patient'));
      if (!ok) return const MAnswer.no('not_your_part');
      who = m.name;
      if (c.step == 'patient') kind = 'called';
    }
    if (c.ackedAt != null) return const MAnswer.ok(true);
    c
      ..ackedAt = clock.now()
      ..ackedName = who;
    c.log.add((kind: kind, step: c.step, who: who, at: clock.now()));
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<List<LabReport>>> myReports() => _step('my_lab_reports', () {
    if (!doctorMe) return const MAnswer.ok([]);
    final list =
        orders.values
            .where((o) => o.doctor == 'Asha Rao' && o.status != LabStatus.declined && o.status != LabStatus.cancelled)
            .toList()
          ..sort((a, b) {
            final w =
                (a.status == LabStatus.signed && a.note == null ? 0 : 1) -
                (b.status == LabStatus.signed && b.note == null ? 0 : 1);
            return w != 0 ? w : (b.signedAt ?? b.sentAt).compareTo(a.signedAt ?? a.sentAt);
          });
    return MAnswer.ok([
      for (final o in list)
        LabReport(
          id: o.id,
          status: o.status,
          forName: o.forName,
          lab: labsKnown[o.org]!.name,
          sentAt: o.sentAt,
          signedAt: o.signedAt,
          signer: o.signer,
          note: o.note,
          notedAt: o.notedAt,
          lines: [for (final l in o.lines) l.line],
          results: o.status == LabStatus.signed ? List.of(o.results) : const [],
        ),
    ]);
  });

  @override
  Future<MAnswer<bool>> note(String order, String note) => _step('lab_note', () {
    final o = orders[order];
    if (o == null) return const MAnswer.no('not_found');
    if (!doctorMe || o.doctor != 'Asha Rao') return const MAnswer.no('not_your_part');
    if (o.status != LabStatus.signed) return const MAnswer.no('not_signed');
    final w = note.trim();
    if (w.length < 2 || w.length > 600) return const MAnswer.no('field_invalid:note');
    o
      ..note = w
      ..notedAt = clock.now();
    return const MAnswer.ok(true);
  });
}

String? _blank(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
