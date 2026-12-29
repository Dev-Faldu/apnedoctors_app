import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/riso_icon.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../core/porcelain/widgets.dart';
import '../../screens/partners/partner_kit.dart' show partnerGlyph, partnerRole;
import '../../shared/widgets/living_a.dart';
import '../pro/pro.dart' show ProKind;

/// The words on the doctors' and partners' welcome.
abstract final class JoinCopy {
  static const pill = 'For doctors and partners';
  static const line1 = 'Built for';

  /// The rolling word, one for each kind on the ring, in its order.
  static const words = [
    'doctors.',
    'pharmacies.',
    'labs.',
    'scan centres.',
    'home care.',
    'ambulances.',
    'blood centres.',
    'equipment shops.',
    'opticians.',
    'hospitals.',
  ];
  static const heard =
      'Built for doctors, pharmacies, labs, scan centres, home care, ambulances, blood centres, equipment shops, '
      'opticians and hospitals.';
  static const sub = 'Verified by a person. Never ranked by who pays. Your whole practice on your phone.';
  static const join = 'Join ApneDoctors';
  static const back = 'Back to ApneDoctors';
}

/// The kinds on the ring, in the rolling word's order: a doctor at the top, a hospital last.
const joinKinds = [
  ProKind.doctor,
  ProKind.pharmacy,
  ProKind.lab,
  ProKind.imaging,
  ProKind.homecare,
  ProKind.ambulance,
  ProKind.bloodbank,
  ProKind.equipment,
  ProKind.optician,
  ProKind.hospital,
];

/// Care moving between them, as the network carries it (deep 20): a prescription to a pharmacy, a report back to the
/// doctor, a scan asked for, a nurse's note, an ambulance telling the hospital, blood for a ward. (from, to) on the ring.
const _flows = [(0, 1), (2, 0), (5, 9), (0, 3), (4, 0), (6, 9)];

/// The page's clock, in seconds from the first frame.
abstract final class _T {
  static const settled = 3.4;
  static const rollFrom = 4.4;
  static const rollEvery = 2.6;
  static const packetsFrom = 2.6;

  static double span(double t, double from, double length) => ((t - from) / length).clamp(0.0, 1.0);
}

double _out(double x) => Curves.easeOutCubic.transform(x);

/// JOIN · the welcome for doctors and partners, from Welcome's "Join here". The a in its white disc; an indigo ring
/// draws once around it (P1's switch into Pro) and a champagne hairline, the members' colour, keeps a slow light
/// travelling round it. Every kind ApneDoctors works with arrives on its own thread, in its own pair, and care moves
/// between them. The headline's last word rolls through who it's built for, and that one lifts on the ring.
/// Reduced motion: the settled frame, nothing moves.
class PzJoin extends StatefulWidget {
  const PzJoin({super.key, this.onJoin, this.onBack});
  final VoidCallback? onJoin;
  final VoidCallback? onBack;

  @override
  State<PzJoin> createState() => _PzJoinState();
}

class _PzJoinState extends State<PzJoin> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);

  /// The one-time entrance: stops changing once it has played, so nothing rebuilds after it.
  final _intro = ValueNotifier<double>(0);

  /// Every frame, for what's drawn at paint time only (the threads, the care moving, the champagne light).
  final _loop = ValueNotifier<double>(0);

  /// Which kind the headline names now.
  final _word = ValueNotifier<int>(0);
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still != _still || (!still && !_ticker.isActive)) {
      _still = still;
      if (still) {
        if (_ticker.isActive) _ticker.stop();
        _intro.value = _T.settled;
        _loop.value = _T.settled;
        _word.value = 0;
      } else if (!_ticker.isActive) {
        _ticker.start();
      }
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    if (_intro.value < _T.settled) _intro.value = math.min(t, _T.settled);
    _loop.value = t;
    if (t >= _T.rollFrom) {
      final w = ((t - _T.rollFrom) / _T.rollEvery).floor() % joinKinds.length;
      if (w != _word.value) _word.value = w;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _loop.dispose();
    _word.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final pro = PorcelainRole.pro.palette(c);

    Widget rise(double from, Widget child) => ValueListenableBuilder<double>(
      valueListenable: _intro,
      child: child,
      builder: (context, t, child) {
        final k = _out(_T.span(t, from, .7));
        return Opacity(
          opacity: k,
          child: Transform.translate(offset: Offset(0, 16 * (1 - k)), child: child),
        );
      },
    );

    final top = Padding(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 12) + 8, PorcelainSpace.s5, 0),
      child: rise(
        .05,
        Row(
          children: [
            BackCircle(onPressed: widget.onBack, label: JoinCopy.back),
            const SizedBox(width: 12),
            Flexible(
              child: KindPill(label: JoinCopy.pill, palette: pro),
            ),
          ],
        ),
      ),
    );

    final words = Padding(
      padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          rise(
            2.0,
            Semantics(
              header: true,
              label: JoinCopy.heard,
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(JoinCopy.line1, style: PorcelainText.display.copyWith(color: c.ink)),
                    _RollingWord(word: _word, colors: c),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          rise(2.2, Text(JoinCopy.sub, style: PorcelainText.body.copyWith(color: c.muted))),
        ],
      ),
    );

    final dock = Padding(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 18, PorcelainSpace.s5, math.max(16, mq.padding.bottom)),
      child: rise(
        2.45,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CapsuleButton(label: JoinCopy.join, onPressed: widget.onJoin, large: true, expand: true),
            const SizedBox(height: 4),
            Center(
              child: TextLink(label: JoinCopy.back, onPressed: widget.onBack),
            ),
          ],
        ),
      ),
    );

    Widget stage(double height) => SizedBox(
      height: height,
      child: _Constellation(intro: _intro, loop: _loop, word: _word, still: _still),
    );

    return PorcelainPage(
      body: LayoutBuilder(
        builder: (context, box) {
          // a short phone or large text: the page scrolls, the ring a little smaller above the words
          final compact = big || box.maxHeight < 700;
          if (compact) {
            final h = math.min(box.maxWidth * .78, big ? 230.0 : 300.0);
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [top, const SizedBox(height: 8), stage(h), const SizedBox(height: 8), words, dock],
                ),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              top,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: LayoutBuilder(builder: (context, s) => stage(s.maxHeight)),
                ),
              ),
              words,
              dock,
            ],
          );
        },
      ),
    );
  }
}

/// The headline's last word: it rolls up to the next, and a brushstroke in that kind's print colour draws under it.
class _RollingWord extends StatelessWidget {
  const _RollingWord({required this.word, required this.colors});
  final ValueListenable<int> word;
  final PorcelainColors colors;

  @override
  Widget build(BuildContext context) {
    final style = PorcelainText.display.copyWith(color: colors.ink);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return ClipRect(
      child: SizedBox(
        height: line + 8,
        child: ValueListenableBuilder<int>(
          valueListenable: word,
          builder: (context, i, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            switchInCurve: const Cubic(.65, 0, .25, 1),
            switchOutCurve: const Cubic(.65, 0, .25, 1),
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
            transitionBuilder: (child, a) {
              final incoming = child.key == ValueKey(i);
              return SlideTransition(
                position: Tween(begin: Offset(0, incoming ? 1 : -1), end: Offset.zero).animate(a),
                child: child,
              );
            },
            child: FittedBox(
              key: ValueKey(i),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _Stroked(
                text: JoinCopy.words[i],
                style: style,
                stroke: partnerRole(joinKinds[i]).palette(colors).print,
                ink: partnerRole(joinKinds[i]).palette(colors).deep,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One word with its brushstroke drawn under it once (0.8 s, a beat after it lands).
class _Stroked extends StatefulWidget {
  const _Stroked({required this.text, required this.style, required this.stroke, required this.ink});
  final String text;
  final TextStyle style;
  final Color stroke;
  final Color ink;

  @override
  State<_Stroked> createState() => _StrokedState();
}

class _StrokedState extends State<_Stroked> with SingleTickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _draw.value = 1;
    } else if (_draw.status == AnimationStatus.dismissed) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) _draw.forward();
      });
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StrokePainter(_draw, widget.stroke),
    child: Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Text(widget.text, maxLines: 1, softWrap: false, style: widget.style),
    ),
  );
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.k, this.color) : super(repaint: k);
  final Animation<double> k;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeOutCubic.transform(k.value);
    if (v <= 0) return;
    final y = size.height * .86;
    final w = (size.width - 6) * v;
    final path = Path()
      ..moveTo(2, y + 1.5)
      ..cubicTo(w * .3, y - 2.5, w * .65, y + 3, w, y - 1);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrokePainter old) => old.color != color;
}

/// The ring: the a in its disc in the middle, the kinds around it on their threads, care moving between them.
class _Constellation extends StatelessWidget {
  const _Constellation({required this.intro, required this.loop, required this.word, required this.still});
  final ValueListenable<double> intro;
  final ValueListenable<double> loop;
  final ValueListenable<int> word;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final g = _Geometry(Size(box.maxWidth, box.maxHeight));
          if (g.disc < 56) return const SizedBox.shrink();
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _Threads(
                      g: g,
                      loop: loop,
                      word: word,
                      still: still,
                      palettes: [for (final k in joinKinds) partnerRole(k).palette(c)],
                      line: c.hairlineStrong,
                      pro: c.proDeep,
                      champagne: c.plusPrint,
                      light: c.plusDeep,
                    ),
                  ),
                ),
              ),
              // the a in its white disc
              Positioned(
                left: g.center.dx - g.disc / 2,
                top: g.center.dy - g.disc / 2,
                child: ValueListenableBuilder<double>(
                  valueListenable: intro,
                  child: Container(
                    width: g.disc,
                    height: g.disc,
                    decoration: ShapeDecoration(
                      shape: const CircleBorder(),
                      color: c.card,
                      shadows: p.shadows.floatOrb,
                    ),
                    alignment: Alignment.center,
                    child: LivingA(mood: AMood.happy, size: g.disc * .5, eyes: c.brandEyes),
                  ),
                  builder: (context, t, child) {
                    final k = _out(_T.span(t, 0, .9));
                    return Opacity(
                      opacity: k,
                      child: Transform.scale(scale: ui.lerpDouble(.82, 1, k), child: child),
                    );
                  },
                ),
              ),
              for (final (i, kind) in joinKinds.indexed)
                _Medallion(index: i, kind: kind, g: g, intro: intro, word: word, still: still),
            ],
          );
        },
      ),
    );
  }
}

/// Where everything sits in the stage.
class _Geometry {
  _Geometry(this.size)
    : center = size.center(Offset.zero),
      m = (math.min(size.width, size.height) * .16).clamp(36.0, 58.0),
      disc = math.min(size.width, size.height) * .3;

  final Size size;
  final Offset center;

  /// A medallion's size, and the disc's.
  final double m;
  final double disc;

  double get rx => math.min(size.width / 2 - m / 2 - PorcelainSpace.s5, size.height * .62);
  double get ry => size.height / 2 - m / 2 - 6;

  Offset at(int i) {
    final a = -math.pi / 2 + i * 2 * math.pi / joinKinds.length;
    return center + Offset(math.cos(a) * rx, math.sin(a) * ry);
  }
}

/// One kind: a white porcelain medallion holding its riso mark in its own pair. It flies out from the a to its place
/// once, then floats; the kind the headline names lifts a little.
class _Medallion extends StatelessWidget {
  const _Medallion({
    required this.index,
    required this.kind,
    required this.g,
    required this.intro,
    required this.word,
    required this.still,
  });
  final int index;
  final ProKind kind;
  final _Geometry g;
  final ValueListenable<double> intro;
  final ValueListenable<int> word;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = partnerRole(kind).palette(c);
    final m = g.m;
    final face = Container(
      width: m,
      height: m,
      decoration: ShapeDecoration(
        shape: CircleBorder(side: BorderSide(color: c.hairline)),
        color: c.card,
        shadows: p.shadows.floatCard,
      ),
      alignment: Alignment.center,
      child: Container(
        width: m * .72,
        height: m * .72,
        decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(
          kind == ProKind.hospital ? RisoGlyph.plus : partnerGlyph(kind),
          size: m * .4,
          color: pal.deep,
          print: pal.print,
          alive: !still,
        ),
      ),
    );
    final lifted = ValueListenableBuilder<int>(
      valueListenable: word,
      child: RepaintBoundary(child: face),
      builder: (context, w, child) => AnimatedScale(
        scale: w == index ? 1.16 : 1,
        duration: const Duration(milliseconds: 550),
        curve: const Cubic(.2, .8, .2, 1),
        child: child,
      ),
    );
    final floating = still
        ? lifted
        : Drift(
            amplitude: 3,
            period: Duration(milliseconds: 6000 + 260 * index),
            phase: index / 7,
            child: lifted,
          );
    final to = g.at(index);
    return ValueListenableBuilder<double>(
      valueListenable: intro,
      child: floating,
      builder: (context, t, child) {
        final k = _T.span(t, .9 + .09 * index, .75);
        final e = const Cubic(.2, .9, .25, 1.12).transform(k);
        final at = Offset.lerp(g.center, to, e)!;
        return Positioned(
          left: at.dx - m / 2,
          top: at.dy - m / 2,
          child: Opacity(
            opacity: _out(_T.span(t, .9 + .09 * index, .3)),
            child: Transform.scale(scale: ui.lerpDouble(.4, 1, _out(k)), child: child),
          ),
        );
      },
    );
  }
}

/// Drawn at paint time only: the soft rings round the disc, the indigo ring drawing once, the champagne hairline and
/// its light, a thread to each kind, and care moving between them as small glazed beads.
class _Threads extends CustomPainter {
  _Threads({
    required this.g,
    required this.loop,
    required this.word,
    required this.still,
    required this.palettes,
    required this.line,
    required this.pro,
    required this.champagne,
    required this.light,
  }) : super(repaint: Listenable.merge([loop, word]));

  final _Geometry g;
  final ValueListenable<double> loop;
  final ValueListenable<int> word;
  final bool still;
  final List<RolePalette> palettes;
  final Color line;
  final Color pro;
  final Color champagne;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final o = g.center;
    final r = g.disc / 2;
    final fill = palettes[0].fill;

    // soft rings, swelling in once
    final swell = _out(_T.span(t, .1, 1.1));
    canvas.drawCircle(o, r * 1.95 * ui.lerpDouble(.7, 1, swell)!, Paint()..color = fill.withValues(alpha: .45 * swell));
    canvas.drawCircle(o, r * 1.45 * ui.lerpDouble(.7, 1, swell)!, Paint()..color = fill.withValues(alpha: .7 * swell));

    // a thread to each kind, drawn out as it flies; the one the headline names in its own colour
    final active = word.value;
    for (var i = 0; i < palettes.length; i++) {
      final k = const Cubic(.2, .9, .25, 1).transform(_T.span(t, .9 + .09 * i, .75));
      if (k <= 0) continue;
      final to = Offset.lerp(o, g.at(i), k)!;
      final from = o + (to - o) / (to - o).distance * (r + 16);
      if ((to - o).distance <= r + 16) continue;
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = i == active && t >= _T.rollFrom ? palettes[i].deep.withValues(alpha: .55) : line
          ..strokeWidth = i == active && t >= _T.rollFrom ? 1.6 : 1.1
          ..strokeCap = StrokeCap.round,
      );
    }

    // the indigo ring draws once round the disc
    final draw = Curves.easeInOutCubic.transform(_T.span(t, .5, .9));
    if (draw > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: o, radius: r + 7),
        -math.pi / 2,
        2 * math.pi * draw,
        false,
        Paint()
          ..color = pro.withValues(alpha: ui.lerpDouble(.9, .55, _T.span(t, 1.4, .6))!)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // the champagne hairline, and its light going round once every 7 s
    final gold = _out(_T.span(t, 1.2, .7));
    if (gold > 0) {
      final rr = r + 15;
      canvas.drawCircle(
        o,
        rr,
        Paint()
          ..color = champagne.withValues(alpha: gold)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      if (!still) {
        final a = -math.pi / 2 + 2 * math.pi * ((t - 1.2) / 7 % 1);
        final sweep = math.pi / 3;
        canvas.drawArc(
          Rect.fromCircle(center: o, radius: rr),
          a - sweep,
          sweep,
          false,
          Paint()
            ..shader = ui.Gradient.sweep(
              o,
              [light.withValues(alpha: 0), light.withValues(alpha: .7 * gold)],
              const [0, 1],
              TileMode.clamp,
              a - sweep,
              a,
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // care moving between them
    if (still || t < _T.packetsFrom) return;
    const travel = 1.7;
    const gap = 1.15;
    for (var n = 0; n < _flows.length; n++) {
      final start = _T.packetsFrom + n * gap;
      final period = _flows.length * gap;
      final local = (t - start) % period;
      if (t < start || local > travel) continue;
      final k = Curves.easeInOutCubic.transform(local / travel);
      final (a, b) = _flows[n];
      final pa = g.at(a), pb = g.at(b);
      final mid = Offset.lerp(pa, pb, .5)!;
      final ctrl = Offset.lerp(mid, o, .45)!;
      final fade = math.sin(math.pi * (local / travel)).clamp(0.0, 1.0);
      final arc = Path()
        ..moveTo(pa.dx, pa.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, pb.dx, pb.dy);
      canvas.drawPath(
        arc,
        Paint()
          ..color = palettes[a].deep.withValues(alpha: .18 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final q = _quad(pa, ctrl, pb, k);
      final bead = palettes[a].deep;
      canvas.drawCircle(
        q + const Offset(0, 1.5),
        5,
        Paint()
          ..color = const Color(0x33000000).withValues(alpha: .18 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      canvas.drawCircle(q, 5.2, Paint()..color = bead.withValues(alpha: .9 * fade));
      canvas.drawCircle(
        q - const Offset(1.4, 1.4),
        1.6,
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .85 * fade),
      );
    }
  }

  static Offset _quad(Offset a, Offset c, Offset b, double t) {
    final u = 1 - t;
    return a * (u * u) + c * (2 * u * t) + b * (t * t);
  }

  @override
  bool shouldRepaint(_Threads old) => old.g.size != g.size || old.still != still;
}
