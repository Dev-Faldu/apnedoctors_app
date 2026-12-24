// The doctor's cross-match requests (plan "Pro": S20 "cross-match requests"; deep 14 BB1; look 6e), on the live
// `blood_*` functions (`20261224210000_blood_bank`, deployed 2026-12-24). She asks one blood centre for a patient she has
// seen or has in the room today: the group as she knows it (or not known: the centre groups the sample), the component,
// how many units, the day, urgent or not, her own words, and that their written consent to transfusion is taken. Then
// the request as the centre moves it: the sample in, cross-matched, the bags held (or short, in the centre's words),
// issued, or declined in their words. She cancels before it's issued. Nothing here decides which blood suits whom.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, DayVisit, MyDay, VisitStatus, istDay;
import '../../features/partners/bloodbank.dart';
import '../../features/partners/bloodbank_memory.dart';
import '../atlas.dart';
import '../kit.dart';
import '../partners/partners9_bloodbank.dart' show BloodWords;
import 'pro_kit.dart';

const _part = 'Pro · Doctors and partners';

final List<ScreenEntry> proBloodScreens = [
  ScreenEntry('XM1', 'Blood for your patients: cross-match requests', (c) => const LiveProBlood(), part: _part),
  ScreenEntry('XM-new', 'Ask a blood centre to cross-match', (c) => const LiveProBloodAsk(), part: _part),
  ScreenEntry(
    'XM-one',
    'One cross-match request, as it moves',
    (c) => const LiveProBloodOne(sample: 'xr-1'),
    part: _part,
  ),
];

/// Every word of the doctor's side.
abstract final class XmWords {
  static const title = 'Blood for your patients';
  static const line = 'Cross-match requests to blood centres, as each one moves.';
  static const row = 'Blood for a patient';
  static const rowLine = 'Ask a blood centre to cross-match';
  static const ask = 'Ask a blood centre';
  static const none = 'No requests yet';
  static const noneLine = 'Ask a blood centre to cross-match for someone you’ve seen or have in the room today.';
  static const open = 'Open';
  static const closed = 'Closed';
  static String sub(XmRequest q, DateTime now) =>
      [BloodWords.state(q.status), q.bank, BloodWords.line(q, now)].nonNulls.join(' · ');

  // asking
  static const askTitle = 'Ask for blood';
  static const who = 'For whom';
  static const whoLine = 'Someone you’ve seen or have in the room today.';
  static const nobody = 'Nobody seen or in the room today yet.';
  static const centre = 'Which blood centre';
  static const noCentres = 'No blood centre is on ApneDoctors yet.';
  static String centreLine(BloodCentre b, BloodGroup? g, BloodComponent c) =>
      [?b.city, if (g != null) '${g.label} ${c.label.toLowerCase()}: ${b.of(g, c)} on the shelf now'].join(' · ');
  static const group = 'Their group, as you know it';
  static const groupNot = 'Not known';
  static const groupLine = 'Not known: the centre groups the sample. Either way, they cross-match.';
  static const component = 'What’s needed';
  static const units = 'Units';
  static const day = 'Needed on';
  static const urgent = 'Urgent';
  static const urgentLine = 'For an emergency, call 108 as well.';
  static const words = 'Your words for the centre';
  static const wordsHint = 'Hb 6.8 this morning; day care tomorrow, bed 4.';
  static const consent = 'Their written consent to transfusion is taken';
  static const consentLine = 'Taken by you on paper. The centre doesn’t start without it.';
  static const send = 'Send to the centre';
  static const pickWho = 'Pick who it’s for.';
  static const pickCentre = 'Pick a blood centre.';
  static const pickConsent = 'Take their written consent first, then tick it.';
  static const what = 'The name and age come from your visit. Nothing else about them goes.';
  static String sent(XmRequest q) => 'Sent to ${q.bank ?? 'the centre'}';
  static const sentLine = 'They see it now. Each step shows here as they record it.';
  static const follow = 'See it as it moves';

  // one
  static const cancel = 'Cancel this request';
  static const cancelAsk = 'Cancel this request?';
  static const cancelLine = 'Any bags held go back on the centre’s shelf.';
  static const cancelYes = 'Cancel it';
  static const notNow = 'Not now';
  static const theirWords = 'The centre’s words';
  static const yourWords = 'Your words';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => pickConsent,
    'not_found' => 'That visit or centre isn’t yours to ask for.',
    'org_paused' => 'That centre has paused new requests. Pick another.',
    'field_invalid:units' => 'Pick between 1 and 4 units.',
    'field_invalid:day' => 'Pick a day from today to two weeks ahead.',
    'field_invalid:note' => 'Keep your words under 300 letters.',
    'too_late' => 'This has already moved on.',
    'not_a_verified_doctor' => 'Only verified doctors ask for blood.',
    'off' => 'Blood requests switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

LivePro? _pro(BuildContext context) => LiveWorld.maybeOf(context)?.pro;

/// The service: the live one in the real app, a sample centre otherwise (kept for the screen's life).
BloodBankService _blood(BuildContext context, BloodBankService? sample) => _pro(context)?.doctorBlood ?? sample!;

// ---------------------------------------------------------------------------------------------------------------- XM1

/// XM1: her requests, open first, each as the centre moved it; Ask a blood centre.
class LiveProBlood extends StatefulWidget {
  const LiveProBlood({super.key});

  @override
  State<LiveProBlood> createState() => _LiveProBloodState();
}

class _LiveProBloodState extends State<LiveProBlood> {
  final _sample = MemoryBloodBankService.sample();
  List<XmRequest>? _list;
  String? _word;
  bool _read = false;
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_read) return;
    _read = true;
    _list = _pro(context)?.xmKept;
    unawaited(_load());
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _blood(context, _sample).mine();
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        _list = got;
        _pro(context)?.xmKept = got;
        _word = null;
      } else {
        _word = r.word;
      }
    });
  }

  void _open(XmRequest q) {
    _pro(context)?.xmOpen = q.id;
    to(context, 'XM-one');
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final list = _list;
    final open = [...?list?.where((q) => q.status.open)];
    final closed = [...?list?.where((q) => !q.status.open)];
    return DetailScaffold(
      title: XmWords.title,
      onBack: () => back(context),
      action: dock(XmWords.ask, () => to(context, 'XM-new'), icon: RisoGlyph.plus),
      hero: const Txt.sub(XmWords.line, muted: true),
      sections: [
        if (list == null && _word == null)
          const Skeleton(child: SkeletonBlock(height: 160))
        else if (list == null)
          Stacked([
            Txt.sub(
              _word == 'not_a_verified_doctor' || _word == 'off' ? XmWords.refusal(_word) : XmWords.refusal(null),
            ),
            if (_word != 'not_a_verified_doctor' && _word != 'off')
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(label: BloodWords.tryAgain, tone: CapsuleTone.white, onPressed: _load),
              ),
          ])
        else ...[
          if (_word != null) const Txt.sub(BloodWords.cantRead, muted: true),
          if (list.isEmpty) const Stacked([Txt.title(XmWords.none), Txt.sub(XmWords.noneLine, muted: true)], gap: 4),
          if (open.isNotEmpty)
            Section(
              XmWords.open,
              child: ListCard(
                children: [
                  for (final q in open)
                    ListRow(
                      title: BloodWords.title(q),
                      subtitle: XmWords.sub(q, now),
                      leading: ProIconCircle(q.urgent ? RisoGlyph.bell : RisoGlyph.drop),
                      onTap: () => _open(q),
                    ),
                ],
              ),
            ),
          if (closed.isNotEmpty)
            Section(
              XmWords.closed,
              child: ListCard(
                children: [
                  for (final q in closed)
                    ListRow(
                      title: BloodWords.title(q),
                      subtitle: XmWords.sub(q, now),
                      leading: const ProIconCircle(RisoGlyph.records),
                      onTap: () => _open(q),
                    ),
                ],
              ),
            ),
        ],
        const Txt.caption(BloodWords.neverDecide),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- XM-new

/// XM-new: ask one blood centre to cross-match for someone seen or in the room today.
class LiveProBloodAsk extends StatefulWidget {
  const LiveProBloodAsk({super.key});

  @override
  State<LiveProBloodAsk> createState() => _LiveProBloodAskState();
}

class _LiveProBloodAskState extends State<LiveProBloodAsk> {
  final _sample = MemoryBloodBankService.sample();
  final _words = TextEditingController();
  List<BloodCentre>? _centres;
  String? _visit;
  String? _centre;
  BloodGroup? _group;
  BloodComponent _component = BloodComponent.packedRedCells;
  int _units = 1;
  int _day = 0;
  bool _urgent = false;
  bool _consent = false;
  bool _busy = false;
  String? _said;
  bool _read = false;
  XmRequest? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_read) return;
    _read = true;
    _centres = _pro(context)?.centresKept;
    unawaited(_load());
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _blood(context, _sample).centres();
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        _centres = got;
        _pro(context)?.centresKept = got;
        if (got.length == 1) _centre ??= got.first.id;
      } else if (_centres == null) {
        _said = XmWords.refusal(r.word);
      }
    });
  }

  /// Today's tokens seen or in the room (the live day), or the sample's two.
  List<(String, String)> get _people {
    final pro = _pro(context);
    if (pro != null) {
      final MyDay? day = pro.today;
      return [
        for (final DayVisit v in day?.visits ?? const <DayVisit>[])
          if (v.status == VisitStatus.done || v.status == VisitStatus.inRoom)
            (
              v.id,
              switch (v.visitorAge) {
                final a? when a > 0 => '${v.visitorName}, $a',
                _ => v.visitorName,
              },
            ),
      ];
    }
    return const [('v-meera', 'Meera Shah, 29'), ('v-ravi', 'Ravi Kumar, 41')];
  }

  Future<void> _send() async {
    if (_busy || _sent != null) return;
    final why = _visit == null
        ? XmWords.pickWho
        : _centre == null
        ? XmWords.pickCentre
        : !_consent
        ? XmWords.pickConsent
        : null;
    if (why != null) return setState(() => _said = why);
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await _blood(context, _sample).send(
      XmAsk(
        bank: _centre!,
        visit: _visit!,
        group: _group,
        component: _component,
        units: _units,
        neededOn: istDay(clock.now()).add(Duration(days: _day)),
        urgent: _urgent,
        note: _words.text.trim().isEmpty ? null : _words.text,
        consent: _consent,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.value case final q?) {
      final pro = _pro(context);
      pro?.xmOpen = q.id;
      pro?.xmKept = [q, ...?pro.xmKept];
      setState(() => _sent = q);
    } else {
      setState(() => _said = XmWords.refusal(r.word));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final people = _people;
    final centres = _centres;
    if (_sent case final q?) {
      return DetailScaffold(
        title: XmWords.askTitle,
        onBack: () => back(context),
        action: dock(XmWords.follow, () => to(context, 'XM-one')),
        hero: Stacked([
          StatePill(BloodWords.state(q.status), tone: BloodWords.tone(q.status)),
          Txt.title(XmWords.sent(q)),
          Txt.sub('${BloodWords.title(q)} · ${BloodWords.line(q, now)}', muted: true),
        ], gap: 6),
        sections: const [Txt.sub(XmWords.sentLine, muted: true), Txt.caption(BloodWords.neverDecide)],
      );
    }
    return DetailScaffold(
      title: XmWords.askTitle,
      onBack: () => back(context),
      action: dock(XmWords.send, () => unawaited(_send()), busy: _busy),
      sections: [
        Section(
          XmWords.who,
          child: people.isEmpty
              ? const Txt.sub(XmWords.nobody, muted: true)
              : Wrapped([
                  for (final (id, label) in people)
                    PzChip(
                      label,
                      on: _visit == id,
                      kind: PorcelainKind.visit,
                      onTap: () => setState(() => _visit = id),
                    ),
                ]),
        ),
        const Txt.caption(XmWords.what),
        Section(
          XmWords.component,
          child: Wrapped([
            for (final x in BloodComponent.values)
              PzChip(
                x.label,
                on: _component == x,
                kind: PorcelainKind.visit,
                onTap: () => setState(() => _component = x),
              ),
          ]),
        ),
        Section(
          XmWords.group,
          child: Stacked([
            Wrapped([
              PzChip(
                XmWords.groupNot,
                on: _group == null,
                kind: PorcelainKind.visit,
                onTap: () => setState(() => _group = null),
              ),
              for (final g in BloodGroup.values)
                PzChip(g.label, on: _group == g, kind: PorcelainKind.visit, onTap: () => setState(() => _group = g)),
            ]),
            const Txt.caption(XmWords.groupLine),
          ], gap: 8),
        ),
        Section(
          XmWords.centre,
          child: centres == null
              ? const Skeleton(child: SkeletonBlock(height: 72))
              : centres.isEmpty
              ? const Txt.sub(XmWords.noCentres, muted: true)
              : ListCard(
                  children: [
                    for (final b in centres)
                      ListRow(
                        title: b.name,
                        subtitle: XmWords.centreLine(b, _group, _component),
                        leading: ProIconCircle(_centre == b.id ? RisoGlyph.check : RisoGlyph.drop),
                        chevron: false,
                        onTap: () => setState(() => _centre = b.id),
                      ),
                  ],
                ),
        ),
        Section(
          XmWords.units,
          child: Wrapped([
            for (final n in const [1, 2, 3, 4])
              PzChip('$n', on: _units == n, kind: PorcelainKind.visit, onTap: () => setState(() => _units = n)),
          ]),
        ),
        Section(
          XmWords.day,
          child: Wrapped([
            for (final d in const [0, 1, 2, 3])
              PzChip(
                BookCopy.day(istDay(now).add(Duration(days: d)), now),
                on: _day == d,
                kind: PorcelainKind.visit,
                onTap: () => setState(() => _day = d),
              ),
          ]),
        ),
        ToggleRow(
          XmWords.urgent,
          on: _urgent,
          kind: PorcelainKind.visit,
          onChanged: (x) => setState(() => _urgent = x),
        ),
        if (_urgent) const Txt.caption(XmWords.urgentLine),
        Section(
          XmWords.words,
          child: PzInput(controller: _words, hint: XmWords.wordsHint, lines: 3),
        ),
        ToggleRow(
          XmWords.consent,
          on: _consent,
          kind: PorcelainKind.visit,
          onChanged: (x) => setState(() => _consent = x),
        ),
        const Txt.caption(XmWords.consentLine),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- XM-one

/// XM-one: one request as the centre moves it; cancel before it's issued.
class LiveProBloodOne extends StatefulWidget {
  const LiveProBloodOne({super.key, this.sample});
  final String? sample;

  @override
  State<LiveProBloodOne> createState() => _LiveProBloodOneState();
}

class _LiveProBloodOneState extends State<LiveProBloodOne> {
  final _sample = MemoryBloodBankService.sample();
  List<XmRequest>? _list;
  String? _word;
  bool _busy = false;
  bool _read = false;
  Timer? _tick;

  String? get _id => _pro(context)?.xmOpen ?? widget.sample;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_read) return;
    _read = true;
    _list = _pro(context)?.xmKept;
    unawaited(_load());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _blood(context, _sample).mine();
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        _list = got;
        _pro(context)?.xmKept = got;
        _word = null;
      } else {
        _word = r.word;
      }
    });
  }

  Future<void> _cancel(XmRequest q) async {
    final yes =
        await showPorcelainSheet<bool>(
          context,
          title: XmWords.cancelAsk,
          builder: (c) => Stacked([
            const Txt.sub(XmWords.cancelLine, muted: true),
            CapsuleButton(label: XmWords.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
            CapsuleButton(
              label: XmWords.notNow,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => Navigator.of(c).pop(false),
            ),
          ]),
        ) ==
        true;
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    final r = await _blood(context, _sample).cancel(q.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _word = r.ok ? null : r.word;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final q = _list?.where((x) => x.id == _id).firstOrNull;
    if (q == null) {
      return DetailScaffold(
        title: XmWords.title,
        onBack: () => back(context),
        sections: [
          if (_list == null && _word == null)
            const Skeleton(child: SkeletonBlock(height: 200))
          else
            Txt.sub(_list == null ? XmWords.refusal(_word) : XmWords.refusal('not_found'), muted: true),
        ],
      );
    }
    final step = BloodWords.step(q.status);
    final cancellable = q.status.open;
    return DetailScaffold(
      title: BloodWords.title(q),
      onBack: () => back(context),
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: q.urgent ? XmWords.urgent : q.component.label, palette: p.palette),
            StatePill(BloodWords.state(q.status), tone: BloodWords.tone(q.status)),
          ],
        ),
        Txt.title(BloodWords.units(q.units, q.component)),
        Txt.sub([?q.bank, BloodWords.needed(q, now), BloodWords.group(q.group)].join(' · '), muted: true),
      ], gap: 6),
      sections: [
        if (_word != null && _list != null) Txt.sub(XmWords.refusal(_word), color: c.warningDeep),
        if (step >= 0) StatusLine(steps: [for (final x in BloodWords.steps) (x, null)], current: step),
        if (q.bankWords case final w?) Section(XmWords.theirWords, child: PorcelainCard(child: Txt.sub(w))),
        if (q.matchedBy case final m?) Txt.sub(BloodWords.matchedBy(m), muted: true),
        if (q.bags.isNotEmpty)
          Section(
            BloodWords.bagsHeld,
            child: ListCard(
              children: [
                for (final b in q.bags)
                  ListRow(
                    title: BloodWords.bagTitle(b),
                    subtitle: BloodWords.bagLine(b, now),
                    leading: const ProIconCircle(RisoGlyph.drop),
                  ),
              ],
            ),
          ),
        if (BloodWords.held(q, now) case final h when h.isNotEmpty) Txt.sub(h, muted: true),
        if (q.note case final n?) Section(XmWords.yourWords, child: PorcelainCard(child: Txt.sub(n))),
        const Txt.caption(BloodWords.neverDecide),
        if (cancellable)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: XmWords.cancel,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_cancel(q)),
            ),
          ),
      ],
    );
  }
}
