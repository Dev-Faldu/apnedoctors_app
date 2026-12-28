// TS5 Moderation for Discover's shorts in the real app (plan/deep/16; 20261228180000_shorts): each doctor's first five
// and any line she kept, oldest first, then published shorts someone reported (why, in their words, never who). Watch
// it, then put it out, keep it up, or take it down with a reason she reads. Never one's own short; every decision kept in
// the trust log.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/discover/shorts.dart';
import '../../features/discover/video.dart';
import '../kit.dart';

class LiveTrustShorts extends StatefulWidget {
  const LiveTrustShorts({super.key, this.sample});

  final LiveShorts? sample;

  @override
  State<LiveTrustShorts> createState() => _LiveTrustShortsState();
}

class _LiveTrustShortsState extends State<LiveTrustShorts> {
  String? _word;
  String? _busy;

  // the sample is kept once: the entry builds a new one each time the route rebuilds
  late final LiveShorts? _sample = widget.sample;

  LiveShorts? get _live => _sample ?? LiveWorld.maybeOf(context)?.shorts;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final live = _live;
    if (live == null) return;
    final r = await live.service.trust();
    if (!mounted) return;
    setState(() {
      if (r.ok) live.team = r.value;
      _word = r.ok ? null : r.word;
    });
  }

  Future<void> _decide(Short s, {required bool out}) async {
    String? reason;
    if (!out) {
      final field = TextEditingController();
      reason = await showPorcelainSheet<String>(
        context,
        title: ShortWords.takeDown,
        builder: (c) => StatefulBuilder(
          builder: (c, set) => Stacked([
            PzInput(controller: field, hint: ShortWords.reasonHint, lines: 2, onChanged: (_) => set(() {})),
            CapsuleButton(
              label: ShortWords.takeDown,
              expand: true,
              onPressed: field.text.trim().length < 3 ? null : () => Navigator.of(c).pop(field.text.trim()),
            ),
          ]),
        ),
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = s.id);
    final w = await _live!.service.decide(s.id, out: out, reason: reason);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _word = w;
    });
    if (w == null) await _read();
  }

  Widget _one(Short s, {required bool reported}) {
    final live = _live!;
    final c = Porcelain.of(context).colors;
    final still = ColoredBox(color: c.stack1);
    return PorcelainCard(
      child: Stacked([
        Txt.title(s.title),
        Txt.sub('${s.doctor.title} · ${s.doctor.verified} · ${s.topic} · ${ShortWords.length(s.seconds)}', muted: true),
        ClipRRect(
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          child: AspectRatio(
            aspectRatio: 9 / 14,
            child: live.realVideo ? ShortVideo(link: () => live.service.videoUrl(s.videoPath), still: still) : still,
          ),
        ),
        for (final l in s.captions) Txt.sub(l),
        if (s.firstFive) const Txt.caption(ShortWords.firstFive),
        if (s.keptLine != null) Txt.sub(ShortWords.kept(s.keptLine!, s.keepReason ?? ''), color: c.warningDeep),
        for (final r in s.reports)
          Txt.sub('${ShortWords.reportWhy[r.why] ?? r.why}${r.words == null ? '' : ': “${r.words}”'}', muted: true),
        Wrapped([
          CapsuleButton(
            label: reported ? ShortWords.keepUp : ShortWords.publish,
            busy: _busy == s.id,
            onPressed: _busy != null ? null : () => unawaited(_decide(s, out: true)),
          ),
          CapsuleButton(
            label: ShortWords.takeDown,
            tone: CapsuleTone.white,
            onPressed: _busy != null ? null : () => unawaited(_decide(s, out: false)),
          ),
        ]),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final team = _live?.team;
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      onBack: () => back(context),
      title: ShortWords.teamTitle,
      hero: const Txt.sub(
        'Each doctor’s first five, any line she kept, and shorts someone reported. Never by who asks or pays.',
        muted: true,
      ),
      sections: [
        if (team == null && _word == null)
          const Txt.caption('Reading what waits…')
        else if (team == null)
          Txt.sub(ShortWords.refusal(_word), color: c.errorDeep)
        else ...[
          if (_word != null) Txt.sub(ShortWords.refusal(_word), color: c.errorDeep),
          if (team.review.isEmpty && team.reported.isEmpty) const Txt.sub(ShortWords.teamNone),
          if (team.review.isNotEmpty)
            Section('Waiting', child: Stacked([for (final s in team.review) _one(s, reported: false)])),
          if (team.reported.isNotEmpty)
            Section('Reported', child: Stacked([for (final s in team.reported) _one(s, reported: true)])),
        ],
      ],
    );
  }
}
