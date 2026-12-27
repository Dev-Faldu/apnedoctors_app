import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../../core/backend/online.dart';
import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/riso_icon.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../core/porcelain/widgets.dart';
import '../../shared/indian_phone.dart';
import '../../shared/widgets/phone_field.dart' show IndianPhoneFormatter;
import '../launch/launch_store.dart';
import 'code_verifier.dart';
import 'phone_code_sender.dart';
import 'google_auth.dart';
import 'phone_hint.dart';

/// Every word on the number screen.
abstract final class PzNumberCopy {
  static const question = 'What’s your number?';
  static const line = 'We’ll text you a code to sign in. No calls, no spam.';

  // SI1 · G6 Sign in: the same screen, its own words; never creates an account (GI-34)
  static const signInQuestion = 'Good to see you again.';
  static const signInLine = 'Type your number and we’ll text you a code.';

  // PR2 · a partner's own number; one account, also for seeing doctors yourself
  static const partnerLine =
      'Partners sign in with their own number. It’s one account, also for seeing doctors yourself.';

  static const fieldLabel = 'Mobile number, plus 91';
  static const placeholder = 'Mobile number';
  static const fromPhone = 'Use a number from this phone';
  static const or = 'or';
  static const google = 'Continue with Google';
  static const googleSoon = 'Google sign-in switches on soon';
  static const googleSoonLine = 'Use your phone number for now.';
  static const googleFailed = 'Google didn’t sign you in. Try again, or use your phone number.';

  /// Sign in only: a Google account and a phone number are two accounts, so whoever signed up by number signs in by it.
  static const googleSeparate = 'Signed up with your number? Sign in with it above.';
  static const send = 'Send code';
  static const sending = 'Sending code';
  static const sent = 'Code sent';
  static const queued = 'Sends when you’re back online';
  static const valid = 'We’ll text a 6-digit code to this number.';
  static String sentTo(PhoneOk p) => 'Code sent to +91 ${p.display}.';
  static const slow = 'This is taking longer than usual.';
  static const offline = 'You’re offline. We’ll send the code when you’re back.';
  static const haveAccount = 'Already have an account? ';
  static const signIn = 'Sign in';
  static const newHere = 'New here? ';
  static const getStarted = 'Get started';
  static const termsLead = 'By continuing you agree to our ';
  static const terms = 'Terms';
  static const and = ' and ';
  static const privacy = 'Privacy Policy';

  static String questionFor(Door d) => d == Door.signIn ? signInQuestion : question;
  static String lineFor(Door d) => switch (d) {
    Door.signIn => signInLine,
    Door.partner => partnerLine,
    Door.getStarted => line,
  };
}

/// G3 · Sign up, SI1 · Sign in and PR2 · a partner's number, in Porcelain (board SignNumber): a flow step with the
/// question, one white card holding +91 and the number, a live line under it that names the exact problem, "or",
/// Continue with Google, and Send code docked above the keyboard.
///
/// - Typing or pasting any common form (+91, 0091, 0, spaces, dashes) lands as ten digits (G3-03, GI-20, GI-22).
/// - The line names the problem: a landline (G3-02), a first digit of 0–5 (GI-21), another country (GI-23) as soon as
///   they show; too few digits (G3-01) when Send code is tapped, never while typing.
/// - On Android, before typing: "Use a number from this phone", Google's own picker (G3-04: only a suggestion).
/// - One tap sends one request (GI-24); the server's wait counts down for real (GI-26); a slow send says so after
///   10 s and a failed one says what to do next (GI-66, GI-67).
/// - Offline: the line says so, and a tapped Send code waits and sends when the phone is back (G3-05).
/// - Google (GI-37): with its client IDs built in, Google's own sign-in and then the account decides, as after a code;
///   closed, nothing changes; failed, a line says so. Without them, a "switches on soon" card, nothing faked.
class PzNumberScreen extends ConsumerStatefulWidget {
  const PzNumberScreen({
    super.key,
    this.door = Door.getStarted,
    this.initialPhone,
    this.onBack,
    this.onOtherDoor,
    this.onTerms,
    this.onPrivacy,
    this.onCodeSent,
    this.openCode,
    this.onGoogle,
  });

  /// Get started, Sign in or a partner: the words, and whether a code may create an account.
  final Door door;

  /// A number to start with (the other door, or Create an account from Sign in's code screen; GI-34, GI-117).
  final String? initialPhone;

  final VoidCallback? onBack;

  /// The other door ("Already have an account? Sign in" / "New here? Get started"), with the digits typed so far, so
  /// the number comes along (GI-117). None for partners.
  final ValueChanged<String>? onOtherDoor;

  /// Null until there are Terms of use: the word stays plain.
  final VoidCallback? onTerms;
  final VoidCallback? onPrivacy;

  /// The code is on its way to this number.
  final ValueChanged<PhoneOk>? onCodeSent;

  /// Opens the code screen and waits until it comes back: null for Back, 'change' for Change, 'create' for Sign in's
  /// "Create an account" (GI-30, GI-31, GI-34).
  final Future<String?> Function(CodeArrival arrival)? openCode;

  /// Signed in with Google: the account decides where to go (`landAfterSignIn`), as after a code.
  final VoidCallback? onGoogle;

  @override
  ConsumerState<PzNumberScreen> createState() => _PzNumberScreenState();
}

enum _Phase { typing, queued, sending, sent }

class _PzNumberScreenState extends ConsumerState<PzNumberScreen> {
  final _phone = TextEditingController();
  final _focus = FocusNode();
  late final _terms = TapGestureRecognizer()..onTap = () => widget.onTerms?.call();
  late final _privacy = TapGestureRecognizer()..onTap = () => widget.onPrivacy?.call();

  _Phase _phase = _Phase.typing;
  bool _foreign = false;
  bool _asked = false;
  PhoneOk? _sentTo;
  DateTime? _sentAt;
  String? _error;
  int? _retryLeft;
  Timer? _retryTimer;
  Timer? _slowTimer;
  bool _slow = false;
  bool _googleSoon = false;
  bool _googleBusy = false;
  bool _googleFailed = false;
  bool _hintTried = false;

  @override
  void initState() {
    super.initState();
    final start = widget.initialPhone;
    if (start != null) _phone.value = _format(start);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _slowTimer?.cancel();
    _terms.dispose();
    _privacy.dispose();
    _phone.dispose();
    _focus.dispose();
    super.dispose();
  }

  TextEditingValue _format(String raw) =>
      IndianPhoneFormatter(onForeign: (f) => _foreign = f)
          .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: raw));

  // ---- what the number is -------------------------------------------------------------------------------------

  PhoneParse get _parse => _foreign ? const PhoneBad(PhoneProblem.notIndian) : parseIndianPhone(_phone.text);
  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '');
  NumberIssue? get _issue => numberIssue(_phone.text, foreign: _foreign, asked: _asked);
  bool get _waiting => _retryLeft != null;
  bool get _locked => _phase == _Phase.sending || _phase == _Phase.sent;

  /// The digits typed so far, for the other door (GI-117).
  String get _digitsSoFar {
    final p = _parse;
    return p is PhoneOk ? p.national : _digits;
  }

  void _changed() {
    setState(() {
      _asked = false;
      _error = null;
      if (_phase == _Phase.queued) _phase = _Phase.typing; // a changed number isn't the one that was waiting
    });
  }

  void _foreignPaste(bool foreign) {
    if (foreign == _foreign) return;
    setState(() {
      _foreign = foreign;
      _asked = false;
    });
  }

  // ---- this phone's number (G3-04) ----------------------------------------------------------------------------

  Future<void> _fromPhone() async {
    final picked = await ref.read(phoneHintProvider).pick();
    if (!mounted) return;
    setState(() => _hintTried = true);
    if (picked == null) {
      _focus.requestFocus(); // nothing picked: type it instead
      return;
    }
    setState(() {
      _phone.value = _format(picked);
      _asked = false;
      _error = null;
    });
  }

  // ---- sending ------------------------------------------------------------------------------------------------

  /// Send code: names what's wrong, waits while offline, or sends once.
  Future<void> _send() async {
    if (_phase != _Phase.typing && _phase != _Phase.queued) return; // GI-24: one request at a time
    if (_waiting) return;
    final p = _parse;
    if (p is! PhoneOk) {
      setState(() => _asked = true); // the line names it, and a screen reader hears it (a live region)
      return;
    }
    final online = ref.read(onlineProvider).value ?? true;
    if (!online) {
      _focus.unfocus();
      setState(() => _phase = _Phase.queued); // G3-05: sent when the phone is back
      return;
    }
    _focus.unfocus();
    setState(() {
      _phase = _Phase.sending;
      _error = null;
      _slow = false;
    });
    _slowTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _slow = true);
    });
    final result = await ref.read(phoneCodeSenderProvider).send(p, create: widget.door.creates);
    _slowTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _slow = false;
      switch (result) {
        case CodeSent():
          _phase = _Phase.sent;
          _sentTo = p;
          _sentAt = clock.now();
        case SendWait(:final wait):
          _phase = _Phase.typing;
          if (wait == null) {
            _error = SendCopy.tooManyLater;
          } else {
            _startWait(wait);
          }
        case SendFailed(:final message):
          _phase = _Phase.typing;
          _error = message;
      }
    });
    if (result is CodeSent) {
      ref.read(launchStoreProvider).setPendingCode(PendingCode(e164: p.e164, sentAt: _sentAt!, door: widget.door.wire));
      widget.onCodeSent?.call(p);
      await _openCode(p);
    }
  }

  /// A beat of "Code sent", then the code screen.
  Future<void> _openCode(PhoneOk p) async {
    final open = widget.openCode;
    if (open == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted || _phase != _Phase.sent) return;
    final result = await open(CodeArrival(phone: p, sentAt: _sentAt!, door: widget.door));
    if (!mounted) return;
    setState(() {
      _phase = _Phase.typing; // the number stays, ready to send again or change (GI-30)
      _sentTo = null;
    });
    if (result == 'change') _focus.requestFocus();
    if (result == 'create') widget.onOtherDoor?.call(p.national); // Sign in's "Create an account" (GI-34)
  }

  void _startWait(Duration wait) {
    _retryLeft = math.max(1, (wait.inMilliseconds / 1000).ceil());
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        final left = _retryLeft! - 1;
        _retryLeft = left > 0 ? left : null;
        if (left <= 0) timer.cancel();
      });
    });
  }

  void _back() {
    final back = widget.onBack;
    if (back != null) return back();
    Navigator.of(context).maybePop();
  }

  /// The live line under the field, and whether it names a problem.
  (String?, bool) _line(bool online) {
    final sent = _sentTo;
    if (_phase == _Phase.sent && sent != null) return (PzNumberCopy.sentTo(sent), false);
    if (_phase == _Phase.sending) return (_slow ? PzNumberCopy.slow : null, false);
    final issue = _issue;
    if (issue != null) return (issue.text, true);
    final left = _retryLeft;
    if (left != null) return (SendCopy.tooMany(Duration(seconds: left)), false); // waiting, not a mistake
    final e = _error;
    if (e != null) return (e, true);
    if (!online) return (PzNumberCopy.offline, false);
    if (_parse is PhoneOk) return (PzNumberCopy.valid, false);
    return (null, false);
  }

  // ---- Google (GI-37) -----------------------------------------------------------------------------------------

  Future<void> _google() async {
    final google = ref.read(googleAuthProvider);
    if (!google.ready) {
      setState(() => _googleSoon = true);
      return;
    }
    if (_googleBusy) return; // one tap, one sheet
    setState(() {
      _googleBusy = true;
      _googleFailed = false;
    });
    final result = await google.signIn();
    if (!mounted) return;
    setState(() {
      _googleBusy = false;
      _googleFailed = result is GoogleFailed;
    });
    if (result is GoogleSignedIn) widget.onGoogle?.call();
  }

  // ---- layout -------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final online = ref.watch(onlineProvider).value ?? true;
    ref.listen(onlineProvider, (_, next) {
      if (next.value == true && _phase == _Phase.queued) _send(); // back online: the waiting code goes (G3-05)
    });
    final hint = ref.watch(phoneHintProvider);
    final (line, bad) = _line(online);
    final valid = _parse is PhoneOk;
    final door = widget.door;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);

    final Widget action = switch (_phase) {
      _Phase.sent => CapsuleButton(
        label: PzNumberCopy.sent,
        icon: RisoGlyph.check,
        large: true,
        expand: true,
        onPressed: () {},
      ),
      _Phase.sending => CapsuleButton(
        label: PzNumberCopy.sending,
        large: true,
        expand: true,
        onPressed: null,
        busy: true,
      ),
      _Phase.queued => CapsuleButton(
        label: PzNumberCopy.queued,
        icon: RisoGlyph.clock,
        large: true,
        expand: true,
        onPressed: () {},
      ),
      _Phase.typing => CapsuleButton(
        label: PzNumberCopy.send,
        large: true,
        expand: true,
        onPressed: (_digits.isEmpty && !_foreign) || _waiting ? null : _send,
      ),
    };

    final showHint = hint.available && !_hintTried && _phone.text.isEmpty && _phase == _Phase.typing;
    final other = widget.onOtherDoor;

    return FlowStepScaffold(
      onBack: _back,
      step: door == Door.signIn ? null : 0,
      total: door == Door.signIn ? null : 5,
      question: PzNumberCopy.questionFor(door),
      line: PzNumberCopy.lineFor(door),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: showHint
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(
                        label: PzNumberCopy.fromPhone,
                        icon: RisoGlyph.phone,
                        tone: CapsuleTone.white,
                        onPressed: _fromPhone,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          _NumberCard(
            controller: _phone,
            focusNode: _focus,
            locked: _locked,
            bad: _issue != null,
            valid: valid,
            onForeign: _foreignPaste,
            onChanged: _changed,
            onSubmitted: _send,
          ),
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: line == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10, left: 4),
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
                              key: const ValueKey('number-line'),
                              style: PorcelainText.sub.copyWith(color: bad ? c.errorDeep : c.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: Container(height: 1, color: c.hairline)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(PzNumberCopy.or, style: PorcelainText.caption.copyWith(color: c.muted)),
              ),
              Expanded(child: Container(height: 1, color: c.hairline)),
            ],
          ),
          const SizedBox(height: 18),
          CapsuleButton(
            label: PzNumberCopy.google,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            busy: _googleBusy,
            onPressed: _locked || _googleBusy ? null : _google,
          ),
          if (_googleFailed)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                liveRegion: true,
                child: Text(PzNumberCopy.googleFailed, style: PorcelainText.sub.copyWith(color: c.errorDeep)),
              ),
            )
          else if (door == Door.signIn && ref.watch(googleAuthProvider).ready)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(PzNumberCopy.googleSeparate, style: PorcelainText.sub.copyWith(color: c.muted)),
            ),
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _googleSoon
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: const SoonCard(title: PzNumberCopy.googleSoon, line: PzNumberCopy.googleSoonLine),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (door != Door.partner && other != null) ...[
            const SizedBox(height: 8),
            _OtherDoor(signIn: door == Door.signIn, onTap: _locked ? null : () => other(_digitsSoFar)),
          ],
        ],
      ),
      action: action,
      footer: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: PzNumberCopy.termsLead),
            TextSpan(
              text: PzNumberCopy.terms,
              recognizer: widget.onTerms == null ? null : _terms,
              style: widget.onTerms == null ? null : TextStyle(color: c.ink, decoration: TextDecoration.underline),
            ),
            const TextSpan(text: PzNumberCopy.and),
            TextSpan(
              text: PzNumberCopy.privacy,
              recognizer: _privacy,
              style: TextStyle(color: c.ink, decoration: TextDecoration.underline),
            ),
            const TextSpan(text: '.'),
          ],
        ),
        textAlign: TextAlign.center,
        style: PorcelainText.caption.copyWith(color: c.muted),
      ),
    );
  }
}

/// The white card: +91, a hairline, the number in tabular figures and a check when it looks right. Its ring is
/// `hairline-strong`, ink while typing, `error-deep` when the line names a problem.
class _NumberCard extends StatelessWidget {
  const _NumberCard({
    required this.controller,
    required this.focusNode,
    required this.locked,
    required this.bad,
    required this.valid,
    required this.onForeign,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool locked;
  final bool bad;
  final bool valid;
  final ValueChanged<bool> onForeign;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  static const _digits = TextStyle(
    fontFamily: PorcelainFonts.sans,
    fontSize: 20,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: 1,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// How far the number may grow with large text and still fit on one line (GI-60): +91, its gaps and hairline,
  /// ten digits, the check.
  static double _fit(double width, TextScaler asked) {
    final probe = TextPainter(
      text: const TextSpan(
        children: [
          TextSpan(text: '+91', style: _digits),
          TextSpan(text: '00000 00000', style: _digits),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final atOne = probe.width + 2;
    probe.dispose();
    final room = width - 18 * 2 - 14 * 2 - 1 - 10 - 22;
    final want = asked.scale(20) / 20;
    return math.max(1.0, math.min(want, room / atOne));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final focused = focusNode.hasFocus && !locked;
    final ring = bad
        ? c.errorDeep
        : focused
        ? c.ink
        : c.hairlineStrong;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = _fit(box.maxWidth, MediaQuery.textScalerOf(context));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: locked ? null : focusNode.requestFocus,
          child: AnimatedContainer(
            duration: quick,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ring, width: focused || bad ? 1.5 : 1),
              boxShadow: p.shadows.floatCard,
            ),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Text('+91', style: _digits.copyWith(color: locked ? c.muted : c.ink, letterSpacing: 0)),
                  ),
                  const SizedBox(width: 14),
                  Container(width: 1, height: 26, color: c.hairlineStrong),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Semantics(
                      label: PzNumberCopy.fieldLabel,
                      child: Material(
                        type: MaterialType.transparency,
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          readOnly: locked,
                          enableInteractiveSelection: !locked,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.telephoneNumberNational, AutofillHints.telephoneNumber],
                          inputFormatters: [IndianPhoneFormatter(onForeign: onForeign)],
                          style: _digits.copyWith(color: locked ? c.muted : c.ink),
                          cursorColor: c.ink,
                          cursorWidth: 2,
                          cursorHeight: 26,
                          cursorRadius: const Radius.circular(1),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: PzNumberCopy.placeholder,
                            hintStyle: PorcelainText.body.copyWith(color: c.muted),
                          ),
                          onChanged: (_) => onChanged(),
                          onSubmitted: (_) => onSubmitted(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedScale(
                    duration: porcelainMotion(context)
                        ? const Duration(milliseconds: 320)
                        : const Duration(microseconds: 1),
                    curve: valid ? Curves.easeOutBack : Curves.easeIn,
                    scale: valid ? 1 : 0,
                    child: ExcludeSemantics(child: RisoIcon(RisoGlyph.check, size: 22, color: c.ink)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Already have an account? Sign in" or "New here? Get started", read as one link.
class _OtherDoor extends StatelessWidget {
  const _OtherDoor({required this.signIn, required this.onTap});

  final bool signIn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final lead = signIn ? PzNumberCopy.newHere : PzNumberCopy.haveAccount;
    final door = signIn ? PzNumberCopy.getStarted : PzNumberCopy.signIn;
    return Pressable(
      onTap: onTap,
      semanticLabel: '$lead$door',
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
          child: Center(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: lead,
                    style: PorcelainText.label.copyWith(color: c.muted),
                  ),
                  TextSpan(
                    text: door,
                    style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
