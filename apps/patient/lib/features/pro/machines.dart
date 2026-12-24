import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';

/// Machines (deep 20 sections 2 and 3): a box at the clinic or lab (the bridge, `bridge/` in this repo) paired once
/// with a code made here, every machine it hears, and every result exactly as the machine printed it
/// (`20261224120000_machines`, deployed 2026-12-24; MA-01 … MA-08). A person names each machine and confirms it once,
/// maps its codes to LOINC and sets their own hold line; a result past that line is held until a person releases it.
/// Results reach no patient until lab orders switch on.

/// What kind of machine a person says it is (the server's own list).
enum MachineKind {
  analyser('Lab analyser'),
  ecg('ECG'),
  imaging('Imaging'),
  spirometer('Spirometer'),
  audiometer('Audiometer'),
  autorefractor('Autorefractor'),
  glucometer('Glucometer'),
  bp('Blood pressure machine'),
  other('Something else');

  const MachineKind(this.label);
  final String label;

  static MachineKind? of(Object? v) => [
    for (final k in values)
      if (k.name == v) k,
  ].firstOrNull;
}

String protocolLabel(String p) => switch (p) {
  'astm' => 'ASTM',
  'hl7' => 'HL7',
  'dicom' => 'DICOM',
  _ => 'A file',
};

/// The machine's own clock as it sent it (YYYYMMDD[HHMM[SS]]), read as written: no time zone added or assumed.
DateTime? machineClock(String? stamp) {
  final d = (stamp ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length < 8) return null;
  int p(int a, int b) => int.parse(d.substring(a, b));
  final y = p(0, 4), mo = p(4, 6), da = p(6, 8);
  final h = d.length >= 10 ? p(8, 10) : 0, mi = d.length >= 12 ? p(10, 12) : 0;
  if (mo < 1 || mo > 12 || da < 1 || da > 31 || h > 23 || mi > 59) return null;
  return DateTime(y, mo, da, h, mi);
}

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v) : null;
String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;
int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

@immutable
class MachineStudy {
  const MachineStudy({
    this.accession,
    this.modality,
    this.description,
    this.studyDate,
    this.series = 0,
    this.images = 0,
  });
  final String? accession;
  final String? modality;
  final String? description;
  final String? studyDate;
  final int series;
  final int images;

  static MachineStudy? from(Object? raw) {
    if (raw is! Map) return null;
    return MachineStudy(
      accession: _s(raw['accession']),
      modality: _s(raw['modality']),
      description: _s(raw['description']),
      studyDate: _s(raw['study_date']),
      series: _i(raw['series']),
      images: _i(raw['images']),
    );
  }
}

enum ResultState { fresh, held, released }

@immutable
class MachineResult {
  const MachineResult({
    required this.id,
    required this.study,
    this.sample,
    this.code,
    this.name,
    this.value,
    this.unit,
    this.range,
    this.flag,
    this.status,
    this.machineAt,
    this.loinc,
    this.state = ResultState.fresh,
    this.heldChangePct,
    this.heldSince,
    this.receivedAt,
    this.studyInfo,
  });

  final String id;
  final bool study;
  final String? sample;
  final String? code;
  final String? name;
  final String? value;
  final String? unit;
  final String? range;
  final String? flag;
  final String? status;
  final String? machineAt;
  final String? loinc;
  final ResultState state;
  final int? heldChangePct;
  final String? heldSince;
  final DateTime? receivedAt;
  final MachineStudy? studyInfo;

  /// What it was, as the machine named it.
  String get what => name ?? code ?? (study ? (studyInfo?.description ?? 'A study') : 'A result');

  static MachineResult? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    return MachineResult(
      id: raw['id'] as String,
      study: raw['kind'] == 'study',
      sample: _s(raw['sample']),
      code: _s(raw['code']),
      name: _s(raw['name']),
      value: _s(raw['value']),
      unit: _s(raw['unit']),
      range: _s(raw['range']),
      flag: _s(raw['flag']),
      status: _s(raw['status']),
      machineAt: _s(raw['machine_at']),
      loinc: _s(raw['loinc']),
      state: switch (raw['state']) {
        'held' => ResultState.held,
        'released' => ResultState.released,
        _ => ResultState.fresh,
      },
      heldChangePct: raw['held_change_pct'] is num ? (raw['held_change_pct'] as num).toInt() : null,
      heldSince: _s(raw['held_since']),
      receivedAt: _at(raw['received_at']),
      studyInfo: MachineStudy.from(raw['study']),
    );
  }
}

@immutable
class Machine {
  const Machine({
    required this.id,
    required this.protocol,
    required this.ident,
    this.kind,
    this.name,
    this.confirmed = false,
    this.lastSeen,
    this.held = 0,
    this.today = 0,
    this.last,
  });

  final String id;
  final String protocol;
  final String ident;
  final MachineKind? kind;
  final String? name;
  final bool confirmed;
  final DateTime? lastSeen;
  final int held;
  final int today;
  final MachineResult? last;

  /// As it names itself, its parts (maker^model^serial) shown apart so the words wrap between them.
  String get identShown => ident.split('^').where((p) => p.trim().isNotEmpty).join(' · ');

  /// Its name once a person gave one, else as it names itself.
  String get shown => name ?? identShown;

  static Machine? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    return Machine(
      id: raw['id'] as String,
      protocol: _s(raw['protocol']) ?? 'file',
      ident: _s(raw['ident']) ?? '(not named)',
      kind: MachineKind.of(raw['kind']),
      name: _s(raw['name']),
      confirmed: raw['confirmed'] == true,
      lastSeen: _at(raw['last_seen_at']),
      held: _i(raw['held']),
      today: _i(raw['today']),
      last: MachineResult.from(raw['last']),
    );
  }
}

@immutable
class Bridge {
  const Bridge({required this.id, required this.name, this.pairedAt, this.lastSeen, this.machines = const []});
  final String id;
  final String name;
  final DateTime? pairedAt;
  final DateTime? lastSeen;
  final List<Machine> machines;

  static Bridge? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    return Bridge(
      id: raw['id'] as String,
      name: _s(raw['name']) ?? 'Bridge',
      pairedAt: _at(raw['paired_at']),
      lastSeen: _at(raw['last_seen_at']),
      machines: [for (final m in (raw['machines'] is List ? raw['machines'] as List : const [])) ?Machine.from(m)],
    );
  }
}

@immutable
class MachineCode {
  const MachineCode({required this.code, this.loinc, this.holdPct});
  final String code;
  final String? loinc;
  final int? holdPct;
}

@immutable
class MachinePage {
  const MachinePage({required this.machine, this.codes = const [], this.results = const []});
  final Machine machine;
  final List<MachineCode> codes;
  final List<MachineResult> results;

  /// Every code the machine has sent, each with what a person set for it (or nothing yet), in the order first seen.
  List<MachineCode> get allCodes {
    final set = {for (final c in codes) c.code: c};
    final seen = <String>{};
    return [
      for (final r in results.reversed)
        if (r.code != null && seen.add(r.code!)) set[r.code!] ?? MachineCode(code: r.code!),
    ];
  }

  static MachinePage? from(Object? raw) {
    if (raw is! Map) return null;
    final m = Machine.from(raw['machine']);
    if (m == null) return null;
    return MachinePage(
      machine: m,
      codes: [
        for (final c in (raw['codes'] is List ? raw['codes'] as List : const []))
          if (c is Map && c['code'] is String)
            MachineCode(
              code: c['code'] as String,
              loinc: _s(c['loinc']),
              holdPct: c['hold_change_pct'] is num ? (c['hold_change_pct'] as num).toInt() : null,
            ),
      ],
      results: [for (final r in (raw['results'] is List ? raw['results'] as List : const [])) ?MachineResult.from(r)],
    );
  }
}

List<Bridge> bridgesFrom(Object? raw) => [for (final b in (raw is List ? raw : const [])) ?Bridge.from(b)];

/// The pairing code as the box is told to type it: two groups of four.
String pairingCode(String c) => c.length == 8 ? '${c.substring(0, 4)} ${c.substring(4)}' : c;

/// A LOINC code as a person types it (digits, a dash, one check digit), checked before it's sent (MA-04).
bool looksLikeLoinc(String s) => RegExp(r'^[0-9]{1,7}-[0-9]$').hasMatch(s.trim());

@immutable
class MAnswer<T> {
  const MAnswer.ok(T this.value) : word = null;
  const MAnswer.no(String this.word) : value = null;
  final T? value;
  final String? word;
  bool get ok => word == null;
}

abstract class MachinesService {
  Future<MAnswer<List<Bridge>>> bridges();
  Future<MAnswer<({String code, DateTime expires})>> makeCode();
  Future<MAnswer<MachinePage>> page(String machine);
  Future<MAnswer<bool>> confirm(String machine, MachineKind kind, String name);
  Future<MAnswer<bool>> setCode(String machine, String code, String? loinc, int? holdPct);
  Future<MAnswer<bool>> release(String result);
  Future<MAnswer<bool>> removeBridge(String bridge);
}

class SupabaseMachinesService implements MachinesService {
  SupabaseMachinesService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      return MAnswer.no(missing ? 'off' : e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<List<Bridge>>> bridges() => _call('my_bridges', null, bridgesFrom);

  @override
  Future<MAnswer<({String code, DateTime expires})>> makeCode() => _call('make_bridge_code', null, (raw) {
    if (raw is! Map || raw['code'] is! String) return null;
    return (code: raw['code'] as String, expires: _at(raw['expires_at']) ?? clock.now());
  });

  @override
  Future<MAnswer<MachinePage>> page(String machine) =>
      _call('machine_results', {'p_machine': machine}, MachinePage.from);

  @override
  Future<MAnswer<bool>> confirm(String machine, MachineKind kind, String name) =>
      _call('confirm_machine', {'p_machine': machine, 'p_kind': kind.name, 'p_name': name}, (_) => true);

  @override
  Future<MAnswer<bool>> setCode(String machine, String code, String? loinc, int? holdPct) => _call('set_machine_code', {
    'p_machine': machine,
    'p_code': code,
    'p_loinc': loinc,
    'p_hold_change_pct': holdPct,
  }, (_) => true);

  @override
  Future<MAnswer<bool>> release(String result) => _call('release_result', {'p_result': result}, (_) => true);

  @override
  Future<MAnswer<bool>> removeBridge(String bridge) => _call('remove_bridge', {'p_bridge': bridge}, (_) => true);
}

/// The atlas's and the tests' machines: the server's own rules in memory, over a sample clinic box.
class MemoryMachinesService implements MachinesService {
  MemoryMachinesService({List<Bridge>? bridges, Map<String, MachinePage>? pages, this.offline = false})
    : _bridges = bridges ?? const [],
      _pages = {...?pages};

  factory MemoryMachinesService.sample() =>
      MemoryMachinesService(bridges: [MachineSample.box], pages: MachineSample.pages);

  List<Bridge> _bridges;
  final Map<String, MachinePage> _pages;
  bool offline;
  int codes = 0;
  final calls = <String>[];

  Future<MAnswer<T>> _go<T>(String what, T Function() run) async {
    calls.add(what);
    if (offline) return const MAnswer.no('failed');
    try {
      return MAnswer.ok(run());
    } on StateError catch (e) {
      return MAnswer.no(e.message);
    }
  }

  MachinePage _page(String id) => _pages[id] ?? (throw StateError('not_found'));

  void _put(MachinePage p) {
    _pages[p.machine.id] = p;
    _bridges = [
      for (final b in _bridges)
        Bridge(
          id: b.id,
          name: b.name,
          pairedAt: b.pairedAt,
          lastSeen: b.lastSeen,
          machines: [
            for (final m in b.machines)
              m.id == p.machine.id
                  ? Machine(
                      id: m.id,
                      protocol: m.protocol,
                      ident: m.ident,
                      kind: p.machine.kind,
                      name: p.machine.name,
                      confirmed: p.machine.confirmed,
                      lastSeen: m.lastSeen,
                      held: p.results.where((r) => r.state == ResultState.held).length,
                      today: m.today,
                      last: m.last,
                    )
                  : m,
          ],
        ),
    ];
  }

  @override
  Future<MAnswer<List<Bridge>>> bridges() => _go('bridges', () => _bridges);

  @override
  Future<MAnswer<({String code, DateTime expires})>> makeCode() => _go('code', () {
    if (codes >= 5) throw StateError('too_many_codes');
    codes++;
    return (code: 'KM7Q${codes}H3P'.substring(0, 8), expires: clock.now().add(const Duration(minutes: 30)));
  });

  @override
  Future<MAnswer<MachinePage>> page(String machine) => _go('page', () => _page(machine));

  @override
  Future<MAnswer<bool>> confirm(String machine, MachineKind kind, String name) => _go('confirm', () {
    final p = _page(machine);
    if (name.trim().isEmpty || name.trim().length > 60) throw StateError('name_needed');
    final m = p.machine;
    _put(
      MachinePage(
        machine: Machine(
          id: m.id,
          protocol: m.protocol,
          ident: m.ident,
          kind: kind,
          name: name.trim(),
          confirmed: true,
          lastSeen: m.lastSeen,
          held: m.held,
          today: m.today,
          last: m.last,
        ),
        codes: p.codes,
        results: p.results,
      ),
    );
    return true;
  });

  @override
  Future<MAnswer<bool>> setCode(String machine, String code, String? loinc, int? holdPct) => _go('setCode', () {
    final p = _page(machine);
    if (loinc != null && !looksLikeLoinc(loinc)) throw StateError('loinc_format');
    if (holdPct != null && (holdPct < 1 || holdPct > 1000)) throw StateError('hold_range');
    _put(
      MachinePage(
        machine: p.machine,
        codes: [
          for (final c in p.codes)
            if (c.code != code) c,
          MachineCode(code: code, loinc: loinc, holdPct: holdPct),
        ],
        results: [for (final r in p.results) r.code == code ? MachineSample.withLoinc(r, loinc) : r],
      ),
    );
    return true;
  });

  @override
  Future<MAnswer<bool>> release(String result) => _go('release', () {
    final p = _pages.values.firstWhere(
      (p) => p.results.any((r) => r.id == result),
      orElse: () => throw StateError('not_found'),
    );
    final r = p.results.firstWhere((r) => r.id == result);
    if (r.state != ResultState.held) throw StateError('not_held');
    _put(
      MachinePage(
        machine: p.machine,
        codes: p.codes,
        results: [for (final x in p.results) x.id == result ? MachineSample.released(x) : x],
      ),
    );
    return true;
  });

  @override
  Future<MAnswer<bool>> removeBridge(String bridge) => _go('remove', () {
    if (!_bridges.any((b) => b.id == bridge)) throw StateError('not_found');
    _bridges = [
      for (final b in _bridges)
        if (b.id != bridge) b,
    ];
    return true;
  });
}

/// A sample clinic box (made-up results, no real person): an analyser that sent two results, one held past the
/// line the doctor set, and an ECG not named yet.
abstract final class MachineSample {
  static final _now = DateTime(2026, 12, 24, 10, 20);

  static MachineResult withLoinc(MachineResult r, String? loinc) => MachineResult(
    id: r.id,
    study: r.study,
    sample: r.sample,
    code: r.code,
    name: r.name,
    value: r.value,
    unit: r.unit,
    range: r.range,
    flag: r.flag,
    status: r.status,
    machineAt: r.machineAt,
    loinc: loinc,
    state: r.state,
    heldChangePct: r.heldChangePct,
    heldSince: r.heldSince,
    receivedAt: r.receivedAt,
    studyInfo: r.studyInfo,
  );

  static MachineResult released(MachineResult r) => MachineResult(
    id: r.id,
    study: r.study,
    sample: r.sample,
    code: r.code,
    name: r.name,
    value: r.value,
    unit: r.unit,
    range: r.range,
    flag: r.flag,
    status: r.status,
    machineAt: r.machineAt,
    loinc: r.loinc,
    state: ResultState.released,
    receivedAt: r.receivedAt,
    studyInfo: r.studyInfo,
  );

  static final glucose = MachineResult(
    id: 'r-glu',
    study: false,
    sample: '260412',
    code: 'GLU',
    name: 'Glucose, fasting',
    value: '112',
    unit: 'mg/dL',
    range: '70-99',
    flag: 'H',
    status: 'F',
    machineAt: '20261224101400',
    loinc: '1558-6',
    receivedAt: _now,
  );

  static final hb = MachineResult(
    id: 'r-hb',
    study: false,
    sample: '260413',
    code: 'HB',
    name: 'Haemoglobin',
    value: '7.9',
    unit: 'g/dL',
    range: '12.0-15.5',
    flag: 'L',
    status: 'F',
    machineAt: '20261224100900',
    state: ResultState.held,
    heldChangePct: 38,
    heldSince: '20261210093000',
    receivedAt: _now.subtract(const Duration(minutes: 6)),
  );

  static final analyser = Machine(
    id: 'm-chem',
    protocol: 'astm',
    ident: 'Analyser^ChemLab 200^SN4471',
    kind: MachineKind.analyser,
    name: 'Chemistry analyser',
    confirmed: true,
    lastSeen: _now,
    held: 1,
    today: 2,
    last: glucose,
  );

  static final ecg = Machine(
    id: 'm-ecg',
    protocol: 'hl7',
    ident: 'ECG12^ClinicRoom2',
    lastSeen: _now.subtract(const Duration(minutes: 40)),
    today: 1,
    last: const MachineResult(
      id: 'r-ecg',
      study: false,
      code: 'HR',
      name: 'Heart rate',
      value: '72',
      unit: '/min',
      machineAt: '20261224094000',
    ),
  );

  static final box = Bridge(
    id: 'b-clinic',
    name: 'Clinic bench box',
    pairedAt: DateTime(2026, 12, 20, 11),
    lastSeen: _now,
    machines: [analyser, ecg],
  );

  static final pages = {
    'm-chem': MachinePage(
      machine: analyser,
      codes: const [
        MachineCode(code: 'GLU', loinc: '1558-6'),
        MachineCode(code: 'HB', holdPct: 30),
      ],
      results: [hb, glucose],
    ),
    'm-ecg': MachinePage(machine: ecg, results: [ecg.last!]),
  };
}

final machinesServiceProvider = Provider<MachinesService>((ref) => SupabaseMachinesService(ref.read(supabaseProvider)));
