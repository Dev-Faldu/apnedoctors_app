import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import 'kp_icons.dart';

/// The one main action of a screen, docked at the bottom above a soft paper fade, in the same place on every screen
/// (and above the keyboard when it is open, GI-63). [note] is a problem said above it. Arriving with the route it rises
/// in; [hidden] slides it away.
class DockedAction extends StatelessWidget {
  const DockedAction({
    super.key,
    required this.route,
    required this.reduced,
    required this.hidden,
    required this.bottomPad,
    required this.note,
    required this.child,
    this.excluded = false,
  });

  /// Under a sheet: screen readers skip it.
  final bool excluded;
  final Animation<double> route;
  final bool reduced;
  final bool hidden;
  final double bottomPad;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rise = CurvedAnimation(
      parent: route,
      curve: const Interval(.4, .95, curve: Curves.easeOutCubic),
    );
    final n = note;
    final dock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const IgnorePointer(
          child: SizedBox(
            height: 20,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AdColors.paperClear, AdColors.paper],
                ),
              ),
            ),
          ),
        ),
        ColoredBox(
          color: AdColors.paper,
          child: Padding(
            padding: EdgeInsets.fromLTRB(AdSpace.side, 2, AdSpace.side, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSize(
                  duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 180),
                  alignment: Alignment.bottomLeft,
                  child: n == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(padding: EdgeInsets.only(top: 2, right: 8), child: AlertMark(size: 18)),
                                Expanded(child: Text(n, style: KpType.helpBad)),
                              ],
                            ),
                          ),
                        ),
                ),
                child,
              ],
            ),
          ),
        ),
      ],
    );
    return ExcludeSemantics(
      excluding: excluded || hidden,
      child: AnimatedSlide(
        offset: hidden ? const Offset(0, 1.2) : Offset.zero,
        duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
        child: IgnorePointer(
          ignoring: hidden,
          child: reduced
              ? FadeTransition(opacity: rise, child: dock)
              : SlideTransition(
                  position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(rise),
                  child: dock,
                ),
        ),
      ),
    );
  }
}
