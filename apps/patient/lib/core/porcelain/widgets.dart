import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'porcelain.dart';
import 'riso_icon.dart';
import 'skeleton.dart';

/// Porcelain's building blocks (docs/design/porcelain/system/components). Every size, colour and shadow comes from
/// the generated tokens.

// ---------------------------------------------------------------------------------------------------------------- press

/// Presses to 97% (150 ms) and answers with a light haptic: "touch answers touch".
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.semanticLabel, this.button = true});

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool button;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      container: true, // its own node: a button never takes its neighbours' words
      button: widget.button,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? .97 : 1,
          duration: porcelainMotion(context) ? PorcelainTimes.press : Duration.zero,
          child: widget.child,
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- buttons

enum CapsuleTone { ink, white, sos }

/// Every button is a capsule (components/Button). Ink is the primary action; white the second; SOS red only in an
/// emergency. [large] is the full-width button docked at the bottom of a screen (56 px, 17 px label).
class CapsuleButton extends StatelessWidget {
  const CapsuleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = CapsuleTone.ink,
    this.icon,
    this.large = false,
    this.expand = false,
    this.semanticLabel,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final CapsuleTone tone;
  final RisoGlyph? icon;
  final bool large;
  final bool expand;
  final String? semanticLabel;

  /// Working on it: the words stay, three dots breathe after them, and taps wait (6-every-screen.md, Loading).
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    // Pro's primary capsules are ink too, as the ProToday board draws them ("Open brief", "Call in"); indigo stays on
    // pills, badges and icon circles.
    final inkFill = c.ink;
    final (bg, fg, shadow) = switch (tone) {
      CapsuleTone.ink => (inkFill, c.inkOn, p.shadows.floatInk),
      CapsuleTone.white => (c.card, c.ink, p.shadows.floatChrome),
      CapsuleTone.sos => (c.sos, const Color(0xFFFFFFFF), p.shadows.floatInk),
    };
    final disabled = onPressed == null && !busy;
    final text = (large ? PorcelainText.row.copyWith(fontSize: 17) : PorcelainText.row).copyWith(
      color: disabled && tone != CapsuleTone.white ? c.inkOn.withValues(alpha: .7) : fg,
    );
    final g = icon;
    return Pressable(
      onTap: busy ? () {} : onPressed,
      semanticLabel: semanticLabel,
      child: Opacity(
        opacity: disabled ? .45 : 1,
        child: Container(
          constraints: BoxConstraints(minHeight: large ? PorcelainSize.buttonHLg : PorcelainSize.buttonH),
          padding: EdgeInsets.fromLTRB(g != null && tone == CapsuleTone.ink ? 8 : 18, 6, 18, 6),
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: bg, shadows: shadow),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (g != null) ...[
                if (tone == CapsuleTone.ink)
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: const Color(0x24FFFFFF), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: RisoIcon(g, size: 20, color: fg, printed: false),
                  )
                else
                  RisoIcon(g, size: 22, color: fg),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(label, style: text, textAlign: TextAlign.center),
              ),
              if (busy) ...[const SizedBox(width: 10), BreathingDots(color: fg)],
            ],
          ),
        ),
      ),
    );
  }
}

/// One answer among a few (components/ChipSelect): a white capsule that fills with a pastel when chosen, the word in
/// its `-deep` pair and a check drawn in. Read as a radio button ("Woman, selected").
class ChoiceCapsule extends StatelessWidget {
  const ChoiceCapsule({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = true,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// Full width, the word at the left (a column of answers); otherwise as wide as its word.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    // Chosen is lilac for patients; in Pro and the partner apps it's the role's own pair (1-roles.md).
    final role = p.role == PorcelainRole.patient ? null : p.palette;
    final chosenFill = role?.fill ?? c.lilac;
    final chosenEdge = role?.deep.withValues(alpha: .22) ?? c.lilacPrint;
    final chosenInk = role?.deep ?? c.lilacDeep;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: quick,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: PorcelainSize.buttonH),
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: selected ? chosenEdge : c.hairline)),
            color: selected ? chosenFill : c.card,
            shadows: selected ? const [] : p.shadows.floatChrome,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Flexible(
                fit: expand ? FlexFit.tight : FlexFit.loose,
                child: Text(label, style: PorcelainText.row.copyWith(color: selected ? chosenInk : c.ink)),
              ),
              AnimatedScale(
                duration: porcelainMotion(context)
                    ? const Duration(milliseconds: 320)
                    : const Duration(microseconds: 1),
                curve: selected ? Curves.easeOutBack : Curves.easeIn,
                scale: selected ? 1 : 0,
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: RisoIcon(RisoGlyph.check, size: 20, color: chosenInk, printed: false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A muted, underlined text link ("Why am I seeing this?", "Not Priya?").
class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: PorcelainText.label.copyWith(
                color: c.muted,
                decoration: TextDecoration.underline,
                decorationColor: c.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white circle with a chevron, top left of every flow step and detail page.
class BackCircle extends StatelessWidget {
  const BackCircle({super.key, required this.onPressed, this.label = 'Back', this.glyph = RisoGlyph.back});

  final VoidCallback? onPressed;
  final String label;
  final RisoGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Pressable(
      onTap: onPressed,
      semanticLabel: label,
      child: Container(
        width: PorcelainSize.touchMin,
        height: PorcelainSize.touchMin,
        decoration: ShapeDecoration(shape: const CircleBorder(), color: p.colors.card, shadows: p.shadows.floatChrome),
        alignment: Alignment.center,
        child: RisoIcon(glyph, size: 20),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- cards

/// A floating white card with a 1 px hairline (radius 24, `float-card`). [hero] is the front card of a stack or a
/// detail page's title card (radius 28, `float-hero`).
class PorcelainCard extends StatelessWidget {
  const PorcelainCard({super.key, required this.child, this.hero = false, this.padding, this.color, this.onTap});

  final Widget child;
  final bool hero;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Muted words alone are a line on the page, never a pale card that reads as switched off.
    final words = child;
    if (onTap == null && color == null && words is PlainWords && (words as PlainWords).quiet) return words;
    final p = Porcelain.of(context);
    final r = hero ? PorcelainRadius.hero : PorcelainRadius.card;
    final card = Container(
      padding: padding ?? const EdgeInsets.all(PorcelainSpace.s5),
      decoration: BoxDecoration(
        color: color ?? p.colors.card,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: p.colors.hairline),
        boxShadow: hero ? p.shadows.floatHero : p.shadows.floatCard,
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

/// A pastel circle behind a row's icon (40 px).
class IconCircle extends StatelessWidget {
  const IconCircle({
    super.key,
    required this.glyph,
    this.kind,
    this.fill,
    this.print,
    this.size = PorcelainSize.iconCircle,
  });

  final RisoGlyph glyph;
  final PorcelainKind? kind;
  final Color? fill;
  final Color? print;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = kind?.palette(c);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill ?? pal?.fill ?? c.stack1, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: size * .55, print: print ?? pal?.print, alive: true),
    );
  }
}

/// Words alone (the screens' `Txt`): a page sets them as a line, never as a card of their own (6, "never filler
/// cards").
abstract interface class PlainWords {
  /// Muted words: a lede or an empty line, never content someone wrote.
  bool get quiet;
}

/// A row that sits in a list card ([ListRow], the screens' `ToggleRow`): a page groups neighbouring ones into one card.
abstract interface class CardRow {
  bool get hasLeading;
}

/// Neighbouring [CardRow]s in one [ListCard], as Porcelain's Detail draws sections; everything else as it is.
List<Widget> groupRows(List<Widget> children) {
  final out = <Widget>[];
  var run = <Widget>[];
  void flush() {
    if (run.isNotEmpty) out.add(ListCard(children: run));
    run = <Widget>[];
  }

  for (final w in children) {
    if (w is CardRow) {
      run.add(w);
    } else {
      flush();
      out.add(w);
    }
  }
  flush();
  return out;
}

/// One row of a list card (components/ListCard).
class ListRow extends StatelessWidget implements CardRow {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.live = false,
    this.below,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  /// Something under the words (a state pill), so it never squeezes them at large text.
  final Widget? below;
  final VoidCallback? onTap;
  final bool chevron;

  /// A live green dot before the subtitle (a queue, a delivery).
  final bool live;

  @override
  bool get hasLeading => leading != null;

  @override
  Widget build(BuildContext context) {
    final trail = trailing;
    if (trail == null) return _row(context, beside: true);
    // a switch or pill beside the words only while every word of the title still fits next to it; at large text on a
    // small phone it sits under them, so a title never breaks inside a word ("An emergen / cy")
    return LayoutBuilder(
      builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        var widest = 0.0;
        for (final w in title.split(RegExp(r'\s+'))) {
          final tp = TextPainter(
            text: TextSpan(text: w, style: PorcelainText.row),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          if (tp.width > widest) widest = tp.width;
          tp.dispose();
        }
        final room =
            box.maxWidth -
            2 * PorcelainSpace.s4 -
            (leading != null ? PorcelainSize.iconCircle + 14 : 0) -
            10 -
            _trailGuess -
            (chevron && onTap != null ? 24 : 0);
        return _row(context, beside: !box.hasBoundedWidth || widest <= room);
      },
    );
  }

  /// About as wide as the switch, the usual trailing part.
  static const _trailGuess = 52.0;

  Widget _row(BuildContext context, {required bool beside}) {
    final c = Porcelain.of(context).colors;
    final lead = leading;
    final sub = subtitle;
    final trail = trailing;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s4, vertical: 14),
      child: Row(
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PorcelainText.row.copyWith(color: c.ink)),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (live) ...[const LiveDot(), const SizedBox(width: 7)],
                      Expanded(
                        child: Text(sub, style: PorcelainText.label.copyWith(color: c.muted)),
                      ),
                    ],
                  ),
                ],
                if (below case final b?) ...[const SizedBox(height: 8), b],
                if (trail != null && !beside) ...[const SizedBox(height: 10), trail],
              ],
            ),
          ),
          if (trail != null && beside) ...[const SizedBox(width: 10), trail],
          if (chevron && onTap != null) ...[
            const SizedBox(width: 6),
            RisoIcon(RisoGlyph.forward, size: 18, color: c.faint, printed: false),
          ],
        ],
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, semanticLabel: title, child: row);
  }
}

/// Rows in one white card, each hairline divider indented to the words of the row under it: 70 px past an icon, the
/// row's own 16 px at a row without one (a divider never starts in the middle of a row's words).
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children, this.indent});

  final List<Widget> children;

  /// One indent for every divider; left out, each follows the row under it.
  final double? indent;

  static double _to(Widget below) => below is CardRow && !(below as CardRow).hasLeading ? PorcelainSpace.s4 : 70.0;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Container(
            height: 1,
            margin: EdgeInsets.only(left: indent ?? _to(children[i])),
            color: c.hairline,
          ),
        );
      }
      items.add(children[i]);
    }
    return PorcelainCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
      ),
    );
  }
}

/// A pastel tile (components/Tile): the body's chat, ApneDoctors Mind, her space.
class PastelTile extends StatelessWidget {
  const PastelTile({super.key, required this.label, required this.body, required this.palette, this.mark, this.onTap});

  final String label;
  final String body;
  final RolePalette palette;
  final Widget? mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = mark;
    final tile = Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: palette.fill, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: PorcelainText.caption.copyWith(color: palette.deep)),
              ),
              ?m,
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600, height: 20 / 15),
          ),
        ],
      ),
    );
    return onTap == null ? tile : Pressable(onTap: onTap, semanticLabel: '$label. $body', child: tile);
  }
}

// ------------------------------------------------------------------------------------------------------- pills, badges

/// A role's pill in a top bar ("Pro, Dr Mehta", "Lab, City Diagnostics") or a plan badge (components/RoleBadge).
class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.label, required this.palette});

  final String label;
  final RolePalette palette;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
    decoration: ShapeDecoration(shape: const StadiumBorder(), color: palette.fill),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: palette.deep, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: PorcelainText.caption.copyWith(color: palette.deep, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// A small pastel pill ("Now", "Check this", "With Dr Mehta"). [now] adds the breathing vermilion dot.
class KindPill extends StatelessWidget {
  const KindPill({super.key, required this.label, required this.palette, this.now = false});

  final String label;
  final RolePalette palette;
  final bool now;

  // A pill is as wide as its words, even in a column that stretches its children (a page's hero): it sits at the start.
  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    heightFactor: 1,
    child: Container(
      constraints: const BoxConstraints(minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: palette.fill, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (now) ...[const NowDot(), const SizedBox(width: 7)],
          Flexible(
            child: Text(
              label,
              style: PorcelainText.caption.copyWith(color: palette.deep, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Repeats an animation while motion is allowed. [builder] runs only when the loop starts or stops, never per frame:
/// with the running loop it returns pieces that move themselves in the render layer (a painter or a shift listening
/// to it), so a loop never rebuilds or re-lays out the page it sits on; with null it returns the still state.
class _Loop extends StatefulWidget {
  const _Loop({required this.period, required this.builder, this.calmAtNight = false});

  final Duration period;
  final Widget Function(BuildContext, Animation<double>? loop) builder;

  /// Stops at night (2-motion.md, 8: "after 10pm, floating stops").
  final bool calmAtNight;

  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = porcelainMotion(context) && !(widget.calmAtNight && Porcelain.of(context).night);
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Its own layer: a loop redraws only itself, never the page around it (a still page repaints nothing).
  @override
  Widget build(BuildContext context) => RepaintBoundary(child: widget.builder(context, _c.isAnimating ? _c : null));
}

/// Shifts its child up and down with [loop] at paint time: no rebuild, no layout, and the child (on its own layer)
/// is never redrawn, only moved. Taps and screen readers follow it.
class _Shift extends SingleChildRenderObjectWidget {
  const _Shift({required this.loop, required this.dy, required super.child});

  final Animation<double> loop;
  final double Function(double t) dy;

  @override
  _RenderShift createRenderObject(BuildContext context) => _RenderShift(loop, dy);

  @override
  void updateRenderObject(BuildContext context, _RenderShift r) => r
    ..loop = loop
    ..dy = dy;
}

class _RenderShift extends RenderProxyBox {
  _RenderShift(this._loop, this.dy);

  Animation<double> _loop;
  double Function(double t) dy;

  set loop(Animation<double> v) {
    if (identical(v, _loop)) return;
    if (attached) {
      _loop.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _loop = v;
    markNeedsPaint();
  }

  Offset get _by => Offset(0, dy(_loop.value));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _loop.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _loop.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset + _by);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child != null &&
      result.addWithPaintOffset(
        offset: _by,
        position: position,
        hitTest: (result, at) => child!.hitTest(result, position: at),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.translateByDouble(0, _by.dy, 0, 1);
}

/// A caret that blinks without rebuilding anything: the blink is a fade in the render layer on its own layer, so a
/// field inside a LayoutBuilder never re-lays out and redraws its page every frame while it waits. [clock] repeats
/// 0..1 and the caret shows for its first [on] part; null (reduced motion) keeps it on.
class BlinkCaret extends StatelessWidget {
  const BlinkCaret({super.key, required this.clock, required this.child, this.on = .5});

  final Animation<double>? clock;
  final double on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = this.clock;
    if (clock == null) return child;
    return RepaintBoundary(
      child: FadeTransition(opacity: clock.drive(_Blink(on)), child: child),
    );
  }
}

class _Blink extends Animatable<double> {
  const _Blink(this.on);
  final double on;

  @override
  double transform(double t) => t < on ? 1 : 0;
}

/// The live dot: green, with a ring that grows and fades every 1.8 s (queues, deliveries, collectors).
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, this.size = 7});

  final double size;

  @override
  Widget build(BuildContext context) {
    final live = Porcelain.of(context).colors.live;
    final dot = DecoratedBox(
      decoration: BoxDecoration(color: live, shape: BoxShape.circle),
    );
    return SizedBox.square(
      dimension: size,
      child: _Loop(
        period: PorcelainTimes.pulse,
        builder: (context, loop) => loop == null ? dot : CustomPaint(painter: _LivePainter(live, loop), child: dot),
      ),
    );
  }
}

/// The live dot's ring, painted from the loop (no rebuild a frame).
class _LivePainter extends CustomPainter {
  _LivePainter(this.colour, this.loop) : super(repaint: loop);

  final Color colour;
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final k = Curves.easeOut.transform(loop.value);
    final alpha = .6 * (1 - k);
    if (alpha <= 0) return;
    canvas.drawCircle(
      size.center(Offset.zero),
      size.shortestSide / 2 * (1 + 1.6 * k),
      Paint()..color = colour.withValues(alpha: colour.a * alpha),
    );
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.colour != colour || old.loop != loop;
}

/// The new dot: vermilion and still, on something that arrived since you last looked.
class NewDot extends StatelessWidget {
  const NewDot({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'New',
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: Porcelain.of(context).colors.brand, shape: BoxShape.circle),
    ),
  );
}

/// The Now dot: vermilion, breathing (2.6 s).
class NowDot extends StatelessWidget {
  const NowDot({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = Porcelain.of(context).colors.brand;
    return _Loop(
      period: PorcelainTimes.breathe,
      builder: (context, loop) => loop == null
          // still: fully in, as it rests
          ? Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: brand, shape: BoxShape.circle),
            )
          : CustomPaint(size: const Size.square(7), painter: _BreathPainter(brand, loop)),
    );
  }
}

/// The Now dot breathing, painted from the loop (no rebuild a frame).
class _BreathPainter extends CustomPainter {
  _BreathPainter(this.colour, this.loop) : super(repaint: loop);

  final Color colour;
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final k = .5 - .5 * math.cos(loop.value * 2 * math.pi);
    canvas.drawCircle(
      size.center(Offset.zero),
      size.shortestSide / 2 * (.85 + .15 * k),
      Paint()..color = colour.withValues(alpha: colour.a * (.45 + .55 * k)),
    );
  }

  @override
  bool shouldRepaint(_BreathPainter old) => old.colour != colour || old.loop != loop;
}

/// Floats a card a few pixels (3 for lists and tiles, 5 for the front card), on its own phase so cards never move
/// together. Stops with reduced motion and at night.
class Drift extends StatelessWidget {
  const Drift({
    super.key,
    required this.child,
    this.amplitude = 3,
    this.period = const Duration(seconds: 7),
    this.phase = 0,
  });

  final Widget child;
  final double amplitude;
  final Duration period;

  /// 0..1, where in the loop this card starts.
  final double phase;

  // The card is drawn once on its own layer and only moved at paint time: floating costs one offset a frame, never a
  // rebuild, a layout or a redraw of the card or the page.
  @override
  Widget build(BuildContext context) => _Loop(
    period: period,
    calmAtNight: true,
    builder: (context, loop) => loop == null
        ? child
        : _Shift(
            loop: loop,
            dy: (t) => -amplitude * (.5 - .5 * math.cos(((t + phase) % 1) * 2 * math.pi)),
            child: RepaintBoundary(child: child),
          ),
  );
}

/// Done: the mint pill whose check draws itself, with Undo while undo is possible (components/Button, Taken).
class TakenPill extends StatefulWidget {
  const TakenPill({super.key, required this.label, this.onUndo});

  final String label;
  final VoidCallback? onUndo;

  @override
  State<TakenPill> createState() => _TakenPillState();
}

class _TakenPillState extends State<TakenPill> with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(vsync: this, duration: PorcelainTimes.draw);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (_draw.value == 0) _draw.forward();
    } else {
      _draw.value = 1;
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final undo = widget.onUndo;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.mint),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AnimatedBuilder(
                animation: _draw,
                builder: (context, _) => CustomPaint(
                  size: const Size.square(22),
                  painter: _CheckPainter(Curves.easeOut.transform(_draw.value), c.inkOn),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(widget.label, style: PorcelainText.row.copyWith(color: c.mintDeep)),
            ),
            if (undo != null)
              Pressable(
                onTap: undo,
                semanticLabel: 'Undo',
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card),
                  alignment: Alignment.center,
                  child: Text(
                    'Undo',
                    style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final path = Path()
      ..moveTo(5, 12.5)
      ..lineTo(9.5, 17)
      ..lineTo(19, 7.5);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// The step dots of a flow (the current one stretched to 18 px).
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      container: true,
      label: 'Step ${step + 1} of $total',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            AnimatedContainer(
              duration: porcelainMotion(context) ? const Duration(milliseconds: 400) : Duration.zero,
              width: i == step ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == step ? c.ink : c.dotIdle, borderRadius: BorderRadius.circular(3)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A three- (or two-) part capsule: Ask / Do / Automations, Day / Night / Auto, Off / Ask first / Allowed.
class SegmentedCapsule<T> extends StatelessWidget {
  const SegmentedCapsule({super.key, required this.options, required this.selected, required this.onChanged});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.stack1),
      child: Row(
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Semantics(
                selected: value == selected,
                child: Pressable(
                  onTap: () => onChanged(value),
                  semanticLabel: label,
                  child: AnimatedContainer(
                    duration: porcelainMotion(context) ? PorcelainTimes.quick : Duration.zero,
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: value == selected ? c.ink : const Color(0x00000000),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: PorcelainText.label.copyWith(
                        color: value == selected ? c.inkOn : c.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A vertical line of beads: done in ink, the current one live, the next ones hairline rings. Red only while
/// something waits (the critical-value chain). Used for a sample's journey, refunds, claims, a hospital stay.
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.steps, required this.current, this.waitingRed = false});

  final List<(String, String?)> steps;

  /// The step now happening (all before it are done).
  final int current;
  final bool waitingRed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 22,
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      _Bead(state: i < current ? 0 : (i == current ? 1 : 2), red: waitingRed && i == current),
                      if (i < steps.length - 1)
                        Expanded(child: Container(width: 1.5, color: i < current ? c.ink : c.hairlineStrong)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(steps[i].$1, style: PorcelainText.row.copyWith(color: i <= current ? c.ink : c.muted)),
                        if (steps[i].$2 case final s?) Text(s, style: PorcelainText.label.copyWith(color: c.muted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bead extends StatelessWidget {
  const _Bead({required this.state, this.red = false});

  /// 0 done, 1 now, 2 next.
  final int state;
  final bool red;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (state == 1) {
      return SizedBox(
        width: 14,
        height: 14,
        child: Center(child: red ? _RedDot(color: c.sos) : const LiveDot(size: 10)),
      );
    }
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: state == 0 ? c.ink : c.card,
        border: state == 2 ? Border.all(color: c.hairlineStrong, width: 1.5) : null,
      ),
    );
  }
}

class _RedDot extends StatelessWidget {
  const _RedDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// "Switches on soon": a lilac card for something waiting on the founder (a key, a partner). Never faked: it names
/// what's missing and offers the manual way.
class SoonCard extends StatelessWidget {
  const SoonCard({super.key, required this.title, required this.line, this.manual, this.onManual});

  final String title;
  final String line;
  final String? manual;
  final VoidCallback? onManual;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = manual;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.lilac, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RisoIcon(RisoGlyph.clock, size: 22, color: c.lilacDeep, print: c.lilacPrint),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: PorcelainText.row.copyWith(color: c.lilacDeep)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(line, style: PorcelainText.sub.copyWith(color: c.lilacDeep)),
          if (m != null) ...[
            const SizedBox(height: 12),
            CapsuleButton(label: m, onPressed: onManual, tone: CapsuleTone.white),
          ],
        ],
      ),
    );
  }
}

/// "Offline. Your medicines still work.": the small capsule under the top bar.
class OfflinePill extends StatelessWidget {
  const OfflinePill({super.key, this.label = 'Offline. Your medicines still work.'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: p.colors.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: p.colors.faint, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label, style: PorcelainText.caption.copyWith(color: p.colors.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A page's first moments: the parts built while it opens rise in ([Entrance]); a part built later (scrolled into view,
/// arrived from the network) is simply there, so a screen enters once per visit (Porcelain's motion, rule 1). Without
/// one around it, an [Entrance] always rises.
class EntranceWindow extends StatefulWidget {
  const EntranceWindow({super.key, required this.child});

  final Widget child;

  /// Whether a part built now still rises in.
  static bool isOpen(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_EntranceOpen>()?.window._open ?? true;

  @override
  State<EntranceWindow> createState() => _EntranceWindowState();
}

class _EntranceWindowState extends State<EntranceWindow> {
  var _open = true;
  Timer? _close;

  @override
  void initState() {
    super.initState();
    // the first frame and a few after it (what the phone already had, read as the page opens)
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _close = Timer(const Duration(milliseconds: 120), () => _open = false);
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EntranceOpen(window: this, child: widget.child);
}

class _EntranceOpen extends InheritedWidget {
  const _EntranceOpen({required this.window, required super.child});

  final _EntranceWindowState window;

  @override
  bool updateShouldNotify(_EntranceOpen old) => false;
}

/// A screen's one entrance: its parts rise in reading order (16 px up, fade, 0.7 s, 70–100 ms apart), once per visit.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.index, required this.child, this.step = const Duration(milliseconds: 80)});

  final int index;
  final Widget child;
  final Duration step;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  // the wait before it rises is the first part of its own animation: no timer is left behind if the page goes first
  late final Duration _wait = widget.step * widget.index;
  late final AnimationController _c = AnimationController(vsync: this, duration: _wait + PorcelainTimes.enter);
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_wait.inMicroseconds / _c.duration!.inMicroseconds, 1, curve: PorcelainCurves.easeOutSoft),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // a part that comes later (scrolled into view, arrived from the network) is simply there: once per visit
    if (!porcelainMotion(context) || !EntranceWindow.isOpen(context)) {
      _c.value = 1;
      return;
    }
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) {
      final t = _t.value;
      // a screen reader hears every part at once, while it rises
      return Opacity(
        opacity: t,
        alwaysIncludeSemantics: true,
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
      );
    },
  );
}
