// Camera permission (CP; plan/deep/01-getting-in.md CP, Porcelain 6a). A short sheet before the system's ask, the
// first time you scan. The idea is the picture: a viewfinder card reads, in turn, the three things you'll show it (your
// medicine strip, your doctor's paper, the desk's code): each slides in, a band of light reads it, the corners lock
// mint and it says what it got. "Photos stay private": only you see them, and nothing is saved until you say so.
// Refused: never asked again on our own; pick a photo you already took (the phone's photo picker needs no camera), type
// it in, or Settings. Typed: the strip is drawn and its name prints on the foil as you type, as printed, never a dose.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../kit.dart';
import 'p1_your_medicines.dart' show StripArt, StripMed, sampleStrips;

/// Which moment the atlas opens on.
enum CpAt { ask, refused, type }

abstract final class CpWords {
  static const askTitle = 'Let the camera read it';
  static const askLine = 'Your medicine strips, your doctor’s papers and the desk’s code.';
  static const private = 'Photos stay private. Only you see them, and nothing is saved until you say so.';
  static const allow = 'Allow';
  static const typeInstead = 'Type it in instead';

  static const strip = 'A medicine strip';
  static const paper = 'Your doctor’s paper';
  static const desk = 'The desk’s code';
  static const gotStrip = 'Got it: Amoxicillin 500 mg';
  static const gotPaper = 'Got it: Dr Anjali Mehta';
  static const gotDesk = 'Got it: Shalby Hospital';

  static const offTitle = 'The camera is off for ApneDoctors';
  static const offLine = 'That’s okay. Pick a photo you already took, or type it in.';
  static const offHow = 'To turn it on: Settings, Apps, ApneDoctors, Camera.';
  static const pickPhoto = 'Pick a photo instead';
  static const typeIt = 'Type it in';
  static const openSettings = 'Open Settings';

  static const typeTitle = 'Type it as printed on the strip';
  static const typeHint = 'Name and strength';
  static const nameHere = 'Name on the strip';
  static const typeLine = 'Exactly as the strip says. We never fill in a dose.';
  static const add = 'Add it to my medicines';
}

/// A strip's name and strength as typed (CP-03): the strength is split off only when it carries a unit (500 mg,
/// 60000 IU), so a name with a number in it stays whole (Dolo 650). All lowercase is given capitals; anything typed
/// with capitals is kept exactly.
({String name, String strength}) cpReadStrip(String typed) {
  final t = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  final m = RegExp(r'^(.*?)\s*(\d+(?:\.\d+)?)\s*(mg|mcg|g|ml|iu|%)$', caseSensitive: false).firstMatch(t);
  var name = m == null ? t : m.group(1)!.trim();
  final strength = m == null || name.isEmpty
      ? ''
      : '${m.group(2)} ${switch (m.group(3)!.toLowerCase()) {
          'iu' => 'IU',
          '%' => '%',
          final u => u,
        }}';
  if (m != null && name.isEmpty) return (name: t, strength: '');
  if (strength.isEmpty) name = t;
  if (name == name.toLowerCase()) {
    name = name.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }
  return (name: name, strength: strength);
}

/// The sheet, before the system's ask.
class CameraAsk extends StatefulWidget {
  const CameraAsk({super.key, this.at = CpAt.ask});

  final CpAt at;

  @override
  State<CameraAsk> createState() => _CameraAskState();
}

class _CameraAskState extends State<CameraAsk> with TickerProviderStateMixin {
  late var _at = widget.at;
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// The three things, read one after another (2.8 s each).
  late final _cycle = AnimationController(vsync: this, duration: const Duration(milliseconds: 8400));
  var _motion = true;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    if (_motion) {
      _cycle.repeat();
    } else {
      _cycle
        ..stop()
        ..value = .8 / 3;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _cycle.dispose();
    super.dispose();
  }

  void _go(CpAt at) {
    setState(() => _at = at);
    at == CpAt.type ? _focus.requestFocus() : _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final short = mq.size.height < 700;
    final keyboard = mq.viewInsets.bottom > 0;
    final read = cpReadStrip(_text.text);

    final (title, line, more) = switch (_at) {
      CpAt.ask => (CpWords.askTitle, CpWords.askLine, null),
      CpAt.refused => (CpWords.offTitle, CpWords.offLine, CpWords.offHow),
      CpAt.type => (CpWords.typeTitle, CpWords.typeLine, null),
    };

    final actions = switch (_at) {
      CpAt.ask => dock2(CpWords.allow, () => to(context, 'T14'), CpWords.typeInstead, () => _go(CpAt.type)),
      CpAt.refused => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          dock2(CpWords.pickPhoto, () => to(context, 'T15'), CpWords.typeIt, () => _go(CpAt.type)),
          const SizedBox(height: 4),
          Center(
            child: TextLink(label: CpWords.openSettings, onPressed: () {}),
          ),
        ],
      ),
      CpAt.type => dock(CpWords.add, read.name.length < 2 ? null : () => to(context, 'G9-read')),
    };

    final picture = switch (_at) {
      CpAt.ask => _Viewfinder(cycle: _cycle, height: short ? 168 : 200),
      CpAt.refused => _Off(height: short ? 168 : 200),
      CpAt.type => _TypedStrip(name: read.name, strength: read.strength, compact: short || keyboard),
    };

    return SheetScreen(
      behind: const _Behind(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(duration: _motion ? PorcelainTimes.quick : Duration.zero, child: picture),
          SizedBox(height: short ? 16 : 20),
          AnimatedSwitcher(
            duration: _motion ? PorcelainTimes.quick : Duration.zero,
            child: Column(
              key: ValueKey(title),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: PorcelainText.title.copyWith(color: c.ink)),
                ),
                const SizedBox(height: 8),
                Text(line, style: PorcelainText.body.copyWith(color: c.ink)),
                if (more != null) ...[
                  const SizedBox(height: 6),
                  Text(more, style: PorcelainText.body.copyWith(color: c.muted)),
                ],
              ],
            ),
          ),
          if (_at == CpAt.ask) ...[const SizedBox(height: 14), const _Private()],
          if (_at == CpAt.type) ...[const SizedBox(height: 16), _StripField(controller: _text, focus: _focus)],
          SizedBox(height: short ? 16 : 22),
          actions,
        ],
      ),
    );
  }
}

/// What the sheet is over: your medicines, about to be snapped.
class _Behind extends StatelessWidget {
  const _Behind();

  @override
  Widget build(BuildContext context) => const PlainPage(
    title: 'Your medicines',
    children: [Txt.sub('Snap each strip and we’ll read it, or add one by hand.', muted: true)],
  );
}

/// "Photos stay private", with its lock in mint.
class _Private extends StatelessWidget {
  const _Private();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
          child: RisoIcon(RisoGlyph.lock, size: 17, color: c.mintDeep),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(CpWords.private, style: PorcelainText.body.copyWith(color: c.muted)),
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------- the viewfinder

double _ease(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

/// The viewfinder: the three things slide in one after another, a band of light reads each, the corners lock mint and
/// it says what it got.
class _Viewfinder extends StatelessWidget {
  const _Viewfinder({required this.cycle, required this.height});

  final Animation<double> cycle;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      image: true,
      label: 'The camera reads a medicine strip, your doctor’s paper and the desk’s code, one after another.',
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Container(
            height: height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.stack1,
              borderRadius: BorderRadius.circular(PorcelainRadius.card),
              border: Border.all(color: c.hairline),
              boxShadow: p.shadows.floatCard,
            ),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: cycle,
                builder: (context, _) {
                  final phase = cycle.value * 3;
                  final i = phase.floor().clamp(0, 2);
                  final t = phase - i;
                  final enter = Curves.easeOutCubic.transform(_ease(t, 0, .16));
                  final leave = Curves.easeInCubic.transform(_ease(t, .9, 1));
                  final sweep = t < .16 || t > .62 ? null : _ease(t, .18, .6);
                  final locked = t >= .62;
                  final got = Curves.easeOutBack.transform(_ease(t, .64, .78));
                  final (what, gotText) = switch (i) {
                    0 => (CpWords.strip, CpWords.gotStrip),
                    1 => (CpWords.paper, CpWords.gotPaper),
                    _ => (CpWords.desk, CpWords.gotDesk),
                  };
                  final subject = switch (i) {
                    0 => StripArt(
                      sampleStrips.first,
                      sweep: sweep,
                      boxed: t < .42 ? 0 : (t < .54 ? 1 : 2),
                      locked: locked,
                    ),
                    1 => _PaperArt(sweep: sweep, read: t >= .48, locked: locked),
                    _ => _DeskArt(sweep: sweep, locked: locked),
                  };
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(34, 42, 34, 44),
                          child: Opacity(
                            opacity: enter * (1 - leave),
                            child: Transform.translate(
                              offset: Offset(40 * (1 - enter) - 40 * leave, 0),
                              child: FittedBox(child: subject),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(painter: _Corners(locked ? c.mintDeep : c.ink, locked ? 1 : 0)),
                      ),
                      Positioned(left: 12, top: 10, child: _Tag(what)),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 10,
                        child: Center(
                          child: Opacity(
                            opacity: got.clamp(0.0, 1.0) * (1 - leave),
                            child: Transform.scale(scale: .8 + .2 * got, child: _Got(gotText)),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The viewfinder's four corners; they close in a little when it locks.
class _Corners extends CustomPainter {
  _Corners(this.color, this.lock);
  final Color color;
  final double lock;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 16.0 + 4 * lock;
    const arm = 22.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final r = Rect.fromLTRB(inset, inset + 26, size.width - inset, size.height - inset - 8);
    for (final (o, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy + arm * dy)
          ..lineTo(o.dx, o.dy + 6 * dy)
          ..quadraticBezierTo(o.dx, o.dy, o.dx + 6 * dx, o.dy)
          ..lineTo(o.dx + arm * dx, o.dy),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color || old.lock != lock;
}

/// A prescription as a small paper: the letterhead, the lines, a signature.
class _PaperArt extends StatelessWidget {
  const _PaperArt({required this.sweep, required this.read, required this.locked});

  final double? sweep;
  final bool read;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final ring = locked ? c.mintDeep : c.skyDeep;
    Widget bar(double w) => Container(
      width: w,
      height: 7,
      margin: const EdgeInsets.only(top: 9),
      decoration: BoxDecoration(color: c.stack2, borderRadius: BorderRadius.circular(4)),
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 240,
        height: 150,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.hairlineStrong),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: PorcelainTimes.quick,
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: read ? ring : const Color(0x00000000), width: 2),
                      color: read ? (locked ? c.mint : c.sky).withValues(alpha: .55) : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dr Anjali Mehta',
                          style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        Text(
                          'General medicine · Reg. G-24518',
                          style: PorcelainText.caption.copyWith(color: c.muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  bar(180),
                  bar(150),
                  bar(120),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 14,
              child: CustomPaint(size: const Size(52, 18), painter: _Signature(c.muted)),
            ),
            if (sweep case final s?) _Band(at: s, width: 240, color: c.sky),
          ],
        ),
      ),
    );
  }
}

class _Signature extends CustomPainter {
  _Signature(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .7)
        ..cubicTo(w * .15, 0, w * .25, h, w * .4, h * .4)
        ..cubicTo(w * .5, 0, w * .6, h, w * .75, h * .3)
        ..quadraticBezierTo(w * .85, 0, w, h * .5),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Signature old) => old.color != color;
}

/// The desk's code: its QR and the six characters under it.
class _DeskArt extends StatelessWidget {
  const _DeskArt({required this.sweep, required this.locked});

  final double? sweep;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 160,
        height: 170,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: locked ? c.mintDeep : c.hairlineStrong, width: locked ? 2 : 1),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                const QrArt(size: 112, seed: 11),
                const SizedBox(height: 8),
                Text(
                  'SHAL · 7K',
                  style: PorcelainText.row.copyWith(
                    color: c.ink,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (sweep case final s?) _Band(at: s, width: 136, color: c.sky),
          ],
        ),
      ),
    );
  }
}

/// The band of light that reads.
class _Band extends StatelessWidget {
  const _Band({required this.at, required this.width, required this.color});

  final double at;
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => Positioned(
    left: -50 + (width + 50) * at,
    top: 0,
    bottom: 0,
    width: 50,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0), color.withValues(alpha: .7), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
      child: Text(
        label,
        style: PorcelainText.caption.copyWith(color: c.ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _Got extends StatelessWidget {
  const _Got(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.mint),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.mintDeep, shape: BoxShape.circle),
            child: RisoIcon(RisoGlyph.check, size: 12, color: c.mint),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: PorcelainText.caption.copyWith(color: c.mintDeep, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------- refused

/// The viewfinder with the camera off: the strip faint behind a lock.
class _Off extends StatelessWidget {
  const _Off({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      image: true,
      label: 'The camera is off.',
      child: ExcludeSemantics(
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.stack1,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatCard,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(34, 42, 34, 44),
                child: Opacity(opacity: .22, child: FittedBox(child: StripArt(sampleStrips.first))),
              ),
              Positioned.fill(child: CustomPaint(painter: _Corners(c.hairlineStrong, 0))),
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatChrome),
                child: RisoIcon(RisoGlyph.lock, size: 26, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- typed

/// The strip drawn, its name printing on the foil as it's typed.
class _TypedStrip extends StatelessWidget {
  const _TypedStrip({required this.name, required this.strength, required this.compact});

  final String name;
  final String strength;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      image: true,
      label: name.isEmpty ? 'A strip, its name still to type.' : 'A strip printed $name $strength.',
      child: ExcludeSemantics(
        child: Container(
          height: compact ? 120 : 168,
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 12 : 20),
          decoration: BoxDecoration(
            color: c.stack1,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatCard,
          ),
          child: Transform.rotate(
            angle: -.03,
            child: FittedBox(
              child: Stack(
                children: [
                  StripArt(StripMed(name, strength, kind: PorcelainKind.later, batch: '·····', exp: '··/····')),
                  if (name.isEmpty)
                    Positioned(
                      left: 10,
                      top: 8,
                      child: MediaQuery.withNoTextScaling(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: c.hairlineStrong, width: 1.5),
                          ),
                          child: Text(
                            CpWords.nameHere,
                            style: PorcelainText.row.copyWith(
                              color: c.faint,
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StripField extends StatelessWidget {
  const _StripField({required this.controller, required this.focus});

  final TextEditingController controller;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = PorcelainText.row.copyWith(color: c.ink);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: focus.hasFocus ? c.ink : c.hairline)),
        color: c.card,
        shadows: p.shadows.floatChrome,
      ),
      child: Row(
        children: [
          RisoIcon(RisoGlyph.capsule, size: 20, color: c.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                key: const ValueKey('cp-strip'),
                controller: controller,
                focusNode: focus,
                style: style,
                cursorColor: c.ink,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: CpWords.typeHint,
                  hintStyle: style.copyWith(color: c.faint, fontWeight: FontWeight.w500),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
