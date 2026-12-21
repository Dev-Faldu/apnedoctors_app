// G11. A parent says yes: the teen's side (plan/deep/01-getting-in.md, G11; look 6a). Every Indian teen knows the
// permission slip. Here it is: one okay slip with what a yes opens, a "To" line for a parent's number, and a dashed
// circle waiting for their stamp. Under it, plainly, what a parent never sees. Sent, the same slip waits with a live
// dot; okayed, the stamp lands. The message goes from the teen's own phone (WhatsApp or a text), never from us.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/indian_phone.dart';
import '../kit.dart';
import 'p1_okay_slip.dart';

enum OkayStage { ask, sent, okayed }

class ParentYes extends StatefulWidget {
  const ParentYes({super.key, this.stage = OkayStage.ask});

  final OkayStage stage;

  @override
  State<ParentYes> createState() => _ParentYesState();
}

class _ParentYesState extends State<ParentYes> {
  late var _stage = widget.stage;

  void _send() {
    HapticFeedback.lightImpact();
    setState(() => _stage = OkayStage.sent);
  }

  @override
  Widget build(BuildContext context) {
    if (LiveWorld.maybeOf(context) != null) return const _LiveParentYes();
    final c = Porcelain.of(context).colors;
    final (question, line) = switch (_stage) {
      OkayStage.ask => ('Get a parent’s okay', 'You’re $slipAge. Indian law asks a parent to okay accounts under 18.'),
      OkayStage.sent => (
        'Waiting for their okay',
        'You’ll see it here the moment they answer. The ask stays open 7 days.',
      ),
      OkayStage.okayed => ('Mumma said okay', 'Doctors, medicines and posts are open for you now.'),
    };
    return FlowStepScaffold(
      onBack: () => back(context),
      step: 5,
      total: 5,
      page: _stage,
      question: question,
      line: line,
      action: switch (_stage) {
        OkayStage.ask => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CapsuleButton(label: 'Send on WhatsApp', onPressed: _send, large: true, expand: true),
            TextLink(label: 'Send as a text instead', onPressed: _send),
          ],
        ),
        OkayStage.sent => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CapsuleButton(label: 'Send again in 1:48', onPressed: null, large: true, expand: true),
            TextLink(label: 'See what they’ll see', onPressed: () => to(context, 'PP')),
          ],
        ),
        OkayStage.okayed => dock('Continue', () => to(context, 'G10')),
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OkaySlip(
            label: 'Okay slip for $slipWho, $slipAge',
            stub: _SlipStub(stage: _stage),
          ),
          const SizedBox(height: 16),
          if (_stage != OkayStage.okayed) ...[
            const StaysTheirs(
              title: 'Never shown to them',
              line: 'Your private space, anonymous questions, what you tell a doctor.',
            ),
            const SizedBox(height: 12),
            Text(
              _stage == OkayStage.ask
                  ? 'They’ll see that you’re okayed, and only what you choose to share with fam.'
                  : 'While you wait, Discover and SOS already work.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
          ] else
            Text(
              'Your private space, anonymous questions and what you say to a doctor stay yours. It ends on your 18th '
              'birthday.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
        ],
      ),
    );
  }
}

/// Below the tear: who it goes to, and the circle where their okay lands.
class _SlipStub extends StatelessWidget {
  const _SlipStub({required this.stage});

  final OkayStage stage;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final label = slipLabel(c);
    final big = slipBig(c);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 18, 16),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: switch (stage) {
                OkayStage.ask => Column(
                  key: const ValueKey('ask'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TO A PARENT', style: label),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('+91 ', style: big.copyWith(color: c.muted)),
                        Flexible(child: _NumberLine(style: big)),
                      ],
                    ),
                  ],
                ),
                OkayStage.sent => Column(
                  key: const ValueKey('sent'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const LiveDot(),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('SENT AT 10:12', style: label.copyWith(color: c.ink)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('+91 $slipNumber', style: big),
                    Text('on WhatsApp', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
                OkayStage.okayed => Column(
                  key: const ValueKey('okayed'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('OKAYED AT 10:31', style: label.copyWith(color: c.mintDeep)),
                    const SizedBox(height: 6),
                    Text('Mumma', style: big),
                    Text('your mother, checked with a code', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              },
            ),
          ),
          const SizedBox(width: 12),
          StampSpot(
            look: switch (stage) {
              OkayStage.ask => StampLook.empty,
              OkayStage.sent => StampLook.waiting,
              OkayStage.okayed => StampLook.landed,
            },
            words: stage == OkayStage.sent ? 'their\nokay\nlands here' : 'their\nokay',
          ),
        ],
      ),
    );
  }
}

/// The number written on the slip's line, as the teen types it.
class _NumberLine extends StatefulWidget {
  const _NumberLine({required this.style, this.controller, this.onDone});

  final TextStyle style;

  /// The real app's line (empty to start); the atlas writes the sample number.
  final TextEditingController? controller;
  final VoidCallback? onDone;

  @override
  State<_NumberLine> createState() => _NumberLineState();
}

class _NumberLineState extends State<_NumberLine> {
  late final _own = widget.controller == null ? TextEditingController(text: slipNumber) : null;
  final _focus = FocusNode();

  TextEditingController get _text => widget.controller ?? _own!;

  @override
  void dispose() {
    _own?.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairlineStrong, width: 1.5)),
      ),
      child: Stack(
        children: [
          ListenableBuilder(
            listenable: _text,
            builder: (context, _) => _text.text.isEmpty
                ? ExcludeSemantics(
                    child: Text('98••• •••••', style: widget.style.copyWith(color: c.faint)),
                  )
                : const SizedBox.shrink(),
          ),
          // one node for a screen reader: the field and its name together
          MergeSemantics(
            child: Semantics(
              label: 'Your parent’s mobile number',
              textField: true,
              child: EditableText(
                controller: _text,
                focusNode: _focus,
                style: widget.style,
                cursorColor: c.ink,
                backgroundCursorColor: c.muted,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')),
                  LengthLimitingTextInputFormatter(14),
                ],
                maxLines: 1,
                onSubmitted: (_) => widget.onDone?.call(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "10:12 am", the way the slip writes a time.
String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// G11 in the real app: the teen's own number line, the message sent from their own phone (WhatsApp or a text), and the
/// stamp landing only when the server says their parent okayed it (`my_parent_status`, read every 5 seconds while this
/// page is open). Nothing here is sample: the name and age are theirs, the times are when it happened.
class _LiveParentYes extends StatefulWidget {
  const _LiveParentYes();

  @override
  State<_LiveParentYes> createState() => _LiveParentYesState();
}

class _LiveParentYesState extends State<_LiveParentYes> {
  final _number = TextEditingController();
  var _stage = OkayStage.ask;
  var _sending = false;
  var _started = false;
  String? _note;

  /// Why they're asking again: their parent said not this time, or the ask ran out after 7 days.
  String? _again;
  String _sentTo = '';
  bool _whatsapp = true;
  DateTime? _sentAt, _okayedAt, _againAt;
  Timer? _poll, _tick;

  @override
  void initState() {
    super.initState();
    _number.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _check(first: true);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _number.dispose();
    super.dispose();
  }

  /// The ten digits once it's a mobile, else null.
  String? get _mobile => switch (parseIndianPhone(_number.text)) {
    PhoneOk(:final national) => national,
    _ => null,
  };

  String? _problem(LiveMe me) {
    final t = _number.text.replaceAll(RegExp(r'\D'), '');
    if (t.isEmpty) return null;
    final m = _mobile;
    if (m != null && m == me.ownDigits) return 'This needs to be your parent’s own number.';
    if (t.length >= 10 && m == null) {
      return t.startsWith('0') || RegExp(r'^[1-5]').hasMatch(t)
          ? 'That looks like a landline. Their okay comes with a code to a mobile.'
          : 'That doesn’t look like an Indian mobile number.';
    }
    return null;
  }

  /// Reads where the okay stands. The first read decides where the page opens (asked yesterday: waiting).
  Future<void> _check({bool first = false}) async {
    final live = LiveWorld.read(context);
    final now = await live?.parentNow?.call();
    if (!mounted || now == null) return;
    switch (now.state) {
      case LiveParentState.okayed || LiveParentState.notNeeded:
        if (_stage != OkayStage.okayed) {
          if (!first) HapticFeedback.mediumImpact();
          _poll?.cancel();
          setState(() {
            _stage = OkayStage.okayed;
            _okayedAt = DateTime.now();
            if (now.number.isNotEmpty) _sentTo = now.number;
          });
        }
      case LiveParentState.waiting:
        if (first) {
          setState(() {
            _stage = OkayStage.sent;
            _sentTo = now.number;
          });
          _watch();
        }
      case LiveParentState.notThisTime || LiveParentState.ranOut:
        _poll?.cancel();
        setState(() {
          _stage = OkayStage.ask;
          _again = now.state == LiveParentState.notThisTime
              ? 'Your parent said not this time. Talk to them, and ask again whenever you’re both ready.'
              : 'Asks last 7 days, and that one ran out. Ask again whenever you’re ready.';
          if (_number.text.isEmpty) _number.text = now.number;
        });
      case LiveParentState.none:
        break;
    }
  }

  void _watch() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_againAt == null || DateTime.now().isAfter(_againAt!)) _tick?.cancel();
      setState(() {});
    });
  }

  Future<void> _send({required bool whatsapp}) async {
    final live = LiveWorld.read(context);
    if (live == null || _sending) return;
    final m = _stage == OkayStage.sent ? _sentTo.replaceAll(' ', '') : _mobile;
    if (m == null || m.isEmpty) {
      setState(
        () => _note = _number.text.trim().isEmpty ? 'Write your parent’s mobile number on the slip first.' : null,
      );
      return;
    }
    if (_problem(live.me) != null) return;
    HapticFeedback.lightImpact();
    setState(() {
      _sending = true;
      _note = null;
    });
    final said = await live.save(AskParent(m, whatsapp: whatsapp));
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (said != null) {
        _note = said;
        return;
      }
      _stage = OkayStage.sent;
      _again = null;
      _whatsapp = whatsapp;
      _sentTo = '${m.substring(0, 5)} ${m.substring(5)}';
      _sentAt = DateTime.now();
      _againAt = _sentAt!.add(const Duration(minutes: 2));
    });
    _watch();
  }

  void _change() {
    _poll?.cancel();
    _tick?.cancel();
    setState(() {
      _stage = OkayStage.ask;
      _number.text = _sentTo;
      _note = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final live = LiveWorld.maybeOf(context)!;
    final c = Porcelain.of(context).colors;
    final me = live.me;
    final age = me.age;
    final who = age == null ? me.first : '${me.first}, $age';
    final problem = _stage == OkayStage.ask ? _problem(me) : null;
    final left = _againAt == null ? Duration.zero : _againAt!.difference(DateTime.now());
    final (question, line) = switch (_stage) {
      OkayStage.ask => (
        'Get a parent’s okay',
        _again ??
            '${age == null ? 'You’re under 18' : 'You’re $age'}. Indian law asks a parent to okay accounts under 18.',
      ),
      OkayStage.sent => (
        'Waiting for their okay',
        'You’ll see it here the moment they answer. The ask stays open 7 days.',
      ),
      OkayStage.okayed => ('Your parent said okay', 'Doctors, medicines and posts are open for you now.'),
    };
    return FlowStepScaffold(
      onBack: () => back(context),
      step: 5,
      total: 5,
      page: _stage,
      question: question,
      line: line,
      action: switch (_stage) {
        OkayStage.ask => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CapsuleButton(
              label: 'Send on WhatsApp',
              onPressed: () => _send(whatsapp: true),
              busy: _sending,
              large: true,
              expand: true,
            ),
            TextLink(label: 'Send as a text instead', onPressed: () => _send(whatsapp: false)),
          ],
        ),
        OkayStage.sent => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CapsuleButton(
              label: left > Duration.zero
                  ? 'Send again in ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'
                  : 'Send it again',
              onPressed: left > Duration.zero ? null : () => _send(whatsapp: _whatsapp),
              busy: _sending,
              large: true,
              expand: true,
            ),
            TextLink(label: 'Change the number', onPressed: _change),
          ],
        ),
        OkayStage.okayed => dock('Continue', () => to(context, 'G10')),
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OkaySlip(
            who: who,
            label: 'Okay slip for $who',
            okayed: _stage == OkayStage.okayed,
            stub: _LiveStub(
              stage: _stage,
              number: _number,
              sentTo: _sentTo,
              sentAt: _sentAt,
              okayedAt: _okayedAt,
              whatsapp: _whatsapp,
              onDone: () => _send(whatsapp: true),
            ),
          ),
          if (problem != null || _note != null) ...[
            const SizedBox(height: 12),
            Text(
              problem ?? _note!,
              style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 16),
          if (_stage != OkayStage.okayed) ...[
            const StaysTheirs(
              title: 'Never shown to them',
              line: 'Your private space, anonymous questions, what you tell a doctor.',
            ),
            const SizedBox(height: 12),
            Text(
              _stage == OkayStage.ask
                  ? 'The message goes from your phone, in your name. They sign in with their number to say yes.'
                  : 'While you wait, Discover and SOS already work.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
          ] else
            Text(
              'Your private space, anonymous questions and what you say to a doctor stay yours. It ends on your 18th '
              'birthday.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
        ],
      ),
    );
  }
}

/// The real stub: their typed line, then when it went and how, then when it was okayed.
class _LiveStub extends StatelessWidget {
  const _LiveStub({
    required this.stage,
    required this.number,
    required this.sentTo,
    required this.sentAt,
    required this.okayedAt,
    required this.whatsapp,
    required this.onDone,
  });

  final OkayStage stage;
  final TextEditingController number;
  final String sentTo;
  final DateTime? sentAt, okayedAt;
  final bool whatsapp;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final label = slipLabel(c);
    final big = slipBig(c);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 18, 16),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: switch (stage) {
                OkayStage.ask => Column(
                  key: const ValueKey('ask'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TO A PARENT', style: label),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('+91 ', style: big.copyWith(color: c.muted)),
                        Flexible(
                          child: _NumberLine(style: big, controller: number, onDone: onDone),
                        ),
                      ],
                    ),
                  ],
                ),
                OkayStage.sent => Column(
                  key: const ValueKey('sent'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const LiveDot(),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            sentAt == null ? 'ASKED' : 'SENT AT ${_clock(sentAt!)}',
                            style: label.copyWith(color: c.ink),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('+91 $sentTo', style: big),
                    if (sentAt != null)
                      Text(whatsapp ? 'on WhatsApp' : 'as a text', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
                OkayStage.okayed => Column(
                  key: const ValueKey('okayed'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      okayedAt == null ? 'OKAYED' : 'OKAYED AT ${_clock(okayedAt!)}',
                      style: label.copyWith(color: c.mintDeep),
                    ),
                    const SizedBox(height: 6),
                    if (sentTo.isNotEmpty) Text('+91 $sentTo', style: big),
                    Text('checked with a code sent to their phone', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              },
            ),
          ),
          const SizedBox(width: 12),
          StampSpot(
            look: switch (stage) {
              OkayStage.ask => StampLook.empty,
              OkayStage.sent => StampLook.waiting,
              OkayStage.okayed => StampLook.landed,
            },
            words: stage == OkayStage.sent ? 'their\nokay\nlands here' : 'their\nokay',
          ),
        ],
      ),
    );
  }
}
