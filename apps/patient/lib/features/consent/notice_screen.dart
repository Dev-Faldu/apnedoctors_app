import 'package:flutter/widgets.dart';

import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../screens/kit.dart' show Section, Stacked, Txt;
import 'consent.dart';
import 'terms.dart';

/// The full privacy notice, as versioned in [Notice], in Porcelain: a Detail page (the back circle, the title, the
/// version as the line under it), each section as written, its points as a list, body size, nothing hidden. Opened from
/// Welcome's and the number screen's Privacy Policy, and from your rules.
class NoticeScreen extends StatelessWidget {
  const NoticeScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) =>
      _LegalPage(title: 'Privacy notice', meta: Notice.meta, sections: Notice.sections, onBack: onBack);
}

/// The Terms of use ([Terms]), the same page: opened from Welcome's and the number screen's Terms.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) =>
      _LegalPage(title: 'Terms of use', meta: Terms.meta, sections: Terms.sections, onBack: onBack);
}

class _LegalPage extends StatelessWidget {
  const _LegalPage({required this.title, required this.meta, required this.sections, this.onBack});
  final String title;
  final String meta;
  final List<NoticeSection> sections;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: title,
    onBack: onBack ?? () => Navigator.of(context).maybePop(),
    hero: Txt.sub(meta, muted: true),
    sections: [
      for (final s in sections)
        Section(
          s.heading,
          child: Stacked([
            if (s.text.isNotEmpty) _Blanked(s.text),
            for (final point in s.points) _Point(point),
          ], gap: 10),
        ),
    ],
  );
}

/// One point of a section, after a small ink dot.
class _Point extends StatelessWidget {
  const _Point(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final line = MediaQuery.textScalerOf(context).scale(16) * 1.5;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: line,
          child: Center(
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _Blanked(text)),
      ],
    );
  }
}

/// The notice's words; a [BLANK] would be marked and read out as "to be filled", so it can never pass for the real
/// thing.
class _Blanked extends StatelessWidget {
  const _Blanked(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final spans = <InlineSpan>[];
    final re = RegExp(r'\[([^\]]+)\]');
    var at = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(
        TextSpan(
          text: m.group(1),
          style: TextStyle(backgroundColor: c.warning, color: c.warningDeep),
          semanticsLabel: 'to be filled: ${m.group(1)!.toLowerCase()}',
        ),
      );
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(
        style: PorcelainText.body.copyWith(color: c.ink),
        children: spans,
      ),
    );
  }
}
