import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../companion/companion.dart' show AiPlanCopy;
import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/ask_mark.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../her/her_art.dart' show CallMark;
import '../parent/parent.dart' show openerProvider;
import 'card.dart';

/// "Say it in your words": a pill of dark glass on the card's first step, the Ask orb in it. One tap opens the sheet.
class SayItPill extends StatelessWidget {
  const SayItPill({super.key, required this.time, required this.reduced, required this.onTap});
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${WordsCopy.pill}. ${WordsCopy.pillSub}',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
        decoration: BoxDecoration(
          color: AdColors.glassInk,
          borderRadius: const BorderRadius.all(Radius.circular(26)),
          border: Border.all(color: AdColors.white.withValues(alpha: .12)),
          boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Row(
          children: [
            const AskMark(size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(WordsCopy.pill, style: KpType.tileTitle.copyWith(color: AdColors.paper, fontSize: 18)),
                  const SizedBox(height: 2),
                  Text(WordsCopy.pillSub, style: KpType.help.copyWith(color: AdColors.paper.withValues(alpha: .78))),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _Phase { writing, reading, heard, screened }

/// The sheet where someone tells their card in their own words (GS7b): they write (or talk, through the keyboard's
/// mic), the assistant reads it, and they see exactly what it heard, each item removable, before anything touches
/// the card. Crisis words get real help instead, with one-tap calls (the server screens before anything else).
class WordsSheet extends ConsumerStatefulWidget {
  const WordsSheet({
    super.key,
    required this.time,
    required this.reduced,
    required this.bottomPad,
    required this.onApply,
    required this.onClose,
  });
  final ValueListenable<double> time;
  final bool reduced;
  final double bottomPad;

  /// What they kept of what was heard.
  final ValueChanged<EmergencyCard> onApply;
  final VoidCallback onClose;

  @override
  ConsumerState<WordsSheet> createState() => _WordsSheetState();
}

class _WordsSheetState extends ConsumerState<WordsSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  _Phase _phase = _Phase.writing;
  EmergencyCard _heard = const EmergencyCard();
  String? _note;
  String _reply = '';
  List<String> _call = const [];

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final words = _text.text.trim();
    if (words.isEmpty || _phase == _Phase.reading) return; // one read at a time
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _phase = _Phase.reading;
      _note = null;
    });
    final r = await ref.read(cardReaderProvider).read(words);
    if (!mounted) return;
    setState(() {
      switch (r) {
        case CardHeard(:final heard) when heardNothing(heard):
          _phase = _Phase.writing;
          _note = WordsCopy.nothing;
        case CardHeard(:final heard):
          HapticFeedback.lightImpact();
          _phase = _Phase.heard;
          _heard = heard;
        case CardScreened(:final reply, :final call):
          HapticFeedback.mediumImpact();
          _phase = _Phase.screened;
          _reply = reply;
          _call = call;
        case CardReadProblem(:final word, :final which, :final resetsAt):
          _phase = _Phase.writing; // their words stay, to try again
          _note = switch (word) {
            'not_ready' => WordsCopy.notReady,
            'consent_needed' => WordsCopy.consent,
            'slow_down' => WordsCopy.slowDown,
            'needs_plan' => AiPlanCopy.cardByHand,
            'needs_credit' => AiPlanCopy.needsCredit,
            'limit' => AiPlanCopy.spent(which, resetsAt, DateTime.now()),
            _ => WordsCopy.failed,
          };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * .92),
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, widget.bottomPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: switch (_phase) {
            _Phase.writing || _Phase.reading => _writing(mq),
            _Phase.heard => _heardItems(mq),
            _Phase.screened => _screened(),
          },
        ),
      ),
    );
  }

  Widget _title(String text, MediaQueryData mq) {
    final room = mq.size.width - 2 * AdSpace.side - 56;
    final style = HeadlineFit.fitted(KpType.sheetTitle, text, room);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: text.replaceAll('\n', ' '),
            excludeSemantics: true,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: HeadlineFit.grow(style, text, room),
              child: CssParagraph(text, style: style),
            ),
          ),
        ),
        const SizedBox(width: 12),
        const AskMark(size: 44),
      ],
    );
  }

  List<Widget> _writing(MediaQueryData mq) {
    final reading = _phase == _Phase.reading;
    final left = WordsCopy.maxLength - _text.text.length;
    return [
      _title(WordsCopy.title, mq),
      const SizedBox(height: 10),
      Text(WordsCopy.lede, style: KpType.why),
      const SizedBox(height: 16),
      Container(
        constraints: const BoxConstraints(minHeight: 120),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          border: Border.all(color: _focus.hasFocus ? AdColors.ink : AdColors.fieldBorder, width: 2),
        ),
        child: Semantics(
          textField: true,
          label: WordsCopy.title.replaceAll('\n', ' '),
          child: Stack(
            children: [
              if (_text.text.isEmpty)
                ExcludeSemantics(
                  child: Text(WordsCopy.hint, style: KpType.message.copyWith(color: AdColors.placeholder)),
                ),
              EditableText(
                controller: _text,
                focusNode: _focus,
                readOnly: reading,
                style: KpType.message.copyWith(color: AdColors.ink),
                cursorColor: AdColors.vermilion,
                backgroundCursorColor: AdColors.placeholder,
                maxLines: 6,
                minLines: 4,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(WordsCopy.maxLength)],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          const SizedBox.square(dimension: 18, child: CustomPaint(painter: _MicPainter())),
          const SizedBox(width: 8),
          Expanded(child: Text(WordsCopy.mic, style: KpType.help)),
          // only near the limit: how many characters are left
          if (left <= 100) Text('$left', style: KpType.help.copyWith(color: left <= 20 ? AdColors.errorText : null)),
        ],
      ),
      if (_note != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(_note!, style: KpType.help.copyWith(color: AdColors.errorText)),
        ),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        label: WordsCopy.fill,
        busyLabel: WordsCopy.reading,
        loading: reading,
        onPressed: _text.text.trim().isEmpty ? null : _read,
      ),
      TextLinkButton(label: WordsCopy.close, onTap: widget.onClose),
    ];
  }

  List<Widget> _heardItems(MediaQueryData mq) {
    final h = _heard;
    Widget group(String label, List<Widget> chips) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: KpType.widgetLabel.copyWith(color: AdColors.muted)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      ),
    );
    return [
      _title(WordsCopy.heardTitle, mq),
      const SizedBox(height: 10),
      Text(WordsCopy.heardLede, style: KpType.why),
      if (h.blood != null)
        group(WordsCopy.blood, [
          _Chip(
            text: h.blood!.printed,
            spoken: h.blood!.spoken,
            colour: AdColors.vermilion,
            onRemove: () => setState(() => _heard = _heard.copyWith(clearBlood: true)),
          ),
        ]),
      if (h.allergies.isNotEmpty)
        group(WordsCopy.allergies, [
          for (final a in h.allergies)
            _Chip(
              text: a,
              colour: AdColors.haldi,
              onRemove: () => setState(() => _heard = _heard.copyWith(allergies: [..._heard.allergies]..remove(a))),
            ),
        ]),
      if (h.conditions.isNotEmpty)
        group(WordsCopy.conditions, [
          for (final c in h.conditions)
            _Chip(
              text: c,
              colour: AdColors.cardIndigo,
              onRemove: () => setState(() => _heard = _heard.copyWith(conditions: [..._heard.conditions]..remove(c))),
            ),
        ]),
      if (h.contacts.isNotEmpty)
        group(WordsCopy.contacts, [
          for (final p in h.contacts)
            _Chip(
              text: '${p.relation.label} · ${p.name} · ${p.printed}',
              colour: AdColors.green,
              onRemove: () => setState(() => _heard = _heard.copyWith(contacts: [..._heard.contacts]..remove(p))),
            ),
        ]),
      const SizedBox(height: 20),
      PrimaryButton(
        label: WordsCopy.apply,
        onPressed: heardNothing(h)
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onApply(h);
              },
      ),
      TextLinkButton(label: WordsCopy.again, onTap: () => setState(() => _phase = _Phase.writing)),
    ];
  }

  List<Widget> _screened() => [
    Semantics(
      liveRegion: true,
      child: Text(
        _reply,
        style: KpType.message.copyWith(color: AdColors.ink, fontWeight: FontWeight.w600),
      ),
    ),
    const SizedBox(height: 14),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final n in _call)
          Semantics(
            button: true,
            label: WordsCopy.call(n),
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
                    Text('Call $n', style: KpType.button),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
    const SizedBox(height: 8),
    TextLinkButton(label: WordsCopy.close, onTap: widget.onClose),
  ];
}

/// Something heard, as a die-cut chip with a small cross to remove it.
class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.colour, required this.onRemove, this.spoken});
  final String text;
  final String? spoken;
  final Color colour;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(left: 14),
    decoration: BoxDecoration(
      color: AdColors.white,
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      border: Border.all(color: colour, width: 2),
      boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Semantics(
            label: spoken ?? text,
            excludeSemantics: true,
            child: Text(text, style: KpType.chipText.copyWith(color: AdColors.ink, fontSize: 16)),
          ),
        ),
        Semantics(
          button: true,
          label: WordsCopy.remove(spoken ?? text),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onRemove();
            },
            child: SizedBox.square(dimension: 44, child: CustomPaint(painter: _CrossPainter(colour))),
          ),
        ),
      ],
    ),
  );
}

class _CrossPainter extends CustomPainter {
  const _CrossPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = colour
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c + const Offset(-5, -5), c + const Offset(5, 5), p)
      ..drawLine(c + const Offset(5, -5), c + const Offset(-5, 5), p);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.colour != colour;
}

/// A small microphone, drawn: the keyboard's own mic does the listening.
class _MicPainter extends CustomPainter {
  const _MicPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = AdColors.vermilion;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * .34, h * .06, w * .32, h * .56), Radius.circular(w * .16)),
        stroke,
      )
      ..drawArc(Rect.fromLTWH(w * .2, h * .2, w * .6, h * .56), .2, 2.74, false, stroke)
      ..drawLine(Offset(w / 2, h * .76), Offset(w / 2, h * .94), stroke);
  }

  @override
  bool shouldRepaint(_MicPainter old) => false;
}
