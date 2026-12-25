import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/legal.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/living_a.dart';
import '../../shared/widgets/primary_button.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;
import '../get_started/toran.dart';
import '../trust/trust.dart' show MyHold, grievanceServiceProvider;
import 'account.dart';

/// Words on the account screens.
abstract final class AccountCopy {
  // opening your account (after the code, or at launch with nothing saved on this phone)
  static const opening = 'opening your\naccount.';
  static const openingLede = 'Just a moment.';
  static const couldNot = 'couldn’t open\nyour account.';
  static const couldNotLede = 'We couldn’t reach ApneDoctors just now. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const signOut = 'Sign out';

  // GI-14
  static const hold = 'your account\nis on hold.';
  static String holdWhy(String reason) => 'Why: $reason';
  static const holdLede = 'While it’s on hold, ApneDoctors can’t be used with this account.';
  static const holdAsk =
      'To ask about it, write to our grievance officer, ${Legal.grievanceOfficer}, at '
      '${Legal.grievanceEmail}.';
  static const emergency = 'In an emergency, call 112.';
  static const appealAsk = 'Think it’s a mistake? Tell the team why, once. Someone who didn’t place the hold decides.';
  static const appealHint = 'Why it should be lifted';
  static const appealSend = 'Send my appeal';
  static const appealShort = 'Write a little more, so the team understands.';
  static const appealSent = 'Your appeal is with the team. Someone who didn’t place the hold decides.';
  static String appealKept(String why) => 'The team kept the hold: “$why”';

  // GI-13
  static const deletion = 'your account is set\nto be deleted.';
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

/// The frame every account screen shares: paper, the toran, the a in its seat beside a lowercase headline, words
/// under it, and the actions docked at the bottom. It scrolls at large text (GI-119); still with reduced motion.
class _AccountPage extends StatefulWidget {
  const _AccountPage({required this.mood, required this.headline, required this.body, required this.actions});
  final AMood mood;
  final String headline;
  final List<Widget> body;
  final List<Widget> actions;

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> with SingleTickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final room = mq.size.width - 2 * AdSpace.side;
    final h1 = HeadlineFit.fitted(KpType.h1(), widget.headline, room - 96);
    return ColoredBox(
      color: AdColors.paper,
      child: Stack(
        children: [
          Positioned(
            top: mq.padding.top,
            left: 0,
            right: 0,
            child: Toran(time: _clock, reduced: mq.disableAnimations),
          ),
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: FillColumn(
                minHeight: box.maxHeight,
                top: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 108, AdSpace.side, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              label: widget.headline.replaceAll('\n', ' '),
                              excludeSemantics: true,
                              child: MediaQuery.withClampedTextScaling(
                                maxScaleFactor: HeadlineFit.grow(h1, widget.headline, room - 96),
                                child: CssParagraph(widget.headline, style: h1),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ExcludeSemantics(child: LivingA(mood: widget.mood, size: 84)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ...widget.body,
                    ],
                  ),
                ),
                bottom: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, 0, AdSpace.side, math.max(16, mq.padding.bottom)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.actions),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A paragraph on an account screen.
class _Words extends StatelessWidget {
  const _Words(this.text, {this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: strong ? AdType.lede().copyWith(color: AdColors.ink) : AdType.lede()),
  );
}

/// A quiet text button, 48 px tall.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(child: Text(label, style: KpType.signInStrong)),
      ),
    ),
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
    mood: _failed ? AMood.worried : AMood.breathing,
    headline: _failed ? AccountCopy.couldNot : AccountCopy.opening,
    body: [Semantics(liveRegion: true, child: _Words(_failed ? AccountCopy.couldNotLede : AccountCopy.openingLede))],
    actions: [
      if (_failed) ...[
        PrimaryButton(label: AccountCopy.tryAgain, onPressed: _load),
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
              padding: const EdgeInsets.only(bottom: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AdColors.white,
                  border: Border.all(color: AdColors.fieldBorder),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextField(
                      controller: _appeal,
                      minLines: 2,
                      maxLines: 5,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      style: AdType.lede().copyWith(color: AdColors.ink),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        counterText: '',
                        hintText: AccountCopy.appealHint,
                        hintStyle: AdType.lede().copyWith(color: AdColors.placeholder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: KpType.help.copyWith(color: AdColors.errorText)),
                ),
              ),
            PrimaryButton(label: AccountCopy.appealSend, loading: _sending, onPressed: () => unawaited(_send())),
            const SizedBox(height: 12),
          ],
        ],
        _Words(AccountCopy.holdAsk),
        const _Words(AccountCopy.emergency, strong: true),
      ],
      actions: [PrimaryButton(label: AccountCopy.signOut, tone: ButtonTone.ink, onPressed: widget.onSignOut)],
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
    mood: AMood.worried,
    headline: AccountCopy.deletion,
    body: [
      _Words(AccountCopy.deletionOn(widget.on), strong: true),
      if (_error != null)
        Semantics(
          liveRegion: true,
          child: Text(_error!, style: KpType.help.copyWith(color: AdColors.errorText)),
        ),
    ],
    actions: [
      PrimaryButton(label: AccountCopy.keep, busyLabel: AccountCopy.keeping, loading: _keeping, onPressed: _keep),
      _Quiet(label: AccountCopy.continueDeletion, onTap: widget.onContinue),
    ],
  );
}
