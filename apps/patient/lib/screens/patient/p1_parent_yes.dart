// G11. A parent says yes: the teen's side (plan/deep/01-getting-in.md, G11; look 6a). Every Indian teen knows the
// permission slip. Here it is: one okay slip with what a yes opens, a "To" line for a parent's number, and a dashed
// circle waiting for their stamp. Under it, plainly, what a parent never sees. Sent, the same slip waits with a live
// dot; okayed, the stamp lands. The message goes from the teen's own phone (WhatsApp or a text), never from us.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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
  const _NumberLine({required this.style});

  final TextStyle style;

  @override
  State<_NumberLine> createState() => _NumberLineState();
}

class _NumberLineState extends State<_NumberLine> {
  final _text = TextEditingController(text: slipNumber);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairlineStrong, width: 1.5)),
      ),
      child: EditableText(
        controller: _text,
        focusNode: FocusNode(),
        style: widget.style,
        cursorColor: c.ink,
        backgroundCursorColor: c.muted,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), LengthLimitingTextInputFormatter(11)],
        maxLines: 1,
      ),
    );
  }
}
