import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show Department;
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../her/her_deep.dart' show HerDeepCopy;
import '../mind/mind_screens.dart' show MindPart;
import '../parent/parent.dart' show openerProvider;
import 'space.dart';
import 'space_home.dart';

/// His space (indigo) and your space (haldi) share one home: the section's colours.
({Color dot, Color wash, Color ink}) spaceTone(SpaceKind? k) => k == SpaceKind.his
    ? (dot: AdColors.indigo, wash: AdColors.avatarIndigo, ink: AdColors.cardIndigo)
    : (dot: AdColors.haldi, wash: AdColors.cream, ink: AdColors.ink);

enum _Sheet { none, clear, hadOne }

/// HM-01: his space (or your space). His week, today's three taps, a door to Apne Mind when his head is full, the
/// parts for him, and yours only yours.
class SpaceHomeScreen extends ConsumerStatefulWidget {
  const SpaceHomeScreen({super.key, this.onBack, this.onQuit, this.onMind, this.onFind});
  final VoidCallback? onBack;
  final VoidCallback? onQuit;
  final ValueChanged<MindPart>? onMind;
  final ValueChanged<Department?>? onFind;

  @override
  ConsumerState<SpaceHomeScreen> createState() => _SpaceHomeScreenState();
}

class _SpaceHomeScreenState extends ConsumerState<SpaceHomeScreen> {
  SpaceHome? _home;
  bool _failed = false;
  bool _busy = false;
  String? _bad;
  String? _good;
  _Sheet _sheet = _Sheet.none;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final h = await ref.read(spaceHomeServiceProvider).home();
    if (mounted) {
      setState(() {
        _home = h;
        _failed = h == null;
      });
    }
  }

  Future<void> _log({SleepWord? sleep, StressWord? stress, MovedWord? moved}) async {
    final h = _home!;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _bad = null;
      _good = null;
      // shown at once; the server's answer follows
      _home = SpaceHome(
        today: h.today,
        kind: h.kind,
        topics: h.topics,
        teen: h.teen,
        quit: h.quit,
        days: {
          ...h.days,
          h.today: SpaceDay(day: h.today, sleep: sleep, stress: stress, moved: moved),
        },
      );
    });
    final word = await ref.read(spaceHomeServiceProvider).logDay(h.today, sleep: sleep, stress: stress, moved: moved);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : SpaceHomeCopy.notSaved;
      _good = word == null ? SpaceHomeCopy.saved : null;
    });
    await _load();
  }

  Future<void> _clear() async {
    setState(() => _sheet = _Sheet.none);
    final word = await ref.read(spaceHomeServiceProvider).clear();
    if (!mounted) return;
    setState(() {
      _bad = word == null ? null : SpaceHomeCopy.notSaved;
      _good = word == null ? SpaceHomeCopy.cleared : null;
    });
    await _load();
  }

  void _call(String n) => ref.read(openerProvider)(Uri(scheme: 'tel', path: n));

  @override
  Widget build(BuildContext context) {
    final h = _home;
    final tone = spaceTone(h?.kind);
    return CarePage(
      label: SpaceHomeCopy.label(h?.kind ?? SpaceKind.his),
      labelColor: tone.ink,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      overlay: _sheet == _Sheet.clear
          ? CareSheet(
              title: SpaceHomeCopy.clearTitle,
              onClose: () => setState(() => _sheet = _Sheet.none),
              children: [
                const SizedBox(height: 8),
                Text(SpaceHomeCopy.clearWhy, style: KpType.why),
                const SizedBox(height: 18),
                PrimaryButton(label: SpaceHomeCopy.clearYes, onPressed: _clear),
                Center(
                  child: CareQuiet(label: SpaceHomeCopy.notNow, onTap: () => setState(() => _sheet = _Sheet.none)),
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(SpaceHomeCopy.title, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          Text(SpaceHomeCopy.why, style: KpType.why),
          const SizedBox(height: 20),
          if (h == null)
            _failed
                ? CareRetry(text: SpaceHomeCopy.couldNotLoad, onRetry: _load, retryLabel: SpaceHomeCopy.tryAgain)
                : const CareSkeleton(cards: 3)
          else
            ..._body(h, tone),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _body(SpaceHome h, ({Color dot, Color wash, Color ink}) tone) {
    final t = h.todays;
    final headFull = t?.stress == StressWord.aLot || t?.sleep == SleepWord.rough;
    Widget group(String label, List<String> words, int? on, void Function(int i) tap) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: KpType.rowTitle),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, w) in words.indexed)
              CareChip(label: w, on: on == i, semantics: '$label: $w', onTap: _busy ? null : () => tap(i)),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );

    // the parts for him, those his topics ask for first
    final parts = <(AdGlyph, String, String, VoidCallback?)>[
      if (h.topics.contains(SpaceTopic.mind))
        (AdGlyph.spiral, SpaceHomeCopy.mindTile, SpaceHomeCopy.mindTileLine, () => widget.onMind?.call(MindPart.home)),
      if (h.topics.contains(SpaceTopic.periods) || h.topics.contains(SpaceTopic.pregnancy))
        (
          AdGlyph.stethoscope,
          SpaceHomeCopy.womenTile,
          SpaceHomeCopy.womenTileLine,
          () => widget.onFind?.call(Department.women),
        ),
      (
        AdGlyph.calendar,
        SpaceHomeCopy.quitTile,
        h.quit == null ? SpaceHomeCopy.quitTileLine : SpaceHomeCopy.quitTileDays(quitStatus(h.quit!, h.today)),
        widget.onQuit,
      ),
      if (!h.topics.contains(SpaceTopic.mind))
        (AdGlyph.spiral, SpaceHomeCopy.mindTile, SpaceHomeCopy.mindTileLine, () => widget.onMind?.call(MindPart.home)),
      (AdGlyph.stethoscope, SpaceHomeCopy.doctorTile, SpaceHomeCopy.doctorTileLine, () => widget.onFind?.call(null)),
    ];

    return [
      const CareLabel(SpaceHomeCopy.weekLabel),
      const SizedBox(height: 10),
      CareCard(
        child: _Week(home: h, dot: tone.dot),
      ),
      const SizedBox(height: 8),
      Text(SpaceHomeCopy.weekKey, style: KpType.help),
      const SizedBox(height: 22),
      const CareLabel(SpaceHomeCopy.todayLabel),
      const SizedBox(height: 12),
      group(
        SpaceHomeCopy.sleep,
        [for (final w in SleepWord.values) w.label],
        t?.sleep?.index,
        (i) => _log(
          sleep: t?.sleep == SleepWord.values[i] ? null : SleepWord.values[i],
          stress: t?.stress,
          moved: t?.moved,
        ),
      ),
      group(
        SpaceHomeCopy.stress,
        [for (final w in StressWord.values) w.label],
        t?.stress?.index,
        (i) => _log(
          sleep: t?.sleep,
          stress: t?.stress == StressWord.values[i] ? null : StressWord.values[i],
          moved: t?.moved,
        ),
      ),
      group(
        SpaceHomeCopy.moved,
        [for (final w in MovedWord.values) w.label],
        t?.moved?.index,
        (i) => _log(
          sleep: t?.sleep,
          stress: t?.stress,
          moved: t?.moved == MovedWord.values[i] ? null : MovedWord.values[i],
        ),
      ),
      if (_bad != null) Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
      if (_good != null) CareGood(_good!),
      if (headFull) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: BoxDecoration(color: tone.wash, borderRadius: const BorderRadius.all(Radius.circular(18))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SpaceHomeCopy.headFull, style: KpType.help.copyWith(color: AdColors.ink)),
              Wrap(
                spacing: 18,
                children: [
                  CareQuiet(
                    label: SpaceHomeCopy.slowMinute,
                    color: tone.ink,
                    onTap: () => widget.onMind?.call(MindPart.breathe),
                  ),
                  CareQuiet(
                    label: SpaceHomeCopy.talk,
                    color: tone.ink,
                    onTap: () => widget.onMind?.call(MindPart.talk),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 22),
      const CareLabel(SpaceHomeCopy.moreLabel),
      const SizedBox(height: 10),
      for (final (glyph, title, line, onTap) in parts) ...[
        CareCard(
          label: '$title. $line',
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: CareRow(glyph: glyph, title: title, line: line, chevron: true, wash: tone.wash, ink: tone.ink),
        ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 12),
      const CareLabel(SpaceHomeCopy.privateLabel),
      const SizedBox(height: 10),
      CareCard(
        child: Column(
          children: [
            for (final (i, (glyph, line)) in [
              (AdGlyph.shield, SpaceHomeCopy.promises[0]),
              (AdGlyph.family, SpaceHomeCopy.promises[1]),
              (AdGlyph.sparkle, SpaceHomeCopy.promises[2]),
            ].indexed)
              CareFact(glyph: glyph, title: line, last: i == 2),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 18,
        children: [
          CareQuiet(label: 'Tele-MANAS 14416', color: tone.ink, onTap: () => _call('14416')),
          CareQuiet(label: 'Emergency 112', color: tone.ink, onTap: () => _call('112')),
        ],
      ),
      CareQuiet(label: SpaceHomeCopy.clear, color: AdColors.muted, onTap: () => setState(() => _sheet = _Sheet.clear)),
    ];
  }
}

/// His week: three rows of seven dots (sleep, stress, moved). Full: rested, calm, moved. Half: in between. Faint:
/// a rough night or a lot of stress. A ring: not said. His own taps, never a score.
class _Week extends StatelessWidget {
  const _Week({required this.home, required this.dot});
  final SpaceHome home;
  final Color dot;

  static int? sleepLevel(SleepWord? w) => switch (w) {
    null => null,
    SleepWord.rested => 2,
    SleepWord.okay => 1,
    SleepWord.rough => 0,
  };
  static int? stressLevel(StressWord? w) => switch (w) {
    null => null,
    StressWord.calm => 2,
    StressWord.some => 1,
    StressWord.aLot => 0,
  };
  static int? movedLevel(MovedWord? w) => switch (w) {
    null => null,
    MovedWord.rest => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final week = home.week;
    Widget row(String label, List<int?> levels, List<String?> words) => Semantics(
      label: SpaceHomeCopy.weekSemantics(label, words),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(label, style: KpType.help.copyWith(color: AdColors.ink)),
            ),
            for (final l in levels)
              Expanded(
                child: Center(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: switch (l) {
                        null => AdColors.whiteClear,
                        0 => AdColors.line,
                        1 => dot.withValues(alpha: .45),
                        _ => dot,
                      },
                      border: l == null ? Border.all(color: AdColors.line, width: 1.5) : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                const SizedBox(width: 74),
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Text(
                      letters[home.today.subtract(Duration(days: 6 - i)).weekday - 1],
                      textAlign: TextAlign.center,
                      style: KpType.help.copyWith(fontWeight: i == 6 ? FontWeight.w700 : null),
                    ),
                  ),
              ],
            ),
          ),
          row(
            SpaceHomeCopy.sleep,
            [for (final d in week) sleepLevel(d?.sleep)],
            [for (final d in week) d?.sleep?.label.toLowerCase()],
          ),
          row(
            SpaceHomeCopy.stress,
            [for (final d in week) stressLevel(d?.stress)],
            [for (final d in week) d?.stress?.label.toLowerCase()],
          ),
          row(
            SpaceHomeCopy.moved,
            [for (final d in week) movedLevel(d?.moved)],
            [for (final d in week) d?.moved?.label.toLowerCase()],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// HM-04, HM-05 quitting

class QuitScreen extends ConsumerStatefulWidget {
  const QuitScreen({super.key, this.onBack, this.onBreathe});
  final VoidCallback? onBack;
  final VoidCallback? onBreathe;

  @override
  ConsumerState<QuitScreen> createState() => _QuitScreenState();
}

class _QuitScreenState extends ConsumerState<QuitScreen> {
  SpaceHome? _home;
  bool _failed = false;
  bool _busy = false;
  bool _editing = false;
  String? _bad;
  String? _good;
  _Sheet _sheet = _Sheet.none;
  Set<QuitUse> _uses = {};
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final h = await ref.read(spaceHomeServiceProvider).home();
    if (!mounted) return;
    setState(() {
      _home = h;
      _failed = h == null;
      if (h?.quit != null && !_editing) {
        _uses = {...h!.quit!.uses};
        _day = h.quit!.quitOn;
      }
    });
  }

  Future<bool> _write(Future<String?> Function() w, String good) async {
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _bad = null;
      _good = null;
    });
    final word = await w();
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _bad = word == null ? null : SpaceHomeCopy.notSaved;
      _good = word == null ? good : null;
    });
    if (word == null) await _load();
    return word == null;
  }

  Future<void> _save() async {
    final h = _home!;
    if (await _write(() => ref.read(spaceHomeServiceProvider).setQuit(_uses, _day ?? h.today), SpaceHomeCopy.saved)) {
      setState(() => _editing = false);
    }
  }

  Future<void> _again() async {
    setState(() => _sheet = _Sheet.none);
    await _write(() => ref.read(spaceHomeServiceProvider).quitAgain(), SpaceHomeCopy.startedAgain);
  }

  @override
  Widget build(BuildContext context) {
    final h = _home;
    final tone = spaceTone(h?.kind);
    final plan = h?.quit;
    final asking = h != null && (plan == null || _editing);
    return CarePage(
      label: SpaceHomeCopy.label(h?.kind ?? SpaceKind.his),
      labelColor: tone.ink,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: asking
          ? PrimaryButton(
              label: SpaceHomeCopy.quitSave,
              loading: _busy,
              onPressed: _uses.isEmpty || _busy ? null : _save,
            )
          : null,
      overlay: _sheet == _Sheet.hadOne
          ? CareSheet(
              title: SpaceHomeCopy.hadOneTitle,
              onClose: () => setState(() => _sheet = _Sheet.none),
              children: [
                const SizedBox(height: 8),
                Text(SpaceHomeCopy.hadOneWhy, style: KpType.why),
                const SizedBox(height: 18),
                PrimaryButton(label: SpaceHomeCopy.hadOneYes, onPressed: _again),
                Center(
                  child: CareQuiet(label: SpaceHomeCopy.notNow, onTap: () => setState(() => _sheet = _Sheet.none)),
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(SpaceHomeCopy.quitTitle, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          if (h == null)
            _failed
                ? CareRetry(text: SpaceHomeCopy.couldNotLoad, onRetry: _load, retryLabel: SpaceHomeCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else if (asking)
            ..._ask(h, tone)
          else
            ..._plan(h, plan!, tone),
          if (_bad != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
          ],
          if (_good != null) ...[const SizedBox(height: 14), CareGood(_good!)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _ask(SpaceHome h, ({Color dot, Color wash, Color ink}) tone) => [
    Text(SpaceHomeCopy.quitWhy, style: KpType.why),
    const SizedBox(height: 22),
    const CareLabel(SpaceHomeCopy.usesLabel),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final u in QuitUse.values)
          CareChip(
            label: u.label,
            on: _uses.contains(u),
            onTap: () => setState(() => _uses = _uses.contains(u) ? ({..._uses}..remove(u)) : {..._uses, u}),
          ),
      ],
    ),
    const SizedBox(height: 22),
    const CareLabel(SpaceHomeCopy.dayLabel),
    const SizedBox(height: 10),
    CareDatePick(
      label: SpaceHomeCopy.quitDayAsk,
      value: _day ?? h.today,
      first: h.today.subtract(const Duration(days: 365)),
      last: h.today.add(const Duration(days: 30)),
      onChanged: (d) => setState(() => _day = d),
      longDate: HerDeepCopy.longDate,
      byDay: HerDeepCopy.byDay,
      byWeek: HerDeepCopy.byWeek,
      wash: tone.wash,
      ink: tone.ink,
    ),
    const SizedBox(height: 14),
    _QuitLine(tone: tone),
  ];

  List<Widget> _plan(SpaceHome h, QuitPlan plan, ({Color dot, Color wash, Color ink}) tone) {
    final s = quitStatus(plan, h.today);
    return [
      CareCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (s.since != null) ...[
              if (s.since! > 0)
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Text(
                    SpaceHomeCopy.daysSince(s.since!),
                    style: KpType.tileTitle.copyWith(fontSize: 40, letterSpacing: -1, color: tone.ink),
                  ),
                ),
              Text(SpaceHomeCopy.sinceLine(s.since!), style: KpType.why.copyWith(color: AdColors.ink)),
            ] else
              Text(SpaceHomeCopy.untilLine(s.until!), style: KpType.why.copyWith(color: AdColors.ink)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in QuitUse.values)
                  if (plan.uses.contains(u)) CarePill(u.label, fill: tone.wash, ink: tone.ink),
              ],
            ),
            const SizedBox(height: 8),
            Text(HerDeepCopy.longDate(plan.quitOn), style: KpType.help),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _QuitLine(tone: tone),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(color: tone.wash, borderRadius: const BorderRadius.all(Radius.circular(18))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(SpaceHomeCopy.craving, style: KpType.help.copyWith(color: AdColors.ink)),
            CareQuiet(label: SpaceHomeCopy.slowMinute, color: tone.ink, onTap: widget.onBreathe),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 18,
        children: [
          CareQuiet(
            label: SpaceHomeCopy.hadOne,
            color: tone.ink,
            onTap: _busy ? null : () => setState(() => _sheet = _Sheet.hadOne),
          ),
          CareQuiet(
            label: SpaceHomeCopy.changePlan,
            color: AdColors.muted,
            onTap: () => setState(() {
              _editing = true;
              _good = null;
            }),
          ),
        ],
      ),
    ];
  }
}

/// The national quit line, one tap.
class _QuitLine extends ConsumerWidget {
  const _QuitLine({required this.tone});
  final ({Color dot, Color wash, Color ink}) tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CareCard(
    label: '${SpaceHomeCopy.quitLine}. ${SpaceHomeCopy.quitLineWhy}',
    onTap: () => ref.read(openerProvider)(Uri(scheme: 'tel', path: SpaceHomeCopy.quitLineNumber)),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: CareRow(
      glyph: AdGlyph.phone,
      title: SpaceHomeCopy.quitLine,
      line: SpaceHomeCopy.quitLineWhy,
      wash: tone.wash,
      ink: tone.ink,
    ),
  );
}
