// G17. Today, the first time: your first day, made from what you told us. The brief EN wrote lands on Today's float
// stack as up to three cards, each holding the very thing you made in setup (Mumma's call card with its rings, your
// strip with what's left in it, your own words with the test marked), so "why am I seeing this" is answered before it's
// asked. Each is done in one tap or put away; done, a mint tick lands on its thing and the stack moves on; when nothing
// is left, the stack folds away and Today says "All set. Nothing needs you yet." Never a filler card (plan/deep/01, G17;
// Porcelain 6a).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../kit.dart';
import 'p1_entering.dart' show EnKind, EnLine, EnSetup;
import 'p1_your_medicines.dart' show StripArt, sampleStrips;

/// Every word on G17's cards.
abstract final class FirstWords {
  static String welcome(String name) => 'Welcome, $name';
  static String allSet(String name) => 'All set, $name';
  static String start(int n) =>
      '${const ['One', 'Two', 'Three'][n - 1]} useful ${n == 1 ? 'thing' : 'things'} to start.';
  static const fromYou = 'Each from what you told us.';
  static const nothing = 'Nothing needs you yet.';
  static const notNow = 'Not now';
  static const away = 'Put away. It won’t ask again.';
  static const back = 'Bring it back';
  static const undo = 'Undo';
  static const proveFirst = 'You’ll prove it’s you first. Once, about a minute.';
  static const doneToday = 'Done today';
  static const proveTitle = 'Prove it’s you, once';
  static const proveLine = 'Scan your Aadhaar QR. About a minute.';
  static const proveWhen = 'Before your first booking';
}

/// The sample day G17 opens on (Sample.today): the refill's days are counted from it.
final _today = DateTime(2026, 12, 8);
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String _day(DateTime d) => _days[d.weekday - 1];

/// One card's words and its one tap, from the brief line it came from. Nothing here is guessed: each part comes from
/// the setup answer named in [EnLine.source].
@immutable
class FirstThing {
  const FirstThing({
    required this.source,
    required this.kind,
    required this.pill,
    required this.from,
    required this.title,
    required this.line,
    required this.action,
    required this.why,
    this.goes,
    this.done,
    this.doneRow,
    this.note,
  });

  final EnKind source;
  final PorcelainKind kind;
  final String pill;
  final String from;
  final String title;
  final String line;
  final String action;
  final String why;

  /// The screen the tap opens, when the thing needs its own page (a lab to choose).
  final String? goes;

  /// What the card says once it's done in place, and the row it leaves under "Done today".
  final String? done;
  final (String, String)? doneRow;

  /// A small line under the actions.
  final String? note;

  bool get inPlace => goes == null;

  static FirstThing of(EnLine l, EnSetup s) => switch (l.source) {
    EnKind.call => FirstThing(
      source: l.source,
      kind: PorcelainKind.fam,
      pill: 'Fam',
      from: 'From who to call',
      title: l.title,
      line: 'They see only what you choose to share.',
      action: 'Ask ${s.callFirst}',
      goes: 'ID',
      note: FirstWords.proveFirst,
      why: 'You picked ${s.callFirst} as who to call.',
    ),
    EnKind.strips => () {
      final runsOut = _today.add(Duration(days: s.refillDays));
      final remind = runsOut.subtract(const Duration(days: 2));
      return FirstThing(
        source: l.source,
        kind: PorcelainKind.now,
        pill: 'Refill',
        from: '${s.refillDays} days left',
        title: l.title,
        line: 'Your strips run out on ${_day(runsOut)}, by your doctor’s plan.',
        action: 'Remind me ${_day(remind)}',
        done: 'Set for ${_day(remind)}, 9:00 am. Only on this phone.',
        doneRow: ('Refill reminder set', '${_day(remind)}, 9:00 am · only on this phone'),
        why: 'A strip you snapped has ${s.refillDays} days of doses left, by your doctor’s plan.',
      );
    }(),
    EnKind.words => FirstThing(
      source: l.source,
      kind: PorcelainKind.report,
      pill: 'Test',
      from: 'From your words',
      title: l.title,
      line: 'Labs near you, and ones that come home.',
      action: 'Find a lab',
      goes: 'M6',
      why: 'You said “my doctor asked for a ${s.saidTest}”. We never pick a test for you.',
    ),
    EnKind.slip => FirstThing(
      source: l.source,
      kind: PorcelainKind.later,
      pill: 'Okay',
      from: 'Waiting for their okay',
      title: l.title,
      line: 'Chat, medicines and posts open with their yes.',
      action: 'See where it is',
      goes: 'G11-wait',
      why: 'You asked ${s.okayFrom} for their okay when you set up.',
    ),
    _ => throw ArgumentError('No G17 card comes from ${l.source}'),
  };
}

/// One card in the stack. [mark]: null still open, true done, false put away.
class FirstCard extends StatelessWidget {
  const FirstCard({
    super.key,
    required this.thing,
    required this.setup,
    required this.index,
    required this.total,
    required this.mark,
    required this.onDo,
    required this.onMark,
  });

  final FirstThing thing;
  final EnSetup setup;
  final int index;
  final int total;
  final bool? mark;
  final VoidCallback onDo;
  final ValueChanged<bool?> onMark;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final away = mark == false;
    final t = thing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  KindPill(label: t.pill, palette: t.kind.palette(c), now: t.kind == PorcelainKind.now),
                  Txt.label(t.from, muted: true),
                ],
              ),
            ),
            if (total > 1) StackCount(index: index, total: total),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedOpacity(
          duration: motion ? PorcelainTimes.quick : Duration.zero,
          opacity: away ? .4 : 1,
          child: _Tray(done: mark == true, child: _thing(context)),
        ),
        const SizedBox(height: 14),
        AnimatedOpacity(
          duration: motion ? PorcelainTimes.quick : Duration.zero,
          opacity: away ? .4 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Txt.title(t.title), Txt.sub(t.line, muted: true)],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: motion ? PorcelainTimes.quick : Duration.zero,
          child: KeyedSubtree(key: ValueKey(mark), child: _actions(context, c)),
        ),
        WhyLink(t.why),
      ],
    );
  }

  Widget _actions(BuildContext context, PorcelainColors c) => switch (mark) {
    null => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CapsuleButton(label: thing.action, onPressed: onDo),
            TextLink(label: FirstWords.notNow, onPressed: () => onMark(false)),
          ],
        ),
        if (thing.note case final n?) ...[const SizedBox(height: 8), Txt.label(n, muted: true)],
      ],
    ),
    true => Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep, printed: false),
          ),
          const SizedBox(width: 10),
          Expanded(child: Txt.sub(thing.done ?? '')),
          TextLink(label: FirstWords.undo, onPressed: () => onMark(null)),
        ],
      ),
    ),
    false => Semantics(
      liveRegion: true,
      child: Row(
        children: [
          const Expanded(child: Txt.sub(FirstWords.away, muted: true)),
          TextLink(label: FirstWords.back, onPressed: () => onMark(null)),
        ],
      ),
    ),
  };

  Widget _thing(BuildContext context) => switch (thing.source) {
    EnKind.call => _CallArt(name: setup.callFirst ?? ''),
    EnKind.strips => const _StripLeft(),
    EnKind.words => _SaidArt(test: setup.saidTest ?? ''),
    EnKind.slip => _SlipArt(name: setup.okayFrom ?? ''),
    _ => const SizedBox.shrink(),
  };
}

/// The soft tray each thing sits in, and the mint tick that lands on it when it's done.
class _Tray extends StatelessWidget {
  const _Tray({required this.done, required this.child});

  final bool done;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 112,
          width: double.infinity,
          decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card - 4)),
          alignment: Alignment.center,
          child: ExcludeSemantics(child: MediaQuery.withNoTextScaling(child: child)),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: done ? 1 : 0),
            duration: motion ? const Duration(milliseconds: 420) : Duration.zero,
            curve: done ? Curves.elasticOut : Curves.easeIn,
            builder: (context, k, _) => k <= .01
                ? const SizedBox.shrink()
                : Transform.scale(
                    scale: k,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.mint,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.card, width: 2.5),
                      ),
                      alignment: Alignment.center,
                      child: RisoIcon(RisoGlyph.check, size: 20, color: c.mintDeep, printed: false),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Who to call, as G9 drew them: their initial in blush with two rings spreading like a phone ringing.
class _CallArt extends StatefulWidget {
  const _CallArt({required this.name});

  final String name;

  @override
  State<_CallArt> createState() => _CallArtState();
}

class _CallArtState extends State<_CallArt> with SingleTickerProviderStateMixin {
  late final _rings = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (!_rings.isAnimating) _rings.repeat();
    } else {
      _rings
        ..stop()
        ..value = .35;
    }
  }

  @override
  void dispose() {
    _rings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.fam.palette(c);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 96,
          height: 96,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _rings,
              builder: (context, _) => Stack(
                alignment: Alignment.center,
                children: [
                  for (final lag in const [0.0, .5])
                    Builder(
                      builder: (context) {
                        final u = (_rings.value + lag) % 1;
                        return Container(
                          width: 56 + 40 * u,
                          height: 56 + 40 * u,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: pal.print.withValues(alpha: (1 - u) * .9), width: 2),
                          ),
                        );
                      },
                    ),
                  Initial(widget.name, size: 56),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.name, style: PorcelainText.title.copyWith(color: c.ink)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
              child: Text(
                'CALL FIRST',
                style: PorcelainText.caption.copyWith(color: pal.deep, fontWeight: FontWeight.w700, letterSpacing: .8),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The strip that's running low, as it was snapped, some of it already pushed out.
class _StripLeft extends StatelessWidget {
  const _StripLeft();

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.045,
    child: SizedBox(
      width: StripArt.size.width * .66,
      height: StripArt.size.height * .66,
      child: FittedBox(child: StripArt(sampleStrips.first, left: 5)),
    ),
  );
}

/// What you said, in your words, the test you named marked in mint as TI marked it.
class _SaidArt extends StatelessWidget {
  const _SaidArt({required this.test});

  final String test;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final style = PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w600, fontSize: 15);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOU SAID',
            style: PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: .8),
          ),
          const SizedBox(height: 6),
          CustomPaint(
            painter: _BubblePainter(c.card, c.hairlineStrong),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: '“My doctor asked for a '),
                    TextSpan(
                      // The test stays on one line, marked as one thing.
                      text: test.replaceAll(' ', '\u00A0'),
                      style: style.copyWith(color: c.mintDeep, backgroundColor: c.mint),
                    ),
                    const TextSpan(text: '”'),
                  ],
                ),
                style: style,
                maxLines: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A speech bubble with its tail at the bottom left.
class _BubblePainter extends CustomPainter {
  _BubblePainter(this.fill, this.line);

  final Color fill;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height - 8), const Radius.circular(18));
    final path = Path()
      ..addRRect(body)
      ..moveTo(18, size.height - 9)
      ..lineTo(16, size.height)
      ..lineTo(32, size.height - 9)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawRRect(
      body,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.fill != fill || old.line != line;
}

/// A teen's okay slip on its way (G11): the wavy print across its top, and the dashed circle where the okay will land.
class _SlipArt extends StatefulWidget {
  const _SlipArt({required this.name});

  final String name;

  @override
  State<_SlipArt> createState() => _SlipArtState();
}

class _SlipArtState extends State<_SlipArt> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.later.palette(c);
    return Transform.rotate(
      angle: .03,
      child: Container(
        width: 210,
        height: 86,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.hairlineStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            SizedBox(
              height: 10,
              width: double.infinity,
              child: CustomPaint(painter: _WavePainter(pal.print)),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OKAY?',
                            style: PorcelainText.caption.copyWith(
                              color: pal.deep,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text('To ${widget.name}', style: PorcelainText.label.copyWith(color: c.ink)),
                        ],
                      ),
                    ),
                    RotationTransition(
                      turns: _turn,
                      child: CustomPaint(size: const Size(46, 46), painter: _DashedCircle(pal.deep)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    for (var x = 0.0; x <= size.width; x += 2) {
      path.lineTo(x, size.height * .55 + math.sin(x / 9) * size.height * .3);
    }
    path
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1.5;
    final paint = Paint()
      ..color = color.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const n = 18;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a, math.pi / n * .9, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}
