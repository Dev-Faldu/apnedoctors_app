import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../launch/launch_state.dart' show ProStatus;
import 'pro.dart';

/// Partners' paintings (docs/product/specs/pro.md): the a's stethoscope, a mark for each kind and document, and the
/// practice card, which fills as you type and takes a stamp for each document.

/// The stethoscope the a wears on the partner screens, in the a's own units (bowl centre at the origin): ear tips at
/// its sides, the tubes down past the bowl to a joint below it, the chest piece hanging off to the left.
void paintStethoscope(Canvas canvas, {Color tube = AdColors.ink, Color piece = AdColors.haldi}) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6
    ..strokeCap = StrokeCap.round
    ..color = tube;
  final shade = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6
    ..strokeCap = StrokeCap.round
    ..color = AdColors.ink.withValues(alpha: .18);
  final left = Path()
    ..moveTo(-57, -16)
    ..cubicTo(-64, 22, -40, 56, 0, 62);
  final right = Path()
    ..moveTo(58, -16)
    ..cubicTo(66, 22, 42, 56, 0, 62);
  final drop = Path()
    ..moveTo(0, 62)
    ..cubicTo(2, 74, -12, 82, -28, 76);
  // a heavier ink edge down one side, Kalighat style
  canvas
    ..save()
    ..translate(1.6, 1.6);
  for (final p in [left, right, drop]) {
    canvas.drawPath(p, shade);
  }
  canvas.restore();
  for (final p in [left, right, drop]) {
    canvas.drawPath(p, line);
  }
  final tip = Paint()..color = AdColors.ink;
  canvas
    ..drawCircle(const Offset(-57, -17), 7, tip)
    ..drawCircle(const Offset(58, -17), 7, tip)
    ..drawCircle(const Offset(-59, -19), 2, Paint()..color = AdColors.white.withValues(alpha: .6))
    ..drawCircle(const Offset(56, -19), 2, Paint()..color = AdColors.white.withValues(alpha: .6));
  // the chest piece
  canvas
    ..drawCircle(const Offset(-33, 78), 12, Paint()..color = AdColors.ink)
    ..drawCircle(const Offset(-33, 78), 9, Paint()..color = piece)
    ..drawCircle(const Offset(-36, 75), 2.6, Paint()..color = AdColors.white.withValues(alpha: .8));
}

/// A drawn mark for each kind of partner: a stethoscope, a capsule, a flask, a hospital.
class KindMark extends StatelessWidget {
  const KindMark({super.key, required this.kind, this.size = 40, this.color});
  final ProKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _KindPainter(kind, color ?? kind.accent)),
  );
}

class _KindPainter extends CustomPainter {
  _KindPainter(this.kind, this.color);
  final ProKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    final fill = Paint()..color = color;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = AdColors.ink;
    final glint = Paint()..color = AdColors.white.withValues(alpha: .7);
    void shape(Path p) {
      canvas.drawPath(p.shift(const Offset(1.4, 1.4)), Paint()..color = AdColors.ink.withValues(alpha: .35));
      canvas
        ..drawPath(p, fill)
        ..drawPath(p, ink);
    }

    switch (kind) {
      case ProKind.doctor:
        final tube = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = color;
        final p = Path()
          ..moveTo(10, 5)
          ..cubicTo(6, 18, 10, 25, 20, 26)
          ..cubicTo(30, 25, 34, 18, 30, 5)
          ..moveTo(20, 26)
          ..cubicTo(20, 33, 26, 36, 31, 32);
        canvas
          ..drawPath(p.shift(const Offset(1.2, 1.2)), tube..color = AdColors.ink.withValues(alpha: .35))
          ..drawPath(p, tube..color = color);
        final ear = Paint()..color = AdColors.ink;
        canvas
          ..drawCircle(const Offset(10, 5), 2.8, ear)
          ..drawCircle(const Offset(30, 5), 2.8, ear)
          ..drawCircle(const Offset(32, 30), 5.6, ear)
          ..drawCircle(const Offset(32, 30), 3.6, fill)
          ..drawCircle(const Offset(31, 29), 1.2, glint);
      case ProKind.pharmacy:
        canvas
          ..save()
          ..translate(20, 20)
          ..rotate(-math.pi / 4)
          ..translate(-20, -20);
        final body = RRect.fromRectAndRadius(const Rect.fromLTWH(6, 13, 28, 14), const Radius.circular(7));
        shape(Path()..addRRect(body));
        canvas
          ..drawRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTWH(6, 13, 14, 14),
              topLeft: const Radius.circular(7),
              bottomLeft: const Radius.circular(7),
            ),
            Paint()..color = AdColors.white,
          )
          ..drawRRect(body, ink)
          ..drawLine(const Offset(20, 13), const Offset(20, 27), ink)
          ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 16, 6, 2.4), const Radius.circular(2)), glint)
          ..restore();
      case ProKind.lab:
        final flask = Path()
          ..moveTo(15, 5)
          ..lineTo(25, 5)
          ..moveTo(17, 5)
          ..lineTo(17, 15)
          ..lineTo(7, 31)
          ..quadraticBezierTo(5, 35, 10, 35)
          ..lineTo(30, 35)
          ..quadraticBezierTo(35, 35, 33, 31)
          ..lineTo(23, 15)
          ..lineTo(23, 5);
        final liquid = Path()
          ..moveTo(11.3, 24)
          ..quadraticBezierTo(20, 21, 28.7, 24)
          ..lineTo(33, 31)
          ..quadraticBezierTo(35, 35, 30, 35)
          ..lineTo(10, 35)
          ..quadraticBezierTo(5, 35, 7, 31)
          ..close();
        canvas
          ..drawPath(liquid.shift(const Offset(1.4, 1.4)), Paint()..color = AdColors.ink.withValues(alpha: .35))
          ..drawPath(liquid, fill)
          ..drawPath(flask, ink)
          ..drawCircle(const Offset(17, 29), 1.8, glint)
          ..drawCircle(const Offset(23, 27), 1.2, glint);
      case ProKind.hospital:
        final house = Path()
          ..moveTo(6, 35)
          ..lineTo(6, 15)
          ..lineTo(20, 6)
          ..lineTo(34, 15)
          ..lineTo(34, 35)
          ..close();
        shape(house);
        final cross = Paint()..color = AdColors.white;
        canvas
          ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(17.5, 13, 5, 14), const Radius.circular(1)), cross)
          ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(13, 17.5, 14, 5), const Radius.circular(1)), cross)
          ..drawLine(const Offset(3, 35), const Offset(37, 35), ink);
    }
  }

  @override
  bool shouldRepaint(_KindPainter old) => old.kind != kind || old.color != color;
}

/// A drawn mark for each document: a certificate with its ribbon, an ID card, a face.
class DocMark extends StatelessWidget {
  const DocMark({super.key, required this.doc, this.size = 32, this.color = AdColors.ink, this.fill});
  final ProDoc doc;
  final double size;
  final Color color;
  final Color? fill;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _DocPainter(doc, color, fill)),
  );
}

class _DocPainter extends CustomPainter {
  _DocPainter(this.doc, this.color, this.fill);
  final ProDoc doc;
  final Color color;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;
    final solid = Paint()..color = color;
    final back = fill;
    switch (doc) {
      case ProDoc.certificate:
        final paper = RRect.fromRectAndRadius(const Rect.fromLTWH(5, 4, 22, 20), const Radius.circular(2.5));
        if (back != null) canvas.drawRRect(paper, Paint()..color = back);
        canvas
          ..drawRRect(paper, line)
          ..drawLine(const Offset(10, 10), const Offset(22, 10), line)
          ..drawLine(const Offset(10, 15), const Offset(18, 15), line)
          ..drawCircle(const Offset(21, 23), 4.5, solid)
          ..drawPath(
            Path()
              ..moveTo(18.5, 26)
              ..lineTo(17.5, 30)
              ..lineTo(20, 28.6)
              ..moveTo(23.5, 26)
              ..lineTo(24.5, 30)
              ..lineTo(22, 28.6),
            line,
          );
      case ProDoc.governmentId:
        final card = RRect.fromRectAndRadius(const Rect.fromLTWH(3, 7, 26, 18), const Radius.circular(3));
        if (back != null) canvas.drawRRect(card, Paint()..color = back);
        canvas
          ..drawRRect(card, line)
          ..drawCircle(const Offset(10.5, 14), 3, solid)
          ..drawPath(
            Path()
              ..moveTo(6, 22)
              ..quadraticBezierTo(10.5, 16.5, 15, 22),
            line,
          )
          ..drawLine(const Offset(18, 13), const Offset(25, 13), line)
          ..drawLine(const Offset(18, 18), const Offset(23, 18), line);
      case ProDoc.selfie:
        final frame = Path()
          ..moveTo(4, 10)
          ..lineTo(4, 4)
          ..lineTo(10, 4)
          ..moveTo(22, 4)
          ..lineTo(28, 4)
          ..lineTo(28, 10)
          ..moveTo(28, 22)
          ..lineTo(28, 28)
          ..lineTo(22, 28)
          ..moveTo(10, 28)
          ..lineTo(4, 28)
          ..lineTo(4, 22);
        if (back != null) canvas.drawCircle(const Offset(16, 15), 7, Paint()..color = back);
        canvas
          ..drawPath(frame, line)
          ..drawCircle(const Offset(16, 13), 5, line)
          ..drawPath(
            Path()
              ..moveTo(9, 25)
              ..quadraticBezierTo(16, 17.5, 23, 25),
            line,
          );
    }
  }

  @override
  bool shouldRepaint(_DocPainter old) => old.doc != doc || old.color != color || old.fill != fill;
}

/// What lands on the practice card: its kind's title field and the lines under it, each joined with " · ".
abstract final class CardLayout {
  static String titleKey(ProKind k) => switch (k) {
    ProKind.doctor => 'full_name',
    ProKind.pharmacy => 'store_name',
    ProKind.lab => 'lab_name',
    ProKind.hospital => 'name',
  };

  /// The card's lines, from what's been typed so far (three at most); empty lines are left out.
  static List<String> lines(ProKind k, Map<String, String> d) {
    String v(String key) => (d[key] ?? '').trim();
    String pre(String p, String key) => v(key).isEmpty ? '' : '$p${v(key)}';
    String join(List<String> parts) => parts.where((p) => p.isNotEmpty).join(' · ');
    final all = switch (k) {
      ProKind.doctor => [
        v('speciality'),
        join([v('council'), pre('Reg. ', 'registration_number')]),
        join([pre('Since ', 'registration_year'), pre('HPR ', 'hpr_id')]),
      ],
      ProKind.pharmacy => [
        join([pre('Form 20: ', 'drug_licence_20'), pre('Form 21: ', 'drug_licence_21')]),
        pre('GSTIN ', 'gstin'),
        pre('Pharmacist ', 'pharmacist_registration'),
      ],
      ProKind.lab => [pre('Licence ', 'licence'), pre('NABL ', 'nabl_number')],
      ProKind.hospital => [
        pre('Reg. ', 'registration_number'),
        pre('HFR ', 'hfr_id'),
        pre('Ask for ', 'contact_person'),
      ],
    };
    return [
      for (final l in all)
        if (l.isNotEmpty) l,
    ];
  }

  /// The card in words, for screen readers (PR-21).
  static String spoken(ProKind k, Map<String, String> d, Set<ProDoc> docs, ProStatus? status) {
    final title = (d[titleKey(k)] ?? '').trim();
    final parts = <String>[
      'Your practice card, ${k.label}',
      if (title.isNotEmpty) title,
      ...lines(k, d),
      for (final doc in ProDoc.values) '${doc.label}: ${docs.contains(doc) ? 'attached' : 'not yet'}',
      if (status == ProStatus.submitted || status == ProStatus.checking) 'Being checked',
      if (status == ProStatus.approved) 'Verified',
    ];
    return '${parts.join('. ')}.';
  }
}

/// The practice card (PR3–PR5): ink paper with a fine grain and a white dot border, the kind's accent, a foil that
/// follows your finger and drifts on its own; what you type lands on it, each document lands as a stamp, sending it
/// stamps a "being checked" seal and approval sets a foil rosette. Drag to tilt.
class PracticeCard extends StatefulWidget {
  const PracticeCard({
    super.key,
    required this.kind,
    required this.details,
    required this.documents,
    required this.time,
    required this.width,
    this.status,
    this.reduced = false,
  });

  final ProKind kind;
  final Map<String, String> details;
  final Set<ProDoc> documents;

  /// Null while it's being built.
  final ProStatus? status;
  final ValueListenable<double> time;
  final double width;
  final bool reduced;

  static const design = Size(342, 244);
  static double heightFor(double width) => width * design.height / design.width;

  @override
  State<PracticeCard> createState() => _PracticeCardState();
}

class _PracticeCardState extends State<PracticeCard> with SingleTickerProviderStateMixin {
  late final _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Offset _tilt = Offset.zero;
  Offset _from = Offset.zero;

  @override
  void initState() {
    super.initState();
    _settle.addListener(
      () => setState(() => _tilt = Offset.lerp(_from, Offset.zero, Curves.elasticOut.transform(_settle.value))!),
    );
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (widget.reduced) return;
    _settle.stop();
    setState(() {
      _tilt = Offset(
        (_tilt.dx + d.delta.dx / widget.width * 2.2).clamp(-1.0, 1.0),
        (_tilt.dy + d.delta.dy / widget.width * 2.2).clamp(-1.0, 1.0),
      );
    });
  }

  void _release([Object? _]) {
    if (widget.reduced) return;
    _from = _tilt;
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    return Semantics(
      label: CardLayout.spoken(widget.kind, widget.details, widget.documents, widget.status),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: _drag,
        onPanEnd: _release,
        onPanCancel: _release,
        child: SizedBox(
          width: w,
          height: PracticeCard.heightFor(w),
          child: AnimatedBuilder(
            animation: widget.time,
            builder: (context, child) {
              final t = widget.reduced ? 0.0 : widget.time.value;
              final idle = widget.reduced ? Offset.zero : Offset(math.sin(t * .6) * .05, math.cos(t * .5) * .04);
              final tilt = _tilt + idle;
              final m = Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..rotateX(-tilt.dy * .2)
                ..rotateY(tilt.dx * .26);
              return Transform(
                alignment: Alignment.center,
                transform: m,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24 * w / PracticeCard.design.width),
                    boxShadow: [
                      BoxShadow(
                        color: AdColors.black40,
                        blurRadius: 30,
                        spreadRadius: -10,
                        offset: Offset(tilt.dx * -10, 20 + tilt.dy * 6),
                      ),
                    ],
                  ),
                  child: MediaQuery.withNoTextScaling(
                    child: FittedBox(
                      child: SizedBox.fromSize(
                        size: PracticeCard.design,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(Radius.circular(24)),
                          child: CustomPaint(
                            painter: _InkPaper(widget.kind.accent),
                            foregroundPainter: _Foil(widget.kind.accent, t, tilt, widget.reduced),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: _Face(
              kind: widget.kind,
              details: widget.details,
              documents: widget.documents,
              status: widget.status,
              reduced: widget.reduced,
            ),
          ),
        ),
      ),
    );
  }
}

class _InkPaper extends CustomPainter {
  _InkPaper(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AdColors.proInkLift, AdColors.proInk],
        ).createShader(rect),
    );
    // a soft glow of the kind's colour in one corner
    canvas.drawCircle(
      Offset(size.width * .95, size.height * .05),
      size.width * .5,
      Paint()
        ..shader = RadialGradient(
          colors: [accent.withValues(alpha: .2), accent.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset(size.width * .95, size.height * .05), radius: size.width * .5)),
    );
    final r = math.Random(11);
    for (var i = 0; i < 240; i++) {
      canvas.drawCircle(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        .5 + r.nextDouble() * .6,
        Paint()..color = AdColors.white.withValues(alpha: i.isEven ? .06 : .03),
      );
    }
    final border = RRect.fromRectAndRadius(rect.deflate(10), const Radius.circular(16));
    final dot = Paint()..color = AdColors.white.withValues(alpha: .7);
    for (final m in (Path()..addRRect(border)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        final p = m.getTangentForOffset(d);
        if (p != null) canvas.drawCircle(p.position, 1.1, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_InkPaper old) => old.accent != accent;
}

class _Foil extends CustomPainter {
  _Foil(this.accent, this.t, this.tilt, this.reduced);
  final Color accent;
  final double t;
  final Offset tilt;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final at = (reduced ? .7 : ((t / 10) % 1) * 1.6 - .3) + tilt.dx * .45;
    final cx = at * size.width;
    final band = Rect.fromLTWH(cx - size.width * .16, -size.height, size.width * .32, size.height * 3);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.42)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [
              AdColors.white.withValues(alpha: 0),
              AdColors.white.withValues(alpha: .1),
              accent.withValues(alpha: .14),
              AdColors.white.withValues(alpha: 0),
            ],
            stops: const [0, .4, .6, 1],
          ).createShader(band),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Foil old) => true;
}

class _Face extends StatelessWidget {
  const _Face({
    required this.kind,
    required this.details,
    required this.documents,
    required this.status,
    required this.reduced,
  });
  final ProKind kind;
  final Map<String, String> details;
  final Set<ProDoc> documents;
  final ProStatus? status;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final title = (details[CardLayout.titleKey(kind)] ?? '').trim();
    final lines = CardLayout.lines(kind, details);
    final checking = status == ProStatus.submitted || status == ProStatus.checking;
    final verified = status == ProStatus.approved;
    return Stack(
      children: [
        Positioned(
          left: 26,
          top: 24,
          right: 26,
          child: Row(
            children: [
              KindMark(kind: kind, size: 22),
              const SizedBox(width: 8),
              Text(kind.label.toUpperCase(), style: ProType.cardKind.copyWith(color: kind.accent)),
              const Spacer(),
              Text(verified ? 'VERIFIED PARTNER' : 'APNEDOCTORS PARTNER', style: ProType.cardSmall),
            ],
          ),
        ),
        Positioned(
          left: 26,
          right: 26,
          top: 58,
          child: AnimatedSwitcher(
            duration: Duration(milliseconds: reduced ? 0 : 220),
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
            child: Text(
              title.isEmpty ? _placeholder(kind) : title,
              key: ValueKey(title.isEmpty),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: title.isEmpty ? ProType.cardTitleEmpty : ProType.cardTitle,
            ),
          ),
        ),
        Positioned(
          left: 26,
          right: 26,
          top: 90,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: ProType.cardLine),
                ),
            ],
          ),
        ),
        Positioned(
          left: 22,
          bottom: 18,
          child: Row(
            children: [
              for (final d in ProDoc.values) ...[
                _Stamp(doc: d, on: documents.contains(d), accent: kind.accent, reduced: reduced),
                const SizedBox(width: 10),
              ],
            ],
          ),
        ),
        Positioned(
          right: 18,
          bottom: 14,
          child: _Seal(checking: checking, verified: verified, accent: kind.accent, reduced: reduced),
        ),
      ],
    );
  }

  static String _placeholder(ProKind k) => switch (k) {
    ProKind.doctor => 'Your name',
    ProKind.pharmacy => 'Your pharmacy',
    ProKind.lab => 'Your lab',
    ProKind.hospital => 'Your hospital',
  };
}

/// A document's place on the card: a dashed ring, until it's attached; then it lands as a stamp, with a thump.
class _Stamp extends StatefulWidget {
  const _Stamp({required this.doc, required this.on, required this.accent, required this.reduced});
  final ProDoc doc;
  final bool on;
  final Color accent;
  final bool reduced;

  @override
  State<_Stamp> createState() => _StampState();
}

class _StampState extends State<_Stamp> with SingleTickerProviderStateMixin {
  late final _land = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: widget.on ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Stamp old) {
    super.didUpdateWidget(old);
    if (widget.on == old.on) return;
    if (widget.reduced || !widget.on) {
      _land.value = widget.on ? 1 : 0;
    } else {
      _land.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _land.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 46,
    child: Center(
      child: SizedBox.square(
        dimension: 42,
        child: AnimatedBuilder(
          animation: _land,
          builder: (context, _) {
            final v = _land.value;
            final e = Curves.easeOutBack.transform(v);
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(size: const Size.square(42), painter: _DashRing(AdColors.white.withValues(alpha: .4))),
                Opacity(
                  opacity: (1 - v * 2).clamp(0.0, 1.0) * .5,
                  child: DocMark(doc: widget.doc, size: 22, color: AdColors.paper),
                ),
                if (v > 0)
                  Opacity(
                    opacity: v.clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: -.14,
                      child: Transform.scale(
                        scale: 1.5 - .5 * e,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(color: widget.accent, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: DocMark(doc: widget.doc, size: 24),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _DashRing extends CustomPainter {
  _DashRing(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final r = size.width / 2 - 1;
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a, math.pi / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashRing old) => old.color != color;
}

/// Sent: a round "being checked" seal, stamped on. Approved: a foil rosette with a tick.
class _Seal extends StatefulWidget {
  const _Seal({required this.checking, required this.verified, required this.accent, required this.reduced});
  final bool checking;
  final bool verified;
  final Color accent;
  final bool reduced;

  @override
  State<_Seal> createState() => _SealState();
}

class _SealState extends State<_Seal> with SingleTickerProviderStateMixin {
  late final _stamp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: widget.checking || widget.verified ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Seal old) {
    super.didUpdateWidget(old);
    final on = widget.checking || widget.verified;
    final was = old.checking || old.verified;
    if (on == was && widget.verified == old.verified) return;
    if (widget.reduced || !on) {
      _stamp.value = on ? 1 : 0;
    } else {
      HapticFeedback.mediumImpact();
      _stamp.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _stamp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 74,
    child: AnimatedBuilder(
      animation: _stamp,
      builder: (context, _) {
        final v = _stamp.value;
        if (v == 0) return const SizedBox.shrink();
        final e = Curves.easeOutBack.transform(v);
        return Opacity(
          opacity: (v * 2).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: -.22,
            child: Transform.scale(
              scale: 1.6 - .6 * e,
              child: widget.verified
                  ? CustomPaint(size: const Size.square(74), painter: _Rosette())
                  : CustomPaint(
                      size: const Size.square(74),
                      painter: _CheckingSeal(widget.accent),
                      child: Center(
                        child: Text('being\nchecked', textAlign: TextAlign.center, style: ProType.seal(widget.accent)),
                      ),
                    ),
            ),
          ),
        );
      },
    ),
  );
}

class _CheckingSeal extends CustomPainter {
  _CheckingSeal(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas
      ..drawCircle(
        c,
        34,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = accent,
      )
      ..drawCircle(
        c,
        28,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = accent.withValues(alpha: .7),
      );
    for (var i = 0; i < 24; i++) {
      final a = i * 2 * math.pi / 24;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 31, .9, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(_CheckingSeal old) => old.accent != accent;
}

class _Rosette extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final path = Path();
    const n = 14;
    for (var i = 0; i <= n * 2; i++) {
      final a = i * math.pi / n - math.pi / 2;
      final r = i.isEven ? 35.0 : 30.0;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    final rect = Rect.fromCircle(center: c, radius: 35);
    canvas
      ..drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AdColors.zari, AdColors.white, AdColors.haldi, AdColors.zari],
            stops: [0, .35, .7, 1],
          ).createShader(rect),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = AdColors.ink,
      )
      ..drawPath(
        Path()
          ..moveTo(c.dx - 12, c.dy + 1)
          ..lineTo(c.dx - 3, c.dy + 10)
          ..lineTo(c.dx + 14, c.dy - 9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = AdColors.ink,
      );
  }

  @override
  bool shouldRepaint(_Rosette old) => false;
}

/// Partners' type: the same Anek Latin, set calmer.
abstract final class ProType {
  static final cardKind = anek(size: 13, weight: 800, width: 120, height: 1.1, letterSpacing: 1.6);
  static final cardSmall = anek(
    size: 10.5,
    weight: 700,
    width: 110,
    height: 1.1,
    letterSpacing: 1.2,
    color: AdColors.paperDim,
  );
  static final cardTitle = anek(
    size: 27,
    weight: 800,
    width: 112,
    height: 1.05,
    letterSpacing: -.6,
    color: AdColors.paper,
  );
  static final cardTitleEmpty = cardTitle.copyWith(color: AdColors.white.withValues(alpha: .3));
  static final cardLine = anek(size: 15, weight: 600, height: 1.25, color: AdColors.paperSoft);
  static TextStyle seal(Color c) => anek(size: 11.5, weight: 800, width: 110, height: 1.05, color: c);

  // on the ink page
  static TextStyle h1({bool compact = false}) => KpType.h1(compact: compact).copyWith(color: AdColors.paper);
  static final lede = anek(size: 17, height: 1.45, color: AdColors.paperSoft);
  static final body = anek(size: 16, height: 1.45, color: AdColors.paperSoft);
  static final tileTitle = anek(size: 19, weight: 800, width: 108, height: 1.15, color: AdColors.paper);
  static final tileSub = anek(size: 16, height: 1.35, color: AdColors.paperDim);
  static final quiet = anek(size: 17, weight: 700, height: 1.25, color: AdColors.paper);
  static final label = anek(size: 14, weight: 700, height: 16 / 14, color: AdColors.paperDim);
  static final help = anek(size: 16, height: 1.35, color: AdColors.paperDim);
  static final bad = anek(size: 16, weight: 600, height: 1.35, color: AdColors.proBad);
  static final good = anek(size: 16, weight: 700, height: 1.35, color: AdColors.proGood);
  static final step = anek(
    size: 13,
    weight: 800,
    width: 115,
    height: 1.1,
    letterSpacing: 1.4,
    color: AdColors.paperDim,
  );
}
