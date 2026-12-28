import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../core/porcelain/widgets.dart';
import '../../screens/kit.dart' show PzInput;
import '../../shared/legal.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/living_a.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;
import '../trust/trust.dart' show MyHold, grievanceServiceProvider;
import 'account.dart';

/// Words on the account screens.
abstract final class AccountCopy {
  // opening your account (after the code, or at launch with nothing saved on this phone)
  static const opening = 'Opening your account';
  static const openingLede = 'Just a moment.';
  static const couldNot = 'Couldn’t open your account';
  static const couldNotLede = 'We couldn’t reach ApneDoctors just now. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const signOut = 'Sign out';

  // GI-14
  static const hold = 'Your account is on hold';
  static String holdWhy(String reason) => 'Why: $reason';
  static const holdLede = 'While it’s on hold, ApneDoctors can’t be used with this account.';
  static const holdAsk =
      'To ask about it, write to our grievance officer, ${Legal.grievanceOfficer}, at '
      '${Legal.grievanceEmailShown}.';
  static const emergency = 'In an emergency, call 112.';
  static const appealAsk = 'Think it’s a mistake? Tell the team why, once. Someone who didn’t place the hold decides.';
  static const appealHint = 'Why it should be lifted';
  static const appealSend = 'Send my appeal';
  static const appealShort = 'Write a little more, so the team understands.';
  static const appealSent = 'Your appeal is with the team. Someone who didn’t place the hold decides.';
  static String appealKept(String why) => 'The team kept the hold: “$why”';

  // GI-13
  static const deletion = 'Your account is set to be deleted';
  static String deletionOn(DateTime on) => 'It will be deleted on ${istDate(on)}. Until then, you can keep it.';
  static const keep = 'Keep my account';
  static const keeping = 'Keeping it';
  static const continueDeletion = 'Continue deletion';

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// A date as India reads it: "12 December 2026" (IST).
  static String istDate(DateTime t) {
    final d = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }
}

/// The frame every account screen shares, in Porcelain (6d, the system pages): the a in its white disc on three soft
/// rings, the headline in sentence case, the words under it, and the actions docked at the foot. It all scrolls as
/// one page at large text (GI-119); the rings are drawn once and nothing moves with reduced motion.
class _AccountPage extends StatelessWidget {
  const _AccountPage({
    required this.mood,
    required this.headline,
    required this.body,
    required this.actions,
    this.kind = PorcelainKind.later,
  });
  final AMood mood;
  final String headline;
  final List<Widget> body;
  final List<Widget> actions;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final pal = kind.palette(c);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final d = big ? 132.0 : 168.0;
    final disc = ExcludeSemantics(
      child: SizedBox.square(
        dimension: d,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Rings(fill: pal.fill, print: pal.print),
                ),
              ),
            ),
            Container(
              width: d * .5,
              height: d * .5,
              decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatOrb),
              alignment: Alignment.center,
              child: LivingA(mood: mood, size: d * .25, eyes: c.brandEyes),
            ),
          ],
        ),
      ),
    );
    return PorcelainPage(
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: FillColumn(
            minHeight: box.maxHeight,
            top: Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 28, PorcelainSpace.s5, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Entrance(index: 0, child: Center(child: disc)),
                  const SizedBox(height: 24),
                  Entrance(
                    index: 1,
                    child: Semantics(
                      header: true,
                      child: Text(
                        headline,
                        textAlign: TextAlign.center,
                        style: PorcelainText.greeting.copyWith(color: c.ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Entrance(
                    index: 2,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                  ),
                ],
              ),
            ),
            bottom: Entrance(
              index: 3,
              child: Padding(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 12, PorcelainSpace.s5, math.max(16, mq.padding.bottom)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: actions),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  const _Rings({required this.fill, required this.print});
  final Color fill;
  final Color print;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    for (final (i, f) in const [1.0, .8, .62].indexed) {
      canvas.drawCircle(o, r * f, Paint()..color = fill.withValues(alpha: .28 + i * .2));
      canvas.drawCircle(
        o + Offset(1.5 * (i + 1), 1.5 * (i + 1)),
        r * f - .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = print.withValues(alpha: .45),
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.fill != fill || old.print != print;
}

/// A paragraph on an account screen: ink when it matters most, muted otherwise; centred like the headline.
class _Words extends StatelessWidget {
  const _Words(this.text, {this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: PorcelainText.body.copyWith(color: strong ? c.ink : c.muted),
      ),
    );
  }
}

/// The one main action: an ink capsule (white when it isn't the page's main one).
Widget _capsule(String label, VoidCallback? onPressed, {bool busy = false, bool white = false}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: CapsuleButton(
    label: label,
    tone: white ? CapsuleTone.white : CapsuleTone.ink,
    expand: true,
    busy: busy,
    onPressed: onPressed,
  ),
);

/// A quiet way out, 48 px tall.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: TextLink(label: label, onPressed: onTap),
  );
}

/// Opening your account: asks the account where to go, by itself, once; if it can't be reached, says so and offers
/// Try again and Sign out (GI-114). Never sends anyone to About you by guess.
class OpeningAccountScreen extends ConsumerStatefulWidget {
  const OpeningAccountScreen({super.key, required this.onLoaded, required this.onSignOut});

  /// The account answered.
  final ValueChanged<AccountView> onLoaded;

  /// Signed out (the way out when the account can't be reached).
  final VoidCallback onSignOut;

  @override
  ConsumerState<OpeningAccountScreen> createState() => _OpeningAccountScreenState();
}

class _OpeningAccountScreenState extends ConsumerState<OpeningAccountScreen> {
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Timer(Duration.zero, _load);
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final r = await ref.read(accountServiceProvider).load();
    if (!mounted) return;
    switch (r) {
      case AccountLoaded(:final view):
        ref.read(accountReachProvider.notifier).set(true);
        widget.onLoaded(view);
      case AccountGone():
        widget.onSignOut();
      case AccountUnreachable():
        HapticFeedback.lightImpact();
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) => _AccountPage(
    kind: PorcelainKind.visit,
    mood: _failed ? AMood.worried : AMood.breathing,
    headline: _failed ? AccountCopy.couldNot : AccountCopy.opening,
    body: [Semantics(liveRegion: true, child: _Words(_failed ? AccountCopy.couldNotLede : AccountCopy.openingLede))],
    actions: [
      if (_failed) ...[
        _capsule(AccountCopy.tryAgain, _load),
        _Quiet(label: AccountCopy.signOut, onTap: widget.onSignOut),
      ],
    ],
  );
}

/// GI-14 Account on hold: the reason in the server's own words, how to ask about it, 112 for an emergency, Sign out;
/// and (X16) one appeal in their own words once the server says the team placed it, with what became of it.
class OnHoldScreen extends ConsumerStatefulWidget {
  const OnHoldScreen({super.key, this.reason, required this.onSignOut});
  final String? reason;
  final VoidCallback onSignOut;

  @override
  ConsumerState<OnHoldScreen> createState() => _OnHoldScreenState();
}

class _OnHoldScreenState extends ConsumerState<OnHoldScreen> {
  final _appeal = TextEditingController();
  MyHold? _hold;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _appeal.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    try {
      final h = await ref.read(grievanceServiceProvider).hold();
      if (mounted && h != null) setState(() => _hold = h);
    } catch (_) {
      // nothing to show: the reason and the grievance officer stay
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_appeal.text.trim().length < 10) {
      setState(() => _error = AccountCopy.appealShort);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await ref.read(grievanceServiceProvider).appeal(_appeal.text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (r.ok) {
      await _read();
    } else {
      setState(() => _error = r.word == 'words_short' ? AccountCopy.appealShort : SendCopy.unreachable);
    }
  }

  @override
  Widget build(BuildContext context) {
    final why = (_hold?.why ?? widget.reason)?.trim();
    final h = _hold;
    return _AccountPage(
      mood: AMood.worried,
      headline: AccountCopy.hold,
      body: [
        if (why != null && why.isNotEmpty) _Words(AccountCopy.holdWhy(why), strong: true),
        const _Words(AccountCopy.holdLede),
        if (h != null && h.why != null) ...[
          if (h.keptReason case final k?)
            _Words(AccountCopy.appealKept(k), strong: true)
          else if (h.appeal != null)
            const _Words(AccountCopy.appealSent, strong: true)
          else ...[
            const _Words(AccountCopy.appealAsk),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PzInput(controller: _appeal, hint: AccountCopy.appealHint, lines: 4),
            ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(padding: const EdgeInsets.only(bottom: 10), child: _Words(_error!, strong: true)),
              ),
            _capsule(AccountCopy.appealSend, () => unawaited(_send()), busy: _sending, white: true),
            const SizedBox(height: 8),
          ],
        ],
        _Words(AccountCopy.holdAsk),
        const _Words(AccountCopy.emergency, strong: true),
      ],
      actions: [_capsule(AccountCopy.signOut, widget.onSignOut)],
    );
  }
}

/// GI-13 Set to be deleted: the date (IST), Keep my account (`keep_my_account`), or Continue deletion (signs out; the
/// deletion goes ahead on its date).
class DeletionScreen extends ConsumerStatefulWidget {
  const DeletionScreen({super.key, required this.on, required this.onKept, required this.onContinue});
  final DateTime on;

  /// The server kept the account.
  final VoidCallback onKept;
  final VoidCallback onContinue;

  @override
  ConsumerState<DeletionScreen> createState() => _DeletionScreenState();
}

class _DeletionScreenState extends ConsumerState<DeletionScreen> {
  bool _keeping = false;
  String? _error;

  Future<void> _keep() async {
    if (_keeping) return;
    setState(() {
      _keeping = true;
      _error = null;
    });
    final ok = await ref.read(accountServiceProvider).keep();
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      widget.onKept();
    } else {
      setState(() {
        _keeping = false;
        _error = SendCopy.unreachable;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _AccountPage(
    kind: PorcelainKind.now,
    mood: AMood.worried,
    headline: AccountCopy.deletion,
    body: [
      _Words(AccountCopy.deletionOn(widget.on), strong: true),
      if (_error != null) Semantics(liveRegion: true, child: _Words(_error!, strong: true)),
    ],
    actions: [
      _capsule(_keeping ? AccountCopy.keeping : AccountCopy.keep, _keep, busy: _keeping),
      _Quiet(label: AccountCopy.continueDeletion, onTap: widget.onContinue),
    ],
  );
}
