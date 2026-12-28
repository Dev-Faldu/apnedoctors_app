// Pro, the doctors' app (plan "Pro"; deep 11–13; look 6e): what every Pro screen shares. The same white ground and
// components as the patient app; Pro's indigo pair replaces the patient pastels only on pills, badges and icon
// circles (1-roles.md), and its bar is Today, Patients, the Assistant orb, Inbox and Studio.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/widgets.dart';

import '../../shared/headline_fit.dart';
import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';

/// Puts Pro's role under [child]: indigo on pills, badges, icon circles, the orb's ring and the active tab's print.
class ProScope extends StatelessWidget {
  const ProScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Porcelain(data: Porcelain.of(context).withRole(PorcelainRole.pro), child: child);
}

/// A Pro screen in the atlas: its own app, Pro's role.
ScreenEntry proEntry(String part, String id, String name, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => ProScope(child: b(c)),
  part: part,
  app: 'Pro',
);

/// Pro's bar (board ProToday): Today, Patients, the orb, Inbox, Studio. Money lives in Pro's profile.
const proTabs = [
  BarTab(RisoGlyph.today, 'Today'),
  BarTab(RisoGlyph.patients, 'Patients'),
  BarTab(RisoGlyph.chat, 'Inbox'),
  BarTab(RisoGlyph.studio, 'Studio'),
];

/// Where each tab of Pro's bar goes.
const proTabIds = ['P5', 'PLIST', 'INBOX', 'P6'];

/// The sample doctor and her day. Dr Anjali Mehta is the same doctor patients book in the sample world: general
/// medicine, twelve years, Gujarat Medical Council. Fictional; nothing names a condition, and every medicine and dose
/// is hers to write.
abstract final class ProSample {
  static const doctor = 'Dr Anjali Mehta';
  static const name = 'Anjali Mehta';
  static const short = 'Dr Mehta';
  static const first = 'Anjali';
  static const initials = 'AM';
  static const clinic = 'Mehta Clinic';
  static const area = 'Vastrapur, Ahmedabad';
  static const council = 'Gujarat Medical Council';
  static const councilShort = 'GMC';
  static const number = 'G-24518';
  static const registeredYear = '2010';
  static const today = Sample.today;
  static const phone = '+91 98••• ••614';

  /// As the register lists them.
  static const qualifications = [
    ('MBBS', '2010', 'B. J. Medical College, Ahmedabad'),
    ('MD (General Medicine)', '2013', 'B. J. Medical College, Ahmedabad'),
  ];

  /// What the register's qualifications map to (deep 11, S1's fixed table).
  static const specialty = 'General medicine';
  static const specialtyAs = 'a general physician';
}

/// Pro's icon circle (board ProToday, "Needs you"): the indigo fill, the icon's line in indigo, its pastel print
/// offset as everywhere else. A report keeps its mint circle ([kind]), as the board draws it.
class ProIconCircle extends StatelessWidget {
  const ProIconCircle(this.glyph, {super.key, this.kind, this.size = PorcelainSize.iconCircle});

  final RisoGlyph glyph;

  /// A thing with its own kind (a report's mint) instead of Pro's indigo.
  final PorcelainKind? kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final own = kind?.palette(c);
    final pro = PorcelainRole.pro.palette(c);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: own?.fill ?? pro.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(
        glyph,
        size: size * .55,
        color: own == null ? pro.deep : c.ink,
        print: own?.print ?? PorcelainKind.visit.palette(c).print,
        alive: true,
      ),
    );
  }
}

/// A note in a Pro screen: plain (white), or `warning` for something to fix or check. Never a verdict colour.
class ProNote extends StatelessWidget {
  const ProNote({
    super.key,
    required this.title,
    this.body,
    this.glyph = RisoGlyph.records,
    this.warning = false,
    this.footer,
  });

  final String title;
  final String? body;
  final RisoGlyph glyph;
  final bool warning;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ink = warning ? c.warningDeep : c.ink;
    final b = body;
    final f = footer;
    return Semantics(
      container: true,
      liveRegion: warning,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: warning ? c.warning : c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(color: warning ? c.warning : c.hairline),
          boxShadow: warning ? const [] : p.shadows.floatCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (warning)
                  Container(
                    width: PorcelainSize.iconCircle,
                    height: PorcelainSize.iconCircle,
                    decoration: BoxDecoration(color: c.card.withValues(alpha: .6), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: RisoIcon(glyph, size: 22, color: c.warningDeep, printed: false),
                  )
                else
                  ProIconCircle(glyph),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: PorcelainText.row.copyWith(color: ink)),
                      if (b != null) ...[
                        const SizedBox(height: 4),
                        Text(b, style: PorcelainText.body.copyWith(color: warning ? c.warningDeep : c.muted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (f != null) ...[const SizedBox(height: 14), f],
          ],
        ),
      ),
    );
  }
}

/// Text that grows with large text only until its longest word fills the line, so a long word ("Orthopaedics") never
/// breaks in two on a small phone.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final most = HeadlineFit.grow(style, HeadlineFit.longestWord(style, text), box.maxWidth);
      return Text(
        text,
        style: style,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: most),
      );
    },
  );
}

/// A dashed outline in the card's radius: a free slot, a place still empty.
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.radius = PorcelainRadius.card, this.color});

  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashedBoxPainter(color ?? Porcelain.of(context).colors.hairlineStrong, radius),
    child: child,
  );
}

class _DashedBoxPainter extends CustomPainter {
  _DashedBoxPainter(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) => old.colour != colour || old.radius != radius;
}

/// A patient's initials on Pro's indigo.
class PatientMark extends StatelessWidget {
  const PatientMark(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final pro = Porcelain.of(context).palette;
    final initials = [for (final w in name.split(' ').take(2)) w[0]].join();
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 40,
        child: DecoratedBox(
          decoration: BoxDecoration(color: pro.fill, shape: BoxShape.circle),
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: Text(
                initials,
                style: PorcelainText.label.copyWith(color: pro.deep, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The scribe's mark: a small indigo dot with rings going out while it listens; still with reduced motion.
class ProListening extends StatefulWidget {
  const ProListening({super.key, required this.on});

  final bool on;

  @override
  State<ProListening> createState() => _ProListeningState();
}

class _ProListeningState extends State<ProListening> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ProListening old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final go = widget.on && porcelainMotion(context);
    if (go && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!go && _loop.isAnimating) {
      _loop.stop();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pro = Porcelain.of(context).palette;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: 28,
          child: CustomPaint(painter: _RingsPainter(pro.deep, _loop, moving: _loop.isAnimating)),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.colour, this.loop, {required this.moving}) : super(repaint: loop);

  final Color colour;
  final Animation<double> loop;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(o, r * .32, Paint()..color = colour);
    for (final phase in const [0.0, .5]) {
      final t = moving ? (loop.value + phase) % 1 : phase + .25;
      canvas.drawCircle(
        o,
        r * (.4 + .6 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = colour.withValues(alpha: (1 - t) * .7),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.colour != colour || old.moving != moving;
}

/// One part of the note in a sheet: its words to change. The sheet owns its field, so nothing is thrown away while the
/// sheet is still sliding out (the monkey found that).
class ProEditField extends StatefulWidget {
  const ProEditField({super.key, required this.text, required this.onSave, this.label = 'Save', this.lines = 3});

  final String text;
  final ValueChanged<String> onSave;
  final String label;
  final int lines;

  @override
  State<ProEditField> createState() => _ProEditFieldState();
}

class _ProEditFieldState extends State<ProEditField> {
  late final _field = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PzInput(controller: _field, lines: widget.lines),
      const SizedBox(height: 16),
      CapsuleButton(
        label: widget.label,
        expand: true,
        onPressed: () {
          widget.onSave(_field.text.trim());
          Navigator.of(context).maybePop();
        },
      ),
    ],
  );
}

/// How one check stands: done, still to come, or missing (in `warning`, never a verdict colour).
enum Check { done, waiting, missing }

/// One check as a bead: ink when done, a muted ring while it waits (3:1 by day and night), `warning` when something is missing.
class CheckBead extends StatelessWidget {
  const CheckBead(this.state, {super.key, this.size = 14});

  final Check state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          Check.done => c.ink,
          Check.waiting => c.card,
          Check.missing => c.warning,
        },
        border: switch (state) {
          Check.done => null,
          Check.waiting => Border.all(color: c.muted, width: 1.5),
          Check.missing => Border.all(color: c.warningDeep, width: 1.5),
        },
      ),
    );
  }
}

/// Forty week beads in two rows of twenty: past small and muted, today the Now dot, stops on the plan bigger in their
/// state (done ink, to come a ring, missed `warning`).
class PregnancyBeadsPainter extends CustomPainter {
  PregnancyBeadsPainter({
    required this.now,
    required this.stops,
    required this.ink,
    required this.ring,
    required this.past,
    required this.warn,
    required this.warnDeep,
    required this.brand,
    required this.card,
    required this.text,
  });

  final TextScaler text;
  final int now;
  final Map<int, Check> stops;
  final Color ink;
  final Color ring;
  final Color past;
  final Color warn;
  final Color warnDeep;
  final Color brand;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / 20;
    final labelH = _label('40').height;
    final rowH = (size.height - 2 * labelH) / 2;
    for (var w = 1; w <= 40; w++) {
      final row = (w - 1) ~/ 20;
      final o = Offset(gap * ((w - 1) % 20 + .5), row * (rowH + labelH) + rowH / 2);
      final stop = stops[w];
      final r = stop == null ? math.min(gap * .2, 3.5) : math.min(gap * .4, 8.0);
      if (w == now) {
        canvas.drawCircle(o, math.max(r, 6) + 5, Paint()..color = brand.withValues(alpha: .18));
        canvas.drawCircle(o, math.max(r, 6), Paint()..color = brand);
      } else {
        switch (stop) {
          case Check.done:
            canvas.drawCircle(o, r, Paint()..color = ink);
          case Check.missing:
            canvas.drawCircle(o, r, Paint()..color = warn);
            canvas.drawCircle(
              o,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = warnDeep,
            );
          case Check.waiting:
            canvas.drawCircle(o, r, Paint()..color = card);
            canvas.drawCircle(
              o,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = ring,
            );
          case null:
            canvas.drawCircle(o, r, Paint()..color = w < now ? past : ring);
        }
      }
      if (w % 10 == 0 || w == 1 || w == 21) {
        final t = _label('$w');
        t.paint(canvas, Offset((o.dx - t.width / 2).clamp(0, size.width - t.width), o.dy + rowH / 2 - 2));
      }
    }
  }

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: past, fontSize: text.scale(12).clamp(12, 15)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(PregnancyBeadsPainter old) =>
      old.now != now || old.ink != ink || old.brand != brand || old.text != text || !mapEquals(old.stops, stops);
}
