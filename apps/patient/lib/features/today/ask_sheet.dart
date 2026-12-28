import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ask_mark.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../book/book.dart' show bookClockProvider, bookServiceProvider;
import '../companion/agent.dart';
import '../companion/companion.dart';
import '../companion/plan_card.dart';
import '../meds/meds.dart' show medsServiceProvider;
import '../her/her_art.dart' show CallMark;
import '../parent/parent.dart' show openerProvider;
import 'today.dart';
import '../reminders/reminders.dart' show reminderSyncProvider;

/// The Ask sheet: the assistant, ApneDoctors. It rises from the orb. Her words on the right in ink, its words on the
/// left on paper beside the orb; while it thinks, three dots breathe. When the safety screen answers (a crisis, an
/// emergency, someone hurting her), its fixed words come in a blush card with one-tap calls. When it plans a step (book,
/// move, cancel, mark a dose, remember, switch an automation), the step comes as a card matched on this phone against
/// her own records, waiting for her yes (AG).
class AskSheet extends ConsumerStatefulWidget {
  const AskSheet({super.key, required this.time, this.firstAsk, required this.onClose, this.onLink});
  final ValueListenable<double> time;

  /// A suggestion she tapped on Today: sent at once.
  final String? firstAsk;
  final VoidCallback onClose;

  /// Where a step's link goes (a route and its extra; 'sos' opens SOS).
  final ValueChanged<AgentLink>? onLink;

  @override
  ConsumerState<AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends ConsumerState<AskSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _turns = <AskTurn>[];

  /// What the sheet shows, in order: the conversation's turns and the steps' cards.
  final _items = <Object>[];
  bool _thinking = false;
  Agent? _agent;

  Future<Agent> _theAgent() async {
    if (_agent != null) return _agent!;
    final c = ref.read(companionServiceProvider);
    var readCare = false; // unknown: the switch she may have turned off wins
    try {
      readCare = (await c.view()).settings.readCare;
    } catch (_) {}
    return _agent = Agent(
      book: ref.read(bookServiceProvider),
      meds: ref.read(medsServiceProvider),
      companion: c,
      now: ref.read(bookClockProvider),
      readCare: readCare,
    );
  }

  @override
  void initState() {
    super.initState();
    final first = widget.firstAsk;
    if (first != null) Timer(const Duration(milliseconds: 380), () => _send(first));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? given]) async {
    final words = (given ?? _text.text).trim();
    if (words.isEmpty || _thinking || !mounted) return;
    HapticFeedback.lightImpact();
    setState(() {
      final t = AskTurn(mine: true, text: words);
      _turns.add(t);
      _items.add(t);
      _thinking = true;
      _text.clear();
    });
    _toEnd();
    // the safety screen's fixed words never go back to the model as if it had said them (TD-10)
    final a = await ref.read(askServiceProvider).act([
      for (final t in _turns)
        if (!t.screened) t,
    ]);
    if (!mounted) return;
    Proposal? proposal;
    if (a is AskPlan) {
      proposal = await (await _theAgent()).propose(a.plan);
      if (!mounted) return;
    }
    setState(() {
      _thinking = false;
      final t = switch (a) {
        AskPlan(:final plan) => AskTurn(mine: false, text: plan.say),
        AskReply(:final text) => AskTurn(mine: false, text: text),
        AskScreened(:final text, :final call) => AskTurn(mine: false, text: text, call: call, screened: true),
        AskProblem(:final word, :final which, :final resetsAt) => AskTurn(
          mine: false,
          text: switch (word) {
            'not_ready' => TodayCopy.notReady,
            'needs_parent' => TodayCopy.needsParent,
            'consent_needed' => TodayCopy.consentNeeded,
            'slow_down' => TodayCopy.slowDown,
            'needs_plan' => '${AiPlanCopy.comesWith} ${AiPlanCopy.payingSoon}',
            'needs_credit' => AiPlanCopy.needsCredit,
            'limit' => AiPlanCopy.spent(which, resetsAt, ref.read(bookClockProvider)()),
            _ => TodayCopy.failed,
          },
        ),
      };
      _turns.add(t);
      _items.add(t);
      if (proposal != null) _items.add(proposal);
    });
    _toEnd();
  }

  Future<String?> _log(Proposal p, String outcome, AgentOutcome? o) async {
    String? id;
    try {
      id = await (await _theAgent()).log(p, outcome, o);
    } catch (_) {}
    // a token booked, moved or cancelled, or a dose marked, changes the phone's reminders (RE-05)
    if (outcome == 'done' || outcome == 'undone') ref.read(reminderSyncProvider).sync();
    return id;
  }

  /// DID: a step undone on the server, which keeps the line that says so.
  Future<String?> _undoStep(String id) async {
    final w = await ref.read(companionServiceProvider).undoStep(id);
    if (w == null) ref.read(reminderSyncProvider).sync();
    return w;
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    return Container(
      height: mq.size.height * .88,
      padding: EdgeInsets.only(bottom: math.max(mq.viewInsets.bottom, mq.padding.bottom)),
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 5,
            decoration: const BoxDecoration(color: AdColors.line, borderRadius: BorderRadius.all(Radius.circular(3))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AdSpace.side, 6, AdSpace.side - 8, 0),
            child: Row(
              children: [
                const AskMark(size: 48),
                const Spacer(),
                TextLinkButton(label: TodayCopy.close, onTap: widget.onClose),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(AdSpace.side, 4, AdSpace.side, 12),
              children: [
                // the title and the promise scroll with the conversation, so large text always fits
                Semantics(header: true, child: Text(TodayCopy.askTitle, style: KpType.sheetTitle)),
                const SizedBox(height: 6),
                Text(TodayCopy.askWhy, style: KpType.help),
                const SizedBox(height: 18),
                for (final it in _items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: switch (it) {
                      Proposal p => PlanCard(
                        proposal: p,
                        onLink: (l) => widget.onLink?.call(l),
                        onLog: _log,
                        onUndo: _undoStep,
                      ),
                      AskTurn t when t.screened => _Screened(turn: t),
                      final AskTurn t => _Bubble(turn: t),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                if (_thinking) _Thinking(time: widget.time, reduced: reduced),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AdSpace.side, 6, AdSpace.side, 12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
              decoration: BoxDecoration(
                color: AdColors.white,
                borderRadius: const BorderRadius.all(Radius.circular(29)),
                border: Border.all(color: AdColors.ink, width: 2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      textField: true,
                      label: TodayCopy.typeHere,
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          ListenableBuilder(
                            listenable: _text,
                            builder: (context, _) => _text.text.isEmpty
                                ? ExcludeSemantics(child: Text(TodayCopy.typeHere, style: KpType.askHint))
                                : const SizedBox.shrink(),
                          ),
                          EditableText(
                            controller: _text,
                            focusNode: _focus,
                            style: KpType.message.copyWith(color: AdColors.ink),
                            cursorColor: AdColors.vermilion,
                            backgroundCursorColor: AdColors.placeholder,
                            maxLines: 4,
                            minLines: 1,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: TodayCopy.send,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _send,
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
                        child: const CustomPaint(size: Size.square(20), painter: _SendPainter()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.turn});
  final AskTurn turn;

  @override
  Widget build(BuildContext context) => Align(
    alignment: turn.mine ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
        decoration: BoxDecoration(
          color: turn.mine ? AdColors.ink : AdColors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(turn.mine ? 20 : 6),
            bottomRight: Radius.circular(turn.mine ? 6 : 20),
          ),
          border: turn.mine ? null : Border.all(color: AdColors.line, width: 1.5),
        ),
        child: Text(turn.text, style: KpType.message.copyWith(color: turn.mine ? AdColors.paper : AdColors.ink)),
      ),
    ),
  );
}

/// The safety screen's words, in a blush card, with one tap to call each number.
class _Screened extends ConsumerWidget {
  const _Screened({required this.turn});
  final AskTurn turn;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AdColors.herBlush,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(color: AdColors.heart, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            turn.text,
            style: KpType.message.copyWith(color: AdColors.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in turn.call)
                Semantics(
                  button: true,
                  label: TodayCopy.call(n.split('').join(' ')),
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      ref.read(openerProvider)(Uri(scheme: 'tel', path: n));
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                      decoration: const BoxDecoration(
                        color: AdColors.vermilion,
                        borderRadius: BorderRadius.all(Radius.circular(24)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CallMark(),
                          const SizedBox(width: 8),
                          Text(TodayCopy.call(n), style: KpType.button),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Three dots breathing while it thinks.
class _Thinking extends StatelessWidget {
  const _Thinking({required this.time, required this.reduced});
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => Semantics(
    label: TodayCopy.thinking,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: AdColors.line, width: 1.5),
        ),
        child: AnimatedBuilder(
          animation: time,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Transform.translate(
                    offset: Offset(0, reduced ? 0 : -3 * math.max(0, math.sin(time.value * 6 - i * .7))),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: [AdColors.heart, AdColors.haldi, AdColors.indigo][i],
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SendPainter extends CustomPainter {
  const _SendPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Path()
      ..moveTo(4, 12)
      ..lineTo(20, 4)
      ..lineTo(14, 20)
      ..lineTo(11.5, 13)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..color = AdColors.white,
    );
  }

  @override
  bool shouldRepaint(_SendPainter old) => false;
}
