import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/motion/keyframes.dart';
import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/widgets.dart';
import '../../shared/widgets/living_a.dart';
import 'doctors_online.dart';

/// Words on Welcome (board WelcomeD, "Welcome, blended").
abstract final class PzWelcomeCopy {
  static const line1 = 'Health that';
  static const line2 = 'feels like';
  static const words = ['home.', 'a deep breath.', 'your people.', 'Ba’s chai.', 'you.'];
  static const sub = 'Care for you and everyone you love.';
  static const getStarted = 'Get started';
  static const signIn = 'I already have an account';
  static const partnerAsk = 'Doctor or partner?';
  static const partnerJoin = 'Join here';
  static const termsLead = 'By continuing you agree to our ';
  static const terms = 'Terms';
  static const and = ' and ';
  static const privacy = 'Privacy Policy';
  static String online(int n) => n == 1 ? '1 doctor online now' : '$n doctors online now';
}

/// How Welcome arrives.
enum PzWelcomeStart {
  /// First open ever (OP1 → OP2): the a on its white disc among soft rings, then it glides up into the lockup and
  /// Welcome builds around it (board WelcomeD, 5.6 s; the glass sheet rises last).
  full,

  /// Opened before: the lockup is already in place; the objects, the headline and the sheet rise (about 2.7 s).
  returning,

  /// Reduced motion: the settled frame, nothing moves (EC-LAUNCH-07, GI-62).
  settled,
}

/// OP2 · Welcome, in Porcelain: porcelain objects floating on white, "Health that feels like home." with the last
/// words rolling, and the one glass sheet in the app holding Get started and I already have an account.
class PzWelcome extends StatefulWidget {
  const PzWelcome({
    super.key,
    this.start = PzWelcomeStart.full,
    this.doctorsOnline,
    this.onGetStarted,
    this.onSignIn,
    this.onForDoctors,
    this.onTerms,
    this.onPrivacy,
    this.onSettled,
  });

  final PzWelcomeStart start;

  /// Verified doctors online now; the capsule is hidden at zero or unknown (never a made-up number).
  final DoctorsOnline? doctorsOnline;
  final VoidCallback? onGetStarted;
  final VoidCallback? onSignIn;
  final VoidCallback? onForDoctors;
  final VoidCallback? onTerms;
  final VoidCallback? onPrivacy;

  /// Welcome is fully on screen (the first open counts as opened, GI-01).
  final VoidCallback? onSettled;

  /// How wide the a itself is on the native splash (OP0) and in Welcome's disc (the board's 86 px svg box, the a
  /// 125/140 of it), its bounds centred on the screen: Welcome's first frame starts there. `tool/brand/brand_png.js`
  /// draws the splash at this width.
  static const splashA = 86 * 125 / 140;

  @override
  State<PzWelcome> createState() => _PzWelcomeState();
}

/// The board's clock. Times in seconds from the first frame of the first open.
abstract final class _T {
  static const disc = CssAnim(3.5, curve: Cubic(.3, .7, .2, 1));
  static const rings = CssAnim(3.4, curve: cssLinear);
  static const aIn = CssAnim(.6, curve: Cubic(.2, .8, .2, 1));
  static const glide = CssAnim(.85, delay: 2.8, curve: Cubic(.65, 0, .25, 1));

  /// Opened before: from the splash's place straight into the lockup, as the clock starts.
  static const glideBack = CssAnim(.85, delay: returningFrom, curve: Cubic(.65, 0, .25, 1));
  static const word = CssAnim(.8, delay: 3.45, curve: Cubic(.65, 0, .25, 1));
  static const top = CssAnim(.6, delay: 3.6);
  static const pushUp = CssAnim(.9, delay: 4.7, curve: Cubic(.2, .9, .25, 1));
  static const under = CssAnim(1, delay: 4.65, curve: Cubic(.2, .9, .25, 1));
  static const sheet = CssAnim(.9, delay: 4.7, curve: Cubic(.2, .9, .25, 1));
  static const settled = 5.8;

  /// The rolling word starts here and moves every 2.6 s.
  static const rollFrom = 5.2;
  static const rollEvery = 2.6;

  /// Opened before: the clock starts here, with the a already in the lockup.
  static const returningFrom = 2.9;

  static CssAnim pop(int i) => CssAnim(.9, delay: 3.2 + .1 * i, curve: const Cubic(.2, .8, .2, 1));
  static CssAnim line(int i) => CssAnim(.7, delay: 3.7 + .15 * i, curve: const Cubic(.2, .8, .2, 1));

  static final discFrames = Keyframes(
    dim: 2,
    offsets: const [0, .12, .78, 1],
    values: const [0, .8, 1, 1, 1, 1, 0, .35],
    curves: const [null, null, null, null],
  );
  static final ringsFrames = Keyframes.of(const [(0, 1), (.8, 1), (1, 0)]);
}

class _PzWelcomeState extends State<PzWelcome> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _t = ValueNotifier<double>(0);
  final _sheetH = ValueNotifier<double>(262);
  late final _terms = TapGestureRecognizer()..onTap = () => widget.onTerms?.call();
  late final _privacy = TapGestureRecognizer()..onTap = () => widget.onPrivacy?.call();
  bool _told = false;

  /// How it arrived; kept, so the first open counting as opened (and the gate rebuilding) never restarts it.
  late final PzWelcomeStart _start = widget.start;

  double get _from => switch (_start) {
    PzWelcomeStart.full => 0,
    PzWelcomeStart.returning => _T.returningFrom,
    PzWelcomeStart.settled => _T.settled + 60,
  };

  @override
  void initState() {
    super.initState();
    _t.value = _from;
    if (_start == PzWelcomeStart.settled) {
      _settle();
    } else {
      _ticker.start();
    }
  }

  void _tick(Duration e) {
    _t.value = _from + e.inMicroseconds / 1e6;
    if (_t.value >= _T.settled) _settle();
  }

  void _settle() {
    if (_told) return;
    _told = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => widget.onSettled?.call());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion switched on mid-way: jump to the settled frame.
    if (!porcelainMotion(context) && _ticker.isActive) {
      _ticker.stop();
      _t.value = _T.settled + 60;
      _settle();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    _sheetH.dispose();
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  bool get _full => _start == PzWelcomeStart.full;
  bool get _still => _start == PzWelcomeStart.settled || !porcelainMotion(context);

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final top = math.max(mq.padding.top, 20.0);
    return ColoredBox(
      color: c.surface,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final scale = math.min(1.0, w / 390);
          return ValueListenableBuilder<double>(
            valueListenable: _t,
            builder: (context, t, _) {
              final pushY = 110 * (1 - (_T.pushUp.lerp(t, 0, 1) ?? 1.0));
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // What floats under the glass: the sheet blurs it into colour.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 254 * scale,
                    child: Opacity(
                      opacity: (_T.under.lerp(t, 0, 1) ?? 1.0).clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, 90 * (1 - (_T.under.lerp(t, 0, 1) ?? 1.0))),
                        child: RepaintBoundary(
                          child: _UnderObjects(t: t, still: _still, scale: scale),
                        ),
                      ),
                    ),
                  ),
                  // The page: objects, the headline and its rolling word. Pushed up as the sheet rises.
                  Positioned.fill(
                    child: Transform.translate(
                      offset: Offset(0, pushY),
                      child: ValueListenableBuilder<double>(
                        valueListenable: _sheetH,
                        builder: (context, sheetH, _) => RepaintBoundary(
                          child: _Page(
                            t: t,
                            still: _still,
                            scale: scale,
                            top: top,
                            bottomSpace: sheetH,
                            doctorsOnline: widget.doctorsOnline,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // First open: the a's white disc and its rings, centred, before it glides into the lockup.
                  if (_full && !_still && t < 3.6) ..._intro(t, w, top),
                  // The lockup and the partner link, at the top.
                  Positioned(
                    left: 22,
                    top: top + 24,
                    child: RepaintBoundary(
                      child: _Lockup(t: t, full: !_still, onA: null),
                    ),
                  ),
                  Positioned(
                    right: 22,
                    top: top + 14,
                    child: Builder(
                      builder: (context) {
                        final o = _full && !_still ? (_T.top.lerp(t, 0, 1) ?? 1.0) : 1.0;
                        // not a door until it can be seen
                        return IgnorePointer(
                          ignoring: o < .5,
                          child: Opacity(
                            opacity: o,
                            child: _PartnerLink(onTap: widget.onForDoctors),
                          ),
                        );
                      },
                    ),
                  ),
                  // The a, flying from its disc to the lockup on the first open; sitting in the lockup after.
                  _flyingA(t, w, box.maxHeight, top),
                  // The glass sheet. Each part above and this one sit on their own layers: the clock redraws only
                  // what moves on a frame, never the whole page.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: FractionalTranslation(
                      translation: Offset(0, 1.05 * (1 - (_T.sheet.lerp(t, 0, 1) ?? 1.0))),
                      child: _MeasureHeight(
                        onHeight: (h) => _sheetH.value = h,
                        child: RepaintBoundary(
                          child: _GlassSheet(
                            t: t,
                            still: _still,
                            bottomInset: mq.padding.bottom,
                            onGetStarted: widget.onGetStarted,
                            onSignIn: widget.onSignIn,
                            terms: widget.onTerms == null ? null : _terms,
                            privacy: _privacy,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// The disc centre on the first open (board: 195, 360 on a 390 × 844 phone with a 47 px top inset).
  Offset _discCentre(double w, double top) => Offset(w / 2, top + 313);

  /// The a's place in the lockup (board: centre 35, 83.5).
  Offset _lockupCentre(double top) => Offset(22 + 13, top + 36.5);

  List<Widget> _intro(double t, double w, double top) {
    final c = _discCentre(w, top);
    final o = _T.disc.sample(t, _T.discFrames, 0) ?? 0;
    final s = _T.disc.sample(t, _T.discFrames, 1) ?? 1;
    final breathe = 1 + .045 * (.5 - .5 * math.cos(2 * math.pi * (t % 3) / 3));
    final ringsO = _T.rings.sample(t, _T.ringsFrames) ?? 0;
    return [
      Positioned(
        left: c.dx - 78,
        top: c.dy - 78,
        width: 156,
        height: 156,
        child: IgnorePointer(
          child: Opacity(
            opacity: ringsO.clamp(0, 1),
            child: CustomPaint(painter: _RingsPainter(t: t)),
          ),
        ),
      ),
      Positioned(
        left: c.dx - 78,
        top: c.dy - 78,
        width: 156,
        height: 156,
        child: IgnorePointer(
          child: Opacity(
            opacity: o.clamp(0, 1),
            child: Transform.scale(
              scale: s * breathe,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFFFFFFF),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Color(0x0F1C1C28), blurRadius: 1),
                    BoxShadow(color: Color(0x141C1C28), offset: Offset(0, 10), blurRadius: 25),
                    BoxShadow(color: Color(0x381C1C28), offset: Offset(0, 34), blurRadius: 60, spreadRadius: -20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// The board draws the a in an svg box (viewBox 168 66 140 124): [box] wide, the a itself 125/140 of that, its
  /// bounds' centre (1.5, 3) units right of and below the box's centre.
  static Offset _boundsCentre(Offset boxCentre, double box) => boxCentre + const Offset(1.5, 3) * (box / 140);

  Widget _flyingA(double t, double w, double screenH, double top) {
    // The a's box on the board is 86 wide at the disc and 26 in the lockup (scale .3023).
    const big = 86.0;
    var bounds = _boundsCentre(_lockupCentre(top), big * .3023);
    var box = big * .3023;
    if (!_still) {
      // It starts exactly where the native splash left it (OP0: its bounds centred on the screen, as big as in the
      // disc), so the hand-over has no blink. First open: it lifts into its disc as the disc appears, then glides
      // into the lockup. Opened before: it glides straight there.
      final splash = Offset(w / 2, screenH / 2);
      final disc = _boundsCentre(_discCentre(w, top), big);
      final from = _full ? Offset.lerp(splash, disc, _T.aIn.lerp(t, 0, 1) ?? 1.0)! : splash;
      final k = (_full ? _T.glide : _T.glideBack).lerp(t, 0, 1) ?? 0;
      box = ui.lerpDouble(big, big * .3023, k)!;
      bounds = Offset.lerp(from, _boundsCentre(_lockupCentre(top), big * .3023), k)!;
    }
    // LivingA is as wide as the a's bounds and stands at the bottom of its box, 16 units of room above for a hop:
    // its box is 125 × 122 units, the bounds' centre 69 units from its top.
    final aw = box * 125 / 140;
    final u = aw / 125;
    return Positioned(
      left: bounds.dx - aw / 2,
      top: bounds.dy - 69 * u,
      width: aw,
      height: 122 * u,
      child: IgnorePointer(
        child: LivingA(size: aw, semanticLabel: 'ApneDoctors'),
      ),
    );
  }
}

/// "pneDoctors" beside the a; on the first open the word wipes in once the a has landed.
class _Lockup extends StatelessWidget {
  const _Lockup({required this.t, required this.full, this.onA});

  final double t;
  final bool full;
  final VoidCallback? onA;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = full ? (_T.word.lerp(t, 0, 1) ?? 1.0) : 1.0;
    // The wordmark token is set for a 55 px a; here the a is 26 px, so the word is 19 px (board).
    final style = PorcelainText.wordmark.copyWith(
      fontSize: PorcelainText.wordmark.fontSize! * 19 / 40,
      height: 24 / 19,
      letterSpacing: -.6,
      color: c.ink,
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(left: 28),
        child: ClipRect(
          clipper: _WipeClipper(k),
          child: Text('pneDoctors', style: style, textScaler: TextScaler.noScaling),
        ),
      ),
    );
  }
}

class _WipeClipper extends CustomClipper<Rect> {
  _WipeClipper(this.k);
  final double k;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, -4, size.width * k, size.height + 8);
  @override
  bool shouldReclip(_WipeClipper old) => old.k != k;
}

/// "Doctor or partner? Join here", top right (lilac underline).
class _PartnerLink extends StatelessWidget {
  const _PartnerLink({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Join as a doctor or partner',
      // the label says it all; the two small lines aren't read again
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(PzWelcomeCopy.partnerAsk, style: PorcelainText.caption.copyWith(color: c.muted, fontSize: 12)),
                Text(
                  PzWelcomeCopy.partnerJoin,
                  style: PorcelainText.row.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontVariations: const [FontVariation('wght', 700)],
                    color: c.ink,
                    decoration: TextDecoration.underline,
                    decorationColor: c.lilacPrint,
                    decorationThickness: 3,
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

/// The page under the lockup: the floating objects, then the headline. Scrolls when text is large.
class _Page extends StatelessWidget {
  const _Page({
    required this.t,
    required this.still,
    required this.scale,
    required this.top,
    required this.bottomSpace,
    required this.doctorsOnline,
  });

  final double t;
  final bool still;
  final double scale;
  final double top;
  final double bottomSpace;
  final DoctorsOnline? doctorsOnline;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final online = doctorsOnline;
    final showOnline = online != null && online.count > 0;
    final headline = PorcelainText.display.copyWith(
      fontSize: 46,
      height: 52 / 46,
      fontWeight: FontWeight.w800,
      fontVariations: const [FontVariation('wght', 800)],
      letterSpacing: -2,
      color: c.ink,
    );
    Widget line(int i, Widget child) {
      final a = _T.line(i);
      final k = a.lerp(t, 0, 1) ?? 1;
      return Opacity(
        opacity: k.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, 10 * (1 - k)), child: child),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: top + 53),
                  // The objects take what room is left, up to the board's 250 px; on a short phone they shrink, and
                  // at large text they give their room to the words.
                  Expanded(
                    child: _ShrinkToFit(
                      maxHeight: 250 * scale,
                      child: SizedBox(
                        width: 390,
                        height: 250,
                        child: RepaintBoundary(
                          child: _Objects(t: t, still: still),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showOnline) ...[line(0, _OnlineCapsule(count: online.count)), const SizedBox(height: 12)],
                          Semantics(
                            header: true,
                            label: '${PzWelcomeCopy.line1} ${PzWelcomeCopy.line2} ${PzWelcomeCopy.words.first}',
                            child: ExcludeSemantics(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  line(0, Text(PzWelcomeCopy.line1, style: headline)),
                                  line(1, Text(PzWelcomeCopy.line2, style: headline)),
                                  line(2, _RollingWord(t: t, still: still, style: headline)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                    child: line(
                      3,
                      Text(
                        PzWelcomeCopy.sub,
                        style: PorcelainText.body.copyWith(fontSize: 17, height: 24 / 17, color: c.muted),
                      ),
                    ),
                  ),
                  SizedBox(height: bottomSpace + 22),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Verified doctors online now: a small white capsule with a live dot. Hidden at zero.
class _OnlineCapsule extends StatelessWidget {
  const _OnlineCapsule({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: p.colors.card, shadows: p.shadows.floatChrome),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LiveDot(),
          const SizedBox(width: 8),
          Text(PzWelcomeCopy.online(count), style: PorcelainText.label.copyWith(color: p.colors.ink)),
        ],
      ),
    );
  }
}

/// The last line of the headline: five endings that roll up one after another, each with its pastel underline
/// drawing itself in. Reduced motion: "home." with its line, still.
class _RollingWord extends StatelessWidget {
  const _RollingWord({required this.t, required this.still, required this.style});

  final double t;
  final bool still;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final lines = [c.peachPrint, c.lilacPrint, c.blushPrint, c.mintPrint, c.skyPrint];
    final words = PzWelcomeCopy.words;
    // Which word is up, and how far its move (0.7 s) and its line (0.8 s after 0.35 s) have gone.
    var index = 0;
    var since = 99.0;
    if (!still && t >= _T.rollFrom + _T.rollEvery) {
      final n = ((t - _T.rollFrom) / _T.rollEvery).floor();
      index = n % words.length;
      since = t - _T.rollFrom - n * _T.rollEvery;
    }
    const move = Cubic(.65, 0, .25, 1);
    final km = move.transform((since / .7).clamp(0, 1));
    final ko = Curves.ease.transform((since / .5).clamp(0, 1));
    final kl = const Cubic(.2, .8, .2, 1).transform(((since - .35) / .8).clamp(0, 1));
    final prev = (index + words.length - 1) % words.length;
    final first = since == 99.0 && index == 0;
    return SizedBox(
      height: (style.fontSize! * style.height! + 14) * MediaQuery.textScalerOf(context).scale(1),
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (!first) _word(words[prev], lines[prev], -km, 1 - ko, 1),
            _word(words[index], lines[index], first ? 0 : 1 - km, first ? 1 : ko, first ? 1 : kl),
          ],
        ),
      ),
    );
  }

  /// A word [y] of its own height (×1.1) below its place, at [o] opacity, its line [line] drawn.
  Widget _word(String text, Color color, double y, double o, double line) => Positioned.fill(
    child: FractionalTranslation(
      translation: Offset(0, y * 1.1),
      child: Opacity(
        opacity: o.clamp(0.0, 1.0),
        child: _Underlined(text: text, style: style, color: color, drawn: line),
      ),
    ),
  );
}

class _Underlined extends StatelessWidget {
  const _Underlined({required this.text, required this.style, required this.color, required this.drawn});

  final String text;
  final TextStyle style;
  final Color color;
  final double drawn;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: CustomPaint(
          painter: _UnderlinePainter(color: color, drawn: drawn),
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        ),
      ),
    );
  }
}

/// The board's hand-drawn line: `M2 8 C 70 2, 170 2, 298 7` in a 300 × 12 box, 96% of the word wide, 8 px below it.
class _UnderlinePainter extends CustomPainter {
  _UnderlinePainter({required this.color, required this.drawn});
  final Color color;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0) return;
    final w = size.width * .96;
    final top = size.height - 12 + 8 - 4;
    final sx = w / 300;
    final path = Path()
      ..moveTo(2 * sx, top + 8)
      ..cubicTo(70 * sx, top + 2, 170 * sx, top + 2, 298 * sx, top + 7);
    final metric = path.computeMetrics().first;
    final part = metric.extractPath(0, metric.length * drawn.clamp(0, 1));
    canvas.drawPath(
      part,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.color != color || old.drawn != drawn;
}

// ------------------------------------------------------------------------------------------------------------ objects

/// A gentle float: up and back over [period] seconds, starting [phase] seconds in (ease-in-out each way).
double _float(double t, double period, double phase, bool still) {
  if (still) return 0;
  final p = ((t + phase) % period) / period;
  final half = p < .5 ? p * 2 : (1 - p) * 2;
  return cssEaseInOut.transform(half);
}

/// The porcelain objects above the headline, in the board's own 390 × 250 space (board y 100–350). Each is drawn once
/// on its own layer; floating only moves it.
class _Objects extends StatelessWidget {
  const _Objects({required this.t, required this.still});
  final double t;
  final bool still;

  @override
  Widget build(BuildContext context) {
    Widget pop(int i, double x, double y, Widget child) {
      final k = _T.pop(i).lerp(t, 0, 1) ?? 1;
      return Positioned(
        left: x,
        top: y - 100,
        child: Opacity(
          opacity: k.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 26 * (1 - k)),
            child: Transform.scale(scale: ui.lerpDouble(.9, 1, k)!, child: child),
          ),
        ),
      );
    }

    final f1 = _float(t, 7, 0, still);
    final f2 = _float(t, 6, 1.5, still);
    final f3 = _float(t, 8, 2, still);
    final f4 = _float(t, 5.5, 3, still);
    final f5 = _float(t, 6.5, 4, still);
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // soft shadows on the "table"
          pop(0, 48, 344, _TableShadow(width: 134, height: 18, alpha: .2, k: f1)),
          pop(0, 206, 342, _TableShadow(width: 120, height: 16, alpha: .18, k: f2)),
          // the arch
          pop(
            1,
            212,
            190,
            Transform.translate(
              offset: Offset(0, -6 * f2),
              child: const RepaintBoundary(child: _Arch()),
            ),
          ),
          // the big sphere
          pop(
            2,
            44,
            206,
            Transform.translate(
              offset: Offset(0, -9 * f1),
              child: const RepaintBoundary(child: _Sphere()),
            ),
          ),
          // the lilac capsule
          pop(
            3,
            162,
            110,
            Transform.translate(
              offset: Offset(0, -11 * f3),
              child: Transform.rotate(
                angle: (32 + 6 * f3) * math.pi / 180,
                child: const RepaintBoundary(child: _Capsule()),
              ),
            ),
          ),
          // the peach ball
          pop(
            4,
            316,
            290,
            Transform.translate(
              offset: Offset(0, -6 * f5),
              child: const RepaintBoundary(child: _Ball.peach(52)),
            ),
          ),
          // the vermilion bead
          pop(
            5,
            120,
            150,
            Transform.translate(
              offset: Offset(0, -9 * f4),
              child: const RepaintBoundary(child: _Ball.bead(24)),
            ),
          ),
          // the white ring
          pop(
            4,
            26,
            118,
            Transform.translate(
              offset: Offset(0, -6 * f2),
              child: const RepaintBoundary(child: _Ring()),
            ),
          ),
        ],
      ),
    );
  }
}

/// What floats under the glass sheet (each object drawn once on its own layer and only moved), in the board's 390 × 254 space (board y 590–844).
class _UnderObjects extends StatelessWidget {
  const _UnderObjects({required this.t, required this.still, required this.scale});
  final double t;
  final bool still;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final f1 = _float(t, 7, 0, still);
    final f2 = _float(t, 6, 1.5, still);
    final f3 = _float(t, 8, 2, still);
    final f4 = _float(t, 5.5, 3, still);
    final f5 = _float(t, 6.5, 4, still);
    Widget at(double x, double y, double f, double lift, Widget child) => Positioned(
      left: x,
      top: y,
      child: Transform.translate(offset: Offset(0, -lift * f), child: child),
    );
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.fitWidth,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 390,
          height: 254,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              at(34, 54, f1, 9, const RepaintBoundary(child: _Ball.peachBig(104))),
              at(
                236,
                22,
                0,
                0,
                Transform.translate(
                  offset: Offset(0, -11 * f3),
                  child: Transform.rotate(
                    angle: (32 + 6 * f3) * math.pi / 180,
                    child: const RepaintBoundary(child: _Capsule(width: 64, height: 160, shadow: false)),
                  ),
                ),
              ),
              at(152, 128, f5, 6, const RepaintBoundary(child: _Ball.sky(70))),
              at(182, 44, f4, 9, const RepaintBoundary(child: _Ball.bead(26, shadow: false))),
              at(318, 150, f2, 6, const RepaintBoundary(child: _Ball.mint(52))),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableShadow extends StatelessWidget {
  const _TableShadow({required this.width, required this.height, required this.alpha, required this.k});
  final double width;
  final double height;
  final double alpha;

  /// How far the object above has floated up (0–1): the shadow narrows and fades.
  final double k;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Transform.scale(
        scaleX: ui.lerpDouble(1, .82, k),
        child: Opacity(
          opacity: ui.lerpDouble(.55, .35, k)! / .55,
          child: CustomPaint(painter: _OvalShade(alpha)),
        ),
      ),
    );
  }
}

class _OvalShade extends CustomPainter {
  _OvalShade(this.alpha);
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(1, size.height / size.width);
    final r = size.width / 2;
    final centre = Offset(r, r);
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = ui.Gradient.radial(centre, r, [
          const Color(0xFF1C1C28).withValues(alpha: alpha),
          const Color(0x001C1C28),
        ]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OvalShade old) => old.alpha != alpha;
}

// The board's drawn porcelain: these colours belong to the objects' glaze, like the a's own vermilion, not to the UI.
const _glazeShadow = Color(0x591C1C28);

class _Arch extends StatelessWidget {
  const _Arch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 108,
      height: 156,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(54), bottom: Radius.circular(16)),
        gradient: LinearGradient(
          begin: Alignment(-.34, -.94),
          end: Alignment(.34, .94),
          colors: [Color(0xFFFFFFFF), Color(0xFFF4F3F7), Color(0xFFE6E5EC)],
          stops: [0, .55, 1],
        ),
        boxShadow: [
          BoxShadow(color: Color(0x0D1C1C28), blurRadius: 1),
          BoxShadow(color: _glazeShadow, offset: Offset(0, 28), blurRadius: 39, spreadRadius: -24),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 28,
            top: 42,
            child: Container(
              width: 52,
              height: 114,
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(26), bottom: Radius.circular(4)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFE9E8EF), Color(0xFFF7F6FA)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Sphere extends StatelessWidget {
  const _Sphere();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: Alignment(-.32, -.44),
          radius: .98,
          colors: [Color(0xFFFFFFFF), Color(0xFFF7F6F9), Color(0xFFE8E7EE), Color(0xFFD9D8E1)],
          stops: [0, .34, .7, 1],
        ),
        boxShadow: [BoxShadow(color: Color(0x661C1C28), offset: Offset(0, 30), blurRadius: 46, spreadRadius: -28)],
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({this.width = 54, this.height = 126, this.shadow = true});
  final double width;
  final double height;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width / 2),
        boxShadow: shadow
            ? const [BoxShadow(color: Color(0x611C1C28), offset: Offset(0, 22), blurRadius: 30, spreadRadius: -20)]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: const Column(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-.94, -.34),
                  end: Alignment(.94, .34),
                  colors: [Color(0xFFEDE7FF), Color(0xFFCBBEFB), Color(0xFFB3A2F5)],
                  stops: [0, .55, 1],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-.94, -.34),
                  end: Alignment(.94, .34),
                  colors: [Color(0xFFFFFFFF), Color(0xFFF3F2F6), Color(0xFFE4E3EA)],
                  stops: [0, .6, 1],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ball extends StatelessWidget {
  const _Ball.peach(this.size)
    : colors = const [Color(0xFFFFF1EA), Color(0xFFFFCDB8), Color(0xFFF4A98D)],
      stops = const [0, .55, 1],
      shadow = const Color(0x598C4632),
      lift = 16;
  const _Ball.peachBig(this.size)
    : colors = const [Color(0xFFFFE9DF), Color(0xFFFFC9B3), Color(0xFFF4A98D)],
      stops = const [0, .55, 1],
      shadow = null,
      lift = 0;
  const _Ball.sky(this.size)
    : colors = const [Color(0xFFEEF4FF), Color(0xFFBCD3FF), Color(0xFF93B4F2)],
      stops = const [0, .55, 1],
      shadow = null,
      lift = 0;
  const _Ball.mint(this.size)
    : colors = const [Color(0xFFF2FBF6), Color(0xFFA6E3C3), Color(0xFF7FCFA5)],
      stops = const [0, .6, 1],
      shadow = null,
      lift = 0;
  const _Ball.bead(this.size, {bool shadow = true})
    : colors = const [Color(0xFFF48C84), Color(0xFFC8302B), Color(0xFF9E211C)],
      stops = const [0, .62, 1],
      shadow = shadow ? const Color(0x73C8302B) : null,
      lift = 10;

  final double size;
  final List<Color> colors;
  final List<double> stops;
  final Color? shadow;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final s = shadow;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-.32, -.44), radius: .98, colors: colors, stops: stops),
        boxShadow: s == null
            ? null
            : [BoxShadow(color: s, offset: Offset(0, lift), blurRadius: lift * 1.3, spreadRadius: -lift * .55)],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring();

  @override
  Widget build(BuildContext context) {
    // A white ring: its hole shows the white page, with a hair of shade on the inner edge.
    return Container(
      width: 62,
      height: 62,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFFFFFF),
        boxShadow: [
          BoxShadow(color: Color(0x0F1C1C28), blurRadius: 1),
          BoxShadow(color: Color(0x4D1C1C28), offset: Offset(0, 14), blurRadius: 22, spreadRadius: -12),
        ],
      ),
      alignment: Alignment.center,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x0F1C1C28), width: 1.5),
        ),
      ),
    );
  }
}

/// Four rings breathing out from the a's disc on the first open (3 s each, 0.7 s apart).
class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.t});
  final double t;

  static const _ring = CssAnim(3, curve: Cubic(.25, .6, .3, 1));

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    for (var i = 0; i < 4; i++) {
      final a = CssAnim(_ring.duration, delay: .7 * i, curve: _ring.curve);
      final k = a.lerp(t, 0, 1);
      if (k == null) continue;
      final r = size.width / 2 * ui.lerpDouble(1, 2.7, k)!;
      final o = ui.lerpDouble(.9, 0, k)!;
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF1C1C1E).withValues(alpha: .14 * o),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t;
}

// ------------------------------------------------------------------------------------------------------------- sheet

/// The one glass sheet in the app: blurred, a little brighter at the top, a shine crossing it now and then.
class _GlassSheet extends StatelessWidget {
  const _GlassSheet({
    required this.t,
    required this.still,
    required this.bottomInset,
    required this.onGetStarted,
    required this.onSignIn,
    required this.terms,
    required this.privacy,
  });

  final double t;
  final bool still;
  final double bottomInset;
  final VoidCallback? onGetStarted;
  final VoidCallback? onSignIn;

  /// Null until the terms are written: the word stays plain.
  final TapGestureRecognizer? terms;
  final TapGestureRecognizer privacy;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    // The shine: 7 s loop from 5.8 s; off-sheet for the first 55%, across by 85%.
    var sweep = -1.2;
    if (!still && t > 5.8) {
      final p = ((t - 5.8) % 7) / 7;
      sweep = p < .55 ? -1.2 : (p < .85 ? ui.lerpDouble(-1.2, 1.2, cssEaseInOut.transform((p - .55) / .3))! : 1.2);
    }
    const radius = BorderRadius.vertical(top: Radius.circular(34));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: Color(0x1A1C1C28), offset: Offset(0, -10), blurRadius: 34)],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.compose(
            outer: const ColorFilter.matrix(_saturate2),
            inner: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.card.withValues(alpha: .26), c.card.withValues(alpha: .42)],
                    ),
                    border: Border.all(color: c.card.withValues(alpha: .6)),
                  ),
                ),
              ),
              // brighter at the top
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 70,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.card.withValues(alpha: .75), c.card.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
              Positioned(left: 0, right: 0, top: 0, height: 1.5, child: ColoredBox(color: c.card)),
              Positioned.fill(
                child: IgnorePointer(
                  child: FractionalTranslation(
                    translation: Offset(sweep, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: const Alignment(-1, -.36),
                          end: const Alignment(1, .36),
                          colors: [
                            c.card.withValues(alpha: 0),
                            c.card.withValues(alpha: .55),
                            c.card.withValues(alpha: 0),
                          ],
                          stops: const [.3, .5, .7],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                // The board's sheet is 262 tall on a phone with a 34 px home bar: 33 px of air under the words.
                padding: EdgeInsets.fromLTRB(22, 12, 22, math.max(bottomInset, 12) + 31),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: c.ink.withValues(alpha: .18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    CapsuleButton(label: PzWelcomeCopy.getStarted, onPressed: onGetStarted, large: true, expand: true),
                    const SizedBox(height: 12),
                    _GlassCapsule(label: PzWelcomeCopy.signIn, onPressed: onSignIn),
                    const SizedBox(height: 16),
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: PzWelcomeCopy.termsLead),
                          TextSpan(
                            text: PzWelcomeCopy.terms,
                            recognizer: terms,
                            style: terms == null ? null : TextStyle(color: c.ink, decoration: TextDecoration.underline),
                          ),
                          const TextSpan(text: PzWelcomeCopy.and),
                          TextSpan(
                            text: PzWelcomeCopy.privacy,
                            recognizer: privacy,
                            style: TextStyle(color: c.ink, decoration: TextDecoration.underline),
                          ),
                          const TextSpan(text: '.'),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: PorcelainText.caption.copyWith(color: c.muted),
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

/// Saturation 200% (CSS `saturate(200%)`), applied with the sheet's blur.
const _saturate2 = <double>[
  1.7874, -0.7152, -0.0722, 0, 0, //
  -0.2126, 1.2848, -0.0722, 0, 0, //
  -0.2126, -0.7152, 1.9278, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// "I already have an account": a clear glass capsule on the glass sheet.
class _GlassCapsule extends StatelessWidget {
  const _GlassCapsule({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Pressable(
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: PorcelainSize.buttonHLg),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: c.card.withValues(alpha: .75))),
          color: c.card.withValues(alpha: .4),
          shadows: const [BoxShadow(color: Color(0x381C1C28), offset: Offset(0, 8), blurRadius: 16, spreadRadius: -10)],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: PorcelainText.row.copyWith(fontSize: 17, color: c.ink),
        ),
      ),
    );
  }
}

/// Reports its child's height after layout (the sheet's, so the page leaves room under its words).
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasure(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure renderObject) => renderObject.onHeight = onHeight;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onHeight);
  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _last) {
      _last = h;
      SchedulerBinding.instance.addPostFrameCallback((_) => onHeight(h));
    }
  }
}

/// The objects' stage: as tall as the room it is given (never asking for any, so the words always fit first), up to
/// [maxHeight]; its 390 × 250 child is scaled to fit, centred at the bottom. Below 90 px it is not drawn at all.
class _ShrinkToFit extends SingleChildRenderObjectWidget {
  const _ShrinkToFit({required this.maxHeight, required super.child});
  final double maxHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShrinkToFit(maxHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderShrinkToFit renderObject) => renderObject.maxHeight = maxHeight;
}

class _RenderShrinkToFit extends RenderProxyBox {
  _RenderShrinkToFit(this._maxHeight);

  double _maxHeight;
  set maxHeight(double v) {
    if (v == _maxHeight) return;
    _maxHeight = v;
    markNeedsLayout();
  }

  double _scale = 0;
  Offset _offset = Offset.zero;

  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  void performLayout() {
    final c = constraints;
    size = Size(c.maxWidth, c.hasBoundedHeight ? c.maxHeight : c.minHeight);
    child!.layout(const BoxConstraints.tightFor(width: 390, height: 250));
    final h = math.min(size.height, _maxHeight);
    _scale = h < 90 ? 0 : h / 250;
    _offset = Offset((size.width - 390 * _scale) / 2, size.height - 250 * _scale);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 0) return;
    final m = Matrix4.identity()
      ..translateByDouble(offset.dx + _offset.dx, offset.dy + _offset.dy, 0, 1)
      ..scaleByDouble(_scale, _scale, 1, 1);
    context.pushTransform(needsCompositing, Offset.zero, m, (context, o) => context.paintChild(child!, o));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}
