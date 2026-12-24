// The lab's results (plan "Partners": L4, QFLAG, L5, CHAIN, L6, and the lab's own tests; deep 14; look 6f). In the
// real app every screen here runs on `20261224170000_lab_orders` (deployed 2026-12-24, LB-01–LB-12).
//
// We copy, never interpret: a value is kept exactly as the machine or the paper prints it, with the lab's own range and
// mark. A value is held only past the lab's own change line against the same patient's last report of the same test and
// unit, and only a person releases it. A control run is judged by the Westgard rules (1-3s, 2-2s, R-4s, 4-1s, 10x hold
// the test; 1-2s only warns). A critical value goes to the doctor who ordered it first, then the pathologist, the
// owner, and the patient, each 15 minutes after the last with nobody having seen it; every step is kept.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/lab.dart';
import '../../features/partners/orders.dart' show paiseFrom, rupees;
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners4_lab.dart';

const _part = 'The lab’s results';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.lab, b);

final List<ScreenEntry> labResultScreens = [
  _e('L4', 'Results', (c) => const LabResults(sampleOrder: 'lo-meera', sampleRole: TeamRole.technician)),
  _e('L4-held', 'Results: a value held', (c) => const LabResults(sampleOrder: 'lo-anil')),
  _e('QFLAG', 'Quality flags', (c) => const LabQuality()),
  _e('L5', 'A critical value', (c) => const LabCriticalPage(sampleCritical: 'lc-1')),
  _e('CHAIN', 'Critical values and who was told', (c) => const LabChain()),
  _e('L6', 'Reports', (c) => const LabReports()),
  _e('L6-one', 'A signed report', (c) => const LabSigned(sampleOrder: 'lo-priya')),
  _e('L6-sign', 'Sign a report', (c) => const LabSigned(sampleOrder: 'lo-sana', sampleRole: TeamRole.pathologist)),
  _e('L1-tests', 'Your tests', (c) => const LabCatalogue()),
];

abstract final class LabResultWords {
  static const results = 'Results';
  static const pull = 'Read from the machines';
  static String pulled(int n) =>
      n == 0 ? 'Nothing new from the machines.' : (n == 1 ? '1 result came in.' : '$n results came in.');
  static const type = 'Type it as printed';
  static const typeTitle = 'The result, as printed';
  static const name = 'Name';
  static const value = 'Value';
  static const unit = 'Unit';
  static const range = 'The lab’s range';
  static const flag = 'The mark, as printed (H, L, HH, LL)';
  static const save = 'Keep it';
  static const notYet = 'No result yet';
  static const fromMachine = 'From the machine';
  static const typed = 'Typed';
  static String held(LabResult r) =>
      'Held: ${r.heldPct == null ? 'past your line' : '${r.heldPct}% from'}${r.heldFrom == null ? '' : ' ${r.heldFrom}'}'
      ' last time';
  static const release = 'Release it';
  static const releaseAsk = 'Release this value? You’ve checked it against the sample.';
  static const releaseYes = 'Release';
  static const keepHeld = 'Keep it held';
  static const critical = 'Critical';
  static const copyNote = 'Values as the machine or the paper prints them, with your own ranges and marks.';
  static String notReady(String? w) => switch (w) {
    'results_missing' => 'Every test needs its result before it can be signed.',
    'results_held' => 'A value is held. A person releases it first.',
    'qc_held' => 'A test’s control runs are out. Run them again first.',
    'too_late' => 'This order isn’t in testing.',
    _ => '',
  };
  static const sign = 'Sign the report';
  static const signTitle = 'Sign it';
  static const signLine =
      'Your name and registration go on the report. It reaches the patient’s records, and their doctor sees it first.';
  static const signOnly = 'Only your pathologist signs.';
  static const signed = 'Signed';
  static String signedBy(String? who, DateTime at, DateTime now) => [?who, BookCopy.when(at, now)].join(' · ');
  static const delivered = 'In the patient’s records, and with the doctor who asked for it.';
  static const doctorNote = 'The doctor’s note to them';
  static const noNote = 'The doctor hasn’t added a note yet.';

  // QFLAG
  static const quality = 'Quality';
  static const heldValues = 'Values held';
  static const heldNone = 'No values held.';
  static const controls = 'Control runs';
  static const addRun = 'Add a control run';
  static const runTitle = 'A control run, as the machine reads it';
  static const level = 'Level';
  static const mean = 'Your mean';
  static const sd = 'Your SD';
  static String runLine(({String id, int level, num value, num mean, num sd, String? rule, DateTime at}) r) =>
      'L${r.level} ${r.value} ${switch (r.rule) {
        null => 'passed',
        '1-2s' => 'warned (1-2s)',
        final x => 'broke $x',
      }}';
  static String rule(String? r) => switch (r) {
    null => 'In range of your own control.',
    '1-2s' => '1-2s: a warning. The test keeps running.',
    _ => '$r: the test is held until a run passes.',
  };
  static const testHeld = 'Held';
  static const westgard =
      'Judged by the Westgard rules on your own mean and SD. 1-2s warns; 1-3s, 2-2s, R-4s, 4-1s and 10x hold the test.';
  static const noControls = 'No control runs yet.';
  static const runRefused = 'Type the value, mean and SD as numbers. SD is above 0.';

  // L5, CHAIN
  static const chain = 'Critical values';
  static String stepTitle(String step) => switch (step) {
    'doctor' => 'With the doctor who asked',
    'pathologist' => 'With your pathologist',
    'owner' => 'With the owner',
    _ => 'Call the patient',
  };
  static String next(DateTime at) => 'Goes to the next person at ${BookCopy.time(at)} if nobody has seen it.';
  static const last = 'It’s with the last person now. Call the patient.';
  static const seen = 'I’ve seen it';
  static const called = 'I called them';
  static const call = 'Call them';
  static const callLine =
      'Tell them plainly what the value is and that their doctor has it. Say nothing about what '
      'it means; their doctor will.';
  static String log(({String kind, String step, String? who, DateTime at}) l) => switch ((l.kind, l.step)) {
    ('alerted', 'doctor') => l.who == null ? 'Told the doctor who asked for it' : 'Told Dr ${l.who}, who asked for it',
    ('alerted', 'pathologist') => 'Told your pathologist',
    ('alerted', 'owner') => 'Told the owner',
    ('alerted', _) => 'With the counter to call the patient',
    ('called', _) => 'Called the patient${l.who == null ? '' : ': ${l.who}'}',
    _ => 'Seen${l.who == null ? '' : ' by ${l.who}'}',
  };
  static const open = 'Open';
  static const closed = 'Seen';
  static const none = 'No critical values.';
  static const how =
      'A critical value goes to the doctor who asked for it first, then your pathologist, the owner, and the patient, '
      'each 15 minutes later until someone has seen it. Every step is kept.';
  static String seenBy(LabCritical c, DateTime now) =>
      'Seen${c.ackedName == null ? '' : ' by ${c.ackedName}'}, ${BookCopy.when(c.ackedAt!, now)}';

  // L6
  static const reports = 'Reports';
  static const toSign = 'In testing';
  static const signedWeek = 'Signed';
  static const noReports = 'No reports yet';
  static const noReportsLine = 'Reports come here once a sample reaches testing.';

  // the tests
  static const tests = 'Your tests';
  static const add = 'Add a test';
  static const editTitle = 'A test';
  static const testName = 'Its name, as patients see it';
  static const also = 'Other names doctors write (commas between)';
  static const price = 'Price (₹)';
  static const tube = 'Tube';
  static const fasting = 'Hours without food first';
  static const reportHours = 'Hours to the report';
  static const atHome = 'We collect it at home';
  static const code = 'The machine’s code for it';
  static const delta = 'Hold a value that moves more than (%)';
  static const critLow = 'Critical below';
  static const critHigh = 'Critical above';
  static const critUnit = 'In this unit';
  static const active = 'Patients can book it';
  static String testLine(LabTest t) => [
    rupees(t.pricePaise),
    t.tube,
    if (t.fastingHours > 0) '${t.fastingHours} h fasting',
    if (!t.home) 'At the lab only',
    if (!t.active) 'Off',
  ].join(' · ');
  static const noTests = 'No tests yet. Add the tests you run, with your own prices and names.';
  static const ownerOnly = 'The owner or the pathologist changes the tests.';
  static String refusal(String? w) => switch (w) {
    'field_invalid:name' => 'A name is 2 to 80 letters.',
    'field_invalid:also' => 'Up to 8 other names.',
    'field_invalid:price' => 'Type the price in rupees.',
    'field_invalid:tube' => 'Name the tube (EDTA, Fluoride, Plain).',
    'field_invalid:hours' => 'Hours are whole numbers.',
    'field_invalid:critical' => 'A critical line needs its unit, and low below high.',
    'field_invalid:value' => 'Type the name and the value as printed.',
    'test_exists' => 'You already have a test with this name.',
    'not_held' => 'It isn’t held any more.',
    _ => LabSide.refusal(w),
  };
}

/// The results of one order (L4): each test with its value as printed, read from the machines or typed; values held
/// past the lab's own line, released by a person; why it can't be signed yet.
class LabResults extends StatefulWidget {
  const LabResults({super.key, this.sampleOrder, this.sampleRole = TeamRole.owner});
  final String? sampleOrder;
  final TeamRole sampleRole;

  @override
  State<LabResults> createState() => _LabResultsState();
}

class _LabResultsState extends State<LabResults> with LabRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, order: widget.sampleOrder));
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.labOrder;
    if (id == null) return 'not_found';
    final r = await ps.labs.order(id);
    if (r.value case final got?) {
      ps.labPages[id] = got;
      return null;
    }
    return r.word;
  }

  LabOrgOrder? get _o => ps.labOrder == null ? null : ps.labPages[ps.labOrder];

  Future<void> _pull(LabOrgOrder o) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.labs.pull(o.id);
    if (!mounted) return;
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.value != null ? LabResultWords.pulled(r.value!) : LabResultWords.refusal(r.word);
    });
  }

  Future<void> _type(LabLine l) async {
    final initial = <String, String?>{'name': (l.title), 'value': null, 'unit': null, 'range': null, 'flag': null};
    String? said;
    final done = await showPorcelainSheet<bool>(
      context,
      title: LabResultWords.typeTitle,
      builder: (c) => LabFields(
        initial: initial,
        builder: (c, f, set) => Stacked([
          for (final (k, label) in [
            ('name', LabResultWords.name),
            ('value', LabResultWords.value),
            ('unit', LabResultWords.unit),
            ('range', LabResultWords.range),
            ('flag', LabResultWords.flag),
          ]) ...[Txt.label(label, muted: true), PzInput(controller: f[k]!)],
          if (said case final s?) Txt.sub(s, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: LabResultWords.save,
            expand: true,
            onPressed: () async {
              String? t(String k) => f[k]!.text.trim().isEmpty ? null : f[k]!.text.trim();
              final r = await ps.labs.saveResult(
                l.id,
                name: f['name']!.text,
                value: f['value']!.text,
                unit: t('unit'),
                range: t('range'),
                flag: t('flag'),
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = LabResultWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true) await read();
  }

  Future<void> _release(LabResult r) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: LabResultWords.releaseAsk,
      builder: (c) => Stacked([
        CapsuleButton(label: LabResultWords.releaseYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: LabResultWords.keepHeld,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    final a = await ps.labs.release(r.id);
    if (!mounted) return;
    if (!a.ok) setState(() => _said = LabResultWords.refusal(a.word));
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final o = _o;
    if (o == null) {
      return DetailScaffold(
        title: LabResultWords.results,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final works = o.role == TeamRole.owner || o.role == TeamRole.pathologist || o.role == TeamRole.technician;
    final releases = o.role == TeamRole.owner || o.role == TeamRole.pathologist;
    final testing = o.status == LabStatus.received || o.status == LabStatus.testing;
    final why = LabResultWords.notReady(o.notReady);
    return DetailScaffold(
      title: o.forName,
      onBack: () => back(context),
      action: testing && o.role == TeamRole.pathologist && o.notReady == null
          ? dock(LabResultWords.sign, () => to(context, 'L6-one'))
          : null,
      hero: Stacked([
        KindPill(label: LabSide.standsAt(o.status), palette: Porcelain.of(context).palette),
        Txt.title(LabSide.fromDoctor(o.doctor)),
        if (o.receivedAt case final t?) Txt.sub('At the bench: ${BookCopy.when(t, now)}', muted: true),
      ], gap: 6),
      sections: [
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.ink)),
        for (final l in o.lines.where((l) => l.canDo == true))
          Section(
            l.title,
            child: PorcelainCard(
              child: Stacked([
                if (o.resultsOf(l.id).isEmpty) const Txt.sub(LabResultWords.notYet, muted: true),
                for (final r in o.resultsOf(l.id)) ...[
                  LabValue(r.name, [r.value, ?r.unit].join(' '), range: r.range, mark: r.flag),
                  Wrapped([
                    StatePill(r.fromMachine ? LabResultWords.fromMachine : LabResultWords.typed, tone: Tone.info),
                    if (r.critical) StatePill(LabResultWords.critical, tone: Tone.error),
                    if (r.held) StatePill(LabResultWords.held(r), tone: Tone.warning),
                  ]),
                  if (r.held && releases)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(
                        label: LabResultWords.release,
                        tone: CapsuleTone.white,
                        onPressed: () => _release(r),
                      ),
                    ),
                ],
                if (works && testing)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink(label: LabResultWords.type, onPressed: () => _type(l)),
                  ),
              ], gap: 8),
            ),
          ),
        const Txt.caption(LabResultWords.copyNote),
        if (testing && why.isNotEmpty) Txt.sub(why, muted: true),
        if (works && testing)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: LabResultWords.pull,
              tone: CapsuleTone.white,
              busy: _busy,
              onPressed: () => _pull(o),
            ),
          ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- QFLAG

/// QFLAG: every value held across the lab's orders, then each test's control runs with the rule they met; a new run.
class LabQuality extends StatefulWidget {
  const LabQuality({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<LabQuality> createState() => _LabQualityState();
}

class _LabQualityState extends State<LabQuality> with LabRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final o = await ps.labs.orgOrders(org);
    if (o.value case final got?) ps.labOrders[org] = got;
    final q = await ps.labs.qc(org);
    if (q.value case final got?) {
      ps.labQc[org] = got;
      final t = await ps.labs.catalogue(org);
      if (t.value case final cat?) ps.labTests[org] = cat.tests;
      return null;
    }
    return q.word ?? o.word;
  }

  Future<void> _add() async {
    final tests = (ps.org == null ? null : ps.labTests[ps.org]) ?? const <LabTest>[];
    if (tests.isEmpty) return;
    var test = tests.first.id;
    var level = 1;
    final initial = <String, String?>{'value': null, 'mean': null, 'sd': null};
    String? said;
    String? rule;
    final done = await showPorcelainSheet<bool>(
      context,
      title: LabResultWords.runTitle,
      builder: (c) => LabFields(
        initial: initial,
        builder: (c, f, set) => Stacked([
          Wrapped([
            for (final t in tests)
              PzChip(t.name, on: t.id == test, kind: PorcelainKind.report, onTap: () => set(() => test = t.id)),
          ]),
          const Txt.label(LabResultWords.level, muted: true),
          Wrapped([
            for (final l in [1, 2, 3])
              PzChip('L$l', on: l == level, kind: PorcelainKind.report, onTap: () => set(() => level = l)),
          ]),
          for (final (k, label) in [
            ('value', LabResultWords.value),
            ('mean', LabResultWords.mean),
            ('sd', LabResultWords.sd),
          ]) ...[
            Txt.label(label, muted: true),
            PzInput(controller: f[k]!, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          ],
          if (said case final s?) Txt.sub(s, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: LabResultWords.save,
            expand: true,
            onPressed: () async {
              final v = num.tryParse(f['value']!.text.trim());
              final m = num.tryParse(f['mean']!.text.trim());
              final s = num.tryParse(f['sd']!.text.trim());
              if (v == null || m == null || s == null || s <= 0) {
                set(() => said = LabResultWords.runRefused);
                return;
              }
              final r = await ps.labs.qcAdd(test, level, v, m, s);
              if (!c.mounted) return;
              if (r.value case final got?) {
                rule = got.rule;
                Navigator.of(c).pop(true);
              } else {
                set(() => said = LabResultWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done != true || !mounted) return;
    HapticFeedback.selectionClick();
    await read();
    if (mounted) setState(() => _said = LabResultWords.rule(rule));
  }

  String? _said;

  @override
  Widget build(BuildContext context) {
    final org = ps.org;
    final v = org == null ? null : ps.labOrders[org];
    final qc = org == null ? null : ps.labQc[org];
    final held = [
      for (final o in v?.orders ?? const <LabVisit>[])
        if (o.held > 0) o,
    ];
    final mayRun = v?.role == TeamRole.owner || v?.role == TeamRole.pathologist || v?.role == TeamRole.technician;
    return DetailScaffold(
      title: LabResultWords.quality,
      onBack: () => back(context),
      action: mayRun && qc != null ? dock(LabResultWords.addRun, () => unawaited(_add())) : null,
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 160))
        else if (qc == null)
          notRead()
        else ...[
          Section(
            LabResultWords.heldValues,
            child: held.isEmpty
                ? const Txt.sub(LabResultWords.heldNone, muted: true)
                : ListCard(
                    children: [
                      for (final o in held)
                        ListRow(
                          title: o.forName,
                          subtitle: LabSide.testingLine(o),
                          leading: const PartnerCircle(RisoGlyph.tube),
                          trailing: StatePill(LabResultWords.testHeld, tone: Tone.warning),
                          onTap: () {
                            ps.labOrder = o.id;
                            to(context, 'L4');
                          },
                        ),
                    ],
                  ),
          ),
          Section(
            LabResultWords.controls,
            child: qc.isEmpty
                ? const Txt.sub(LabResultWords.noControls, muted: true)
                : ListCard(
                    children: [
                      for (final t in qc)
                        ListRow(
                          title: t.name,
                          subtitle: t.runs.isEmpty
                              ? LabResultWords.noControls
                              : t.runs.take(3).map(LabResultWords.runLine).join('  ·  '),
                          leading: const PartnerCircle(RisoGlyph.check),
                          trailing: t.held ? StatePill(LabResultWords.testHeld, tone: Tone.warning) : null,
                        ),
                    ],
                  ),
          ),
          const Txt.caption(LabResultWords.westgard),
        ],
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ L5, CHAIN

/// L5: one critical value as printed, where it stands in the chain, who was told and when, the next step's time; I've
/// seen it, or, at the last step, the patient's number and I called them.
class LabCriticalPage extends StatefulWidget {
  const LabCriticalPage({super.key, this.sampleCritical, this.sampleRole = TeamRole.pathologist});
  final String? sampleCritical;
  final TeamRole sampleRole;

  @override
  State<LabCriticalPage> createState() => _LabCriticalPageState();
}

class _LabCriticalPageState extends State<LabCriticalPage> with LabRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, critical: widget.sampleCritical));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.criticals(org);
    if (r.value case final got?) {
      ps.labCriticals[org] = got;
      return null;
    }
    return r.word;
  }

  LabCritical? get _c {
    final org = ps.org;
    final id = ps.labCritical;
    if (org == null || id == null) return null;
    return (ps.labCriticals[org] ?? const <LabCritical>[]).where((x) => x.id == id).firstOrNull;
  }

  Future<void> _seen(LabCritical x) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.labs.seen(x.id);
    if (!mounted) return;
    if (r.ok) HapticFeedback.mediumImpact();
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : LabResultWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final x = _c;
    if (x == null) {
      return DetailScaffold(
        title: LabResultWords.chain,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final sos = RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos);
    final atPatient = x.step == 'patient';
    return DetailScaffold(
      title: x.forName,
      onBack: () => back(context),
      action: x.open
          ? dock(atPatient ? LabResultWords.called : LabResultWords.seen, () => _seen(x), busy: _busy)
          : null,
      hero: Stacked([
        KindPill(label: x.open ? LabResultWords.stepTitle(x.step) : LabResultWords.closed, palette: sos),
        LabValue(
          x.test ?? x.result.name,
          [x.result.value, ?x.result.unit].join(' '),
          range: x.result.range,
          mark: x.result.flag,
        ),
        Txt.sub(
          !x.open
              ? LabResultWords.seenBy(x, now)
              : x.nextAt != null
              ? LabResultWords.next(x.nextAt!)
              : LabResultWords.last,
          muted: true,
        ),
      ], gap: 6),
      sections: [
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (x.open && atPatient && x.phone != null)
          PorcelainCard(
            child: Stacked([
              const Txt.sub(LabResultWords.callLine),
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(
                  label: LabResultWords.call,
                  tone: CapsuleTone.white,
                  icon: RisoGlyph.phone,
                  onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '+${x.phone}'))),
                ),
              ),
            ], gap: 10),
          ),
        Section(
          'Who was told',
          child: ListCard(
            children: [
              for (final l in x.log.reversed)
                ListRow(
                  title: LabResultWords.log(l),
                  subtitle: BookCopy.when(l.at, now),
                  leading: PartnerCircle(l.kind == 'alerted' ? RisoGlyph.bell : RisoGlyph.check),
                ),
            ],
          ),
        ),
        const Txt.caption(LabResultWords.how),
      ],
    );
  }
}

/// CHAIN: every critical value, the open ones first, each with where it stands; opens L5.
class LabChain extends StatefulWidget {
  const LabChain({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<LabChain> createState() => _LabChainState();
}

class _LabChainState extends State<LabChain> with LabRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.criticals(org);
    if (r.value case final got?) {
      ps.labCriticals[org] = got;
      return null;
    }
    return r.word;
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final list = ps.org == null ? null : ps.labCriticals[ps.org];
    final open = [...?list?.where((x) => x.open)];
    final shut = [...?list?.where((x) => !x.open)];
    ListRow row(LabCritical x) => ListRow(
      title: x.forName,
      subtitle: x.open
          ? '${x.test ?? x.result.name} ${x.result.value} · ${LabResultWords.stepTitle(x.step)}'
          : LabResultWords.seenBy(x, now),
      leading: PartnerCircle(x.open ? RisoGlyph.bell : RisoGlyph.check),
      trailing: x.open ? StatePill(LabResultWords.open, tone: Tone.error) : null,
      onTap: () {
        ps.labCritical = x.id;
        to(context, 'L5');
      },
    );
    return DetailScaffold(
      title: LabResultWords.chain,
      onBack: () => back(context),
      hero: const Txt.sub(LabResultWords.how, muted: true),
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 160))
        else if (list == null)
          notRead()
        else if (list.isEmpty)
          const Txt.sub(LabResultWords.none, muted: true)
        else ...[
          if (open.isNotEmpty) Section(LabResultWords.open, child: ListCard(children: [for (final x in open) row(x)])),
          if (shut.isNotEmpty)
            Section(LabResultWords.closed, child: ListCard(children: [for (final x in shut) row(x)])),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------------ L6

/// L6: the reports, those in testing and those signed; the bar's Reports tab.
class LabReports extends StatefulWidget {
  const LabReports({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<LabReports> createState() => _LabReportsState();
}

class _LabReportsState extends State<LabReports> with LabRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.orgOrders(org);
    if (r.value case final got?) {
      ps.labOrders[org] = got;
      return null;
    }
    return r.word;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final now = clock.now();
    final v = ps.org == null ? null : ps.labOrders[ps.org];
    final testing = v?.inProcess ?? const <LabVisit>[];
    final signed = [
      for (final o in v?.orders ?? const <LabVisit>[])
        if (o.status == LabStatus.signed) o,
    ];
    void open(String id, LabVisit o) {
      ps.labOrder = o.id;
      to(context, id);
    }

    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.lab.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: LabResultWords.reports,
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : v == null
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: LabResultWords.reports, palette: PorcelainKind.report.palette(p.colors)),
                const SizedBox(height: 8),
                Txt.title(
                  testing.isEmpty && signed.isEmpty
                      ? LabResultWords.noReports
                      : testing.isEmpty
                      ? PartnerWords.nothing
                      : '${testing.length} in testing',
                ),
                Txt.sub(
                  testing.isEmpty && signed.isEmpty ? LabResultWords.noReportsLine : LabResultWords.copyNote,
                  muted: true,
                ),
              ],
            ),
      sections: [
        if (testing.isNotEmpty)
          Section(
            LabResultWords.toSign,
            child: ListCard(
              children: [
                for (final o in testing)
                  ListRow(
                    title: o.forName,
                    subtitle: [LabSide.tests(o.tests), LabSide.testingLine(o)].where((x) => x.isNotEmpty).join(' · '),
                    leading: const PartnerCircle(RisoGlyph.tube),
                    trailing: o.critical ? StatePill(LabResultWords.critical, tone: Tone.error) : null,
                    onTap: () => open('L4', o),
                  ),
              ],
            ),
          ),
        if (signed.isNotEmpty)
          Section(
            LabResultWords.signedWeek,
            child: ListCard(
              children: [
                for (final o in signed)
                  ListRow(
                    title: o.forName,
                    subtitle: o.signedAt == null ? LabSide.tests(o.tests) : BookCopy.when(o.signedAt!, now),
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: () => open('L6-one', o),
                  ),
              ],
            ),
          ),
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, ProKind.lab, 2),
    );
  }
}

/// L6's one report: signed, with its values as printed, who signed and when, where it went, the doctor's note; or, for
/// the pathologist, the report to sign once every value is in and none is held.
class LabSigned extends StatefulWidget {
  const LabSigned({super.key, this.sampleOrder, this.sampleRole = TeamRole.owner});
  final String? sampleOrder;
  final TeamRole sampleRole;

  @override
  State<LabSigned> createState() => _LabSignedState();
}

class _LabSignedState extends State<LabSigned> with LabRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, order: widget.sampleOrder), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.labOrder;
    if (id == null) return 'not_found';
    final r = await ps.labs.order(id);
    if (r.value case final got?) {
      ps.labPages[id] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _sign(LabOrgOrder o) async {
    if (_busy) return;
    final yes = await showPorcelainSheet<bool>(
      context,
      title: LabResultWords.signTitle,
      builder: (c) => Stacked([
        const Txt.sub(LabResultWords.signLine),
        CapsuleButton(label: LabResultWords.sign, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: LabSide.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.labs.sign(o.id);
    if (!mounted) return;
    if (r.ok) HapticFeedback.mediumImpact();
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok
          ? null
          : (LabResultWords.notReady(r.word).isEmpty
                ? LabResultWords.refusal(r.word)
                : LabResultWords.notReady(r.word));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final o = ps.labOrder == null ? null : ps.labPages[ps.labOrder];
    if (o == null) {
      return DetailScaffold(
        title: LabResultWords.reports,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final signed = o.status == LabStatus.signed;
    final testing = o.status == LabStatus.received || o.status == LabStatus.testing;
    final mine = o.role == TeamRole.pathologist;
    return DetailScaffold(
      title: o.forName,
      onBack: () => back(context),
      action: testing && mine && o.notReady == null ? dock(LabResultWords.sign, () => _sign(o), busy: _busy) : null,
      hero: Stacked([
        KindPill(
          label: signed ? LabResultWords.signed : LabSide.standsAt(o.status),
          palette: PorcelainKind.report.palette(c),
        ),
        Txt.title(LabSide.fromDoctor(o.doctor)),
        if (signed && o.signedAt != null)
          Txt.sub(LabResultWords.signedBy(o.signer, o.signedAt!, now), muted: true)
        else if (testing && !mine)
          const Txt.sub(LabResultWords.signOnly, muted: true)
        else if (testing && o.notReady != null)
          Txt.sub(LabResultWords.notReady(o.notReady), muted: true),
      ], gap: 6),
      sections: [
        PorcelainCard(
          child: Stacked([
            for (final l in o.lines.where((l) => l.canDo == true))
              for (final r in o.resultsOf(l.id))
                LabValue(r.name, [r.value, ?r.unit].join(' '), range: r.range, mark: r.flag),
          ], gap: 0),
        ),
        const Txt.caption(LabResultWords.copyNote),
        if (signed) ...[
          const Txt.sub(LabResultWords.delivered, muted: true),
          if (o.doctor != null)
            Section(LabResultWords.doctorNote, child: Txt.sub(o.note ?? LabResultWords.noNote, muted: o.note == null)),
        ],
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ L1-tests

/// The lab's own tests: names (and the names doctors write for them), prices, tubes, fasting, home or not, the machine's
/// code, the change line that holds a value and the critical lines; only the owner or the pathologist changes them.
class LabCatalogue extends StatefulWidget {
  const LabCatalogue({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<LabCatalogue> createState() => _LabCatalogueState();
}

class _LabCatalogueState extends State<LabCatalogue> with LabRead {
  bool _started = false;
  TeamRole? _role;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.catalogue(org);
    if (r.value case final got?) {
      ps.labTests[org] = got.tests;
      _role = got.role;
      return null;
    }
    return r.word;
  }

  Future<void> _edit(LabTest? t) async {
    final org = ps.org;
    if (org == null) return;
    String n(num? x) => x == null ? '' : '$x';
    final initial = <String, String?>{
      'name': t?.name,
      'also': t?.also.join(', '),
      'price': t == null ? null : rupees(t.pricePaise).replaceAll('₹', '').replaceAll(',', ''),
      'tube': t?.tube,
      'fasting': t == null ? '0' : '${t.fastingHours}',
      'hours': t == null ? '24' : '${t.reportHours}',
      'code': t?.code,
      'delta': n(t?.deltaPct),
      'low': n(t?.criticalLow),
      'high': n(t?.criticalHigh),
      'unit': t?.criticalUnit,
    };
    var home = t?.home ?? true;
    var active = t?.active ?? true;
    String? said;
    final done = await showPorcelainSheet<bool>(
      context,
      title: t?.name ?? LabResultWords.add,
      builder: (c) => LabFields(
        initial: initial,
        builder: (c, f, set) => Stacked([
          for (final (k, label, number) in [
            ('name', LabResultWords.testName, false),
            ('also', LabResultWords.also, false),
            ('price', LabResultWords.price, true),
            ('tube', LabResultWords.tube, false),
            ('fasting', LabResultWords.fasting, true),
            ('hours', LabResultWords.reportHours, true),
            ('code', LabResultWords.code, false),
            ('delta', LabResultWords.delta, true),
            ('low', LabResultWords.critLow, true),
            ('high', LabResultWords.critHigh, true),
            ('unit', LabResultWords.critUnit, false),
          ]) ...[
            Txt.label(label, muted: true),
            PzInput(
              controller: f[k]!,
              keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
            ),
          ],
          ToggleRow(LabResultWords.atHome, on: home, onChanged: (v) => set(() => home = v)),
          ToggleRow(LabResultWords.active, on: active, onChanged: (v) => set(() => active = v)),
          if (said case final s?) Txt.sub(s, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: LabResultWords.save,
            expand: true,
            onPressed: () async {
              String? txt(String k) => f[k]!.text.trim().isEmpty ? null : f[k]!.text.trim();
              final price = paiseFrom(f['price']!.text);
              final fasting = int.tryParse(f['fasting']!.text.trim());
              final hours = int.tryParse(f['hours']!.text.trim());
              if (price == null) return set(() => said = LabResultWords.refusal('field_invalid:price'));
              if (fasting == null || hours == null) {
                return set(() => said = LabResultWords.refusal('field_invalid:hours'));
              }
              final next = LabTest(
                id: t?.id ?? '',
                name: f['name']!.text.trim(),
                also: [
                  for (final a in f['also']!.text.split(','))
                    if (a.trim().isNotEmpty) a.trim(),
                ],
                pricePaise: price,
                tube: f['tube']!.text.trim(),
                fastingHours: fasting,
                home: home,
                reportHours: hours,
                code: txt('code'),
                deltaPct: int.tryParse(f['delta']!.text.trim()),
                criticalLow: num.tryParse(f['low']!.text.trim()),
                criticalHigh: num.tryParse(f['high']!.text.trim()),
                criticalUnit: txt('unit'),
                active: active,
              );
              final r = await ps.labs.saveTest(org, t?.id, next);
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = LabResultWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true) await read();
  }

  @override
  Widget build(BuildContext context) {
    final tests = ps.org == null ? null : ps.labTests[ps.org];
    final keeps = _role == TeamRole.owner || _role == TeamRole.pathologist;
    return DetailScaffold(
      title: LabResultWords.tests,
      onBack: () => back(context),
      action: keeps ? dock(LabResultWords.add, () => unawaited(_edit(null))) : null,
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 160))
        else if (tests == null)
          notRead()
        else if (tests.isEmpty)
          const Txt.sub(LabResultWords.noTests, muted: true)
        else
          ListCard(
            children: [
              for (final t in tests)
                ListRow(
                  title: t.name,
                  subtitle: LabResultWords.testLine(t),
                  leading: const PartnerCircle(RisoGlyph.tube),
                  trailing: t.qcHeld ? StatePill(LabResultWords.testHeld, tone: Tone.warning) : null,
                  onTap: keeps ? () => _edit(t) : null,
                ),
            ],
          ),
        if (ready && tests != null && !keeps) const Txt.caption(LabResultWords.ownerOnly),
      ],
    );
  }
}
