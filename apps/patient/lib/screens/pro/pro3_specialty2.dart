// Pro, specialty tools, part 2 (S18 onward; S4–S17 are in pro3_specialty.dart). The same rule as part 1: the tools
// calculate scores and charts from standard formulas and keep records; they don't make clinical judgements. Every number
// names its formula and source; no judgement words beyond a scale's own published band, labelled as the scale's; any
// target or alert line is the doctor's own; anything missing is shown in `warning`, never a verdict colour.
//
// S18, neurosurgery (Dr Aman Gupta, Sterling Hospital): two scans side by side in a dark viewer card, the one dark
// surface in Pro, drawn from the night palette's own tokens; each study named with where and when (S18-01); scrolling
// locked by position in the head, not by slice number, so two studies with different slice counts stay level; unlocked,
// each scrolls on its own (S18-02); one study only: shown alone, the side by side said to need two (S18-03). Images as
// the scanners made them; nothing reads them.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Specialty tools';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proSpecialtyScreens2 = [
  _e('S18', 'Neurosurgery: two scans side by side', (c) => const ProScans()),
  _e('S18-one', 'Neurosurgery: one study so far', (c) => const ProScans(one: true)),
];

// ---------------------------------------------------------------------------------------------------------------- S18

typedef Study = ({String name, String when, int slices});

abstract final class ScanWords {
  static const title = 'Scans side by side';
  static const who = 'Vinod Sharma, 58';
  static const series = 'MRI brain, axial T2';
  static const studies = <Study>[
    (name: 'Before', when: '2 Sept · Sterling imaging', slices: 24),
    (name: 'Now', when: '8 Dec · CIMS imaging', slices: 30),
  ];
  static String slice(int i, int n) => 'Slice ${i + 1} of $n';
  static const lock = 'Scroll them together';
  static const lockLine = 'Locked by position in the head, not by slice number.';
  static const previous = 'Previous slice';
  static const next = 'Next slice';
  static const drag = 'Drag up or down on a scan to move through it.';
  static const oneLine = 'Only one study so far. The side by side opens when there are two.';
  static const fullTitle = 'The full viewer switches on soon';
  static const fullLine = 'OHIF opens every series from the hospital’s PACS once ApneOS connects it.';
  static const rule = 'Images as the scanners made them. Nothing here reads them; the reports are the radiologists’.';

  /// Where slice [i] of [n] sits in the head, 0 (top) to 1 (base).
  static double at(int i, int n) => n <= 1 ? 0 : i / (n - 1);

  /// The slice of an [n]-slice study at position [f] in the head.
  static int sliceAt(double f, int n) => (f.clamp(0, 1) * (n - 1)).round();
}

/// S18. Two studies side by side in the one dark viewer in Pro, scrolling locked by position.
class ProScans extends StatefulWidget {
  const ProScans({super.key, this.one = false});

  final bool one;

  @override
  State<ProScans> createState() => _ProScansState();
}

class _ProScansState extends State<ProScans> {
  late final _at = [11, 14];
  var _locked = true;
  final _drag = [0.0, 0.0];

  List<Study> get _studies => widget.one ? [ScanWords.studies.last] : ScanWords.studies;

  void _move(int pane, int by) {
    final studies = _studies;
    final n = studies[pane].slices;
    final to = (_at[pane] + by).clamp(0, n - 1);
    if (to == _at[pane]) return;
    setState(() {
      _at[pane] = to;
      if (_locked && studies.length == 2) {
        final other = 1 - pane;
        _at[other] = ScanWords.sliceAt(ScanWords.at(to, n), studies[other].slices);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const night = PorcelainColors.night;
    final studies = _studies;
    return DetailScaffold(
      title: ScanWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(ScanWords.who, bold: true), Txt.label(ScanWords.series, muted: true)],
      ),
      sections: [
        Container(
          padding: const EdgeInsets.all(PorcelainSpace.s4),
          decoration: BoxDecoration(
            color: night.surface,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
            border: Border.all(color: night.hairlineStrong),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, st) in studies.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: _pane(i, st)),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(ScanWords.drag, style: PorcelainText.caption.copyWith(color: night.muted)),
            ],
          ),
        ),
        if (studies.length == 2)
          PorcelainCard(
            child: ToggleRow(
              ScanWords.lock,
              subtitle: ScanWords.lockLine,
              on: _locked,
              onChanged: (v) => setState(() {
                _locked = v;
                if (v) _at[1] = ScanWords.sliceAt(ScanWords.at(_at[0], studies[0].slices), studies[1].slices);
              }),
            ),
          )
        else
          PorcelainCard(child: Txt.sub(ScanWords.oneLine, bold: true)),
        const SoonCard(title: ScanWords.fullTitle, line: ScanWords.fullLine),
        Txt.label(ScanWords.rule, muted: true),
      ],
    );
  }

  Widget _pane(int i, Study st) {
    const night = PorcelainColors.night;
    Widget step(RisoGlyph glyph, String label, int by) => Pressable(
      onTap: () => _move(i, by),
      semanticLabel: '$label, ${st.name}',
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: night.hairlineStrong),
        ),
        child: RisoIcon(glyph, size: 18, color: night.ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(st.name, style: PorcelainText.row.copyWith(color: night.ink)),
        Text(st.when, style: PorcelainText.caption.copyWith(color: night.muted)),
        const SizedBox(height: 8),
        Semantics(
          label: '${st.name}, ${ScanWords.series}, ${ScanWords.slice(_at[i], st.slices)}',
          child: ExcludeSemantics(
            child: GestureDetector(
              onVerticalDragUpdate: (d) {
                _drag[i] += d.delta.dy;
                while (_drag[i].abs() >= 14) {
                  _move(i, _drag[i] > 0 ? 1 : -1);
                  _drag[i] -= 14 * _drag[i].sign;
                }
              },
              onVerticalDragEnd: (_) => _drag[i] = 0,
              child: AspectRatio(
                aspectRatio: .86,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _SlicePainter(
                        at: ScanWords.at(_at[i], st.slices),
                        bright: night.ink,
                        ground: night.surface,
                        seed: i,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(ScanWords.slice(_at[i], st.slices), style: PorcelainText.label.copyWith(color: night.ink)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [step(RisoGlyph.back, ScanWords.previous, -1), step(RisoGlyph.forward, ScanWords.next, 1)],
        ),
      ],
    );
  }
}

/// An axial slice as a picture: the head's outline, the tissue and the fluid spaces in greys drawn from the night
/// palette's ink, sized by where the slice sits in the head. A stand-in for the scanner's own image.
class _SlicePainter extends CustomPainter {
  _SlicePainter({required this.at, required this.bright, required this.ground, required this.seed});

  /// 0 (top of the head) to 1 (base).
  final double at;
  final Color bright;
  final Color ground;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final c = size.center(Offset.zero);
    final girth = math.sin(math.pi * (.15 + .75 * at)).clamp(.25, 1.0);
    final rx = size.width * .4 * girth;
    final ry = size.height * .44 * (.55 + .45 * girth);
    final head = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(head, Paint()..color = bright.withValues(alpha: .82));
    canvas.drawOval(head.deflate(rx * .09), Paint()..color = ground.withValues(alpha: .9));
    canvas.drawOval(head.deflate(rx * .13), Paint()..color = bright.withValues(alpha: .42));
    // the cortex: a folded ring, its radius rippling round the head
    Path ring(double scale, double ripple, int folds) {
      final path = Path();
      for (var k = 0; k <= 180; k++) {
        final a = 2 * math.pi * k / 180;
        final r = scale * (1 + ripple * math.sin(folds * a + seed * .6));
        final pt = c + Offset(math.cos(a) * rx * r, math.sin(a) * ry * r);
        k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      return path..close();
    }

    canvas.drawPath(
      ring(.74, .045, 19),
      Paint()
        ..color = ground.withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawPath(ring(.56, .03, 13), Paint()..color = bright.withValues(alpha: .55));
    // the fluid spaces: two thin crescents curving outward, only through the middle of the head
    if (at > .3 && at < .75) {
      final v = (1 - (at - .52).abs() * 4).clamp(.25, 1.0);
      final fluid = Paint()
        ..color = ground.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = rx * .06;
      for (final side in [-1.0, 1.0]) {
        final box = Rect.fromCenter(
          center: c + Offset(side * rx * .02, -ry * .04),
          width: rx * .5 * v,
          height: ry * .62 * v,
        );
        canvas.drawArc(box, side < 0 ? math.pi * .62 : -math.pi * .38, math.pi * .76, false, fluid);
      }
    }
    canvas.drawLine(
      Offset(c.dx, head.top + ry * .14),
      Offset(c.dx, head.bottom - ry * .14),
      Paint()
        ..color = ground.withValues(alpha: .45)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_SlicePainter old) => old.at != at || old.bright != bright || old.ground != ground;
}
