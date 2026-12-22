// Pro, the pad (plan/deep/13 P12–P25, ROOM; Porcelain 6e), on the live pad service. Every medicine, dose and word of
// advice comes from the doctor: the app writes it down, says it back the way the patient will read it, checks the
// stated allergy word, and sends what she signed. It never suggests a medicine or fills a dose; copied lines stay
// unchecked until she checks each. What waits for a provider (dictation, the QR scan, the drug database, eSign, the
// pharmacy and the record) says so.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show VisitStatus, istDay;
import '../../features/pad/rx.dart';
import '../../features/pad/rx_paper.dart' show RxCopy, RxMark;
import '../../features/pro/pro_desk.dart';
import '../../features/pro/pro_words.dart';
import '../atlas.dart' show ScreenEntry;
import '../kit.dart';
import 'pro_kit.dart';

const _part = ProWords.padPart;

final List<ScreenEntry> proPadScreens = [
  proEntry('PAD', 'The pad’s home', (c) => const ProPadHome(), part: _part),
  proEntry('ROOM', 'Consult room', (c) => const ProRoom(), part: _part),
  proEntry('P12', 'The pad', (c) => const ProPad(), part: _part),
  proEntry('P13', 'Find a patient', (c) => const ProFind(), part: _part),
  proEntry('P14', 'Scan their QR', (c) => const ProScan(), part: _part),
  proEntry('P16a', 'Dictate', (c) => const ProDictate(), part: _part),
  proEntry('P17', 'Add a medicine', (c) => const ProMedicine(), part: _part),
  proEntry('P19', 'Allergy alert', (c) => const ProAllergy(), part: _part),
  proEntry('P20', 'Advice, tests and review', (c) => const ProRest(), part: _part),
  proEntry('P21', 'Check it once', (c) => const ProCheck(), part: _part),
  proEntry('P22', 'Signed and sealed', (c) => const ProSigned(), part: _part),
  proEntry('P23', 'Sent to all three', (c) => const ProSent(), part: _part),
  proEntry('P24', 'Templates', (c) => const ProTemplates(), part: _part),
  proEntry('P25', 'Every prescription', (c) => const ProHistory(), part: _part),
];

const liveProPad = {'PAD', 'ROOM', 'P12', 'P13', 'P14', 'P16a', 'P17', 'P19', 'P20', 'P21', 'P22', 'P23', 'P24', 'P25'};

String _padWrong(PadResult r) =>
    r.word == 'field_invalid' ? RxCopy.field(r.what ?? '') : RxCopy.refused(r.word ?? 'failed');

String _first(String name) => name.split(' ').where((w) => w.isNotEmpty).firstOrNull ?? name;

/// Opens the prescription for [visitId] on the pad (or the one already open); null when it can't.
Future<PadResult> _openRx(LivePro p, String visitId) async {
  final r = await p.desk.pad.open(visitId);
  if (r.rx != null) p.rx = r.rx;
  return r;
}

/// The allergy band: what they shared today, or that they shared nothing (ask them).
class _AllergyBand extends StatelessWidget {
  const _AllergyBand(this.rx);
  final Prescription rx;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final a = rx.patient.allergies;
    return ProBand(
      a.isEmpty ? RxCopy.noAllergyShared : RxCopy.allergyBand(a),
      fill: a.isEmpty ? c.lilac : c.warning,
      ink: a.isEmpty ? c.lilacDeep : c.warningDeep,
      glyph: RisoGlyph.allergy,
      bold: a.isNotEmpty,
    );
  }
}

/// One medicine as a card: the name, how the patient will read it, copied lines asking to be checked.
class _LineCard extends StatelessWidget {
  const _LineCard(this.item, {this.onTap, this.onCheck, this.onRemove, this.kept = false, this.busy = false});
  final RxItem item;
  final VoidCallback? onTap;
  final VoidCallback? onCheck;
  final VoidCallback? onRemove;
  final bool kept;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      color: item.checked ? null : c.warning,
      onTap: onTap,
      child: Stacked([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ProIcon(RisoGlyph.capsule, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([
                Txt.row(item.name),
                Txt.sub(item.howToRead),
                if (item.purpose case final p?) Txt.label('“$p”', muted: true),
                if (kept) Txt.label(RxCopy.allergyNoted, color: c.warningDeep),
              ], gap: 4),
            ),
          ],
        ),
        if (!item.checked || onRemove != null)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!item.checked) ...[
                Txt.label(RxCopy.copiedCheck, color: c.warningDeep, bold: true),
                if (onCheck != null) CapsuleButton(label: RxCopy.checkIt, busy: busy, onPressed: busy ? null : onCheck),
              ],
              if (onRemove != null) TextLink(label: RxCopy.remove, onPressed: busy ? () {} : onRemove!),
            ],
          ),
      ], gap: 10),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- PAD

/// The pad's home: who's in her room now, her templates, what she signed today.
class ProPadHome extends StatefulWidget {
  const ProPadHome({super.key});

  @override
  State<ProPadHome> createState() => _ProPadHomeState();
}

class _ProPadHomeState extends State<ProPadHome> {
  late final LivePro _p = proOf(context);
  List<RxTemplate>? _templates;
  List<RxHistoryRow>? _history;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final t = await _p.desk.pad.templates();
      final h = await _p.desk.pad.history();
      if (_p.day == null) {
        try {
          _p.day = await _p.desk.day(istDay(clock.now()));
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _templates = t;
          _history = h;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = istDay(clock.now());
    final room =
        _p.day?.visits.where((v) => v.status == VisitStatus.inRoom || v.status == VisitStatus.called).toList() ??
        const [];
    final signed = _history?.where((h) => istDay(h.signedAt) == today).toList();
    return DetailScaffold(
      title: 'The pad',
      onBack: () => back(context),
      sections: [
        if (_failed && _history == null) ProCantReach(onRetry: _read),
        if (_failed && _history != null) const OfflinePill(label: ProWords.stale),
        Section(
          'In your room now',
          child: room.isEmpty
              ? const Txt.sub(RxCopy.nobodyInRoom)
              : Stacked([
                  for (final v in room)
                    ListRow(
                      title: '${v.token}. ${v.visitorName}',
                      subtitle: v.plan == 'draft' ? 'A prescription in progress' : 'Write their prescription',
                      onTap: () async {
                        _p.visitId = v.id;
                        await proOpen(context, 'P12');
                        await _read();
                      },
                    ),
                ], gap: 8),
        ),
        Section(
          'Your templates',
          trailing: TextLink(label: 'All', onPressed: () => proOpen(context, 'P24')),
          child: _templates == null
              ? (_failed ? const SizedBox.shrink() : const ProSkeleton(cards: 1, rows: 2))
              : _templates!.isEmpty
              ? const Txt.sub(RxCopy.noTemplates)
              : Stacked([
                  for (final t in _templates!.take(3))
                    ListRow(title: t.name, subtitle: RxCopy.used(t.used), chevron: false),
                ], gap: 8),
        ),
        Section(
          'Signed today',
          trailing: TextLink(label: RxCopy.allPrescriptions, onPressed: () => proOpen(context, 'P25')),
          child: signed == null
              ? (_failed ? const SizedBox.shrink() : const ProSkeleton(cards: 1, rows: 2))
              : signed.isEmpty
              ? const Txt.sub(RxCopy.noneToday)
              : Stacked([for (final h in signed) _HistoryRow(h)], gap: 8),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.h);
  final RxHistoryRow h;

  @override
  Widget build(BuildContext context) => ListRow(
    title: h.age == null ? h.name : '${h.name}, ${h.age}',
    subtitle: [
      proTime(h.signedAt),
      RxCopy.counts(h.medicines, h.tests, h.advice),
    ].where((s) => s.isNotEmpty).join(' · '),
    below: StatePill(h.opened ? RxCopy.opened : RxCopy.notOpened, tone: h.opened ? Tone.done : Tone.waiting),
    chevron: false,
  );
}

// -------------------------------------------------------------------------------------------------------------- ROOM

/// ROOM: the in-person workspace. On a phone, three tabs: the brief, the scribe (switches on soon), the pad.
class ProRoom extends StatefulWidget {
  const ProRoom({super.key});

  @override
  State<ProRoom> createState() => _ProRoomState();
}

class _ProRoomState extends State<ProRoom> {
  late final LivePro _p = proOf(context);
  late final String _id = _p.visitId ?? 'v2';
  var _tab = 0;
  Brief? _b;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final b = await _p.desk.pad.brief(_id);
    if (!mounted) return;
    setState(() {
      _b = b ?? _b;
      _failed = b == null;
    });
  }

  Widget _brief(Brief b) => Stacked([
    if (b.reason case final r?) Txt.sub('“$r”') else const Txt.sub(RxCopy.noWords),
    if (b.shared) ...[
      if (b.allergies.isNotEmpty) Txt.row(RxCopy.allergyBand(b.allergies)),
      if (b.conditions.isNotEmpty) Txt.sub(RxCopy.conditions(b.conditions)),
    ] else
      const Txt.sub(RxCopy.noAllergyShared),
    if (b.lastDay == null)
      const Txt.label(RxCopy.firstVisit, muted: true)
    else ...[
      Txt.label('Last with you ${proAgo(b.lastDay!, istDay(clock.now()))}', muted: true),
      if (b.lastMedicines.isNotEmpty) Txt.sub(b.lastMedicines.join(', ')),
      if (b.lastCheckin case final a?) Txt.label(RxCopy.dayAfter(a), muted: true),
    ],
    if (b.taking case final t?) Txt.caption('${RxCopy.takingLine(t)} ${RxCopy.takingNote}'),
  ], gap: 8);

  @override
  Widget build(BuildContext context) {
    final b = _b;
    return DetailScaffold(
      title: b == null ? 'Consult room' : 'With ${_first(b.name)}',
      onBack: () => back(context),
      sections: [
        Wrap(
          spacing: 8,
          children: [
            for (final (i, t) in const ['Brief', 'Scribe', 'Pad'].indexed)
              PzChip(t, key: ValueKey((t, _tab == i)), on: _tab == i, onTap: () => setState(() => _tab = i)),
          ],
        ),
        if (b == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton()
        else
          switch (_tab) {
            0 => PorcelainCard(child: _brief(b)),
            1 => const SoonCard(
              title: 'The scribe switches on soon',
              line:
                  'Only after the patient says yes, it writes down your words as you speak: never a diagnosis, a test '
                  'or a dose of its own. It needs a private speech service.',
            ),
            _ => PorcelainCard(
              child: Stacked([
                Txt.sub(
                  b.plan == null ? 'Nothing written yet.' : (b.plan == 'signed' ? 'Signed and sent.' : 'In progress.'),
                ),
                CapsuleButton(
                  label: b.plan == 'signed' ? RxCopy.seeSigned : (b.plan == null ? RxCopy.write : RxCopy.keepWriting),
                  onPressed: () => proOpen(context, 'P12'),
                ),
              ], gap: 10),
            ),
          },
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P12

/// P12: the prescription for the patient in her room. The allergy band; each medicine in the patient's words; Add a
/// medicine, Dictate (soon), Repeat last, Use a template; tests, advice and review; Check it once.
class ProPad extends StatefulWidget {
  const ProPad({super.key});

  @override
  State<ProPad> createState() => _ProPadState();
}

class _ProPadState extends State<ProPad> {
  late final LivePro _p = proOf(context);
  late final String _visit = _p.visitId ?? 'v2';
  String? _busy;
  String? _wrong;
  var _failed = false;

  Prescription? get _rx => _p.rx?.visitId == _visit ? _p.rx : null;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    setState(() => _failed = false);
    try {
      final r = await _openRx(_p, _visit);
      if (!mounted) return;
      setState(() => _wrong = r.rx == null ? _padWrong(r) : null);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _run(String key, Future<PadResult> Function(PadService s) f) async {
    if (_busy != null) return;
    setState(() {
      _busy = key;
      _wrong = null;
    });
    PadResult r;
    try {
      r = await f(_p.desk.pad);
    } catch (_) {
      r = (rx: null, word: 'failed', what: null);
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.rx != null) {
        _p.rx = r.rx;
      } else {
        _wrong = _padWrong(r);
      }
    });
  }

  Future<void> _edit(RxItem? item) async {
    final rx = _rx;
    if (rx == null || rx.signed) return;
    _p.line = item;
    final saved = await proOpen(context, 'P17');
    if (!mounted || saved is! RxItem) return;
    final now = _rx;
    final clash = allergyClash(saved.name, rx.patient.allergies);
    if (now == null || clash == null || now.allergyKept.contains(saved.name.trim())) {
      setState(() {});
      return;
    }
    _p.line = now.items.lastWhere((i) => i.name == saved.name.trim(), orElse: () => saved);
    final keep = await proOpen(context, 'P19');
    if (!mounted) return;
    final line = _p.line;
    if (keep == true) {
      await _run('allergy', (s) => s.keepAllergy(now.id, saved.name.trim()));
    } else if (line?.id case final id?) {
      await _run('allergy', (s) => s.removeItem(id));
    }
  }

  Future<void> _template() async {
    final rx = _rx;
    if (rx == null) return;
    final used = await proOpen(context, 'P24');
    if (mounted && used != null) setState(() {});
  }

  Future<void> _check() async {
    final rx = _rx;
    if (rx == null) return;
    if (!rx.allChecked) {
      HapticFeedback.lightImpact();
      setState(() => _wrong = RxCopy.checkCopied);
      return;
    }
    if (!rx.hasSomething) {
      HapticFeedback.lightImpact();
      setState(() => _wrong = RxCopy.writeSomething);
      return;
    }
    await proOpen(context, 'P21');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final rx = _rx;
    if (rx == null) {
      return DetailScaffold(
        title: 'The pad',
        onBack: () => back(context),
        sections: [
          if (_failed)
            ProCantReach(onRetry: _open)
          else if (_wrong case final w?)
            proWrong(context, w)
          else
            const ProSkeleton(label: 'Opening the prescription…'),
        ],
      );
    }
    final pt = rx.patient;
    final open = !rx.signed;
    final review = rx.reviewDays;
    return DetailScaffold(
      title: pt.age == null ? pt.name : '${pt.name}, ${pt.age}',
      onBack: () => back(context),
      band: _AllergyBand(rx),
      sections: [
        if (pt.reason case final r?) Txt.sub('“$r”'),
        if (rx.signed)
          Txt.label('Signed at ${proTime(rx.signedAt!)}. It can’t change now.', color: c.mintDeep, bold: true),
        if (_wrong case final w?) proWrong(context, w),
        Section(
          'Medicines',
          child: Stacked([
            if (rx.items.isEmpty) const Txt.sub('No medicines yet.'),
            for (final i in rx.items)
              _LineCard(
                i,
                kept: rx.allergyKept.contains(i.name),
                busy: _busy == i.id,
                onTap: open ? () => _edit(i) : null,
                onCheck: open && i.id != null ? () => _run(i.id!, (s) => s.checkItem(i.id!)) : null,
                onRemove: open && i.id != null ? () => _run(i.id!, (s) => s.removeItem(i.id!)) : null,
              ),
            if (open)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CapsuleButton(label: RxCopy.addMedicine, icon: RisoGlyph.capsule, onPressed: () => _edit(null)),
                  CapsuleButton(
                    label: 'Dictate',
                    tone: CapsuleTone.white,
                    icon: RisoGlyph.mic,
                    onPressed: () => proOpen(context, 'P16a'),
                  ),
                  CapsuleButton(
                    label: RxCopy.repeatLast,
                    tone: CapsuleTone.white,
                    busy: _busy == 'repeat',
                    onPressed: () => _run('repeat', (s) => s.repeatLast(rx.id)),
                  ),
                  CapsuleButton(label: RxCopy.useTemplate, tone: CapsuleTone.white, onPressed: _template),
                ],
              ),
          ], gap: 10),
        ),
        Section(
          'Tests, advice and review',
          trailing: open
              ? TextLink(
                  label: 'Change',
                  onPressed: () async {
                    await proOpen(context, 'P20');
                    if (mounted) setState(() {});
                  },
                )
              : null,
          child: PorcelainCard(
            onTap: open
                ? () async {
                    await proOpen(context, 'P20');
                    if (mounted) setState(() {});
                  }
                : null,
            child: Stacked([
              ReadField('Tests', rx.tests.isEmpty ? 'None' : rx.tests.join(', ')),
              ReadField('Advice', rx.advice.isEmpty ? 'None' : rx.advice.join('; ')),
              ReadField('See them again', RxCopy.review(review)),
              if (rx.comeBackIf.isNotEmpty) ReadField('Come back sooner if', rx.comeBackIf.join('; ')),
              if (rx.note case final n?) ReadField('Your note', n),
            ], gap: 10),
          ),
        ),
      ],
      action: open ? dock(RxCopy.checkOnce, _check) : dock(RxCopy.backToday, () => proGo(context, 'P5')),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P17

/// P17 and P18: a medicine, written by her: the name as she writes it (her own earlier names offered), how much, when
/// (on a schedule, or only when needed with her limit and gap), food, for how long, "for …", and what to do if a dose
/// is missed; and live, exactly how the patient will read it. Nothing is ever filled in for her.
class ProMedicine extends StatefulWidget {
  const ProMedicine({super.key});

  @override
  State<ProMedicine> createState() => _ProMedicineState();
}

class _ProMedicineState extends State<ProMedicine> {
  late final LivePro _p = proOf(context);
  late final RxItem? _was = _p.line;
  late RxItem _item = _was ?? const RxItem(name: '', morning: false);
  late final _name = TextEditingController(text: _was?.name ?? '');
  late final _when = TextEditingController(text: _was?.whenNeeded ?? '');
  late final _purpose = TextEditingController(text: _was?.purpose ?? '');
  late final _missed = TextEditingController(text: _was?.missedNote ?? '');
  List<String> _often = const [];
  var _busy = false;
  String? _wrong;
  String? _field;

  @override
  void initState() {
    super.initState();
    unawaited(
      _p.desk.pad
          .words()
          .then((w) {
            if (mounted) setState(() => _often = w.medicines);
          })
          .catchError((_) {}),
    );
  }

  @override
  void dispose() {
    for (final c in [_name, _when, _purpose, _missed]) {
      c.dispose();
    }
    super.dispose();
  }

  RxItem get _current => RxItem(
    id: _was?.id,
    name: _name.text.trim(),
    amount: _item.amount,
    unit: _item.unit,
    schedule: _item.schedule,
    morning: _item.morning,
    afternoon: _item.afternoon,
    night: _item.night,
    whenNeeded: _when.text.trim().isEmpty ? null : _when.text.trim(),
    maxPerDay: _item.maxPerDay,
    gapHours: _item.gapHours,
    food: _item.food,
    days: _item.days,
    purpose: _purpose.text.trim().isEmpty ? null : _purpose.text.trim(),
    missedNote: _missed.text.trim().isEmpty ? null : _missed.text.trim(),
  );

  String? _problem(RxItem i) {
    if (i.name.length < 2 || i.name.length > 80) return 'name';
    if (i.amount < .25 || i.amount > 50) return 'amount';
    if (!i.needed && !i.morning && !i.afternoon && !i.night) return 'times';
    if (i.needed && ((i.whenNeeded?.length ?? 0) < 2 || i.whenNeeded!.length > 80)) return 'when_needed';
    if ((i.purpose?.length ?? 0) > 60) return 'purpose';
    return null;
  }

  Future<void> _save() async {
    final rx = _p.rx;
    if (_busy || rx == null) return;
    final item = _current;
    if (_problem(item) case final f?) {
      HapticFeedback.lightImpact();
      setState(() {
        _field = f;
        _wrong = RxCopy.field(f);
      });
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
      _field = null;
    });
    PadResult r;
    try {
      r = await _p.desk.pad.saveItem(rx.id, item);
    } catch (_) {
      r = (rx: null, word: 'failed', what: null);
    }
    if (!mounted) return;
    if (r.rx == null) {
      setState(() {
        _busy = false;
        _field = r.what;
        _wrong = _padWrong(r);
      });
      return;
    }
    _p.rx = r.rx;
    HapticFeedback.lightImpact();
    proPop(context, item);
  }

  Widget _amount() {
    final c = Porcelain.of(context).colors;
    void set(num v) => setState(() => _item = _item.copyWith(amount: v.clamp(.25, 50)));
    final a = _item.amount;
    return Semantics(
      label: RxCopy.howMuch,
      value: amountWord(a),
      increasedValue: amountWord((a + .25).clamp(.25, 50)),
      decreasedValue: amountWord((a - .25).clamp(.25, 50)),
      onIncrease: () => set(a + .25),
      onDecrease: () => set(a - .25),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => set(a - .25),
              child: Txt.title('−', color: c.proDeep),
            ),
            const SizedBox(width: 16),
            Txt.title(amountWord(a), tabular: true),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () => set(a + .25),
              child: Txt.title('+', color: c.proDeep),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chips<T>(List<(String, T)> options, T value, ValueChanged<T> on) {
    final c = Porcelain.of(context).colors;
    final pal = RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, v) in options)
          PzChip(label, key: ValueKey((label, v == value)), on: v == value, palette: pal, onTap: () => on(v)),
      ],
    );
  }

  Widget _wrongAt(String f) => _field == f && _wrong != null ? proWrong(context, _wrong!) : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final rx = _p.rx;
    final who = _first(rx?.patient.name ?? 'Kamla');
    final current = _current;
    final needed = _item.needed;
    return FlowStepScaffold(
      question: _was == null ? 'Add a medicine' : 'Change this medicine',
      line: RxCopy.nameHint,
      onBack: () => back(context),
      body: Stacked([
        const Txt.label(RxCopy.name, muted: true),
        PzInput(hint: 'Paracetamol 500 mg', controller: _name, onChanged: (_) => setState(() {})),
        _wrongAt('name'),
        if (_often.isNotEmpty && _name.text.trim().length < 3) ...[
          const Txt.label(RxCopy.youOften, muted: true),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final m in _often.take(6)) PzChip(m, onTap: () => setState(() => _name.text = m))],
          ),
        ],
        const Txt.label(RxCopy.howMuch, muted: true),
        Row(children: [_amount()]),
        _chips(
          [for (final u in units) (RxCopy.unit(u), u)],
          _item.unit,
          (u) => setState(() => _item = _item.copyWith(unit: u)),
        ),
        _wrongAt('amount'),
        const Txt.label(RxCopy.when, muted: true),
        _chips(
          const [(RxCopy.onSchedule, 'fixed'), (RxCopy.whenNeeded, 'needed')],
          _item.schedule,
          (s) => setState(() => _item = _item.copyWith(schedule: s)),
        ),
        if (!needed) ...[
          for (final (label, on, set) in [
            (RxCopy.morning, _item.morning, (bool v) => _item.copyWith(morning: v)),
            (RxCopy.afternoon, _item.afternoon, (bool v) => _item.copyWith(afternoon: v)),
            (RxCopy.night, _item.night, (bool v) => _item.copyWith(night: v)),
          ])
            ToggleRow(label, key: ValueKey((label, on)), on: on, onChanged: (v) => setState(() => _item = set(v))),
          _wrongAt('times'),
        ] else ...[
          const Txt.label(RxCopy.onlyIf, muted: true),
          PzInput(hint: RxCopy.onlyIfHint, controller: _when, onChanged: (_) => setState(() {})),
          _wrongAt('when_needed'),
          const Txt.label(RxCopy.atMost, muted: true),
          _chips(
            [
              ('No limit', null),
              for (final n in const [1, 2, 3, 4]) ('$n', n),
            ],
            _item.maxPerDay,
            (n) => setState(
              () => _item = RxItem(
                id: _item.id,
                name: _item.name,
                amount: _item.amount,
                unit: _item.unit,
                schedule: _item.schedule,
                whenNeeded: _item.whenNeeded,
                maxPerDay: n,
                gapHours: _item.gapHours,
                food: _item.food,
                days: _item.days,
                purpose: _item.purpose,
                missedNote: _item.missedNote,
              ),
            ),
          ),
          const Txt.label(RxCopy.gap, muted: true),
          _chips(
            [
              ('Any', null),
              for (final n in const [4, 6, 8, 12]) ('$n hours', n),
            ],
            _item.gapHours,
            (n) => setState(
              () => _item = RxItem(
                id: _item.id,
                name: _item.name,
                amount: _item.amount,
                unit: _item.unit,
                schedule: _item.schedule,
                whenNeeded: _item.whenNeeded,
                maxPerDay: _item.maxPerDay,
                gapHours: n,
                food: _item.food,
                days: _item.days,
                purpose: _item.purpose,
                missedNote: _item.missedNote,
              ),
            ),
          ),
        ],
        const Txt.label(RxCopy.food, muted: true),
        _chips(
          const [(RxCopy.after, 'after'), (RxCopy.before, 'before'), (RxCopy.any, 'any')],
          _item.food,
          (f) => setState(() => _item = _item.copyWith(food: f)),
        ),
        const Txt.label(RxCopy.forDays, muted: true),
        _chips(
          [
            for (final d in const [3, 5, 7, 14, 30]) (RxCopy.days(d), d),
            (RxCopy.untilStop, null),
          ],
          _item.days,
          (d) => setState(() => _item = d == null ? _item.copyWith(clearDays: true) : _item.copyWith(days: d)),
        ),
        const Txt.label(RxCopy.purpose, muted: true),
        PzInput(hint: RxCopy.purposeHint, controller: _purpose, onChanged: (_) => setState(() {})),
        _wrongAt('purpose'),
        const Txt.label(RxCopy.missedLabel, muted: true),
        PzInput(hint: RxCopy.missedHint, controller: _missed, lines: 2, onChanged: (_) => setState(() {})),
        PorcelainCard(
          color: c.pro,
          child: Stacked([
            Txt.label(RxCopy.howTheyRead(who), color: c.proDeep, bold: true),
            Semantics(
              liveRegion: true,
              child: Txt.row(
                current.name.isEmpty ? 'Write the medicine’s name first.' : '${current.name}: ${current.howToRead}',
                color: c.proInk,
              ),
            ),
          ], gap: 6),
        ),
        if (_field == null && _wrong != null) proWrong(context, _wrong!),
      ], gap: 12),
      action: dock(RxCopy.done, _busy ? null : _save, busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P19

/// P19: their stated allergy word is in the medicine she added. She decides: Choose another, or keep it (noted on the
/// prescription). The app can't know drug families, so it says what it matched and nothing more.
class ProAllergy extends StatelessWidget {
  const ProAllergy({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final p = proOf(context);
    final rx = p.rx;
    final medicine = p.line?.name ?? 'Amoxicillin 500 mg';
    final name = rx?.patient.name ?? 'Kamla';
    final allergy =
        allergyClash(medicine, rx?.patient.allergies ?? const ['Penicillin']) ??
        (rx?.patient.allergies.firstOrNull ?? 'penicillin');
    return FullMoment(
      ground: c.warning,
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.allergy, size: 44, color: c.warningDeep),
      ),
      title: 'Check their allergy',
      line: '${RxCopy.allergyWhy(name, allergy, medicine)} We only match the word itself; we can’t know drug families.',
      actions: [
        CapsuleButton(label: RxCopy.chooseAnother, expand: true, onPressed: () => proPop(context, false)),
        CapsuleButton(
          label: RxCopy.keepIt,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => proPop(context, true),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P20

/// P20: tests, advice, when to see them again, the signs to come back sooner, her note. Her own often-written words
/// are offered first; anything else typed as she'd write it.
class ProRest extends StatefulWidget {
  const ProRest({super.key});

  @override
  State<ProRest> createState() => _ProRestState();
}

class _ProRestState extends State<ProRest> {
  late final LivePro _p = proOf(context);
  late final Prescription? _rx = _p.rx;
  late final _tests = [...?_rx?.tests];
  late final _advice = [...?_rx?.advice];
  late final _signs = [...?_rx?.comeBackIf];
  late int? _review = _rx?.reviewDays;
  late final _note = TextEditingController(text: _rx?.note ?? '');
  final _typed = {
    for (final k in const ['tests', 'advice', 'signs']) k: TextEditingController(),
  };
  DoctorWords _words = const DoctorWords();
  var _busy = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    unawaited(
      _p.desk.pad
          .words()
          .then((w) {
            if (mounted) setState(() => _words = w);
          })
          .catchError((_) {}),
    );
  }

  @override
  void dispose() {
    _note.dispose();
    for (final c in _typed.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rx = _rx;
    if (_busy || rx == null) return;
    if (_note.text.trim().length > 600) {
      setState(() => _wrong = 'Keep your note to 600 letters.');
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
    });
    PadResult r;
    try {
      r = await _p.desk.pad.saveRest(
        rx.id,
        advice: _advice,
        tests: _tests,
        reviewDays: _review,
        comeBackIf: _signs,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
    } catch (_) {
      r = (rx: null, word: 'failed', what: null);
    }
    if (!mounted) return;
    if (r.rx == null) {
      setState(() {
        _busy = false;
        _wrong = _padWrong(r);
      });
      return;
    }
    _p.rx = r.rx;
    proDone(context);
  }

  Widget _list(String key, String title, List<String> chosen, List<String> often, String addLabel) {
    final c = Porcelain.of(context).colors;
    final pal = RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep);
    final ctrl = _typed[key]!;
    void add() {
      final t = ctrl.text.trim();
      if (t.length < 2 || chosen.contains(t)) return;
      setState(() {
        chosen.add(t.length > 120 ? t.substring(0, 120) : t);
        ctrl.clear();
      });
    }

    return Section(
      title,
      child: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final w in {...chosen, ...often.take(6)})
              PzChip(
                w,
                key: ValueKey((w, chosen.contains(w))),
                on: chosen.contains(w),
                palette: pal,
                onTap: () => setState(() => chosen.contains(w) ? chosen.remove(w) : chosen.add(w)),
              ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: PzInput(hint: addLabel, controller: ctrl),
            ),
            const SizedBox(width: 8),
            CapsuleButton(label: RxCopy.add, tone: CapsuleTone.white, onPressed: add),
          ],
        ),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Advice, tests and review',
      onBack: () => back(context),
      sections: [
        if (_wrong case final w?) proWrong(context, w),
        _list('tests', 'Tests', _tests, _words.tests, RxCopy.addTest),
        const Txt.caption('Booking a lab from the plan switches on soon. They show it at any lab.'),
        _list('advice', 'Advice', _advice, _words.advice, RxCopy.addAdvice),
        Section(
          'See them again',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in RxCopy.reviews)
                PzChip(
                  RxCopy.review(d),
                  key: ValueKey((d, _review == d)),
                  on: _review == d,
                  palette: RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep),
                  onTap: () => setState(() => _review = d),
                ),
            ],
          ),
        ),
        _list('signs', 'Come back sooner if', _signs, _words.comeBackIf, RxCopy.addSign),
        Section(
          'Your note',
          child: PzInput(hint: RxCopy.noteHint, controller: _note, lines: 3),
        ),
      ],
      action: dock('Save', _busy ? null : _save, busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P21

/// The prescription as paper: her letterhead's words, the patient, each medicine as the patient will read it, tests,
/// advice, see again, the signs, her note, the registration. Shared by P21 and P22.
class RxPaperCard extends StatelessWidget {
  const RxPaperCard(this.rx, {super.key, this.seal});
  final Prescription rx;
  final Widget? seal;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = rx.doctor;
    final pt = rx.patient;
    return PorcelainCard(
      hero: true,
      child: Stacked([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stacked([
                Txt.title(d.fullName.isEmpty ? 'Your name' : 'Dr ${d.fullName}'),
                if (d.speciality case final s?) Txt.label(s, color: c.proDeep),
                if (rx.place.name.isNotEmpty) Txt.label('${rx.place.name} · ${rx.place.where}', muted: true),
              ], gap: 2),
            ),
            ?seal,
          ],
        ),
        Container(height: 1, color: c.hairline),
        Txt.row(pt.age == null ? pt.name : '${pt.name}, ${pt.age}'),
        if (pt.day case final day?) Txt.label(proDate(day), muted: true),
        if (pt.allergies.isNotEmpty) Txt.label(RxCopy.allergyBand(pt.allergies), color: c.warningDeep),
        // the paper's column stretches its children; the mark keeps its own size at the start of the line
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: RxMark(color: c.proDeep, size: 28),
        ),
        for (final i in rx.items)
          Stacked([
            Txt.row(i.name),
            Txt.sub(i.howToRead),
            if (rx.allergyKept.contains(i.name)) Txt.label(RxCopy.allergyNoted, color: c.warningDeep),
          ], gap: 2),
        if (rx.tests.isNotEmpty) ReadField('Tests', rx.tests.join(', ')),
        if (rx.advice.isNotEmpty) ReadField('Advice', rx.advice.join('; ')),
        ReadField('See them again', RxCopy.review(rx.reviewDays)),
        if (rx.comeBackIf.isNotEmpty) ReadField('Come back straight away if', '${rx.comeBackIf.join('; ')}. Call 108.'),
        if (rx.note case final n?) ReadField('Note', n),
        Txt.caption([d.council, d.registrationNumber].whereType<String>().join(' · ')),
      ], gap: 10),
    );
  }
}

/// P21: check it once, as the patient will get it. Edit, Save as a template, Sign and send.
class ProCheck extends StatefulWidget {
  const ProCheck({super.key});

  @override
  State<ProCheck> createState() => _ProCheckState();
}

class _ProCheckState extends State<ProCheck> {
  late final LivePro _p = proOf(context);
  var _busy = false;
  String? _wrong;
  String? _saved;

  Future<void> _ensure() async {
    if (_p.rx != null || _p.visitId == null && !proSampled(context)) return;
    try {
      await _openRx(_p, _p.visitId ?? 'v2');
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensure());
  }

  Future<void> _sign() async {
    final rx = _p.rx;
    if (_busy || rx == null) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    PadResult r;
    try {
      r = await _p.desk.pad.sign(rx.id);
    } catch (_) {
      r = (rx: null, word: 'failed', what: null);
    }
    if (!mounted) return;
    if (r.rx == null) {
      setState(() {
        _busy = false;
        _wrong = _padWrong(r);
      });
      return;
    }
    _p.rx = r.rx;
    HapticFeedback.mediumImpact();
    _p.changed();
    unawaited(proOpen(context, 'P22'));
    setState(() => _busy = false);
  }

  Future<void> _template() async {
    final rx = _p.rx;
    if (rx == null) return;
    final name = await proAskText(
      context,
      title: RxCopy.saveTemplate,
      hint: RxCopy.templateName,
      button: 'Save',
      line: 'Yours only. Using it copies these lines, and you check each one again.',
    );
    if (name == null || name.length < 2 || !mounted) return;
    final word = await _p.desk.pad.saveTemplate(rx.id, name);
    if (mounted) setState(() => word == null ? _saved = RxCopy.templateSaved : _wrong = RxCopy.refused(word));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final rx = _p.rx;
    return DetailScaffold(
      title: 'Check it once',
      onBack: () => back(context),
      sections: [
        if (rx == null) const ProSkeleton(label: 'Opening the prescription…') else RxPaperCard(rx),
        if (_saved case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.mintDeep)),
        if (_wrong case final w?) proWrong(context, w),
        const Txt.caption('Your seal goes on it. A legal digital signature (Aadhaar eSign) switches on soon.'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CapsuleButton(label: RxCopy.edit, tone: CapsuleTone.white, onPressed: () => back(context)),
            CapsuleButton(
              label: RxCopy.saveTemplate,
              tone: CapsuleTone.white,
              onPressed: rx == null ? null : _template,
            ),
          ],
        ),
      ],
      action: rx == null || rx.signed ? null : dock(RxCopy.sign, _busy ? null : _sign, busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P22

/// P22: signed. The seal comes down with a thump onto the paper; then on to what was sent.
class ProSigned extends StatefulWidget {
  const ProSigned({super.key});

  @override
  State<ProSigned> createState() => _ProSignedState();
}

class _ProSignedState extends State<ProSigned> with SingleTickerProviderStateMixin {
  late final AnimationController _seal = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  var _started = false;

  @override
  void initState() {
    super.initState();
    // opened on its own in the atlas: the sample's signed paper (Meera's, seen today)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = proOf(context);
      if (p.rx != null || !proSampled(context)) return;
      try {
        await _openRx(p, 'v1');
        if (mounted) setState(() {});
      } catch (_) {}
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (porcelainMotion(context)) {
      unawaited(_seal.forward().then((_) => HapticFeedback.heavyImpact()));
    } else {
      _seal.value = 1;
    }
  }

  @override
  void dispose() {
    _seal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final p = proOf(context);
    final rx = p.rx;
    final seal = ScaleTransition(
      scale: Tween(begin: 1.6, end: 1.0).animate(CurvedAnimation(parent: _seal, curve: Curves.easeOutBack)),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _seal, curve: const Interval(0, .4)),
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.proDeep, width: 2.5),
          ),
          alignment: Alignment.center,
          child: Semantics(
            label: 'Signed',
            child: Txt.label('SIGNED', color: c.proDeep, bold: true),
          ),
        ),
      ),
    );
    return DetailScaffold(
      title: 'Signed',
      onBack: () => proDone(context),
      sections: [
        if (rx == null) const ProSkeleton() else RxPaperCard(rx, seal: seal),
        if (rx?.signedAt case final at?)
          Txt.sub('Signed at ${proTime(at)}. ${_first(rx!.patient.name)} has it on their phone now.'),
      ],
      action: dock('See where it went', () => proOpen(context, 'P23')),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P23

/// P23: the same signed paper, sent: the patient (now), the pharmacy and the record (switch on soon). Then Seen, or
/// back to Today still with them.
class ProSent extends StatefulWidget {
  const ProSent({super.key});

  @override
  State<ProSent> createState() => _ProSentState();
}

class _ProSentState extends State<ProSent> {
  late final LivePro _p = proOf(context);
  var _busy = false;

  Future<void> _seen() async {
    final id = _p.rx?.visitId ?? _p.visitId;
    if (_busy) return;
    if (id == null) {
      proGo(context, 'P5');
      return;
    }
    setState(() => _busy = true);
    await _p.desk.advance(id, VisitStatus.done);
    _p.changed();
    if (mounted) proGo(context, 'P5');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final name = _first(_p.rx?.patient.name ?? 'Kamla');
    return FullMoment(
      hero: ACircle(size: 120, ring: c.pro),
      title: 'Sent',
      line: 'The same signed paper, wherever it goes.',
      actions: [
        PorcelainCard(
          child: Stacked([
            ListRow(
              leading: RisoIcon(RisoGlyph.check, size: 22, color: c.mintDeep),
              title: '$name’s phone',
              subtitle: 'In their day, at their own meal times.',
              chevron: false,
            ),
            ListRow(
              leading: RisoIcon(RisoGlyph.capsule, size: 22, color: c.lilacDeep),
              title: 'Their pharmacy',
              subtitle: 'Switches on soon: needs pharmacy partners.',
              chevron: false,
            ),
            ListRow(
              leading: RisoIcon(RisoGlyph.records, size: 22, color: c.lilacDeep),
              title: 'Their health record',
              subtitle: 'Switches on soon: once ApneDoctors is registered with ABDM.',
              chevron: false,
            ),
          ], gap: 4),
        ),
        CapsuleButton(label: RxCopy.seenBack, expand: true, busy: _busy, onPressed: _busy ? null : _seen),
        TextLink(label: RxCopy.stillWithThem, onPressed: () => proGo(context, 'P5')),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P24

/// P24: her templates. With a prescription open, Use one copies its lines, each unchecked until she checks it.
class ProTemplates extends StatefulWidget {
  const ProTemplates({super.key});

  @override
  State<ProTemplates> createState() => _ProTemplatesState();
}

class _ProTemplatesState extends State<ProTemplates> {
  late final LivePro _p = proOf(context);
  List<RxTemplate>? _list;
  var _failed = false;
  String? _busy;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final t = await _p.desk.pad.templates();
      if (mounted) {
        setState(() {
          _list = t;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _use(RxTemplate t) async {
    final rx = _p.rx;
    if (rx == null || rx.signed || _busy != null) return;
    setState(() => _busy = t.id);
    PadResult r;
    try {
      r = await _p.desk.pad.useTemplate(rx.id, t.id);
    } catch (_) {
      r = (rx: null, word: 'failed', what: null);
    }
    if (!mounted) return;
    if (r.rx == null) {
      setState(() {
        _busy = null;
        _wrong = _padWrong(r);
      });
      return;
    }
    _p.rx = r.rx;
    proPop(context, t.id);
  }

  @override
  Widget build(BuildContext context) {
    final canUse = _p.rx != null && !(_p.rx!.signed);
    return DetailScaffold(
      title: 'Templates',
      onBack: () => back(context),
      sections: [
        const Txt.sub(RxCopy.templatesLede),
        if (_wrong case final w?) proWrong(context, w),
        if (_list == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton()
        else if (_list!.isEmpty)
          const Txt.sub(RxCopy.noTemplates)
        else
          Stacked([
            for (final t in _list!)
              ListRow(
                title: t.name,
                subtitle: [
                  RxCopy.counts(t.medicines, t.tests, 0),
                  RxCopy.used(t.used),
                ].where((s) => s.isNotEmpty).join(' · '),
                trailing: canUse
                    ? CapsuleButton(
                        label: 'Use',
                        tone: CapsuleTone.white,
                        busy: _busy == t.id,
                        onPressed: _busy == null ? () => _use(t) : null,
                      )
                    : null,
                chevron: false,
              ),
          ], gap: 8),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P25

/// P25: everything she signed, newest first, with whether the patient opened it.
class ProHistory extends StatefulWidget {
  const ProHistory({super.key});

  @override
  State<ProHistory> createState() => _ProHistoryState();
}

class _ProHistoryState extends State<ProHistory> {
  late final LivePro _p = proOf(context);
  List<RxHistoryRow>? _list;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final h = await _p.desk.pad.history();
      if (mounted) {
        setState(() {
          _list = h;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final today = istDay(clock.now());
    final byDay = <DateTime, List<RxHistoryRow>>{};
    for (final h in list ?? const <RxHistoryRow>[]) {
      byDay.putIfAbsent(istDay(h.signedAt), () => []).add(h);
    }
    return DetailScaffold(
      title: 'Every prescription',
      onBack: () => back(context),
      sections: [
        if (list == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton()
        else if (list.isEmpty)
          const Txt.sub(RxCopy.noHistory)
        else
          for (final e in byDay.entries)
            Section(
              proAgo(e.key, today) == 'today'
                  ? 'Today'
                  : (proAgo(e.key, today) == 'yesterday' ? 'Yesterday' : proDate(e.key)),
              child: Stacked([for (final h in e.value) _HistoryRow(h)], gap: 8),
            ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------- P13, P14, P16a

/// P13: find one of her own patients, by name. Only people who have seen her, or are booked with her, are ever found.
class ProFind extends StatefulWidget {
  const ProFind({super.key});

  @override
  State<ProFind> createState() => _ProFindState();
}

class _ProFindState extends State<ProFind> {
  late final LivePro _p = proOf(context);
  late final _q = TextEditingController(text: _p.query ?? '');
  List<ProPatient>? _found;
  Timer? _wait;
  var _failed = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  @override
  void dispose() {
    _wait?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.length > 60) {
      setState(() => _wrong = 'Keep it to 60 letters.');
      return;
    }
    _p.query = q;
    final r = await _p.desk.patients(q: q.isEmpty ? null : q);
    if (!mounted || _q.text.trim() != q) return;
    setState(() {
      if (r != null) _found = r;
      _failed = r == null;
      _wrong = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    return DetailScaffold(
      title: 'Find a patient',
      onBack: () => back(context),
      sections: [
        PzInput(
          hint: 'Their name',
          icon: RisoGlyph.search,
          controller: _q,
          autofocus: true,
          onChanged: (_) {
            _wait?.cancel();
            _wait = Timer(const Duration(milliseconds: 300), _search);
          },
        ),
        const Txt.caption('Only your own patients: people who have seen you or are booked with you.'),
        if (_wrong case final w?) proWrong(context, w),
        if (found == null)
          _failed ? ProCantReach(onRetry: _search) : const ProSkeleton(cards: 1)
        else if (found.isEmpty)
          Txt.sub(_q.text.trim().isEmpty ? 'No patients yet.' : 'Nobody by that name among your patients.')
        else
          Stacked([
            for (final x in found)
              ListRow(
                title: x.age == null ? x.name : '${x.name}, ${x.age}',
                subtitle: x.lastDay == null
                    ? 'Booked with you'
                    : 'Last seen ${proAgo(x.lastDay!, istDay(clock.now()))}',
                onTap: () {
                  _p.visitId = x.visitId;
                  unawaited(proOpen(context, 'PPAGE'));
                },
              ),
          ], gap: 8),
        TextLink(label: 'Scan their QR instead', onPressed: () => proOpen(context, 'P14')),
      ],
    );
  }
}

/// P14: scan the patient's QR (their app's one-time code, or ABHA). Switches on soon; their desk code check-in already
/// brings them to her queue.
class ProScan extends StatelessWidget {
  const ProScan({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Scan their QR',
    onBack: () => back(context),
    sections: const [
      SoonCard(
        title: 'Switches on soon',
        line:
            'A patient will show a code from their app that lasts 10 minutes, or their ABHA QR, and it opens them for '
            'this consult with their sharing ask on their phone. Until then they check in with your desk code and '
            'appear in your queue.',
      ),
    ],
  );
}

/// P16a: dictate a line. Switches on soon (a private speech service); what she says will land unchecked, a missing
/// field left empty and marked, never guessed.
class ProDictate extends StatelessWidget {
  const ProDictate({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Dictate',
    onBack: () => back(context),
    sections: [
      const SoonCard(
        title: 'Switches on soon',
        line:
            'Say a line like “Paracetamol 500, one tablet three times a day after food for three days” and it becomes '
            'a line on the pad, unchecked until you check it. A field you didn’t say stays empty. It needs a private '
            'speech service.',
      ),
      CapsuleButton(label: RxCopy.addMedicine, onPressed: () => back(context)),
    ],
  );
}
