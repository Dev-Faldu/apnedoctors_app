// G10, your rules: four rules written in the person's own voice on one card. ApneDoctors has already signed it (the
// a's mark); their name writes itself on the other line when they agree, and each rule's number turns into a mint
// tick, one after another, because the yes covers all four. Every answer to "What does this mean?" is the notice's own
// words (version 3), and "Ask about the notice" answers only from the notice (G10-ask).
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';
import '../sample.dart';

/// One rule: its words in the person's voice, the line under it, what it means (from the notice), and where in the
/// notice that comes from.
typedef _Rule = ({String title, String line, String means, String from});

const List<_Rule> _rules = [
  (
    title: 'My records are mine.',
    line: 'Only me, and the doctors I choose.',
    means: 'See, correct or delete your data, take back consent, and name someone to act for you.',
    from: 'Your rights',
  ),
  (
    title: 'Ask me before anyone looks.',
    line: 'Doctors see only what I share.',
    means: 'You. Doctors and hospitals you allow, for as long as you allow. Family you add. Never advertisers.',
    from: 'Who sees it',
  ),
  (
    title: 'My data is never sold.',
    line: 'Not to advertisers, ever.',
    means:
        'Making the app better and health research are off unless you turn them on, always with your name taken '
        'off, and you can turn them off any time.',
    from: 'Optional, only if you turn them on',
  ),
  (
    title: 'I can leave any time.',
    line: 'Download it all, or delete it.',
    means:
        'From the moment you ask, nothing about you is used. Everything is erased 30 days later, except records a '
        'hospital must keep by law.',
    from: 'How long we keep it',
  ),
];

/// G10: read the four rules, sign, go on. [signed] opens it already signed (the atlas's G10-yes).
///
/// In the app it is live: [name] is the short name About you saved, [onAgree] records the yes on the server
/// (`agree_to_care`, with the two optional switches as they stand) and returns what went wrong in words, or null; the
/// name writes itself only once the server has the yes. [onContinue] goes on where setup stands. Without them it's the
/// atlas's drawing over the sample world.
class YourRules extends StatefulWidget {
  const YourRules({super.key, this.signed = false, this.name, this.onAgree, this.onContinue, this.onNotice});

  final bool signed;
  final String? name;
  final Future<String?> Function({required bool improve, required bool research})? onAgree;
  final VoidCallback? onContinue;
  final VoidCallback? onNotice;

  @override
  State<YourRules> createState() => _YourRulesState();
}

class _YourRulesState extends State<YourRules> with SingleTickerProviderStateMixin {
  /// The ink: 0 unsigned, then the name writes (to .5), then the four ticks land (to 1).
  late final _ink = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late var _signed = widget.signed;
  var _done = false;
  var _thumped = false;
  var _improve = false;
  var _research = false;
  String? _note;
  DateTime? _signedAt;
  final _sigKey = GlobalKey();

  String get _name => widget.name ?? Sample.me;

  String get _time {
    final t = _signedAt;
    if (t == null) return '10:12';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    if (_signed) {
      _ink.value = 1;
      _done = true;
    }
    _ink.addListener(() {
      if (!_thumped && _ink.value >= .5) {
        _thumped = true;
        HapticFeedback.mediumImpact();
      }
    });
    _ink.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  /// Signing: the page glides down to the signature lines first, so the name is seen writing itself.
  Future<void> _sign() async {
    // signing (or signed): a second tap never records the yes twice (J-13)
    if (_signed) return;
    setState(() {
      _signed = true;
      _note = null;
    });
    final agree = widget.onAgree;
    if (agree != null) {
      final wrong = await agree(improve: _improve, research: _research);
      if (!mounted) return;
      if (wrong != null) {
        setState(() {
          _signed = false;
          _note = wrong;
        });
        return;
      }
      _signedAt = DateTime.now();
    }
    if (!mounted) return;
    if (porcelainMotion(context)) {
      final sig = _sigKey.currentContext;
      if (sig != null && sig.mounted) {
        await Scrollable.ensureVisible(
          sig,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeInOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
      if (mounted) _ink.forward(from: 0);
    } else {
      HapticFeedback.mediumImpact();
      _ink.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    // The version line (or when it was signed) sits under the button; with large words it moves into the page, so the
    // rules keep the room.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final when = Text(
      _done ? 'Signed today at $_time. Change it any time in You.' : 'Privacy notice, version 3, 30 November 2026.',
      textAlign: TextAlign.center,
      style: PorcelainText.caption.copyWith(color: c.muted),
    );
    return FlowStepScaffold(
      onBack: () => back(context),
      step: 4,
      total: 5,
      question: 'Your health, your rules',
      line: 'Four rules, in your words. We keep them.',
      action: _done
          ? dock('Continue', widget.onContinue ?? () => to(context, 'G8'))
          : dock(_signed ? 'Signing' : 'I agree', _signed ? null : _sign),
      footer: large ? null : when,
      body: Stacked([
        _RulesCard(ink: _ink, signed: _signed, sigKey: _sigKey, name: _name, time: _time),
        if (_note != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _note!,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.errorDeep),
            ),
          ),
        Center(
          child: CapsuleButton(
            label: 'Ask about the notice',
            icon: RisoGlyph.chat,
            tone: CapsuleTone.white,
            onPressed: () => to(context, 'G10-ask'),
          ),
        ),
        Section(
          'Only if you want',
          child: ListCard(
            indent: 16,
            children: [
              ToggleRow(
                'Help make ApneDoctors better',
                subtitle: 'Off unless you turn it on. Your name taken off.',
                on: _improve,
                onChanged: _done ? null : (v) => setState(() => _improve = v),
              ),
              ToggleRow(
                'Approved health research',
                subtitle: 'Only studies an ethics board approved. Name off.',
                on: _research,
                onChanged: _done ? null : (v) => setState(() => _research = v),
              ),
            ],
          ),
        ),
        Center(
          child: TextLink(label: 'Read the whole notice', onPressed: widget.onNotice ?? () {}),
        ),
        if (large) when,
      ]),
    );
  }
}

/// The card: "PRIYA'S RULES", the four rules, a dashed line, and the two signatures.
class _RulesCard extends StatelessWidget {
  const _RulesCard({
    required this.ink,
    required this.signed,
    required this.sigKey,
    required this.name,
    required this.time,
  });

  final String name;
  final String time;

  final Animation<double> ink;
  final bool signed;
  final GlobalKey sigKey;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      container: true,
      label: '$name’s rules${signed ? ', signed' : ''}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.hero),
          border: Border.all(color: c.hairline),
          boxShadow: p.shadows.floatHero,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${name.toUpperCase()}’S RULES',
              style: PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: 1.8),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _rules.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              Entrance(
                index: 4 + i,
                child: _RuleRow(n: i + 1, rule: _rules[i], ink: ink, at: .58 + i * .1),
              ),
            ],
            const SizedBox(height: 22),
            CustomPaint(size: const Size(double.infinity, 1), painter: _Dashes(c.hairlineStrong)),
            const SizedBox(height: 18),
            KeyedSubtree(
              key: sigKey,
              child: _Signatures(ink: ink, signed: signed, name: name, time: time),
            ),
          ],
        ),
      ),
    );
  }
}

/// A rule: its number (a riso numeral that turns into a mint tick once signed), its words, and what it means.
class _RuleRow extends StatefulWidget {
  const _RuleRow({required this.n, required this.rule, required this.ink, required this.at});

  final int n;
  final _Rule rule;
  final Animation<double> ink;

  /// Where on the ink this rule's tick lands.
  final double at;

  @override
  State<_RuleRow> createState() => _RuleRowState();
}

class _RuleRowState extends State<_RuleRow> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final r = widget.rule;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedBuilder(
          animation: widget.ink,
          builder: (context, _) => _Numeral(n: widget.n, ticked: widget.ink.value >= widget.at),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.title, style: PorcelainText.headline.copyWith(color: c.ink)),
              const SizedBox(height: 3),
              Text(r.line, style: PorcelainText.sub.copyWith(color: c.muted)),
              Pressable(
                onTap: () => setState(() => _open = !_open),
                semanticLabel: 'What does this mean? ${r.title}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'What does this mean?',
                          style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _open ? .5 : 0,
                        duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
                        child: RisoIcon(RisoGlyph.down, size: 14, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: _open ? _Means(r) : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What a rule means, in the notice's own words, with the part of the notice it comes from.
class _Means extends StatelessWidget {
  const _Means(this.rule);

  final _Rule rule;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
      decoration: BoxDecoration(
        color: c.lilac.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        border: Border(left: BorderSide(color: c.lilacDeep, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rule.means, style: PorcelainText.sub.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          Text(
            'From the notice: ${rule.from}',
            style: PorcelainText.caption.copyWith(color: c.lilacDeep, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// A rule's number, printed riso style (ink over a lilac print a little off register); signed, a mint tick pops in.
class _Numeral extends StatelessWidget {
  const _Numeral({required this.n, required this.ticked});

  final int n;
  final bool ticked;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final style = PorcelainText.title.copyWith(fontSize: 32, height: 1, fontWeight: FontWeight.w800);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return SizedBox(
      width: 38,
      height: 38,
      child: AnimatedSwitcher(
        duration: motion ? const Duration(milliseconds: 380) : const Duration(microseconds: 1),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: a,
          child: FadeTransition(opacity: a, child: child),
        ),
        child: ticked
            ? Container(
                key: const ValueKey('tick'),
                decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: RisoIcon(RisoGlyph.check, size: 18, color: c.mintDeep),
              )
            : Stack(
                key: const ValueKey('n'),
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: const Offset(3, 3),
                    child: Text(
                      '$n',
                      textScaler: scaler,
                      style: style.copyWith(color: c.lilacPrint),
                    ),
                  ),
                  Text(
                    '$n',
                    textScaler: scaler,
                    style: style.copyWith(color: c.ink),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Two lines to sign: ApneDoctors (already signed with the a) and the person (their name writes itself as they agree).
/// Side by side; stacked when the words are large or the card is narrow.
class _Signatures extends StatelessWidget {
  const _Signatures({required this.ink, required this.signed, required this.name, required this.time});

  final String name;
  final String time;

  final Animation<double> ink;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final big = MediaQuery.textScalerOf(context).scale(10) > 13;
    final ours = _Line(
      writing: Semantics(
        label: 'ApneDoctors',
        child: ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const AMark(size: 22),
              Flexible(
                child: Transform.translate(
                  offset: const Offset(0, 1),
                  child: _Hand('pneDoctors', color: c.ink),
                ),
              ),
            ],
          ),
        ),
      ),
      under: 'WE KEEP THESE',
    );
    final yours = AnimatedBuilder(
      animation: ink,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(math.min(1, ink.value / .5));
        return _Line(
          writing: ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: t,
              child: _Hand(name == Sample.me ? Sample.meFull : name, color: c.ink),
            ),
          ),
          under: ink.value >= 1 ? 'SIGNED $time' : 'YOUR YES',
          lit: ink.value >= .5,
        );
      },
    );
    return big
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ours, const SizedBox(height: 16), yours])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: ours),
              const SizedBox(width: 16),
              Expanded(child: yours),
            ],
          );
  }
}

/// One signature line: what's written on it, the line, and the small caps under it.
class _Line extends StatelessWidget {
  const _Line({required this.writing, required this.under, this.lit = true});

  final Widget writing;
  final String under;

  /// The line is ink once signed; until then it waits, dashed.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 30,
          child: Align(alignment: Alignment.bottomLeft, child: writing),
        ),
        const SizedBox(height: 4),
        lit
            ? Container(height: 1.5, color: c.ink)
            : CustomPaint(size: const Size(double.infinity, 1.5), painter: _Dashes(c.hairlineStrong, thick: 1.5)),
        const SizedBox(height: 6),
        Text(
          under,
          style: PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: 1.4),
        ),
      ],
    );
  }
}

/// A name as signed: bold, leaning forward, on one line.
class _Hand extends StatelessWidget {
  const _Hand(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Transform(
    transform: Matrix4.skewX(-.2),
    alignment: Alignment.bottomLeft,
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.fade,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
      style: PorcelainText.headline.copyWith(color: color, fontWeight: FontWeight.w800, letterSpacing: -.4),
    ),
  );
}

class _Dashes extends CustomPainter {
  _Dashes(this.colour, {this.thick = 1});

  final Color colour;
  final double thick;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = thick;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 5, size.width), size.height / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour || old.thick != thick;
}

/// G10-ask: ask about the notice. It answers only from the notice's own words and says which part; when the notice
/// doesn't say, it says so.
class RulesAsk extends StatelessWidget {
  const RulesAsk({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SheetScreen(
      title: 'Ask about the notice',
      behind: const YourRules(),
      child: Stacked([
        const Bubble('Can my mom see my period dates?', mine: true),
        const _Answer(
          'No. Your space is only yours: not your family, not a guardian or parent, unless you send something '
          'yourself.',
          from: 'Your space',
        ),
        const Bubble('Where are your servers?', mine: true),
        const _Answer('The notice doesn’t say. Our grievance officer can tell you.'),
        const SizedBox(height: 4),
        const FieldCapsule(label: 'Ask about the notice', icon: RisoGlyph.chat),
        Text(
          'Answers come only from the notice. When it doesn’t say, we tell you.',
          textAlign: TextAlign.center,
          style: PorcelainText.caption.copyWith(color: c.muted),
        ),
      ], gap: 10),
    );
  }
}

/// An answer from the notice: the words, and the part they come from in mint (or nothing, when the notice is silent).
class _Answer extends StatelessWidget {
  const _Answer(this.text, {this.from});

  final String text;
  final String? from;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final f = from;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .82),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: c.card,
            border: Border.all(color: c.hairline),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(6),
              bottomRight: Radius.circular(20),
            ),
            boxShadow: p.shadows.floatChrome,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: PorcelainText.body.copyWith(color: c.ink)),
              if (f != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.mint),
                  child: Text(
                    'From the notice: $f',
                    style: PorcelainText.caption.copyWith(color: c.mintDeep, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
