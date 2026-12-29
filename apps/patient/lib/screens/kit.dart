// The frontend kit: the pieces every screen of the five apps is built from, on top of Porcelain
// (lib/core/porcelain). Screens never type a colour, size or shadow; they read Porcelain.of(context) and use these.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../core/porcelain/porcelain.dart';
import '../core/porcelain/riso_icon.dart';
import '../core/porcelain/scaffolds.dart';
import '../core/porcelain/widgets.dart';
import 'live.dart';

export '../core/porcelain/members.dart';
export '../core/porcelain/moving.dart';
export '../core/porcelain/porcelain.dart';
export '../core/porcelain/riso_icon.dart';
export '../core/porcelain/scaffolds.dart';
export '../core/porcelain/skeleton.dart';
export '../core/porcelain/wheel.dart';
export '../core/porcelain/widgets.dart';
export 'kit_health.dart';
export 'live.dart';

// ----------------------------------------------------------------------------------------------------------- moving

/// Opens another screen by its plan ID ("G7", "TODAY", "P12"). In the real app ([LiveWorld]) the app decides how.
void to(BuildContext context, String id) {
  final live = LiveWorld.read(context);
  if (live != null && live.go(context, id)) return;
  GoRouter.maybeOf(context)?.push('/s/$id');
}

/// Back to where you came from.
void back(BuildContext context) => Navigator.maybeOf(context)?.maybePop();

/// Back to the screen [id] if it's under this one (the pad back to the day), else opens it.
void backTo(BuildContext context, String id) {
  final nav = Navigator.maybeOf(context);
  if (nav == null) return;
  var found = false;
  nav.popUntil((r) {
    if (r.settings.name == '/s/$id') found = true;
    return found || r.isFirst;
  });
  if (!found) to(context, id);
}

/// Returns a tap that opens [id].
VoidCallback toId(BuildContext context, String id) =>
    () => to(context, id);

/// The sample world's network: things that arrive [at] these moments after the screen opens, one after another
/// ([builder] gets how many are in). The real app swaps this for its reads; the skeletons stay the same.
class SampleArrival extends StatefulWidget {
  const SampleArrival({super.key, required this.at, required this.builder});

  final List<Duration> at;
  final Widget Function(BuildContext context, int arrived) builder;

  @override
  State<SampleArrival> createState() => _SampleArrivalState();
}

class _SampleArrivalState extends State<SampleArrival> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: widget.at.fold<Duration>(Duration.zero, (a, b) => b > a ? b : a) + const Duration(milliseconds: 1),
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_tick);
  var _arrived = 0;

  void _tick() {
    final now = _clock.lastElapsedDuration ?? Duration.zero;
    final n = _clock.isCompleted ? widget.at.length : widget.at.where((d) => d <= now).length;
    if (n != _arrived) setState(() => _arrived = n);
  }

  @override
  void initState() {
    super.initState();
    _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _arrived);
}

// ------------------------------------------------------------------------------------------------------------- words

enum _K { display, greeting, title, headline, row, body, sub, label, caption }

/// Words in Porcelain's type: `Txt.body('…')`, `Txt.label('…', muted: true)`.
class Txt extends StatelessWidget implements PlainWords {
  const Txt(
    this.text, {
    super.key,
    this.muted = false,
    this.center = false,
    this.color,
    this.bold = false,
    this.tabular = false,
  }) : _k = _K.body;
  const Txt.display(this.text, {super.key, this.muted = false, this.center = false, this.color, this.tabular = false})
    : _k = _K.display,
      bold = false;
  const Txt.greeting(this.text, {super.key, this.muted = false, this.center = false, this.color})
    : _k = _K.greeting,
      bold = false,
      tabular = false;
  const Txt.title(this.text, {super.key, this.muted = false, this.center = false, this.color, this.tabular = false})
    : _k = _K.title,
      bold = false;
  const Txt.headline(this.text, {super.key, this.muted = false, this.center = false, this.color, this.tabular = false})
    : _k = _K.headline,
      bold = false;
  const Txt.row(this.text, {super.key, this.muted = false, this.center = false, this.color, this.tabular = false})
    : _k = _K.row,
      bold = false;
  const Txt.sub(
    this.text, {
    super.key,
    this.muted = false,
    this.center = false,
    this.color,
    this.bold = false,
    this.tabular = false,
  }) : _k = _K.sub;
  const Txt.label(
    this.text, {
    super.key,
    this.muted = false,
    this.center = false,
    this.color,
    this.bold = false,
    this.tabular = false,
  }) : _k = _K.label;
  const Txt.caption(
    this.text, {
    super.key,
    this.muted = true,
    this.center = false,
    this.color,
    this.bold = false,
    this.tabular = false,
  }) : _k = _K.caption;

  final String text;
  final _K _k;
  final bool muted;

  @override
  bool get quiet => muted;
  final bool center;
  final Color? color;
  final bool bold;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final base = switch (_k) {
      _K.display => PorcelainText.display,
      _K.greeting => PorcelainText.greeting,
      _K.title => PorcelainText.title,
      _K.headline => PorcelainText.headline,
      _K.row => PorcelainText.row,
      _K.body => PorcelainText.body,
      _K.sub => PorcelainText.sub,
      _K.label => PorcelainText.label,
      _K.caption => PorcelainText.caption,
    };
    var s = base.copyWith(color: color ?? (muted ? c.muted : c.ink));
    if (bold) s = s.copyWith(fontWeight: FontWeight.w600);
    if (tabular) s = s.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final t = Text(text, style: s, textAlign: center ? TextAlign.center : null);
    return _k == _K.greeting || _k == _K.display || _k == _K.title ? Semantics(header: true, child: t) : t;
  }
}

/// A section: its title and what's under it.
class Section extends StatelessWidget {
  const Section(this.title, {super.key, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(child: SectionTitle(title)),
          if (trailing case final t?) Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
        ],
      ),
      child,
    ],
  );
}

/// A column of widgets with a gap between each.
class Stacked extends StatelessWidget {
  const Stacked(this.children, {super.key, this.gap = 12, this.cross = CrossAxisAlignment.stretch});

  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment cross;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: cross, mainAxisSize: MainAxisSize.min, spacing: gap, children: children);
}

/// Capsules or chips that wrap onto more lines.
class Wrapped extends StatelessWidget {
  const Wrapped(this.children, {super.key, this.gap = 8});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Wrap(spacing: gap, runSpacing: gap, children: children);
}

/// "Why am I seeing this?": the reason a card is on Today, opened in place.
class WhyLink extends StatefulWidget {
  const WhyLink(this.reason, {super.key, this.label = 'Why am I seeing this?'});

  final String reason;
  final String label;

  @override
  State<WhyLink> createState() => _WhyLinkState();
}

class _WhyLinkState extends State<WhyLink> {
  var _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextLink(label: widget.label, onPressed: () => setState(() => _open = !_open)),
      AnimatedSize(
        duration: porcelainMotion(context) ? PorcelainTimes.glide : const Duration(microseconds: 1),
        child: _open
            ? Padding(padding: const EdgeInsets.only(top: 4), child: Txt.label(widget.reason, muted: true))
            : const SizedBox(width: double.infinity),
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------ inputs

/// A white card that holds a text field (the name card, a search, a note).
class PzInput extends StatelessWidget {
  const PzInput({
    super.key,
    this.hint,
    this.initial,
    this.lines = 1,
    this.icon,
    this.big = false,
    this.autofocus = false,
    this.controller,
    this.onChanged,
    this.keyboardType,
  });

  final String? hint;
  final String? initial;
  final int lines;
  final RisoGlyph? icon;
  final bool big;
  final bool autofocus;

  /// The real app's field: what's typed, and each change.
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = (big ? PorcelainText.title : PorcelainText.body).copyWith(color: c.ink);
    final g = icon;
    return Container(
      constraints: BoxConstraints(minHeight: big ? 64 : 52),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(lines > 1 ? PorcelainRadius.card : 20),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatChrome,
      ),
      child: Row(
        crossAxisAlignment: lines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (g != null) ...[RisoIcon(g, size: 20, color: c.muted), const SizedBox(width: 10)],
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: controller ?? (initial == null ? null : TextEditingController(text: initial)),
                onChanged: onChanged,
                keyboardType: keyboardType,
                autofocus: autofocus,
                minLines: lines,
                maxLines: lines == 1 ? 1 : null,
                style: style,
                cursorColor: c.ink,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: style.copyWith(color: c.faint),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A capsule that looks like a field and opens something (search, a picker).
class FieldCapsule extends StatelessWidget {
  const FieldCapsule({super.key, required this.label, this.icon = RisoGlyph.search, this.onTap, this.value});

  final String label;
  final RisoGlyph icon;
  final VoidCallback? onTap;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          children: [
            RisoIcon(icon, size: 20, color: c.muted),
            const SizedBox(width: 10),
            Expanded(child: value == null ? Txt.sub(label, muted: true) : Txt(value!)),
          ],
        ),
      ),
    );
  }
}

/// An on/off switch: ink when on.
class PzToggle extends StatefulWidget {
  const PzToggle({super.key, this.on = false, this.onChanged, this.label});

  final bool on;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  State<PzToggle> createState() => _PzToggleState();
}

class _PzToggleState extends State<PzToggle> {
  late var _on = widget.on;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    // its own node, so a card with one switch doesn't take the switch's state for all its words
    return Semantics(
      container: true,
      toggled: _on,
      label: widget.label,
      child: Pressable(
        onTap: () {
          setState(() => _on = !_on);
          widget.onChanged?.call(_on);
        },
        child: SizedBox(
          width: 52,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: d,
              width: 50,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: _on ? c.ink : c.stack2),
              child: AnimatedAlign(
                duration: d,
                alignment: _on ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A list row with a switch.
class ToggleRow extends StatelessWidget implements CardRow {
  const ToggleRow(this.title, {super.key, this.subtitle, this.on = false, this.glyph, this.kind, this.onChanged});

  final String title;
  final String? subtitle;
  final bool on;
  final RisoGlyph? glyph;
  final PorcelainKind? kind;

  /// Flipped by the person; without it the switch only shows its state.
  final ValueChanged<bool>? onChanged;

  @override
  bool get hasLeading => glyph != null;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return ListRow(
      title: title,
      subtitle: subtitle,
      leading: glyph == null ? null : IconCircle(glyph: glyph!, kind: kind),
      trailing: PzToggle(on: on, label: title, onChanged: change),
      // the whole row flips it, as a person taps the words (the switch stays its own node for a screen reader)
      onTap: change == null ? null : () => change(!on),
      chevron: false,
    );
  }
}

/// A pastel chip that can be chosen (allergies peach, kinds sky).
class PzChip extends StatefulWidget {
  const PzChip(this.label, {super.key, this.on = false, this.kind = PorcelainKind.later, this.palette, this.onTap});

  final String label;
  final bool on;
  final PorcelainKind kind;

  /// A role's own palette instead of a kind's (her space's rose).
  final RolePalette? palette;
  final VoidCallback? onTap;

  @override
  State<PzChip> createState() => _PzChipState();
}

class _PzChipState extends State<PzChip> {
  late var _on = widget.on;

  /// Tapped since the parent last built it.
  var _tapped = false;

  /// A chip follows its parent's [PzChip.on] when the parent changes it, or answers a tap by building it again (one
  /// choice of several: the old one goes off); a chip nobody controls keeps its own toggle.
  @override
  void didUpdateWidget(PzChip old) {
    super.didUpdateWidget(old);
    if (widget.on != old.on || (_tapped && widget.onTap != null)) _on = widget.on;
    _tapped = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = widget.palette ?? widget.kind.palette(c);
    return Semantics(
      selected: _on,
      button: true,
      child: Pressable(
        onTap: () {
          setState(() {
            _on = !_on;
            _tapped = true;
          });
          widget.onTap?.call();
        },
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: _on ? pal.print : c.hairline)),
            color: _on ? pal.fill : c.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_on) ...[
                RisoIcon(RisoGlyph.check, size: 16, color: pal.deep, printed: false),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Txt.sub(widget.label, color: _on ? pal.deep : c.ink, bold: _on),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Off / Ask first / Allowed and other small choices: one tap picks.
class Pick<T> extends StatefulWidget {
  const Pick({super.key, required this.options, required this.initial});

  final List<(T, String)> options;
  final T initial;

  @override
  State<Pick<T>> createState() => _PickState<T>();
}

class _PickState<T> extends State<Pick<T>> {
  late T _v = widget.initial;

  @override
  Widget build(BuildContext context) =>
      SegmentedCapsule<T>(options: widget.options, selected: _v, onChanged: (v) => setState(() => _v = v));
}

// ------------------------------------------------------------------------------------------------------------ people

/// A person's initial in their pastel circle.
/// The first letter of a name, past a title ("Dr Anjali Mehta" → A).
String _initial(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => !const {'dr', 'dr.', 'mr', 'mrs', 'ms'}.contains(w.toLowerCase()));
  final w = words.isEmpty ? name.trim() : words.first;
  return w.isEmpty ? '' : w.characters.first.toUpperCase();
}

class Initial extends StatelessWidget {
  const Initial(this.name, {super.key, this.kind = PorcelainKind.fam, this.size = 44});

  final String name;
  final PorcelainKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = kind.palette(Porcelain.of(context).colors);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(
          _initial(name),
          style: PorcelainText.row.copyWith(color: pal.deep, fontSize: size * .38),
        ),
      ),
    );
  }
}

/// The a, drawn in vermilion inside a white circle (the full moments, Voice mode).
class ACircle extends StatelessWidget {
  const ACircle({super.key, this.size = 132, this.ring, this.child});

  final double size;

  /// A pastel ring drawn round the circle (listening lilac, home mint).
  final Color? ring;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: CircleBorder(side: ring == null ? BorderSide.none : BorderSide(color: ring!, width: 6)),
        color: p.colors.card,
        shadows: p.shadows.floatHero,
      ),
      alignment: Alignment.center,
      child: child ?? AMark(size: size * .5),
    );
  }
}

/// The a: the brand mark, a vermilion bowl and stem with its two eyes.
class AMark extends StatelessWidget {
  const AMark({super.key, this.size = 56, this.asleep = false});

  final double size;
  final bool asleep;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: CustomPaint(size: Size(size, size * .8), painter: _APainter(c.brand, c.brandEyes, asleep)),
    );
  }
}

class _APainter extends CustomPainter {
  _APainter(this.colour, this.eyes, this.asleep);
  final Color colour;
  final Color eyes;
  final bool asleep;

  @override
  void paint(Canvas canvas, Size size) {
    // the a on a 100 × 80 grid: bowl r 28 at (42, 42), stroke 11; the stem down the right with a foot
    final k = size.width / 100;
    final stroke = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(Offset(42 * k, 42 * k), 28 * k, stroke);
    final stem = Path()
      ..moveTo(78 * k, 16 * k)
      ..lineTo(78 * k, 60 * k)
      ..quadraticBezierTo(78 * k, 72 * k, 90 * k, 72 * k);
    canvas.drawPath(stem, stroke);
    final e = Paint()..color = eyes;
    if (asleep) {
      final lid = Paint()
        ..color = eyes
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4 * k
        ..strokeCap = StrokeCap.round;
      for (final x in [32.0, 52.0]) {
        canvas.drawArc(Rect.fromCircle(center: Offset(x * k, 40 * k), radius: 5 * k), .2, math.pi - .4, false, lid);
      }
    } else {
      canvas.drawCircle(Offset(32 * k, 40 * k), 4.6 * k, e);
      canvas.drawCircle(Offset(52 * k, 40 * k), 4.6 * k, e);
    }
  }

  @override
  bool shouldRepaint(_APainter old) => old.colour != colour || old.asleep != asleep;
}

// ------------------------------------------------------------------------------------------------------------- cards

/// A white card with a title and lines under it.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    this.title,
    this.lines = const [],
    this.leading,
    this.trailing,
    this.footer,
    this.onTap,
    this.hero = false,
  });

  final String? title;
  final List<String> lines;
  final Widget? leading;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;
  final bool hero;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    hero: hero,
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading case final l?) ...[l, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [if (title case final t?) Txt.row(t), for (final l in lines) Txt.sub(l, muted: true)],
              ),
            ),
            if (trailing case final t?) ...[const SizedBox(width: 10), t],
          ],
        ),
        if (footer case final f?) ...[const SizedBox(height: 14), f],
      ],
    ),
  );
}

/// A field read from a photo or speech: a white card, or `warning` with "Check this" when unsure.
class ReadField extends StatelessWidget {
  const ReadField(this.label, this.value, {super.key, this.unsure = false, this.source});

  final String label;
  final String value;
  final bool unsure;

  /// Where it came from ("you said: 'born March 2001'").
  final String? source;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      color: unsure ? c.warning : null,
      padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s4, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          if (unsure) ...[
            KindPill(
              label: 'Check this',
              palette: RolePalette(fill: c.card, deep: c.warningDeep, print: c.warningDeep),
            ),
            const SizedBox(height: 4),
          ],
          Txt.caption(label, color: unsure ? c.warningDeep : null),
          Txt.row(value),
          if (source case final s?) Txt.caption(s, color: unsure ? c.warningDeep : null),
        ],
      ),
    );
  }
}

/// A price or a fact on one line: what on the left, how much on the right.
class Line2 extends StatelessWidget {
  const Line2(this.left, this.right, {super.key, this.bold = false});

  final String left;
  final String right;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: bold ? Txt.row(left) : Txt.sub(left, muted: true)),
        const SizedBox(width: 12),
        bold ? Txt.row(right, tabular: true) : Txt.sub(right, tabular: true),
      ],
    ),
  );
}

/// A big number on its own (a token, a count), with what it is.
class BigNumber extends StatelessWidget {
  const BigNumber(this.number, this.label, {super.key, this.kind = PorcelainKind.visit});

  final String number;
  final String label;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = kind.palette(c);
    return Column(
      children: [
        Txt.caption(label.toUpperCase(), color: pal.deep),
        const SizedBox(height: 4),
        Text(
          number,
          style: PorcelainText.display.copyWith(
            color: c.ink,
            fontSize: 72,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// A status pill: done (mint), waiting (lilac), error, warning.
enum Tone { done, waiting, error, warning, info, now }

class StatePill extends StatelessWidget {
  const StatePill(this.label, {super.key, this.tone = Tone.done});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = switch (tone) {
      Tone.done => PorcelainKind.report.palette(c),
      Tone.waiting => PorcelainKind.later.palette(c),
      Tone.info => PorcelainKind.visit.palette(c),
      Tone.now => PorcelainKind.now.palette(c),
      Tone.error => RolePalette(fill: c.error, deep: c.errorDeep, print: c.errorDeep),
      Tone.warning => RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
    };
    return KindPill(label: label, palette: pal, now: tone == Tone.now);
  }
}

/// Steps that fill in turn: ink done, a live dot on the current one.
class Steps extends StatelessWidget {
  const Steps(this.steps, {super.key, this.current = 0, this.failedAt});

  final List<String> steps;
  final int current;
  final int? failedAt;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Center(
                    child: i == failedAt
                        ? Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(color: c.errorDeep, shape: BoxShape.circle),
                          )
                        : i < current
                        ? Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: RisoIcon(RisoGlyph.check, size: 12, color: c.inkOn, printed: false),
                          )
                        : i == current
                        ? const LiveDot(size: 10)
                        : Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: c.dotIdle, shape: BoxShape.circle),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Txt.sub(steps[i], muted: i > current || (failedAt != null && i > failedAt!))),
              ],
            ),
          ),
      ],
    );
  }
}

/// A vertical timeline: a thin line, a pastel bead per item, each item a card.
class TimelineItem {
  const TimelineItem(this.title, this.meta, {this.kind = PorcelainKind.visit, this.trailing});
  final String title;
  final String meta;
  final PorcelainKind kind;
  final Widget? trailing;
}

class Timeline extends StatelessWidget {
  const Timeline(this.items, {super.key});

  final List<TimelineItem> items;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 24,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        top: i == 0 ? 22 : 0,
                        bottom: i == items.length - 1 ? null : 0,
                        height: i == items.length - 1 ? 22 : null,
                        child: Container(width: 1.5, color: c.hairlineStrong),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(color: items[i].kind.palette(c).print, shape: BoxShape.circle),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PorcelainCard(
                      padding: const EdgeInsets.all(PorcelainSpace.s4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 2,
                              children: [Txt.row(items[i].title), Txt.caption(items[i].meta)],
                            ),
                          ),
                          ?items[i].trailing,
                        ],
                      ),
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

/// "Acting for Ba": the thin blush band at the top of every screen while you act for someone.
class ActingBand extends StatelessWidget {
  const ActingBand(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      color: c.blush,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, top + 6, PorcelainSpace.s5, 8),
      child: Row(
        children: [
          Expanded(child: Txt.label('Acting for $name', color: c.blushDeep, bold: true)),
          Txt.label('Tap to stop', color: c.blushDeep),
        ],
      ),
    );
  }
}

/// The SOS strip at the foot of the Ask sheet and voice mode: hold for 112.
class SosStrip extends StatelessWidget {
  const SosStrip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'SOS. Hold to call 112',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(child: Txt.sub('SOS', color: c.sos, bold: true)),
            Flexible(child: Txt.label('Hold for 112', color: c.sos)),
          ],
        ),
      ),
    );
  }
}

/// A list row with a small leading glyph circle in a kind.
ListRow kindRow(
  String title, {
  String? sub,
  RisoGlyph glyph = RisoGlyph.calendar,
  PorcelainKind? kind,
  Widget? trailing,
  VoidCallback? onTap,
  bool live = false,
  Widget? below,
}) => ListRow(
  title: title,
  subtitle: sub,
  leading: IconCircle(glyph: glyph, kind: kind),
  trailing: trailing,
  onTap: onTap,
  live: live,
  below: below,
);

/// A list row with a person's initial.
ListRow personRow(
  String name, {
  String? sub,
  PorcelainKind kind = PorcelainKind.fam,
  Widget? trailing,
  VoidCallback? onTap,
  bool live = false,
}) => ListRow(
  title: name,
  subtitle: sub,
  leading: Initial(name, kind: kind, size: 40),
  trailing: trailing,
  onTap: onTap,
  live: live,
);

// ---------------------------------------------------------------------------------------------------------- patterns

/// A sheet over the page it rose from, drawn as its own screen: the page dimmed (ink at 22%), the white sheet below.
class SheetScreen extends StatelessWidget {
  const SheetScreen({super.key, this.title, required this.child, this.behind});

  final String? title;
  final Widget child;
  final Widget? behind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ColoredBox(
      color: c.surface,
      child: Stack(
        children: [
          if (behind case final b?) Positioned.fill(child: ExcludeSemantics(child: b)),
          Positioned.fill(
            child: GestureDetector(
              onTap: () => back(context),
              child: const ColoredBox(color: Color(0x381C1C1E)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PorcelainSheet(title: title, child: child),
          ),
        ],
      ),
    );
  }
}

/// A plain white page with a back circle, a title and whatever goes under it; for screens that are neither a flow step
/// nor a detail.
class PlainPage extends StatelessWidget {
  const PlainPage({
    super.key,
    required this.children,
    this.title,
    this.action,
    this.topRight,
    this.band,
    this.back = true,
    this.ground,
    this.controller,
  });

  final String? title;
  final List<Widget> children;
  final Widget? action;
  final Widget? topRight;
  final Widget? band;
  final bool back;
  final Color? ground;

  /// For a page that brings what it just said back into view (V6 after a step).
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // its one entrance: the parts rise in reading order (Porcelain's motion, rule 1), the last few together
    var i = 0;
    Widget enter(Widget w) => Entrance(index: math.min(i++, 7), child: w);
    return PorcelainPage(
      ground: ground,
      body: EntranceWindow(
        child: Column(
          children: [
            ?band,
            Expanded(
              child: ListView(
                controller: controller,
                padding: EdgeInsets.fromLTRB(
                  PorcelainSpace.s5,
                  (band == null ? math.max(mq.padding.top, 16) : 12) + 4,
                  PorcelainSpace.s5,
                  24,
                ),
                children: [
                  if (back || topRight != null)
                    enter(
                      Row(
                        children: [
                          if (back) BackCircle(onPressed: () => Navigator.maybeOf(context)?.maybePop()),
                          const Spacer(),
                          if (topRight case final t?) Flexible(child: t),
                        ],
                      ),
                    ),
                  if (title case final t?) ...[const SizedBox(height: 22), enter(Txt.greeting(t))],
                  const SizedBox(height: 18),
                  for (final w in groupRows(children)) enter(w),
                ],
              ),
            ),
            if (action case final a?)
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

/// The ink capsule docked at the bottom of a screen.
Widget dock(String label, VoidCallback? onPressed, {RisoGlyph? icon, bool busy = false}) =>
    CapsuleButton(label: label, onPressed: onPressed, large: true, expand: true, icon: icon, busy: busy);

/// Two actions docked: ink and white.
Widget dock2(String ink, VoidCallback? onInk, String white, VoidCallback? onWhite) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    CapsuleButton(label: ink, onPressed: onInk, large: true, expand: true),
    const SizedBox(height: 10),
    CapsuleButton(label: white, onPressed: onWhite, tone: CapsuleTone.white, large: true, expand: true),
  ],
);

// -------------------------------------------------------------------------------------------------------------- chat

/// A message in a chat: theirs white with a hairline, yours ink.
class Bubble extends StatelessWidget {
  const Bubble(this.text, {super.key, this.mine = false, this.who, this.time});

  final String text;
  final bool mine;
  final String? who;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: mine ? c.ink : c.card,
            border: mine ? null : Border.all(color: c.hairline),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(mine ? 20 : 6),
              bottomRight: Radius.circular(mine ? 6 : 20),
            ),
            boxShadow: mine ? null : p.shadows.floatChrome,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              if (who case final w?) Txt.caption(w, color: mine ? c.inkOn : c.muted, bold: true),
              Txt(text, color: mine ? c.inkOn : c.ink),
              if (time case final t?) Txt.caption(t, color: mine ? c.inkOn.withValues(alpha: .7) : c.faint),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Chat pattern: who's in it, the messages, quick replies as capsules, the input capsule docked.
class ChatScaffold extends StatelessWidget {
  const ChatScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.avatar,
    required this.messages,
    this.replies = const [],
    this.hint = 'Message',
    this.footer,
    this.live = false,
  });

  final String title;
  final String? subtitle;
  final Widget? avatar;
  final List<Widget> messages;
  final List<String> replies;
  final String hint;
  final Widget? footer;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 12),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(bottom: BorderSide(color: c.hairline)),
            ),
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context)),
                const SizedBox(width: 12),
                if (avatar case final a?) ...[a, const SizedBox(width: 10)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.row(title),
                      if (subtitle case final s?)
                        Row(
                          children: [
                            if (live) ...[const LiveDot(), const SizedBox(width: 6)],
                            Expanded(child: Txt.caption(s)),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
              children: messages,
            ),
          ),
          if (replies.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5, vertical: 6),
              child: Row(
                spacing: 8,
                children: [for (final r in replies) CapsuleButton(label: r, onPressed: () {}, tone: CapsuleTone.white)],
              ),
            ),
          ?footer,
          Padding(
            padding: EdgeInsets.fromLTRB(
              PorcelainSpace.s5,
              6,
              PorcelainSpace.s5,
              math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14,
            ),
            child: Row(
              children: [
                Expanded(child: PzInput(hint: hint)),
                const SizedBox(width: 8),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: RisoIcon(RisoGlyph.forward, size: 20, color: c.inkOn, printed: false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ camera

/// The Camera pattern's ground behind what the camera sees, and the white of its guides and main button: the one place
/// these two are written (a camera page is the same by day and night).
const cameraScene = Color(0xFF2A2A2E);
const cameraWhite = Color(0xFFFFFFFF);

/// The Camera pattern: full bleed, white corner guides that find the edges, a capsule shutter, a note above it. Drawn
/// here as the frame with what it sees sketched in; the live camera comes with the camera package.
class CameraScaffold extends StatelessWidget {
  const CameraScaffold({
    super.key,
    required this.hint,
    this.found,
    this.counter,
    this.locked = false,
    this.subject = CameraSubject.strip,
    this.bottom,
  });

  final String hint;

  /// "This is a strip. Continue?": shown once the edges lock.
  final String? found;
  final String? counter;
  final bool locked;
  final CameraSubject subject;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    return ColoredBox(
      color: cameraScene,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _ScenePainter(subject, locked ? c.ink : const Color(0xFFFFFFFF))),
          ),
          Positioned(
            top: math.max(mq.padding.top, 16) + 4,
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context), label: 'Close', glyph: RisoGlyph.close),
                const Spacer(),
                if (counter case final n?) _GlassPill(n),
              ],
            ),
          ),
          // Held below the close row: with large text on a small phone the hint, the chat and the shutter scroll
          // from the bottom instead of growing up over the close button and under the status bar.
          Positioned(
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            top: math.max(mq.padding.top, 16) + 4 + 48 + 12,
            bottom: mq.padding.bottom + 24,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (found case final f?) ...[
                      CapsuleButton(label: f, onPressed: () {}, tone: CapsuleTone.white, icon: RisoGlyph.check),
                      const SizedBox(height: 14),
                    ] else ...[
                      _GlassPill(hint),
                      const SizedBox(height: 14),
                    ],
                    ?bottom,
                    Semantics(
                      button: true,
                      label: 'Take the photo',
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFFFFFFF), width: 4),
                        ),
                        padding: const EdgeInsets.all(5),
                        child: Container(
                          decoration: const BoxDecoration(color: Color(0xFFFFFFFF), shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum CameraSubject { strip, paper, qr, face, bill, barcode }

/// Where a selfie stands: the oval waits, fills round while it's held, turns mint when it's done, asks again.
enum SelfieState { ready, holding, done, again, unsure }

/// The Camera pattern for a selfie: the front camera full bleed, an oval to fit your face in, the hint above the shutter.
/// While it's held a mint ring draws once round the oval at paint time; done, the oval is mint with a check.
class SelfieCameraScaffold extends StatefulWidget {
  const SelfieCameraScaffold({
    super.key,
    required this.state,
    required this.hint,
    this.note,
    this.onShutter,
    this.bottom,
    this.hold = const Duration(milliseconds: 2000),
  });

  final SelfieState state;
  final String hint;

  /// A promise kept in view at the top ("Deleted once we decide").
  final String? note;
  final VoidCallback? onShutter;
  final Widget? bottom;
  final Duration hold;

  @override
  State<SelfieCameraScaffold> createState() => _SelfieCameraScaffoldState();
}

class _SelfieCameraScaffoldState extends State<SelfieCameraScaffold> with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: widget.hold);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SelfieCameraScaffold old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) _sync();
  }

  void _sync() {
    if (widget.state != SelfieState.holding) {
      _ring.value = widget.state == SelfieState.done ? 1 : 0;
    } else if (porcelainMotion(context)) {
      _ring.forward(from: 0);
    } else {
      _ring.value = 1;
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    const scene = Color(0xFF2A2A2E);
    final state = widget.state;
    final shutter = widget.onShutter;
    return ColoredBox(
      color: scene,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _SelfiePainter(state, _ring, mint: c.mint, warn: c.warning),
              ),
            ),
          ),
          Positioned(
            top: math.max(mq.padding.top, 16) + 4,
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context), label: 'Close', glyph: RisoGlyph.close),
                const SizedBox(width: 12),
                if (widget.note case final n?)
                  Flexible(
                    child: Align(alignment: Alignment.centerRight, child: _GlassPill(n)),
                  ),
              ],
            ),
          ),
          Positioned(
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            top: math.max(mq.padding.top, 16) + 4 + 48 + 12,
            bottom: mq.padding.bottom + 24,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(liveRegion: true, child: _GlassPill(widget.hint)),
                    const SizedBox(height: 14),
                    if (shutter != null) ...[
                      Semantics(
                        button: true,
                        label: 'Take the selfie',
                        child: Pressable(
                          onTap: shutter,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFFFFFFF), width: 4),
                            ),
                            padding: const EdgeInsets.all(5),
                            child: Container(
                              decoration: const BoxDecoration(color: Color(0xFFFFFFFF), shape: BoxShape.circle),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    ?widget.bottom,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelfiePainter extends CustomPainter {
  _SelfiePainter(this.state, this.ring, {required this.mint, required this.warn}) : super(repaint: ring);
  final SelfieState state;
  final Animation<double> ring;
  final Color mint;
  final Color warn;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final oval = Rect.fromCenter(
      center: Offset(w / 2, h * .37),
      width: math.min(w * .62, h * .4),
      height: math.min(w * .62, h * .4) * 1.3,
    );
    // what the camera sees: a face and shoulders, sketched
    final thing = Paint()..color = const Color(0xFF55555C);
    canvas.drawOval(oval.deflate(oval.width * .14), thing);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, oval.bottom + oval.height * .32),
        width: oval.width * 1.5,
        height: oval.height * .7,
      ),
      thing,
    );
    // the dim round the oval, so the face is what you look at
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addOval(oval)),
      Paint()..color = const Color(0x99000000),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..addOval(oval);
    void dashed(Color colour) {
      line
        ..color = colour
        ..strokeWidth = 3;
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 16) {
          canvas.drawPath(m.extractPath(d, math.min(d + 9, m.length)), line);
        }
      }
    }

    switch (state) {
      case SelfieState.ready:
        dashed(const Color(0xFFFFFFFF));
      case SelfieState.again:
        dashed(warn);
      case SelfieState.unsure:
        canvas.drawOval(
          oval,
          line
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = 3,
        );
      case SelfieState.holding || SelfieState.done:
        canvas.drawOval(
          oval,
          line
            ..color = const Color(0x55FFFFFF)
            ..strokeWidth = 3,
        );
        final t = state == SelfieState.done ? 1.0 : ring.value;
        if (t > 0) {
          final m =
              (Path()
                    ..addArc(oval, -math.pi / 2, math.pi)
                    ..addArc(oval, math.pi / 2, math.pi))
                  .computeMetrics()
                  .toList();
          final total = m.fold<double>(0, (a, b) => a + b.length);
          var left = total * t;
          line
            ..color = mint
            ..strokeWidth = 5;
          for (final part in m) {
            if (left <= 0) break;
            canvas.drawPath(part.extractPath(0, math.min(left, part.length)), line);
            left -= part.length;
          }
        }
        if (state == SelfieState.done) {
          final at = Offset(oval.center.dx, oval.bottom);
          canvas.drawCircle(at, 17, Paint()..color = mint);
          final tick = Path()
            ..moveTo(at.dx - 7, at.dy)
            ..lineTo(at.dx - 2, at.dy + 5)
            ..lineTo(at.dx + 7, at.dy - 5);
          canvas.drawPath(
            tick,
            line
              ..color = scene
              ..strokeWidth = 2.6,
          );
        }
    }
  }

  static const scene = Color(0xFF2A2A2E);

  @override
  bool shouldRepaint(_SelfiePainter old) => old.state != state || old.mint != mint || old.warn != warn;
}

class _GlassPill extends StatelessWidget {
  const _GlassPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: ShapeDecoration(shape: const StadiumBorder(), color: const Color(0xCC1C1C1E)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: PorcelainText.sub.copyWith(color: const Color(0xFFFFFFFF)),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.subject, this.guide);
  final CameraSubject subject;
  final Color guide;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final box = switch (subject) {
      CameraSubject.qr => Rect.fromCenter(center: Offset(w / 2, h * .42), width: w * .62, height: w * .62),
      CameraSubject.face => Rect.fromCenter(center: Offset(w / 2, h * .4), width: w * .6, height: w * .78),
      CameraSubject.strip => Rect.fromCenter(center: Offset(w / 2, h * .42), width: w * .74, height: w * .44),
      CameraSubject.barcode => Rect.fromCenter(center: Offset(w / 2, h * .38), width: w * .78, height: w * .36),
      _ => Rect.fromCenter(center: Offset(w / 2, h * .42), width: w * .7, height: h * .46),
    };
    // the thing seen: a pale shape
    final thing = Paint()..color = const Color(0xFF55555C);
    if (subject == CameraSubject.face) {
      canvas.drawOval(box.deflate(18), thing);
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(box.deflate(12), const Radius.circular(14)), thing);
      final line = Paint()..color = const Color(0xFF6E6E76);
      if (subject == CameraSubject.barcode) {
        // an implant's label: the bars of a GS1 code and the lines printed under it
        final inner = box.deflate(34);
        var x = inner.left;
        for (var i = 0; x < inner.right; i++) {
          final bw = (i * 7 % 5 + 1) * 1.6;
          if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, inner.top, bw, inner.height * .62), line);
          x += bw + 1.6;
        }
        for (var i = 0; i < 2; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(inner.left, inner.top + inner.height * .74 + i * 12, inner.width * (i == 0 ? .8 : .5), 6),
              const Radius.circular(3),
            ),
            line,
          );
        }
      } else if (subject == CameraSubject.strip) {
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(Offset(box.left + 40 + i * (box.width - 80) / 4, box.center.dy), 14, line);
        }
      } else if (subject != CameraSubject.qr) {
        for (var i = 0; i < 7; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(box.left + 30, box.top + 36 + i * 28.0, box.width * (i.isEven ? .6 : .45), 8),
              const Radius.circular(4),
            ),
            line,
          );
        }
      } else {
        for (var x = 0; x < 6; x++) {
          for (var y = 0; y < 6; y++) {
            if ((x * 7 + y * 3) % 3 == 0) {
              canvas.drawRect(
                Rect.fromLTWH(
                  box.left + 30 + x * (box.width - 60) / 6,
                  box.top + 30 + y * (box.height - 60) / 6,
                  14,
                  14,
                ),
                line,
              );
            }
          }
        }
      }
    }
    // the corner guides
    final g = Paint()
      ..color = guide
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const l = 28.0;
    for (final (cx, cy, dx, dy) in [
      (box.left, box.top, 1.0, 1.0),
      (box.right, box.top, -1.0, 1.0),
      (box.left, box.bottom, 1.0, -1.0),
      (box.right, box.bottom, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy + dy * l)
          ..lineTo(cx, cy)
          ..lineTo(cx + dx * l, cy),
        g,
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.subject != subject || old.guide != guide;
}

// --------------------------------------------------------------------------------------------------------------- map

/// A pin on the drawn map, 0..1 across and down.
class MapPin {
  const MapPin(this.x, this.y, {this.label, this.kind = PorcelainKind.visit, this.me = false});
  final double x;
  final double y;
  final String? label;
  final PorcelainKind kind;
  final bool me;
}

/// The Map pattern: the map full bleed in a light grey style, white floating cards over it, Map / List. The map is drawn
/// here; tiles come from the map service once it's chosen.
class MapScaffold extends StatelessWidget {
  const MapScaffold({super.key, this.pins = const [], this.top, this.cards = const [], this.route = false});

  final List<MapPin> pins;
  final Widget? top;
  final List<Widget> cards;

  /// A route drawn from you to the first pin.
  final bool route;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    return ColoredBox(
      color: c.surface,
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: _MapPainter(c, pins, route))),
                  for (final pin in pins)
                    Positioned(
                      left: pin.x * box.maxWidth - 18,
                      top: pin.y * box.maxHeight - 40,
                      child: pin.me
                          ? Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: c.ink,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.card, width: 3),
                                ),
                              ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: ShapeDecoration(
                                    shape: const CircleBorder(),
                                    color: c.card,
                                    shadows: p.shadows.floatChrome,
                                  ),
                                  alignment: Alignment.center,
                                  child: RisoIcon(RisoGlyph.pin, size: 20, print: pin.kind.palette(c).print),
                                ),
                                if (pin.label case final l?)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: ShapeDecoration(
                                      shape: const StadiumBorder(),
                                      color: c.card,
                                      shadows: p.shadows.floatChrome,
                                    ),
                                    child: Text(
                                      l,
                                      style: PorcelainText.caption.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            top: math.max(mq.padding.top, 16) + 4,
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context)),
                const SizedBox(width: 10),
                Expanded(child: top ?? const SizedBox()),
              ],
            ),
          ),
          if (cards.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: mq.padding.bottom + 16,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: mq.size.height * .5),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: cards,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.c, this.pins, this.route);
  final PorcelainColors c;
  final List<MapPin> pins;
  final bool route;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = c.stack1);
    final park = Paint()..color = c.mint.withValues(alpha: .7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .06, h * .52, w * .3, h * .16), const Radius.circular(18)),
      park,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .62, h * .18, w * .26, h * .12), const Radius.circular(18)),
      park,
    );
    final water = Paint()..color = c.sky.withValues(alpha: .8);
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .82)
        ..quadraticBezierTo(w * .4, h * .74, w, h * .86)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      water,
    );
    final road = Paint()
      ..color = c.card
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final small = Paint()
      ..color = c.card
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, h * .38), Offset(w, h * .3), road);
    canvas.drawLine(Offset(w * .45, 0), Offset(w * .55, h), road);
    for (var i = 1; i < 6; i++) {
      canvas.drawLine(Offset(0, h * i / 6 + 20), Offset(w, h * i / 6 - 10), small);
      canvas.drawLine(Offset(w * i / 6, 0), Offset(w * i / 6 + 16, h), small);
    }
    final me = pins.where((x) => x.me).firstOrNull;
    final to = pins.where((x) => !x.me).firstOrNull;
    if (route && me != null && to != null) {
      final r = Paint()
        ..color = c.ink
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(me.x * w, me.y * h - 22)
          ..lineTo(me.x * w, to.y * h - 22)
          ..lineTo(to.x * w, to.y * h - 22),
        r,
      );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => false;
}

// ------------------------------------------------------------------------------------------------------------- board

/// One item in a board's left rail.
class RailItem {
  const RailItem(this.label, {this.glyph = RisoGlyph.calendar, this.count});
  final String label;
  final RisoGlyph glyph;
  final String? count;
}

/// The Board pattern (tablet and desktop: ApneDoctors OS, the trust console, partner desks): a white page, a left rail of capsule
/// items, a top bar with search and the role badge, content as white cards. On a phone-wide window the rail becomes a
/// row of capsules under the top bar.
class BoardScaffold extends StatelessWidget {
  const BoardScaffold({
    super.key,
    required this.title,
    required this.rail,
    this.current = 0,
    required this.badge,
    required this.children,
    this.actions = const [],
  });

  final String title;
  final List<RailItem> rail;
  final int current;
  final Widget badge;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 900;
    Widget railItem(int i, {bool compact = false}) {
      final r = rail[i];
      final on = i == current;
      return Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: on ? c.ink : (compact ? c.card : const Color(0x00000000)),
          shadows: compact && !on ? p.shadows.floatChrome : null,
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            RisoIcon(r.glyph, size: 18, color: on ? c.inkOn : c.ink, printed: !on),
            const SizedBox(width: 10),
            if (compact)
              Txt.label(r.label, color: on ? c.inkOn : c.ink)
            else
              Expanded(child: Txt.label(r.label, color: on ? c.inkOn : c.ink)),
            if (r.count case final n?) ...[const SizedBox(width: 6), Txt.caption(n, color: on ? c.inkOn : c.muted)],
          ],
        ),
      );
    }

    final top = Padding(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 12) + 4, PorcelainSpace.s5, 12),
      child: Row(
        children: [
          if (!wide) ...[BackCircle(onPressed: () => back(context)), const SizedBox(width: 12)],
          Expanded(child: Txt.title(title)),
          if (wide) ...[const SizedBox(width: 280, child: FieldCapsule(label: 'Search')), const SizedBox(width: 12)],
          badge,
        ],
      ),
    );
    final content = ListView(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 4, PorcelainSpace.s5, mq.padding.bottom + 24),
      children: [
        if (actions.isNotEmpty) ...[Wrapped(actions), const SizedBox(height: 16)],
        for (final ch in children) ...[ch, const SizedBox(height: 14)],
      ],
    );
    return PorcelainPage(
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 240,
                  padding: EdgeInsets.fromLTRB(16, mq.padding.top + 20, 16, 16),
                  decoration: BoxDecoration(
                    border: Border(right: BorderSide(color: c.hairline)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                        child: Row(children: [const AMark(size: 30), const SizedBox(width: 8), Txt.row(title)]),
                      ),
                      for (var i = 0; i < rail.length; i++) railItem(i),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      top,
                      Expanded(child: content),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                top,
                SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5, vertical: 6),
                    children: [
                      for (var i = 0; i < rail.length; i++)
                        Padding(padding: const EdgeInsets.only(right: 8), child: railItem(i, compact: true)),
                    ],
                  ),
                ),
                Expanded(child: content),
              ],
            ),
    );
  }
}

/// A row of a board's table: cells in tabular figures, a live dot where live.
class TableRow2 extends StatelessWidget {
  const TableRow2(this.cells, {super.key, this.live = false, this.head = false, this.flex});

  final List<String> cells;
  final bool live;
  final bool head;
  final List<int>? flex;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s4, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          if (live) ...[const LiveDot(), const SizedBox(width: 8)],
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex?[i] ?? 1,
              child: head ? Txt.caption(cells[i], bold: true) : Txt.label(cells[i], tabular: true, muted: i > 0),
            ),
        ],
      ),
    );
  }
}

/// A board's card: a title and a table or anything.
class BoardCard extends StatelessWidget {
  const BoardCard({super.key, required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(PorcelainSpace.s4, 14, PorcelainSpace.s4, 8),
          child: Row(
            children: [
              Expanded(child: Txt.row(title)),
              ?trailing,
            ],
          ),
        ),
        child,
      ],
    ),
  );
}

/// A number with its label, for a board's top row ("Beds free 23").
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.note, this.kind});

  final String label;
  final String value;
  final String? note;
  final PorcelainKind? kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      color: kind?.palette(c).fill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Txt.caption(label, color: kind?.palette(c).deep),
          Text(
            value,
            style: PorcelainText.title.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          if (note case final n?) Txt.caption(n),
        ],
      ),
    );
  }
}

/// Stats in a wrapping grid of equal cards.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key, this.columns = 2});

  final List<Widget> stats;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = box.maxWidth > 700 ? 4 : columns;
      final w = (box.maxWidth - (n - 1) * 10) / n;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final s in stats) SizedBox(width: w, child: s)],
      );
    },
  );
}

// ----------------------------------------------------------------------------------------------------------- shapes

/// A small sun arc: the day from waking to sleep, with beads for moments and the sun at now.
class MiniArc extends StatelessWidget {
  const MiniArc({super.key, this.moments = const [.2, .45, .8], this.now = .5, this.height = 90, this.taken = 1});

  final List<double> moments;
  final double now;
  final double height;
  final int taken;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      child: CustomPaint(painter: _ArcPainter(Porcelain.of(context).colors, moments, now, taken), size: Size.infinite),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.c, this.moments, this.now, this.taken);
  final PorcelainColors c;
  final List<double> moments;
  final double now;
  final int taken;

  Offset _at(Size s, double t) {
    final a = math.pi * (1 - t);
    final rx = s.width / 2 - 14;
    final ry = s.height - 14;
    return Offset(s.width / 2 + rx * math.cos(a), s.height - 4 - ry * math.sin(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final arc = Paint()
      ..color = c.peach
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var i = 0; i <= 60; i++) {
      final o = _at(size, i / 60);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, arc);
    for (var i = 0; i < moments.length; i++) {
      final o = _at(size, moments[i]);
      canvas.drawCircle(o, 9, Paint()..color = c.card);
      canvas.drawCircle(
        o,
        8,
        Paint()
          ..color = i < taken ? c.mintPrint : c.peachPrint
          ..style = i < taken ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    final sun = _at(size, now);
    canvas.drawCircle(sun, 11, Paint()..color = c.brand);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.now != now || old.taken != taken;
}

/// A ring of beads (her rhythm, a course's doses, forty weeks).
class BeadRing extends StatelessWidget {
  const BeadRing({
    super.key,
    required this.count,
    this.filled = 0,
    this.today,
    this.size = 220,
    this.fill,
    this.strong = 0,
    this.strongFill,
    this.marks = const {},
    this.child,
  });

  final int count;

  /// Beads filled from the start (days since, doses taken).
  final int filled;
  final int? today;
  final double size;
  final Color? fill;

  /// The first beads in a deeper colour (her period days).
  final int strong;
  final Color? strongFill;

  /// Beads drawn in a colour of their own (likely fertile days in lilac, only when she turns them on).
  final Map<int, Color> marks;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _RingPainter(count, filled, today, fill ?? c.her, strong, strongFill ?? c.herDeep, marks, c),
              ),
            ),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.count, this.filled, this.today, this.fill, this.strong, this.strongFill, this.marks, this.c);
  final int count;
  final int filled;
  final int? today;
  final Color fill;
  final int strong;
  final Color strongFill;
  final Map<int, Color> marks;
  final PorcelainColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 14;
    final ctr = size.center(Offset.zero);
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + 2 * math.pi * i / count;
      final o = ctr + Offset(math.cos(a), math.sin(a)) * r;
      final mark = marks[i];
      final on = i < filled || i < strong || mark != null;
      final colour = mark ?? (i < strong ? strongFill : fill);
      if (i == today) {
        canvas.drawCircle(o, 12, Paint()..color = colour.withValues(alpha: .3));
        canvas.drawCircle(o, 8, Paint()..color = i < strong ? strongFill : c.herDeep);
        continue;
      }
      if (on) {
        canvas.drawCircle(o, 5.5, Paint()..color = colour);
      } else {
        canvas.drawCircle(
          o,
          4.5,
          Paint()
            ..color = c.hairlineStrong
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.filled != filled || old.today != today || old.strong != strong;
}

/// Simple bars for a chart (readings over time, earnings by day): heights 0..1, labels under.
class Bars extends StatelessWidget {
  const Bars(this.values, {super.key, this.labels = const [], this.height = 120, this.kind = PorcelainKind.visit});

  final List<double> values;
  final List<String> labels;
  final double height;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = kind.palette(c);
    // Values are 0–1; anything larger is drawn against the largest, so a bar never outgrows its box.
    final top = values.fold<double>(1, math.max);
    return SizedBox(
      height: height + 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: math.max(4, values[i] / top * height),
                      decoration: BoxDecoration(
                        color: i == values.length - 1 ? pal.print : pal.fill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(height: 18, child: i < labels.length ? FittedBox(child: Txt.caption(labels[i])) : null),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dots over days (readings with no verdicts, a mood week).
class DotRow extends StatelessWidget {
  const DotRow(this.values, {super.key, this.labels = const [], this.height = 80, this.kind = PorcelainKind.later});

  final List<double?> values;
  final List<String> labels;
  final double height;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = kind.palette(c);
    return SizedBox(
      height: height + 22,
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: height,
                    child: values[i] == null
                        ? Center(
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: c.dotIdle, shape: BoxShape.circle),
                            ),
                          )
                        : Align(
                            alignment: Alignment(0, 1 - 2 * values[i]!),
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(color: pal.print, shape: BoxShape.circle),
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(height: 18, child: i < labels.length ? FittedBox(child: Txt.caption(labels[i])) : null),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
