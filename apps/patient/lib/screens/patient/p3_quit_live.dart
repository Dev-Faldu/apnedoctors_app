// QUIT, quit tobacco, for anyone (founder, 2026-12-27: his space is gone, and its useful parts are in the app for
// everyone). What you use and your quit day, kept in your account (`quit_set`, `quit_again`, read with
// `my_space_home`; only the care consent needed, never a space); the National Tobacco Quit Line one tap away; a slow
// minute when a craving comes; "Had one?" moves the quit day to today and nothing is counted against you. Never a
// medicine, a streak lost or a judging word.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart' show diallerProvider;
import '../../features/her/her.dart' show daysBetween;
import '../../features/space/space_home.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Quit tobacco';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> quitScreens = [
  _e('QUIT', 'Quit tobacco', (c) => LiveQuitPage(sample: QuitSample())),
  _e('QUIT-set', 'Quit tobacco: your quit day set', (c) {
    return LiveQuitPage(
      sample: QuitSample(
        quit: QuitPlan(uses: {QuitUse.cigarettes}, quitOn: quitToday().subtract(const Duration(days: 12))),
      ),
    );
  }),
];

/// India's today, as a date.
DateTime quitToday([DateTime? now]) {
  final t = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(t.year, t.month, t.day);
}

/// The words of the page, kept together and tested.
abstract final class QuitCopy {
  static const title = 'Quit tobacco';
  static const why = 'Pick what you use and your quit day. Today works. So does a day this month.';
  static const uses = 'What you use';
  static const day = 'Your quit day';
  static const set = 'Set my quit day';
  static const change = 'Change my plan';
  static const line = 'National Tobacco Quit Line';
  static const lineWhy = '1800-11-2356 · free counselling from the Government of India';
  static const lineNumber = '18001122356';
  static const craving = 'A craving now?';
  static const cravingWhy = 'Breathe slowly with the ring for one minute. It passes.';
  static const breathe = 'Breathe with me';
  static const hadOne = 'Had one?';
  static const hadOneWhy = 'It happens. Your quit day moves to today, and nothing is counted against you.';
  static const startAgain = 'Start again today';
  static const notNow = 'Not now';
  static const startedAgain = 'Your quit day is today. You’ve got this.';
  static const pickOne = 'Pick at least one thing you use.';
  static const notSaved = 'That didn’t save. Try again in a moment.';
  static const cantRead = 'Can’t reach ApneDoctors right now. Try again in a moment.';
  static const tryAgain = 'Try again';

  /// The big line: days since the quit day, or until it. Never a "streak lost".
  static String big(QuitPlan p, DateTime today) {
    final d = daysBetween(p.quitOn, today);
    if (d == 0) return 'Today';
    if (d > 0) return d == 1 ? '1 day' : '$d days';
    return d == -1 ? 'Tomorrow' : 'In ${-d} days';
  }

  static String under(QuitPlan p, DateTime today) {
    final d = daysBetween(p.quitOn, today);
    if (d == 0) return 'is your quit day.';
    if (d > 0) return 'since your quit day.';
    return 'your quit day comes.';
  }

  static String usesLine(Set<QuitUse> u) => [
    for (final x in QuitUse.values)
      if (u.contains(x)) x.label,
  ].join(' · ');

  /// The days offered for a quit day: today, tomorrow, the coming Sunday and a week on (each within the server's month).
  static List<(String, DateTime)> days(DateTime today) {
    final sunday = today.add(
      Duration(days: (DateTime.sunday - today.weekday) % 7 == 0 ? 7 : (DateTime.sunday - today.weekday) % 7),
    );
    return [
      ('Today', today),
      ('Tomorrow', today.add(const Duration(days: 1))),
      if (sunday.difference(today).inDays > 1) ('Sunday', sunday),
      ('In a week', today.add(const Duration(days: 7))),
    ];
  }
}

/// The quit plan in memory for the atlas and the screen tests, with the server's rules (no plan to start again from
/// is refused; a day more than 30 days ahead or a year back is refused; at least one thing used).
class QuitSample implements SpaceHomeService {
  QuitSample({this.quit});
  QuitPlan? quit;
  final calls = <String>[];

  @override
  Future<SpaceHome?> home() async => SpaceHome(today: quitToday(), quit: quit);

  @override
  Future<String?> setQuit(Set<QuitUse> uses, DateTime quitOn) async {
    calls.add(
      'set ${[for (final u in QuitUse.values)
        if (uses.contains(u)) u.server].join(',')} ${quitOn.toIso8601String().substring(0, 10)}',
    );
    final d = daysBetween(quitToday(), quitOn);
    if (uses.isEmpty) return 'field_invalid';
    if (d > 30 || d < -365) return 'day_out_of_range';
    quit = QuitPlan(uses: {...uses}, quitOn: quitOn);
    return null;
  }

  @override
  Future<String?> quitAgain() async {
    calls.add('again');
    final q = quit;
    if (q == null) return 'no_plan';
    quit = QuitPlan(uses: q.uses, quitOn: quitToday());
    return null;
  }

  @override
  Future<String?> logDay(DateTime day, {SleepWord? sleep, StressWord? stress, MovedWord? moved}) async => null;

  @override
  Future<String?> clear() async => null;
}

class LiveQuitPage extends ConsumerStatefulWidget {
  const LiveQuitPage({super.key, this.sample});

  /// The atlas and tests; in the real app (a LiveWorld) the account's own service is used.
  final SpaceHomeService? sample;

  @override
  ConsumerState<LiveQuitPage> createState() => _LiveQuitPageState();
}

class _LiveQuitPageState extends ConsumerState<LiveQuitPage> {
  late final SpaceHomeService _service = LiveWorld.maybeOf(context) != null || widget.sample == null
      ? ref.read(spaceHomeServiceProvider)
      : widget.sample!;
  SpaceHome? _home;
  var _failed = false;
  var _editing = false;
  var _busy = false;
  String? _note;
  final Set<QuitUse> _uses = {};
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final h = await _service.home();
    if (!mounted) return;
    setState(() {
      _home = h ?? _home;
      _failed = h == null && _home == null;
    });
  }

  void _edit() {
    final q = _home?.quit;
    setState(() {
      _editing = true;
      _note = null;
      _uses
        ..clear()
        ..addAll(q?.uses ?? const {});
      _day = q?.quitOn;
    });
  }

  Future<void> _save(DateTime today) async {
    if (_uses.isEmpty) {
      setState(() => _note = QuitCopy.pickOne);
      return;
    }
    setState(() => _busy = true);
    final wrong = await _service.setQuit({..._uses}, _day ?? today);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = wrong == null ? null : QuitCopy.notSaved;
      if (wrong == null) _editing = false;
    });
    if (wrong == null) await _read();
  }

  Future<void> _again() async {
    final yes =
        await showPorcelainSheet<bool>(
          context,
          title: QuitCopy.hadOne,
          builder: (context) => Stacked([
            const Txt.sub(QuitCopy.hadOneWhy),
            CapsuleButton(label: QuitCopy.startAgain, onPressed: () => Navigator.of(context).pop(true), expand: true),
            CapsuleButton(
              label: QuitCopy.notNow,
              tone: CapsuleTone.white,
              onPressed: () => Navigator.of(context).pop(false),
              expand: true,
            ),
          ], gap: 12),
        ) ??
        false;
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    final wrong = await _service.quitAgain();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = wrong == null ? QuitCopy.startedAgain : QuitCopy.notSaved;
    });
    if (wrong == null) await _read();
  }

  Future<void> _breathe() => showPorcelainSheet<void>(
    context,
    title: QuitCopy.breathe,
    builder: (context) => const Stacked([
      Center(child: BreathRing()),
      Txt.sub('In as the ring grows, out as it falls. One minute.', center: true, muted: true),
    ], gap: 16),
  );

  @override
  Widget build(BuildContext context) {
    final h = _home;
    final today = h?.today ?? quitToday();
    if (_failed) {
      return DetailScaffold(
        title: QuitCopy.title,
        hero: const Txt.sub(QuitCopy.cantRead, muted: true),
        action: dock(QuitCopy.tryAgain, () => unawaited(_read())),
      );
    }
    if (h == null) {
      return const DetailScaffold(title: QuitCopy.title, hero: Txt.sub('Reading your plan…', muted: true));
    }
    final q = h.quit;
    final line = ListRow(
      leading: const IconCircle(glyph: RisoGlyph.phone),
      title: QuitCopy.line,
      subtitle: QuitCopy.lineWhy,
      onTap: () => unawaited(ref.read(diallerProvider)(QuitCopy.lineNumber)),
    );
    if (q == null || _editing) {
      final day = _day ?? today;
      return DetailScaffold(
        title: QuitCopy.title,
        hero: const Txt.sub(QuitCopy.why, muted: true),
        sections: [
          Section(
            QuitCopy.uses,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in QuitUse.values)
                  ChoiceCapsule(
                    label: u.label,
                    expand: false,
                    selected: _uses.contains(u),
                    onTap: () => setState(() {
                      _note = null;
                      _uses.contains(u) ? _uses.remove(u) : _uses.add(u);
                    }),
                  ),
              ],
            ),
          ),
          Section(
            QuitCopy.day,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, d) in QuitCopy.days(today))
                  ChoiceCapsule(label: label, expand: false, selected: d == day, onTap: () => setState(() => _day = d)),
              ],
            ),
          ),
          line,
        ],
        // a refusal sits just above the button tapped
        action: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_note != null) ...[Txt.sub(_note!), const SizedBox(height: 10)],
            dock(QuitCopy.set, _busy ? null : () => unawaited(_save(today)), busy: _busy),
          ],
        ),
      );
    }
    return DetailScaffold(
      title: QuitCopy.title,
      hero: Stacked([
        Txt.display(QuitCopy.big(q, today)),
        Txt.sub(QuitCopy.under(q, today), muted: true),
        KindPill(label: QuitCopy.usesLine(q.uses), palette: PorcelainKind.later.palette(Porcelain.of(context).colors)),
      ], gap: 6),
      sections: [
        line,
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.heart),
          title: QuitCopy.craving,
          subtitle: QuitCopy.cravingWhy,
          onTap: () => unawaited(_breathe()),
        ),
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.clock),
          title: QuitCopy.hadOne,
          subtitle: QuitCopy.hadOneWhy,
          onTap: _busy ? null : () => unawaited(_again()),
        ),
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.calendar),
          title: QuitCopy.change,
          onTap: _edit,
        ),
        if (_note != null) Txt.sub(_note!),
      ],
    );
  }
}

/// One slow minute: a ring that grows for four seconds and falls for six, drawn at paint time; still with reduced
/// motion. Ends by itself after a minute.
class BreathRing extends StatefulWidget {
  const BreathRing({super.key});

  @override
  State<BreathRing> createState() => _BreathRingState();
}

class _BreathRingState extends State<BreathRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  Timer? _end;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
      _end?.cancel();
    } else if (!_c.isAnimating) {
      unawaited(_c.repeat());
      _end ??= Timer(const Duration(minutes: 1), () {
        if (mounted) _c.stop();
      });
    }
  }

  @override
  void dispose() {
    _end?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return RepaintBoundary(
      child: SizedBox(
        width: 160,
        height: 160,
        child: CustomPaint(
          painter: _Ring(_c, PorcelainKind.later.palette(c).fill, PorcelainKind.later.palette(c).deep),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.t, this.fill, this.edge) : super(repaint: t);
  final Animation<double> t;
  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    // in for 4 s, out for 6 s
    final v = t.value < .4
        ? Curves.easeInOut.transform(t.value / .4)
        : 1 - Curves.easeInOut.transform((t.value - .4) / .6);
    final r = size.shortestSide / 2 * (.45 + .55 * v);
    final o = size.center(Offset.zero);
    canvas
      ..drawCircle(o, r, Paint()..color = fill)
      ..drawCircle(
        o,
        r,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Ring old) => old.fill != fill || old.edge != edge;
}
