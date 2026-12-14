// PP. The parent's phone (plan/deep/01-getting-in.md, PP; look 6a: a web page in Porcelain, no bar, the lockup at top,
// "Opened from a text"). The okay slip the teen sent lands in the parent's hands: the same slip, with what a yes opens
// and what stays the teen's own. The parent says who they are and their word is written on the slip's line; a code to
// this number signs it on the slip itself (PP-01: someone else's phone never gets the code); the stamp comes down. Not
// this time is calm and can be undone (PP-02).
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/get_started/pz_code.dart' show CodeTiles, CodeLook;
import '../kit.dart';
import 'p1_okay_slip.dart';

enum ParentStep { read, code, okayed, notNow }

/// Who the parent is to the teen; the plan's three.
enum Relation {
  mother('Mother', 'mother'),
  father('Father', 'father'),
  guardian('Guardian', 'legal guardian');

  const Relation(this.word, this.said);

  /// On the capsule and the slip.
  final String word;

  /// In "I’m his …".
  final String said;
}

class ParentPage extends StatefulWidget {
  const ParentPage({super.key, this.step = ParentStep.read, this.relation});

  final ParentStep step;
  final Relation? relation;

  @override
  State<ParentPage> createState() => _ParentPageState();
}

class _ParentPageState extends State<ParentPage> {
  late var _step = widget.step;
  late var _who = widget.relation;
  var _nudges = 0;
  var _look = CodeLook.typing;
  final _code = TextEditingController();
  final _focus = FocusNode();
  final _pickKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _code.addListener(_typed);
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _moving => porcelainMotion(context);

  void _agree() {
    if (_who == null) {
      // Never a dead button: it shows where the answer goes.
      HapticFeedback.lightImpact();
      setState(() => _nudges++);
      final pick = _pickKey.currentContext;
      if (pick != null) {
        Scrollable.ensureVisible(
          pick,
          // only when it's out of sight, above the dock
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: _moving ? PorcelainTimes.quick : Duration.zero,
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _step = ParentStep.code;
      _look = CodeLook.typing;
      _code.clear();
    });
    Future.delayed(_moving ? const Duration(milliseconds: 450) : Duration.zero, () {
      if (mounted && _step == ParentStep.code) _focus.requestFocus();
    });
  }

  /// The sixth digit checks it; the stamp comes down once it's right (sample: any six digits are right).
  void _typed() {
    if (_step != ParentStep.code || _look != CodeLook.typing || _code.text.length < CodeTiles.length) {
      if (mounted) setState(() {});
      return;
    }
    setState(() => _look = CodeLook.checking);
    _focus.unfocus();
    Future.delayed(Duration(milliseconds: _moving ? 900 : 200), () {
      if (!mounted) return;
      setState(() => _look = CodeLook.verified);
      Future.delayed(Duration(milliseconds: _moving ? 650 : 0), () {
        if (mounted) setState(() => _step = ParentStep.okayed);
      });
    });
  }

  void _notNow() {
    HapticFeedback.selectionClick();
    setState(() => _step = ParentStep.notNow);
  }

  void _again() => setState(() {
    _step = ParentStep.read;
    _look = CodeLook.typing;
    _code.clear();
  });

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final quick = _moving ? PorcelainTimes.quick : const Duration(microseconds: 1);
    final (headline, line) = switch (_step) {
      ParentStep.read => ('A slip from $slipWho', 'He’s $slipAge, so India’s law asks a parent first.'),
      ParentStep.code => ('Check it’s you', 'We’ve texted a code to +91 $slipNumber.'),
      ParentStep.okayed => ('Thank you.\n$slipWho can start.', 'We’ve told him. Change it any time.'),
      ParentStep.notNow => ('Okay, not this time', 'We’ll let $slipWho know, kindly. He can ask again tomorrow.'),
    };
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            // the page fades under the dock, so what's below reads as more to see, never as cut off
            child: ShaderMask(
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.ink, c.ink, c.ink.withValues(alpha: 0)],
                stops: [0, 1 - 28 / math.max(r.height, 56), 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  PorcelainSpace.s5,
                  math.max(mq.padding.top, 16) + 6,
                  PorcelainSpace.s5,
                  24,
                ),
                children: [
                  const Entrance(index: 0, child: _WebTop()),
                  const SizedBox(height: 30),
                  _Swap(
                    id: _step,
                    duration: quick,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Entrance(
                          index: 1,
                          child: Semantics(
                            header: true,
                            child: Text(headline, style: PorcelainText.greeting.copyWith(color: c.ink)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Entrance(
                          index: 2,
                          child: Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  Entrance(
                    index: 3,
                    child: OkaySlip(
                      label: 'Okay slip from $slipWho, $slipAge',
                      okayed: _step == ParentStep.okayed,
                      opens: _step == ParentStep.read || _step == ParentStep.okayed,
                      stub: _Stub(step: _step, who: _who, look: _look, code: _code, focus: _focus, nudges: _nudges),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Entrance(
                    index: 4,
                    child: AnimatedSize(
                      duration: _moving ? const Duration(milliseconds: 380) : const Duration(microseconds: 1),
                      curve: Curves.easeInOutCubic,
                      alignment: Alignment.topCenter,
                      child: _Swap(id: _step, duration: quick, child: _below(c)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              PorcelainSpace.s5,
              8,
              PorcelainSpace.s5,
              math.max(mq.viewInsets.bottom, mq.padding.bottom) + 20,
            ),
            child: _Swap(id: _step, duration: quick, child: _dock(c)),
          ),
        ],
      ),
    );
  }

  /// What sits under the slip at each step.
  Widget _below(PorcelainColors c) => switch (_step) {
    ParentStep.read => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WhoPick(
          key: _pickKey,
          chosen: _who,
          nudges: _nudges,
          onPick: (r) {
            HapticFeedback.selectionClick();
            setState(() => _who = r);
          },
        ),
        const SizedBox(height: 18),
        const StaysTheirs(title: 'Stays his', line: 'His private space, anonymous questions, what he tells a doctor.'),
        const SizedBox(height: 12),
        Text(
          'You’ll see that he’s okayed, and only what he chooses to share with you. It ends on his 18th birthday. '
          'Asked under India’s Digital Personal Data Protection Act, 2023.',
          style: PorcelainText.sub.copyWith(color: c.muted),
        ),
      ],
    ),
    ParentStep.code => Text(
      _look == CodeLook.typing ? 'Didn’t get it? You can ask for another in 0:42.' : '',
      style: PorcelainText.sub.copyWith(color: c.muted),
    ),
    ParentStep.okayed => Text(
      'Kept as proof under India’s data law: this number, that you’re his ${(_who ?? Relation.mother).said}, '
      'and the time.',
      style: PorcelainText.sub.copyWith(color: c.muted),
    ),
    ParentStep.notNow => Text(
      'Nothing opens for him till a parent says okay.',
      style: PorcelainText.sub.copyWith(color: c.muted),
    ),
  };

  Widget _dock(PorcelainColors c) => switch (_step) {
    ParentStep.read => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CapsuleButton(
          label: _who == null ? 'I agree' : 'I’m his ${_who!.said}. I agree',
          onPressed: _agree,
          large: true,
          expand: true,
        ),
        TextLink(label: 'Not this time', onPressed: _notNow),
      ],
    ),
    ParentStep.code => Center(
      child: TextLink(label: 'Go back', onPressed: _again),
    ),
    ParentStep.okayed => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        'You can close this page.',
        textAlign: TextAlign.center,
        style: PorcelainText.sub.copyWith(color: c.muted),
      ),
    ),
    ParentStep.notNow => Center(
      child: TextLink(label: 'I tapped this by mistake', onPressed: _again),
    ),
  };
}

/// A cross-fade keyed on the step, the old part leaving from where it stood.
class _Swap extends StatelessWidget {
  const _Swap({required this.id, required this.duration, required this.child});

  final Object id;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: duration,
    switchInCurve: Curves.easeOut,
    switchOutCurve: Curves.easeIn,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: p),
        ?current,
      ],
    ),
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}

/// A web page, no app bar: the lockup at left, where it was opened from at right.
class _WebTop extends StatelessWidget {
  const _WebTop();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Row(
      children: [
        Semantics(
          label: 'ApneDoctors',
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AMark(size: 28),
                Transform.translate(
                  offset: const Offset(-3, 1),
                  child: Text(
                    'pneDoctors',
                    textScaler: TextScaler.noScaling,
                    style: PorcelainText.wordmark.copyWith(fontSize: 20, height: 1.2, letterSpacing: -.6, color: c.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Opened from a text',
            textAlign: TextAlign.right,
            style: PorcelainText.caption.copyWith(color: c.muted),
          ),
        ),
      ],
    );
  }
}

/// Below the tear, the parent's half: who they are written on the line, the circle for their okay, and while they sign,
/// the code typed straight onto the slip.
class _Stub extends StatelessWidget {
  const _Stub({
    required this.step,
    required this.who,
    required this.look,
    required this.code,
    required this.focus,
    required this.nudges,
  });

  final ParentStep step;
  final Relation? who;
  final CodeLook look;
  final TextEditingController code;
  final FocusNode focus;
  final int nudges;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final label = slipLabel(c);
    final big = slipBig(c);
    final moving = porcelainMotion(context);
    final (caps, capsColour) = switch (step) {
      ParentStep.okayed => ('OKAYED AT 10:31', c.mintDeep),
      ParentStep.notNow => ('ANSWERED AT 10:31', c.muted),
      _ => ('I AM HIS', c.muted),
    };
    final w = who;
    final Widget written = step == ParentStep.notNow
        ? Text(
            'Not now',
            key: const ValueKey('no'),
            style: big.copyWith(color: c.muted),
          )
        : w == null
        ? _Blank(nudged: nudges > 0, key: const ValueKey('blank'))
        : Text(w.word, key: ValueKey(w), style: big);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: moving ? PorcelainTimes.quick : const Duration(microseconds: 1),
                      child: Text(
                        caps,
                        key: ValueKey(caps),
                        style: label.copyWith(color: capsColour),
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: moving ? const Duration(milliseconds: 320) : const Duration(microseconds: 1),
                      // the old word goes quickly, so the two never sit on top of each other
                      reverseDuration: moving ? const Duration(milliseconds: 90) : const Duration(microseconds: 1),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                      child: written,
                    ),
                    if (step == ParentStep.okayed)
                      Text('checked with a code', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StampSpot(
                look: switch (step) {
                  ParentStep.read => StampLook.empty,
                  ParentStep.code => StampLook.waiting,
                  ParentStep.okayed => StampLook.landed,
                  ParentStep.notNow => StampLook.declined,
                },
                words: step == ParentStep.code ? 'sign\nbelow' : 'your\nokay',
              ),
            ],
          ),
          AnimatedSize(
            duration: moving ? const Duration(milliseconds: 420) : const Duration(microseconds: 1),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: step != ParentStep.code
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 16, right: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          look == CodeLook.verified ? 'SIGNED' : 'SIGN WITH THE CODE',
                          style: label.copyWith(color: look == CodeLook.verified ? c.mintDeep : c.lilacDeep),
                        ),
                        const SizedBox(height: 8),
                        CodeTiles(controller: code, focusNode: focus, look: look),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The empty line where their word will be written; nudged, it glows lilac and says where to tap.
class _Blank extends StatelessWidget {
  const _Blank({super.key, required this.nudged});

  final bool nudged;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final big = slipBig(c);
    return AnimatedContainer(
      duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
      padding: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: nudged ? c.lilacDeep : c.hairlineStrong, width: 1.5)),
      ),
      child: Text(
        nudged ? 'tap below' : '          ',
        style: big.copyWith(color: c.lilacDeep, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Mother, Father, Guardian: three capsules in a row (stacked when text is large). Nudged, they give a small shake.
class _WhoPick extends StatefulWidget {
  const _WhoPick({super.key, required this.chosen, required this.nudges, required this.onPick});

  final Relation? chosen;
  final int nudges;
  final ValueChanged<Relation> onPick;

  @override
  State<_WhoPick> createState() => _WhoPickState();
}

class _WhoPickState extends State<_WhoPick> with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(_WhoPick old) {
    super.didUpdateWidget(old);
    if (widget.nudges != old.nudges && porcelainMotion(context)) _shake.forward(from: 0);
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  static double _nudge(double t) {
    const xs = [0.0, -7.0, 6.0, -3.0, 0.0];
    final p = t * 4;
    final i = math.min(3, p.floor());
    final f = Curves.easeInOut.transform(p - i);
    return xs[i] + (xs[i + 1] - xs[i]) * f;
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final capsules = [
      for (final r in Relation.values)
        _WhoCapsule(relation: r, chosen: widget.chosen == r, onTap: () => widget.onPick(r)),
    ];
    return Semantics(
      container: true,
      label: 'Who are you to $slipWho?',
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(offset: Offset(_nudge(_shake.value), 0), child: child),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Who are you to $slipWho?',
              style: PorcelainText.row.copyWith(
                color: widget.nudges > 0 && widget.chosen == null ? c.lilacDeep : c.ink,
              ),
            ),
            const SizedBox(height: 10),
            if (stacked)
              for (final (i, k) in capsules.indexed) ...[if (i > 0) const SizedBox(height: 8), k]
            else
              Row(
                children: [
                  for (final (i, k) in capsules.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: k)],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _WhoCapsule extends StatelessWidget {
  const _WhoCapsule({required this.relation, required this.chosen, required this.onTap});

  final Relation relation;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      child: Pressable(
        onTap: onTap,
        semanticLabel: relation.word,
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: PorcelainSize.buttonH),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: chosen ? c.lilacPrint : c.hairline)),
            color: chosen ? c.lilac : c.card,
            shadows: chosen ? const [] : p.shadows.floatChrome,
          ),
          child: Text(
            relation.word,
            textAlign: TextAlign.center,
            style: PorcelainText.row.copyWith(
              color: chosen ? c.lilacDeep : c.ink,
              fontWeight: chosen ? FontWeight.w800 : null,
            ),
          ),
        ),
      ),
    );
  }
}
