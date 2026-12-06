import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backend/online.dart';
import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/living_a.dart';
import '../../shared/widgets/primary_button.dart';
import '../get_started/code_verifier.dart';
import '../get_started/phone_code_sender.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import 'account.dart';

/// Words on Welcome back (WB1 · G5).
abstract final class WbCopy {
  static String headline(String first) {
    final f = first.trim();
    return f.isEmpty ? 'welcome\nback.' : 'welcome back,\n${f.toLowerCase()}.';
  }

  static const lede = 'One tap and we’ll text you a code.';
  static const passLabel = 'ON THIS PHONE';
  static String cont(String masked) => 'Continue as $masked';
  static const sending = 'Sending code';
  static const offline = 'You’re offline. Connect and try again.';
  static const another = 'Use another account';
  static const notYou = 'Not you? ';
  static const remove = 'Remove';
  static const newHere = 'New here? ';
  static const getStarted = 'Get started';
  static const safety = 'You were signed out to keep your account safe. Sign in again.';
}

/// WB1 · G5 Welcome back: shown at launch when this phone remembers an account and nobody is signed in (GI-02).
///
/// "welcome back, priya." beside the a waking up (eyes open slowly, a blink, a smile). Under it, **your pass**: a
/// die-cut paper pass with your initial in vermilion, your name and your masked number, torn along a dotted line,
/// with a band of foil light crossing it once as it settles. Continue sends the code at once (never creating an
/// account, GI-34) and the number flies from the pass into the code screen. Use another account opens Sign in;
/// Not you? Remove forgets the account on this phone (GI-52). Signed out by the system: a calm banner (GI-10).
class WelcomeBackScreen extends ConsumerStatefulWidget {
  const WelcomeBackScreen({
    super.key,
    required this.account,
    this.signedOutForSafety = false,
    this.openCode,
    this.onAnother,
    this.onRemoved,
    this.onGetStarted,
  });

  final Remembered account;
  final bool signedOutForSafety;

  /// Opens the code screen and waits for it to come back.
  final Future<String?> Function(CodeArrival arrival)? openCode;
  final VoidCallback? onAnother;

  /// After "Not you? Remove" has forgotten the account.
  final VoidCallback? onRemoved;
  final VoidCallback? onGetStarted;

  @override
  ConsumerState<WelcomeBackScreen> createState() => _WelcomeBackScreenState();
}

class _WelcomeBackScreenState extends ConsumerState<WelcomeBackScreen> with TickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  final _numberKey = GlobalKey();
  bool _sending = false;
  String? _error;
  Timer? _waitTimer;
  DateTime? _waitUntil;

  @override
  void initState() {
    super.initState();
    Timer(Duration.zero, () {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _enter.value = 1;
      } else {
        _ticker.start();
        _enter.forward();
      }
    });
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    _ticker.dispose();
    _enter.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _waiting => _waitUntil != null && _waitUntil!.isAfter(clock.now());

  Future<void> _continue() async {
    if (_sending || _waiting) return; // GI-24: one code per tap
    final online = ref.read(onlineProvider).value ?? true;
    if (!online) {
      setState(() => _error = WbCopy.offline); // GI-12
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _sending = true;
      _error = null;
    });
    final phone = widget.account.phone;
    final result = await ref.read(phoneCodeSenderProvider).send(phone, create: false);
    if (!mounted) return;
    switch (result) {
      case CodeSent():
        final sentAt = clock.now();
        await ref
            .read(launchStoreProvider)
            .setPendingCode(PendingCode(e164: phone.e164, sentAt: sentAt, door: 'sign_in'));
        final open = widget.openCode;
        if (open != null) {
          await open(
            CodeArrival(phone: phone, sentAt: sentAt, numberFrom: _numberRect(), clockFrom: 0, door: Door.signIn),
          );
        }
        if (mounted) setState(() => _sending = false);
      case SendWait(:final wait):
        setState(() {
          _sending = false;
          if (wait == null) {
            _error = SendCopy.tooManyLater;
          } else {
            _waitUntil = clock.now().add(wait);
            _error = SendCopy.tooMany(wait);
            _waitTimer?.cancel();
            _waitTimer = Timer(wait, () {
              if (mounted) setState(() => _error = null);
            });
          }
        });
      case SendFailed(:final message):
        setState(() {
          _sending = false;
          _error = message;
        });
    }
  }

  Rect? _numberRect() {
    final box = _numberKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _remove() async {
    HapticFeedback.selectionClick();
    await ref.read(rememberedProvider.notifier).forget();
    widget.onRemoved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final safeTop = mq.padding.top;
    final room = width - 2 * AdSpace.side;
    final headline = WbCopy.headline(widget.account.first);
    final h1 = HeadlineFit.fitted(KpType.h1(), headline, room - 104);
    final online = ref.watch(onlineProvider).value ?? true;

    Widget rise(int i, Widget child) => AnimatedBuilder(
      animation: _enter,
      builder: (context, c) {
        final from = i * .12;
        final e = Curves.easeOutCubic.transform(((_enter.value - from) / (1 - from)).clamp(0.0, 1.0));
        return Opacity(
          opacity: e,
          child: Transform.translate(offset: Offset(0, 22 * (1 - e)), child: c),
        );
      },
      child: child,
    );

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 40 + (widget.signedOutForSafety ? 14 : 48)),
        if (widget.signedOutForSafety) ...[rise(0, const _SafetyBanner()), const SizedBox(height: 18)],
        Padding(
          padding: EdgeInsets.only(top: widget.signedOutForSafety ? 0 : 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: rise(
                  0,
                  Semantics(
                    header: true,
                    label: headline.replaceAll('\n', ' '),
                    excludeSemantics: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: HeadlineFit.grow(h1, headline, room - 104),
                      child: CssParagraph(headline, style: h1),
                    ),
                  ),
                ),
              ),
              // the a wakes in its seat: eyes open slowly, a blink, then a smile
              const SizedBox(width: 8),
              const ExcludeSemantics(child: LivingA(mood: AMood.waking, size: 92)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        rise(1, CssParagraph(WbCopy.lede, style: AdType.lede())),
        const SizedBox(height: 32),
        rise(2, _Pass(account: widget.account, numberKey: _numberKey, enter: _enter, time: _clock, reduced: reduced)),
      ],
    );

    final note = _error;
    final bottom = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(note, style: KpType.help.copyWith(color: AdColors.errorText)),
            ),
          ),
        PrimaryButton(
          label: WbCopy.cont(widget.account.masked),
          busyLabel: WbCopy.sending,
          loading: _sending,
          onPressed: _waiting || !online && note != null ? null : _continue,
        ),
        const SizedBox(height: 6),
        _Link(label: WbCopy.another, onTap: widget.onAnother, strong: true),
        // side by side when they fit; each on its own line when they don't (a link never breaks mid-way)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            _Link(question: WbCopy.notYou, label: WbCopy.remove, onTap: _remove),
            _Link(question: WbCopy.newHere, label: WbCopy.getStarted, onTap: widget.onGetStarted),
          ],
        ),
      ],
    );

    return ColoredBox(
      color: AdColors.paper,
      child: Stack(
        children: [
          Positioned(
            top: safeTop,
            left: 0,
            right: 0,
            child: Toran(time: _clock, reduced: reduced),
          ),
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: FillColumn(
                minHeight: box.maxHeight,
                top: Padding(padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop, AdSpace.side, 0), child: top),
                bottom: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, 0, AdSpace.side, math.max(16, mq.padding.bottom)),
                  child: rise(3, bottom),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The calm ink banner when the system signed you out (GI-10).
class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(color: AdColors.ink, borderRadius: BorderRadius.all(Radius.circular(18))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: SizedBox.square(dimension: 18, child: CustomPaint(painter: _ShieldPainter())),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(WbCopy.safety, style: KpType.help.copyWith(color: AdColors.paper)),
          ),
        ],
      ),
    ),
  );
}

/// A small shield, drawn: haldi outline with a tick.
class _ShieldPainter extends CustomPainter {
  const _ShieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shield = Path()
      ..moveTo(w / 2, 1)
      ..lineTo(w - 2, h * .2)
      ..quadraticBezierTo(w - 2, h * .72, w / 2, h - 1)
      ..quadraticBezierTo(2, h * .72, 2, h * .2)
      ..close();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = AdColors.haldi;
    canvas
      ..drawPath(shield, stroke)
      ..drawPath(
        Path()
          ..moveTo(w * .32, h * .5)
          ..lineTo(w * .46, h * .64)
          ..lineTo(w * .7, h * .38),
        stroke,
      );
  }

  @override
  bool shouldRepaint(_ShieldPainter old) => false;
}

/// Your pass: die-cut paper with a notch on each side of a torn dotted line; the initial, name and masked number
/// above it, the label on the stub below. It tilts into place and a band of foil light crosses it once.
class _Pass extends StatelessWidget {
  const _Pass({
    required this.account,
    required this.numberKey,
    required this.enter,
    required this.time,
    required this.reduced,
  });
  final Remembered account;
  final GlobalKey numberKey;
  final Animation<double> enter;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final first = account.first.trim();
    final initial = (first.isEmpty ? 'a' : first[0]).toUpperCase();
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
                child: SizedBox.square(
                  dimension: 60,
                  child: Center(
                    child: MediaQuery.withNoTextScaling(
                      child: Text(initial, style: KpType.tileTitle.copyWith(color: AdColors.white, fontSize: 28)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (first.isNotEmpty)
                      Text(
                        first,
                        style: KpType.tileTitle.copyWith(fontSize: 26),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 2),
                    Semantics(
                      label: 'Your number, ending ${account.national.substring(7).split('').join(' ')}',
                      excludeSemantics: true,
                      child: Text(
                        account.masked,
                        key: numberKey,
                        style: KpType.rowTitle.copyWith(color: AdColors.body),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SizedBox(height: 14, child: CustomPaint(painter: _TearPainter())),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(WbCopy.passLabel, style: KpType.widgetLabel.copyWith(color: AdColors.muted, fontSize: 14)),
              ),
              const SizedBox(width: 8),
              const ExcludeSemantics(child: _StubDots()),
            ],
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: enter,
      builder: (context, child) {
        final e = Curves.easeOutBack.transform(enter.value.clamp(0.0, 1.0));
        return Transform.rotate(angle: (1 - e) * .08 - .02 * e, child: child);
      },
      child: CustomPaint(
        painter: const _PassPaperPainter(),
        foregroundPainter: _FoilPainter(enter, reduced),
        child: body,
      ),
    );
  }
}

/// The paper of the pass: white, a soft shadow, rounded, with a half-circle notch cut on each side at the tear line.
class _PassPaperPainter extends CustomPainter {
  const _PassPaperPainter();

  static Path shape(Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22));
    final tearY = size.height - 44;
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(r),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(0, tearY), radius: 10))
        ..addOval(Rect.fromCircle(center: Offset(size.width, tearY), radius: 10)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = shape(size);
    canvas
      ..drawPath(
        p.shift(const Offset(0, 8)),
        Paint()
          ..color = AdColors.stickerShadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawPath(p, Paint()..color = AdColors.white)
      // a painted band of vermilion dots along the top, the Kalighat border
      ..save()
      ..clipPath(p);
    final dot = Paint()..color = AdColors.vermilion.withValues(alpha: .9);
    for (var x = 18.0; x < size.width - 12; x += 12) {
      canvas.drawCircle(Offset(x, 7), 1.8, dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PassPaperPainter old) => false;
}

/// One band of foil light crossing the pass as it settles (none with reduced motion).
class _FoilPainter extends CustomPainter {
  _FoilPainter(this.enter, this.reduced) : super(repaint: enter);
  final Animation<double> enter;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    if (reduced) return;
    final k = ((enter.value - .45) / .55).clamp(0.0, 1.0);
    if (k <= 0 || k >= 1) return;
    final x = -size.width * .4 + size.width * 1.8 * Curves.easeInOutCubic.transform(k);
    canvas
      ..save()
      ..clipPath(_PassPaperPainter.shape(size))
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            colors: [
              AdColors.white.withValues(alpha: 0),
              AdColors.zari.withValues(alpha: .35),
              AdColors.rani.withValues(alpha: .18),
              AdColors.white.withValues(alpha: 0),
            ],
            stops: const [0, .45, .6, 1],
          ).createShader(Rect.fromLTWH(x - 70, 0, 140, size.height)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FoilPainter old) => old.reduced != reduced;
}

/// The torn line: dashes across the pass.
class _TearPainter extends CustomPainter {
  const _TearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = AdColors.line
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var x = 4.0; x < size.width - 4; x += 10) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 5, size.width - 4), y), paint);
    }
  }

  @override
  bool shouldRepaint(_TearPainter old) => false;
}

/// Three folk-colour dots on the stub.
class _StubDots extends StatelessWidget {
  const _StubDots();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final c in const [AdColors.vermilion, AdColors.haldi, AdColors.green]) ...[
        DecoratedBox(
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 9),
        ),
        const SizedBox(width: 4),
      ],
    ],
  );
}

/// A text link at least 48 px tall: "Use another account", "Not you? Remove", "New here? Get started".
class _Link extends StatelessWidget {
  const _Link({required this.label, this.question, this.onTap, this.strong = false});
  final String? question;
  final String label;
  final VoidCallback? onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${question ?? ''}$label',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: strong ? Alignment.center : Alignment.centerLeft,
          widthFactor: 1,
          child: Text.rich(
            TextSpan(
              children: [
                if (question != null) TextSpan(text: question, style: KpType.signIn),
                TextSpan(text: label, style: KpType.signInStrong),
              ],
            ),
            textAlign: strong ? TextAlign.center : TextAlign.start,
          ),
        ),
      ),
    ),
  );
}
