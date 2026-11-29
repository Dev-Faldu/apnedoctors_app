import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart';
import '../../core/theme/tokens.dart';
import 'notify.dart';

/// The living lock screen: night, painted stars, the real time in India, and taps that drop in one after another
/// the way they would on her phone. Only the kinds she says yes to appear; the private one always reads "A note for
/// you". When setup is done, a welcome lands on top.
class LockScreen extends StatelessWidget {
  const LockScreen({
    super.key,
    required this.choices,
    required this.time,
    required this.now,
    required this.width,
    required this.height,
    this.welcome,
    this.reduced = false,
  });

  final NotifyChoices choices;
  final ValueListenable<double> time;

  /// The time to show (India's).
  final DateTime now;
  final double width;
  final double height;

  /// When set, a welcome tap lands on top and stays.
  final String? welcome;
  final bool reduced;

  static const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// The taps, in the order they drop in.
  List<({String text, bool private})> get _taps => [
    if (choices.visits) (text: NotifyKind.visits.example, private: false),
    if (choices.medicines) (text: NotifyKind.medicines.example, private: false),
    (text: NotifyCopy.private, private: true),
    if (choices.handled) (text: NotifyKind.handled.example, private: false),
    if (choices.family) (text: NotifyKind.family.example, private: false),
  ];

  @override
  Widget build(BuildContext context) {
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final clock = '$hour:${now.minute.toString().padLeft(2, '0')}';
    final date = '${_weekdays[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}';
    return Semantics(
      label: NotifyCopy.spoken(choices),
      image: true,
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(34)),
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _NightPainter(time, reduced))),
                Positioned(
                  left: 0,
                  right: 0,
                  top: height * .07,
                  child: Column(
                    children: [
                      Text(date, style: KpType.lockDate.copyWith(color: AdColors.white.withValues(alpha: .85))),
                      const SizedBox(height: 2),
                      Text(clock, style: KpType.lockTime),
                    ],
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  top: height * .07 + 92,
                  bottom: 0,
                  child: AnimatedBuilder(
                    animation: time,
                    builder: (context, _) =>
                        _Stack(taps: _taps, t: reduced ? 1e6 : time.value, welcome: welcome, reduced: reduced),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The taps on the lock screen, newest on top, the three newest shown. They drop in on a loop; with reduced motion
/// they're simply there.
class _Stack extends StatelessWidget {
  const _Stack({required this.taps, required this.t, required this.welcome, required this.reduced});
  final List<({String text, bool private})> taps;
  final double t;
  final String? welcome;
  final bool reduced;

  static const step = 1.3, start = .7, hold = 3.2, card = 62.0, gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final n = taps.length;
    final cycle = start + n * step + hold;
    final u = reduced ? cycle - hold : t % cycle;
    // how far each tap has arrived (0 → 1); fading out together at the end of the loop
    final arrived = [for (var i = 0; i < n; i++) ((u - start - i * step) / .45).clamp(0.0, 1.0)];
    final out = reduced ? 1.0 : 1 - ((u - (cycle - .5)) / .5).clamp(0.0, 1.0);
    final children = <Widget>[];
    // the slot of tap i: how many newer taps have arrived above it (eased as each arrives)
    for (var i = n - 1; i >= 0; i--) {
      final a = Curves.easeOutBack.transform(arrived[i]);
      if (arrived[i] <= 0) continue;
      var slot = 0.0;
      for (var j = i + 1; j < n; j++) {
        slot += Curves.easeInOutCubic.transform(arrived[j]);
      }
      if (welcome != null) slot += 1;
      if (slot > 2.6) continue;
      final fade = (3 - slot).clamp(0.0, 1.0);
      children.add(
        Positioned(
          left: 0,
          right: 0,
          top: slot * (card + gap) - (1 - a) * 22,
          child: Opacity(
            opacity: (arrived[i] * fade * out).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: .94 + .06 * a - slot * .025,
              child: _Note(text: taps[i].text, private: taps[i].private),
            ),
          ),
        ),
      );
    }
    if (welcome != null) {
      children.add(Positioned(left: 0, right: 0, top: 0, child: _Note(text: welcome!, private: false, welcome: true)));
    }
    return Stack(clipBehavior: Clip.none, children: children);
  }
}

/// One tap on the lock screen: the a's icon, ApneDoctors, now, and what it says. The private one says only "A note for
/// you", with a small lock.
class _Note extends StatelessWidget {
  const _Note({required this.text, required this.private, this.welcome = false});
  final String text;
  final bool private;
  final bool welcome;

  @override
  Widget build(BuildContext context) => Container(
    height: _Stack.card,
    padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
    decoration: BoxDecoration(
      color: welcome ? AdColors.white : AdColors.noteCard,
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      border: welcome ? Border.all(color: AdColors.haldi, width: 2.5) : null,
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AdColors.vermilion,
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
          child: const _AIcon(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Text(NotifyCopy.app.toUpperCase(), style: KpType.noteApp),
                  const Spacer(),
                  Text(NotifyCopy.now, style: KpType.noteApp),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  if (private) ...[const _TinyLock(), const SizedBox(width: 5)],
                  Flexible(
                    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: KpType.noteText),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The a in white, for the app's icon on a tap.
class _AIcon extends StatelessWidget {
  const _AIcon();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size(26, 22), painter: _AIconPainter());
}

class _AIconPainter extends CustomPainter {
  const _AIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / AShape.bounds.width;
    canvas
      ..scale(s)
      ..translate(-AShape.bounds.left, -AShape.bounds.top);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AShape.stroke
      ..strokeCap = StrokeCap.round
      ..color = AdColors.white;
    canvas
      ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
      ..drawPath(AShape.stem, stroke)
      ..drawCircle(const Offset(-AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.white)
      ..drawCircle(const Offset(AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.white);
  }

  @override
  bool shouldRepaint(_AIconPainter old) => false;
}

class _TinyLock extends StatelessWidget {
  const _TinyLock();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size.square(14), painter: _TinyLockPainter());
}

class _TinyLockPainter extends CustomPainter {
  const _TinyLockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = AdColors.ink;
    canvas
      ..drawPath(
        Path()
          ..moveTo(7.5, 11)
          ..lineTo(7.5, 8)
          ..arcToPoint(const Offset(16.5, 8), radius: const Radius.circular(4.5))
          ..lineTo(16.5, 11),
        ink,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(5, 11, 14, 10), const Radius.circular(2.5)),
        Paint()..color = AdColors.heart,
      );
  }

  @override
  bool shouldRepaint(_TinyLockPainter old) => false;
}

/// The night behind the lock screen: deep indigo, painted white dots for stars (a few twinkling), a haldi crescent.
class _NightPainter extends CustomPainter {
  _NightPainter(this.time, this.reduced) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AdColors.lockTop, AdColors.lockBottom],
        ).createShader(rect),
    );
    final t = reduced ? 0.0 : time.value;
    final r = math.Random(11);
    for (var i = 0; i < 46; i++) {
      final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height * .55);
      final tw = i % 5 == 0 ? .45 + .55 * (.5 + .5 * math.sin(t * 2 + i)) : .7;
      canvas.drawCircle(p, .7 + r.nextDouble() * 1.1, Paint()..color = AdColors.white.withValues(alpha: tw * .8));
    }
    // a painted white dot border, as on every card in the app
    final border = RRect.fromRectAndRadius(rect.deflate(9), const Radius.circular(26));
    final dot = Paint()..color = AdColors.white.withValues(alpha: .28);
    for (final m in (Path()..addRRect(border)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        final q = m.getTangentForOffset(d);
        if (q != null) canvas.drawCircle(q.position, 1, dot);
      }
    }
    // the crescent moon
    final c = Offset(size.width * .84, size.height * .09);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: 13)),
      Path()..addOval(Rect.fromCircle(center: c + const Offset(6, -4), radius: 11)),
    );
    canvas.drawPath(moon, Paint()..color = AdColors.haldi);
  }

  @override
  bool shouldRepaint(_NightPainter old) => old.reduced != reduced;
}

/// A kind of tap to say yes to: a tile with its drawn icon; on, it glows haldi with an ink edge and a tick.
class NotifyTile extends StatelessWidget {
  const NotifyTile({super.key, required this.kind, required this.on, required this.onTap});
  final NotifyKind kind;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quick = MediaQuery.disableAnimationsOf(context)
        ? const Duration(microseconds: 1)
        : const Duration(milliseconds: 200);
    return Semantics(
      button: true,
      toggled: on,
      label: kind.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: quick,
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: on ? AdColors.tileOn : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            border: Border.all(color: on ? AdColors.ink : AdColors.line, width: on ? 2 : 1.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomPaint(size: const Size.square(26), painter: _KindPainter(kind, on)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(kind.label, style: KpType.tileLabel.copyWith(color: on ? AdColors.ink : AdColors.muted)),
              ),
              AnimatedOpacity(
                duration: quick,
                opacity: on ? 1 : 0,
                child: const Padding(padding: EdgeInsets.only(top: 1), child: _Tick()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size.square(18), painter: _TickPainter());
}

class _TickPainter extends CustomPainter {
  const _TickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(size.center(Offset.zero), size.width / 2, Paint()..color = AdColors.ink);
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .28, size.height * .52)
        ..lineTo(size.width * .44, size.height * .68)
        ..lineTo(size.width * .74, size.height * .36),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AdColors.paper,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => false;
}

/// The kinds, drawn: a doorway with a toran (visits), a clock (medicine times), two heads (family), a sparkle
/// (handled for you).
class _KindPainter extends CustomPainter {
  _KindPainter(this.kind, this.on);
  final NotifyKind kind;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = on ? AdColors.ink : AdColors.muted;
    final fill = Paint()..color = on ? AdColors.vermilion : AdColors.lockedFill;
    switch (kind) {
      case NotifyKind.visits:
        final door = Path()
          ..moveTo(6, 21)
          ..lineTo(6, 10)
          ..arcToPoint(const Offset(18, 10), radius: const Radius.circular(6))
          ..lineTo(18, 21);
        canvas
          ..drawPath(door..close(), fill)
          ..drawPath(door, ink)
          ..drawLine(const Offset(3, 21), const Offset(21, 21), ink);
        for (final x in [8.0, 12.0, 16.0]) {
          canvas.drawCircle(Offset(x, 6.5), 1.3, Paint()..color = on ? AdColors.haldi : AdColors.muted);
        }
      case NotifyKind.medicines:
        canvas
          ..drawCircle(const Offset(12, 12), 8.5, fill)
          ..drawCircle(const Offset(12, 12), 8.5, ink)
          ..drawLine(const Offset(12, 12), const Offset(12, 7.5), ink..color = on ? AdColors.white : AdColors.muted)
          ..drawLine(const Offset(12, 12), const Offset(15.5, 13.5), ink);
      case NotifyKind.family:
        canvas
          ..drawCircle(const Offset(8.5, 8), 3, fill)
          ..drawCircle(const Offset(8.5, 8), 3, ink)
          ..drawCircle(const Offset(16, 9.5), 2.5, fill)
          ..drawCircle(const Offset(16, 9.5), 2.5, ink)
          ..drawPath(
            Path()
              ..moveTo(3, 20)
              ..quadraticBezierTo(8.5, 11, 14, 20),
            ink,
          )
          ..drawPath(
            Path()
              ..moveTo(12, 20)
              ..quadraticBezierTo(16, 13, 21, 20),
            ink,
          );
      case NotifyKind.handled:
        Path star(Offset c, double r) => Path()
          ..moveTo(c.dx, c.dy - r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
          ..close();
        canvas
          ..drawPath(star(const Offset(11, 13), 8), fill)
          ..drawPath(star(const Offset(11, 13), 8), ink)
          ..drawPath(star(const Offset(19, 5), 3.5), Paint()..color = on ? AdColors.haldi : AdColors.muted);
    }
  }

  @override
  bool shouldRepaint(_KindPainter old) => old.kind != kind || old.on != on;
}

/// A moon for quiet nights.
class MoonMark extends StatelessWidget {
  const MoonMark({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size.square(26), painter: _MoonPainter());
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(11, 12), radius: 9)),
      Path()..addOval(Rect.fromCircle(center: const Offset(16, 8), radius: 7.5)),
    );
    canvas
      ..drawPath(moon, Paint()..color = AdColors.haldi)
      ..drawPath(
        moon,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AdColors.ink,
      )
      ..drawCircle(const Offset(19, 17), 1.4, Paint()..color = AdColors.ink);
  }

  @override
  bool shouldRepaint(_MoonPainter old) => false;
}
