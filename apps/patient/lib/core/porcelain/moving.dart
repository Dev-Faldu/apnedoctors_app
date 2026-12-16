import 'dart:async';

import 'package:flutter/widgets.dart';

import 'porcelain.dart';
import 'widgets.dart';

/// Porcelain's moving pieces from the Today board (docs/design/porcelain/canvas/Main.dc.html): the float stack, the
/// rotating top pill and the rolling line. Each stops with reduced motion.

// ---------------------------------------------------------------------------------------------------------- float stack

/// The Now card on two slivers (components/FloatStack): `stack-2` 20 px above and 28 px in, `stack-1` 10 px above
/// and 14 px in, the front card drifting 5 px. Swipe through the cards; "1 of N" and the dots follow.
class FloatStack extends StatefulWidget {
  const FloatStack({super.key, required this.cards, this.onPage, this.page, this.marks});

  /// The front cards, in order (each is laid out inside a hero card).
  final List<Widget> cards;
  final ValueChanged<int>? onPage;

  /// The card in front, when the screen steers it (G17 moves on after a card is done); null lets swipes decide.
  final int? page;

  /// Each card's dot under the stack: true done (mint), false put away (hollow), null still open.
  final List<bool?>? marks;

  @override
  State<FloatStack> createState() => _FloatStackState();
}

class _FloatStackState extends State<FloatStack> {
  var _page = 0;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final n = widget.cards.length;
    final page = (widget.page ?? _page).clamp(0, n - 1);
    final marks = widget.marks;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: -20,
                left: 28,
                right: 28,
                bottom: 40,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.stack2,
                    borderRadius: BorderRadius.circular(PorcelainRadius.card),
                    border: Border.all(color: c.hairlineStrong),
                  ),
                ),
              ),
              Positioned(
                top: -10,
                left: 14,
                right: 14,
                bottom: 20,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.stack1,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: c.hairlineStrong),
                  ),
                ),
              ),
              Drift(
                amplitude: 5,
                period: const Duration(seconds: 6),
                child: PorcelainCard(
                  hero: true,
                  padding: EdgeInsets.zero,
                  child: _StackPages(
                    index: page,
                    cards: widget.cards,
                    onPage: (i) {
                      setState(() => _page = i);
                      widget.onPage?.call(i);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        if (n > 1) ...[
          const SizedBox(height: 14),
          Semantics(
            label: '${page + 1} of $n',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  AnimatedContainer(
                    duration: porcelainMotion(context) ? const Duration(milliseconds: 400) : Duration.zero,
                    width: i == page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: switch (marks != null && i < marks.length ? marks[i] : null) {
                        _ when i == page => c.ink,
                        true => c.mintDeep,
                        false => const Color(0x00000000),
                        null => c.dotIdle,
                      },
                      border: marks != null && i < marks.length && marks[i] == false && i != page
                          ? Border.all(color: c.dotIdle, width: 1.2)
                          : null,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The front card's pages: one at a time, a sideways swipe moves to the next or the previous, and the card's height
/// eases to fit (each card is built once).
class _StackPages extends StatelessWidget {
  const _StackPages({required this.index, required this.cards, required this.onPage});

  final int index;
  final List<Widget> cards;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final motion = porcelainMotion(context);
    final n = cards.length;
    return GestureDetector(
      onHorizontalDragEnd: n < 2
          ? null
          : (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -80 && index < n - 1) onPage(index + 1);
              if (v > 80 && index > 0) onPage(index - 1);
            },
      child: _MaybeAnimatedSize(
        motion: motion,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: motion ? PorcelainTimes.glide : Duration.zero,
          switchInCurve: PorcelainCurves.easeOutSoft,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [
              for (final w in previous) Positioned(left: 0, right: 0, top: 0, child: w),
              ?current,
            ],
          ),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(a),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(index),
            child: Padding(padding: const EdgeInsets.all(PorcelainSpace.s5), child: cards[index]),
          ),
        ),
      ),
    );
  }
}

/// Eases a size change on Porcelain's glide; with motion off, the new size is simply taken (an AnimatedSize with no
/// duration would re-dirty itself during layout).
class _MaybeAnimatedSize extends StatelessWidget {
  const _MaybeAnimatedSize({required this.motion, required this.alignment, required this.child});

  final bool motion;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => motion
      ? AnimatedSize(
          duration: PorcelainTimes.glide,
          curve: PorcelainCurves.easeOutSoft,
          alignment: alignment,
          child: child,
        )
      : child;
}

/// "1 of 4" in the corner of a front card.
class StackCount extends StatelessWidget {
  const StackCount({super.key, required this.index, required this.total});

  final int index;
  final int total;

  @override
  Widget build(BuildContext context) =>
      Text('${index + 1} of $total', style: PorcelainText.caption.copyWith(color: Porcelain.of(context).colors.muted));
}

// -------------------------------------------------------------------------------------------------------- rotating pill

/// Today's top-left pill (components/RotatingPill): cycles its faces every 4.2 s, crossfading up while its width eases
/// to fit; a touch pauses it for 9 s; a sideways swipe changes it. Dots under it follow.
class RotatingPill extends StatefulWidget {
  const RotatingPill({super.key, required this.faces, this.onTap});

  /// Each face's content and its label for screen readers.
  final List<(Widget, String)> faces;
  final ValueChanged<int>? onTap;

  @override
  State<RotatingPill> createState() => _RotatingPillState();
}

class _RotatingPillState extends State<RotatingPill> {
  var _i = 0;
  Timer? _timer;
  DateTime? _pausedUntil;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (porcelainMotion(context) && widget.faces.length > 1) {
      _timer = Timer.periodic(PorcelainTimes.rotate, (_) {
        final until = _pausedUntil;
        if (until != null && DateTime.now().isBefore(until)) return;
        if (mounted) setState(() => _i = (_i + 1) % widget.faces.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pause() => _pausedUntil = DateTime.now().add(const Duration(seconds: 9));

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    final (face, label) = widget.faces[_i];
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTapDown: (_) => _pause(),
            onHorizontalDragEnd: (d) {
              _pause();
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 50) return;
              setState(() => _i = (_i + (v < 0 ? 1 : -1)) % widget.faces.length);
            },
            child: Pressable(
              onTap: widget.onTap == null ? null : () => widget.onTap!(_i),
              semanticLabel: label,
              child: Container(
                height: 48,
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: c.card,
                  shadows: p.shadows.floatChrome,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: _MaybeAnimatedSize(
                    motion: motion,
                    alignment: Alignment.centerLeft,
                    child: AnimatedSwitcher(
                      duration: motion ? PorcelainTimes.glide : Duration.zero,
                      switchInCurve: PorcelainCurves.easeOutSoft,
                      switchOutCurve: PorcelainCurves.easeOutSoft,
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: Offset(0, child.key == ValueKey(_i) ? .35 : -.35),
                            end: Offset.zero,
                          ).animate(a),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(_i),
                        child: SizedBox(height: 48, child: Center(widthFactor: 1, child: face)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.faces.length > 1) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var k = 0; k < widget.faces.length; k++) ...[
                    if (k > 0) const SizedBox(width: 4),
                    AnimatedContainer(
                      duration: motion ? const Duration(milliseconds: 400) : Duration.zero,
                      width: k == _i ? 12 : 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: k == _i ? c.ink : c.dotIdle,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- rolling text

/// A line whose words roll up and change, with a pastel brushstroke drawing under them (components/RollingText):
/// each roll is 0.7 s on the a's curve, the stroke draws over 0.8 s starting 0.35 s later. Reduced motion shows the
/// first line, still, with its stroke. Off screen it stops.
class RollingText extends StatefulWidget {
  const RollingText({
    super.key,
    required this.lines,
    required this.style,
    this.every = const Duration(milliseconds: 3200),
    this.strokeWidth = 5,
  });

  /// Each line and its brushstroke colour (the kind's print).
  final List<(String, Color)> lines;
  final TextStyle style;
  final Duration every;
  final double strokeWidth;

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText> with TickerProviderStateMixin {
  var _i = 0;
  Timer? _timer;
  late final AnimationController _roll = AnimationController(vsync: this, duration: PorcelainTimes.enter, value: 1);
  late final AnimationController _stroke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (porcelainMotion(context) && widget.lines.length > 1) {
      _timer = Timer.periodic(widget.every, (_) => _next());
    } else {
      _roll.value = 1;
      _stroke.value = 1;
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() => _i = (_i + 1) % widget.lines.length);
    _stroke.value = 0;
    _roll.forward(from: 0);
    _strokeLater?.cancel();
    _strokeLater = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _stroke.forward(from: 0);
    });
  }

  /// The stroke follows the words a beat later; cancelled with the line, so nothing is left running.
  Timer? _strokeLater;

  @override
  void dispose() {
    _timer?.cancel();
    _strokeLater?.cancel();
    _roll.dispose();
    _stroke.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // With large text the line wraps and stays still: rolling words someone has to read at 200% helps nobody.
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(16) / 16 > 1.3) {
      final (text, colour) = widget.lines[_i];
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.only(bottom: widget.strokeWidth + 6),
          child: CustomPaint(
            painter: _BrushPainter(colour, 1, widget.strokeWidth),
            child: Text(text, style: widget.style),
          ),
        ),
      );
    }
    final lineH = scaler.scale(widget.style.fontSize ?? 16) * (widget.style.height ?? 1.3);
    final prev = (_i - 1 + widget.lines.length) % widget.lines.length;
    return Semantics(
      liveRegion: true,
      label: widget.lines[_i].$1,
      child: ExcludeSemantics(
        child: ClipRect(
          child: SizedBox(
            height: lineH + widget.strokeWidth + 8,
            child: AnimatedBuilder(
              animation: Listenable.merge([_roll, _stroke]),
              builder: (context, _) {
                final t = PorcelainCurves.roll.transform(_roll.value);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (t < 1)
                      Transform.translate(
                        offset: Offset(0, -1.1 * lineH * t),
                        child: Opacity(opacity: 1 - t, child: _line(widget.lines[prev], 1)),
                      ),
                    Transform.translate(
                      offset: Offset(0, 1.1 * lineH * (1 - t)),
                      child: Opacity(opacity: t, child: _line(widget.lines[_i], _stroke.value)),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _line((String, Color) line, double stroke) => CustomPaint(
    painter: _BrushPainter(line.$2, Curves.easeOut.transform(stroke), widget.strokeWidth),
    child: Text(line.$1, style: widget.style, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

/// The brushstroke under a rolling line: `M2 8 C70 2 170 2 298 7` on a 300 × 12 box, scaled to the text, drawn in
/// from left to right.
class _BrushPainter extends CustomPainter {
  _BrushPainter(this.color, this.t, this.width);

  final Color color;
  final double t;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    // Under the words, as on the board (the stroke's box sits 8 px below the text at 46 px, scaled to this size).
    final sx = size.width * .96 / 300;
    final top = size.height + 1;
    final k = width / 9;
    final path = Path()
      ..moveTo(2 * sx, top + 4 * k)
      ..cubicTo(70 * sx, top + 1 * k, 170 * sx, top + 1 * k, 298 * sx, top + 3.5 * k);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_BrushPainter old) => old.t != t || old.color != color;
}
