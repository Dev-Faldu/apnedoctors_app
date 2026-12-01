import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration;

import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/hold_scroll.dart';
import '../../shared/widgets/kp_icons.dart';
import '../get_started/get_started_a.dart';

/// The patient's detail page for find and book, in the app's one system: soft white, Back and the section's name in
/// caps, the body, and the main action docked at the bottom (above the keyboard). The page's clock drives the a and any
/// gentle motion; it stops with reduced motion.
class CarePage extends StatefulWidget {
  const CarePage({
    super.key,
    required this.label,
    required this.body,
    this.onBack,
    this.dock,
    this.overlay,
    this.labelColor,
  });

  /// The section's name, in caps beside Back.
  final String label;

  /// The label's colour, when the section has its own (her space: rani).
  final Color? labelColor;
  final Widget Function(BuildContext context, ValueListenable<double> time) body;
  final VoidCallback? onBack;
  final Widget? dock;

  /// Drawn over the whole page (a sheet).
  final Widget? overlay;

  @override
  State<CarePage> createState() => _CarePageState();
}

class _CarePageState extends State<CarePage> with SingleTickerProviderStateMixin {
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
    final dock = widget.dock;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: AdColors.paper,
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(height: mq.padding.top),
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      if (widget.onBack != null) KpBackButton(onTap: widget.onBack) else const SizedBox(width: 16),
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                            style: widget.labelColor == null
                                ? KpType.sectionLabel
                                : KpType.sectionLabel.copyWith(color: widget.labelColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ),
                ),
                Expanded(child: widget.body(context, _clock)),
                if (dock != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AdSpace.side,
                      8,
                      AdSpace.side,
                      math.max(16, mq.viewInsets.bottom > 0 ? 12 : mq.padding.bottom),
                    ),
                    child: SizedBox(width: double.infinity, child: dock),
                  ),
                SizedBox(height: mq.viewInsets.bottom),
              ],
            ),
            ?widget.overlay,
          ],
        ),
      ),
    );
  }
}

/// A scrolling body: [top] from the top, [bottom] at the bottom of the screen when there's room.
class CareScroll extends StatelessWidget {
  const CareScroll({super.key, required this.top, this.bottom = const SizedBox.shrink(), this.controller});
  final List<Widget> top;
  final Widget bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      controller: controller,
      child: FillColumn(
        minHeight: box.maxHeight,
        top: Padding(
          padding: const EdgeInsets.fromLTRB(AdSpace.side, 8, AdSpace.side, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: top),
        ),
        bottom: Padding(padding: const EdgeInsets.fromLTRB(AdSpace.side, 0, AdSpace.side, 16), child: bottom),
      ),
    ),
  );
}

/// The page's one headline, lowercase, with the a in its seat beside it (breathing, or in [mood]).
class CareHeadline extends StatelessWidget {
  const CareHeadline(this.text, {super.key, required this.time, this.mood = GsMood.happy, this.seat = true});
  final String text;
  final ValueListenable<double> time;
  final GsMood mood;
  final bool seat;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final room = mq.size.width - 2 * AdSpace.side - (seat ? 92 : 0);
    final h1 = HeadlineFit.fitted(KpType.h1(), text, room);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: HeadlineFit.flow(text),
            excludeSemantics: true,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: HeadlineFit.grow(h1, text, room),
              child: Text(text, style: h1),
            ),
          ),
        ),
        if (seat) ...[
          const SizedBox(width: 8),
          IgnorePointer(
            child: ExcludeSemantics(
              child: SizedBox(
                width: 84,
                height: 84 * GetStartedA.size.height / GetStartedA.size.width,
                child: FittedBox(
                  child: GetStartedA(time: time, mood: mood, reduced: mq.disableAnimations),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A section's label in caps over its cards.
class CareLabel extends StatelessWidget {
  const CareLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: KpType.sectionLabel,
    ),
  );
}

/// A floating white card.
class CareCard extends StatelessWidget {
  const CareCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.label});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  /// What a screen reader says for the whole card, when it's one thing to tap.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.card,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: card,
      ),
    );
  }
}

/// A doctor's round: their initials on a soft colour picked from their name (always the same for the same name).
class DoctorRound extends StatelessWidget {
  const DoctorRound({super.key, required this.name, this.size = 52, this.online = false});
  final String name;
  final double size;
  final bool online;

  static const _fills = [AdColors.avatarIndigo, AdColors.avatarRose, AdColors.avatarLeaf, AdColors.cream];

  static String initialsOf(String name) {
    final words = name
        .replaceAll(RegExp(r'^(dr\.?\s+)', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final fill = _fills[name.codeUnits.fold<int>(0, (a, c) => a + c) % _fills.length];
    final big = size >= 72;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
                child: Center(
                  child: MediaQuery.withNoTextScaling(
                    child: Text(initialsOf(name), style: big ? KpType.initialsBig : KpType.initials),
                  ),
                ),
              ),
            ),
            if (online)
              Positioned(
                right: big ? 2 : -1,
                bottom: big ? 2 : -1,
                child: Container(
                  width: big ? 20 : 15,
                  height: big ? 20 : 15,
                  decoration: BoxDecoration(
                    color: AdColors.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: AdColors.white, width: 3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Verified by ApneDoctors", with the shield.
class VerifiedLine extends StatelessWidget {
  const VerifiedLine({super.key, required this.text, this.sub, this.quiet = false});
  final String text;
  final String? sub;

  /// A lede under a headline: the shield in green, the words in the body's quiet voice.
  final bool quiet;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 1),
        child: AdIcon(AdGlyph.shield, size: 22, color: AdColors.okText, weight: 2),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: quiet ? KpType.why : KpType.helpGood),
            if (sub != null) Text(sub!, style: KpType.help),
          ],
        ),
      ),
    ],
  );
}

/// A small pill: a status, a fee, "Here now".
class CarePill extends StatelessWidget {
  const CarePill(this.text, {super.key, this.fill = AdColors.cream, this.ink = AdColors.ink, this.dot});
  final String text;
  final Color fill;
  final Color ink;

  /// A small dot before the words (green for "Here now").
  final Color? dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: fill, borderRadius: const BorderRadius.all(Radius.circular(99))),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot != null) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(text, style: KpType.pill.copyWith(color: ink)),
        ),
      ],
    ),
  );
}

/// A choice as a chip. Chosen, it takes the haldi wash with an ink edge (what's chosen, in the one system).
class CareChip extends StatelessWidget {
  const CareChip({super.key, required this.label, required this.on, required this.onTap, this.semantics});
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    enabled: onTap != null,
    label: semantics ?? label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: on ? AdColors.tileOn : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: on ? 2 : 1.5),
          boxShadow: on ? null : AdShadow.lift,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (on) ...[
              const AdIcon(AdGlyph.check, size: 16, color: AdColors.ink, weight: 2.6),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label, style: AdType.chip.copyWith(color: onTap == null ? AdColors.muted : AdColors.ink)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A text field on a white card: its label above, the words below, vermilion when focused, what to fix under it.
class CareField extends StatelessWidget {
  const CareField({
    super.key,
    required this.label,
    required this.controller,
    required this.focusNode,
    this.hint,
    this.error,
    this.digits = false,
    this.max = 60,
    this.lines = 1,
    this.words = false,
    this.onSubmitted,
    this.onChanged,
    this.last = false,
    this.leading,
    this.accent = AdColors.vermilion,
  });
  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? hint;
  final String? error;
  final bool digits;
  final int max;
  final int lines;

  /// Capitalise each word (a name).
  final bool words;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool last;

  /// A small icon before the words (a search glass).
  final Widget? leading;

  /// The focused edge and cursor: vermilion on the patient side, indigo on the partner side.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final bad = error != null;
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, _) {
        final focus = focusNode.hasFocus;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: reduced ? 0 : 160),
              constraints: const BoxConstraints(minHeight: 62),
              padding: const EdgeInsets.fromLTRB(18, 9, 16, 8),
              decoration: BoxDecoration(
                color: AdColors.white,
                borderRadius: const BorderRadius.all(Radius.circular(18)),
                border: Border.all(
                  color: bad
                      ? AdColors.errorText
                      : focus
                      ? accent
                      : AdColors.fieldBorder,
                  width: bad || focus ? 2.5 : 1,
                ),
                boxShadow: AdShadow.card,
              ),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 10)],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ExcludeSemantics(child: Text(label, style: KpType.label)),
                        const SizedBox(height: 2),
                        HoldScroll(
                          hold: true,
                          child: Semantics(
                            label: label,
                            hint: bad ? error : hint,
                            child: Material(
                              type: MaterialType.transparency,
                              child: TextField(
                                controller: controller,
                                focusNode: focusNode,
                                keyboardType: digits
                                    ? TextInputType.number
                                    : lines > 1
                                    ? TextInputType.multiline
                                    : TextInputType.text,
                                textCapitalization: words
                                    ? TextCapitalization.words
                                    : lines > 1
                                    ? TextCapitalization.sentences
                                    : TextCapitalization.none,
                                textInputAction: lines > 1
                                    ? TextInputAction.newline
                                    : last
                                    ? TextInputAction.done
                                    : TextInputAction.next,
                                minLines: 1,
                                maxLines: lines,
                                autocorrect: false,
                                enableSuggestions: false,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(max),
                                  if (digits) FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: KpType.nameInput,
                                cursorColor: accent,
                                cursorWidth: 2,
                                decoration: const InputDecoration.collapsed(hintText: ''),
                                onChanged: onChanged,
                                onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (bad || hint != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Semantics(
                  liveRegion: bad,
                  child: Text(bad ? error! : hint!, style: bad ? KpType.helpBad : KpType.help),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A quiet second action, underlined, 48 px tall.
class CareQuiet extends StatelessWidget {
  const CareQuiet({super.key, required this.label, required this.onTap, this.color = AdColors.vermilion});
  final String label;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    enabled: onTap != null,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: Text(
            label,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
            style: KpType.textLink.copyWith(color: color, decorationColor: color.withValues(alpha: .5)),
          ),
        ),
      ),
    ),
  );
}

/// What went wrong, and Try again.
class CareRetry extends StatelessWidget {
  const CareRetry({super.key, required this.text, required this.onRetry, this.retryLabel = 'Try again'});
  final String text;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(liveRegion: true, child: Text(text, style: KpType.helpBad)),
      const SizedBox(height: 2),
      CareQuiet(label: retryLabel, onTap: onRetry),
    ],
  );
}

/// A line that says something went well (a cancel, a move).
class CareGood extends StatelessWidget {
  const CareGood(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: AdIcon(AdGlyph.check, size: 20, color: AdColors.okText, weight: 2.4),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: KpType.helpGood)),
      ],
    ),
  );
}

/// The chevron at the end of a card that opens something.
class CareChevron extends StatelessWidget {
  const CareChevron({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 18, child: CustomPaint(painter: _ChevronPainter()));
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .36, size.height * .18)
        ..lineTo(size.width * .72, size.height * .5)
        ..lineTo(size.width * .36, size.height * .82),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AdColors.muted,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => false;
}

/// A sheet that rises from the bottom over a scrim (a tap on the scrim closes it). Reduced motion: it's just there.
class CareSheet extends StatefulWidget {
  const CareSheet({super.key, required this.title, required this.children, required this.onClose});
  final String title;
  final List<Widget> children;
  final VoidCallback onClose;

  @override
  State<CareSheet> createState() => _CareSheetState();
}

class _CareSheetState extends State<CareSheet> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
    } else if (_in.value == 0 && !_in.isAnimating) {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final room = mq.size.width - 2 * AdSpace.side;
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final e = Curves.easeOutCubic.transform(_in.value);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.onClose,
                child: ColoredBox(color: AdColors.scrim.withValues(alpha: AdColors.scrim.a * e)),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionalTranslation(translation: Offset(0, 1 - e), child: child),
            ),
          ],
        );
      },
      child: BlockSemantics(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: HeadlineFit.flow(widget.title),
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: mq.size.height * .9),
            decoration: const BoxDecoration(
              color: AdColors.paper,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Color(0x261A1410), blurRadius: 30, offset: Offset(0, -6))],
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(AdSpace.side, 12, AdSpace.side, math.max(20, mq.padding.bottom + 12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AdColors.line,
                        borderRadius: BorderRadius.all(Radius.circular(3)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Semantics(
                    header: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: HeadlineFit.grow(
                        KpType.sheetTitle,
                        HeadlineFit.longestWord(KpType.sheetTitle, widget.title),
                        room,
                      ),
                      child: Text(widget.title, style: KpType.sheetTitle),
                    ),
                  ),
                  ...widget.children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A fact on a card: a drawn icon in a soft round, the words, and a quieter line under them.
class CareFact extends StatelessWidget {
  const CareFact({super.key, required this.glyph, required this.title, this.sub, this.last = false, this.trailing});
  final AdGlyph glyph;
  final String title;
  final String? sub;
  final bool last;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
          child: AdIcon(glyph, size: 20, color: AdColors.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KpType.rowTitle),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: KpType.help),
              ],
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

/// Cards that hold the place while things load (the a looks around on the page's headline meanwhile).
class CareSkeleton extends StatelessWidget {
  const CareSkeleton({super.key, this.cards = 2, this.height = 112});
  final int cards;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Column(
      children: [
        for (var i = 0; i < cards; i++) ...[
          Container(
            height: height,
            decoration: const BoxDecoration(
              color: AdColors.white,
              borderRadius: BorderRadius.all(Radius.circular(22)),
              boxShadow: AdShadow.card,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

/// "Very unwell right now? Call 108", always there on the way to care.
class Call108 extends StatelessWidget {
  const Call108({super.key, required this.onCall, required this.question, required this.action});
  final VoidCallback onCall;
  final String question;
  final String action;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$question $action',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onCall,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(color: AdColors.noteFill, borderRadius: BorderRadius.all(Radius.circular(18))),
        child: Row(
          children: [
            const AdIcon(AdGlyph.phone, size: 20, color: AdColors.errorText),
            const SizedBox(width: 10),
            Expanded(child: Text(question, style: KpType.toggleTitle)),
            Text(action, style: KpType.toggleTitle.copyWith(color: AdColors.errorText)),
          ],
        ),
      ),
    ),
  );
}

/// The next days as chips: the weekday over the date. A closed day is quiet and can't be picked.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.days,
    required this.now,
    required this.day,
    required this.open,
    required this.onPick,
  });
  final List<DateTime> days;
  final DateTime now;
  final DateTime? day;
  final bool Function(DateTime day) open;
  final ValueChanged<DateTime> onPick;

  static const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final today = DateTime.utc(
      now.toUtc().add(const Duration(hours: 5, minutes: 30)).year,
      now.toUtc().add(const Duration(hours: 5, minutes: 30)).month,
      now.toUtc().add(const Duration(hours: 5, minutes: 30)).day,
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final d in days) ...[
            Builder(
              builder: (context) {
                final on = day == d, closed = !open(d);
                final weekday = d == today ? 'Today' : _weekdays[d.weekday - 1].substring(0, 3);
                return Semantics(
                  button: true,
                  selected: on,
                  enabled: !closed,
                  label: '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}${closed ? '. Closed' : ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: closed
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            onPick(d);
                          },
                    child: AnimatedContainer(
                      duration: Duration(milliseconds: reduced ? 0 : 160),
                      width: big ? 92 : 66,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: on
                            ? AdColors.tileOn
                            : closed
                            ? AdColors.lockedFill
                            : AdColors.white,
                        borderRadius: const BorderRadius.all(Radius.circular(18)),
                        border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: on ? 2 : 1),
                        boxShadow: on || closed ? null : AdShadow.lift,
                      ),
                      child: Column(
                        children: [
                          Text(
                            weekday,
                            style: KpType.tileDay,
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d.day}',
                            style: KpType.tileDate.copyWith(color: closed ? AdColors.placeholder : AdColors.ink),
                          ),
                          Text(_months[d.month - 1], style: KpType.tileDay),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// The ticket's tear line: a row of dots between two notches.
class TicketTear extends StatelessWidget {
  const TicketTear({super.key, this.notch = AdColors.paper});
  final Color notch;

  @override
  Widget build(BuildContext context) => SizedBox(height: 20, child: CustomPaint(painter: _TearPainter(notch)));
}

class _TearPainter extends CustomPainter {
  const _TearPainter(this.notch);
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    final n = Paint()..color = notch;
    canvas.drawCircle(Offset(0, size.height / 2), 10, n);
    canvas.drawCircle(Offset(size.width, size.height / 2), 10, n);
    final dot = Paint()..color = AdColors.line;
    for (var x = 22.0; x < size.width - 20; x += 12) {
      canvas.drawCircle(Offset(x, size.height / 2), 2.2, dot);
    }
  }

  @override
  bool shouldRepaint(_TearPainter old) => old.notch != notch;
}

/// A bead on the day's string: seen (haldi), now (vermilion, a slow halo), waiting (a paper ring), you (a larger
/// vermilion ring), gone (faint).
enum MalaBead { seen, now, waiting, you, gone }

/// The day as a mala (VD-03, PT-01): one bead per token, strung on a thread that sags a little between its ends, a
/// row at a time. The bead for now breathes with a halo (still with reduced motion). Token numbers sit under "now" and
/// "you".
class Mala extends StatelessWidget {
  const Mala({super.key, required this.beads, required this.time, this.perRow = 10, this.label});

  /// (token, state), in token order.
  final List<(int, MalaBead)> beads;
  final ValueListenable<double> time;
  final int perRow;

  /// What a screen reader says for the whole string.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final rows = <List<(int, MalaBead)>>[];
    for (var i = 0; i < beads.length; i += perRow) {
      rows.add(beads.sublist(i, math.min(i + perRow, beads.length)));
    }
    return Semantics(
      label: label,
      excludeSemantics: label != null,
      child: Column(
        children: [
          for (final r in rows)
            SizedBox(
              height: 62,
              child: ValueListenableBuilder<double>(
                valueListenable: time,
                builder: (context, t, _) =>
                    CustomPaint(size: Size.infinite, painter: _MalaPainter(r, perRow, reduced ? 0 : t)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MalaPainter extends CustomPainter {
  _MalaPainter(this.beads, this.perRow, this.t);
  final List<(int, MalaBead)> beads;
  final int perRow;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, y0 = 20.0;
    final step = w / perRow;
    final count = beads.length;
    final span = step * math.max(count - 1, 1);
    final x0 = step / 2;
    // the thread: a gentle sag between the first and last bead
    final thread = Path()
      ..moveTo(x0 - 8, y0)
      ..quadraticBezierTo(x0 + span / 2, y0 + 10, x0 + span + 8, y0);
    canvas.drawPath(
      thread,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = AdColors.toranString.withValues(alpha: .55),
    );
    double sagAt(double x) {
      final u = ((x - (x0 - 8)) / (span + 16)).clamp(0.0, 1.0);
      return y0 + 20 * u * (1 - u); // the quadratic's own curve
    }

    for (var i = 0; i < count; i++) {
      final (token, state) = beads[i];
      final x = x0 + step * i;
      final y = sagAt(x);
      final c = Offset(x, y);
      switch (state) {
        case MalaBead.seen:
          canvas.drawCircle(c, 7, Paint()..color = AdColors.haldi);
        case MalaBead.gone:
          canvas.drawCircle(c, 6, Paint()..color = AdColors.line);
        case MalaBead.waiting:
          canvas.drawCircle(c, 7, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            7,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = AdColors.ink.withValues(alpha: .5),
          );
        case MalaBead.now:
          final p = (t % 2.2) / 2.2;
          if (t > 0) {
            canvas.drawCircle(c, 9 + 9 * p, Paint()..color = AdColors.vermilion.withValues(alpha: .25 * (1 - p)));
          }
          canvas.drawCircle(c, 9, Paint()..color = AdColors.vermilion);
        case MalaBead.you:
          canvas.drawCircle(c, 10, Paint()..color = AdColors.white);
          canvas.drawCircle(
            c,
            10,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = AdColors.vermilion,
          );
      }
      if (state == MalaBead.now || state == MalaBead.you) {
        final tp = TextPainter(
          text: TextSpan(
            text: state == MalaBead.you ? 'you · $token' : 'now · $token',
            style: KpType.tileDay.copyWith(color: state == MalaBead.you ? AdColors.errorText : AdColors.ink),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final lx = (x - tp.width / 2).clamp(0.0, math.max(0.0, size.width - tp.width)).toDouble();
        tp.paint(canvas, Offset(lx, y + 14));
      }
    }
  }

  @override
  bool shouldRepaint(_MalaPainter old) => old.t != t || old.beads != beads;
}

/// A drawn icon in a soft round of a section's colour (her blush and rani, his indigo, the mind's cream and ink).
class CareRound extends StatelessWidget {
  const CareRound({super.key, required this.glyph, this.wash = AdColors.cream, this.ink = AdColors.ink});
  final AdGlyph glyph;
  final Color wash;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
    child: AdIcon(glyph, size: 22, color: ink),
  );
}

/// A drawn icon in its round, a name and a line (and the chevron when it opens something). With very large text the
/// icon sits above the words, so they keep the card's whole width.
class CareRow extends StatelessWidget {
  const CareRow({
    super.key,
    required this.glyph,
    required this.title,
    required this.line,
    this.chevron = false,
    this.wash = AdColors.cream,
    this.ink = AdColors.ink,
  });
  final AdGlyph glyph;
  final String title;
  final String line;
  final bool chevron;
  final Color wash;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: KpType.rowTitle),
        Text(line, style: KpType.help),
      ],
    );
    final round = CareRound(glyph: glyph, wash: wash, ink: ink);
    if (MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [round, const Spacer(), if (chevron) const CareChevron()]),
          const SizedBox(height: 10),
          words,
        ],
      );
    }
    return Row(
      children: [
        round,
        const SizedBox(width: 14),
        Expanded(child: words),
        if (chevron) ...[const SizedBox(width: 8), const CareChevron()],
      ],
    );
  }
}

/// A date, a day or a week at a time (a screen reader turns each up and down), in a section's colours.
class CareDatePick extends StatelessWidget {
  const CareDatePick({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
    required this.longDate,
    required this.byDay,
    required this.byWeek,
    this.wash = AdColors.cream,
    this.ink = AdColors.vermilion,
  });
  final String label;
  final DateTime value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;
  final String Function(DateTime) longDate;
  final String byDay;
  final String byWeek;
  final Color wash;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    DateTime clamp(DateTime d) => d.isBefore(first) ? first : (d.isAfter(last) ? last : d);
    VoidCallback? by(int days) {
      final next = clamp(value.add(Duration(days: days)));
      return next == value ? null : () => onChanged(next);
    }

    Widget step(String what, int days) => Semantics(
      label: what,
      value: longDate(value),
      increasedValue: by(days) == null ? null : '+',
      decreasedValue: by(-days) == null ? null : '−',
      onIncrease: by(days),
      onDecrease: by(-days),
      excludeSemantics: true,
      child: Row(
        children: [
          _StepRound(glyph: '−', onTap: by(-days), wash: wash, ink: ink),
          Expanded(
            child: Text(
              what,
              textAlign: TextAlign.center,
              style: KpType.help.copyWith(color: AdColors.ink),
            ),
          ),
          _StepRound(glyph: '+', onTap: by(days), wash: wash, ink: ink),
        ],
      ),
    );

    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: KpType.help),
          const SizedBox(height: 6),
          Text(longDate(value), style: KpType.tileTitle),
          const SizedBox(height: 14),
          step(byDay, 1),
          const SizedBox(height: 10),
          step(byWeek, 7),
        ],
      ),
    );
  }
}

class _StepRound extends StatelessWidget {
  const _StepRound({required this.glyph, required this.onTap, required this.wash, required this.ink});
  final String glyph;
  final VoidCallback? onTap;
  final Color wash;
  final Color ink;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap!();
          },
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: onTap == null ? AdColors.lockedFill : wash, shape: BoxShape.circle),
      child: Text(glyph, style: KpType.tileTitle.copyWith(color: onTap == null ? AdColors.muted : ink)),
    ),
  );
}
