// The agent's own pages on the account (plan/deep/19-the-agent.md §11, deep 02 DID):
// - DID what I did for you, from `my_ai_log` (20261228140000_agent_log): yours first, then each person you manage
//   under their name (DID-02); Undo while it can, on the server, which keeps a new line saying so; after its window,
//   why it can't and what to do instead (DID-01); a failed step says why in plain words, with Try again (DID-03).
// - WORK the agent's desk: what needs you, what's moving and who it waits on, and what was done this week, from the
//   account's own reads (`workDesk`); someone you manage under their name; an empty desk says so.
// Cache-first: the last read stays when the next can't reach the server. Nothing here edits the log.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../agent/agent.dart' show Loop;
import '../../features/book/book.dart' show BookCopy, Msg, MsgDoctor, Visit;
import '../../features/companion/did.dart';
import '../../features/companion/threads.dart';
import '../../features/companion/work.dart';
import '../../features/network/network.dart' show Referral;
import '../../features/partners/homecare.dart' show CareStatus, MyCareVisit;
import '../../features/partners/imaging.dart' show ScanMine;
import '../../features/partners/lab.dart' show LabOrderMine;
import '../../features/partners/orders.dart' show PharmacyOrder;
import '../../shared/widgets/living_a.dart';
import '../kit.dart';
import '../sample.dart';
import '../sample_agent.dart';

/// DID on the account when there is one, else Priya's sample log.
Widget did(BuildContext c) => LiveWorld.maybeOf(c)?.you != null ? const LiveDid() : LiveDid(sample: DeskSample.priya());

/// WORK on the account when there is one, else Priya's sample desk.
Widget work(BuildContext c) =>
    LiveWorld.maybeOf(c)?.you != null ? const LiveWork() : LiveWork(sample: DeskSample.priya());

/// WORK with nothing moving: the a asleep.
Widget workEmpty(BuildContext c) => LiveWork(sample: DeskSample(now: DeskSample.morning));

/// The atlas's own world for DID and WORK: Priya's morning (the agent's sample loops) and a week of her log, with Undo
/// kept in memory the server's way (a new line, the old one never changed).
class DeskSample {
  DeskSample({required this.now, this.loops = const [], List<AiStep>? steps, this.reads = const WorkReads()})
    : steps = steps ?? [];

  final DateTime now;
  final List<Loop> loops;
  final List<AiStep> steps;

  /// What's moving with someone else: a message waiting on a doctor, a nurse coming.
  final WorkReads reads;
  var _n = 0;

  /// Priya's morning as an instant: 9:10 am in India (the agent's sample loops are on India's wall clock).
  static final morning = DateTime.utc(2026, 12, 8, 3, 40);

  factory DeskSample.priya() {
    final now = morning;
    DateTime ago(int h, [int m = 0]) => now.subtract(Duration(hours: h, minutes: m));
    final desai = Sample.doctors[1].name;
    final sat = DateTime.utc(2026, 12, 12, 6, 10); // Sat 11:40 am in India
    final rao = Sample.doctors.first.name;
    return DeskSample(
      now: now,
      loops: SampleAgent.day.loopsAt(SampleAgent.morning),
      reads: WorkReads(
        messages: [
          MsgDoctor(
            id: 'doc-1',
            name: rao,
            takes: true,
            replyHours: 24,
            last: Msg(fromDoctor: false, text: 'The rash is less red today.', at: ago(2, 20)),
          ),
        ],
        homeCare: [
          MyCareVisit(
            id: 'care-ba',
            agency: 'CareNest Home Nursing',
            orgId: 'org-care',
            forName: Sample.ba,
            name: 'Dressing change',
            day: DateTime.utc(2026, 12, 8),
            slot: '17-19',
            status: CareStatus.confirmed,
            nurse: 'Sunita',
            requestedAt: ago(20),
          ),
        ],
      ),
      steps: [
        AiStep(
          id: 'did-1',
          intent: 'book',
          summary: 'Booked token 9 with $desai · Sat, 11:40 am',
          outcome: 'done',
          at: ago(1, 5),
          refKind: 'visit',
          refIds: const ['visit-desai'],
          undoUntil: sat.subtract(const Duration(minutes: 15)),
          visitStartsAt: sat,
          visitStatus: 'booked',
        ),
        AiStep(
          id: 'did-2',
          intent: 'mark_dose',
          summary: 'Marked Ba’s 9:00 tablets taken',
          outcome: 'done',
          at: ago(0, 8),
          personId: 'ba',
          personName: Sample.ba,
          refKind: 'doses',
          refIds: const ['dose-ba'],
          undoUntil: ago(0, 8).add(const Duration(hours: 12)),
        ),
        AiStep(
          id: 'did-3',
          intent: 'book',
          summary: 'Book ${Sample.doctors.first.name} · Fri, 10:30 am',
          outcome: 'failed',
          at: ago(20),
          refKind: 'doctor',
          refIds: const ['doc-1'],
          reason: 'time_taken',
        ),
        AiStep(
          id: 'did-4',
          intent: 'book',
          summary: 'Booked token 4 with ${Sample.doctors.first.name} · Mon, 10:00 am',
          outcome: 'done',
          at: ago(49),
          refKind: 'visit',
          refIds: const ['visit-mon'],
          undoUntil: now.subtract(const Duration(minutes: 10)),
          visitStartsAt: now.add(const Duration(minutes: 5)),
          visitStatus: 'booked',
        ),
        AiStep(
          id: 'did-5',
          intent: 'mark_dose',
          summary: 'Marked your night ones taken',
          outcome: 'done',
          at: ago(11),
          refKind: 'doses',
          refIds: const ['dose-night'],
          undoUntil: ago(11).add(const Duration(hours: 12)),
          undoneAt: ago(10, 50),
        ),
        AiStep(
          id: 'did-6',
          intent: 'find_care',
          summary: 'Skin doctors near you this weekend',
          outcome: 'declined',
          at: ago(26),
        ),
      ],
    );
  }

  /// Undo the server's way: the step is marked undone and a new line says so (DID-01's window, already undone).
  String? undo(String id) {
    final i = steps.indexWhere((s) => s.id == id);
    if (i < 0) return 'not_found';
    final s = steps[i];
    if (s.undone) return 'already_undone';
    if (!s.canUndo(now)) return s.undoUntil == null ? 'cant_undo' : 'undo_window_passed';
    steps[i] = AiStep(
      id: s.id,
      intent: s.intent,
      summary: s.summary,
      outcome: s.outcome,
      at: s.at,
      personId: s.personId,
      personName: s.personName,
      refKind: s.refKind,
      refIds: s.refIds,
      undoUntil: s.undoUntil,
      undoneAt: now,
      visitStartsAt: s.visitStartsAt,
      visitStatus: s.intent == 'book' ? 'cancelled' : s.visitStatus,
    );
    steps.add(AiStep(id: 'undo-${_n++}', intent: s.intent, summary: s.summary, outcome: 'undone', at: now, undoes: id));
    return null;
  }
}

abstract final class DeskWords {
  static const cantRead = 'Can’t reach ApneDoctors';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const tryAgain = 'Try again';
  static const undoTitle = 'Undo this booking?';
  static const undoLine = 'The token is cancelled at once and someone else can take it. Nothing was paid in the app.';
  static const undoYes = 'Undo it';
  static const keep = 'Keep it';
  static const reading = 'Reading what I did';
}

// ------------------------------------------------------------------------------------------------------ shared parts

(RisoGlyph, PorcelainKind) _look(WorkKind k) => switch (k) {
  WorkKind.visit => (RisoGlyph.ticket, PorcelainKind.visit),
  WorkKind.medicine => (RisoGlyph.capsule, PorcelainKind.now),
  WorkKind.test => (RisoGlyph.tube, PorcelainKind.report),
  WorkKind.scan => (RisoGlyph.records, PorcelainKind.report),
  WorkKind.home => (RisoGlyph.heart, PorcelainKind.fam),
  WorkKind.referral => (RisoGlyph.forward, PorcelainKind.visit),
  WorkKind.message => (RisoGlyph.chat, PorcelainKind.visit),
  WorkKind.agent => (RisoGlyph.check, PorcelainKind.later),
};

/// A time inside a sentence: "today, 3:50 am", never "Today".
String _inLine(DateTime t, DateTime now) => '${BookCopy.dayInLine(t, now)}, ${BookCopy.time(t)}';

WorkKind _kindOf(AiStep s) => switch (s.intent) {
  'book' || 'move_visit' || 'cancel_visit' => WorkKind.visit,
  'mark_dose' => WorkKind.medicine,
  'find_care' || 'open' => WorkKind.visit,
  _ => WorkKind.agent,
};

Widget _waiting(String label, {required bool failed, required bool busy, required VoidCallback again}) {
  if (!failed) {
    return Semantics(
      label: label,
      child: const ExcludeSemantics(
        child: Skeleton(
          label: null,
          child: Column(
            children: [
              SkeletonLine(style: PorcelainText.title),
              SizedBox(height: 12),
              SkeletonLine(style: PorcelainText.body, widthFactor: .7),
            ],
          ),
        ),
      ),
    );
  }
  return PorcelainCard(
    child: Stacked([
      const Txt.title(DeskWords.cantRead),
      Align(
        alignment: Alignment.centerLeft,
        child: CapsuleButton(label: DeskWords.tryAgain, tone: CapsuleTone.white, busy: busy, onPressed: again),
      ),
    ], gap: 8),
  );
}

/// Undoes [s] on the server: a booking asks first (it frees the token for someone else); a dose doesn't (12 hours, as
/// everywhere). Null when undone, else what to say.
Future<String?> undoAiStep(BuildContext context, AiStep s, {DeskSample? sample}) async {
  final live = LiveWorld.read(context)?.you;
  if (live == null && sample == null) return null;
  if (s.intent == 'book') {
    final yes =
        await showPorcelainSheet<bool>(
          context,
          title: DeskWords.undoTitle,
          builder: (c) => Stacked([
            Txt.sub(DeskWords.undoLine, muted: true),
            CapsuleButton(label: DeskWords.undoYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
            CapsuleButton(
              label: DeskWords.keep,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => Navigator.of(c).pop(false),
            ),
          ]),
        ) ??
        false;
    if (!yes) return '';
  }
  final w = live == null ? sample!.undo(s.id) : await live.companion.undoStep(s.id);
  if (w == null) live?.changed?.call();
  return w == null ? null : DidWords.refusal(w);
}

/// Opens a job where the real app keeps it: a loop's next step, the order, test, scan, visit, referral or doctor.
void openWork(BuildContext context, WorkItem i) {
  final w = LiveWorld.read(context);
  switch (i.source) {
    case final Loop l:
      if (w?.openLoop?.call(context, l) ?? false) return;
    case final PharmacyOrder o:
      w?.orders?.open = o.id;
    case final LabOrderMine o:
      w?.labs?.open = o.id;
    case final ScanMine s:
      w?.scans?.open = s.id;
    case final MyCareVisit v:
      w?.homeCare?.open = v.id;
    case final Referral r:
      w?.net?.referral = r;
    case final MsgDoctor d:
      w?.book
        ?..msgDoctor = d.id
        ..msgPerson = null;
  }
  if (i.opens case final id?) to(context, id);
}

// -------------------------------------------------------------------------------------------------------------- DID

class LiveDid extends StatefulWidget {
  const LiveDid({super.key, this.sample});

  /// The atlas's world; null on the account.
  final DeskSample? sample;

  @override
  State<LiveDid> createState() => _LiveDidState();
}

class _LiveDidState extends State<LiveDid> {
  LiveYou? _you;
  var _failed = false;
  var _reading = false;
  String? _busy;
  final _said = <String, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final y = LiveWorld.maybeOf(context)?.you;
    if (_you != null || y == null) return;
    _you = y;
    unawaited(_read());
  }

  List<AiStep>? get _steps => widget.sample?.steps ?? _you?.didKept;

  DateTime get _now => widget.sample?.now ?? clock.now();

  Future<void> _read() async {
    final y = _you;
    if (y == null || _reading) return;
    setState(() => _reading = true);
    try {
      final s = await y.companion.aiLog();
      if (!mounted) return;
      setState(() {
        y.didKept = s;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _undo(AiStep s) async {
    if (_busy != null) return;
    setState(() => _busy = s.id);
    final w = await undoAiStep(context, s, sample: widget.sample);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (w != null && w.isNotEmpty) _said[s.id] = w;
    });
    if (w == null) await _read();
  }

  /// DID-03: where to try a failed step again.
  void _tryAgain(AiStep s) {
    final w = LiveWorld.read(context);
    if (s.tryAgainAt == 'F5') w?.book?.doctorId = s.refIds.first;
    to(context, s.tryAgainAt!);
  }

  ListRow _row(AiStep s, DateTime now) {
    final (glyph, kind) = _look(_kindOf(s));
    final when = BookCopy.when(s.at, now);
    final said = _said[s.id];
    final String sub;
    Widget? below;
    if (s.undone) {
      sub = '$when · ${DidWords.undoneAt(_inLine(s.undoneAt!, now))}';
    } else if (s.outcome == 'failed') {
      sub = '$when · ${DidWords.reason(s.reason)}';
      if (s.tryAgainAt != null) {
        below = CapsuleButton(label: DidWords.tryAgain, tone: CapsuleTone.white, onPressed: () => _tryAgain(s));
      }
    } else if (s.outcome == 'declined') {
      sub = '$when · ${DidWords.notNow}';
    } else if (s.canUndo(now)) {
      sub = '$when · ${DidWords.undoUntil(_inLine(s.undoUntil!, now))}';
      below = CapsuleButton(
        label: DidWords.undo,
        tone: CapsuleTone.white,
        busy: _busy == s.id,
        onPressed: () => unawaited(_undo(s)),
      );
    } else if (s.pastWindow(now)) {
      sub = '$when · ${DidWords.pastWindow(s)}';
      if (s.intent == 'book' && (s.visitStatus == 'booked' || s.visitStatus == 'checked_in')) {
        below = CapsuleButton(
          label: DidWords.openVisits,
          tone: CapsuleTone.white,
          onPressed: () => to(context, 'CARE'),
        );
      } else if (s.intent == 'mark_dose') {
        below = CapsuleButton(label: DidWords.openDay, tone: CapsuleTone.white, onPressed: () => to(context, 'MD1'));
      }
    } else {
      sub = when;
    }
    return kindRow(
      s.summary,
      sub: said == null ? sub : '$sub\n$said',
      glyph: glyph,
      kind: kind,
      below: below == null ? null : Align(alignment: Alignment.centerLeft, child: below),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final now = _now;
    final groups = steps == null ? const <DidGroup>[] : didGroups(steps);
    return PlainPage(
      title: DidWords.title,
      children: [
        const Txt.sub(DidWords.lede, muted: true),
        if (steps == null)
          _waiting(DeskWords.reading, failed: _failed, busy: _reading, again: () => unawaited(_read()))
        else ...[
          if (_failed) const Txt.caption(DeskWords.stale),
          if (groups.every((g) => g.done.isEmpty && g.notDone.isEmpty)) const Txt.sub(DidWords.nothing),
          for (final g in groups)
            if (g.personId == null) ...[
              if (g.done.isNotEmpty)
                Section(DidWords.done, child: ListCard(children: [for (final s in g.done) _row(s, now)])),
              if (g.notDone.isNotEmpty)
                Section(DidWords.notDone, child: ListCard(children: [for (final s in g.notDone) _row(s, now)])),
            ] else
              Section(
                DidWords.forWhom(g.personName ?? ''),
                child: ListCard(
                  children: [
                    for (final s in [...g.done, ...g.notDone]) _row(s, now),
                  ],
                ),
              ),
          ListCard(
            children: [
              kindRow(
                DidWords.openDesk,
                sub: DidWords.waiting,
                glyph: RisoGlyph.check,
                kind: PorcelainKind.later,
                onTap: () => to(context, 'WORK'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- WORK

class LiveWork extends StatefulWidget {
  const LiveWork({super.key, this.sample});

  /// The atlas's world; null on the account.
  final DeskSample? sample;

  @override
  State<LiveWork> createState() => _LiveWorkState();
}

class _LiveWorkState extends State<LiveWork> {
  LiveWorld? _w;
  var _failed = false;
  var _reading = false;
  String? _busy;
  final _said = <String, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = LiveWorld.maybeOf(context);
    if (_w != null || w == null) return;
    _w = w;
    unawaited(_read());
  }

  /// Every source at once; one that can't be read keeps its last read.
  Future<void> _read() async {
    final w = _w;
    final y = w?.you;
    if (w == null || y == null || _reading) return;
    setState(() => _reading = true);
    Future<T?> safe<T>(Future<T?> Function()? f) async {
      if (f == null) return null;
      try {
        return await f();
      } catch (_) {
        return null;
      }
    }

    final (orders, labs, scans, care, referrals, messages, steps) = await (
      safe(w.orders == null ? null : () async => (await w.orders!.service.mine()).value),
      safe(w.labs == null ? null : () async => (await w.labs!.service.mine()).value),
      safe(w.scans == null ? null : () async => (await w.scans!.service.mine()).value),
      safe(w.homeCare == null ? null : () async => (await w.homeCare!.service.mine()).value),
      safe(w.net == null ? null : () async => (await w.net!.service.mine()).value),
      safe(w.book == null ? null : () => w.book!.service.msgDoctors()),
      safe(() => y.companion.aiLog()),
    ).wait;
    if (!mounted) return;
    final fresh = WorkReads(
      orders: orders,
      labs: labs,
      scans: scans,
      homeCare: care,
      referrals: referrals,
      messages: messages,
      steps: steps,
    );
    setState(() {
      _reading = false;
      _failed = steps == null;
      y.workKept = fresh.over(y.workKept);
      if (steps != null) y.didKept = steps;
    });
  }

  Future<void> _undo(AiStep s) async {
    if (_busy != null) return;
    setState(() => _busy = s.id);
    final w = await undoAiStep(context, s, sample: widget.sample);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (w != null && w.isNotEmpty) _said[s.id] = w;
    });
    if (w == null) await _read();
  }

  ListRow _row(WorkItem i, DateTime now) {
    final (glyph, kind) = _look(i.kind);
    final step = i.step;
    final said = _said[step?.id];
    final sub = switch (i.group) {
      WorkGroup.moving when i.waitsOn != null => '${WorkWords.waiting(i.waitsOn!)} · ${i.line}',
      WorkGroup.done when step != null && step.canUndo(now) =>
        '${i.line} · ${DidWords.undoUntil(_inLine(step.undoUntil!, now))}',
      _ => i.line,
    };
    return kindRow(
      i.title,
      sub: said == null ? sub : '$sub\n$said',
      glyph: glyph,
      kind: kind,
      onTap: i.group == WorkGroup.done ? () => to(context, 'DID') : () => openWork(context, i),
      below: step != null && step.canUndo(now)
          ? Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: DidWords.undo,
                tone: CapsuleTone.white,
                busy: _busy == step.id,
                onPressed: () => unawaited(_undo(step)),
              ),
            )
          : null,
    );
  }

  List<Widget> _part(DeskPart p, DateTime now) {
    Widget group(String title, List<WorkItem> items) =>
        Section(title, child: ListCard(children: [for (final i in items) _row(i, now)]));
    if (p.whose != null) {
      return [
        group(WorkWords.forWhom(p.whose!), [...p.needsYou, ...p.moving, ...p.done]),
      ];
    }
    return [
      if (p.needsYou.isNotEmpty) group(WorkWords.needsYou, p.needsYou),
      if (p.moving.isNotEmpty) group(WorkWords.moving, p.moving),
      if (p.done.isNotEmpty) group(WorkWords.done, p.done),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final w = LiveWorld.maybeOf(context);
    final y = w?.you;
    final sample = widget.sample;
    final now = sample?.now ?? clock.now();
    final reads = sample != null
        ? WorkReads(steps: sample.steps).over(sample.reads)
        : (y?.workKept ?? const WorkReads());
    final loops = sample?.loops ?? (w?.agent == null ? null : w!.world.loopsAt(indiaTime(now)));
    final items = workDesk(
      WorkReads(loops: loops).over(reads),
      now: now,
      myName: sample != null ? Sample.me : (w?.me.full ?? ''),
    );
    final parts = deskParts(items);
    final empty = parts.every((p) => p.empty);
    return PlainPage(
      title: WorkWords.title,
      children: [
        const Txt.sub(WorkWords.lede, muted: true),
        if (reads.none && loops == null)
          _waiting(WorkWords.reading, failed: _failed, busy: _reading, again: () => unawaited(_read()))
        else ...[
          if (_failed) const Txt.caption(DeskWords.stale),
          if (empty) const _Asleep() else for (final p in parts) ..._part(p, now),
          ListCard(
            children: [
              kindRow(
                WorkWords.everything,
                sub: WorkWords.everythingLine,
                glyph: RisoGlyph.records,
                kind: PorcelainKind.later,
                onTap: () => to(context, 'DID'),
              ),
              kindRow(
                ThreadWords.title,
                sub: ThreadWords.lede,
                glyph: RisoGlyph.care,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'CT'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The empty desk: the a asleep in its white disc, nothing moving, and Ask.
class _Asleep extends StatelessWidget {
  const _Asleep({
    this.title = WorkWords.empty,
    this.line = WorkWords.emptyLine,
    this.action = WorkWords.ask,
    this.opens = 'AI2',
  });

  final String title;
  final String line;
  final String action;
  final String opens;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Semantics(
            label: 'ApneDoctors, asleep for now',
            excludeSemantics: true,
            child: Container(
              width: 96,
              height: 96,
              decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatOrb),
              alignment: Alignment.center,
              child: LivingA(mood: AMood.asleep, size: 44, eyes: c.brandEyes),
            ),
          ),
          const SizedBox(height: 18),
          Txt.title(title, center: true),
          const SizedBox(height: 4),
          Txt.sub(line, muted: true, center: true),
          const SizedBox(height: 14),
          CapsuleButton(label: action, tone: CapsuleTone.white, onPressed: () => to(context, opens)),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- CT

/// CT on the account when there is one, else Priya's sample threads.
Widget threads(BuildContext c) =>
    LiveWorld.maybeOf(c)?.you != null ? const LiveThreads() : LiveThreads(sample: ThreadSample.priya());

/// CT-one on the account, else Priya's thread with Dr Asha Rao.
Widget thread(BuildContext c) =>
    LiveWorld.maybeOf(c)?.you != null ? const LiveThread() : LiveThread(sample: ThreadSample.priya());

/// CT with nothing yet.
Widget threadsNone(BuildContext c) => LiveThreads(sample: ThreadSample(const []));

/// The atlas's threads: Priya's own with Dr Asha Rao (a visit tomorrow, a plan, messages), one with Dr Rahul Desai
/// closed, and Ba's care.
class ThreadSample {
  ThreadSample(this.threads);

  final List<CareThread> threads;

  factory ThreadSample.priya() {
    final now = DeskSample.morning;
    final rao = Sample.doctors.first.name;
    final desai = Sample.doctors[1].name;
    DateTime ago(int days) => now.subtract(Duration(days: days));
    return ThreadSample([
      CareThread(
        key: 'doctor:sample-rao',
        ownName: ThreadWords.withDoctor(rao),
        name: 'My skin',
        with_: ['$rao · Shalby Hospital'],
        next: [
          ThreadEvent(
            kind: ThreadEventKind.visit,
            at: now.add(const Duration(days: 1, hours: 1)),
            title: 'Token 14 with $rao',
            line: '${BookCopy.when(now.add(const Duration(days: 1, hours: 1)), now)} · Booked',
          ),
        ],
        timeline: [
          ThreadEvent(
            kind: ThreadEventKind.message,
            at: ago(1),
            title: ThreadWords.messages(rao),
            line: BookCopy.when(ago(1), now),
          ),
          ThreadEvent(
            kind: ThreadEventKind.plan,
            at: ago(12),
            title: ThreadWords.plan(rao),
            line: '${BookCopy.when(ago(12), now)} · ${ThreadWords.lines(3)}',
          ),
          ThreadEvent(
            kind: ThreadEventKind.visit,
            at: ago(12),
            title: 'Token 9 with $rao',
            line: '${BookCopy.when(ago(12), now)} · Seen',
          ),
        ],
      ),
      CareThread(
        key: 'person:sample-ba',
        ownName: ThreadWords.personCare(Sample.ba),
        whose: Sample.ba,
        with_: ['$rao · Shalby Hospital'],
        timeline: [
          ThreadEvent(
            kind: ThreadEventKind.visit,
            at: ago(5),
            title: 'Token 3 with $rao',
            line: '${BookCopy.when(ago(5), now)} · Seen',
          ),
        ],
      ),
      CareThread(
        key: 'doctor:sample-desai',
        ownName: ThreadWords.withDoctor(desai),
        closed: true,
        with_: ['$desai · Desai Skin Care'],
        timeline: [
          ThreadEvent(
            kind: ThreadEventKind.visit,
            at: ago(40),
            title: 'Token 6 with $desai',
            line: '${BookCopy.when(ago(40), now)} · Seen',
          ),
        ],
      ),
    ]);
  }
}

/// Reads the person's threads from their own visits, plans and messages and what they chose for them; kept on LiveYou.
Future<List<CareThread>?> readThreads(LiveWorld w) async {
  final y = w.you;
  final book = w.book;
  if (y == null || book == null) return null;
  try {
    final (visits, plans, messages, picks) = await (
      book.service.visits(),
      book.plans.plans(),
      book.service.msgDoctors(),
      y.companion.threadPicks(),
    ).wait;
    return y.threadsKept = careThreads(
      now: clock.now(),
      visits: visits,
      plans: plans,
      messages: messages,
      picks: picks,
    );
  } catch (_) {
    return null;
  }
}

(RisoGlyph, PorcelainKind) _threadLook(CareThread t) =>
    t.isPerson ? (RisoGlyph.fam, PorcelainKind.fam) : (RisoGlyph.care, PorcelainKind.visit);

class LiveThreads extends StatefulWidget {
  const LiveThreads({super.key, this.sample});

  final ThreadSample? sample;

  @override
  State<LiveThreads> createState() => _LiveThreadsState();
}

class _LiveThreadsState extends State<LiveThreads> {
  LiveWorld? _w;
  var _failed = false;
  var _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = LiveWorld.maybeOf(context);
    if (_w != null || w == null || w.you == null) return;
    _w = w;
    unawaited(_read());
  }

  Future<void> _read() async {
    final w = _w;
    if (w == null || _reading) return;
    setState(() => _reading = true);
    final t = await readThreads(w);
    if (!mounted) return;
    setState(() {
      _reading = false;
      _failed = t == null;
    });
  }

  void _open(CareThread t) {
    LiveWorld.read(context)?.you?.threadOpen = t.key;
    to(context, 'CT-one');
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.sample?.threads ?? _w?.you?.threadsKept;
    final now = widget.sample != null ? DeskSample.morning : clock.now();
    ListRow row(CareThread t) {
      final (glyph, kind) = _threadLook(t);
      final sub = t.next.isNotEmpty
          ? '${ThreadWords.next}: ${t.next.first.title}'
          : (t.last == null ? t.with_.firstOrNull ?? '' : ThreadWords.last(t.last!, now));
      return kindRow(t.shown, sub: sub, glyph: glyph, kind: kind, onTap: () => _open(t));
    }

    final open = [
      for (final t in all ?? const <CareThread>[])
        if (!t.closed) t,
    ];
    final closed = [
      for (final t in all ?? const <CareThread>[])
        if (t.closed) t,
    ];
    return PlainPage(
      title: ThreadWords.title,
      children: [
        const Txt.sub(ThreadWords.lede, muted: true),
        if (all == null)
          _waiting(ThreadWords.reading, failed: _failed, busy: _reading, again: () => unawaited(_read()))
        else ...[
          if (_failed) const Txt.caption(DeskWords.stale),
          if (all.isEmpty)
            const _Asleep(title: ThreadWords.noneTitle, line: ThreadWords.none, action: ThreadWords.find, opens: 'F3'),
          if (open.isNotEmpty) Section(ThreadWords.open, child: ListCard(children: [for (final t in open) row(t)])),
          if (closed.isNotEmpty)
            Section(ThreadWords.closed, child: ListCard(children: [for (final t in closed) row(t)])),
        ],
      ],
    );
  }
}

class LiveThread extends StatefulWidget {
  const LiveThread({super.key, this.sample});

  final ThreadSample? sample;

  @override
  State<LiveThread> createState() => _LiveThreadState();
}

class _LiveThreadState extends State<LiveThread> {
  LiveWorld? _w;
  late final List<CareThread>? _sample = widget.sample?.threads.toList();
  String? _sampleOpen;
  var _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = LiveWorld.maybeOf(context);
    if (_w != null || w == null || w.you == null) return;
    _w = w;
    unawaited(_read());
  }

  Future<void> _read() async {
    final w = _w;
    if (w == null) return;
    await readThreads(w);
    if (mounted) setState(() {});
  }

  List<CareThread> get _all => _sample ?? _w?.you?.threadsKept ?? const [];

  CareThread? get _t {
    final key = _sample != null ? (_sampleOpen ?? _sample.first.key) : _w?.you?.threadOpen;
    return _all.where((t) => t.key == key).firstOrNull;
  }

  /// One choice kept on the server, then the threads read again; in the atlas, kept in memory.
  Future<void> _keep(Future<String?> Function() call, CareThread Function(CareThread t) sample) async {
    if (_busy) return;
    final t = _t;
    if (t == null) return;
    if (_sample != null) {
      setState(() => _sample[_sample.indexOf(t)] = sample(t));
      return;
    }
    setState(() => _busy = true);
    final w = await call();
    if (!mounted) return;
    if (w == null) await _read();
    if (mounted) {
      setState(() {
        _busy = false;
        _said = w == null ? null : ThreadWords.refusal(w);
      });
    }
  }

  CareThread _with(CareThread t, {String? name, bool? closed, bool clearName = false}) => CareThread(
    key: t.key,
    ownName: t.ownName,
    name: clearName ? null : (name ?? t.name),
    closed: closed ?? t.closed,
    whose: t.whose,
    with_: t.with_,
    next: t.next,
    timeline: t.timeline,
    merged: t.merged,
  );

  Future<void> _rename(CareThread t) async {
    final picked = await showPorcelainSheet<({String? name})>(
      context,
      title: ThreadWords.renameTitle,
      builder: (c) => _RenameSheet(current: t.shown, own: t.ownName),
    );
    if (picked == null || !mounted) return;
    final c = _w?.you?.companion;
    await _keep(
      () => c!.threadName(t.key, picked.name),
      (t) => picked.name == null ? _with(t, clearName: true) : _with(t, name: picked.name),
    );
  }

  Future<void> _merge(CareThread t) async {
    final others = [
      for (final o in _all)
        if (o.key != t.key && !o.closed && o.merged.isEmpty) o,
    ];
    final into = await showPorcelainSheet<String>(
      context,
      title: ThreadWords.mergeTitle,
      builder: (c) => Stacked([
        Txt.sub(others.isEmpty ? ThreadWords.nothingToMerge : ThreadWords.mergeLine, muted: true),
        if (others.isNotEmpty)
          ListCard(
            children: [
              for (final o in others)
                kindRow(
                  o.shown,
                  glyph: _threadLook(o).$1,
                  kind: _threadLook(o).$2,
                  onTap: () => Navigator.of(c).pop(o.key),
                ),
            ],
          ),
      ]),
    );
    if (into == null || !mounted) return;
    final c = _w?.you?.companion;
    if (_sample != null) {
      setState(() {
        _sample.remove(t);
        _sampleOpen = into;
      });
      return;
    }
    setState(() => _busy = true);
    final w = await c!.threadMerge(t.key, into);
    if (!mounted) return;
    if (w == null) {
      _w?.you?.threadOpen = into;
      await _read();
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _said = w == null ? null : ThreadWords.refusal(w);
      });
    }
  }

  Future<void> _unmerge(CareThread t) async {
    final c = _w?.you?.companion;
    if (c == null || _busy) return;
    setState(() => _busy = true);
    String? w;
    for (final k in t.merged) {
      w = await c.threadMerge(k, null) ?? w;
    }
    if (!mounted) return;
    await _read();
    if (mounted) {
      setState(() {
        _busy = false;
        _said = w == null ? null : ThreadWords.refusal(w);
      });
    }
  }

  void _openEvent(ThreadEvent e) {
    final w = LiveWorld.read(context);
    switch (e.source) {
      case final Visit v:
        w?.book?.following = v;
        to(context, e.kind == ThreadEventKind.plan ? 'V13' : 'V6');
      case final MsgDoctor d:
        w?.book
          ?..msgDoctor = d.id
          ..msgPerson = null;
        to(context, 'MSG-one');
    }
  }

  ListRow _event(ThreadEvent e) {
    final (glyph, kind) = switch (e.kind) {
      ThreadEventKind.visit => (RisoGlyph.ticket, PorcelainKind.visit),
      ThreadEventKind.plan => (RisoGlyph.records, PorcelainKind.report),
      ThreadEventKind.message => (RisoGlyph.chat, PorcelainKind.visit),
    };
    return kindRow(
      e.title,
      sub: e.line,
      glyph: glyph,
      kind: kind,
      onTap: e.source == null ? null : () => _openEvent(e),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    if (t == null) {
      return PlainPage(
        title: ThreadWords.title,
        children: [_waiting(ThreadWords.reading, failed: _w != null, busy: false, again: () => unawaited(_read()))],
      );
    }
    final c = Porcelain.of(context).colors;
    return PlainPage(
      title: t.shown,
      children: [
        Txt.sub(t.name == null ? ThreadWords.private : '${t.ownName}. ${ThreadWords.private}', muted: true),
        if (t.next.isNotEmpty)
          Section(ThreadWords.next, child: ListCard(children: [for (final e in t.next) _event(e)])),
        if (t.timeline.isNotEmpty)
          Section(ThreadWords.timeline, child: ListCard(children: [for (final e in t.timeline) _event(e)])),
        if (t.with_.isNotEmpty)
          Section(
            ThreadWords.withWhom,
            child: ListCard(
              children: [for (final who in t.with_) kindRow(who, glyph: RisoGlyph.care, kind: PorcelainKind.visit)],
            ),
          ),
        // what was read first; the thread's own choices at its foot
        Section(
          ThreadWords.thisThread,
          child: Stacked([
            if (t.merged.isNotEmpty) Txt.sub(ThreadWords.merged(t.merged.length), muted: true),
            Wrapped([
              CapsuleButton(label: ThreadWords.rename, tone: CapsuleTone.white, onPressed: () => unawaited(_rename(t))),
              CapsuleButton(
                label: t.closed ? ThreadWords.reopen : ThreadWords.close,
                tone: CapsuleTone.white,
                busy: _busy,
                onPressed: () => unawaited(
                  _keep(
                    () => _w!.you!.companion.threadClose(t.key, closed: !t.closed),
                    (t) => _with(t, closed: !t.closed),
                  ),
                ),
              ),
              if (t.merged.isEmpty)
                CapsuleButton(label: ThreadWords.merge, tone: CapsuleTone.white, onPressed: () => unawaited(_merge(t)))
              else
                CapsuleButton(
                  label: ThreadWords.unmerge,
                  tone: CapsuleTone.white,
                  onPressed: () => unawaited(_unmerge(t)),
                ),
            ]),
            if (_said != null && _said!.isNotEmpty)
              Semantics(liveRegion: true, child: Txt.sub(_said!, color: c.errorDeep)),
          ], gap: 10),
        ),
      ],
    );
  }
}

class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.current, required this.own});

  final String current;
  final String own;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _field = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(ThreadWords.renameLine, muted: true),
    PzInput(controller: _field, hint: ThreadWords.rename, autofocus: true),
    CapsuleButton(
      label: ThreadWords.save,
      expand: true,
      onPressed: () {
        final t = _field.text.trim();
        final n = t.length > 40 ? t.substring(0, 40).trim() : t;
        Navigator.of(context).pop((name: n.isEmpty || n == widget.own ? null : n));
      },
    ),
    CapsuleButton(
      label: ThreadWords.ownName(widget.own),
      tone: CapsuleTone.white,
      expand: true,
      onPressed: () => Navigator.of(context).pop((name: null)),
    ),
  ]);
}
