import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show BookCopy, bookClockProvider, istDay;
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../pad/rx.dart' show amountWord, unitWord;
import 'meds.dart';
import 'sun_arc.dart';
import '../reminders/reminders.dart' show reminderSyncProvider;

/// Where the medicines home sends people (routes live in the app shell).
class MedsLinks {
  const MedsLinks({
    required this.onBack,
    required this.onMedicine,
    required this.onDay,
    required this.onAdd,
    required this.onReport,
    required this.onLarge,
    required this.onDone,
  });
  final VoidCallback onBack;
  final Future<void> Function(String key, String? personId) onMedicine;
  final Future<void> Function(String? personId, MedDay? day) onDay;
  final Future<void> Function(String? personId) onAdd;
  final Future<void> Function(String? personId) onReport;
  final Future<void> Function(String? personId) onLarge;

  /// The last dose of a course was just marked (MD-16).
  final Future<void> Function(Medicine medicine, (int, int, int) tally) onDone;
}

enum _Sheet { none, later, missed }

/// MD1–MD4, MD10–MD12: your medicines, today. The arc; the moment that matters now with Taken and Later; what's still
/// open from earlier; when-needed medicines with the doctor's limit; the strip running low; and the people you manage.
class MedsScreen extends ConsumerStatefulWidget {
  const MedsScreen({super.key, required this.links, this.personId});
  final MedsLinks links;
  final String? personId;

  @override
  ConsumerState<MedsScreen> createState() => _MedsScreenState();
}

class _MedsScreenState extends ConsumerState<MedsScreen> {
  late String? _person = widget.personId;
  MedsView? _view;
  bool _failed = false;
  bool _busy = false;
  Slot? _focus;
  String? _good;
  String? _bad;
  List<String> _undo = const [];
  _Sheet _sheet = _Sheet.none;
  (DateTime, Moment)? _missed;
  Timer? _tick;

  DateTime get _now => ref.read(bookClockProvider)();

  @override
  void initState() {
    super.initState();
    _load();
    // the moments move with the clock; read the day again every minute while open
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await ref.read(medsServiceProvider).view(personId: _person);
      if (mounted) setState(() => _view = v);
      // RE-05: the phone's reminders follow what changed (a dose marked, Later, your day)
      unawaited(ref.read(reminderSyncProvider).sync());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _switch(String? person) {
    if (person == _person) return;
    setState(() {
      _person = person;
      _view = null;
      _focus = null;
      _good = null;
      _undo = const [];
    });
    _load();
  }

  Future<void> _open(Future<void> Function() go) async {
    await go();
    if (mounted) _load();
  }

  /// Marks every open medicine of a moment; true when all were kept.
  Future<List<Dose>?> _mark(DateTime day, Moment m, DoseStatus status, {DateTime? at}) async {
    setState(() {
      _busy = true;
      _bad = null;
    });
    final kept = <Dose>[];
    for (final (med, dose) in m.meds) {
      if (dose != null && dose.status != DoseStatus.later) continue;
      final r = await ref.read(medsServiceProvider).log(med.key, day, m.slot, status, at: at);
      if (r.dose == null) {
        if (!mounted) return null;
        setState(() {
          _busy = false;
          _bad = MedCopy.refused(r.word ?? 'failed');
        });
        return null;
      }
      kept.add(r.dose!);
    }
    unawaited(ref.read(reminderSyncProvider).sync());
    if (!mounted) return null;
    final v = _view!;
    final next = [
      for (final d in v.doses)
        if (!kept.any((k) => k.key == d.key && k.day == d.day && k.slot == d.slot)) d,
      ...kept,
    ];
    setState(() {
      _busy = false;
      _view = v.withDoses(next);
    });
    return kept;
  }

  Future<void> _taken(DateTime day, Moment m, {DateTime? at}) async {
    final kept = await _mark(day, m, DoseStatus.taken, at: at);
    if (kept == null || !mounted) return;
    HapticFeedback.mediumImpact();
    final v = _view!;
    final now = _now;
    final rest = momentsOn(v, istDay(now), now).where((x) => x.open && x.slot != m.slot).toList();
    setState(() {
      _sheet = _Sheet.none;
      _focus = null;
      _undo = [for (final k in kept) k.id];
      _good = '${MedCopy.doneLine(m.slot, kept.last.at)} ${MedCopy.nextLine(rest.isEmpty ? null : rest.first)}';
    });
    // MD-16: the last dose of a course
    for (final (med, _) in m.meds) {
      if (courseComplete(v, med)) {
        await widget.links.onDone(med, courseTally(v, med));
        break;
      }
    }
  }

  Future<void> _later(Moment m, int minutes) async {
    final until = _now.add(Duration(minutes: minutes));
    final kept = await _mark(istDay(_now), m, DoseStatus.later, at: until);
    if (kept == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _sheet = _Sheet.none;
      _undo = const [];
      _good = MedCopy.laterLine(until);
    });
  }

  Future<void> _skip(DateTime day, Moment m) async {
    final kept = await _mark(day, m, DoseStatus.skipped);
    if (kept == null || !mounted) return;
    setState(() {
      _sheet = _Sheet.none;
      _undo = [for (final k in kept) k.id];
      _good = MedCopy.skipLine;
    });
  }

  Future<void> _undoLast() async {
    final ids = _undo;
    setState(() => _busy = true);
    for (final id in ids) {
      await ref.read(medsServiceProvider).undo(id);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _undo = const [];
      _good = null;
    });
    _load();
  }

  Future<void> _tookNeeded(Medicine m) async {
    setState(() => _busy = true);
    final r = await ref.read(medsServiceProvider).log(m.key, istDay(_now), Slot.needed, DoseStatus.taken);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.dose == null) {
        _bad = MedCopy.refused(r.word ?? 'failed');
      } else {
        HapticFeedback.mediumImpact();
        _view = _view!.withDoses([..._view!.doses, r.dose!]);
        _undo = [r.dose!.id];
        _good = '${m.item.name.split(' ').first}, taken at ${BookCopy.time(r.dose!.at)}.';
      }
    });
  }

  Future<void> _seen(Arrived a) async {
    await ref.read(medsServiceProvider).seen(a.prescriptionId);
    if (mounted) {
      setState(() {
        _view = MedsView(
          today: _view!.today,
          person: _view!.person,
          people: _view!.people,
          day: _view!.day,
          medicines: _view!.medicines,
          doses: _view!.doses,
          arrived: [
            for (final x in _view!.arrived)
              if (x.prescriptionId != a.prescriptionId) x,
          ],
          notes: _view!.notes,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final now = _now;
    final today = istDay(now);
    final first = v?.person?.first;
    final moments = v == null ? const <Moment>[] : momentsOn(v, today, now);
    final focus = _focus == null ? focusOf(moments) : moments.where((m) => m.slot == _focus).firstOrNull;
    final earlier = v == null ? const <(DateTime, Moment)>[] : earlierOpen(v, now);
    final needed = [
      for (final m in v?.medicines ?? const <Medicine>[])
        if (m.needed && m.runsOn(today)) m,
    ];
    final running = [
      for (final m in v?.medicines ?? const <Medicine>[])
        if (m.runsOn(today)) m,
    ];
    final low = [
      for (final m in running)
        if (const [StockState.low, StockState.exact].contains(stockState(m, today))) m,
    ];
    return CarePage(
      label: MedCopy.label,
      onBack: widget.links.onBack,
      overlay: switch (_sheet) {
        _Sheet.later when focus != null => CareSheet(
          title: MedCopy.laterTitle,
          onClose: () => setState(() => _sheet = _Sheet.none),
          children: [
            const SizedBox(height: 10),
            Text(MedCopy.laterNote, style: KpType.why),
            const SizedBox(height: 16),
            PrimaryButton(label: MedCopy.laterIn(30), onPressed: _busy ? null : () => _later(focus, 30)),
            const SizedBox(height: 10),
            PrimaryButton(
              label: MedCopy.laterIn(60),
              tone: ButtonTone.outline,
              onPressed: _busy ? null : () => _later(focus, 60),
            ),
          ],
        ),
        _Sheet.missed when _missed != null => _MissedSheet(
          day: _missed!.$1,
          moment: _missed!.$2,
          now: now,
          dayOf: v!.dayOrDefault,
          busy: _busy,
          onClose: () => setState(() => _sheet = _Sheet.none),
          onTook: (at) => _taken(_missed!.$1, _missed!.$2, at: at),
          onSkip: () => _skip(_missed!.$1, _missed!.$2),
        ),
        _ => null,
      },
      body: (context, time) => CareScroll(
        top: [
          if (v != null && v.people.isNotEmpty) ...[
            _People(view: v, person: _person, onPick: _switch),
            const SizedBox(height: 14),
          ],
          if (_failed)
            CareRetry(text: MedCopy.couldNotLoad, onRetry: _load)
          else if (v == null)
            const CareSkeleton(cards: 3)
          else if (v.medicines.isEmpty) ...[
            CareHeadline(MedCopy.emptyTitle, time: time, mood: GsMood.happy),
            const SizedBox(height: 10),
            Text(MedCopy.emptyLine, style: KpType.why),
            const SizedBox(height: 16),
            CareQuiet(label: MedCopy.addOne, onTap: () => _open(() => widget.links.onAdd(_person))),
          ] else ...[
            for (final a in v.arrived) ...[
              _ArrivedCard(arrived: a, onLooksRight: () => _seen(a)),
              const SizedBox(height: 14),
            ],
            if (v.day == null) ...[
              CareCard(
                label: '${MedCopy.tellDay}. ${MedCopy.tellDayLine}',
                onTap: () => _open(() => widget.links.onDay(_person, null)),
                child: Row(
                  children: [
                    const AdIcon(AdGlyph.sun, size: 26, color: AdColors.vermilion),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(MedCopy.tellDay, style: KpType.tileTitle),
                          Text(MedCopy.tellDayLine, style: KpType.help),
                        ],
                      ),
                    ),
                    const CareChevron(),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            CareHeadline(
              MedCopy.headline(focus, moments, v.dayOrDefault, first),
              time: time,
              mood: focus?.state == MomentState.missed ? GsMood.worried : GsMood.happy,
            ),
            const SizedBox(height: 8),
            Text(MedCopy.sub(focus, moments), style: KpType.why),
            const SizedBox(height: 14),
            SunArc(
              day: v.dayOrDefault,
              moments: moments,
              now: now,
              takenToday: moments.fold(0, (s, m) => s + m.taken),
              time: time,
              focus: focus?.slot,
              onMoment: (s) => setState(() => _focus = s),
            ),
            if (_good != null) ...[
              const SizedBox(height: 12),
              CareGood(_good!),
              if (_undo.isNotEmpty)
                CareQuiet(label: MedCopy.undo, onTap: _busy ? null : _undoLast, color: AdColors.muted),
            ],
            if (_bad != null) ...[
              const SizedBox(height: 10),
              Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
            ],
            if (focus != null) ...[
              const SizedBox(height: 14),
              _MomentCard(
                moment: focus,
                today: today,
                view: v,
                busy: _busy,
                onOpen: (m) => _open(() => widget.links.onMedicine(m.key, _person)),
                onTaken: () => _taken(today, focus),
                onLater: () => setState(() => _sheet = _Sheet.later),
                onMissed: () => setState(() {
                  _missed = (today, focus);
                  _sheet = _Sheet.missed;
                }),
              ),
            ],
            for (final (day, m) in earlier.take(2)) ...[
              const SizedBox(height: 10),
              CareCard(
                label: '${MedCopy.meal(m.slot)}, ${BookCopy.date(day)}: still open',
                onTap: () => setState(() {
                  _missed = (day, m);
                  _sheet = _Sheet.missed;
                }),
                child: Row(
                  children: [
                    const AdIcon(AdGlyph.clock, size: 22, color: AdColors.ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${MedCopy.meal(m.slot)}, ${BookCopy.date(day)} · still open',
                        style: KpType.tileTitle,
                      ),
                    ),
                    const CareChevron(),
                  ],
                ),
              ),
            ],
            if (needed.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(MedCopy.whenNeeded),
              const SizedBox(height: 10),
              for (final m in needed) ...[
                _NeededCard(
                  medicine: m,
                  taken: v.needed(m.key, today),
                  busy: _busy,
                  onOpen: () => _open(() => widget.links.onMedicine(m.key, _person)),
                  onTook: () => _tookNeeded(m),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (low.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final m in low) ...[
                CareFact(
                  glyph: AdGlyph.pill,
                  title: '${m.item.name}: ${MedCopy.left(m.stock!.left)}',
                  sub: stockState(m, today) == StockState.exact
                      ? MedCopy.exact
                      : '${MedCopy.low} ${MedCopy.reorderSoon}',
                ),
              ],
            ],
            const SizedBox(height: 18),
            Wrap(
              spacing: 18,
              children: [
                CareQuiet(label: MedCopy.changeDay, onTap: () => _open(() => widget.links.onDay(_person, v.day))),
                CareQuiet(label: MedCopy.twoWeeks, onTap: () => _open(() => widget.links.onReport(_person))),
                CareQuiet(label: MedCopy.largeType, onTap: () => _open(() => widget.links.onLarge(_person))),
                CareQuiet(label: MedCopy.addOne, onTap: () => _open(() => widget.links.onAdd(_person))),
              ],
            ),
            const SizedBox(height: 10),
            Text(MedCopy.doseRule, style: KpType.help),
          ],
        ],
      ),
    );
  }
}

/// You, and each person you manage (MD11).
class _People extends StatelessWidget {
  const _People({required this.view, required this.person, required this.onPick});
  final MedsView view;
  final String? person;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      CareChip(label: MedCopy.you, on: person == null, onTap: () => onPick(null)),
      for (final p in view.people) CareChip(label: p.first, on: person == p.id, onTap: () => onPick(p.id)),
    ],
  );
}

class _ArrivedCard extends StatelessWidget {
  const _ArrivedCard({required this.arrived, required this.onLooksRight});
  final Arrived arrived;
  final VoidCallback onLooksRight;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
    decoration: const BoxDecoration(
      color: AdColors.ink,
      borderRadius: BorderRadius.all(Radius.circular(22)),
      boxShadow: AdShadow.deep,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AdIcon(AdGlyph.stethoscope, size: 22, color: AdColors.haldi),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'FROM ${arrived.doctor.toUpperCase()}',
                style: KpType.sectionLabel.copyWith(color: AdColors.haldi),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(MedCopy.arrived(arrived), style: KpType.why.copyWith(color: AdColors.white)),
        CareQuiet(label: MedCopy.looksRight, onTap: onLooksRight, color: AdColors.haldi),
      ],
    ),
  );
}

/// The moment in focus: its medicines as the doctor wrote them, and what can be done now.
class _MomentCard extends StatelessWidget {
  const _MomentCard({
    required this.moment,
    required this.today,
    required this.view,
    required this.busy,
    required this.onOpen,
    required this.onTaken,
    required this.onLater,
    required this.onMissed,
  });
  final Moment moment;
  final DateTime today;
  final MedsView view;
  final bool busy;
  final ValueChanged<Medicine> onOpen;
  final VoidCallback onTaken;
  final VoidCallback onLater;
  final VoidCallback onMissed;

  @override
  Widget build(BuildContext context) {
    final m = moment;
    final pill = switch (m.state) {
      MomentState.due => const CarePill('Due now', fill: AdColors.noteFill, ink: AdColors.errorText),
      MomentState.later => CarePill('Later, ${BookCopy.time(m.until!)}', fill: AdColors.tileOn),
      MomentState.missed => const CarePill('Still open', fill: AdColors.lockedFill),
      MomentState.done => const CarePill('Done', fill: AdColors.okFill, ink: AdColors.okText),
      MomentState.upcoming => const CarePill('To come'),
    };
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // the pill wraps under the title at large text, so the title never breaks a word
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text('${MedCopy.meal(m.slot)} · ${MedCopy.time(m.minute)}', style: KpType.tileTitle),
              ),
              pill,
            ],
          ),
          const SizedBox(height: 10),
          for (final (med, dose) in m.meds)
            _MedRow(medicine: med, dose: dose, slot: m.slot, today: today, onTap: () => onOpen(med)),
          const SizedBox(height: 8),
          if (m.state == MomentState.missed) ...[
            PrimaryButton(label: MedCopy.tookIt, onPressed: busy ? null : onMissed),
          ] else if (m.state != MomentState.done) ...[
            PrimaryButton(
              label: m.state == MomentState.upcoming ? MedCopy.takenNow : MedCopy.taken,
              onPressed: busy ? null : onTaken,
            ),
            if (m.state == MomentState.due) ...[
              const SizedBox(height: 10),
              PrimaryButton(label: MedCopy.later, tone: ButtonTone.outline, onPressed: busy ? null : onLater),
            ],
          ],
        ],
      ),
    );
  }
}

class _MedRow extends StatelessWidget {
  const _MedRow({
    required this.medicine,
    required this.dose,
    required this.slot,
    required this.today,
    required this.onTap,
  });
  final Medicine medicine;
  final Dose? dose;
  final Slot slot;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final i = medicine.item;
    final line = '${amountWord(i.amount)} ${unitWord(i.unit, i.amount)}, ${MedCopy.foodWord(i.food, slot)}';
    final done = dose?.status == DoseStatus.taken;
    return Semantics(
      button: true,
      label: '${i.name}. $line. ${MedCopy.dayOf(medicine.course(today))}${done ? '. Taken' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: done ? AdColors.vermilion : AdColors.cream, shape: BoxShape.circle),
                child: AdIcon(
                  done ? AdGlyph.check : AdGlyph.pill,
                  size: 20,
                  color: done ? AdColors.white : AdColors.vermilion,
                  weight: done ? 2.4 : 1.8,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.name, style: KpType.tileTitle),
                    Text(line, style: KpType.why.copyWith(color: AdColors.ink)),
                    Text(
                      [MedCopy.dayOf(medicine.course(today)), if (medicine.by != null) medicine.by!].join(' · '),
                      style: KpType.help,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A when-needed medicine (MD-06): the doctor's condition and limit, the last one taken, one tap to record one.
class _NeededCard extends StatelessWidget {
  const _NeededCard({
    required this.medicine,
    required this.taken,
    required this.busy,
    required this.onOpen,
    required this.onTook,
  });
  final Medicine medicine;
  final List<Dose> taken;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onTook;

  @override
  Widget build(BuildContext context) {
    final i = medicine.item;
    final last = taken.isEmpty ? null : taken.map((d) => d.at).reduce((a, b) => a.isAfter(b) ? a : b);
    final over = i.maxPerDay != null && taken.length >= i.maxPerDay!;
    final limits = MedCopy.limits(i);
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: '${i.name}. ${i.howToRead}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.name, style: KpType.tileTitle),
                  Text(i.howToRead, style: KpType.why.copyWith(color: AdColors.ink)),
                ],
              ),
            ),
          ),
          if (limits.isNotEmpty || last != null) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (limits.isNotEmpty) '${medicine.by ?? 'Your doctor'} wrote $limits.',
                if (last != null) MedCopy.lastAt(last),
                if (last != null && i.gapHours != null) MedCopy.earliest(last.add(Duration(hours: i.gapHours!))),
              ].join(' '),
              style: KpType.help,
            ),
          ],
          if (over) ...[
            const SizedBox(height: 6),
            Semantics(liveRegion: true, child: Text(MedCopy.overLimit(medicine.by), style: KpType.helpBad)),
          ],
          CareQuiet(label: MedCopy.tookOne, onTap: busy ? null : onTook),
        ],
      ),
    );
  }
}

/// MD12: a moment whose time has gone. The doctor's own missed-dose note, or the pharmacist; I took it (roughly when),
/// or skip it.
class _MissedSheet extends StatefulWidget {
  const _MissedSheet({
    required this.day,
    required this.moment,
    required this.now,
    required this.dayOf,
    required this.busy,
    required this.onClose,
    required this.onTook,
    required this.onSkip,
  });
  final DateTime day;
  final Moment moment;
  final DateTime now;
  final MedDay dayOf;
  final bool busy;
  final VoidCallback onClose;
  final ValueChanged<DateTime> onTook;
  final VoidCallback onSkip;

  @override
  State<_MissedSheet> createState() => _MissedSheetState();
}

class _MissedSheetState extends State<_MissedSheet> {
  bool _when = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.moment;
    final today = istDay(widget.now) == widget.day;
    final base = atMinute(widget.day, m.minute);
    final choices = <(String, DateTime)>[
      (MedCopy.atMoment, base),
      for (final h in const [1, 2]) (MedCopy.hoursAfter(h), base.add(Duration(hours: h))),
      if (today) (MedCopy.justNow, widget.now),
    ].where((c) => !c.$2.isAfter(widget.now) && istDay(c.$2) == widget.day).toList();
    return CareSheet(
      title: MedCopy.missedTitle(m.slot, today),
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 8),
        Text(
          '${[for (final x in m.meds) x.$1.item.name].join(', ')}, ${MedCopy.mealLower(m.slot)}. '
          '${today ? 'It’s ${BookCopy.time(widget.now)} now. ' : ''}${MedCopy.happens}',
          style: KpType.why,
        ),
        const SizedBox(height: 14),
        for (final (med, _) in m.meds) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: AdColors.paper, borderRadius: BorderRadius.all(Radius.circular(16))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(MedCopy.missedNoteTitle(med.by), style: KpType.label),
                const SizedBox(height: 4),
                Text(
                  med.item.missedNote == null ? MedCopy.noNote(med.by) : '“${med.item.missedNote}”',
                  style: KpType.why.copyWith(color: AdColors.ink),
                ),
                if (m.meds.length > 1) Text(med.item.name, style: KpType.help),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        if (!_when)
          PrimaryButton(label: MedCopy.tookIt, onPressed: widget.busy ? null : () => setState(() => _when = true))
        else ...[
          Text(MedCopy.roughly, style: KpType.tileTitle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, at) in choices)
                CareChip(
                  label: '$label · ${BookCopy.time(at)}',
                  on: false,
                  onTap: widget.busy ? null : () => widget.onTook(at),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        PrimaryButton(label: MedCopy.skip, tone: ButtonTone.outline, onPressed: widget.busy ? null : widget.onSkip),
        const SizedBox(height: 6),
        Text(MedCopy.skipLine, style: KpType.help),
      ],
    );
  }
}

/// MD13: large type, one moment at a time, one big button.
class LargeMedsScreen extends ConsumerStatefulWidget {
  const LargeMedsScreen({super.key, required this.onBack, this.personId});
  final VoidCallback onBack;
  final String? personId;

  @override
  ConsumerState<LargeMedsScreen> createState() => _LargeMedsScreenState();
}

class _LargeMedsScreenState extends ConsumerState<LargeMedsScreen> {
  MedsView? _view;
  bool _failed = false;
  bool _busy = false;
  String? _good;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await ref.read(medsServiceProvider).view(personId: widget.personId);
      if (mounted) setState(() => _view = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _took(Moment m, DateTime day) async {
    setState(() => _busy = true);
    final kept = <Dose>[];
    for (final (med, dose) in m.meds) {
      if (dose != null && dose.status != DoseStatus.later) continue;
      final r = await ref.read(medsServiceProvider).log(med.key, day, m.slot, DoseStatus.taken);
      if (r.dose != null) kept.add(r.dose!);
    }
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    setState(() {
      _busy = false;
      _view = _view!.withDoses([..._view!.doses, ...kept]);
      _good = kept.isEmpty ? MedCopy.notSaved : MedCopy.doneLine(m.slot, kept.last.at);
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final now = ref.read(bookClockProvider)();
    final today = istDay(now);
    final focus = v == null ? null : focusOf(momentsOn(v, today, now));
    final big = KpType.why.copyWith(fontSize: 28, height: 1.3, color: AdColors.ink);
    final scaler = MediaQuery.textScalerOf(context);
    // large type: never smaller than 150%, the button's word included
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler.scale(10) < 15 ? const TextScaler.linear(1.5) : scaler),
      child: _largePage(v, now, today, focus, big),
    );
  }

  Widget _largePage(MedsView? v, DateTime now, DateTime today, Moment? focus, TextStyle big) {
    return CarePage(
      label: MedCopy.largeType.toUpperCase(),
      onBack: widget.onBack,
      dock: focus == null || focus.state == MomentState.done
          ? null
          : SizedBox(
              height: 78,
              child: PrimaryButton(label: MedCopy.tookItBig, onPressed: _busy ? null : () => _took(focus, today)),
            ),
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: MedCopy.couldNotLoad, onRetry: _load)
          else if (v == null)
            const CareSkeleton(cards: 2)
          else ...[
            Text(
              '${BookCopy.date(now)}, ${BookCopy.time(now)}',
              style: big.copyWith(fontSize: 22, color: AdColors.muted),
            ),
            const SizedBox(height: 18),
            if (focus == null || focus.state == MomentState.done)
              Text(_good ?? MedCopy.nothingNow, style: big.copyWith(fontSize: 34, fontWeight: FontWeight.w700))
            else ...[
              Semantics(
                header: true,
                child: Text(
                  MedCopy.largeTitle(v.person?.first, focus.slot),
                  style: big.copyWith(fontSize: 34, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 18),
              for (final (med, _) in focus.meds) ...[
                Text(med.item.name, style: big.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  '${amountWord(med.item.amount)} ${unitWord(med.item.unit, med.item.amount)}, '
                  '${MedCopy.foodWord(med.item.food, focus.slot)}',
                  style: big,
                ),
                const SizedBox(height: 16),
              ],
            ],
            if (_good != null && focus != null && focus.state != MomentState.done)
              Semantics(
                liveRegion: true,
                child: Text(_good!, style: big.copyWith(color: AdColors.okText)),
              ),
          ],
        ],
      ),
    );
  }
}
