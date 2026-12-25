// Pro: machines (deep 20 sections 2 and 3). MC1 your machines: every box paired to this account and every machine it
// has heard, held results counted. MC2 one machine: name it and confirm it once, its held results first (released only
// by a person), every result exactly as the machine printed it, and its codes mapped to LOINC with the person's own
// hold line (LM1 and LM2 for a doctor's own machines). MC3 connect a machine: the box, a one-time code, the machine's
// own settings, a test result. Live on `my_bridges` … `remove_bridge` (20261224120000_machines) in the real app; a
// sample clinic box in the atlas. Results reach no patient until lab orders switch on.

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/pro/machines.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Machines';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

abstract final class MachineWords {
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'am' : 'pm'}';
  }

  static String dm(DateTime t) => '${t.day} ${months[t.month - 1]}';
  static String when(DateTime t, DateTime now) =>
      t.year == now.year && t.month == now.month && t.day == now.day ? hm(t) : '${dm(t)}, ${hm(t)}';

  // MC1
  static const title = 'Your machines';
  static const none = 'Nothing connected yet';
  static const noneLine = 'Pair a small box beside the machine, and every result it sends arrives here as printed.';
  static String line(int machines, int boxes, int held) =>
      '${machines == 1 ? '1 machine' : '$machines machines'} on ${boxes == 1 ? '1 box' : '$boxes boxes'}.'
      '${held == 0
          ? ''
          : held == 1
          ? ' 1 result is held for you.'
          : ' $held results are held for you.'}';
  static String heard(DateTime? t, DateTime now) => t == null ? 'Not heard from yet' : 'Heard ${when(t, now)}';
  static const newOne = 'New: name it and confirm it once';
  static String held(int n) => n == 1 ? '1 held' : '$n held';
  static const connect = 'Connect a machine';
  static const unpair = 'Unpair this box';
  static const unpairAsk = 'Unpair this box?';
  static const unpairWhy = 'Its key stops working at once. What it already sent stays here.';
  static const yesUnpair = 'Yes, unpair';
  static const notNow = 'Not now';
  static const rule =
      'Only with the lab’s or clinic’s permission, through each machine’s own interface; never around a maker’s lock.';
  static const stays = 'Results stay with you. They reach no patient until lab orders switch on.';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const cantRead = 'Can’t reach ApneDoctors';
  static const cantReadLine = 'Your machines show here once it answers.';
  static const tryAgain = 'Try again';
  static const notVerified = 'Only verified doctors and partners connect machines.';

  // MC2
  static String sub(Machine m) => '${protocolLabel(m.protocol)} · ${m.identShown}';
  static const confirmTitle = 'Name it and confirm it once';
  static const confirmLine = 'So you know which machine sent what. A person confirms each machine once.';
  static const kindAsk = 'What it is';
  static const nameAsk = 'A name you’ll know it by';
  static const confirm = 'Confirm';
  static const confirmed = 'Confirmed.';
  static const heldTitle = 'Held for you';
  static String heldLine(MachineResult r, DateTime? since) =>
      'Changed ${r.heldChangePct ?? 0}% since the same patient’s last'
      '${since == null ? '' : ' on ${dm(since)}'}, past the line you set.';
  static const release = 'Release it';
  static const releaseAsk = 'Release this result?';
  static const releaseWhy = 'It stays exactly as the machine printed it. Releasing only says a person looked.';
  static const yesRelease = 'Yes, release';
  static const results = 'As the machine printed them';
  static String value(MachineResult r) => [
    if (r.value != null) [r.value, r.unit].whereType<String>().join(' '),
    if (r.range != null) 'range ${r.range}',
    if (r.flag != null) 'flag ${r.flag}',
  ].join(' · ');
  static String clockLine(MachineResult r) {
    final t = machineClock(r.machineAt);
    return [
      if (t != null) '${dm(t)}, ${hm(t)} by its clock',
      if (r.sample != null) 'sample ${r.sample}',
      if (r.loinc != null) 'LOINC ${r.loinc}',
      if (r.state == ResultState.released) 'released',
    ].join(' · ');
  }

  static String study(MachineStudy s) => [
    ?s.modality,
    if (s.images > 0) s.images == 1 ? '1 image' : '${s.images} images',
    if (s.accession != null) 'accession ${s.accession}',
  ].join(' · ');
  static const imagesStay = 'The images stay on the box.';
  static const noResults = 'Nothing sent yet';
  static const noResultsLine = 'Send a test result from the machine and it shows here.';
  static const asPrinted =
      'Values, ranges and flags are the machine’s, as printed. ApneDoctors never converts or judges them.';
  static const codes = 'Its codes';
  static String codeLine(MachineCode c) => [
    c.loinc == null ? 'No LOINC yet' : 'LOINC ${c.loinc}',
    c.holdPct == null ? 'never held' : 'held past ${c.holdPct}%',
  ].join(' · ');
  static const codesLine = 'Map each to LOINC once, and set your own hold line if you want one.';
  static String codeTitle(String c) => 'Code $c';
  static const loinc = 'LOINC code, like 2345-7';
  static const hold = 'Hold when it changes this much, in % (empty: never)';
  static const save = 'Save';
  static const saved = 'Saved.';

  // MC3
  static const connectTitle = 'Connect a machine';
  static const connectSub = 'About ten minutes, with the machine’s own settings';
  static const step1 = 'A small box beside the machine';
  static const step1Line =
      'A Raspberry Pi or the lab’s Windows PC, on the same network as the machine, running ApneDoctors’ bridge.';
  static const step2 = 'Pair it with a code';
  static const step2Line = 'The code works once, for 30 minutes.';
  static const makeCode = 'Make a code';
  static String works(DateTime t) => 'Works once, till ${hm(t)}.';
  static String typeIt(String c) => 'On the box: python -m apnedoctors_bridge pair $c';
  static const copy = 'Copy the code';
  static const copied = 'Copied.';
  static const step3 = 'Point the machine at the box';
  static const step3Line =
      'In the machine’s own settings: lab analysers by ASTM or HL7 to the box’s address; imaging by DICOM to '
      'APNEBRIDGE on port 11112.';
  static const step4 = 'Send a test result';
  static const step4Line = 'It shows under Your machines. Name it and confirm it once.';
  static const tooMany = 'You have 5 codes waiting. Use one, or wait 30 minutes.';

  static String word(String? w) => switch (w) {
    'not_verified' => notVerified,
    'too_many_codes' => tooMany,
    'kind_needed' => 'Pick what it is.',
    'name_needed' => 'Give it a name you’ll know it by.',
    'loinc_format' => 'A LOINC code looks like 2345-7.',
    'hold_range' => 'A hold line is from 1% to 1000%.',
    'not_held' => 'It isn’t held any more.',
    'not_found' => 'That isn’t here any more.',
    _ => 'Can’t reach ApneDoctors. Nothing was changed. Try again.',
  };
}

/// The machine open in the atlas (the real app keeps it on `LivePro.machineOpen`).
abstract final class MachineOpen {
  static String? id;
}

final _atlasBoxes = MemoryMachinesService.sample();

MachinesService _service(BuildContext context, {bool none = false}) =>
    LiveWorld.maybeOf(context)?.pro?.machines ?? (none ? MemoryMachinesService() : _atlasBoxes);

String? _openId(BuildContext context) => LiveWorld.maybeOf(context)?.pro?.machineOpen ?? MachineOpen.id;

void _open(BuildContext context, String id) {
  final pro = LiveWorld.maybeOf(context)?.pro;
  if (pro != null) pro.machineOpen = id;
  MachineOpen.id = id;
  to(context, 'MC2');
}

final List<ScreenEntry> proMachineScreens = [
  _e('MC1', 'Your machines', (c) => const MachinesScreen()),
  _e('MC1-none', 'Your machines: nothing yet', (c) => const MachinesScreen(none: true)),
  _e('MC2', 'One machine: what it sent', (c) => const MachineScreen(sample: 'm-chem')),
  _e('MC2-new', 'One machine: name it and confirm it', (c) => const MachineScreen(sample: 'm-ecg')),
  _e('MC3', 'Connect a machine', (c) => const ConnectScreen()),
];

Future<bool> _ask(BuildContext context, String title, String why, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => Stacked([
        Txt.sub(why, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(context).pop(true)),
        CapsuleButton(
          label: MachineWords.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ], gap: 12),
    ) ??
    false;

// ------------------------------------------------------------------------------------------------------------------ MC1

class MachinesScreen extends StatefulWidget {
  const MachinesScreen({super.key, this.none = false});
  final bool none;

  @override
  State<MachinesScreen> createState() => _MachinesScreenState();
}

class _MachinesScreenState extends State<MachinesScreen> {
  List<Bridge>? _boxes;
  String? _word;
  bool _stale = false;
  bool _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_boxes != null || _reading) return;
    _boxes = LiveWorld.maybeOf(context)?.pro?.bridgesRead;
    _read();
  }

  Future<void> _read() async {
    setState(() => _reading = true);
    final got = await _service(context, none: widget.none).bridges();
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (got.ok) {
        _boxes = got.value;
        _stale = false;
        _word = null;
        LiveWorld.maybeOf(context)?.pro?.bridgesRead = got.value;
      } else {
        _word = got.word;
        _stale = _boxes != null;
      }
    });
  }

  Future<void> _unpair(Bridge b) async {
    if (!await _ask(context, MachineWords.unpairAsk, MachineWords.unpairWhy, MachineWords.yesUnpair)) return;
    if (!mounted) return;
    final got = await _service(context, none: widget.none).removeBridge(b.id);
    if (!mounted) return;
    if (got.ok) {
      await _read();
    } else {
      setState(() => _word = got.word);
    }
  }

  Widget _box(Bridge b, DateTime now) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ProIconCircle(RisoGlyph.mobile),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.sub(b.name, bold: true),
                    Txt.label(MachineWords.heard(b.lastSeen?.toLocal(), now), muted: true),
                  ],
                ),
              ),
            ],
          ),
          for (final m in b.machines) ...[
            Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
            Pressable(
              onTap: () => _open(context, m.id),
              semanticLabel: m.shown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.sub(m.shown, bold: true),
                        Text(
                          !m.confirmed
                              ? MachineWords.newOne
                              : m.last == null
                              ? MachineWords.noResults
                              : '${m.last!.what} ${MachineWords.value(m.last!)}',
                          style: PorcelainText.body.copyWith(color: c.muted),
                        ),
                        if (m.held > 0 || !m.confirmed) ...[
                          const SizedBox(height: 6),
                          KindPill(
                            label: m.held > 0 ? MachineWords.held(m.held) : protocolLabel(m.protocol),
                            palette: m.held > 0
                                ? RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep)
                                : PorcelainKind.later.palette(c),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  RisoIcon(RisoGlyph.forward, size: 20, color: c.muted),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(label: MachineWords.unpair, onPressed: () => _unpair(b)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final boxes = _boxes;
    final machines = boxes?.fold<int>(0, (n, b) => n + b.machines.length) ?? 0;
    final held = boxes?.fold<int>(0, (n, b) => n + b.machines.fold<int>(0, (k, m) => k + m.held)) ?? 0;
    return DetailScaffold(
      title: MachineWords.title,
      onBack: () => back(context),
      hero: boxes == null || boxes.isEmpty
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(
                MachineWords.line(machines, boxes.length, held),
                style: PorcelainText.body.copyWith(color: c.ink),
              ),
            ),
      sections: [
        if (boxes == null && _word != null)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.mobile),
              Txt.title(_word == 'not_verified' ? MachineWords.notVerified : MachineWords.cantRead),
              if (_word != 'not_verified') ...[
                const Txt.sub(MachineWords.cantReadLine, muted: true),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: MachineWords.tryAgain,
                    tone: CapsuleTone.white,
                    busy: _reading,
                    onPressed: _read,
                  ),
                ),
              ],
            ], gap: 8),
          )
        else if (boxes == null)
          const Skeleton(
            label: 'Reading your machines',
            child: Column(
              children: [
                SkeletonLine(style: PorcelainText.title),
                SizedBox(height: 12),
                SkeletonLine(style: PorcelainText.body, widthFactor: .7),
              ],
            ),
          )
        else ...[
          if (_stale) Semantics(liveRegion: true, child: const Txt.sub(MachineWords.stale, muted: true)),
          if (_word != null && boxes.isNotEmpty && !_stale)
            Semantics(liveRegion: true, child: Txt.sub(MachineWords.word(_word), muted: true)),
          if (boxes.isEmpty)
            PorcelainCard(
              child: Stacked([
                const ProIconCircle(RisoGlyph.mobile),
                const Txt.title(MachineWords.none),
                const Txt.sub(MachineWords.noneLine, muted: true),
              ], gap: 8),
            )
          else
            for (final b in boxes) _box(b, now),
          CapsuleButton(label: MachineWords.connect, expand: true, onPressed: () => to(context, 'MC3')),
        ],
        const Txt.label(MachineWords.rule, muted: true),
        const Txt.label(MachineWords.stays, muted: true),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------------ MC2

class MachineScreen extends StatefulWidget {
  const MachineScreen({super.key, this.sample});

  /// The atlas's machine when nothing is open.
  final String? sample;

  @override
  State<MachineScreen> createState() => _MachineScreenState();
}

class _MachineScreenState extends State<MachineScreen> {
  MachinePage? _page;
  String? _word;
  String? _said;
  String? _confirmWord;
  bool _busy = false;
  MachineKind? _kind;
  final _name = TextEditingController();

  String? get _id => _openId(context) ?? widget.sample;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page == null && !_busy) _read();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final id = _id;
    if (id == null) return;
    _busy = true;
    final got = await _service(context).page(id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (got.ok) {
        _page = got.value;
        _kind ??= got.value!.machine.kind;
      } else {
        _word = got.word;
      }
    });
  }

  Future<void> _do(Future<MAnswer<bool>> Function() call, String said) async {
    setState(() => _busy = true);
    final got = await call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = got.ok ? said : MachineWords.word(got.word);
    });
    if (got.ok) {
      LiveWorld.maybeOf(context)?.pro?.bridgesRead = null;
      await _read();
    }
  }

  Future<void> _confirm(Machine m) async {
    final k = _kind;
    if (k == null) return setState(() => _confirmWord = MachineWords.word('kind_needed'));
    if (_name.text.trim().isEmpty) return setState(() => _confirmWord = MachineWords.word('name_needed'));
    setState(() => _confirmWord = null);
    await _do(() => _service(context).confirm(m.id, k, _name.text.trim()), MachineWords.confirmed);
  }

  Future<void> _release(MachineResult r) async {
    if (!await _ask(context, MachineWords.releaseAsk, MachineWords.releaseWhy, MachineWords.yesRelease)) return;
    if (!mounted) return;
    await _do(() => _service(context).release(r.id), MachineWords.release);
  }

  Future<void> _code(Machine m, MachineCode code) async {
    final got = await showPorcelainSheet<({String loinc, String hold})>(
      context,
      title: MachineWords.codeTitle(code.code),
      builder: (context) => _CodeSheet(code: code),
    );
    if (got == null || !mounted) return;
    final l = got.loinc.trim(), h = got.hold.trim();
    if (l.isNotEmpty && !looksLikeLoinc(l)) return setState(() => _said = MachineWords.word('loinc_format'));
    final pct = h.isEmpty ? null : int.tryParse(h);
    if (h.isNotEmpty && (pct == null || pct < 1 || pct > 1000)) {
      return setState(() => _said = MachineWords.word('hold_range'));
    }
    await _do(() => _service(context).setCode(m.id, code.code, l.isEmpty ? null : l, pct), MachineWords.saved);
  }

  Widget _result(MachineResult r) {
    final c = Porcelain.of(context).colors;
    final s = r.studyInfo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.sub(r.what, bold: true),
        if (r.study && s != null) ...[
          Text(MachineWords.study(s), style: PorcelainText.body.copyWith(color: c.ink)),
          const Txt.label(MachineWords.imagesStay, muted: true),
        ] else
          Text(MachineWords.value(r), style: PorcelainText.body.copyWith(color: c.ink)),
        if (MachineWords.clockLine(r).isNotEmpty) Txt.label(MachineWords.clockLine(r), muted: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final page = _page;
    final m = page?.machine;
    final held = [
      for (final r in page?.results ?? const <MachineResult>[])
        if (r.state == ResultState.held) r,
    ];
    final rest = [
      for (final r in page?.results ?? const <MachineResult>[])
        if (r.state != ResultState.held) r,
    ];
    return DetailScaffold(
      title: m?.shown ?? MachineWords.title,
      onBack: () => back(context),
      hero: m == null ? null : Text(MachineWords.sub(m), style: PorcelainText.body.copyWith(color: c.muted)),
      sections: [
        if (page == null)
          _word == null
              ? const Skeleton(
                  label: 'Reading what it sent',
                  child: Column(
                    children: [
                      SkeletonLine(style: PorcelainText.title),
                      SizedBox(height: 12),
                      SkeletonLine(style: PorcelainText.body, widthFactor: .7),
                    ],
                  ),
                )
              : Txt.sub(MachineWords.word(_word), muted: true)
        else ...[
          if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!, muted: true)),
          if (!m!.confirmed)
            Section(
              MachineWords.confirmTitle,
              child: PorcelainCard(
                child: Stacked([
                  const Txt.sub(MachineWords.confirmLine, muted: true),
                  const Txt.label(MachineWords.kindAsk, muted: true),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in MachineKind.values)
                        PzChip(k.label, on: _kind == k, onTap: () => setState(() => _kind = k)),
                    ],
                  ),
                  PzInput(hint: MachineWords.nameAsk, controller: _name),
                  CapsuleButton(label: MachineWords.confirm, expand: true, busy: _busy, onPressed: () => _confirm(m)),
                  if (_confirmWord != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(_confirmWord!, style: PorcelainText.body.copyWith(color: c.warningDeep)),
                    ),
                ], gap: 12),
              ),
            ),
          if (held.isNotEmpty)
            Section(
              MachineWords.heldTitle,
              child: PorcelainCard(
                child: Stacked([
                  for (final (i, r) in held.indexed)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _result(r),
                        const SizedBox(height: 6),
                        Text(
                          MachineWords.heldLine(r, machineClock(r.heldSince)),
                          style: PorcelainText.body.copyWith(color: c.warningDeep),
                        ),
                        const SizedBox(height: 10),
                        CapsuleButton(
                          label: MachineWords.release,
                          tone: m.confirmed && i == 0 ? CapsuleTone.ink : CapsuleTone.white,
                          busy: _busy,
                          onPressed: () => _release(r),
                        ),
                      ],
                    ),
                ], gap: 16),
              ),
            ),
          Section(
            MachineWords.results,
            child: rest.isEmpty && held.isEmpty
                ? PorcelainCard(
                    child: Stacked([
                      const Txt.title(MachineWords.noResults),
                      const Txt.sub(MachineWords.noResultsLine, muted: true),
                    ], gap: 6),
                  )
                : PorcelainCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, r) in rest.indexed) ...[
                          if (i > 0)
                            Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                          _result(r),
                        ],
                      ],
                    ),
                  ),
          ),
          if (page.allCodes.isNotEmpty)
            Section(
              MachineWords.codes,
              child: ListCard(
                children: [
                  for (final code in page.allCodes)
                    ListRow(
                      title: code.code,
                      subtitle: MachineWords.codeLine(code),
                      leading: const ProIconCircle(RisoGlyph.tube),
                      onTap: () => _code(m, code),
                    ),
                ],
              ),
            ),
          const Txt.label(MachineWords.asPrinted, muted: true),
        ],
      ],
    );
  }
}

/// LM1 for one code: its LOINC and the person's own hold line. The sheet owns its fields, so they live as long as it.
class _CodeSheet extends StatefulWidget {
  const _CodeSheet({required this.code});
  final MachineCode code;

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  late final _loinc = TextEditingController(text: widget.code.loinc ?? '');
  late final _hold = TextEditingController(text: widget.code.holdPct?.toString() ?? '');

  @override
  void dispose() {
    _loinc.dispose();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(MachineWords.codesLine, muted: true),
    PzInput(hint: MachineWords.loinc, controller: _loinc),
    PzInput(hint: MachineWords.hold, controller: _hold, keyboardType: TextInputType.number),
    CapsuleButton(
      label: MachineWords.save,
      expand: true,
      onPressed: () => Navigator.of(context).pop((loinc: _loinc.text, hold: _hold.text)),
    ),
  ], gap: 12);
}

// ------------------------------------------------------------------------------------------------------------------ MC3

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  ({String code, DateTime expires})? _code;
  String? _word;
  bool _busy = false;

  Future<void> _make() async {
    setState(() => _busy = true);
    final got = await _service(context).makeCode();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _code = got.value ?? _code;
      _word = got.ok ? null : MachineWords.word(got.word);
    });
  }

  Widget _step(int n, String title, String line, {Widget? below}) {
    final c = Porcelain.of(context).colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Porcelain.of(context).palette.fill, shape: BoxShape.circle),
          child: Text('$n', style: PorcelainText.label.copyWith(color: Porcelain.of(context).palette.deep)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.sub(title, bold: true),
              Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
              if (below != null) ...[const SizedBox(height: 10), below],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final code = _code;
    return DetailScaffold(
      title: MachineWords.connectTitle,
      onBack: () => back(context),
      hero: Text(MachineWords.connectSub, style: PorcelainText.body.copyWith(color: c.muted)),
      sections: [
        PorcelainCard(
          child: Stacked([
            _step(1, MachineWords.step1, MachineWords.step1Line),
            _step(
              2,
              MachineWords.step2,
              MachineWords.step2Line,
              below: code == null
                  ? CapsuleButton(label: MachineWords.makeCode, busy: _busy, onPressed: _make)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          label: code.code.split('').join(' '),
                          child: ExcludeSemantics(
                            child: Text(pairingCode(code.code), style: PorcelainText.title.copyWith(color: c.ink)),
                          ),
                        ),
                        Txt.label(MachineWords.works(code.expires.toLocal()), muted: true),
                        const SizedBox(height: 6),
                        Text(MachineWords.typeIt(code.code), style: PorcelainText.body.copyWith(color: c.ink)),
                        const SizedBox(height: 8),
                        TextLink(
                          label: MachineWords.copy,
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: code.code));
                            if (mounted) setState(() => _word = MachineWords.copied);
                          },
                        ),
                      ],
                    ),
            ),
            _step(3, MachineWords.step3, MachineWords.step3Line),
            _step(4, MachineWords.step4, MachineWords.step4Line),
          ], gap: 20),
        ),
        if (_word != null) Semantics(liveRegion: true, child: Txt.sub(_word!, muted: true)),
        const Txt.label(MachineWords.rule, muted: true),
        const Txt.label(MachineWords.stays, muted: true),
      ],
    );
  }
}
