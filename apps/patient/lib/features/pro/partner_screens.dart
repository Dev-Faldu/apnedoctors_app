import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/living_a.dart';
import '../../shared/widgets/primary_button.dart';
import 'pro.dart';
import 'pro_art.dart';
import 'pro_kit.dart';

/// PR0 · P1 Partner welcome, from Welcome's "For doctors": the page settles into ink, the a wakes wearing its
/// stethoscope, and the four kinds of partner float gently under the words.
class PartnerWelcomeScreen extends StatelessWidget {
  const PartnerWelcomeScreen({super.key, required this.onJoin, required this.onBack});
  final VoidCallback onJoin;

  /// Back to ApneDoctors (Welcome).
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => ProPage(
    onBack: onBack,
    backLabel: ProCopy.back,
    body: (context, time) => ProScroll(
      top: [
        const SizedBox(height: 4),
        const Center(child: StethoscopeA(size: 112, mood: AMood.waking)),
        const SizedBox(height: 22),
        const ProHeadline(ProCopy.welcome),
        const SizedBox(height: 14),
        Text(ProCopy.welcomeLede, style: ProType.lede),
        const SizedBox(height: 24),
        _Kinds(time: time),
      ],
    ),
    dock: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(label: ProCopy.join, tone: ButtonTone.pro, onPressed: onJoin),
        ProQuiet(label: ProCopy.back, onTap: onBack),
      ],
    ),
  );
}

/// The four kinds, as small glass pills that bob one after another.
class _Kinds extends StatelessWidget {
  const _Kinds({required this.time});
  final ValueListenable<double> time;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, k) in ProKind.values.indexed)
            AnimatedBuilder(
              animation: time,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, reduced ? 0 : math.sin(time.value * 1.3 - i * .9) * 2.5),
                child: child,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                decoration: const BoxDecoration(
                  color: AdColors.white,
                  borderRadius: BorderRadius.all(Radius.circular(99)),
                  border: Border.fromBorderSide(BorderSide(color: AdColors.line)),
                  boxShadow: AdShadow.lift,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KindMark(kind: k, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      k.label,
                      style: ProType.body.copyWith(color: AdColors.ink, fontWeight: FontWeight.w700),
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

/// PR1 · P2 "join as a partner.": four tiles, one for each kind, each saying what it asks for. Choosing one lifts it
/// into its colour; Continue goes on (the choice is kept on this phone, PR-02).
class PartnerJoinScreen extends StatefulWidget {
  const PartnerJoinScreen({super.key, this.initial, required this.onChosen, required this.onBack});
  final ProKind? initial;
  final ValueChanged<ProKind> onChosen;
  final VoidCallback onBack;

  @override
  State<PartnerJoinScreen> createState() => _PartnerJoinScreenState();
}

class _PartnerJoinScreenState extends State<PartnerJoinScreen> {
  late ProKind? _kind = widget.initial;

  @override
  Widget build(BuildContext context) => ProPage(
    onBack: widget.onBack,
    body: (context, time) => ProScroll(
      top: [
        const ProHeadline(ProCopy.who),
        const SizedBox(height: 20),
        for (final k in ProKind.values) ...[
          KindTile(
            kind: k,
            on: _kind == k,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _kind = k);
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        Text(ProCopy.whoNext, style: ProType.body),
      ],
    ),
    dock: PrimaryButton(
      label: ProCopy.next,
      tone: ButtonTone.pro,
      onPressed: _kind == null ? null : () => widget.onChosen(_kind!),
    ),
  );
}

/// One kind of partner to choose: its mark in a disc, its name, what it asks for. Chosen, it fills with its colour
/// and lifts.
class KindTile extends StatelessWidget {
  const KindTile({super.key, required this.kind, required this.on, required this.onTap});
  final ProKind kind;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final d = Duration(milliseconds: reduced ? 0 : 260);
    return Semantics(
      button: true,
      selected: on,
      label: '${kind.label}. ${kind.asks}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: on ? 1.02 : 1,
          duration: d,
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: d,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            decoration: BoxDecoration(
              color: on ? AdColors.proWash : AdColors.white,
              borderRadius: const BorderRadius.all(Radius.circular(22)),
              border: Border.all(color: on ? AdColors.proIndigo : AdColors.white, width: 2),
              boxShadow: AdShadow.card,
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: d,
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? kind.accent : kind.accent.withValues(alpha: .14),
                  ),
                  alignment: Alignment.center,
                  child: KindMark(kind: kind, size: 32, color: on ? AdColors.white : kind.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kind.label, style: ProType.tileTitle),
                      const SizedBox(height: 2),
                      Text(kind.asks, style: ProType.tileSub),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _Choice(on: on, color: AdColors.proIndigo),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A painted ring that fills with a tick when chosen.
class _Choice extends StatelessWidget {
  const _Choice({required this.on, required this.color});
  final bool on;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 220),
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? color : AdColors.whiteClear,
      border: Border.all(color: on ? color : AdColors.fieldBorder, width: 2),
    ),
    alignment: Alignment.center,
    child: on ? CustomPaint(size: const Size(14, 14), painter: _Tick()) : null,
  );
}

class _Tick extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(2, 7.5)
      ..lineTo(5.6, 11)
      ..lineTo(12, 3.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AdColors.white,
  );

  @override
  bool shouldRepaint(_Tick old) => false;
}
