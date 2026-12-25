import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/safety_screen.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../her/her.dart' show herClockProvider;
import '../launch/launch_store.dart';
import '../parent/parent.dart' show openerProvider;
import 'mind.dart';

/// The parts of ApneDoctors Mind, each at `/mind/<path>` (the home at `/mind`).
enum MindPart {
  home(''),
  breathe('breathe'),
  journal('journal'),
  talk('talk');

  const MindPart(this.path);
  final String path;
  static MindPart of(String? p) => values.where((x) => x.path == (p ?? '')).firstOrNull ?? home;
}

/// Each mood's drawn mark (no faces, no emoji).
AdGlyph moodGlyph(Mood m) => switch (m) {
  Mood.great => AdGlyph.sun,
  Mood.good => AdGlyph.sparkle,
  Mood.okay => AdGlyph.dots,
  Mood.low => AdGlyph.cloud,
  Mood.reallyLow => AdGlyph.waves,
};

enum _Sheet { none, forget, clear }

/// ApneDoctors Mind (MN): one screen per part, in the app's one system.
class MindScreen extends ConsumerStatefulWidget {
  const MindScreen({super.key, this.part = MindPart.home, this.onBack, this.onOpen, this.onFind});
  final MindPart part;
  final VoidCallback? onBack;
  final ValueChanged<MindPart>? onOpen;

  /// Find a psychologist or psychiatrist (Find, mind).
  final VoidCallback? onFind;

  @override
  ConsumerState<MindScreen> createState() => _MindScreenState();
}

class _MindScreenState extends ConsumerState<MindScreen> {
  MindView? _view;
  bool _failed = false;
  bool _busy = false;
  String? _bad;
  String? _good;
  _Sheet _sheet = _Sheet.none;

  // today's check-in, as she is choosing it
  Mood? _mood;
  Set<About> _about = {};

  // the journal
  List<JournalEntry> _entries = const [];
  final _words = TextEditingController();
  final _wordsFocus = FocusNode();
  Screened? _help;

  // one slow minute
  bool _breathed = false;

  bool get _teenOnPhone {
    try {
      final b = jsonDecode(ref.read(launchStoreProvider).savedBasics ?? '{}');
      return b is Map && b['teen'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    switch (widget.part) {
      case MindPart.home:
        _load();
      case MindPart.journal:
        _readJournal();
      case MindPart.breathe || MindPart.talk:
        break;
    }
  }

  @override
  void dispose() {
    _words.dispose();
    _wordsFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final v = await ref.read(mindServiceProvider).view();
    if (!mounted) return;
    setState(() {
      _view = v;
      _failed = v == null;
      if (v?.todays != null) {
        _mood = v!.todays!.mood;
        _about = {...v.todays!.about};
      }
    });
  }

  Future<void> _readJournal() async {
    final e = await ref.read(journalStoreProvider).read();
    if (mounted) setState(() => _entries = e);
  }

  Future<void> _checkIn(Mood mood, Set<About> about) async {
    HapticFeedback.selectionClick();
    setState(() {
      _mood = mood;
      _about = about;
      _busy = true;
      _bad = null;
      _good = null;
    });
    final word = await ref.read(mindServiceProvider).checkIn(mood, about);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : MindCopy.notSaved;
    });
    if (word == null) await _load();
  }

  Future<void> _forget() async {
    setState(() {
      _sheet = _Sheet.none;
      _busy = true;
    });
    final word = await ref.read(mindServiceProvider).forget();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : MindCopy.notSaved;
      _good = word == null ? MindCopy.forgotten : null;
      if (word == null) {
        _mood = null;
        _about = {};
      }
    });
    if (word == null) await _load();
  }

  Future<void> _keep() async {
    final text = _words.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.selectionClick();
    final entry = JournalEntry(at: ref.read(herClockProvider)().toUtc(), text: text);
    final next = [entry, ..._entries];
    await ref.read(journalStoreProvider).write(next);
    if (!mounted) return;
    setState(() {
      _entries = next.take(JournalEntry.keep).toList();
      _help = screenText(text); // MN-05: crisis words get real help, right here, on the phone
      _good = MindCopy.journalKept;
      _words.clear();
    });
    _wordsFocus.unfocus();
  }

  Future<void> _deleteEntry(JournalEntry e) async {
    final next = [..._entries]..remove(e);
    await ref.read(journalStoreProvider).write(next);
    if (mounted) setState(() => _entries = next);
  }

  Future<void> _clearJournal() async {
    await ref.read(journalStoreProvider).clear();
    if (mounted) {
      setState(() {
        _sheet = _Sheet.none;
        _entries = const [];
        _help = null;
        _good = null;
      });
    }
  }

  void _call(String n) => ref.read(openerProvider)(Uri(scheme: 'tel', path: n));

  @override
  Widget build(BuildContext context) {
    final (title, mood) = switch (widget.part) {
      MindPart.home => (MindCopy.title, GsMood.listening),
      MindPart.breathe => (MindCopy.breatheTitle, GsMood.happy),
      MindPart.journal => (MindCopy.journalTitle, GsMood.listening),
      MindPart.talk => (MindCopy.talkTitle, GsMood.listening),
    };
    Widget sheet(String t, String why, String yes, VoidCallback onYes) => CareSheet(
      title: t,
      onClose: () => setState(() => _sheet = _Sheet.none),
      children: [
        const SizedBox(height: 8),
        Text(why, style: KpType.why),
        const SizedBox(height: 18),
        PrimaryButton(label: yes, onPressed: onYes),
        Center(
          child: CareQuiet(label: MindCopy.notNow, onTap: () => setState(() => _sheet = _Sheet.none)),
        ),
      ],
    );

    Widget? dock;
    if (widget.part == MindPart.breathe) {
      dock = PrimaryButton(label: MindCopy.done, onPressed: () => setState(() => _breathed = true));
    } else if (widget.part == MindPart.journal) {
      dock = PrimaryButton(label: MindCopy.journalSave, onPressed: _words.text.trim().isEmpty ? null : _keep);
    } else if (widget.part == MindPart.talk) {
      dock = PrimaryButton(label: 'Call ${MindCopy.teleManas.split(' · ').last}', onPressed: () => _call('14416'));
    }

    return CarePage(
      label: MindCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: dock,
      overlay: switch (_sheet) {
        _Sheet.none => null,
        _Sheet.forget => sheet(MindCopy.forgetTitle, MindCopy.forgetWhy, MindCopy.forgetYes, _forget),
        _Sheet.clear => sheet(
          MindCopy.journalClearTitle,
          MindCopy.journalClearWhy,
          MindCopy.journalClearYes,
          _clearJournal,
        ),
      },
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(title, time: time, mood: _busy ? GsMood.thinking : mood),
          const SizedBox(height: 10),
          ...switch (widget.part) {
            MindPart.home => _home(),
            MindPart.breathe => _breathe(time),
            MindPart.journal => _journal(),
            MindPart.talk => _talk(),
          },
          if (_bad != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ---- MN-01 home ---------------------------------------------------------------------------------------------

  List<Widget> _home() {
    final v = _view;
    if (v == null) {
      return [
        Text(MindCopy.why, style: KpType.why),
        const SizedBox(height: 18),
        if (_failed)
          CareRetry(text: MindCopy.couldNotLoad, onRetry: _load, retryLabel: MindCopy.tryAgain)
        else
          const CareSkeleton(cards: 2),
      ];
    }
    final room = MediaQuery.sizeOf(context).width - 2 * AdSpace.side;
    final saved = v.todays;
    final heavy = v.heavyDays;
    return [
      Text(MindCopy.why, style: KpType.why),
      const SizedBox(height: 22),
      const CareLabel(MindCopy.today),
      const SizedBox(height: 12),
      Wrap(
        runSpacing: 14,
        children: [
          for (final m in Mood.values)
            SizedBox(
              width: room / 3,
              child: _MoodButton(
                mood: m,
                on: _mood == m,
                onTap: _busy ? null : () => _checkIn(m, m == _mood ? _about : {}),
              ),
            ),
        ],
      ),
      if (saved != null) ...[
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: saved.mood.heavy
              ? Text(MindCopy.reply[saved.mood]!, style: KpType.why.copyWith(color: AdColors.ink))
              : CareGood(MindCopy.reply[saved.mood]!),
        ),
        if (saved.mood == Mood.reallyLow) ...[
          const SizedBox(height: 12),
          _CallCard(title: MindCopy.teleManas, line: MindCopy.teleManasLine, onTap: () => _call('14416')),
          if (v.teen) ...[
            const SizedBox(height: 10),
            _CallCard(title: MindCopy.childline, line: MindCopy.childlineLine, onTap: () => _call('1098')),
          ],
        ] else if (saved.mood == Mood.low) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 18,
            children: [
              CareQuiet(label: MindCopy.breatheTile, onTap: () => widget.onOpen?.call(MindPart.breathe)),
              CareQuiet(label: MindCopy.talkTile, onTap: () => widget.onOpen?.call(MindPart.talk)),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const CareLabel(MindCopy.aboutLabel),
        const SizedBox(height: 4),
        Text(MindCopy.aboutWhy, style: KpType.help),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in About.values)
              CareChip(
                label: a.label,
                on: _about.contains(a),
                onTap: _busy || (!_about.contains(a) && _about.length >= About.most)
                    ? null
                    : () => _checkIn(saved.mood, _about.contains(a) ? ({..._about}..remove(a)) : {..._about, a}),
              ),
          ],
        ),
      ],
      if (heavy >= 3) ...[
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: const BoxDecoration(
            color: AdColors.noteFill,
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(MindCopy.heavyWeek(heavy), style: KpType.help.copyWith(color: AdColors.ink)),
              Wrap(
                spacing: 18,
                children: [
                  CareQuiet(label: MindCopy.talkTile, onTap: () => widget.onOpen?.call(MindPart.talk)),
                  CareQuiet(label: MindCopy.seeTile, onTap: widget.onFind),
                ],
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 22),
      const CareLabel(MindCopy.weekLabel),
      const SizedBox(height: 10),
      CareCard(
        child: Semantics(
          label: MindCopy.weekSemantics(v.week),
          excludeSemantics: true,
          child: _MoodWeek(week: v.week, today: v.today),
        ),
      ),
      const SizedBox(height: 22),
      const CareLabel(MindCopy.moreLabel),
      const SizedBox(height: 10),
      for (final (glyph, t, line, onTap) in [
        (AdGlyph.waves, MindCopy.breatheTile, MindCopy.breatheTileLine, () => widget.onOpen?.call(MindPart.breathe)),
        (AdGlyph.lock, MindCopy.journalTile, MindCopy.journalTileLine, () => widget.onOpen?.call(MindPart.journal)),
        (AdGlyph.phone, MindCopy.talkTile, MindCopy.talkTileLine, () => widget.onOpen?.call(MindPart.talk)),
        (AdGlyph.stethoscope, MindCopy.seeTile, MindCopy.seeTileLine, widget.onFind),
      ]) ...[
        CareCard(
          label: '$t. $line',
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: CareRow(glyph: glyph, title: t, line: line, chevron: true),
        ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 12),
      const CareLabel(MindCopy.comingLabel),
      const SizedBox(height: 10),
      CareCard(
        child: Column(
          children: [
            for (final (i, (t, line)) in MindCopy.coming.indexed)
              CareFact(glyph: AdGlyph.clock, title: t, sub: line, last: i == MindCopy.coming.length - 1),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(MindCopy.promise, style: KpType.help),
      if (_good != null) ...[const SizedBox(height: 14), CareGood(_good!)],
      const SizedBox(height: 10),
      if (v.checkins.isNotEmpty)
        CareQuiet(
          label: MindCopy.forget,
          color: AdColors.muted,
          onTap: _busy ? null : () => setState(() => _sheet = _Sheet.forget),
        ),
    ];
  }

  // ---- MN-04 one slow minute ----------------------------------------------------------------------------------

  List<Widget> _breathe(ValueListenable<double> time) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final size = math.min(MediaQuery.sizeOf(context).width - 2 * AdSpace.side - 40, 260.0);
    return [
      Text(MindCopy.breatheWhy, style: KpType.why),
      const SizedBox(height: 24),
      Center(
        child: ValueListenableBuilder<double>(
          valueListenable: time,
          builder: (context, t, _) {
            final b = breathAt(reduced ? 4 : t);
            final over = !reduced && t >= 60;
            return Semantics(
              liveRegion: true,
              label: _breathed || over ? MindCopy.breatheDone : MindCopy.breatheSteps,
              excludeSemantics: true,
              child: SizedBox.square(
                dimension: size,
                child: CustomPaint(
                  painter: _BreathPainter(b.scale),
                  child: Center(
                    child: Text(
                      _breathed || over
                          ? MindCopy.breatheOver
                          : switch (b.phase) {
                              0 => MindCopy.breatheIn,
                              1 => MindCopy.breatheHold,
                              _ => MindCopy.breatheOut,
                            },
                      textAlign: TextAlign.center,
                      style: KpType.tileTitle,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 18),
      Center(
        child: Text(MindCopy.breatheSteps, style: KpType.help.copyWith(color: AdColors.ink)),
      ),
      if (_breathed) ...[const SizedBox(height: 18), CareGood(MindCopy.breatheDone)],
    ];
  }

  // ---- MN-05 the journal --------------------------------------------------------------------------------------

  List<Widget> _journal() {
    final now = ref.read(herClockProvider)();
    final help = _help;
    return [
      Text(MindCopy.journalWhy, style: KpType.why),
      const SizedBox(height: 18),
      CareField(
        label: MindCopy.journalField,
        controller: _words,
        focusNode: _wordsFocus,
        lines: 5,
        max: JournalEntry.maxLength,
        onChanged: (_) => setState(() {}),
        last: true,
      ),
      if (help != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: const BoxDecoration(
            color: AdColors.noteFill,
            borderRadius: BorderRadius.all(Radius.circular(18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(help.reply, style: KpType.help.copyWith(color: AdColors.ink)),
              ),
              Wrap(
                spacing: 18,
                children: [
                  for (final n in help.calls)
                    CareQuiet(label: 'Call $n', color: AdColors.errorText, onTap: () => _call(n)),
                ],
              ),
            ],
          ),
        ),
      ] else if (_good != null) ...[
        const SizedBox(height: 14),
        CareGood(_good!),
      ],
      const SizedBox(height: 22),
      const CareLabel(MindCopy.journalLabel),
      const SizedBox(height: 10),
      if (_entries.isEmpty)
        Text(MindCopy.journalEmpty, style: KpType.why)
      else ...[
        for (final e in _entries) ...[
          CareCard(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(journalWhen(e.at, now), style: KpType.help),
                const SizedBox(height: 4),
                Text(e.text, style: KpType.why.copyWith(color: AdColors.ink)),
                Align(
                  alignment: Alignment.centerRight,
                  child: CareQuiet(label: MindCopy.journalDelete, color: AdColors.muted, onTap: () => _deleteEntry(e)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        CareQuiet(
          label: MindCopy.journalClear,
          color: AdColors.muted,
          onTap: () => setState(() => _sheet = _Sheet.clear),
        ),
      ],
      const SizedBox(height: 6),
      Text(MindCopy.journalLost, style: KpType.help),
    ];
  }

  // ---- MN-06 talk to someone ----------------------------------------------------------------------------------

  List<Widget> _talk() => [
    Text(MindCopy.talkWhy, style: KpType.why),
    const SizedBox(height: 20),
    _CallCard(title: MindCopy.teleManas, line: MindCopy.teleManasLine, onTap: () => _call('14416')),
    const SizedBox(height: 10),
    if (_teenOnPhone) ...[
      _CallCard(title: MindCopy.childline, line: MindCopy.childlineLine, onTap: () => _call('1098')),
      const SizedBox(height: 10),
    ],
    _CallCard(title: MindCopy.emergency, line: MindCopy.emergencyLine, onTap: () => _call('112')),
    const SizedBox(height: 10),
    CareCard(
      label: '${MindCopy.see}. ${MindCopy.seeLine}',
      onTap: widget.onFind,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: const CareRow(glyph: AdGlyph.stethoscope, title: MindCopy.see, line: MindCopy.seeLine, chevron: true),
    ),
    const SizedBox(height: 14),
    Text(MindCopy.therapistSoon, style: KpType.help),
  ];
}

/// MN-04: where the breath is at [t] seconds: in for 4 (growing), hold for 2, out for 6 (shrinking). Pure.
({int phase, double scale}) breathAt(double t) {
  final c = t % 12;
  if (c < 4) return (phase: 0, scale: .55 + .45 * Curves.easeInOut.transform(c / 4));
  if (c < 6) return (phase: 1, scale: 1);
  return (phase: 2, scale: 1 - .45 * Curves.easeInOut.transform((c - 6) / 6));
}

class _BreathPainter extends CustomPainter {
  const _BreathPainter(this.scale);
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r * scale, Paint()..color = AdColors.cream);
    // the painted dot border, breathing with it
    final dots = 36;
    for (var i = 0; i < dots; i++) {
      final a = 2 * math.pi * i / dots;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r * scale - 8),
        3,
        Paint()..color = AdColors.vermilion.withValues(alpha: .7),
      );
    }
  }

  @override
  bool shouldRepaint(_BreathPainter old) => old.scale != scale;
}

/// A mood as a round white chip with its drawn mark; chosen, the haldi wash and an ink edge.
class _MoodButton extends StatelessWidget {
  const _MoodButton({required this.mood, required this.on, required this.onTap});
  final Mood mood;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: mood.label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 180),
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AdColors.tileOn : AdColors.white,
              shape: BoxShape.circle,
              border: Border.all(color: on ? AdColors.ink : AdColors.whiteClear, width: 2),
              boxShadow: on ? null : AdShadow.lift,
            ),
            child: AdIcon(moodGlyph(mood), size: 26),
          ),
          const SizedBox(height: 6),
          Text(
            mood.label,
            textAlign: TextAlign.center,
            style: KpType.help.copyWith(color: AdColors.ink),
          ),
        ],
      ),
    ),
  );
}

/// Her week: seven small marks, a mood's drawn mark on the days she checked in, a faint ring on the others.
class _MoodWeek extends StatelessWidget {
  const _MoodWeek({required this.week, required this.today});
  final List<Mood?> week;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(
              children: [
                SizedBox.square(
                  dimension: 30,
                  child: week[i] == null
                      ? Center(
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AdColors.line, width: 1.5),
                            ),
                          ),
                        )
                      : Center(child: AdIcon(moodGlyph(week[i]!), size: 24)),
                ),
                const SizedBox(height: 4),
                Text(
                  letters[today.subtract(Duration(days: 6 - i)).weekday - 1],
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                  style: KpType.help.copyWith(fontWeight: i == 6 ? FontWeight.w700 : null),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A helpline as one tap to call.
class _CallCard extends StatelessWidget {
  const _CallCard({required this.title, required this.line, required this.onTap});
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CareCard(
    label: '$title. $line',
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: CareRow(glyph: AdGlyph.phone, title: title, line: line),
  );
}
