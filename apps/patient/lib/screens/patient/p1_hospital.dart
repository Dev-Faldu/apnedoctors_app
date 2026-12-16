// Hospital landing (G18; plan/deep/01-getting-in.md, Porcelain 6a). Opened by scanning a hospital's poster, often
// standing in its lobby, usually before signing up. The idea: the place, live. Scan corners close in on the hospital's
// card as if the camera just locked on; under it, today's doctors are a live board, shortest wait first (never by who
// pays), each with its queue as a row of dots: the ones seen, the one in the room now, the people ahead. The dots move
// as the desk calls people in, while you watch. Pick a doctor and book: a signed-out person signs up in a minute and
// comes straight back to that doctor's tokens, the place kept (it remembers).
//
// G18-01 no doctors in today: when they're in, the emergency desk that's always open, and care open now nearby.
// G18-02 the poster is from an old address: the new one, with directions. G18-03 (V4) opened before the app was
// installed: the hospital's code, typed.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../kit.dart';
import '../sample.dart';

enum HlAt {
  /// Open, doctors in, the queue moving.
  open,

  /// G18-01: no doctors in today.
  closed,

  /// G18-02: the poster is from the old address.
  moved,
}

abstract final class HlWords {
  static const fromPoster = 'FROM THE POSTER';
  static const open = 'Open till 9 pm';
  static String inToday(int n) => '$n doctors in today';
  static const board = 'In today, shortest wait first';
  static const moving = 'Waits move as the desk calls people in.';
  static String wait(int lo, int hi) => '$lo–$hi min';
  static const noWait = 'No wait';
  static String ahead(int n) => switch (n) {
    0 => 'You’d be next',
    1 => '1 ahead',
    _ => '$n ahead',
  };
  static const book = 'Book with them';
  static String bookWith(String doctor) => 'Book with $doctor';
  static const pickFirst = 'Tap a doctor above to pick one.';
  static const signUpLine = 'New here? Signing up takes a minute, and you come straight back to this place.';
  static String signUpWith(String doctor) =>
      'New here? Signing up takes a minute, then you’re back at $doctor’s tokens.';
  static const token = 'Here with a token already?';
  static const tokenSub = 'See your place in the queue';
  static const emergency = 'An emergency? Go to the emergency desk, or call 112';
  // G18-01
  static const closed = 'No doctors in today';
  static const closedWhen = 'Doctors are in from 8 am tomorrow.';
  static const desk = 'The emergency desk is open day and night.';
  static const findOpen = 'Find care open now';
  static const tomorrow = 'Book for tomorrow';
  // G18-02
  static const moved = 'This poster is from the old address';
  static const movedLine = 'Shalby Hospital is now on Sindhu Bhavan Road, 1.2 km from here.';
  static const directions = 'Directions';
}

/// One doctor in today and their queue, as the desk reports it.
class _Desk {
  _Desk(this.name, this.kind, this.fee, {required this.seen, required this.ahead, required this.perVisit});

  final String name;
  final String kind;
  final String fee;

  /// Tokens seen so far today; the next one is in the room now.
  int seen;

  /// People waiting after the one in the room.
  int ahead;

  /// Minutes a visit usually takes with this doctor.
  final int perVisit;

  /// The same maths as the visit day: people ahead × a visit's length, said as a range, never a promise.
  (int, int)? get wait {
    if (ahead == 0) return null;
    int five(double m) => math.max(5, (m / 5).round() * 5);
    final m = ahead * perVisit;
    return (five(m * .75), five(m * 1.25));
  }

  int get minutes => ahead * perVisit;
}

class HospitalLanding extends ConsumerStatefulWidget {
  const HospitalLanding({super.key, this.at = HlAt.open});

  final HlAt at;

  @override
  ConsumerState<HospitalLanding> createState() => _HospitalLandingState();
}

class _HospitalLandingState extends ConsumerState<HospitalLanding> with TickerProviderStateMixin {
  // Shalby's doctors in today (the sample world), ranked once when the page opens: shortest wait first. A row never
  // jumps while you read; the waits inside it move.
  late final List<_Desk> _desks = [
    _Desk(Sample.doctors.first.name, Sample.doctors.first.kind, '₹500', seen: 11, ahead: 4, perVisit: 8),
    _Desk('Dr Arjun Bhatt', 'Bones and joints', '₹800', seen: 6, ahead: 2, perVisit: 12),
    _Desk('Dr Meera Joshi', 'Women’s health', '₹700', seen: 9, ahead: 5, perVisit: 10),
    _Desk('Dr Kavya Shah', 'Eyes', '₹600', seen: 14, ahead: 1, perVisit: 10),
    _Desk('Dr Sameer Rao', 'Ear, nose and throat', '₹600', seen: 8, ahead: 3, perVisit: 9),
    _Desk('Dr Imran Sheikh', 'Skin', '₹700', seen: 17, ahead: 6, perVisit: 7),
  ]..sort((a, b) => a.minutes.compareTo(b.minutes));

  /// The scan corners closing in on the card.
  late final _lock = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// "Pick one first": the board gives a small nudge.
  late final _nudge = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  Timer? _desk;
  var _tick = 0;
  int? _picked;
  var _asked = false;

  @override
  void initState() {
    super.initState();
    // The desk calls the next person in now and then, and now and then someone new takes a token.
    if (widget.at != HlAt.closed) {
      _desk = Timer.periodic(const Duration(seconds: 6), (_) => _move());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (_lock.value == 0 && !_lock.isAnimating) _lock.forward();
    } else {
      _lock.value = 1;
    }
  }

  @override
  void dispose() {
    _desk?.cancel();
    _lock.dispose();
    _nudge.dispose();
    super.dispose();
  }

  void _move() {
    if (!mounted) return;
    setState(() {
      final d = _desks[_tick % _desks.length];
      if (_tick % 3 == 2 || d.ahead == 0) {
        // Someone new took a token with this doctor.
        _desks[(_tick + 2) % _desks.length].ahead++;
      } else {
        d
          ..seen += 1
          ..ahead -= 1;
      }
      _tick++;
    });
  }

  void _book() {
    final i = _picked;
    if (i == null) {
      setState(() => _asked = true);
      if (porcelainMotion(context)) _nudge.forward(from: 0);
      return;
    }
    to(context, 'G3');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final call = ref.read(diallerProvider);
    final closed = widget.at == HlAt.closed;
    final picked = _picked == null ? null : _desks[_picked!];
    final top = math.max(mq.padding.top, 16.0) + 4;

    final dock = closed
        ? dock2(HlWords.findOpen, () => to(context, 'F1'), HlWords.tomorrow, () => to(context, 'G3'))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CapsuleButton(
                label: picked == null ? HlWords.book : HlWords.bookWith(picked.name),
                large: true,
                expand: true,
                onPressed: _book,
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  _asked && picked == null
                      ? HlWords.pickFirst
                      : (picked == null ? HlWords.signUpLine : HlWords.signUpWith(picked.name)),
                  textAlign: TextAlign.center,
                  style: PorcelainText.label.copyWith(
                    color: _asked && picked == null ? c.ink : c.muted,
                    fontWeight: _asked && picked == null ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          );

    final board = AnimatedBuilder(
      animation: _nudge,
      builder: (context, child) => Transform.translate(
        offset: Offset(math.sin(_nudge.value * math.pi * 4) * 6 * (1 - _nudge.value), 0),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(HlWords.board),
          for (var i = 0; i < _desks.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _DeskRow(
              desk: _desks[i],
              picked: _picked == i,
              onTap: () => setState(() {
                _picked = _picked == i ? null : i;
                _asked = false;
              }),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const LiveDot(),
              const SizedBox(width: 8),
              Expanded(
                child: Text(HlWords.moving, style: PorcelainText.label.copyWith(color: c.muted)),
              ),
            ],
          ),
        ],
      ),
    );

    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final page = <Widget>[
      if (widget.at == HlAt.moved) ...[
        Entrance(index: 0, child: _Moved(onDirections: () => to(context, 'V1'))),
        const SizedBox(height: 16),
      ],
      Entrance(
        index: 0,
        child: _Poster(lock: _lock, closed: closed, doctors: _desks.length),
      ),
      const SizedBox(height: 24),
      if (closed)
        Entrance(index: 1, child: _Closed(onEmergency: () => call('112')))
      else
        Entrance(index: 1, child: board),
      const SizedBox(height: 22),
      if (!closed)
        Entrance(
          index: 2,
          child: ListCard(
            children: [
              kindRow(
                HlWords.token,
                sub: HlWords.tokenSub,
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'G19'),
              ),
            ],
          ),
        ),
      const SizedBox(height: 14),
      Entrance(
        index: 3,
        child: Center(
          child: TextLink(label: HlWords.emergency, onPressed: () => call('112')),
        ),
      ),
      // Large text: the actions at the page's foot, so they never cover the board.
      if (big) ...[const SizedBox(height: 24), dock],
    ];

    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      PorcelainSpace.s5,
                      top + 60,
                      PorcelainSpace.s5,
                      big ? math.max(mq.padding.bottom, 16) + 8 : 20,
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: page),
                  ),
                ),
                Positioned(
                  top: top,
                  left: PorcelainSpace.s5,
                  child: BackCircle(onPressed: () => to(context, 'OP2'), label: 'Close', glyph: RisoGlyph.close),
                ),
              ],
            ),
          ),
          if (!big)
            Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, math.max(mq.padding.bottom, 12)),
              child: Entrance(index: 4, child: dock),
            ),
        ],
      ),
    );
  }
}

/// The hospital's card, with the scan corners closing in on it as if the camera just locked on.
class _Poster extends StatelessWidget {
  const _Poster({required this.lock, required this.closed, required this.doctors});

  final Animation<double> lock;
  final bool closed;
  final int doctors;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final place = Sample.places.first;
    final card = PorcelainCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(HlWords.fromPoster, style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: 1.2)),
          const SizedBox(height: 6),
          Semantics(
            header: true,
            child: Text(place.name, style: PorcelainText.greeting.copyWith(color: c.ink)),
          ),
          const SizedBox(height: 2),
          Text(place.area, style: PorcelainText.sub.copyWith(color: c.muted)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Capsule(
                live: !closed,
                text: closed ? HlWords.closed : HlWords.open,
                fill: closed ? c.lilac : c.mint,
                ink: closed ? c.lilacDeep : c.mintDeep,
              ),
              if (!closed) Text(HlWords.inToday(doctors), style: PorcelainText.label.copyWith(color: c.ink)),
            ],
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: lock,
      builder: (context, child) => CustomPaint(
        foregroundPainter: _Corners(t: Curves.easeOutCubic.transform(lock.value), colour: c.ink),
        child: child,
      ),
      child: Padding(padding: const EdgeInsets.all(8), child: card),
    );
  }
}

/// Four ink corners, like a camera's viewfinder, gliding in from wide of the card to sit just outside it.
class _Corners extends CustomPainter {
  _Corners({required this.t, required this.colour});

  final double t;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final out = 26 * (1 - t);
    final r = Rect.fromLTRB(-out, -out, size.width + out, size.height + out);
    const arm = 22.0;
    final pen = Paint()
      ..color = colour.withValues(alpha: .25 + .55 * t)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final (o, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      final path = Path()
        ..moveTo(o.dx, o.dy + dy * arm)
        ..lineTo(o.dx, o.dy + dy * 8)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * 8, o.dy)
        ..lineTo(o.dx + dx * arm, o.dy);
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.t != t || old.colour != colour;
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.live, required this.text, required this.fill, required this.ink});

  final bool live;
  final String text;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
    decoration: ShapeDecoration(shape: const StadiumBorder(), color: fill),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (live) ...[const LiveDot(), const SizedBox(width: 7)],
        Flexible(
          child: Text(
            text,
            style: PorcelainText.label.copyWith(color: ink, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// One doctor on the board: who, what kind, the fee, the wait as a range, and the queue as dots.
class _DeskRow extends StatelessWidget {
  const _DeskRow({required this.desk, required this.picked, required this.onTap});

  final _Desk desk;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final sky = PorcelainKind.visit.palette(c);
    final w = desk.wait;
    final waitWords = w == null ? HlWords.noWait : HlWords.wait(w.$1, w.$2);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final waitText = AnimatedSwitcher(
      duration: PorcelainTimes.glide,
      child: Text(
        waitWords,
        key: ValueKey(waitWords),
        style: PorcelainText.row.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
    final aheadText = Text(HlWords.ahead(desk.ahead), style: PorcelainText.label.copyWith(color: c.muted));
    return Semantics(
      button: true,
      selected: picked,
      label: '${desk.name}, ${desk.kind}, ${desk.fee}. Wait $waitWords, ${HlWords.ahead(desk.ahead)}.',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PorcelainTimes.quick,
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: ShapeDecoration(
            color: picked ? sky.fill : c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PorcelainRadius.card),
              side: BorderSide(color: picked ? sky.deep : c.hairline, width: picked ? 1.6 : 1),
            ),
            shadows: p.shadows.floatCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Initial(desk.name.replaceFirst('Dr ', ''), size: 40, kind: PorcelainKind.visit),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(desk.name, style: PorcelainText.row.copyWith(color: c.ink)),
                        Text('${desk.kind} · ${desk.fee}', style: PorcelainText.label.copyWith(color: c.muted)),
                        // Large text: the wait under the name, so the name never breaks beside it.
                        if (big) ...[const SizedBox(height: 6), waitText, aheadText],
                      ],
                    ),
                  ),
                  if (!big) ...[
                    const SizedBox(width: 10),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [waitText, aheadText]),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 50),
                child: _Queue(seen: desk.seen, ahead: desk.ahead, picked: picked),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The queue as a row of dots: the last few seen (small ink), the one in the room now (the Now dot), the people
/// ahead (hollow), and where you would join (a dashed ring) once you've picked this doctor. A step to the left each
/// time the desk calls someone in.
class _Queue extends StatelessWidget {
  const _Queue({required this.seen, required this.ahead, required this.picked});

  final int seen;
  final int ahead;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const step = 18.0;
    final shown = math.min(ahead, 7);
    Widget dot(Color fill, {Color? ring, double size = 7}) => SizedBox.square(
      dimension: step,
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: ring == null ? null : Border.all(color: ring, width: 1.4),
          ),
        ),
      ),
    );
    final transparent = c.card.withValues(alpha: 0);
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: PorcelainTimes.glide,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(.06, 0), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: Row(
          key: ValueKey('$seen:$ahead'),
          children: [
            for (var i = 0; i < 3; i++) dot(c.ink.withValues(alpha: .18 + .12 * i), size: 7),
            const SizedBox.square(
              dimension: step,
              child: Center(child: NowDot()),
            ),
            for (var i = 0; i < shown; i++) dot(transparent, ring: c.hairlineStrong, size: 8),
            if (ahead > shown)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text('+${ahead - shown}', style: PorcelainText.caption.copyWith(color: c.muted)),
              ),
            if (picked) dot(transparent, ring: PorcelainKind.visit.palette(c).deep, size: 11),
          ],
        ),
      ),
    );
  }
}

/// G18-01: nobody's in today. When they are, the emergency desk that's always open, and 112.
class _Closed extends StatelessWidget {
  const _Closed({required this.onEmergency});

  final VoidCallback onEmergency;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RisoIcon(RisoGlyph.clock, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(HlWords.closedWhen, style: PorcelainText.row.copyWith(color: c.ink)),
                const SizedBox(height: 4),
                Text(HlWords.desk, style: PorcelainText.sub.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// G18-02: the poster's old address, and where the hospital is now.
class _Moved extends StatelessWidget {
  const _Moved({required this.onDirections});

  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RisoIcon(RisoGlyph.pin, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(HlWords.moved, style: PorcelainText.row.copyWith(color: c.ink)),
                const SizedBox(height: 4),
                Text(HlWords.movedLine, style: PorcelainText.sub.copyWith(color: c.muted)),
                const SizedBox(height: 6),
                TextLink(label: HlWords.directions, onPressed: onDirections),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
