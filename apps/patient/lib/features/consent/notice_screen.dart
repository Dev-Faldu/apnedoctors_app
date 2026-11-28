import 'package:flutter/widgets.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/kp_icons.dart';
import 'consent.dart';

/// The full privacy notice, as versioned in [Notice]: plain sections, body size, nothing hidden. Any [BLANK] still to be
/// filled before launch is marked in haldi, so it can never pass for the real thing.
class NoticeScreen extends StatelessWidget {
  const NoticeScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final h1 = HeadlineFit.fitted(KpType.h1(), 'old are you?', width - 2 * AdSpace.side - 102);
    return ColoredBox(
      color: AdColors.paper,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 24, AdSpace.side, mq.padding.bottom + 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-12, 0),
                child: KpBackButton(
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  label: 'Back to your rules',
                ),
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: HeadlineFit.grow(h1, 'privacy', width - 2 * AdSpace.side),
                child: CssParagraph(Notice.title, style: h1),
              ),
            ),
            const SizedBox(height: 10),
            Text(Notice.meta, style: KpType.labelAside),
            const SizedBox(height: 10),
            for (final (i, s) in Notice.sections.indexed)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: i == 0
                    ? null
                    : const BoxDecoration(
                        border: Border(top: BorderSide(color: AdColors.line, width: 1.5)),
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(s.heading, style: KpType.noticeHeading)),
                    if (s.text.isNotEmpty) ...[const SizedBox(height: 6), _Blanked(s.text)],
                    for (final point in s.points)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 9, right: 10),
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
                              ),
                            ),
                            Expanded(child: _Blanked(point)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Body text with any [BLANK] marked in haldi.
class _Blanked extends StatelessWidget {
  const _Blanked(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\[([^\]]+)\]');
    var at = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(
        TextSpan(
          text: m.group(1),
          style: KpType.noticeBlank.copyWith(backgroundColor: AdColors.noteFill),
          semanticsLabel: 'to be filled: ${m.group(1)!.toLowerCase()}',
        ),
      );
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(style: KpType.why, children: spans));
  }
}
