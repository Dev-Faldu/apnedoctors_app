// I have a token already (G19; plan/deep/01-getting-in.md G19, Porcelain 6a). You're standing at the hospital with
// the paper slip the desk gave you, and the page is that slip. Its torn top edge, the hospital's name and TOKEN, and
// three round cells you type the number into, digit by digit, as if it were printing. Find my place reads it (a band
// of light passes over the slip) and asks the hospital's queue for a token given today to this phone's number. Yours:
// the digits turn mint, the keypad folds away and the slip's stub tears off and becomes your place, live: the doctor,
// now seeing, the queue as beads on a thread with you on it, how many ahead and about how long. It moves while you look.
// Tomorrow's token is shown for tomorrow (G19-02). A token the desk gave without a number gets a code to show at the
// desk (G19-01). A token linked to another phone shows nothing about it: ask the desk (G19-03).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';
import '../sample.dart';

/// Which moment the atlas opens on.
enum TkAt { type, yours, tomorrow, claim, other }

/// What the hospital's queue says about a token typed at its desk.
enum TkFound { yours, tomorrow, claim, other, none }

abstract final class TkWords {
  static const hospital = 'Shalby Hospital · SG Highway';
  static const slipHead = 'SHALBY HOSPITAL · OPD';
  static const today = '16 DEC';
  static const token = 'TOKEN';
  static const title = 'Your token number';
  static const line = 'The number on the slip from the desk.';
  static const matchedTo = 'Matched with tokens given today to';
  static const find = 'Find my place';
  static const typeFirst = 'Type the number on your slip first.';
  static String none(String n) => 'No token $n today at Shalby. Check the slip, or ask the desk.';
  static const delete = 'Delete';

  // Yours.
  static const yoursTitle = 'Found it. You’re in line.';
  static const yoursLine = 'It’s at the top of your Today now.';
  static const doctorSub = 'General medicine · Room 4';
  static String nowSeeing(int n) => 'Now seeing token $n';
  static String ahead(int n) => switch (n) {
    0 => 'You’re next',
    1 => '1 ahead of you',
    _ => '$n ahead of you',
  };
  static String about(int lo, int hi) => 'about $lo–$hi min';
  static const showPlace = 'Show my place in line';
  static const you = 'You';
  static const whileYouWait = 'While you wait, tell the doctor why you came';
  static const whileYouWaitSub = 'In your own words, so nothing’s forgotten in the room.';

  // G19-02.
  static const tomorrowTitle = 'Found it, for tomorrow';
  static const tomorrowLine = 'It’s on your Today for tomorrow.';
  static const tomorrowHead = 'TOMORROW · THU 17 DEC';
  static const tomorrowTime = 'Token time 10:45 · be there by 10:30';
  static const goesLive = 'Your place goes live when the desk opens at 9 am.';
  static const done = 'Done';

  // G19-01.
  static const claimTitle = 'Show this screen at the desk';
  static const claimLine =
      'The desk didn’t take a number with this token. They type this code in, and your place shows '
      'here.';
  static const claimHead = 'FOR THE DESK';
  static const claimCode = 'K7RM';
  static const waiting = 'Waiting for the desk';
  static const todayOnly = 'Works today only.';

  // G19-03.
  static const otherTitle = 'Ask the desk';
  static const otherLine = 'This token is linked to another phone. Ask the desk.';
  static const linked = 'Linked to another phone';
  static const nothingShown = 'Nothing about it shows on this phone.';
  static const another = 'Type another number';
}

/// The sample desk: what Shalby's queue says about a token typed today. The real one asks the place's server with this
/// phone's number, and nothing about another person's token ever comes back.
TkFound sampleDesk(int token) => switch (token) {
  14 => TkFound.yours,
  22 => TkFound.tomorrow,
  7 => TkFound.claim,
  9 => TkFound.other,
  _ => TkFound.none,
};

class HaveToken extends StatefulWidget {
  const HaveToken({super.key, this.at = TkAt.type});

  final TkAt at;

  @override
  State<HaveToken> createState() => _HaveTokenState();
}

class _HaveTokenState extends State<HaveToken> with TickerProviderStateMixin {
  static const _mine = 14;
  static const _perVisit = 8;
  static const _cells = 3;

  late var _digits = switch (widget.at) {
    TkAt.type => '',
    TkAt.yours => '14',
    TkAt.tomorrow => '22',
    TkAt.claim => '7',
    TkAt.other => '9',
  };

  TkFound? _found;
  var _checking = false;
  var _asked = false;
  String? _miss;

  /// The token in the room now.
  var _now = 11;

  /// The band of light reading the slip.
  late final _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  /// The stub tearing off to become your place.
  late final _tear = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// Nothing typed, or no such token: the slip gives a small shake.
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  /// The caret in the next empty cell.
  late final _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  Timer? _queue;
  Timer? _land;
  var _primed = false;
  var _motion = true;

  @override
  void initState() {
    super.initState();
    if (widget.at != TkAt.type) _found = sampleDesk(int.parse(_digits));
    if (_found == TkFound.yours) _startQueue();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    if (_motion) {
      if (!_caret.isAnimating) _caret.repeat();
    } else {
      _caret.stop();
    }
    if (!_primed) {
      _primed = true;
      if (_tears(_found)) {
        _motion ? _tear.forward() : _tear.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _queue?.cancel();
    _land?.cancel();
    _scan.dispose();
    _tear.dispose();
    _shake.dispose();
    _caret.dispose();
    super.dispose();
  }

  static bool _tears(TkFound? f) => f == TkFound.yours || f == TkFound.tomorrow;

  int get _ahead => math.max(0, _mine - _now - 1);

  void _startQueue() {
    _queue?.cancel();
    // The desk calls the next token in now and then; it stops when you're next.
    _queue = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted) return;
      if (_ahead == 0) {
        _queue?.cancel();
        return;
      }
      setState(() => _now++);
    });
  }

  void _key(String k) {
    if (_found != null || _checking) return;
    if (k != 'del' && _digits.length >= _cells) return;
    // A slip printed 014 is token 14: a leading zero is never part of the number.
    if (k == '0' && _digits.isEmpty) return;
    setState(() {
      _miss = null;
      _asked = false;
      if (k == 'del') {
        if (_digits.isNotEmpty) _digits = _digits.substring(0, _digits.length - 1);
      } else {
        _digits += k;
      }
    });
  }

  void _find() {
    if (_checking || _found != null) return;
    if (_digits.isEmpty) {
      setState(() => _asked = true);
      if (_motion) _shake.forward(from: 0);
      return;
    }
    setState(() {
      _checking = true;
      _miss = null;
    });
    final n = int.parse(_digits);
    void land() {
      if (!mounted) return;
      final f = sampleDesk(n);
      setState(() {
        _checking = false;
        if (f == TkFound.none) {
          _miss = '$n';
        } else {
          _found = f;
        }
      });
      if (f == TkFound.none) {
        if (_motion) _shake.forward(from: 0);
        return;
      }
      HapticFeedback.lightImpact();
      if (_tears(f)) _motion ? _tear.forward(from: 0) : _tear.value = 1;
      if (f == TkFound.yours) _startQueue();
    }

    if (_motion) {
      unawaited(_scan.forward(from: 0).then((_) => land()));
    } else {
      _land = Timer(const Duration(milliseconds: 600), land);
    }
  }

  void _again() {
    _queue?.cancel();
    _tear.value = 0;
    setState(() {
      _found = null;
      _digits = '';
      _miss = null;
      _asked = false;
      _now = 11;
    });
  }

  (int, int)? get _wait {
    if (_ahead == 0) return null;
    int five(double m) => math.max(5, (m / 5).round() * 5);
    final m = _ahead * _perVisit;
    return (five(m * .75), five(m * 1.25));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final short = mq.size.height < 700;
    final top = math.max(mq.padding.top, 16.0) + 4;
    final found = _found;

    final (title, line) = switch (found) {
      TkFound.yours => (TkWords.yoursTitle, TkWords.yoursLine),
      TkFound.tomorrow => (TkWords.tomorrowTitle, TkWords.tomorrowLine),
      TkFound.claim => (TkWords.claimTitle, TkWords.claimLine),
      TkFound.other => (TkWords.otherTitle, TkWords.otherLine),
      _ => (
        TkWords.title,
        _miss != null
            ? TkWords.none(_miss!)
            : _asked
            ? TkWords.typeFirst
            : TkWords.line,
      ),
    };
    final warn = found == null && (_miss != null || _asked);

    final action = switch (found) {
      TkFound.yours => dock(TkWords.showPlace, () => to(context, 'V6')),
      TkFound.tomorrow => dock(TkWords.done, () => to(context, 'TODAY')),
      TkFound.claim || TkFound.other => CapsuleButton(
        label: TkWords.another,
        onPressed: _again,
        tone: CapsuleTone.white,
        large: true,
        expand: true,
      ),
      _ => CapsuleButton(label: TkWords.find, onPressed: _find, busy: _checking, large: true, expand: true),
    };

    final page = <Widget>[
      Entrance(
        index: 0,
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            BackCircle(onPressed: () => back(context)),
            const _Chip(),
          ],
        ),
      ),
      SizedBox(height: short ? 12 : 24),
      Entrance(
        index: 1,
        child: _Swap(
          child: Column(
            key: ValueKey(title),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: PorcelainText.greeting.copyWith(color: c.ink, fontSize: short ? 28 : 34),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        child: AnimatedSwitcher(
          duration: PorcelainTimes.quick,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
          child: Text(
            line,
            key: ValueKey(line),
            style: PorcelainText.body.copyWith(
              color: warn ? c.ink : c.muted,
              fontWeight: warn ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
      SizedBox(height: short ? 12 : 26),
      Entrance(
        index: 2,
        child: AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(offset: Offset(_nudge(_shake.value), 0), child: child),
          child: _Slip(
            digits: _digits,
            found: found,
            miss: _miss != null,
            scan: _scan,
            tear: _tear,
            caret: _caret,
            checking: _checking,
            compact: short && !big,
            stub: _stub(context),
          ),
        ),
      ),
      AnimatedSize(
        duration: PorcelainTimes.glide,
        curve: Curves.easeInOutCubic,
        alignment: Alignment.topCenter,
        child: found == null
            ? Padding(
                padding: EdgeInsets.only(top: short ? 8 : 22),
                child: Entrance(
                  index: 3,
                  child: _Keypad(onKey: _key, keyHeight: big ? 64 : (short ? 44 : 60)),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
      // While you wait: the one useful next step, written for the doctor before you go in.
      if (found == TkFound.yours) ...[
        const SizedBox(height: 22),
        Entrance(
          index: 3,
          child: ListCard(
            children: [
              kindRow(
                TkWords.whileYouWait,
                sub: TkWords.whileYouWaitSub,
                glyph: RisoGlyph.chat,
                kind: PorcelainKind.now,
                onTap: () => to(context, 'PVQ'),
              ),
            ],
          ),
        ),
      ],
      if (big) ...[const SizedBox(height: 24), action],
    ];

    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                PorcelainSpace.s5,
                top,
                PorcelainSpace.s5,
                big ? math.max(mq.padding.bottom, 16) + 8 : 16,
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: page),
            ),
          ),
          if (!big)
            Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, math.max(mq.padding.bottom, 12)),
              child: Entrance(index: 4, child: action),
            ),
        ],
      ),
    );
  }

  /// What the slip's stub says, before and after.
  Widget _stub(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final doctor = Sample.doctors.first.name;
    return switch (_found) {
      TkFound.yours => _Live(key: const ValueKey('yours'), doctor: doctor, now: _now, ahead: _ahead, wait: _wait),
      TkFound.tomorrow => Column(
        key: const ValueKey('tomorrow'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Head(TkWords.tomorrowHead, color: PorcelainKind.later.palette(c).deep),
          const SizedBox(height: 12),
          _Doctor(name: doctor, kind: PorcelainKind.later),
          const SizedBox(height: 14),
          Text(TkWords.tomorrowTime, style: PorcelainText.row.copyWith(color: c.ink)),
          const SizedBox(height: 4),
          Text(TkWords.goesLive, style: PorcelainText.sub.copyWith(color: c.muted)),
        ],
      ),
      TkFound.claim => Column(
        key: const ValueKey('claim'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Head(TkWords.claimHead, color: PorcelainKind.visit.palette(c).deep),
          const SizedBox(height: 12),
          const _ClaimCode(TkWords.claimCode),
          const SizedBox(height: 14),
          Row(
            children: [
              BreathingDots(color: c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(TkWords.waiting, style: PorcelainText.row.copyWith(color: c.ink)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(TkWords.todayOnly, style: PorcelainText.sub.copyWith(color: c.muted)),
        ],
      ),
      TkFound.other => Row(
        key: const ValueKey('other'),
        children: [
          RisoIcon(RisoGlyph.lock, size: 26, color: c.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(TkWords.linked, style: PorcelainText.row.copyWith(color: c.ink)),
                const SizedBox(height: 2),
                Text(TkWords.nothingShown, style: PorcelainText.sub.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
      _ => Row(
        key: const ValueKey('type'),
        children: [
          RisoIcon(RisoGlyph.mobile, size: 22, color: c.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(TkWords.matchedTo, style: PorcelainText.label.copyWith(color: c.muted)),
                Text(
                  Sample.phone,
                  style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    };
  }

  /// The shake: a quick left, right, left and home.
  static double _nudge(double t) {
    const xs = [0.0, -7.0, 6.0, -3.0, 0.0];
    final p = t * 4;
    final i = math.min(3, p.floor());
    final f = Curves.easeInOut.transform(p - i);
    return xs[i] + (xs[i + 1] - xs[i]) * f;
  }
}

/// The hospital the poster or its code named, as a chip beside Back.
class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: ShapeDecoration(color: c.card, shape: const StadiumBorder(), shadows: p.shadows.floatChrome),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(RisoGlyph.pin, size: 20, color: c.ink),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              TkWords.hospital,
              style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// The paper slip: the torn top with the hospital and the token cells, and the stub under its perforation.
class _Slip extends StatelessWidget {
  const _Slip({
    required this.digits,
    required this.found,
    required this.miss,
    required this.scan,
    required this.tear,
    required this.caret,
    required this.checking,
    required this.compact,
    required this.stub,
  });

  final bool compact;
  final String digits;
  final TkFound? found;
  final bool miss;
  final Animation<double> scan;
  final Animation<double> tear;
  final Animation<double> caret;
  final bool checking;
  final Widget stub;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final topShape = _SlipTop(edge: c.hairline);
    final stubShape = _SlipStub(edge: c.hairline);
    return AnimatedBuilder(
      animation: Listenable.merge([scan, tear]),
      builder: (context, _) {
        final t = Curves.easeOutBack.transform(tear.value.clamp(0.0, 1.0));
        final e = Curves.easeOutCubic.transform(tear.value.clamp(0.0, 1.0));
        return Transform.rotate(
          angle: -0.018 * (1 - e),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(color: c.card, shape: topShape, shadows: p.shadows.floatHero),
                child: ClipPath(
                  clipper: ShapeBorderClipper(shape: topShape),
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(20, compact ? 18 : 24, 20, compact ? 14 : 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    TkWords.slipHead,
                                    style: PorcelainText.caption.copyWith(
                                      color: c.muted,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                                Text(
                                  TkWords.today,
                                  style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: 1),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 8 : 14),
                            Center(
                              child: Text(
                                TkWords.token,
                                style: PorcelainText.caption.copyWith(
                                  color: c.muted,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _Cells(
                              digits: digits,
                              found: found,
                              miss: miss,
                              caret: caret,
                              checking: checking,
                              most: compact ? 56 : 72,
                            ),
                          ],
                        ),
                      ),
                      // The band of light reading the slip.
                      if (scan.value > 0 && scan.value < 1)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Align(
                              alignment: Alignment(0, -1.6 + 3.2 * Curves.easeInOut.transform(scan.value)),
                              child: Container(
                                height: 46,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      c.sky.withValues(alpha: 0),
                                      c.sky.withValues(alpha: .85),
                                      c.sky.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // The tear: the stub drops away and turns a little, now yours.
              SizedBox(height: 12 * e),
              Transform.rotate(
                angle: 0.026 * t,
                alignment: Alignment.topLeft,
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: c.card, shape: stubShape, shadows: p.shadows.floatCard),
                  child: CustomPaint(
                    painter: _Perforation(color: c.hairlineStrong),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, compact ? 14 : 20, 20, compact ? 14 : 20),
                      child: AnimatedSize(
                        duration: PorcelainTimes.glide,
                        curve: Curves.easeInOutCubic,
                        alignment: Alignment.topCenter,
                        child: _Swap(child: stub),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Three round cells. Digits print in from the top; the next empty one holds the caret. Once the desk answers, the
/// cells take its colour and the empty ones close up, so the token reads as one number.
class _Cells extends StatelessWidget {
  const _Cells({
    required this.digits,
    required this.found,
    required this.miss,
    required this.caret,
    required this.checking,
    required this.most,
  });

  final String digits;
  final TkFound? found;
  final bool miss;
  final Animation<double> caret;
  final bool checking;

  /// The largest a cell grows.
  final double most;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final (fill, ring, ink) = switch (found) {
      TkFound.yours => (c.mint, c.mint, c.mintDeep),
      TkFound.tomorrow => (c.lilac, c.lilac, c.lilacDeep),
      TkFound.claim => (c.sky, c.sky, c.skyDeep),
      TkFound.other => (c.stack1, c.hairline, c.muted),
      _ => (c.card, miss ? c.errorDeep : c.hairlineStrong, miss ? c.errorDeep : c.ink),
    };
    return Semantics(
      label: digits.isEmpty ? 'Token number, empty' : 'Token number ${digits.split('').join(' ')}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final d = math.min(most, (box.maxWidth - 36) / 3);
            final cells = <Widget>[];
            for (var k = 0; k < 3; k++) {
              final has = k < digits.length;
              final current = !has && k == digits.length && found == null && !checking;
              final gone = !has && found != null;
              cells.add(
                AnimatedContainer(
                  duration: PorcelainTimes.glide,
                  curve: Curves.easeInOutCubic,
                  width: gone ? 0 : d,
                  height: d,
                  margin: EdgeInsets.symmetric(horizontal: gone ? 0 : 6),
                  decoration: ShapeDecoration(
                    color: has ? fill : (current ? c.card : c.stack1),
                    shape: CircleBorder(
                      side: BorderSide(
                        color: current ? c.ink : (has ? ring : c.hairline),
                        width: current || (miss && has) ? 2 : 1,
                      ),
                    ),
                    shadows: current ? p.shadows.floatCard : null,
                  ),
                  alignment: Alignment.center,
                  child: has
                      ? _Print(key: ValueKey('$k${digits[k]}'), digit: digits[k], color: ink, size: d * .48)
                      : current
                      ? AnimatedBuilder(
                          animation: caret,
                          builder: (context, _) => Opacity(
                            opacity: caret.value < .5 ? 1 : 0,
                            child: Container(
                              width: 2,
                              height: d * .36,
                              decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(1)),
                            ),
                          ),
                        )
                      : null,
                ),
              );
            }
            return Row(mainAxisAlignment: MainAxisAlignment.center, children: cells);
          },
        ),
      ),
    );
  }
}

/// A digit printing onto the slip, top to bottom.
class _Print extends StatelessWidget {
  const _Print({super.key, required this.digit, required this.color, required this.size});

  final String digit;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        digit,
        style: PorcelainText.display.copyWith(
          color: color,
          fontSize: size,
          letterSpacing: 0,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    if (!porcelainMotion(context)) return text;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, v, child) => ClipRect(
        child: Align(alignment: Alignment.topCenter, heightFactor: v, child: child),
      ),
      child: text,
    );
  }
}

/// The keypad, drawn in Porcelain: plain digits floating on white, a soft press, and Delete.
class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey, required this.keyHeight});

  final ValueChanged<String> onKey;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget key(String k) {
      final del = k == 'del';
      return Expanded(
        child: Pressable(
          key: ValueKey('key-$k'),
          onTap: () => onKey(k),
          semanticLabel: del ? TkWords.delete : k,
          child: SizedBox(
            height: keyHeight,
            child: Center(
              child: del
                  ? CustomPaint(
                      size: const Size(30, 22),
                      painter: _Backspace(color: c.ink),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        k,
                        style: PorcelainText.greeting.copyWith(
                          color: c.ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      );
    }

    Widget row(List<String?> keys) =>
        Row(children: [for (final k in keys) k == null ? const Expanded(child: SizedBox()) : key(k)]);
    return Column(
      children: [
        row(['1', '2', '3']),
        row(['4', '5', '6']),
        row(['7', '8', '9']),
        row([null, '0', 'del']),
      ],
    );
  }
}

/// Your place, live, on the torn-off stub.
class _Live extends StatelessWidget {
  const _Live({super.key, required this.doctor, required this.now, required this.ahead, required this.wait});

  final String doctor;
  final int now;
  final int ahead;
  final (int, int)? wait;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final w = wait;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Doctor(name: doctor, kind: PorcelainKind.visit),
        const SizedBox(height: 16),
        Row(
          children: [
            const LiveDot(),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedSwitcher(
                duration: PorcelainTimes.quick,
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                child: Text(
                  TkWords.nowSeeing(now),
                  key: ValueKey(now),
                  style: PorcelainText.label.copyWith(color: c.muted),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Thread(ahead: ahead),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: PorcelainTimes.quick,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
          child: Wrap(
            key: ValueKey(ahead),
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(TkWords.ahead(ahead), style: PorcelainText.headline.copyWith(color: c.ink)),
              if (w != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(TkWords.about(w.$1, w.$2), style: PorcelainText.sub.copyWith(color: c.muted)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The queue as beads on a thread: two seen, the one in the room (the Now dot), those ahead, and you in mint.
class _Thread extends StatelessWidget {
  const _Thread({required this.ahead});

  final int ahead;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const step = 26.0;
    Widget bead(Color fill, {Color? ring, double size = 9}) => SizedBox.square(
      dimension: step,
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: ring == null ? null : Border.all(color: ring, width: 1.6),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        height: step,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned(
              left: step / 2,
              right: 0,
              top: step / 2 - .5,
              child: Container(height: 1, color: c.hairline),
            ),
            AnimatedSwitcher(
              duration: PorcelainTimes.glide,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(.05, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: Row(
                key: ValueKey(ahead),
                children: [
                  bead(c.ink.withValues(alpha: .18)),
                  bead(c.ink.withValues(alpha: .32)),
                  const SizedBox.square(
                    dimension: step,
                    child: Center(child: NowDot()),
                  ),
                  for (var i = 0; i < ahead; i++) bead(c.card, ring: c.hairlineStrong),
                  bead(c.mint, ring: c.mintDeep, size: 16),
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Text(
                      TkWords.you,
                      style: PorcelainText.caption.copyWith(color: c.mintDeep, fontWeight: FontWeight.w700),
                    ),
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

/// The doctor on the stub: their initial, name, kind and room.
class _Doctor extends StatelessWidget {
  const _Doctor({required this.name, required this.kind});

  final String name;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Row(
      children: [
        Initial(name, kind: kind, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: PorcelainText.row.copyWith(color: c.ink)),
              Text(TkWords.doctorSub, style: PorcelainText.sub.copyWith(color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

/// A small spaced heading printed on the stub.
class _Head extends StatelessWidget {
  const _Head(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: PorcelainText.caption.copyWith(color: color, fontWeight: FontWeight.w700, letterSpacing: 1.2),
  );
}

/// G19-01: the code the desk types, big enough to read across the counter.
class _ClaimCode extends StatelessWidget {
  const _ClaimCode(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.visit.palette(c);
    return Semantics(
      label: 'Code ${code.split('').join(' ')}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < code.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(16)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      code[i],
                      style: PorcelainText.greeting.copyWith(color: pal.deep, fontSize: 30, letterSpacing: 0),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One line of words giving way to the next: the old fades out, then the new fades in.
class _Swap extends StatelessWidget {
  const _Swap({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: PorcelainTimes.glide,
    reverseDuration: PorcelainTimes.quick,
    switchInCurve: const Interval(.4, 1, curve: Curves.easeOut),
    switchOutCurve: Curves.easeIn,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
    child: child,
  );
}

/// The slip's top: torn from the printer along its top edge, and notched where the perforation runs.
class _SlipTop extends ShapeBorder {
  const _SlipTop({required this.edge});

  final Color edge;

  static const tooth = 14.0;
  static const depth = 7.0;
  static const notch = 9.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final path = Path()..moveTo(r.left, r.top + depth);
    final n = math.max(1, (r.width / tooth).round());
    final w = r.width / n;
    for (var i = 0; i < n; i++) {
      final x = r.left + i * w;
      path
        ..lineTo(x + w / 2, r.top)
        ..lineTo(x + w, r.top + depth);
    }
    return path
      ..lineTo(r.right, r.bottom - notch)
      ..arcToPoint(Offset(r.right - notch, r.bottom), radius: const Radius.circular(notch), clockwise: false)
      ..lineTo(r.left + notch, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - notch), radius: const Radius.circular(notch), clockwise: false)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(
      getOuterPath(rect),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// The stub: notched at the perforation, rounded at its foot.
class _SlipStub extends ShapeBorder {
  const _SlipStub({required this.edge});

  final Color edge;

  static const notch = _SlipTop.notch;
  static const round = 20.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) => Path()
    ..moveTo(r.left + notch, r.top)
    ..lineTo(r.right - notch, r.top)
    ..arcToPoint(Offset(r.right, r.top + notch), radius: const Radius.circular(notch), clockwise: false)
    ..lineTo(r.right, r.bottom - round)
    ..arcToPoint(Offset(r.right - round, r.bottom), radius: const Radius.circular(round))
    ..lineTo(r.left + round, r.bottom)
    ..arcToPoint(Offset(r.left, r.bottom - round), radius: const Radius.circular(round))
    ..lineTo(r.left, r.top + notch)
    ..arcToPoint(Offset(r.left + notch, r.top), radius: const Radius.circular(notch), clockwise: false)
    ..close();

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(
      getOuterPath(rect),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// The dotted tear line along the stub's top.
class _Perforation extends CustomPainter {
  const _Perforation({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const inset = _SlipTop.notch + 8;
    for (var x = inset; x < size.width - inset; x += 9) {
      canvas.drawCircle(Offset(x, 0.5), 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation old) => old.color != color;
}

/// Delete on the keypad: a tag pointing left with a cross in it, so it never reads as Back.
class _Backspace extends CustomPainter {
  const _Backspace({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final tag = RRect.fromLTRBR(w * .3, 1, w - 1, h - 1, const Radius.circular(4));
    final path = Path()
      ..moveTo(1, h / 2)
      ..lineTo(w * .3, 1)
      ..lineTo(tag.right - 4, 1)
      ..quadraticBezierTo(tag.right, 1, tag.right, 5)
      ..lineTo(tag.right, h - 5)
      ..quadraticBezierTo(tag.right, h - 1, tag.right - 4, h - 1)
      ..lineTo(w * .3, h - 1)
      ..close();
    canvas.drawPath(path, line);
    final cx = w * .62;
    final cy = h / 2;
    const k = 4.2;
    canvas
      ..drawLine(Offset(cx - k, cy - k), Offset(cx + k, cy + k), line)
      ..drawLine(Offset(cx + k, cy - k), Offset(cx - k, cy + k), line);
  }

  @override
  bool shouldRepaint(_Backspace old) => old.color != color;
}
