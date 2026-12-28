// Her space in the real app (plan/deep/08-her-space.md), on the live her-space service: the same drawn screens as the
// atlas with her own rhythm. Kept private in her account (founder, 2026-12-22): only she can open it, never in the fam
// view, never her parent's when she's under 18, never sold; it helps make ApneDoctors better only when she turns that on
// (her name taken off). It opens for women (Woman in About you now; the Aadhaar check at the door later, the server's to
// say). Everything it says comes from what she logged or what her doctor gave: it never diagnoses, names a condition or
// suggests a medicine, and every guess says it's a guess. Lines from `her_deep.dart` marked gynaeReview still wait for a
// gynaecologist. Each read shows the last good one at once (cache-first) and says so when it's old.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/consent/consent.dart' show ConsentCopy;
import '../../features/her/her.dart';
import '../../features/her/her_deep.dart';
import '../../features/space/space.dart' show GenderCheck, HerStage;
import '../../features/you/you.dart' show YouSave;
import '../kit.dart';

/// The her-space holder of the real app; these screens are only built inside one.
LiveHer _herOf(BuildContext context) => LiveWorld.read(context)!.her!;

RolePalette _rose(PorcelainColors c) => RolePalette(fill: c.her, deep: c.herDeep, print: c.herDeep);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Mon 14 Dec 2026".
String _dayLabel(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

Future<T?> _soft<T>(Future<T> f) async {
  try {
    return await f;
  } catch (_) {
    return null;
  }
}

/// Opens a her-space screen on top; answers what it closed with (true: something changed, read again).
Future<Object?> _open(BuildContext context, String id) => GoRouter.of(context).push<Object?>('/s/$id');

/// Closes this screen, telling the one below that something changed.
void _done(BuildContext context) => GoRouter.of(context).pop(true);

void _call(BuildContext context, String number) =>
    unawaited(LiveWorld.read(context)!.save(OpenLink(Uri(scheme: 'tel', path: number))));

/// Under 18: from her account, else from this phone.
bool _teen(BuildContext context, LiveHer h) => h.kept?.teen ?? h.more?.teen ?? LiveWorld.read(context)!.me.teen;

DateTime _today(LiveHer h) => h.kept?.today ?? h.more?.today ?? herToday(clock.now());

const _staleLine = 'Can’t reach ApneDoctors. Showing what was read last.';
const _onlyYou = 'Only you can see this.';

/// A yes before something goes.
Future<bool> _sure(BuildContext context, {required String title, required String line, required String yes}) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => Stacked([
        Txt.sub(line),
        CapsuleButton(label: yes, onPressed: () => Navigator.of(context).pop(true), expand: true),
        CapsuleButton(
          label: HerDeepCopy.notNow,
          tone: CapsuleTone.white,
          onPressed: () => Navigator.of(context).pop(false),
          expand: true,
        ),
      ], gap: 12),
    ) ??
    false;

/// One day from a wheel: [count] days from [first], [initial] chosen.
Future<DateTime?> _pickDay(
  BuildContext context, {
  required String title,
  required DateTime first,
  required int count,
  required DateTime initial,
  String Function(DateTime d)? label,
}) {
  var at = daysBetween(first, initial).clamp(0, count - 1);
  return showPorcelainSheet<DateTime>(
    context,
    title: title,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => Stacked([
        WheelPicker(
          count: count,
          selected: at,
          label: (i) => (label ?? _dayLabel)(first.add(Duration(days: i))),
          onChanged: (i) => set(() => at = i),
          semanticLabel: title,
        ),
        CapsuleButton(
          label: HerDeepCopy.save,
          onPressed: () => Navigator.of(context).pop(first.add(Duration(days: at))),
          expand: true,
        ),
      ], gap: 14),
    ),
  );
}

/// A line that says what didn't go through, in words, where she is looking.
Widget _wrongLine(BuildContext context, String line) {
  final c = Porcelain.of(context).colors;
  return Semantics(liveRegion: true, child: Txt.sub(line, color: c.warningDeep));
}

String _refusal(String? word) => word == null || word == 'failed' ? HerDeepCopy.notSaved : HerCopy.refused(word);

class _CantReach extends StatelessWidget {
  const _CantReach({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: 'Can’t reach ApneDoctors right now.'),
    const Txt.sub(HerDeepCopy.couldNotLoad),
    CapsuleButton(label: HerDeepCopy.tryAgain, tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.label});

  final String? label;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: label,
      child: Column(children: [for (var i = 0; i < 3; i++) SkeletonRow(seed: i)]),
    ),
  );
}

/// The part of her space that opens at 18, said kindly.
class _ForLater extends StatelessWidget {
  const _ForLater(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: title,
    onBack: () => Navigator.of(context).maybePop(),
    hero: const Stacked([Txt.title('This part is for later'), Txt.sub(HerDeepCopy.notForAge, muted: true)], gap: 6),
  );
}

/// Reads her space: who opens it, her ring and her logs. Keeps the last good reads (cache-first).
mixin _HerReads<T extends StatefulWidget> on State<T> {
  late final LiveHer h = _herOf(context);
  var failed = false;
  var stale = false;

  /// The server's word when it said no (her_needs_check, consent_needed), else null.
  String? refused;

  bool get closed {
    final d = h.door;
    return refused == 'her_needs_check' || refused == 'consent_needed' || (d != null && !d.opens);
  }

  Future<void> read({bool more = true}) async {
    final r = await Future.wait<Object?>([
      _soft<GenderCheck?>(h.space.genderCheck()),
      _soft<HerSpaceData?>(h.service.load()),
      if (more) _soft<HerMore?>(h.deep.more()),
    ]);
    if (!mounted) return;
    final door = r[0] as GenderCheck?;
    final data = r[1] as HerSpaceData?;
    final m = more ? r[2] as HerMore? : null;
    final word = data == null ? h.service.refusal : null;
    setState(() {
      if (door != null) h.door = door;
      refused = word;
      if (word == 'her_needs_check' || word == 'consent_needed') {
        h.kept = null;
        h.more = null;
      }
      if (data != null) h.kept = data;
      if (m != null) h.more = m;
      failed = data == null && word == null && h.kept == null;
      stale = data == null && word == null && h.kept != null;
    });
  }
}

/// Why her space doesn't open for her (yet), in words: the Aadhaar check at the door, Woman not chosen, or her rules.
class _Gate extends StatelessWidget {
  const _Gate({required this.door, required this.refused});

  final GenderCheck? door;
  final String? refused;

  @override
  Widget build(BuildContext context) {
    if (refused == 'consent_needed') {
      return const SoonCard(
        title: 'Agree to your rules first',
        line: 'Then your space opens. Nothing is kept until then.',
      );
    }
    final d = door;
    if (d != null && !d.needsCheck) {
      return const SoonCard(
        title: 'This space is for women',
        line: 'It opens for anyone who chose Woman in About you. Everything else in ApneDoctors is here for you.',
      );
    }
    return const SoonCard(
      title: 'Her space opens with Aadhaar',
      line:
          'Only women can open it, confirmed once with Aadhaar. Confirming switches on soon. Everything else in '
          'ApneDoctors is here for you now.',
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H2

/// H2: turn her space on. What it is and the promise, in true words (kept private in her account), then where she is
/// (H8), then her rhythm (H1). When it doesn't open for her yet, it says why.
class LiveHerTurnOn extends StatefulWidget {
  const LiveHerTurnOn({super.key});

  @override
  State<LiveHerTurnOn> createState() => _LiveHerTurnOnState();
}

class _LiveHerTurnOnState extends State<LiveHerTurnOn> with _HerReads {
  var _read = false;

  @override
  void initState() {
    super.initState();
    unawaited(read(more: false).whenComplete(() => mounted ? setState(() => _read = true) : null));
  }

  Future<void> _turnOn() async {
    final r = await _open(context, 'H8');
    if (r == true && mounted) GoRouter.of(context).replace('/s/H1');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final teen = _teen(context, h);
    final known = h.door != null || h.kept != null;
    final open = known && !closed;
    final on = h.kept?.stage != null;
    return FlowStepScaffold(
      step: open && !on ? 1 : null,
      total: open && !on ? 2 : null,
      question: 'A space that’s only yours',
      line: 'Your rhythm, your days, your questions. Only you can open it.',
      onBack: () => Navigator.of(context).maybePop(),
      body: Stacked([
        if (!known && !_read) const _CardSkeleton(label: 'Opening your space…'),
        if (!known && _read && failed) _CantReach(onRetry: () => unawaited(read(more: false))),
        if (known && closed) _Gate(door: h.door, refused: refused),
        if (open) ...[
          PorcelainCard(
            child: Row(
              children: [
                const ExcludeSemantics(child: BeadRing(count: 28, filled: 9, today: 8, strong: 5, size: 96)),
                const SizedBox(width: 16),
                Expanded(
                  child: Stacked([
                    const Txt.row(_onlyYou),
                    Txt.sub(
                      teen
                          ? 'Not your parent, not your fam, not anyone who acts for you.'
                          : 'Not your fam, not anyone who acts for you.',
                      muted: true,
                    ),
                  ], gap: 4),
                ),
              ],
            ),
          ),
          ListCard(
            children: [
              ListRow(
                title: 'Kept private in your account',
                subtitle: 'There on a new phone too. Delete it all any time.',
                leading: RisoIcon(RisoGlyph.lock, size: 28, color: c.herDeep),
              ),
              const ListRow(
                title: 'Never in the fam view',
                subtitle: 'Even people who act for you don’t see it',
                leading: RisoIcon(RisoGlyph.fam, size: 28),
              ),
              const ListRow(
                title: 'Quiet on the lock screen',
                subtitle: 'Its reminders say “A note for you.”, nothing more',
                leading: RisoIcon(RisoGlyph.bell, size: 28),
              ),
            ],
          ),
          if (stale) const OfflinePill(label: _staleLine),
        ],
      ], gap: 14),
      action: open
          ? (on
                ? dock('Open my space', () => GoRouter.of(context).replace('/s/H1'))
                : dock('Turn it on', () => unawaited(_turnOn())))
          : null,
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H1

/// H1: her rhythm. The ring from her own logs (her day in the middle, her period days strong), what her logs have taught
/// it in words ("about 16 days", never "late"), one tap for started or ended (with Undo), how today feels, and the parts
/// of her space for where she is. Pregnant, the hero is her week from the date her doctor gave.
class LiveHerHome extends StatefulWidget {
  const LiveHerHome({super.key});

  @override
  State<LiveHerHome> createState() => _LiveHerHomeState();
}

class _LiveHerHomeState extends State<LiveHerHome> with _HerReads {
  var _busy = false;
  String? _wrong;
  DateTime? _undo;
  Timer? _undoTimer;
  Set<Feeling>? _feelings;

  /// HS-40: midnight in India while her space is open: today moves on by itself (her day, the ring, what's asked).
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    unawaited(read());
    _atMidnight();
  }

  void _atMidnight() {
    final india = clock.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final next = DateTime.utc(india.year, india.month, india.day + 1).subtract(const Duration(hours: 5, minutes: 30));
    _midnight = Timer(next.difference(clock.now()) + const Duration(seconds: 5), () {
      if (!mounted) return;
      unawaited(_again());
      _atMidnight();
    });
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _midnight?.cancel();
    super.dispose();
  }

  Future<void> _again() async {
    await read();
    if (mounted) setState(() => _feelings = null);
  }

  Future<void> _go(String id) async {
    final r = await _open(context, id);
    if (r == true && mounted) await _again();
  }

  void _apply(HerWrite w, {required bool start, required DateTime day}) {
    switch (w) {
      case HerOk(:final reply):
        final s = parseDay(reply['started_on']) ?? (start ? day : null);
        if (s != null) {
          final fresh = start && reply['already'] != true;
          if (fresh) unawaited(HapticFeedback.mediumImpact());
          setState(() {
            h.kept = h.kept?.withPeriod(HerPeriod(s, parseDay(reply['ended_on']) ?? (start ? null : day)));
            _wrong = null;
            _undoTimer?.cancel();
            _undo = null;
            if (fresh) {
              _undo = s;
              _undoTimer = Timer(const Duration(seconds: 10), () => mounted ? setState(() => _undo = null) : null);
            }
          });
        }
        h.onChanged?.call();
      case HerRefused(:final word):
        setState(() => _wrong = _refusal(word));
        if (word == 'her_needs_check') unawaited(read());
      case HerOffline():
        setState(() => _wrong = HerCopy.notSaved);
    }
  }

  Future<void> _write(DateTime day, {required bool start}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final w = await (start ? h.service.started(day) : h.service.ended(day));
    if (!mounted) return;
    setState(() => _busy = false);
    _apply(w, start: start, day: day);
  }

  Future<void> _started(DateTime day) async {
    final first = HerRhythm.of(h.kept!).mode == HerMode.waitingFirst;
    await _write(day, start: true);
    if (first && mounted && _wrong == null) await _go('H4');
  }

  Future<void> _earlier({required bool start}) async {
    final today = _today(h);
    final from = today.subtract(const Duration(days: 60));
    final d = await _pickDay(
      context,
      title: start ? 'When did it start?' : 'When did it end?',
      first: from,
      count: 61,
      initial: today.subtract(const Duration(days: 1)),
      label: (d) => HerCopy.dayChip(d, today),
    );
    if (d == null || !mounted) return;
    await _write(d, start: start);
  }

  Future<void> _undoIt() async {
    final s = _undo;
    if (s == null) return;
    _undoTimer?.cancel();
    setState(() => _undo = null);
    final w = await h.service.undo(s);
    if (!mounted) return;
    if (w is HerOk) {
      setState(() => h.kept = h.kept?.withoutPeriod(s));
      h.onChanged?.call();
    } else {
      setState(() => _wrong = HerCopy.notSaved);
    }
  }

  Future<void> _feel(Feeling f) async {
    final today = _today(h);
    final was = _feelings ?? h.kept?.feelingsOn(today) ?? const {};
    final next = {...was};
    if (!next.remove(f)) next.add(f);
    setState(() => _feelings = next);
    final w = await h.service.logDay(today, next);
    if (!mounted) return;
    if (w is HerOk) {
      setState(() {
        h.kept = h.kept?.withDay(today, next);
        _wrong = null;
      });
    } else {
      setState(() {
        _feelings = was;
        _wrong = w is HerRefused ? _refusal(w.word) : HerCopy.notSaved;
      });
    }
  }

  Future<void> _setDue() async {
    final today = _today(h);
    final life = h.more?.life ?? const HerLife();
    final d = await _pickDay(
      context,
      title: HerDeepCopy.dueAsk,
      first: today.subtract(const Duration(days: 20)),
      count: 300,
      initial: life.dueOn ?? today.add(const Duration(days: 140)),
    );
    if (d == null || !mounted) return;
    final word = await h.deep.setLife(dueOn: d, bornOn: life.bornOn);
    if (!mounted) return;
    if (word == null) {
      await _again();
    } else {
      setState(() => _wrong = _refusal(word));
    }
  }

  /// A sentence-case title for the moments that have one; otherwise the ring says her day.
  static String? _title(HerRhythm r) => switch (r.mode) {
    HerMode.waitingFirst => 'When it comes, you’ll be ready',
    HerMode.empty => 'Your rhythm',
    HerMode.noTracking => 'Your space, your pace',
    HerMode.onPeriod when r.firstEver => 'It’s here. You’re okay.',
    HerMode.onPeriod when r.day == 1 => 'Day 1. Be gentle.',
    HerMode.between when r.strongDays => 'Your strong days',
    _ => null,
  };

  Widget _ring(HerRhythm r) {
    final strong = r.periodDays.isEmpty ? 0 : r.periodDays.reduce((a, b) => a > b ? a : b);
    final day = r.day;
    return Semantics(
      label: HerCopy.ringLabel(r),
      child: Center(
        child: BeadRing(
          count: r.petals,
          filled: day == null ? 0 : day.clamp(0, r.petals),
          today: r.todayPetal,
          strong: strong.clamp(0, r.petals),
          size: 230,
          // at large text the words shrink to fit inside the ring, never past it
          child: ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: day == null
                    ? const [Txt.label('Nothing logged yet', muted: true)]
                    : [Txt.greeting('Day $day', center: true), const Txt.label('of your cycle', muted: true)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pregnant(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final today = _today(h);
    final due = h.more?.life.dueOn;
    final w = due == null ? null : pregnancyWeek(due, today);
    return Stacked([
      if (w == null) ...[
        const Txt.title('Week by week, with your doctor'),
        const Txt.sub(HerDeepCopy.dueWhy, muted: true),
        CapsuleButton(label: 'Add the date your doctor gave', onPressed: () => unawaited(_setDue()), expand: true),
      ] else ...[
        Txt.greeting(HerDeepCopy.weeks(w.weeks, w.days)),
        Semantics(
          label: 'Week ${w.weeks} of 40',
          child: ExcludeSemantics(
            child: BeadLine(count: 40, filled: w.weeks, today: w.weeks, fill: c.her, size: 7),
          ),
        ),
        Txt.sub('${HerDeepCopy.toGo(w.toGo)}. ${HerDeepCopy.dueOn(due!)}', muted: true),
        TextLink(label: HerDeepCopy.changeDate, onPressed: () => unawaited(_setDue())),
      ],
    ], gap: 8);
  }

  ListRow _tile(HerPart p) {
    final (title, line) = HerDeepCopy.tile(p);
    final id = switch (p) {
      HerPart.log => 'H3',
      HerPart.first => 'H4',
      HerPart.tell || HerPart.tellLoss => 'H5',
      HerPart.doctor => 'H6',
      HerPart.where => 'H8',
      HerPart.trying => 'H9',
      HerPart.pregnant => 'H1',
      HerPart.after => 'H10',
      HerPart.loss => 'H11',
      HerPart.change => 'H12',
      HerPart.private => 'H13',
    };
    return ListRow(title: title, subtitle: line, onTap: () => unawaited(_go(id)));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final data = h.kept;
    final teen = _teen(context, h);
    if (closed || data == null) {
      return DetailScaffold(
        title: 'Her space',
        onBack: () => Navigator.of(context).maybePop(),
        hero: Stacked([
          if (closed) _Gate(door: h.door, refused: refused),
          if (!closed && failed) _CantReach(onRetry: () => unawaited(read())),
          if (!closed && !failed) const _CardSkeleton(label: 'Reading your space…'),
        ], gap: 12),
      );
    }
    final r = HerRhythm.of(data);
    final stage = data.stage;
    final gentle = h.more?.gentle ?? false;
    final pregnant = stage == HerStage.pregnant && !teen && !gentle;
    final title = _title(r);
    final today = _today(h);
    final feelings = _feelings ?? data.feelingsOn(today);
    final tracking = r.mode != HerMode.noTracking;
    final tiles = [
      if (gentle) HerPart.loss,
      for (final p in herTiles(stage, teen: teen))
        if (p != HerPart.pregnant) p,
    ];
    return DetailScaffold(
      title: 'Her space',
      onBack: () => Navigator.of(context).maybePop(),
      topRight: KindPill(label: 'Only you', palette: _rose(c)),
      hero: Stacked([
        if (pregnant) _pregnant(context) else if (tracking) _ring(r),
        if (title != null && !pregnant) Txt.title(title, center: tracking),
        if (!pregnant) Txt.sub(HerCopy.lede(r), muted: true, center: tracking),
        if (stale) const OfflinePill(label: _staleLine),
        if (tracking && !pregnant)
          Wrapped([
            if (r.mode == HerMode.onPeriod) ...[
              CapsuleButton(label: HerCopy.ended, busy: _busy, onPressed: () => unawaited(_write(today, start: false))),
              CapsuleButton(
                label: HerCopy.endedEarlier,
                tone: CapsuleTone.white,
                onPressed: () => unawaited(_earlier(start: false)),
              ),
            ] else ...[
              CapsuleButton(
                label: r.mode == HerMode.waitingFirst ? HerCopy.firstCame : HerCopy.started,
                busy: _busy,
                onPressed: () => unawaited(_started(today)),
              ),
              if (r.mode != HerMode.waitingFirst)
                CapsuleButton(
                  label: HerCopy.startedEarlier,
                  tone: CapsuleTone.white,
                  onPressed: () => unawaited(_earlier(start: true)),
                ),
            ],
          ]),
        if (_undo != null) TextLink(label: HerCopy.undo, onPressed: () => unawaited(_undoIt())),
        if (_wrong case final w?) _wrongLine(context, w),
      ], gap: 10),
      sections: [
        Section(
          HerCopy.howsToday,
          child: Stacked([
            Wrapped([
              for (final f in Feeling.values)
                PzChip(f.label, on: feelings.contains(f), palette: _rose(c), onTap: () => unawaited(_feel(f))),
            ]),
            Txt.caption(HerCopy.private(teen: teen)),
          ], gap: 8),
        ),
        const SizedBox(height: 4),
        PorcelainCard(
          color: c.her,
          onTap: () => unawaited(_go('H7')),
          child: Stacked([
            Txt.label('Anonymous', color: c.herDeep, bold: true),
            Txt.row('Ask a woman doctor. Your name stays hidden.', color: c.herDeep),
          ], gap: 4),
        ),
        Section(
          'More for you',
          child: ListCard(
            children: [
              for (final p in tiles) _tile(p),
              ListRow(
                title: 'Your safe circle',
                subtitle: teen ? '1098, 181, 112 and 14416' : '181, 112 and 14416',
                onTap: () => unawaited(_go('H14')),
              ),
              ListRow(title: 'The period kit', subtitle: 'In a plain box, soon', onTap: () => unawaited(_go('H15'))),
            ],
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H3

/// H3: log today in a few taps (flow, cramps, what she used, an ovulation test when trying). Only she sees it. A cup
/// sets its 8-hour nudge on this phone, in private words.
class LiveHerLog extends StatefulWidget {
  const LiveHerLog({super.key});

  @override
  State<LiveHerLog> createState() => _LiveHerLogState();
}

class _LiveHerLogState extends State<LiveHerLog> with _HerReads {
  HerFlow? _flow;
  Pain? _pain;
  Product? _product;
  TestResult? _test;
  var _set = false;
  var _busy = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    if (h.more == null) {
      unawaited(read().whenComplete(_fill));
    } else {
      _fill();
    }
  }

  void _fill() {
    if (!mounted || _set) return;
    final l = h.more?.todayLog;
    setState(() {
      _set = true;
      _flow = l?.flow;
      _pain = l?.pain;
      _product = l?.product;
      _test = l?.test;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final today = _today(h);
    final word = await h.deep.logBody(today, flow: _flow, pain: _pain, product: _product, test: _test);
    if (!mounted) return;
    if (word != null) {
      setState(() {
        _busy = false;
        _wrong = _refusal(word);
      });
      return;
    }
    final was = h.more?.todayLog?.product == Product.cup;
    if (_product == Product.cup && !was) {
      await h.cup(clock.now().toUtc());
    } else if (_product != Product.cup) {
      await h.cup(null);
    }
    if (mounted) _done(context);
  }

  Widget _row<T>(String label, List<T> values, String Function(T) name, T? on, ValueChanged<T?> pick) {
    final pal = _rose(Porcelain.of(context).colors);
    return Stacked([
      Txt.label(label, muted: true),
      Wrapped([
        for (final v in values) PzChip(name(v), on: v == on, palette: pal, onTap: () => pick(v == on ? null : v)),
      ]),
    ], gap: 8);
  }

  @override
  Widget build(BuildContext context) {
    final teen = _teen(context, h);
    final trying = h.kept?.stage == HerStage.trying && !teen;
    return FlowStepScaffold(
      question: 'Your day, in a few taps',
      line: HerDeepCopy.logWhy,
      onBack: () => Navigator.of(context).maybePop(),
      body: Stacked([
        if (!_set && h.more == null && !failed) const _CardSkeleton(label: 'Reading today…'),
        if (failed && h.more == null) _CantReach(onRetry: () => unawaited(read().whenComplete(_fill))),
        _row('Flow', HerFlow.values, (v) => v.label, _flow, (v) => setState(() => _flow = v)),
        _row('Cramps', Pain.values, (v) => v.label, _pain, (v) => setState(() => _pain = v)),
        if (_pain == Pain.stopsDay)
          Pressable(
            onTap: () => unawaited(_open(context, 'H6')),
            child: Txt.sub('${HerDeepCopy.painStops} See the signs.', muted: true),
          ),
        _row('Using', Product.values, (v) => v.label, _product, (v) => setState(() => _product = v)),
        if (_product == Product.cup) const Txt.caption(HerDeepCopy.cupNudge),
        if (trying)
          _row('Ovulation test today', TestResult.values, (v) => v.label, _test, (v) => setState(() => _test = v)),
        if (_wrong case final w?) _wrongLine(context, w),
      ], gap: 16),
      action: dock(HerDeepCopy.saveToday, () => unawaited(_save()), busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H4

/// H4: her first period. "It's here. You've got this." What's happening and what she can use (a gynaecologist reviews
/// these words before release), who to tell, and when a doctor should know.
class LiveHerFirst extends StatelessWidget {
  const LiveHerFirst({super.key});

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ExcludeSemantics(
      child: BeadRing(count: 28, filled: 1, today: 0, strong: 1, size: 150, child: AMark(size: 44)),
    ),
    title: 'It’s here. You’ve got this.',
    line: HerDeepCopy.firstWhy,
    actions: [
      ListCard(
        children: [
          const ListRow(title: 'What’s happening', subtitle: HerDeepCopy.whatsHappeningText),
          for (final (name, line) in HerDeepCopy.products) ListRow(title: name, subtitle: line),
          ListRow(
            title: HerDeepCopy.whenDoctor,
            subtitle: HerDeepCopy.whenDoctorLine,
            onTap: () => unawaited(_open(context, 'H6')),
          ),
        ],
      ),
      CapsuleButton(
        label: HerDeepCopy.tellSomeoneYouTrust,
        onPressed: () => unawaited(_open(context, 'H5')),
        expand: true,
      ),
    ],
    onClose: () => _done(context),
  );
}

// --------------------------------------------------------------------------------------------------------- H5

/// H5: tell someone. A first draft in her words for the person she picks; she changes any word and sends it herself
/// (WhatsApp or a text). After a loss, one message so she doesn't have to repeat it.
class LiveHerTell extends StatefulWidget {
  const LiveHerTell({super.key});

  @override
  State<LiveHerTell> createState() => _LiveHerTellState();
}

class _LiveHerTellState extends State<LiveHerTell> {
  late final LiveHer _h = _herOf(context);
  late final bool _loss = _h.tellLoss;
  var _who = TellWho.mumma;
  late final _text = TextEditingController(text: tellDraft(_who, loss: _loss));

  @override
  void dispose() {
    _h.tellLoss = false;
    _text.dispose();
    super.dispose();
  }

  void _pick(TellWho w) {
    setState(() => _who = w);
    _text.text = tellDraft(w, loss: _loss);
  }

  void _send(Uri u) => unawaited(LiveWorld.read(context)!.save(OpenLink(u)));

  @override
  Widget build(BuildContext context) {
    final pal = _rose(Porcelain.of(context).colors);
    return FlowStepScaffold(
      question: _loss ? 'Tell someone for you' : 'Let’s tell someone',
      line: HerDeepCopy.tellWhy,
      onBack: () => Navigator.of(context).maybePop(),
      body: Stacked([
        Wrapped([for (final w in TellWho.values) PzChip(w.label, on: w == _who, palette: pal, onTap: () => _pick(w))]),
        PzInput(controller: _text, lines: 4, hint: HerDeepCopy.draftLabel),
        if (!_loss) ...[
          const Txt.label('Other ways to say it', muted: true),
          for (final t in tellOthers) Txt.sub(t, muted: true),
        ],
      ], gap: 12),
      action: dock2(
        HerDeepCopy.sendWhatsApp,
        () => _send(Uri.https('wa.me', '/', {'text': _text.text.trim()})),
        HerDeepCopy.sendText,
        () => _send(Uri(scheme: 'sms', queryParameters: {'body': _text.text.trim()})),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H6

/// H6: worth a doctor's look. The signs a gynaecologist should know about, in her words (a gynaecologist reviews the
/// list before release), a women's doctor, and 108 when it can't wait. It never names a condition.
class LiveHerWorth extends StatelessWidget {
  const LiveHerWorth({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final teen = _teen(context, _herOf(context));
    return DetailScaffold(
      title: 'Worth a doctor’s look',
      onBack: () => Navigator.of(context).maybePop(),
      hero: const Stacked([
        // a women's doctor: the long word broke mid-word at 200% on a small phone
        Txt.title('If any of these is you, a women’s doctor should know'),
        Txt.sub('None of them is your fault.', muted: true),
      ], gap: 6),
      sections: [
        ListCard(children: [for (final s in HerDeepCopy.signs) ListRow(title: s)]),
        const SizedBox(height: 12),
        CapsuleButton(label: HerDeepCopy.findWomen, onPressed: () => unawaited(_open(context, 'F3')), expand: true),
        if (teen) ...[const SizedBox(height: 8), const Txt.caption(HerDeepCopy.takeSomeone)],
        const SizedBox(height: 12),
        PorcelainCard(
          color: c.sosSoft,
          child: Stacked([
            Txt.row(HerDeepCopy.urgentQ, color: c.sos),
            CapsuleButton(label: HerDeepCopy.call108, icon: RisoGlyph.phone, onPressed: () => _call(context, '108')),
          ], gap: 10),
        ),
        const SizedBox(height: 10),
        const Txt.caption('It never names a condition. Only a doctor can tell you what’s going on.'),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H7

/// H7: ask a woman doctor anonymously. It needs verified women doctors who answer, so it says it switches on soon.
class LiveHerAsk extends StatelessWidget {
  const LiveHerAsk({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Ask a woman doctor',
    onBack: () => Navigator.of(context).maybePop(),
    hero: const Txt.sub('Your name stays hidden. You see exactly what she’ll see before it goes.', muted: true),
    sections: [
      const SoonCard(
        title: 'Asking anonymously switches on soon',
        line: 'It needs verified women doctors who answer. Until then, you can book one.',
      ),
      const SizedBox(height: 12),
      CapsuleButton(label: HerDeepCopy.findWomen, onPressed: () => unawaited(_open(context, 'F3')), expand: true),
    ],
  );
}

// --------------------------------------------------------------------------------------------------------- H8

/// H8: where she is right now. Each choice changes what her space shows; only the age-right ones under 18 (the server
/// says no to the rest too). "I lost my pregnancy" puts everything about pregnancy away at once, after asking.
class LiveHerWhere extends StatefulWidget {
  const LiveHerWhere({super.key});

  @override
  State<LiveHerWhere> createState() => _LiveHerWhereState();
}

class _LiveHerWhereState extends State<LiveHerWhere> {
  late final LiveHer _h = _herOf(context);
  late HerStage? _stage = _h.kept?.stage;
  var _busy = false;
  String? _wrong;

  Future<void> _save() async {
    final s = _stage ?? (_teen(context, _h) ? HerStage.firstPeriodWaiting : HerStage.periods);
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final word = await _h.deep.setStage(s);
    if (!mounted) return;
    if (word == null) {
      _h.onChanged?.call();
      _done(context);
    } else {
      setState(() {
        _busy = false;
        _wrong = _refusal(word);
      });
    }
  }

  Future<void> _lost() async {
    final yes = await _sure(
      context,
      title: 'We’re so sorry',
      line: HerDeepCopy.lostConfirmWhy,
      yes: HerDeepCopy.lostConfirm,
    );
    if (!yes || !mounted) return;
    final word = await _h.deep.lostPregnancy();
    if (!mounted) return;
    if (word == null) {
      _h.onChanged?.call();
      GoRouter.of(context).replace('/s/H11');
    } else {
      setState(() => _wrong = _refusal(word));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final teen = _teen(context, _h);
    final gentle = _h.more?.gentle ?? false;
    return FlowStepScaffold(
      question: 'Where are you right now?',
      line: HerDeepCopy.whereWhy,
      onBack: () => Navigator.of(context).maybePop(),
      body: Stacked([
        ListCard(
          children: [
            for (final s in HerStage.forAge(teen: teen))
              ListRow(
                title: s.label,
                subtitle: HerDeepCopy.lines[s],
                onTap: () => setState(() => _stage = s),
                chevron: false,
                trailing: s == _stage ? RisoIcon(RisoGlyph.check, size: 22, color: c.herDeep, printed: false) : null,
              ),
          ],
        ),
        if (!teen && !gentle)
          Center(
            child: TextLink(label: HerDeepCopy.lostPregnancy, onPressed: () => unawaited(_lost())),
          ),
        if (_wrong case final w?) _wrongLine(context, w),
      ], gap: 12),
      action: dock('Done', () => unawaited(_save()), busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- H9

/// H9: her likely fertile days, a guess from her own cycles (two at least), always said as a guess and never as birth
/// control; only when she opens it, never for a teen.
class LiveHerFertile extends StatelessWidget {
  const LiveHerFertile({super.key});

  @override
  Widget build(BuildContext context) {
    final h = _herOf(context);
    final teen = _teen(context, h);
    if (teen) return const _ForLater('Your likely fertile days');
    final c = Porcelain.of(context).colors;
    final data = h.kept;
    final r = data == null ? null : HerRhythm.of(data);
    final f = r == null ? null : fertileDays(r, teen: false);
    return DetailScaffold(
      title: 'Your likely fertile days',
      onBack: () => Navigator.of(context).maybePop(),
      hero: f == null || r == null
          ? const Txt.sub(HerDeepCopy.tryingNeedsMore, muted: true)
          : Semantics(
              label: '${HerDeepCopy.tryingDays(f.from, f.to)}. ${HerDeepCopy.tryingRange(f.cycles)}',
              child: Center(
                child: BeadRing(
                  count: r.petals,
                  filled: (r.day ?? 0).clamp(0, r.petals),
                  today: r.todayPetal,
                  size: 210,
                  marks: {for (var d = f.from; d <= f.to; d++) d - 1: c.lilacPrint},
                  child: ExcludeSemantics(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Txt.title('Days ${f.from} to ${f.to}', center: true),
                          const Txt.label('a guess', muted: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
      sections: [
        if (f != null) ...[
          Txt(HerDeepCopy.tryingRange(f.cycles)),
          if (r?.day case final d?) ...[const SizedBox(height: 6), Txt.sub(HerDeepCopy.todayIs(d), muted: true)],
          const SizedBox(height: 12),
        ],
        const Txt.caption(HerDeepCopy.tryingDoctor),
        const SizedBox(height: 12),
        CapsuleButton(label: HerDeepCopy.findWomen, onPressed: () => unawaited(_open(context, 'F3')), expand: true),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- H10

/// H10: after the birth, about her. Her week since the baby came, how she's doing in a tap, and someone to talk to any
/// hour (Tele-MANAS 14416, 112), always one tap away.
class LiveHerAfter extends StatefulWidget {
  const LiveHerAfter({super.key});

  @override
  State<LiveHerAfter> createState() => _LiveHerAfterState();
}

class _LiveHerAfterState extends State<LiveHerAfter> with _HerReads {
  AfterMood? _mood;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    if (h.more == null) unawaited(read());
  }

  Future<void> _born() async {
    final today = _today(h);
    final life = h.more?.life ?? const HerLife();
    final d = await _pickDay(
      context,
      title: HerDeepCopy.bornAsk,
      first: today.subtract(const Duration(days: 365)),
      count: 366,
      initial: life.bornOn ?? today,
    );
    if (d == null || !mounted) return;
    final word = await h.deep.setLife(dueOn: life.dueOn, bornOn: d);
    if (!mounted) return;
    if (word == null) {
      await read();
    } else {
      setState(() => _wrong = _refusal(word));
    }
  }

  Future<void> _feel(AfterMood m) async {
    final was = _mood;
    setState(() {
      _mood = m;
      _wrong = null;
    });
    final word = await h.deep.afterMood(m);
    if (!mounted) return;
    if (word != null) {
      setState(() {
        _mood = was;
        _wrong = _refusal(word);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_teen(context, h)) return const _ForLater('After the birth');
    final c = Porcelain.of(context).colors;
    final today = _today(h);
    final born = h.more?.life.bornOn;
    final since = born == null ? null : daysBetween(born, today);
    final latest = _mood ?? h.more?.logs.values.where((l) => l.afterMood != null).lastOrNull?.afterMood;
    return DetailScaffold(
      title: 'After the birth',
      onBack: () => Navigator.of(context).maybePop(),
      hero: Stacked([
        if (born == null || since == null || since < 0) ...[
          const Txt.title('You matter too'),
          const Txt.sub('Tell us the day your baby arrived, and this part follows your weeks.', muted: true),
          CapsuleButton(label: HerDeepCopy.bornAsk, onPressed: () => unawaited(_born()), expand: true),
        ] else ...[
          Txt.title('Week ${since ~/ 7 + 1}'),
          Semantics(
            label: 'Week ${since ~/ 7 + 1} since your baby arrived',
            child: ExcludeSemantics(
              child: BeadLine(count: 12, filled: (since ~/ 7 + 1).clamp(0, 12), today: since ~/ 7, fill: c.her),
            ),
          ),
          Txt.sub(HerDeepCopy.sinceBaby(since), muted: true),
        ],
        if (_wrong case final w?) _wrongLine(context, w),
      ], gap: 8),
      sections: [
        Section(
          'How are you, really?',
          child: Stacked([
            Wrapped([
              for (final m in AfterMood.values)
                PzChip(m.label, on: m == latest, palette: _rose(c), onTap: () => unawaited(_feel(m))),
            ]),
            if (latest != null)
              Txt.sub(switch (latest) {
                AfterMood.okay => HerDeepCopy.moodOkay,
                AfterMood.upDown => HerDeepCopy.moodUpDown,
                _ => HerDeepCopy.moodCare,
              }, muted: true),
          ], gap: 8),
        ),
        const SizedBox(height: 8),
        PorcelainCard(
          color: c.her,
          child: Stacked([
            Txt.row(
              latest?.needsCare ?? false ? 'You don’t have to carry this alone.' : HerDeepCopy.crisis,
              color: c.herDeep,
            ),
            Txt.sub('Tele-MANAS listens, any time, free.', color: c.herDeep),
            Wrapped([
              CapsuleButton(
                label: HerDeepCopy.callTeleManas,
                icon: RisoGlyph.phone,
                onPressed: () => _call(context, '14416'),
              ),
              CapsuleButton(
                label: HerDeepCopy.call112,
                tone: CapsuleTone.white,
                onPressed: () => _call(context, '112'),
              ),
            ]),
          ], gap: 8),
        ),
        const SizedBox(height: 10),
        ListCard(
          children: [
            kindRow(
              HerDeepCopy.checkUp,
              sub: HerDeepCopy.checkUpLine,
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              onTap: () => unawaited(_open(context, 'F3')),
            ),
          ],
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- H11

/// H11: gentle days after a loss. Everything about pregnancy is put away in her space; someone to talk to now, one
/// message so she doesn't have to repeat it, and her doctor when she's ready.
class LiveHerGentle extends StatelessWidget {
  const LiveHerGentle({super.key});

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'We’re here',
    children: [
      const PorcelainCard(
        child: Stacked([Txt.title('We’re so sorry.'), Txt.sub(HerDeepCopy.lossWhy, muted: true)], gap: 6),
      ),
      const SizedBox(height: 14),
      ListCard(
        children: [
          ListRow(
            title: HerDeepCopy.talkNow,
            subtitle: HerDeepCopy.talkNowLine,
            leading: const RisoIcon(RisoGlyph.phone, size: 28),
            onTap: () => _call(context, '14416'),
          ),
          ListRow(
            title: HerDeepCopy.tellForMe,
            subtitle: HerDeepCopy.tellForMeLine,
            leading: const RisoIcon(RisoGlyph.chat, size: 28),
            onTap: () {
              _herOf(context).tellLoss = true;
              unawaited(_open(context, 'H5'));
            },
          ),
          ListRow(
            title: HerDeepCopy.yourDoctor,
            subtitle: HerDeepCopy.yourDoctorLine,
            leading: const RisoIcon(RisoGlyph.care, size: 28),
            onTap: () => unawaited(_open(context, 'F3')),
          ),
        ],
      ),
      const SizedBox(height: 10),
      const Txt.caption('Your space speaks gently for the next 60 days.'),
    ],
  );
}

// -------------------------------------------------------------------------------------------------------- H12

/// One change's week as seven dots, each as strong as she said (none, a little, a lot; a ring when not said).
class _WeekDots extends StatelessWidget {
  const _WeekDots(this.label, this.week);

  final String label;
  final List<int?> week;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: HerDeepCopy.weekSemantics(label, week),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (final v in week)
              Container(
                margin: const EdgeInsets.only(right: 8),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: v == null ? null : (v == 0 ? c.her : (v == 1 ? c.herDeep.withValues(alpha: .55) : c.herDeep)),
                  border: v == null ? Border.all(color: c.hairlineStrong, width: 1.5) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// H12: her changes, written down. Four taps a day, the week as dots, her last cycles as logged; a page to take to
/// her doctor (H12-sum). Every woman's change is different: her doctor reads the pattern.
class LiveHerChanges extends StatefulWidget {
  const LiveHerChanges({super.key});

  @override
  State<LiveHerChanges> createState() => _LiveHerChangesState();
}

class _LiveHerChangesState extends State<LiveHerChanges> with _HerReads {
  Map<Change, int>? _levels;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    if (h.more == null) unawaited(read());
  }

  Future<void> _set(Change ch, int level) async {
    final was = _levels ?? h.more?.todayLog?.change ?? const {};
    final next = {...was, ch: level};
    setState(() {
      _levels = next;
      _wrong = null;
    });
    final word = await h.deep.logChange(_today(h), next);
    if (!mounted) return;
    if (word == null) {
      unawaited(read());
    } else {
      setState(() {
        _levels = was;
        _wrong = _refusal(word);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_teen(context, h)) return const _ForLater('Your changes');
    final c = Porcelain.of(context).colors;
    final today = _today(h);
    final logs = h.more?.logs ?? const <DateTime, HerLog>{};
    final levels = _levels ?? h.more?.todayLog?.change ?? const {};
    final cycles = lastCycles(h.kept?.periods ?? const []);
    return DetailScaffold(
      title: 'Your changes',
      onBack: () => Navigator.of(context).maybePop(),
      hero: Stacked([
        const Txt.title('Today'),
        const Txt.sub('Four taps a day, only what you choose to log.', muted: true),
        if (stale) const OfflinePill(label: _staleLine),
        if (_wrong case final w?) _wrongLine(context, w),
      ], gap: 4),
      sections: [
        ListCard(
          children: [
            for (final ch in Change.values)
              ListRow(
                title: ch.label,
                chevron: false,
                below: Stacked([
                  Wrapped([
                    for (var i = 0; i < Change.levels.length; i++)
                      PzChip(
                        Change.levels[i],
                        on: levels[ch] == i,
                        palette: _rose(c),
                        onTap: () => unawaited(_set(ch, i)),
                      ),
                  ]),
                  _WeekDots(ch.label, weekOf(logs, ch, today)),
                ], gap: 8),
              ),
          ],
        ),
        Section(
          'Your last cycles',
          child: Txt.sub(
            cycles.isEmpty ? HerDeepCopy.noCycles : cycles.map(HerDeepCopy.cycleDays).join(', '),
            muted: cycles.isEmpty,
          ),
        ),
        const SizedBox(height: 12),
        CapsuleButton(
          label: 'Take this to a doctor',
          onPressed: () => unawaited(_open(context, 'H12-sum')),
          expand: true,
        ),
      ],
    );
  }
}

/// What H12-sum counts from her own logs over the last [days] days: for each change, the days she said it at all; her
/// periods logged and the gaps between them. Only what she logged.
({Map<Change, int> days, List<int> gaps, int periods}) herSummary(
  Map<DateTime, HerLog> logs,
  List<HerPeriod> periods,
  DateTime today, {
  int days = 90,
}) {
  final from = today.subtract(Duration(days: days - 1));
  final inRange = [
    for (final l in logs.values)
      if (!l.day.isBefore(from) && !l.day.isAfter(today)) l,
  ];
  final counts = {for (final ch in Change.values) ch: inRange.where((l) => (l.change[ch] ?? 0) > 0).length};
  final recent = [
    for (final p in periods)
      if (!p.start.isBefore(from) && !p.start.isAfter(today)) p,
  ];
  return (
    days: counts,
    gaps: [for (var i = 1; i < recent.length; i++) daysBetween(recent[i - 1].start, recent[i].start)],
    periods: recent.length,
  );
}

String _ofNinety(int n) => n == 1 ? '1 day of 90' : '$n days of 90';

/// H12-sum as a PDF she makes on her phone for her doctor: her own logs, the last 90 days, counted, and nothing of ours
/// about what it means. The file's name says only "for my doctor", never what's in it (PDF-06).
PaperDoc herSummaryDoc(
  ({Map<Change, int> days, List<int> gaps, int periods}) s, {
  required String span,
  required String period,
  String who = '',
  DateTime? now,
}) {
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'For my doctor',
    tone: PaperTone.her,
    issuer: who.trim().isEmpty ? 'From my own logs' : who.trim(),
    issuerLines: ['From my own logs in ApneDoctors, $span (90 days)'],
    blocks: [
      const PaperHeading('Days I logged each, of the last 90'),
      for (final ch in Change.values) PaperSum(ch.label, _ofNinety(s.days[ch]!)),
      const PaperHeading('Periods'),
      PaperSum('Periods logged', period),
    ],
    small: const ['Only what I logged. No words of ApneDoctors about what it means.'],
    madeAt: made,
    fileName: paperFileName(['for my doctor'], made),
    title: 'For my doctor',
  );
}

/// H12-sum: one page for her doctor, from her own logs, the last 90 days. No words of ours about what it means.
class LiveHerForDoctor extends StatelessWidget {
  const LiveHerForDoctor({super.key});

  @override
  Widget build(BuildContext context) {
    final h = _herOf(context);
    if (_teen(context, h)) return const _ForLater('For your doctor');
    final c = Porcelain.of(context).colors;
    final today = _today(h);
    final from = today.subtract(const Duration(days: 89));
    final s = herSummary(h.more?.logs ?? const {}, h.kept?.periods ?? const [], today);
    final span = '${_months[from.month - 1]} ${from.year} to ${_months[today.month - 1]} ${today.year}';
    final period = s.periods == 0
        ? 'none logged'
        : s.gaps.isEmpty
        ? '${s.periods}'
        : '${s.periods} · ${s.gaps.map((g) => '$g').join(' and ')} days between starts';
    // side by side at normal text; at large text the value goes under its name, never squeezed beside it
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    Widget line(String a, String b) => large
        ? Stacked([Txt.sub(a, muted: true), Txt.sub(b, bold: true, tabular: true)], gap: 2)
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Txt.sub(a)),
              const SizedBox(width: 12),
              Flexible(child: Txt.sub(b, bold: true, tabular: true)),
            ],
          );
    final text = [
      'From my own logs in ApneDoctors, $span (90 days):',
      for (final ch in Change.values) '${ch.label}: ${_ofNinety(s.days[ch]!)}',
      'Periods logged: $period',
    ].join('\n');
    return DetailScaffold(
      title: 'For your doctor',
      onBack: () => Navigator.of(context).maybePop(),
      hero: Stacked([
        Txt.caption('From your own logs, $span'),
        Container(height: 1, color: c.hairline),
        for (final ch in Change.values) line(ch.label, _ofNinety(s.days[ch]!)),
        line('Periods logged', period),
        Container(height: 1, color: c.hairline),
        const Txt.caption('Only what you logged. No words of ours about what it means.'),
      ], gap: 10),
      sections: [
        dock2(
          PaperWords.shareAsPdf,
          () => unawaited(
            LiveWorld.read(context)!
                .save(SharePdf(herSummaryDoc(s, span: span, period: period, who: LiveWorld.read(context)!.me.full))),
          ),
          'Share as text',
          () => unawaited(LiveWorld.read(context)!.save(ShareText(text))),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- H13

/// H13: yours, only yours. Where her space lives and who can see it, in true words; "Help make ApneDoctors better"
/// (her name taken off) only when she turns it on, the same switch as in her rules; and delete it all, after asking.
class LiveHerYours extends StatefulWidget {
  const LiveHerYours({super.key});

  @override
  State<LiveHerYours> createState() => _LiveHerYoursState();
}

class _LiveHerYoursState extends State<LiveHerYours> {
  late final LiveHer _h = _herOf(context);
  var _busy = false;
  String? _line;
  var _bad = false;

  @override
  void initState() {
    super.initState();
    if (_h.improve == null) unawaited(_readUse());
  }

  Future<void> _readUse() async {
    final y = await _soft(_h.you.load());
    if (!mounted || y == null) return;
    setState(() => _h.improve = y.improve);
  }

  Future<void> _use(bool on) async {
    if (_busy) return;
    final was = _h.improve ?? false;
    setState(() {
      _busy = true;
      _h.improve = on;
      _line = null;
    });
    final r = await _h.you.setUse('improve', on);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != YouSave.saved) {
        _h.improve = was;
        _bad = true;
        _line = r == YouSave.parentFirst ? 'Your parent says yes to this first.' : HerDeepCopy.notSaved;
      }
    });
  }

  Future<void> _delete() async {
    final yes = await _sure(context, title: 'Delete it all?', line: HerDeepCopy.deleteWhy, yes: HerDeepCopy.deleteYes);
    if (!yes || !mounted) return;
    final word = await _h.deep.clearAll();
    if (!mounted) return;
    if (word == null) {
      await _h.cup(null);
      final data = await _soft(_h.service.load());
      final more = await _soft(_h.deep.more());
      if (!mounted) return;
      setState(() {
        if (data != null) _h.kept = data;
        if (more != null) _h.more = more;
        _bad = false;
        _line = HerDeepCopy.deleted;
      });
      _h.onChanged?.call();
    } else {
      setState(() {
        _bad = true;
        _line = _refusal(word);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final teen = _teen(context, _h);
    return DetailScaffold(
      title: 'Yours, only yours',
      onBack: () => Navigator.of(context).maybePop(),
      hero: const Txt.sub('Where your space lives, and who can see it.', muted: true),
      sections: [
        ListCard(
          children: [
            ListRow(
              title: 'Private, in your account',
              subtitle: 'Only you can open it. It’s there on a new phone too.',
              leading: RisoIcon(RisoGlyph.lock, size: 28, color: c.herDeep),
            ),
            ListRow(
              title: 'Never in your fam view',
              subtitle: teen ? 'Not your parent either, not anyone who acts for you' : 'Not anyone who acts for you',
              leading: const RisoIcon(RisoGlyph.fam, size: 28),
            ),
            const ListRow(
              title: 'Never sold, never for ads',
              subtitle: 'Not now, not ever',
              leading: RisoIcon(RisoGlyph.records, size: 28),
            ),
            const ListRow(
              title: 'Your assistant doesn’t read it',
              subtitle: 'If that ever changes, it asks you first',
              leading: RisoIcon(RisoGlyph.chat, size: 28),
            ),
            const ListRow(
              title: 'Quiet on the lock screen',
              subtitle: 'Its reminders say “A note for you.”, nothing more',
              leading: RisoIcon(RisoGlyph.bell, size: 28),
            ),
          ],
        ),
        const SizedBox(height: 12),
        PorcelainCard(
          child: ToggleRow(
            ConsentCopy.improve,
            subtitle:
                'Your logs with your name taken off. Off unless you turn it on. The same switch as in your rules.',
            on: _h.improve ?? false,
            onChanged: _h.improve == null ? null : (on) => unawaited(_use(on)),
          ),
        ),
        const SizedBox(height: 12),
        PorcelainCard(
          child: Pressable(
            onTap: () => unawaited(_delete()),
            child: Stacked([
              Txt.row(HerDeepCopy.deleteAll, color: c.errorDeep),
              const Txt.sub(HerDeepCopy.deleteWhy, muted: true),
            ], gap: 2),
          ),
        ),
        if (_line case final l?) ...[
          const SizedBox(height: 10),
          _bad ? _wrongLine(context, l) : Semantics(liveRegion: true, child: Txt.sub(l, muted: true)),
        ],
        const SizedBox(height: 10),
        const Txt.caption('Locking your space with your face or fingerprint switches on soon.'),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- H14

/// H14: her safe circle. Free calls, day or night, one tap each (Childline first under 18).
class LiveHerCircle extends StatelessWidget {
  const LiveHerCircle({super.key});

  @override
  Widget build(BuildContext context) {
    final teen = _teen(context, _herOf(context));
    return DetailScaffold(
      title: 'Your safe circle',
      onBack: () => Navigator.of(context).maybePop(),
      hero: const Txt.sub(HerCopy.safeWhy, muted: true),
      sections: [
        ListCard(
          children: [
            for (final l in Helpline.circle(teen: teen))
              ListRow(
                title: '${l.name} · ${l.number}',
                subtitle: l.why,
                leading: const RisoIcon(RisoGlyph.phone, size: 28),
                onTap: () => _call(context, l.number),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Txt.caption('Your own people, with an “I need you” message you send yourself, switch on soon.'),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- H15

/// H15: the period kit in a plain box. It needs a pharmacy partner and payments, so it says it switches on soon.
class LiveHerKit extends StatelessWidget {
  const LiveHerKit({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'The period kit',
    onBack: () => Navigator.of(context).maybePop(),
    hero: const Row(
      children: [
        RisoIcon(RisoGlyph.lock, size: 28),
        SizedBox(width: 12),
        Expanded(child: Txt.sub('A plain box with a neutral name. The order will live here only, not in Care.')),
      ],
    ),
    sections: const [
      SoonCard(
        title: 'Plain-box delivery switches on soon',
        line: 'It needs a pharmacy partner who sends plain boxes, and payments.',
      ),
    ],
  );
}
