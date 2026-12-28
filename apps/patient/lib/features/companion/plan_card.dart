import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import 'agent.dart';

/// One step the assistant planned, as a white card in the Ask sheet (AG-06): what it will do, the details from her own
/// records, and one vermilion yes (or the link to look for herself). Once done: the outcome, a link, and Undo where it
/// can be undone. Nothing on this card books, moves, cancels, remembers or switches anything before the yes.
class PlanCard extends StatefulWidget {
  const PlanCard({super.key, required this.proposal, required this.onLink, required this.onLog, this.onUndo});
  final Proposal proposal;
  final ValueChanged<AgentLink> onLink;

  /// Writes the line in her log: done, declined, failed or undone, with what it touched; the line's id.
  final Future<String?> Function(Proposal p, String outcome, AgentOutcome? o) onLog;

  /// Undoes a logged step on the server (DID): null when undone, else the refusal's word.
  final Future<String?> Function(String logId)? onUndo;

  @override
  State<PlanCard> createState() => _PlanCardState();
}

enum _Stage { waiting, running, done, declined }

/// APPROVE-03: one yes runs at a time across every card; another card's yes waits until it's done.
final _running = ValueNotifier<int>(0);

class _PlanCardState extends State<PlanCard> {
  /// The step on the card: the one proposed, or the new best one when the facts changed on the way (AI4-02).
  late Proposal _p = widget.proposal;
  late _Stage _stage = widget.proposal.done != null ? _Stage.done : _Stage.waiting;
  late AgentOutcome? _outcome = widget.proposal.done;
  bool _undone = false;

  /// The line this step is kept as, so Undo runs on the server and the log says it was undone.
  String? _logId;

  @override
  void initState() {
    super.initState();
    final done = widget.proposal.done;
    if (done?.ok == true) widget.onLog(widget.proposal, 'done', done).then((id) => _logId = id);
  }

  Future<void> _yes() async {
    final run = _p.run;
    if (run == null || _stage != _Stage.waiting || _running.value > 0) return;
    HapticFeedback.mediumImpact();
    setState(() => _stage = _Stage.running);
    _running.value++;
    AgentOutcome o;
    try {
      o = await run();
    } catch (_) {
      o = const AgentOutcome(ok: false, text: AgentCopy.failed);
    } finally {
      _running.value--;
    }
    if (!mounted) return;
    final step = _p;
    widget.onLog(step, o.ok ? 'done' : 'failed', o).then((id) {
      if (o.ok) _logId = id;
    });
    setState(() {
      _outcome = o;
      _stage = o.ok ? _Stage.done : _Stage.waiting;
      // the new best step waits for its own yes; a failure with nothing new left ends the card's yes
      if (o.next case final next?) {
        _p = next;
      } else if (!o.ok && (o.text == AgentCopy.refused('time_taken'))) {
        _p = Proposal(intent: _p.intent, title: _p.title, lines: _p.lines, link: _p.link);
      }
    });
    if (o.ok) HapticFeedback.heavyImpact();
  }

  void _no() {
    HapticFeedback.selectionClick();
    widget.onLog(_p, 'declined', null);
    setState(() => _stage = _Stage.declined);
  }

  Future<void> _undo() async {
    final u = _outcome?.undo;
    if (u == null || _undone) return;
    // the server undoes a logged step and keeps the line that says so; before the log has answered, the card does it
    if ((_logId, widget.onUndo) case (final id?, final undo?)) {
      final w = await undo(id);
      if (!mounted || w != null) return;
      setState(() => _undone = true);
      return;
    }
    final w = await u();
    if (!mounted || w != null) return;
    widget.onLog(_p, 'undone', null);
    setState(() => _undone = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final o = _outcome;
    final done = _stage == _Stage.done && o != null;
    return Semantics(
      container: true,
      liveRegion: true,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
          border: done && !_undone ? Border.all(color: AdColors.tick, width: 2) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _Bead(done: done && !_undone, declined: _stage == _Stage.declined),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(p.title, style: KpType.tileTitle)),
              ],
            ),
            for (final l in p.lines)
              Padding(
                padding: const EdgeInsets.only(left: 34, top: 6),
                child: Text(l, style: KpType.why),
              ),
            if (p.note != null)
              Padding(
                padding: const EdgeInsets.only(left: 34, top: 8),
                child: Text(p.note!, style: KpType.help),
              ),
            if (o != null && (done || !o.ok))
              Padding(
                padding: const EdgeInsets.only(left: 34, top: 10),
                child: Text(
                  _undone ? AgentCopy.undone : o.text,
                  style: KpType.why.copyWith(
                    fontWeight: FontWeight.w600,
                    color: o.ok ? AdColors.okText : AdColors.vermilion,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (_stage == _Stage.waiting && p.yes != null) ...[
              ValueListenableBuilder<int>(
                valueListenable: _running,
                builder: (context, n, _) => _YesButton(label: p.yes!, onTap: n > 0 ? null : _yes),
              ),
              Center(
                child: TextLinkButton(label: AgentCopy.notNow, onTap: _no),
              ),
            ] else if (_stage == _Stage.running)
              const _YesButton(label: '…', onTap: null)
            else
              Wrap(
                spacing: 4,
                children: [
                  if ((done ? o.link : null) case final l?)
                    TextLinkButton(label: l.label, onTap: () => widget.onLink(l)),
                  if (done && o.undo != null && !_undone) TextLinkButton(label: AgentCopy.undo, onTap: _undo),
                  if (!done && _stage != _Stage.declined && p.link != null)
                    TextLinkButton(label: p.link!.label, onTap: () => widget.onLink(p.link!)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Bead extends StatelessWidget {
  const _Bead({required this.done, required this.declined});
  final bool done;
  final bool declined;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: done ? AdColors.tick : AdColors.white,
      border: Border.all(color: done ? AdColors.tick : (declined ? AdColors.line : AdColors.vermilion), width: 2),
    ),
    child: done ? const AdIcon(AdGlyph.check, size: 14, color: AdColors.white) : null,
  );
}

class _YesButton extends StatelessWidget {
  const _YesButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: onTap == null ? AdColors.vermilion.withValues(alpha: .6) : AdColors.vermilion,
          borderRadius: const BorderRadius.all(Radius.circular(26)),
        ),
        child: Text(label, style: KpType.button, textAlign: TextAlign.center),
      ),
    ),
  );
}
