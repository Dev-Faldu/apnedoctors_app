import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'porcelain.dart';

/// One wheel on a white card (components/WheelPicker, board SignBorn): rows 44 px, the chosen one in a `stack-1` pill
/// at the middle, 20 px bold; its neighbours 17 px, fading to 45% and 20% of the ink. A soft tick on every row; tap a
/// row to roll to it.
///
/// Screen readers get one adjustable control, [semanticLabel], that steps one row at a time (GI-61). With large text
/// the rows grow up to 1.5 times, and a long word shrinks to fit its column (GI-60).
class WheelPicker extends StatefulWidget {
  const WheelPicker({
    super.key,
    required this.count,
    required this.selected,
    required this.label,
    required this.onChanged,
    required this.semanticLabel,
    this.rows = 5,
    this.tabular = false,
  });

  final int count;
  final int selected;
  final String Function(int i) label;
  final ValueChanged<int> onChanged;
  final String semanticLabel;

  /// Rows showing: 5, or 3 on a short phone.
  final int rows;

  /// Numbers in tabular figures (years, ages).
  final bool tabular;

  @override
  State<WheelPicker> createState() => _WheelPickerState();
}

class _WheelPickerState extends State<WheelPicker> {
  late final _c = FixedExtentScrollController(initialItem: widget.selected);
  late int _at = widget.selected;

  @override
  void didUpdateWidget(WheelPicker old) {
    super.didUpdateWidget(old);
    // set from outside (a saved draft, Change it): roll there
    if (widget.selected != _at && _c.hasClients) {
      _at = widget.selected;
      _c.jumpToItem(widget.selected);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _picked(int i) {
    if (i == _at) return;
    HapticFeedback.selectionClick();
    _at = i;
    widget.onChanged(i);
  }

  void _roll(int to) {
    final i = to.clamp(0, widget.count - 1);
    if (!porcelainMotion(context)) return _c.jumpToItem(i);
    _c.animateToItem(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final scale = math.min(MediaQuery.textScalerOf(context).scale(10) / 10, 1.5);
    final extent = math.max(44.0, 20 * scale * 1.5);
    final height = extent * widget.rows;
    final at = _at;
    final figures = widget.tabular ? const [FontFeature.tabularFigures()] : null;
    // its own node: a lone wheel would otherwise merge into the words around it
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: widget.label(at),
      increasedValue: at + 1 < widget.count ? widget.label(at + 1) : null,
      decreasedValue: at > 0 ? widget.label(at - 1) : null,
      onIncrease: at + 1 < widget.count ? () => _roll(at + 1) : null,
      onDecrease: at > 0 ? () => _roll(at - 1) : null,
      child: ExcludeSemantics(
        child: Container(
          height: height + 16,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatCard,
          ),
          child: Stack(
            children: [
              // the chosen row's pill
              Positioned(
                left: 0,
                right: 0,
                top: extent * (widget.rows - 1) / 2,
                height: extent,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(extent / 2)),
                ),
              ),
              MediaQuery.withNoTextScaling(
                child: ListWheelScrollView.useDelegate(
                  controller: _c,
                  itemExtent: extent,
                  diameterRatio: 3.2,
                  perspective: .0015,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: _picked,
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: widget.count,
                    builder: (context, i) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _roll(i),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) {
                          final d = _c.hasClients && _c.position.hasPixels
                              ? ((_c.offset / extent) - i).abs()
                              : (i - at).abs().toDouble();
                          final near = (1 - d).clamp(0.0, 1.0);
                          final alpha = d <= 1 ? 1 - .55 * d : math.max(0.0, .45 - .25 * (d - 1));
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  widget.label(i),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: PorcelainFonts.sans,
                                    fontSize: (17 + 3 * near) * scale,
                                    height: 1.2,
                                    fontWeight: near > .5 ? FontWeight.w700 : FontWeight.w500,
                                    color: c.ink.withValues(alpha: alpha),
                                    fontFeatures: figures,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
