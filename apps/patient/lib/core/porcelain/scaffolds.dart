import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/headline_fit.dart';

import '../../shared/widgets/living_a.dart';
import 'porcelain.dart';
import 'riso_icon.dart';
import 'widgets.dart';

/// The page shapes every Porcelain screen is built from (4-screens.md, 6-every-screen.md, 5-flutter.md): the page,
/// the bar and the orb, Home, Flow step, Detail, Sheet and Full moment. Screens only fill their slots.

/// The system bars over a page of [ground]: see-through, with icons that read on it (Android reads the icon
/// brightness; iOS the brightness of what's behind the status bar).
SystemUiOverlayStyle statusBarFor(Color ground) {
  final dark = ground.computeLuminance() < .4;
  return SystemUiOverlayStyle(
    statusBarColor: const Color(0x00000000),
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: const Color(0x00000000),
    systemNavigationBarDividerColor: const Color(0x00000000),
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}

/// A white page: the ground, safe areas, 20 px margins. With a [bar], content scrolls under it behind a white fade.
class PorcelainPage extends StatelessWidget {
  const PorcelainPage({super.key, required this.body, this.bar, this.ground});

  final Widget body;
  final Widget? bar;

  /// Another ground: `sos-soft` for the desk alert, `mind-night` for one slow minute.
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final b = bar;
    final colour = ground ?? p.colors.surface;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The phone's clock, battery and signal round the island, notch or camera stay readable on this page's ground:
      // dark by day, light at night and on dark grounds; the gesture bar the same at the bottom.
      value: statusBarFor(colour),
      child: ColoredBox(
        color: colour,
        child: Stack(
          children: [
            Positioned.fill(child: body),
            if (b != null) ...[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 160,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, .66],
                        colors: [p.colors.surface.withValues(alpha: 0), p.colors.surface],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(left: 18, right: 18, bottom: 28 + MediaQuery.paddingOf(context).bottom * .5, child: b),
            ],
          ],
        ),
      ),
    );
  }
}

/// One tab of the bar.
@immutable
class BarTab {
  const BarTab(this.glyph, this.label);
  final RisoGlyph glyph;
  final String label;
}

/// The patient bar: Today, Discover, the orb, Fam, Care.
const patientTabs = [
  BarTab(RisoGlyph.today, 'Today'),
  BarTab(RisoGlyph.discover, 'Discover'),
  BarTab(RisoGlyph.fam, 'Fam'),
  BarTab(RisoGlyph.care, 'Care'),
];

/// The floating bar (components/BottomBar): a frosted white capsule, five equal slots, the white Ask orb raised in the
/// middle. The active tab is ink with its print (the role's print in Pro and Partners); the rest are muted lines. It
/// glides up once when the screen opens.
class PorcelainBar extends StatefulWidget {
  const PorcelainBar({
    super.key,
    this.tabs = patientTabs,
    required this.current,
    required this.onTab,
    required this.onAsk,
    this.waiting = 0,
    this.orbLabel = 'Ask',
    this.enterDelay = const Duration(milliseconds: 500),
  });

  /// How long after the screen opens the bar glides up (the way in holds it back for the a to land, EN).
  final Duration enterDelay;

  /// Four tabs: two before the orb, two after.
  final List<BarTab> tabs;
  final int current;
  final ValueChanged<int> onTab;
  final VoidCallback onAsk;

  /// Things waiting for a yes: the orb's soft ring pulses only while this is above zero.
  final int waiting;
  final String orbLabel;

  @override
  State<PorcelainBar> createState() => _PorcelainBarState();
}

class _PorcelainBarState extends State<PorcelainBar> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_in.value > 0) return;
    if (porcelainMotion(context)) {
      Future<void>.delayed(widget.enterDelay, () {
        if (mounted) _in.forward();
      });
    } else {
      _in.value = 1;
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final role = p.role == PorcelainRole.patient ? null : p.palette.print;
    Widget tab(int i) {
      final t = widget.tabs[i];
      final on = i == widget.current;
      return Expanded(
        child: Semantics(
          selected: on,
          child: Pressable(
            onTap: () => widget.onTab(i),
            semanticLabel: t.label,
            child: SizedBox(
              height: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RisoIcon(t.glyph, size: 26, color: on ? c.ink : c.muted, printed: on, print: role, alive: on),
                  const SizedBox(height: 4),
                  Text(
                    t.label,
                    style: PorcelainText.tab.copyWith(
                      color: on ? c.ink : c.muted,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // The bar is chrome: its labels scale up to 1.3x and the bar keeps its shape (the screens' words scale fully).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: AnimatedBuilder(
        animation: _in,
        builder: (context, child) {
          final t = PorcelainCurves.easeOutSoft.transform(_in.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(offset: Offset(0, 34 * (1 - t)), child: child),
          );
        },
        child: SizedBox(
          height: PorcelainSize.barH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: ShapeDecoration(shape: const StadiumBorder(), shadows: p.shadows.floatBar),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(36),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: ColoredBox(color: c.card.withValues(alpha: .92)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    tab(0),
                    tab(1),
                    const Expanded(child: SizedBox()),
                    tab(2),
                    tab(3),
                  ],
                ),
              ),
              Positioned(
                top: -30,
                left: 0,
                right: 0,
                child: Center(
                  child: AskOrb(onTap: widget.onAsk, waiting: widget.waiting, label: widget.orbLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Ask orb: plain white with the a, an outside shadow only; it drifts 2 px; a soft ring pulses only while
/// something waits for your yes. In Pro and Partners a thin 2 px ring in the role's fill.
class AskOrb extends StatelessWidget {
  const AskOrb({super.key, required this.onTap, this.waiting = 0, this.label = 'Ask', this.size = PorcelainSize.orb});

  final VoidCallback onTap;
  final int waiting;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final ring = p.role == PorcelainRole.patient ? null : p.palette.fill;
    final a11y = waiting > 0 ? '$label, $waiting ${waiting == 1 ? 'thing' : 'things'} waiting for your yes' : label;
    return Drift(
      amplitude: 2,
      period: const Duration(seconds: 5),
      child: Pressable(
        onTap: onTap,
        semanticLabel: a11y,
        child: SizedBox.square(
          dimension: size + 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (waiting > 0) _WaitRing(size: size, color: p.colors.ink),
              Container(
                width: size,
                height: size,
                decoration: ShapeDecoration(
                  shape: CircleBorder(side: ring == null ? BorderSide.none : BorderSide(color: ring, width: 2)),
                  color: p.colors.card,
                  shadows: p.shadows.floatOrb,
                ),
                alignment: Alignment.center,
                child: LivingA(size: size * .5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaitRing extends StatefulWidget {
  const _WaitRing({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  State<_WaitRing> createState() => _WaitRingState();
}

class _WaitRingState extends State<_WaitRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      _c.repeat();
    } else {
      _c.value = .3;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Still: the ring as it rests. Moving: painted from the clock on its own layer (no rebuild or layout a frame).
  @override
  Widget build(BuildContext context) {
    if (!_c.isAnimating) {
      final t = Curves.easeOut.transform(_c.value);
      return Container(
        width: widget.size + 28 * t,
        height: widget.size + 28 * t,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: .16 * (1 - t)),
        ),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(size: Size.square(widget.size + 28), painter: _WaitRingPainter(widget.size, widget.color, _c)),
    );
  }
}

class _WaitRingPainter extends CustomPainter {
  _WaitRingPainter(this.size, this.color, this.clock) : super(repaint: clock);

  final double size;
  final Color color;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size box) {
    final t = Curves.easeOut.transform(clock.value);
    canvas.drawCircle(
      box.center(Offset.zero),
      (size + 28 * t) / 2,
      Paint()..color = color.withValues(alpha: color.a * .16 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_WaitRingPainter old) => old.size != size || old.color != color || old.clock != clock;
}

// ---------------------------------------------------------------------------------------------------------------- home

/// The Home pattern (Today, Pro Today, Partner Today, Fam home, Care home): top pills → date line → greeting →
/// rolling line → float stack → sections → tiles → "That's everything for today." → the bar.
class PorcelainHomeScaffold extends StatelessWidget {
  const PorcelainHomeScaffold({
    super.key,
    required this.topLeft,
    required this.topRight,
    required this.dateLine,
    required this.greeting,
    this.rolling,
    this.stack,
    this.sections = const [],
    this.caughtUp = "That's everything for today.",
    required this.bar,
    this.banner,
  });

  final Widget topLeft;
  final Widget topRight;
  final Widget dateLine;
  final String greeting;
  final Widget? rolling;
  final Widget? stack;
  final List<Widget> sections;
  final String? caughtUp;
  final Widget bar;

  /// A thin band at the top ("Acting for Ba"), or the offline pill.
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    var i = 0;
    Widget enter(Widget w) => Entrance(index: i++, child: w);
    final roll = rolling;
    final st = stack;
    final ban = banner;
    final top = MediaQuery.paddingOf(context).top;
    return PorcelainPage(
      bar: bar,
      body: ListView(
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(top, 16) + 6, PorcelainSpace.s5, 150),
        children: [
          if (ban != null) ...[ban, const SizedBox(height: 10)],
          enter(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(child: topLeft),
                const SizedBox(width: 12),
                topRight,
              ],
            ),
          ),
          const SizedBox(height: 12),
          enter(dateLine),
          const SizedBox(height: 6),
          enter(
            Semantics(
              header: true,
              // large text grows the greeting only until its longest word fills the line: never "Medicine / s"
              child: LayoutBuilder(
                builder: (context, box) {
                  final style = PorcelainText.greeting.copyWith(color: c.ink);
                  final most = HeadlineFit.grow(style, HeadlineFit.longestWord(style, greeting), box.maxWidth);
                  return Text(
                    greeting,
                    style: style,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: most),
                  );
                },
              ),
            ),
          ),
          if (roll != null) ...[const SizedBox(height: 4), enter(roll)],
          if (st != null) ...[const SizedBox(height: 16), enter(st)],
          for (final s in sections) ...[const SizedBox(height: 22), enter(s)],
          if (caughtUp case final line?) ...[
            const SizedBox(height: 20),
            Text(
              line,
              textAlign: TextAlign.center,
              style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w400),
            ),
          ],
        ],
      ),
    );
  }
}

/// A section heading on a Home page ("Later today").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: PorcelainText.sub.copyWith(color: Porcelain.of(context).colors.ink, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

// ----------------------------------------------------------------------------------------------------------- flow step

/// The Flow step pattern: the back circle, step dots, one `greeting`-size question, one card or input, and the ink
/// capsule docked at the bottom, riding above the keyboard.
class FlowStepScaffold extends StatelessWidget {
  const FlowStepScaffold({
    super.key,
    required this.question,
    this.line,
    this.lineChild,
    required this.body,
    this.action,
    this.onBack,
    this.step,
    this.total,
    this.footer,
    this.page,
  });

  final String question;
  final String? line;

  /// The line under the question when it holds more than words (a link, a number in tabular digits); wins over [line].
  final Widget? lineChild;
  final Widget body;

  /// The one docked action; none when the step moves on by itself (the code checks on its sixth digit).
  final Widget? action;
  final VoidCallback? onBack;
  final int? step;
  final int? total;
  final Widget? footer;

  /// Several steps on one screen (name, born, gender): when this changes, the question, its line and the body fade
  /// out and the new ones rise in reading order, while the back circle, the dots and the docked action stay.
  final Object? page;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final motion = porcelainMotion(context);
    final l = line;
    final lc = lineChild;
    final f = footer;
    final a = action;
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 24),
              children: [
                Entrance(
                  index: 0,
                  child: Row(
                    children: [
                      if (onBack != null) BackCircle(onPressed: onBack) else const SizedBox(height: 44),
                      const Spacer(),
                      if (step != null && total != null) StepDots(step: step!, total: total!),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                AnimatedSwitcher(
                  duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: p),
                      ?current,
                    ],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(page),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Entrance(
                          index: 1,
                          child: Semantics(
                            header: true,
                            // large text grows the question only until its longest word fills the line, so a long
                            // word ("registration") never breaks in two on a small phone
                            child: LayoutBuilder(
                              builder: (context, box) {
                                final style = PorcelainText.greeting.copyWith(color: c.ink);
                                final most = HeadlineFit.grow(
                                  style,
                                  HeadlineFit.longestWord(style, question),
                                  box.maxWidth,
                                );
                                return Text(
                                  question,
                                  style: style,
                                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: most),
                                );
                              },
                            ),
                          ),
                        ),
                        if (lc != null || l != null) ...[
                          const SizedBox(height: 10),
                          Entrance(
                            index: 2,
                            child: lc ?? Text(l!, style: PorcelainText.body.copyWith(color: c.muted)),
                          ),
                        ],
                        const SizedBox(height: 28),
                        Entrance(index: 3, child: body),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              PorcelainSpace.s5,
              8,
              PorcelainSpace.s5,
              math.max(mq.viewInsets.bottom, mq.padding.bottom) + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?a,
                if (f != null) ...[if (a != null) const SizedBox(height: 12), f],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- detail

/// The Detail pattern: the back circle (and one white capsule at right), a title, a hero card, sections as list
/// cards, one ink action docked.
class DetailScaffold extends StatelessWidget {
  const DetailScaffold({
    super.key,
    required this.title,
    this.hero,
    this.sections = const [],
    this.action,
    this.onBack,
    this.topRight,
    this.band,
  });

  final String title;
  final Widget? hero;
  final List<Widget> sections;
  final Widget? action;
  final VoidCallback? onBack;
  final Widget? topRight;

  /// A thin band at the very top ("Acting for Ba", "Shared by Ba").
  final Widget? band;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final h = hero;
    final a = action;
    final tr = topRight;
    final b = band;
    // The back circle whenever there's somewhere to go back to, as the Detail pattern draws it.
    final back = onBack ?? ((ModalRoute.of(context)?.canPop ?? false) ? () => Navigator.of(context).maybePop() : null);
    // its one entrance: the parts rise in reading order (Porcelain's motion, rule 1), the last few together
    var i = 0;
    Widget enter(Widget w) => Entrance(index: math.min(i++, 7), child: w);
    return PorcelainPage(
      body: EntranceWindow(
        child: Column(
          children: [
            ?b,
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  PorcelainSpace.s5,
                  (b == null ? math.max(mq.padding.top, 16) : 12) + 4,
                  PorcelainSpace.s5,
                  24,
                ),
                children: [
                  enter(
                    Row(
                      children: [
                        if (back != null) ...[BackCircle(onPressed: back), const SizedBox(width: 12)],
                        Expanded(
                          child: Align(alignment: Alignment.centerRight, child: tr ?? const SizedBox.shrink()),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  enter(
                    Semantics(
                      header: true,
                      // like Home's greeting: large text grows the title only until its longest word fills the line, so a
                      // long word ("Haemoglobin") never breaks in two on a small phone
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final style = PorcelainText.greeting.copyWith(color: c.ink);
                          final most = HeadlineFit.grow(style, HeadlineFit.longestWord(style, title), box.maxWidth);
                          return Text(
                            title,
                            style: style,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: most),
                          );
                        },
                      ),
                    ),
                  ),
                  // words alone are the page's line under the title; anything else is the hero card
                  if (h is PlainWords) ...[const SizedBox(height: 10), enter(h!)],
                  if (h != null && h is! PlainWords) ...[
                    const SizedBox(height: 18),
                    enter(PorcelainCard(hero: true, child: h)),
                  ],
                  for (final s in groupRows(sections)) ...[const SizedBox(height: 18), enter(s)],
                ],
              ),
            ),
            if (a != null)
              Padding(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, mq.padding.bottom + 20),
                child: enter(a),
              ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- full moment

/// The Full moment pattern: one big centred thing on white (the a, a token number, a check), one line, one action;
/// close at top right. [ground] can be `sos-soft` (the desk alert) or `mind-night` (one slow minute).
class FullMoment extends StatelessWidget {
  const FullMoment({
    super.key,
    required this.hero,
    required this.title,
    this.line,
    this.actions = const [],
    this.onClose,
    this.ground,
  });

  final Widget hero;
  final String title;
  final String? line;
  final List<Widget> actions;
  final VoidCallback? onClose;
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final onDark = ground == c.mindNight;
    final ink = onDark ? const Color(0xFFF2F2F4) : c.ink;
    final mq = MediaQuery.of(context);
    final l = line;
    return PorcelainPage(
      ground: ground,
      body: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 80, PorcelainSpace.s5, 32),
              child: Column(
                children: [
                  Entrance(index: 0, child: hero),
                  const SizedBox(height: 28),
                  Entrance(
                    index: 1,
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: PorcelainText.greeting.copyWith(color: ink),
                      ),
                    ),
                  ),
                  if (l != null) ...[
                    const SizedBox(height: 10),
                    Entrance(
                      index: 2,
                      child: Text(
                        l,
                        textAlign: TextAlign.center,
                        style: PorcelainText.body.copyWith(color: onDark ? const Color(0xFFC9C9D2) : c.muted),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  for (final a in actions) ...[Entrance(index: 3, child: a), const SizedBox(height: 12)],
                ],
              ),
            ),
          ),
          if (onClose != null)
            Positioned(
              top: math.max(mq.padding.top, 16) + 4,
              right: PorcelainSpace.s5,
              child: BackCircle(onPressed: onClose, label: 'Close', glyph: RisoGlyph.close),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- sheet

/// The Sheet pattern: a white sheet from the bottom, top corners 28, a grab handle, the page behind dimmed (ink at
/// 22%), drag to dismiss.
Future<T?> showPorcelainSheet<T>(BuildContext context, {required WidgetBuilder builder, String? title}) {
  final data = Porcelain.of(context);
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: const Color(0x381C1C1E),
      barrierLabel: 'Close',
      transitionDuration: porcelainMotion(context) ? PorcelainTimes.enter : Duration.zero,
      reverseTransitionDuration: porcelainMotion(context) ? PorcelainTimes.glide : Duration.zero,
      pageBuilder: (context, _, _) => Porcelain(
        data: data,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: PorcelainSheet(
            title: title,
            child: Builder(builder: builder),
          ),
        ),
      ),
      transitionsBuilder: (context, a, _, child) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PorcelainCurves.sheet, reverseCurve: Curves.easeIn)),
        child: child,
      ),
    ),
  );
}

class PorcelainSheet extends StatelessWidget {
  const PorcelainSheet({super.key, this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final mq = MediaQuery.of(context);
    final t = title;
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 400) Navigator.of(context).maybePop();
      },
      child: Container(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92),
        decoration: BoxDecoration(
          color: p.colors.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(PorcelainRadius.hero)),
          boxShadow: p.shadows.floatHero,
        ),
        padding: EdgeInsets.fromLTRB(
          PorcelainSpace.s5,
          10,
          PorcelainSpace.s5,
          math.max(mq.viewInsets.bottom, mq.padding.bottom) + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: p.colors.ink.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (t != null) ...[
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: Text(t, style: PorcelainText.title.copyWith(color: p.colors.ink)),
                ),
              ],
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
