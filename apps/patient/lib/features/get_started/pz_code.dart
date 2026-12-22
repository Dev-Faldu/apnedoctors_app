import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration;

import '../../core/backend/online.dart';
import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../core/porcelain/widgets.dart';
import '../../shared/indian_phone.dart';
import '../../shared/legal.dart';
import '../launch/launch_store.dart';
import 'code_verifier.dart';
import 'phone_code_sender.dart';
import 'pz_number.dart' show PzNumberCopy;
import 'sms_code.dart';

/// The words on the code screen (G4, board SignCode).
abstract final class PzCodeCopy {
  static const question = 'Enter the code';
  static String sentTo(PhoneOk p) => 'Sent to +91 ${p.display}. ';

  /// Sign in never says whether the number has an account (GI-34).
  static String signInSentTo(PhoneOk p) => 'If +91 ${p.display} has an account, we’ve sent it a code. ';
  static String sentToFor(Door d, PhoneOk p) => d == Door.signIn ? signInSentTo(p) : sentTo(p);
  static const change = 'Change';
  static String changeLabel(PhoneOk p) => 'Change the number, plus 91 ${p.display}';

  static const tiles = '6-digit code';
  static const checking = 'Checking the code';
  static const verified = 'Verified. Signing you in';

  static String wrong(int left, {bool newest = false}) {
    final tries = left == 1 ? '1 try left.' : '$left tries left.';
    return newest ? 'That code didn’t match. Use the newest one we sent. $tries' : 'That code didn’t match. $tries';
  }

  static const outOfTries = 'That’s 3 tries. Send a new code to try again.';
  static const expired = 'That code has expired. Send a new one.';
  static const newCode = 'A new code is on its way.';
  static const offline = 'You’re offline. We’ll check the code when you’re back.';
  static const blocked =
      'This number can’t sign in right now. To ask why, write to our grievance officer, ${Legal.grievanceOfficer}, '
      'at ${Legal.grievanceEmail}.';

  static String resendIn(Duration d) {
    final s = math.max(0, d.inSeconds);
    return 'Resend in ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  static const resend = 'Send a new code';
  static const resending = 'Sending a new code';
  static const callMe = 'Call me instead';
  static const callSoon = 'Calls and WhatsApp switch on soon';
  static const callSoonLine =
      'For now your code comes by text. When the timer ends, send a new one or check the number.';

  static const fillConsent = 'When the text arrives, tap Allow and the code fills in by itself.';
  static const fillKeyboard = 'When the text arrives, tap the code above the keyboard.';
  static String? fillFor(CodeFill f) => switch (f) {
    CodeFill.consent => fillConsent,
    CodeFill.keyboard => fillKeyboard,
    CodeFill.none => null,
  };
}

enum CodeLook {
  /// Waiting for digits.
  typing,

  /// Six digits in and offline: checked the moment the phone is back.
  queued,

  /// The server is checking: the tiles lift in a slow wave.
  checking,

  /// It didn't match: a shake, then the digits clear.
  wrong,

  /// It worked: the tiles turn mint one after another.
  verified,

  /// Can't be typed into: expired, out of tries, too many tries, or a held number.
  locked,
}

/// G4 · Enter the code (board SignCode): a Flow step, step 2 of 5.
///
/// - Six capsule tiles; the one waiting for a digit is white with an ink ring and a blinking caret. It checks by itself
///   when the sixth digit lands, once; there is no button.
/// - Android asks once to read the text and fills it in (SMS User Consent); iOS offers it above the keyboard.
/// - Wrong: the tiles shake in error red and clear, "That code didn't match. 2 tries left." (3 per code, GI-25); with
///   two codes sent, "Use the newest one we sent." (G4-01). A code older than its life is called expired (GI-27).
/// - Offline: the code waits and is checked when the phone is back. Too many tries: the server's real wait (GI-26).
/// - "Resend in 0:24", then Send a new code (1, 2, then 3 minutes apart). After 30 s, "Call me instead" (GI-28),
///   which switches on with a voice and WhatsApp provider.
/// - Verified: the tiles turn mint one by one and "Verified. Signing you in" pops; then the account decides where to go.
/// - The code waits 10 minutes even if the app is closed (GI-29). Back and Change keep the number (GI-30, GI-31).
class PzCodeScreen extends ConsumerStatefulWidget {
  const PzCodeScreen({
    super.key,
    required this.arrival,
    this.onBack,
    this.onChange,
    this.onVerified,
    this.onCreateAccount,
  });

  final CodeArrival arrival;

  /// Back to the number with it kept (GI-30).
  final VoidCallback? onBack;

  /// Change the number: back, ready to edit; this code is forgotten (GI-31).
  final VoidCallback? onChange;

  /// Signed in, once "Verified" has been seen.
  final VoidCallback? onVerified;

  /// Signing in: "New here? Create an account" takes the number to Get started (GI-34, GI-113).
  final VoidCallback? onCreateAccount;

  @override
  ConsumerState<PzCodeScreen> createState() => _PzCodeScreenState();
}

class _PzCodeScreenState extends ConsumerState<PzCodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _second;
  Timer? _unwrong;
  Timer? _leave;

  late DateTime _sentAt = widget.arrival.sentAt;
  late int _sends = widget.arrival.sends;
  CodeLook _look = CodeLook.typing;
  int _wrongCount = 0;
  int _triesUsed = 0;
  String? _checked;
  String? _note;
  bool _noteBad = false;
  DateTime? _waitUntil;
  bool _resending = false;
  bool _callSoon = false;
  int _listening = 0;
  late final SmsCodeReader _reader = ref.read(smsCodeReaderProvider);
  Animation<double>? _route;
  bool _focusedOnce = false;

  PhoneOk get _phone => widget.arrival.phone;
  Door get _door => widget.arrival.door;

  @override
  void initState() {
    super.initState();
    _code.addListener(_typed);
    _focus.addListener(() => setState(() {}));
    _second = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the keyboard comes up once the page has arrived
    final route = ModalRoute.of(context)?.animation;
    if (_focusedOnce || (route != null && route == _route)) return;
    _route?.removeStatusListener(_arrived);
    _route = route;
    if (route == null || route.isCompleted) {
      _focusSoon();
    } else {
      route.addStatusListener(_arrived);
    }
  }

  void _arrived(AnimationStatus s) {
    if (s == AnimationStatus.completed) _focusSoon();
  }

  void _focusSoon() {
    if (_focusedOnce) return;
    _focusedOnce = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _look == CodeLook.typing) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _route?.removeStatusListener(_arrived);
    _listening++; // a text that arrives after this is ignored (G4-03)
    unawaited(_reader.stop());
    _second?.cancel();
    _unwrong?.cancel();
    _leave?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---- the code from the text (Android) ------------------------------------------------------------------------

  Future<void> _listen() async {
    if (_reader.fill != CodeFill.consent) return;
    final me = ++_listening;
    final code = await _reader.listen();
    if (!mounted || me != _listening || code == null) return;
    if (_look != CodeLook.typing) return;
    _code.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  // ---- time ----------------------------------------------------------------------------------------------------

  Duration get _sinceSent => clock.now().difference(_sentAt);
  Duration get _untilResend => CodeRules.resendAfter(_sends) - _sinceSent;
  bool get _waiting => _waitUntil != null && clock.now().isBefore(_waitUntil!);
  bool get _blocked => _look == CodeLook.locked && _note == PzCodeCopy.blocked;
  bool get _canResend =>
      !_resending && !_waiting && !_blocked && _untilResend <= Duration.zero && _look != CodeLook.verified;

  void _remember(PendingCode? p) => ref.read(launchStoreProvider).setPendingCode(p);

  // ---- checking ------------------------------------------------------------------------------------------------

  void _typed() {
    final code = _code.text;
    if (code.length < 6) {
      _checked = null;
      if (_look == CodeLook.queued) setState(() => _look = CodeLook.typing); // edited while waiting
      setState(() {});
      return;
    }
    setState(() {});
    if (code != _checked && _look == CodeLook.typing) _check(code);
  }

  Future<void> _check(String code) async {
    _checked = code;
    final online = ref.read(onlineProvider).value ?? true;
    if (!online) {
      setState(() {
        _look = CodeLook.queued;
        _note = PzCodeCopy.offline;
        _noteBad = false;
      });
      return;
    }
    setState(() {
      _look = CodeLook.checking;
      _note = null;
      _noteBad = false;
    });
    final result = await ref.read(codeVerifierProvider).verify(_phone, code);
    if (!mounted) return;
    switch (result) {
      case Verified():
        HapticFeedback.mediumImpact();
        setState(() {
          _look = CodeLook.verified;
          _note = null;
        });
        _focus.unfocus();
        _remember(null);
        _listening++;
        _leave = Timer(Duration(milliseconds: porcelainMotion(context) ? 1300 : 900), () {
          if (mounted) widget.onVerified?.call();
        });
      case VerifyRejected():
        if (_sinceSent > CodeRules.life) {
          setState(() {
            _look = CodeLook.locked;
            _note = PzCodeCopy.expired;
            _noteBad = true;
          });
          _focus.unfocus();
          return;
        }
        _triesUsed++;
        final left = CodeRules.tries - _triesUsed;
        HapticFeedback.heavyImpact();
        setState(() {
          _wrongCount++;
          _look = CodeLook.wrong;
          _note = left <= 0 ? PzCodeCopy.outOfTries : PzCodeCopy.wrong(left, newest: _sends > 1);
          _noteBad = true;
        });
        _unwrong?.cancel();
        _unwrong = Timer(const Duration(milliseconds: 750), () {
          if (!mounted) return;
          setState(() => _look = left <= 0 ? CodeLook.locked : CodeLook.typing);
          _code.clear();
          if (left <= 0) _focus.unfocus();
        });
      case VerifyWait(:final wait):
        setState(() {
          _look = CodeLook.locked;
          _waitUntil = wait == null ? null : clock.now().add(wait);
          _note = wait == null ? SendCopy.tooManyLater : null;
          _noteBad = true;
        });
        _focus.unfocus();
      case VerifyBlocked():
        setState(() {
          _look = CodeLook.locked;
          _note = PzCodeCopy.blocked;
          _noteBad = true;
        });
        _focus.unfocus();
        _remember(null);
      case VerifyFailed(:final message):
        setState(() {
          _look = CodeLook.typing;
          _note = message;
          _noteBad = true;
        });
        _code.clear();
    }
  }

  // ---- a new code ----------------------------------------------------------------------------------------------

  Future<void> _resend() async {
    if (!_canResend) return;
    setState(() => _resending = true);
    final result = await ref.read(phoneCodeSenderProvider).send(_phone, create: _door.creates);
    if (!mounted) return;
    setState(() {
      _resending = false;
      switch (result) {
        case CodeSent():
          _sentAt = clock.now();
          _sends++;
          _triesUsed = 0;
          _look = CodeLook.typing;
          _note = PzCodeCopy.newCode;
          _noteBad = false;
          _waitUntil = null;
          _code.clear();
          _remember(PendingCode(e164: _phone.e164, sentAt: _sentAt, sends: _sends, door: _door.wire));
        case SendWait(:final wait):
          _waitUntil = wait == null ? null : clock.now().add(wait);
          _note = wait == null ? SendCopy.tooManyLater : null;
          _noteBad = true;
        case SendFailed(:final message):
          _note = message;
          _noteBad = true;
      }
    });
    if (result is CodeSent) {
      _focus.requestFocus();
      _listen(); // the new code fills in too
    }
  }

  void _change() {
    _remember(null);
    _listening++;
    final f = widget.onChange;
    if (f != null) return f();
    Navigator.of(context).maybePop('change');
  }

  void _back() {
    final f = widget.onBack;
    if (f != null) return f();
    Navigator.of(context).maybePop();
  }

  /// The live line under the tiles, and whether it names a problem.
  (String?, bool) get _line {
    final until = _waitUntil;
    if (until != null && clock.now().isBefore(until)) {
      return (SendCopy.tooMany(until.difference(clock.now()) + const Duration(milliseconds: 999)), true);
    }
    if (_look == CodeLook.checking) return (PzCodeCopy.checking, false);
    return (_note, _noteBad);
  }

  // ---- layout --------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    ref.listen(onlineProvider, (_, next) {
      if (next.value == true && _look == CodeLook.queued) {
        setState(() => _look = CodeLook.typing);
        _check(_code.text); // back online: the waiting code is checked
      }
    });
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    final (line, bad) = _line;
    final fill = PzCodeCopy.fillFor(_reader.fill);
    final verified = _look == CodeLook.verified;
    final needNew = _look == CodeLook.locked && !_blocked && !_waiting;
    final canChange = !verified && _look != CodeLook.checking;
    final create = widget.onCreateAccount;

    return FlowStepScaffold(
      onBack: _back,
      step: _door == Door.signIn ? null : 1,
      total: _door == Door.signIn ? null : 5,
      question: PzCodeCopy.question,
      lineChild: _SentTo(door: _door, phone: _phone, onChange: canChange ? _change : null),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 2),
          CodeTiles(controller: _code, focusNode: _focus, look: _look, wrongCount: _wrongCount),
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: line == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14, left: 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (bad) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: c.errorDeep, shape: BoxShape.circle),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              line,
                              key: const ValueKey('code-line'),
                              style: PorcelainText.sub.copyWith(color: bad ? c.errorDeep : c.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 22),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: AnimatedSwitcher(
              duration: quick,
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), child: child),
              ),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: verified
                  ? const Align(key: ValueKey('ok'), alignment: Alignment.centerLeft, child: _VerifiedPill())
                  : _blocked
                  ? const SizedBox(key: ValueKey('none'), width: double.infinity)
                  : _ResendRow(
                      key: const ValueKey('resend'),
                      untilResend: _untilResend,
                      canResend: _canResend && !needNew,
                      resending: _resending && !needNew,
                      hideCountdown: needNew && _untilResend <= Duration.zero,
                      showCall: _sinceSent >= CodeRules.helpAfter,
                      onResend: _resend,
                      onCall: () => setState(() => _callSoon = true),
                    ),
            ),
          ),
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _callSoon && !verified && !_blocked
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: const SoonCard(title: PzCodeCopy.callSoon, line: PzCodeCopy.callSoonLine),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (fill != null && !verified && _look != CodeLook.locked) ...[
            const SizedBox(height: 26),
            Text(fill, style: PorcelainText.label.copyWith(color: c.muted)),
          ],
          if (_door == Door.signIn && create != null && !verified) ...[
            const SizedBox(height: 14),
            _CreateAccount(onTap: create),
          ],
        ],
      ),
      action: needNew
          ? CapsuleButton(
              label: _resending ? PzCodeCopy.resending : PzCodeCopy.resend,
              large: true,
              expand: true,
              onPressed: _resending || _untilResend > Duration.zero ? null : _resendLocked,
            )
          : null,
    );
  }

  /// From the locked state (expired, out of tries): a new code once the wait between codes is over.
  Future<void> _resendLocked() async {
    if (_resending || _waiting || _untilResend > Duration.zero) return;
    await _resend();
  }
}

/// "Sent to +91 98250 41312. Change": the number in tabular digits, Change underlined in lilac.
class _SentTo extends StatelessWidget {
  const _SentTo({required this.door, required this.phone, required this.onChange});

  final Door door;
  final PhoneOk phone;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final style = PorcelainText.body.copyWith(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]);
    final change = onChange;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(PzCodeCopy.sentToFor(door, phone), style: style),
        if (change != null)
          Pressable(
            onTap: change,
            semanticLabel: PzCodeCopy.changeLabel(phone),
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  child: Text(
                    PzCodeCopy.change,
                    style: style.copyWith(
                      color: c.ink,
                      decoration: TextDecoration.underline,
                      decorationColor: c.lilacPrint,
                      decorationThickness: 3,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The six capsule tiles (board SignCode): an empty tile is the soft stack grey with a hairline; the one waiting is
/// white with an ink ring, a soft shadow and a blinking caret; a filled one is white with a stronger hairline;
/// verified, they turn mint one after another. One real (invisible) text field underneath does the typing, pasting
/// and one-time-code autofill, so a screen reader hears one field, "6-digit code" (GI-61).
class CodeTiles extends StatefulWidget {
  const CodeTiles({
    super.key,
    required this.controller,
    required this.focusNode,
    this.look = CodeLook.typing,
    this.wrongCount = 0,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final CodeLook look;

  /// Each rise shakes the tiles.
  final int wrongCount;

  static const length = 6;

  @override
  State<CodeTiles> createState() => _CodeTilesState();
}

class _CodeTilesState extends State<CodeTiles> with TickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final _ok = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  late final _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  bool _motion = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    _sync();
  }

  @override
  void didUpdateWidget(CodeTiles old) {
    super.didUpdateWidget(old);
    if (widget.wrongCount != old.wrongCount && widget.wrongCount > 0 && _motion) _shake.forward(from: 0);
    if (widget.look != old.look) {
      if (widget.look == CodeLook.verified) {
        _motion ? _ok.forward(from: 0) : _ok.value = 1;
      } else {
        _ok.value = 0;
      }
    }
    _sync();
  }

  /// Only what's needed runs: the caret while waiting for a digit, the wave while checking.
  void _sync() {
    final typing = widget.look == CodeLook.typing && widget.focusNode.hasFocus;
    if (_motion && typing) {
      if (!_caret.isAnimating) _caret.repeat();
    } else {
      _caret.stop();
    }
    if (_motion && widget.look == CodeLook.checking) {
      if (!_wave.isAnimating) _wave.repeat();
    } else {
      _wave.stop();
      _wave.value = 0;
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    _ok.dispose();
    _wave.dispose();
    _caret.dispose();
    super.dispose();
  }

  /// The shake: a quick left, right, left and home.
  static double _nudge(double t) {
    const xs = [0.0, -6.0, 5.0, -3.0, 0.0];
    final p = t * 4;
    final i = math.min(3, p.floor());
    final f = Curves.easeInOut.transform(p - i);
    return xs[i] + (xs[i + 1] - xs[i]) * f;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final look = widget.look;
    final locked = look == CodeLook.locked || look == CodeLook.verified || look == CodeLook.wrong;
    final code = widget.controller.text;
    final n = math.min(code.length, CodeTiles.length);
    final focused = widget.focusNode.hasFocus && look == CodeLook.typing;
    _sync();

    return LayoutBuilder(
      builder: (context, box) {
        final tileW = math.min(48.0, (box.maxWidth - 5 * 4) / CodeTiles.length);
        final font = _digitSize(MediaQuery.textScalerOf(context), tileW);
        final tileH = math.max(56.0, font * 1.25 + 16);
        return RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_shake, _ok, _wave]),
            builder: (context, _) {
              final tiles = <Widget>[];
              for (var k = 0; k < CodeTiles.length; k++) {
                final digit = k < n ? code[k] : '';
                final current = focused && k == n && n < CodeTiles.length;
                var bg = k < n || current ? c.card : c.stack1;
                var ring = current
                    ? c.ink
                    : k < n
                    ? c.hairlineStrong
                    : c.hairline;
                var ringW = current ? 2.0 : 1.0;
                var ink = c.ink;
                var dy = 0.0;
                switch (look) {
                  case CodeLook.wrong:
                    bg = c.card;
                    ring = c.errorDeep;
                    ringW = 2;
                    ink = c.errorDeep;
                  case CodeLook.checking:
                    final phase = (_wave.value - k * .08) % 1;
                    dy = phase < .3 ? -3 * math.sin(math.pi * phase / .3) : 0;
                  case CodeLook.verified:
                    final v = ((_ok.value * 600 - k * 50) / 350).clamp(0.0, 1.0);
                    final e = Curves.easeOut.transform(v);
                    bg = Color.lerp(c.card, c.mint, e)!;
                    ring = Color.lerp(c.hairlineStrong, c.mint, e)!;
                    ink = Color.lerp(c.ink, c.mintDeep, e)!;
                  case CodeLook.locked:
                    bg = c.stack1;
                    ring = c.hairline;
                    ink = c.muted;
                  case CodeLook.typing || CodeLook.queued:
                    break;
                }
                tiles.add(
                  Transform.translate(
                    offset: Offset(0, dy),
                    child: Container(
                      width: tileW,
                      height: tileH,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: ring, width: ringW),
                        boxShadow: current ? p.shadows.floatCard : null,
                      ),
                      child: digit.isNotEmpty
                          ? _Digit(key: ValueKey('$k$digit'), digit: digit, size: font, color: ink)
                          : current
                          ? BlinkCaret(
                              clock: _motion ? _caret : null,
                              child: Container(
                                width: 2,
                                height: 24,
                                decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(1)),
                              ),
                            )
                          : null,
                    ),
                  ),
                );
              }
              return Transform.translate(
                offset: Offset(_nudge(_shake.value), 0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: locked ? null : widget.focusNode.requestFocus,
                  child: Stack(
                    children: [
                      ExcludeSemantics(
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: tiles),
                      ),
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0,
                          alwaysIncludeSemantics: true,
                          child: Semantics(
                            label: PzCodeCopy.tiles,
                            child: Material(
                              type: MaterialType.transparency,
                              child: TextField(
                                controller: widget.controller,
                                focusNode: widget.focusNode,
                                readOnly: locked || look == CodeLook.checking,
                                showCursor: false,
                                keyboardType: TextInputType.number,
                                autofillHints: const [AutofillHints.oneTimeCode],
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(CodeTiles.length),
                                ],
                                style: const TextStyle(color: Color(0x00000000), fontSize: 16),
                                decoration: const InputDecoration.collapsed(hintText: null),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  static const _digitStyle = TextStyle(
    fontFamily: PorcelainFonts.sans,
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation('wght', 700)],
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The person's text size, as far as a tile's width allows (GI-60).
  static double _digitSize(TextScaler scaler, double tileW) {
    final probe = TextPainter(
      text: const TextSpan(text: '0', style: _digitStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final fits = 24 * (tileW - 14) / probe.width;
    probe.dispose();
    return math.max(24.0, math.min(scaler.scale(24), fits));
  }
}

/// A digit landing in its tile: a small pop.
class _Digit extends StatelessWidget {
  const _Digit({super.key, required this.digit, required this.size, required this.color});

  final String digit;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      digit,
      textScaler: TextScaler.noScaling,
      style: _CodeTilesState._digitStyle.copyWith(fontSize: size, color: color),
    );
    if (!porcelainMotion(context)) return text;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PorcelainTimes.quick,
      curve: Curves.easeOutBack,
      child: text,
      builder: (context, e, child) => Opacity(
        opacity: e.clamp(0.0, 1.0),
        child: Transform.scale(scale: .92 + .08 * e, child: child),
      ),
    );
  }
}

/// "Resend in 0:24" or Send a new code, and after 30 s "Call me instead".
class _ResendRow extends StatelessWidget {
  const _ResendRow({
    super.key,
    required this.untilResend,
    required this.canResend,
    required this.resending,
    required this.hideCountdown,
    required this.showCall,
    required this.onResend,
    required this.onCall,
  });

  final Duration untilResend;
  final bool canResend;
  final bool resending;
  final bool hideCountdown;
  final bool showCall;
  final VoidCallback onResend;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final muted = PorcelainText.sub.copyWith(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]);
    final strong = PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600);
    Widget link(String label, VoidCallback onTap) => Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(label, style: strong),
          ),
        ),
      ),
    );
    final Widget left = resending
        ? Text('${PzCodeCopy.resending}…', style: muted)
        : canResend
        ? link(PzCodeCopy.resend, onResend)
        : hideCountdown
        ? const SizedBox.shrink()
        : Text(PzCodeCopy.resendIn(untilResend + const Duration(milliseconds: 999)), style: muted);
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
            child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: left),
          ),
          if (showCall) link(PzCodeCopy.callMe, onCall),
        ],
      ),
    );
  }
}

/// "Verified. Signing you in": a mint pill with an ink disc and the check drawing itself.
class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      container: true,
      liveRegion: true,
      label: PzCodeCopy.verified,
      child: ExcludeSemantics(
        // grows with the text: at 200% the words wrap inside the pill instead of being cut (GI-60)
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(6, 5, 16, 5),
          decoration: BoxDecoration(color: c.mint, borderRadius: BorderRadius.circular(18)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                child: _DrawnCheck(color: c.inkOn),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  PzCodeCopy.verified,
                  style: PorcelainText.sub.copyWith(color: c.mintDeep, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The board's check (M5 12.5 l4.5 4.5 L19 7.5 on 24), drawn from start to end.
class _DrawnCheck extends StatelessWidget {
  const _DrawnCheck({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!porcelainMotion(context)) return CustomPaint(painter: _CheckPainter(color, 1));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PorcelainTimes.draw,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => CustomPaint(painter: _CheckPainter(color, t)),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.color, this.t);
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = 14 / 24;
    final o = Offset((size.width - 14) / 2, (size.height - 14) / 2);
    final path = Path()
      ..moveTo(o.dx + 5 * s, o.dy + 12.5 * s)
      ..lineTo(o.dx + 9.5 * s, o.dy + 17 * s)
      ..lineTo(o.dx + 19 * s, o.dy + 7.5 * s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// "New here? Create an account", under Sign in's code: the same words whether or not the number has an account
/// (GI-34).
class _CreateAccount extends StatelessWidget {
  const _CreateAccount({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: '${PzNumberCopy.newHere}$_create',
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: PzNumberCopy.newHere,
                    style: PorcelainText.label.copyWith(color: c.muted),
                  ),
                  TextSpan(
                    text: _create,
                    style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _create = 'Create an account';
}
