// TI. Talk instead (plan/deep/01-getting-in.md, TI; look 6a). Like sending a voice note to a friend: the a listens in
// its white disc while a voice ring moves round it, a timer counts like a voice note, your words appear as you say them,
// and every bit that gets picked up is marked in your own words and lands below as a sticker. Nothing is saved until
// each one is checked on its own screen. A medicine is written as said; a dose is never filled in.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../shared/widgets/living_a.dart';
import '../kit.dart';

const _said = 'I’m Priya Sharma, born March 2004. I’m allergic to penicillin, and I take a vitamin D every Sunday.';

/// The story's length, and the share of it spent saying [_said]; the rest is the a still listening.
const _story = Duration(milliseconds: 7600);
const _talking = .8;

class _Heard {
  const _Heard(this.label, this.value, this.words);

  final String label;
  final String value;

  /// The words it came from, exactly as said.
  final String words;

  int get from => _said.indexOf(words);
  int get to => from + words.length;
  double get at => to / _said.length * _talking;
}

const _heard = [
  _Heard('Name', 'Priya', 'I’m Priya Sharma'),
  _Heard('Born', 'March 2004', 'born March 2004'),
  _Heard('Allergy', 'Penicillin', 'allergic to penicillin'),
  _Heard('Medicine', 'Vitamin D', 'a vitamin D every Sunday'),
];

/// How far a sticker has landed (0 to 1), from the story's progress.
double _landed(double story, _Heard h) => ((story - h.at) / .06).clamp(0.0, 1.0);

class TalkInstead extends StatefulWidget {
  const TalkInstead({super.key});

  @override
  State<TalkInstead> createState() => _TalkInsteadState();
}

class _TalkInsteadState extends State<TalkInstead> with TickerProviderStateMixin {
  late final _tale = AnimationController(vsync: this, duration: _story);
  late final _voice = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool? _moving;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moving = porcelainMotion(context);
    if (moving == _moving) return;
    _moving = moving;
    if (moving) {
      _tale.forward(from: 0);
      _voice.repeat();
    } else {
      _tale.value = 1;
      _voice
        ..stop()
        ..value = .2;
    }
  }

  @override
  void dispose() {
    _tale.dispose();
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final c = Porcelain.of(context).colors;
    final orb = math.min(250.0, mq.size.height * .3);
    return PorcelainPage(
      body: AnimatedBuilder(
        animation: Listenable.merge([_tale, _voice]),
        builder: (context, _) {
          final story = _tale.value;
          final talking = story < _talking;
          final seconds = (_story.inMilliseconds * math.min(story, _talking) / 1000).floor();
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 8, PorcelainSpace.s5, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: RepaintBoundary(
                          child: _VoiceNotePill(seconds: seconds, beat: _voice.value),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    BackCircle(onPressed: () => back(context), label: 'Close', glyph: RisoGlyph.close),
                  ],
                ),
              ),
              Expanded(
                child: RepaintBoundary(
                  child: ShaderMask(
                    shaderCallback: (r) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.ink, c.ink, c.ink.withValues(alpha: 0)],
                      stops: const [0, .93, 1],
                    ).createShader(r),
                    blendMode: BlendMode.dstIn,
                    // like a chat, it follows what arrives: on a small phone the a slides up as stickers land
                    child: LayoutBuilder(
                      builder: (context, view) => SingleChildScrollView(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 0, PorcelainSpace.s5, 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: view.maxHeight - 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RepaintBoundary(
                                child: _Orb(size: orb, wave: _voice.value, loud: talking ? _loudness(story) : .15),
                              ),
                              const SizedBox(height: 4),
                              RepaintBoundary(
                                child: _Words(story: story, caret: talking && _voice.value % .25 < .15),
                              ),
                              const SizedBox(height: 22),
                              RepaintBoundary(child: _Stickers(story: story)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              RepaintBoundary(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 4, PorcelainSpace.s5, mq.padding.bottom + 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Nothing’s saved till you check each one.',
                        textAlign: TextAlign.center,
                        style: PorcelainText.caption.copyWith(color: c.muted),
                      ),
                      const SizedBox(height: 10),
                      CapsuleButton(label: 'Done talking', onPressed: () => to(context, 'G7'), expand: true),
                      TextLink(label: 'Type instead', onPressed: () => back(context)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// A voice is never even: syllables over breaths.
  static double _loudness(double story) {
    final t = story * _story.inMilliseconds / 1000;
    final syllable = (math.sin(t * 2 * math.pi * 3.3) + 1) / 2;
    final breath = (math.sin(t * 2 * math.pi * .7 + 1) + 1) / 2;
    return .25 + .75 * syllable * (.45 + .55 * breath);
  }
}

/// Like a voice note: a breathing dot and the seconds so far.
class _VoiceNotePill extends StatelessWidget {
  const _VoiceNotePill({required this.seconds, required this.beat});

  final int seconds;
  final double beat;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final glow = (math.sin(beat * math.pi * 6) + 1) / 2;
    return Semantics(
      label: 'Listening',
      child: Container(
        constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 16,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 8 + 8 * glow,
                      height: 8 + 8 * glow,
                      decoration: BoxDecoration(
                        color: c.lilacPrint.withValues(alpha: .8 * (1 - glow)),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: c.lilacDeep, shape: BoxShape.circle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Listening',
                  style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '0:${seconds.toString().padLeft(2, '0')}',
                style: PorcelainText.label.copyWith(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The a in its white disc; round it a voice ring drawn the riso way (a lilac line, a blush print just off it) and
/// soft lilac ripples going out.
class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.wave, required this.loud});

  final double size;
  final double wave;
  final double loud;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final disc = size * .42;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _VoiceRing(wave, loud, disc / 2, p.colors),
        child: Center(
          child: Container(
            width: disc,
            height: disc,
            decoration: ShapeDecoration(
              shape: const CircleBorder(),
              color: p.colors.card,
              shadows: p.shadows.floatHero,
            ),
            alignment: Alignment.center,
            child: LivingA(mood: AMood.listening, size: disc * .52, lookAt: .5, eyes: p.colors.brandEyes),
          ),
        ),
      ),
    );
  }
}

class _VoiceRing extends CustomPainter {
  _VoiceRing(this.t, this.loud, this.disc, this.c);

  final double t;
  final double loud;
  final double disc;
  final PorcelainColors c;

  static const _bars = 72;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final far = size.shortestSide / 2;
    // soft ripples going out
    for (var i = 0; i < 2; i++) {
      final ph = (t * 2 + i / 2) % 1;
      final r = disc + 8 + (far - disc - 8) * Curves.easeOut.transform(ph);
      canvas.drawCircle(o, r, Paint()..color = c.lilac.withValues(alpha: .55 * math.pow(1 - ph, 1.6)));
    }
    // the voice: a halo of rounded bars, its colour drifting round lilac, blush, peach and sky
    final hues = [c.lilacPrint, c.blushPrint, c.peachPrint, c.skyPrint, c.lilacPrint];
    final p = t * 2 * math.pi;
    final inner = disc + 9;
    final reach = far - inner - 6;
    for (var i = 0; i < _bars; i++) {
      final a = i / _bars * 2 * math.pi - math.pi / 2;
      final v =
          .5 + .5 * (math.sin(a * 3 + p * 2) * .5 + math.sin(a * 5 - p * 2.8) * .3 + math.sin(a * 11 + p * 4.2) * .2);
      final len = 3 + reach * (.08 + .62 * loud) * v;
      final sweep = ((i / _bars) + t) % 1 * (hues.length - 1);
      final k = sweep.floor();
      final colour = Color.lerp(hues[k], hues[k + 1], sweep - k)!;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        o + dir * inner,
        o + dir * (inner + len),
        Paint()
          ..color = colour
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_VoiceRing old) => old.t != t || old.loud != loud || old.c != c;
}

/// Your words as you say them: the newest in ink, the rest settling to grey, a caret where you are; every bit that
/// gets picked up is marked in mint, so you can see what came from where.
class _Words extends StatelessWidget {
  const _Words({required this.story, required this.caret});

  final double story;
  final bool caret;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final scale = MediaQuery.textScalerOf(context);
    final style = PorcelainText.title.copyWith(height: 1.4, fontWeight: FontWeight.w600);
    final chars = (_said.length * (story / _talking).clamp(0.0, 1.0)).round();
    if (chars == 0) {
      return Text(
        'Just talk. Your name, when you were born, allergies, who to call.',
        textAlign: TextAlign.center,
        style: style.copyWith(color: c.muted),
      );
    }
    final shown = _said.substring(0, chars);
    final words = shown.split(' ');
    final newFrom = words.length <= 5 ? 0 : shown.length - words.skip(words.length - 5).join(' ').length;

    // cut the words where their look changes: the newest five, and each picked-up bit
    final cuts = <int>{0, chars, newFrom};
    for (final h in _heard) {
      if (story >= h.at) cuts.addAll([h.from.clamp(0, chars), h.to.clamp(0, chars)]);
    }
    final at = cuts.toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i + 1 < at.length; i++) {
      final a = at[i];
      final b = at[i + 1];
      if (a == b) continue;
      final mark = _heard.where((h) => story >= h.at && a >= h.from && b <= h.to).firstOrNull;
      final fresh = a >= newFrom;
      spans.add(
        TextSpan(
          text: shown.substring(a, b),
          style: TextStyle(
            color: mark != null || fresh ? c.ink : c.muted,
            background: mark == null
                ? null
                : (Paint()..color = c.mint.withValues(alpha: Curves.easeOut.transform(_landed(story, mark)))),
          ),
        ),
      );
    }
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.only(left: 3),
          width: 2.5,
          height: scale.scale(style.fontSize!),
          color: caret ? c.lilacDeep : c.lilacDeep.withValues(alpha: 0),
        ),
      ),
    );
    final text = Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: TextAlign.center,
    );
    return Semantics(
      liveRegion: true,
      label: shown,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            // the box grows a line at a time, up to four; past that the oldest words slide away under a fade
            final lines = (TextPainter(
              text: TextSpan(text: '$shown |', style: style),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              textScaler: scale,
            )..layout(maxWidth: box.maxWidth)).computeLineMetrics().length;
            final line = scale.scale(style.fontSize!) * style.height!;
            final most = scale.scale(1) > 1.5 ? 3 : 4;
            final over = lines > most;
            final body = SingleChildScrollView(
              reverse: true,
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(width: double.infinity, child: text),
            );
            return AnimatedContainer(
              duration: porcelainMotion(context) ? const Duration(milliseconds: 260) : Duration.zero,
              curve: Curves.easeOutCubic,
              height: line * math.min(lines, most) + 6,
              child: over
                  ? ShaderMask(
                      shaderCallback: (r) => LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [c.ink.withValues(alpha: 0), c.ink, c.ink],
                        stops: const [0, .2, 1],
                      ).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: body,
                    )
                  : body,
            );
          },
        ),
      ),
    );
  }
}

/// Each sticker keeps a small tilt of its own, as if stuck down by hand.
const _tilts = [-.035, .03, -.02, .035];

/// What it picked up, landing as stickers; the one still missing waits, dashed, asking for itself.
class _Stickers extends StatelessWidget {
  const _Stickers({required this.story});

  final double story;

  @override
  Widget build(BuildContext context) {
    final landed = [
      for (final (i, h) in _heard.indexed)
        if (_landed(story, h) > 0) _Landing(t: _landed(story, h), tilt: _tilts[i], child: _Sticker(h)),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // a new row opens softly, never with a jump
        AnimatedSize(
          duration: porcelainMotion(context) ? const Duration(milliseconds: 280) : Duration.zero,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: landed.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 10, children: landed),
                ),
        ),
        const _StillToSay(),
      ],
    );
  }
}

class _Landing extends StatelessWidget {
  const _Landing({required this.t, required this.tilt, required this.child});

  final double t;
  final double tilt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final e = Curves.easeOutBack.transform(t);
    // it opens its own space first, so the ones beside it slide over instead of jumping
    return Align(
      widthFactor: Curves.easeOutCubic.transform((t * 1.8).clamp(0.0, 1.0)),
      child: Opacity(
        opacity: Curves.easeOut.transform(t),
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - e)),
          child: Transform.rotate(
            angle: tilt + (tilt.sign * .12) * (1 - e),
            child: Transform.scale(scale: .85 + .15 * e, child: child),
          ),
        ),
      ),
    );
  }
}

class _Sticker extends StatelessWidget {
  const _Sticker(this.h);

  final _Heard h;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      label: '${h.label}: ${h.value}, from “${h.words}”',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: c.hairline)),
            color: c.card,
            shadows: p.shadows.floatCard,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(shape: const CircleBorder(), color: c.mint),
                alignment: Alignment.center,
                child: RisoIcon(RisoGlyph.check, size: 18, color: c.mintDeep, printed: false),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.label, style: PorcelainText.caption.copyWith(color: c.muted)),
                    Text(
                      h.value,
                      style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StillToSay extends StatelessWidget {
  const _StillToSay();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return CustomPaint(
      painter: _DashedCapsule(c.lilacPrint),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: ShapeDecoration(shape: const CircleBorder(), color: c.lilac),
              alignment: Alignment.center,
              child: RisoIcon(RisoGlyph.mic, size: 18, color: c.lilacDeep, printed: false),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Still to say', style: PorcelainText.caption.copyWith(color: c.lilacDeep)),
                  Text(
                    'Who should we call?',
                    style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedCapsule extends CustomPainter {
  _DashedCapsule(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(.75));
    final pen = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4.5, m.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCapsule old) => old.colour != colour;
}
