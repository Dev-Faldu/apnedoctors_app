// G9, medicines and who to call. Snap all your strips: the camera reads one strip after another, each word it finds
// lights up on the strip, and once it's sure the strip drops into a little tray, so you watch your medicines collect.
// Then the read-back: each strip drawn as it is, what was read and where from, anything unsure in `warning` with
// "Check this", how you take it in your doctor's words (never a dose from us). Then who to call first, picked from the
// phone's own contact list.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../../shared/indian_phone.dart';
import '../kit.dart';
import '../sample.dart';

/// A strip as it's drawn: the name printed on the foil, its pills in their blisters, batch and expiry on the edge.
class StripMed {
  const StripMed(
    this.name,
    this.strength, {
    required this.kind,
    this.capsule = false,
    this.batch = '',
    this.exp = '',
    this.cut = false,
  });

  final String name;
  final String strength;

  /// The pastel the pills are drawn in, until each medicine carries its own look.
  final PorcelainKind kind;
  final bool capsule;
  final String batch;

  /// As printed on the strip, "09/2027".
  final String exp;

  /// Torn across, so only part of the name is left (G9-01).
  final bool cut;
}

/// The camera's three strips (the atlas sample: Priya's drawer).
const sampleStrips = [
  StripMed('Amoxicillin', '500 mg', kind: PorcelainKind.visit, capsule: true, batch: 'AMX2311', exp: '09/2027'),
  StripMed('Paracetamol', '650 mg', kind: PorcelainKind.now, batch: 'PCM0458', exp: '01/2028'),
  StripMed('Cetirizine', '10 mg', kind: PorcelainKind.later, batch: 'CTZ1102', exp: '03/2026'),
];

/// The camera is a photograph of the world, the same by day and night.
const _scene = Color(0xFF2A2A2E);
const _glass = Color(0xCC1C1C1E);
const _lamp = Color(0xFF3B3B41);
const _white = Color(0xFFFFFFFF);

// ------------------------------------------------------------------------------------------------------- the strip

/// A strip drawn at its own size (300 × 140), to be fitted by its parent. [sweep] runs a band of light across it while
/// it's read (0 to 1, null for none); [boxed] rings each word it has found; [locked] turns those rings mint.
class StripArt extends StatelessWidget {
  const StripArt(this.med, {super.key, this.sweep, this.boxed = 0, this.locked = false, this.left});

  static const size = Size(300, 140);

  final StripMed med;

  /// How many are still in their blisters, the rest pushed out from the end; null for a full strip (G17's refill).
  final int? left;
  final double? sweep;

  /// 0 none, 1 the name, 2 the name and the edge.
  final int boxed;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = med.kind.palette(c);
    final ring = locked ? c.mintDeep : c.skyDeep;
    BoxDecoration box(bool on) => BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: on ? ring : const Color(0x00000000), width: 2),
      color: on ? (locked ? c.mint : c.sky).withValues(alpha: .55) : null,
    );
    final strip = Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.card, c.stack1, c.stack2, c.card],
          stops: const [0, .45, .7, 1],
        ),
        border: Border.all(color: c.hairlineStrong),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 10,
            top: 8,
            child: AnimatedContainer(
              duration: PorcelainTimes.quick,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: box(boxed >= 1),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: med.name),
                    TextSpan(
                      text: '  ${med.strength}',
                      style: TextStyle(color: c.muted, fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ],
                ),
                maxLines: 1,
                softWrap: false,
                style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w800, fontSize: 19),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            top: 42,
            height: 72,
            child: CustomPaint(painter: _BlisterPainter(med.capsule, pal, c, left)),
          ),
          Positioned(
            left: 10,
            bottom: 4,
            child: AnimatedContainer(
              duration: PorcelainTimes.quick,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: box(boxed >= 2),
              child: Text(
                'B.No ${med.batch}   EXP ${med.exp}',
                maxLines: 1,
                softWrap: false,
                style: PorcelainText.caption.copyWith(
                  color: c.muted,
                  fontSize: 11,
                  letterSpacing: .8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (sweep case final s?)
            Positioned(
              left: -60 + (size.width + 60) * s,
              top: 0,
              bottom: 0,
              width: 60,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [c.sky.withValues(alpha: 0), c.sky.withValues(alpha: .7), c.sky.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox.fromSize(
          size: size,
          child: med.cut ? ClipPath(clipper: _TornClipper(), child: strip) : strip,
        ),
      ),
    );
  }
}

/// Two rows of blisters, each holding a tablet or a capsule in the medicine's pastel.
class _BlisterPainter extends CustomPainter {
  _BlisterPainter(this.capsule, this.pal, this.c, [this.left]);

  final bool capsule;
  final RolePalette pal;
  final PorcelainColors c;
  final int? left;

  @override
  void paint(Canvas canvas, Size size) {
    final cols = capsule ? 4 : 5;
    final cellW = size.width / cols;
    final cellH = size.height / 2;
    final bump = Paint()..color = c.stack2;
    final bumpLine = Paint()
      ..color = c.hairlineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final fill = Paint()..color = pal.print;
    final rim = Paint()
      ..color = pal.deep.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final white = Paint()..color = c.card;
    final torn = Paint()
      ..color = c.muted.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final full = left ?? cols * 2;
    for (var r = 0; r < 2; r++) {
      for (var i = 0; i < cols; i++) {
        final centre = Offset(cellW * (i + .5), cellH * (r + .5));
        // Pushed out from the far end: the foil torn open, the blister empty.
        if (i * 2 + r >= full) {
          final hole = capsule
              ? RRect.fromRectAndRadius(
                  Rect.fromCenter(center: centre, width: cellW - 12, height: cellH - 10),
                  const Radius.circular(20),
                )
              : RRect.fromRectAndRadius(
                  Rect.fromCircle(center: centre, radius: (math.min(cellW, cellH) - 8) / 2),
                  Radius.circular((math.min(cellW, cellH) - 8) / 2),
                );
          canvas.drawRRect(hole, Paint()..color = c.stack1);
          canvas.drawRRect(hole, bumpLine);
          final w = hole.width / 2 - 6;
          canvas.drawPath(
            Path()
              ..moveTo(centre.dx - w, centre.dy - 2)
              ..lineTo(centre.dx - w / 3, centre.dy + 3)
              ..lineTo(centre.dx + w / 4, centre.dy - 3)
              ..lineTo(centre.dx + w, centre.dy + 2),
            torn,
          );
          continue;
        }
        if (capsule) {
          final outer = RRect.fromRectAndRadius(
            Rect.fromCenter(center: centre, width: cellW - 12, height: cellH - 10),
            const Radius.circular(20),
          );
          canvas.drawRRect(outer, bump);
          canvas.drawRRect(outer, bumpLine);
          final pill = Rect.fromCenter(center: centre, width: cellW - 22, height: cellH - 20);
          final r2 = RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2));
          canvas.save();
          canvas.clipRRect(r2);
          canvas.drawRect(Rect.fromLTRB(pill.left, pill.top, pill.center.dx, pill.bottom), fill);
          canvas.drawRect(Rect.fromLTRB(pill.center.dx, pill.top, pill.right, pill.bottom), white);
          canvas.restore();
          canvas.drawRRect(r2, rim);
          canvas.drawLine(Offset(pill.center.dx, pill.top), Offset(pill.center.dx, pill.bottom), rim);
        } else {
          final d = math.min(cellW, cellH) - 8;
          canvas.drawCircle(centre, d / 2, bump);
          canvas.drawCircle(centre, d / 2, bumpLine);
          canvas.drawCircle(centre, d / 2 - 5, fill);
          canvas.drawCircle(centre, d / 2 - 5, rim);
          canvas.drawLine(centre.translate(-(d / 2 - 9), 0), centre.translate(d / 2 - 9, 0), rim);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BlisterPainter old) => old.capsule != capsule || old.pal != pal || old.c != c || old.left != left;
}

/// A strip torn across: the right side is gone, along a zigzag.
class _TornClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final x = size.width * .27;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(x, 0);
    const teeth = 8;
    for (var i = 1; i <= teeth; i++) {
      path.lineTo(x + (i.isOdd ? 12 : 0), size.height * i / teeth);
    }
    return path
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_TornClipper old) => false;
}

// ------------------------------------------------------------------------------------------------------ the camera

/// G9. The camera takes one strip after another: each slides in, the words it reads light up, it locks mint, and it
/// drops into the tray. With reduced motion, the third strip is held, read, with two already in the tray.
class SnapStrips extends StatefulWidget {
  const SnapStrips({super.key, this.strips = sampleStrips});

  final List<StripMed> strips;

  /// One strip's turn, in seconds: in 0.5, read 0.8, locked 0.5, into the tray 0.6, a breath 0.2.
  static const turn = 2.6;

  @override
  State<SnapStrips> createState() => _SnapStripsState();
}

class _SnapStripsState extends State<SnapStrips> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_loop * 1000).round()),
  );
  var _lastLocked = 0;

  double get _loop => widget.strips.length * SnapStrips.turn + 1.2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveWorld.maybeOf(context) != null
      ? const TypedStrips()
      : PorcelainScope(
          mode: PorcelainMode.day,
          child: Builder(
            builder: (context) {
              final mq = MediaQuery.of(context);
              return ColoredBox(
                color: _scene,
                child: Padding(
                  padding: EdgeInsets.only(top: math.max(mq.padding.top, 16) + 4, bottom: mq.padding.bottom + 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5),
                        child: Row(
                          children: [
                            BackCircle(onPressed: () => back(context), label: 'Close', glyph: RisoGlyph.close),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Snap your strips', style: PorcelainText.headline.copyWith(color: _white)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Semantics(
                          label: 'Camera. Hold a strip flat and it snaps by itself.',
                          child: RepaintBoundary(
                            child: AnimatedBuilder(animation: _clock, builder: (context, _) => _frame(context)),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CapsuleButton(
                              label: 'Done, read them',
                              onPressed: () => to(context, 'G9-read'),
                              tone: CapsuleTone.white,
                              large: true,
                              expand: true,
                            ),
                            const SizedBox(height: 6),
                            Center(
                              child: Pressable(
                                onTap: () => to(context, 'G9-call'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Text(
                                    'I don’t take any',
                                    style: PorcelainText.sub.copyWith(color: _white, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );

  /// Seconds into the loop: the clock, or the held frame.
  double get _t => porcelainMotion(context) ? _clock.value * _loop : (widget.strips.length - 1) * SnapStrips.turn + 1.5;

  Widget _frame(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = _t;
    final n = widget.strips.length;
    double local(int i) => t - i * SnapStrips.turn;
    final locked = [for (var i = 0; i < n; i++) local(i) >= 1.3].where((x) => x).length;
    if (locked > _lastLocked) HapticFeedback.selectionClick();
    _lastLocked = locked;
    final fade = t > _loop - .4 ? 1 - (t - (_loop - .4)) / .4 : 1.0;
    final current = [
      for (var i = 0; i < n; i++)
        if (local(i) >= 0 && local(i) < 2.4) i,
    ].firstOrNull;
    final hold = current != null && local(current) >= 1.3 && local(current) < 1.9;
    return LayoutBuilder(
      builder: (context, box) {
        const trayH = 78.0;
        final pillH = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 116.0 : 52.0;
        final w = box.maxWidth;
        final frameH = math.max(80.0, box.maxHeight - trayH - pillH - 16);
        final stripW = math.min(math.min(w - 76, 330.0), (frameH - 36) * StripArt.size.aspectRatio);
        final stripH = stripW / StripArt.size.aspectRatio;
        final centre = Offset(w / 2, pillH + frameH / 2);
        final trayTop = box.maxHeight - trayH;
        const miniW = 92.0;
        Offset slot(int i) => Offset(PorcelainSpace.s5 + 18 + miniW / 2 + i * 54, trayTop + trayH / 2);
        const slotTurn = [-7.0, 4.0, -3.0, 6.0, -5.0];

        Widget placed(int i, {required Offset at, required double width, required double turn, double opacity = 1}) {
          final u = local(i);
          final reading = u >= .5 && u < 1.3;
          return Positioned(
            left: at.dx - StripArt.size.width / 2,
            top: at.dy - StripArt.size.height / 2,
            child: Opacity(
              opacity: opacity.clamp(0, 1),
              child: Transform.rotate(
                angle: turn * math.pi / 180,
                child: Transform.scale(
                  scale: width / StripArt.size.width,
                  child: StripArt(
                    widget.strips[i],
                    sweep: reading ? ((u - .5) / .8).clamp(0, 1) : null,
                    boxed: u < .5 ? 0 : (u < .5 + .8 * .45 ? 0 : (u < .5 + .8 * .85 ? 1 : 2)),
                    locked: u >= 1.3,
                  ),
                ),
              ),
            ),
          );
        }

        final corners = hold ? c.mint : _white;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // a lamp over the table
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, (centre.dy / box.maxHeight) * 2 - 1),
                    radius: .9,
                    colors: const [_lamp, _scene],
                  ),
                ),
              ),
            ),
            Positioned(
              left: centre.dx - stripW / 2 - 18,
              top: centre.dy - stripH / 2 - 18,
              width: stripW + 36,
              height: stripH + 36,
              child: CustomPaint(painter: _CornersPainter(corners)),
            ),
            // the tray
            Positioned(
              left: PorcelainSpace.s5,
              right: PorcelainSpace.s5,
              top: trayTop,
              height: trayH,
              child: Container(
                decoration: BoxDecoration(color: _glass, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 18),
                child: Text(
                  locked == 0 ? 'Strips land here' : (locked == 1 ? '1 strip' : '$locked strips'),
                  style: PorcelainText.sub.copyWith(
                    color: locked == 0 ? _white.withValues(alpha: .7) : _white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < n; i++)
              if (local(i) >= 2.4) placed(i, at: slot(i), width: miniW, turn: slotTurn[i % 5], opacity: fade),
            if (current case final i?)
              () {
                final u = local(i);
                final slide = Curves.easeOutCubic.transform((u / .5).clamp(0, 1));
                final fly = Curves.easeInOutCubic.transform(((u - 1.8) / .6).clamp(0, 1));
                final from = centre.translate((1 - slide) * w * .9, 0);
                final at = Offset.lerp(from, slot(i), fly)!;
                final turn = -10 + 7 * slide + (slotTurn[i % 5] + 3) * fly;
                return placed(i, at: at, width: stripW + (miniW - stripW) * fly, turn: turn);
              }(),
            Positioned(
              left: PorcelainSpace.s5,
              right: PorcelainSpace.s5,
              top: 0,
              height: pillH,
              child: Center(
                child: AnimatedSwitcher(
                  duration: porcelainMotion(context) ? PorcelainTimes.glide : const Duration(microseconds: 1),
                  // the old line goes before the new one comes, so two never overlap
                  switchInCurve: const Interval(.5, 1, curve: Curves.easeOut),
                  switchOutCurve: const Interval(.5, 1, curve: Curves.easeIn),
                  child: hold
                      ? _GlassLine(
                          key: ValueKey('got$current'),
                          text: 'Got it: ${widget.strips[current].name} ${widget.strips[current].strength}',
                          check: true,
                        )
                      : const _GlassLine(key: ValueKey('hint'), text: 'Hold it flat. It snaps by itself.'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A line of white words on dark glass (the camera's hint, "Got it").
class _GlassLine extends StatelessWidget {
  const _GlassLine({super.key, required this.text, this.check = false});

  final String text;
  final bool check;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const ShapeDecoration(shape: StadiumBorder(), color: _glass),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (check) ...[RisoIcon(RisoGlyph.check, size: 16, color: c.mint, printed: false), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: PorcelainText.sub.copyWith(color: _white, fontWeight: check ? FontWeight.w700 : null),
            ),
          ),
        ],
      ),
    );
  }
}

/// The viewfinder's four corners.
class _CornersPainter extends CustomPainter {
  _CornersPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    const l = 26.0;
    const r = 14.0;
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    for (final (dx, dy) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      final sx = dx == 0 ? 1 : -1;
      final sy = dy == 0 ? 1 : -1;
      final x = dx * w;
      final y = dy * h;
      final path = Path()
        ..moveTo(x, y + sy * l)
        ..lineTo(x, y + sy * r)
        ..arcToPoint(Offset(x + sx * r, y), radius: const Radius.circular(r), clockwise: sx * sy > 0)
        ..lineTo(x + sx * l, y);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_CornersPainter old) => old.colour != colour;
}

// -------------------------------------------------------------------------------------------------- the read-back

/// What was read from one strip, and where.
class ReadStrip {
  const ReadStrip(
    this.med, {
    this.count = 1,
    this.unsure = const {},
    this.from = const {},
    this.expired,
    this.prescriptionOnly = false,
    this.take = const {},
  });

  final StripMed med;

  /// The same medicine snapped more than once, kept as one with its count (G9-03).
  final int count;

  /// Fields read but not surely: 'Name', 'Batch', 'Expiry'.
  final Set<String> unsure;

  /// Where on the strip each field was read.
  final Map<String, String> from;

  /// "March 2026": said plainly, with no advice.
  final String? expired;

  /// Needs a prescription and none is on file: on the list, not on the day, until the doctor adds it.
  final bool prescriptionOnly;

  /// How they take it, as their doctor told them.
  final Set<String> take;
}

const _takeWays = ['Morning', 'Afternoon', 'Night', 'When needed'];
const notSureTake = 'Not sure: ask your doctor';

const sampleRead = [
  ReadStrip(
    StripMed('Amoxicillin', '500 mg', kind: PorcelainKind.visit, capsule: true, batch: 'AMX2311', exp: '09/2027'),
    unsure: {'Expiry'},
    from: {'Batch': 'Read from the edge.', 'Expiry': 'Faint print on the edge.'},
    prescriptionOnly: true,
    take: {'Morning', 'Night'},
  ),
  ReadStrip(
    StripMed('Paracetamol', '650 mg', kind: PorcelainKind.now, batch: 'PCM0458', exp: '01/2028'),
    count: 2,
    from: {'Batch': 'Read from the edge.', 'Expiry': 'Read from the edge.'},
    take: {'When needed'},
  ),
  ReadStrip(
    StripMed('Cetirizine', '10 mg', kind: PorcelainKind.later, batch: 'CTZ1102', exp: '03/2026'),
    from: {'Batch': 'Read from the edge.', 'Expiry': 'Read from the edge.'},
    expired: 'March 2026',
  ),
];

/// G9-01: a strip torn across; the name is half there.
const sampleCut = ReadStrip(
  StripMed('Pantoprazole', '40 mg', kind: PorcelainKind.report, batch: 'PTZ0907', exp: '06/2027', cut: true),
  unsure: {'Name'},
  from: {'Name': 'Only “Pantop” is left on the strip.', 'Expiry': 'Read from the edge.'},
);

/// G9-read. One card per strip, drawn as it is; nothing is saved until "These are right".
class StripsRead extends StatelessWidget {
  const StripsRead({super.key, this.strips = sampleRead});

  final List<ReadStrip> strips;

  @override
  Widget build(BuildContext context) => LiveWorld.maybeOf(context) != null
      ? const TypedStrips()
      : FlowStepScaffold(
          onBack: () => back(context),
          question: 'Your strips',
          line: 'Check what we read. Nothing’s saved yet.',
          action: dock('These are right', () => to(context, 'G9-call')),
          footer: Center(
            child: TextLink(label: 'Snap another', onPressed: () => to(context, 'G9')),
          ),
          body: Stacked([for (final (i, s) in strips.indexed) Entrance(index: i, child: _StripCard(s))], gap: 14),
        );
}

class _StripCard extends StatefulWidget {
  const _StripCard(this.read);

  final ReadStrip read;

  @override
  State<_StripCard> createState() => _StripCardState();
}

class _StripCardState extends State<_StripCard> {
  late final _take = {...widget.read.take};
  late final _name = TextEditingController(text: widget.read.med.cut ? '' : widget.read.med.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toggle(String way) => setState(() {
    if (way == notSureTake) {
      final on = _take.contains(notSureTake);
      _take.clear();
      if (!on) _take.add(notSureTake);
    } else {
      _take.remove(notSureTake);
      if (!_take.remove(way)) _take.add(way);
    }
  });

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final r = widget.read;
    final m = r.med;
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final expiry = _monthYear(m.exp);
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.headline(m.cut ? 'Name cut off' : m.name),
        Txt.sub('${m.strength} · ${m.capsule ? 'capsule' : 'tablet'}', muted: true),
        if (r.count > 1) ...[
          const SizedBox(height: 6),
          KindPill(label: '${r.count} strips', palette: PorcelainKind.report.palette(c)),
        ],
      ],
    );
    final tiles = [
      _ReadTile('Batch', m.batch, unsure: r.unsure.contains('Batch'), from: r.from['Batch']),
      _ReadTile('Expiry', expiry, unsure: r.unsure.contains('Expiry'), from: r.from['Expiry']),
    ];
    return PorcelainCard(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (big) ...[
            Align(alignment: Alignment.centerLeft, child: _StripSticker(m, width: 200)),
            const SizedBox(height: 14),
            title,
          ] else
            Row(
              children: [
                _StripSticker(m, width: 150),
                const SizedBox(width: 16),
                Expanded(child: title),
              ],
            ),
          const SizedBox(height: 14),
          if (m.cut) ...[_CutName(controller: _name, from: r.from['Name']), const SizedBox(height: 10)],
          if (big)
            Stacked(tiles, gap: 8)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tiles[0]),
                const SizedBox(width: 8),
                Expanded(child: tiles[1]),
              ],
            ),
          if (r.expired case final e?) ...[
            const SizedBox(height: 12),
            _Note(glyph: RisoGlyph.clock, text: 'This strip expired in $e.'),
          ],
          if (r.prescriptionOnly) ...[
            const SizedBox(height: 12),
            const _Note(
              glyph: RisoGlyph.care,
              text: 'Ask your doctor to add it to your plan. Till then it’s on your list, not your day.',
              lilac: true,
            ),
          ],
          const SizedBox(height: 14),
          Txt.label('How your doctor told you to take it'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final way in [..._takeWays, notSureTake])
                _TakeChip(way, on: _take.contains(way), onTap: () => _toggle(way)),
            ],
          ),
          if (_take.contains(notSureTake) || _take.isEmpty) ...[
            const SizedBox(height: 8),
            Txt.caption('It stays off your day until your doctor says.', color: c.muted),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------ typed, in the real app

/// G9 in the real app: each strip typed as it's printed, drawn as you type, with how your doctor told you to take it.
/// Reading strips with the camera waits for the private AI endpoint, and it says so. Strength only with its unit;
/// never a dose from us (CP-03). Kept on this phone as your list until a doctor or you add how much to your day.
class TypedStrips extends StatefulWidget {
  const TypedStrips({super.key});

  @override
  State<TypedStrips> createState() => _TypedStripsState();
}

class _TypedStripsState extends State<TypedStrips> {
  final _strips = <LiveStrip>[];
  final _name = TextEditingController();
  final _strength = TextEditingController();
  var _started = false;
  var _saving = false;
  String? _note;

  static const _kinds = [PorcelainKind.visit, PorcelainKind.now, PorcelainKind.later, PorcelainKind.report];

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _strength.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _strips.addAll(LiveWorld.maybeOf(context)?.setup.strips ?? const []);
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    super.dispose();
  }

  /// What's wrong with the strength as typed, or null: digits need their unit ("500 mg").
  String? get _strengthIssue {
    final t = _strength.text.trim();
    if (t.isEmpty) return null;
    return RegExp(r'^\d+(\.\d+)?\s*(mg|mcg|g|ml|iu|%|mg/ml|mg/5ml)$', caseSensitive: false).hasMatch(t)
        ? null
        : 'Write it with its unit, as printed: 500 mg.';
  }

  void _add() {
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2 || _strengthIssue != null) return;
    if (_strips.any((x) => x.name.toLowerCase() == name.toLowerCase() && x.strength == _strength.text.trim())) {
      setState(() => _note = '$name is on your list already.');
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _strips.add(LiveStrip(name: name, strength: _strength.text.trim()));
      _name.clear();
      _strength.clear();
      _note = null;
    });
  }

  void _take(int i, String way) {
    final s = _strips[i];
    final now = {...s.how.split(', ').where((w) => w.isNotEmpty)};
    if (way == notSureTake) {
      now.clear();
    } else if (!now.remove(way)) {
      now.add(way);
    }
    setState(
      () => _strips[i] = LiveStrip(
        name: s.name,
        strength: s.strength,
        how: [
          for (final w in _takeWays)
            if (now.contains(w)) w,
        ].join(', '),
      ),
    );
  }

  Future<void> _go(List<LiveStrip> strips) async {
    final live = LiveWorld.read(context);
    if (live == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final wrong = await live.save(SaveStrips(strips));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong;
    });
    if (wrong == null) to(context, 'G9-call');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final typing = _name.text.trim().length >= 2;
    final issue = _strengthIssue;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'Your medicines',
      line: 'Type each as it’s printed on its strip. Reading strips with the camera switches on soon.',
      action: dock(
        _strips.isEmpty ? 'Continue' : 'These are right',
        _saving ? null : () => _go(_strips),
        busy: _saving,
      ),
      footer: Center(
        child: TextLink(label: 'I don’t take any', onPressed: _saving ? null : () => _go(const [])),
      ),
      body: Stacked([
        if (_note != null) Txt.sub(_note!),
        for (final (i, s) in _strips.indexed)
          Entrance(
            index: i,
            child: PorcelainCard(
              padding: const EdgeInsets.all(PorcelainSpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _StripSticker(StripMed(s.name, s.strength, kind: _kinds[i % _kinds.length]), width: 130),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [Txt.headline(s.name), if (s.strength.isNotEmpty) Txt.sub(s.strength, muted: true)],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Txt.label('How your doctor told you to take it'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final way in _takeWays)
                        _TakeChip(way, on: s.how.split(', ').contains(way), onTap: () => _take(i, way)),
                      _TakeChip(notSureTake, on: s.how.isEmpty, onTap: () => _take(i, notSureTake)),
                    ],
                  ),
                  if (s.how.isEmpty) ...[
                    const SizedBox(height: 8),
                    Txt.caption('It stays off your day until your doctor says.', color: c.muted),
                  ],
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink(label: 'Take it off', onPressed: () => setState(() => _strips.removeAt(i))),
                  ),
                ],
              ),
            ),
          ),
        PorcelainCard(
          padding: const EdgeInsets.all(PorcelainSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (typing) ...[
                Center(
                  child: _StripSticker(
                    StripMed(_name.text.trim(), _strength.text.trim(), kind: _kinds[_strips.length % _kinds.length]),
                    width: 180,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Txt.label(_strips.isEmpty ? 'A medicine you take' : 'Another one'),
              const SizedBox(height: 8),
              _TypedField(controller: _name, hint: 'Name, as printed', words: true),
              const SizedBox(height: 8),
              _TypedField(controller: _strength, hint: 'Strength, like 500 mg (if it says)', onDone: _add),
              if (issue != null) ...[const SizedBox(height: 6), Txt.caption(issue, color: c.ink)],
              const SizedBox(height: 10),
              CapsuleButton(
                label: 'Add to my list',
                tone: CapsuleTone.white,
                onPressed: typing && issue == null ? _add : null,
                expand: true,
              ),
            ],
          ),
        ),
      ], gap: 14),
    );
  }
}

class _TypedField extends StatelessWidget {
  const _TypedField({
    required this.controller,
    required this.hint,
    this.words = false,
    this.phone = false,
    this.onDone,
  });

  final TextEditingController controller;
  final String hint;
  final bool words;
  final bool phone;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        border: Border.all(color: c.hairline),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: controller,
          textCapitalization: words ? TextCapitalization.words : TextCapitalization.none,
          keyboardType: phone ? TextInputType.phone : TextInputType.text,
          style: PorcelainText.row.copyWith(color: c.ink),
          cursorColor: c.ink,
          maxLength: phone ? 16 : 60,
          onSubmitted: (_) => onDone?.call(),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            hintText: hint,
            hintStyle: PorcelainText.row.copyWith(color: c.faint),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      ),
    );
  }
}

/// The strip as a small sticker on its card, a little tilted, with a soft shadow.
class _StripSticker extends StatelessWidget {
  const _StripSticker(this.med, {required this.width});

  final StripMed med;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Transform.rotate(
      angle: -3 * math.pi / 180,
      child: Container(
        width: width,
        // a torn strip has no box to cast a shadow from
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: med.cut ? null : p.shadows.floatChrome,
        ),
        child: FittedBox(child: StripArt(med)),
      ),
    );
  }
}

/// "09/2027" → "Sep 2027".
String _monthYear(String printed) {
  final parts = printed.split('/');
  if (parts.length != 2) return printed;
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final m = int.tryParse(parts[0]);
  return m == null || m < 1 || m > 12 ? printed : '${months[m - 1]} ${parts[1]}';
}

/// A field as read: tap it to see where on the strip it came from. Unsure, it wears `warning` and "Check this".
class _ReadTile extends StatefulWidget {
  const _ReadTile(this.label, this.value, {this.unsure = false, this.from});

  final String label;
  final String value;
  final bool unsure;
  final String? from;

  @override
  State<_ReadTile> createState() => _ReadTileState();
}

class _ReadTileState extends State<_ReadTile> {
  late var _open = widget.unsure;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final u = widget.unsure;
    final ink = u ? c.warningDeep : c.muted;
    return Pressable(
      onTap: widget.from == null ? null : () => setState(() => _open = !_open),
      semanticLabel: '${widget.label}: ${widget.value}${u ? '. Check this' : ''}',
      child: AnimatedContainer(
        duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          color: u ? c.warning : c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon),
          border: Border.all(color: u ? c.warning : c.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Txt.caption(widget.label, color: ink)),
                if (u)
                  KindPill(
                    label: 'Check this',
                    palette: RolePalette(fill: c.card, deep: c.warningDeep, print: c.warningDeep),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Txt.row(widget.value, tabular: true),
            AnimatedSize(
              duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
              alignment: Alignment.topLeft,
              child: _open && widget.from != null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Txt.caption(widget.from!, color: ink),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// G9-01: half the name is gone, so it's typed by hand as it's printed.
class _CutName extends StatelessWidget {
  const _CutName({required this.controller, this.from});

  final TextEditingController controller;
  final String? from;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Txt.caption('Name', color: c.warningDeep)),
              KindPill(
                label: 'Check this',
                palette: RolePalette(fill: c.card, deep: c.warningDeep, print: c.warningDeep),
              ),
            ],
          ),
          if (from case final f?) ...[const SizedBox(height: 2), Txt.caption(f, color: c.warningDeep)],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(PorcelainRadius.chip),
              border: Border.all(color: c.hairline),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.words,
                style: PorcelainText.row.copyWith(color: c.ink),
                cursorColor: c.ink,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Type it as it’s printed',
                  hintStyle: PorcelainText.row.copyWith(color: c.faint),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A plain line with its small icon: expired, or waiting for the doctor.
class _Note extends StatelessWidget {
  const _Note({required this.glyph, required this.text, this.lilac = false});

  final RisoGlyph glyph;
  final String text;
  final bool lilac;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final ink = lilac ? c.lilacDeep : c.ink;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: lilac ? c.lilac : c.stack1,
        borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RisoIcon(glyph, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(child: Txt.sub(text, color: ink)),
        ],
      ),
    );
  }
}

/// One way of taking it, as the doctor said (Morning, When needed, Not sure).
class _TakeChip extends StatelessWidget {
  const _TakeChip(this.label, {required this.on, required this.onTap, this.kind = PorcelainKind.later});

  final String label;
  final bool on;
  final VoidCallback onTap;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = kind.palette(c);
    return Semantics(
      selected: on,
      button: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: on ? pal.print : c.hairline)),
            color: on ? pal.fill : c.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on) ...[
                RisoIcon(RisoGlyph.check, size: 16, color: pal.deep, printed: false),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Txt.sub(label, color: on ? pal.deep : c.ink, bold: on),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ who to call

/// Who was picked from the phone's own contact list.
enum CallPick {
  /// Nobody yet.
  none,

  /// Mumma, with a mobile number.
  picked,

  /// G9-04: a contact with only a landline.
  noMobile,

  /// G9-05: their own number.
  self,
}

const _relations = ['Mother', 'Father', 'Partner', 'Sibling', 'Friend', 'Other'];

/// G9-call. Who to call first: picked from the phone's own list (it needs no contacts permission, and we see only the
/// one picked), shown big with a ring that rings, their name and number, and who they are to you.
class WhoToCall extends StatefulWidget {
  const WhoToCall({super.key, this.pick = CallPick.picked});

  final CallPick pick;

  @override
  State<WhoToCall> createState() => _WhoToCallState();
}

class _WhoToCallState extends State<WhoToCall> {
  late var _pick = widget.pick;
  var _relation = 'Mother';

  @override
  Widget build(BuildContext context) {
    if (LiveWorld.maybeOf(context) != null) return const _LiveWhoToCall();
    final c = Porcelain.of(context).colors;
    final (name, number) = switch (_pick) {
      CallPick.none => ('', ''),
      CallPick.picked => (Sample.mumma, '+91 98250 12341'),
      CallPick.noMobile => ('Papa', '079 2654 3210'),
      CallPick.self => (Sample.meFull, '+91 98765 43210'),
    };
    final problem = switch (_pick) {
      CallPick.noMobile => 'Papa has only a landline here. Pick a mobile number, so a call or a text gets through.',
      CallPick.self => 'That’s your own number. Pick someone else.',
      _ => null,
    };
    final ready = _pick == CallPick.picked;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'Who should we call?',
      line: 'First on your card in an emergency.',
      action: dock('Continue', ready ? () => to(context, 'MD17') : null),
      footer: Center(
        child: TextLink(label: 'Skip for now', onPressed: () => to(context, 'MD17')),
      ),
      body: Stacked([
        Center(
          child: _CallFirst(name: name, ringing: ready),
        ),
        if (_pick != CallPick.none)
          Column(
            children: [
              if (ready) Txt.caption('CALL FIRST', color: c.muted, center: true),
              Txt.title(name, center: true),
              Txt.sub(number, muted: true, center: true, tabular: true),
            ],
          ),
        if (problem case final p?)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Txt.sub(p, color: c.warningDeep),
          ),
        if (ready)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _relations)
                _TakeChip(r, on: _relation == r, kind: PorcelainKind.fam, onTap: () => setState(() => _relation = r)),
            ],
          ),
        CapsuleButton(
          label: ready ? 'Pick someone else' : 'Pick from your contacts',
          icon: RisoGlyph.fam,
          tone: ready ? CapsuleTone.white : CapsuleTone.ink,
          expand: true,
          onPressed: () => setState(() => _pick = CallPick.picked),
        ),
        Txt.caption(
          ready
              ? 'Only their name and number go on your card. We never message them without you.'
              : 'We see only the one you pick.',
          color: c.muted,
          center: true,
        ),
      ], gap: 14),
    );
  }
}

/// The card's words for who someone is, as the server keeps them.
const _cardRelations = [
  ('mumma', 'Mumma'),
  ('papa', 'Papa'),
  ('didi', 'Didi'),
  ('bhai', 'Bhai'),
  ('partner', 'Partner'),
  ('friend', 'Friend'),
  ('other', 'Someone else'),
];

/// Who to call in the real app: their name and mobile typed (we see nothing else of the phone's contacts), who they are
/// to you, the ring once it's a mobile; a landline (G9-04) or your own number (G9-05) asks again. Continue saves your
/// medical ID to your account: blood group, allergies, what a doctor told you and who to call.
class _LiveWhoToCall extends StatefulWidget {
  const _LiveWhoToCall();

  @override
  State<_LiveWhoToCall> createState() => _LiveWhoToCallState();
}

class _LiveWhoToCallState extends State<_LiveWhoToCall> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  var _relation = 'mumma';
  var _started = false;
  var _saving = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _number.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final kept = LiveWorld.maybeOf(context)?.setup.call;
    if (kept != null) {
      _name.text = kept.name;
      _number.text = '${kept.phone.substring(0, 5)} ${kept.phone.substring(5)}';
      _relation = kept.relation;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  /// The ten digits once it's a mobile, else null.
  String? get _mobile => switch (parseIndianPhone(_number.text)) {
    PhoneOk(:final national) => national,
    _ => null,
  };

  String? _problem(LiveMe me) {
    final t = _number.text.replaceAll(RegExp(r'\D'), '');
    if (t.isEmpty) return null;
    final m = _mobile;
    if (m != null && m == me.ownDigits) return 'That’s your own number. Pick someone else.';
    if (t.length >= 10 && m == null) {
      return t.startsWith('0') || RegExp(r'^[1-5]').hasMatch(t)
          ? 'That looks like a landline. Pick a mobile number, so a call or a text gets through.'
          : 'That doesn’t look like an Indian mobile number.';
    }
    return null;
  }

  Future<void> _save({bool skip = false}) async {
    final live = LiveWorld.read(context);
    if (live == null || _saving) return;
    final m = _mobile;
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    setState(() {
      _saving = true;
      _note = null;
    });
    final wrong = await live.save(
      SaveCall(skip || m == null ? null : LiveContact(name: name, relation: _relation, phone: m)),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong;
    });
    if (wrong == null) to(context, 'MD17');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final live = LiveWorld.maybeOf(context)!;
    final name = _name.text.trim();
    final problem = _problem(live.me);
    final ready = name.length >= 2 && _mobile != null && problem == null;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'Who should we call?',
      line: 'First on your card in an emergency.',
      action: dock('Continue', ready && !_saving ? () => _save() : null, busy: _saving),
      footer: Center(
        child: TextLink(label: 'Skip for now', onPressed: _saving ? null : () => _save(skip: true)),
      ),
      body: Stacked([
        if (_note != null) Txt.sub(_note!),
        Center(
          child: _CallFirst(name: name, ringing: ready),
        ),
        if (ready)
          Column(
            children: [
              Txt.caption('CALL FIRST', color: c.muted, center: true),
              Txt.title(name, center: true),
              Txt.sub(
                '+91 ${_mobile!.substring(0, 5)} ${_mobile!.substring(5)}',
                muted: true,
                center: true,
                tabular: true,
              ),
            ],
          ),
        _TypedField(controller: _name, hint: 'Their name', words: true),
        _TypedField(controller: _number, hint: 'Their mobile number', phone: true),
        if (problem case final p?)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Txt.sub(p, color: c.warningDeep),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in _cardRelations)
              _TakeChip(
                label,
                on: _relation == key,
                kind: PorcelainKind.fam,
                onTap: () => setState(() => _relation = key),
              ),
          ],
        ),
        Txt.caption(
          'Only their name and number go on your card. We never message them without you.',
          color: c.muted,
          center: true,
        ),
      ], gap: 14),
    );
  }
}

/// The one to call: their initial big in blush, two rings spreading from it like a phone ringing. Nobody yet: a dashed
/// circle waiting.
class _CallFirst extends StatefulWidget {
  const _CallFirst({required this.name, required this.ringing});

  final String name;
  final bool ringing;

  @override
  State<_CallFirst> createState() => _CallFirstState();
}

class _CallFirstState extends State<_CallFirst> with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_CallFirst old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.ringing && porcelainMotion(context)) {
      if (!_ring.isAnimating) _ring.repeat();
    } else {
      _ring.stop();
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
    final pal = PorcelainKind.fam.palette(c);
    const size = 176.0;
    const disc = 104.0;
    if (widget.name.isEmpty) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: CustomPaint(
            size: const Size.square(disc),
            painter: _DashedCircle(c.hairlineStrong),
            child: SizedBox.square(
              dimension: disc,
              child: Center(child: RisoIcon(RisoGlyph.plus, size: 28, color: c.muted)),
            ),
          ),
        ),
      );
    }
    return SizedBox.square(
      dimension: size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ring,
          builder: (context, child) => CustomPaint(
            painter: _RingsPainter(
              widget.ringing ? (porcelainMotion(context) ? _ring.value : .35) : null,
              pal.print,
              disc / 2,
              size / 2,
            ),
            child: child,
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: porcelainMotion(context) ? PorcelainTimes.glide : const Duration(microseconds: 1),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: Initial(widget.name, key: ValueKey(widget.name), size: disc),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two rings spreading out from the disc and fading, half a turn apart.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, this.colour, this.inner, this.outer);

  final double? t;
  final Color colour;
  final double inner;
  final double outer;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t;
    if (v == null) return;
    final centre = size.center(Offset.zero);
    for (final k in [v, (v + .5) % 1]) {
      final r = inner + (outer - inner) * k;
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..color = colour.withValues(alpha: (1 - k) * .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - k) + 1,
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t || old.colour != colour;
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    const dashes = 28;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect.deflate(1), i * 2 * math.pi / dashes, math.pi / dashes, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.colour != colour;
}
