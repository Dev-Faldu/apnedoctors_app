// Discover's shorts in the real app (plan/deep/10 SHORT, T1, T7, T9, DOC), on the live `shorts` functions and Storage
// (20261228180000_shorts): today's five (the same all day), a short playing from its one-hour link with her captions,
// Follow (never names you to the doctor), Report in two taps (told the outcome), the doctors you follow and a doctor's
// shorts. Education only; no comments: patients never talk to other patients.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/discover/shorts.dart';
import '../../features/discover/video.dart';
import '../kit.dart';

LiveShorts? _shortsOf(BuildContext c) => LiveWorld.maybeOf(c)?.shorts;

void _openShort(BuildContext context, Short s) {
  _shortsOf(context)?.open = s;
  to(context, 'SHORT');
}

void _openDoctor(BuildContext context, ShortDoctor d) {
  LiveWorld.read(context)?.anon?.doctorOpen = d.id;
  to(context, 'DOC');
}

/// A short as a card: which of five, how long, its title and the doctor.
class ShortCard extends StatelessWidget {
  const ShortCard({super.key, required this.short, this.place});

  final Short short;
  final String? place;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return PorcelainCard(
      onTap: () => _openShort(context, short),
      child: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            KindPill(label: short.topic, palette: PorcelainKind.visit.palette(p.colors)),
            Txt.caption([?place, ShortWords.length(short.seconds)].join(' · ')),
          ],
        ),
        Txt.title(short.title),
        Txt.sub([short.doctor.title, ?short.doctor.speciality].join(' · '), muted: true),
      ], gap: 6),
    );
  }
}

/// T1's shorts, for Discover's For you: today's five, read once a visit; nothing yet says so.
class TodaysShorts extends StatefulWidget {
  const TodaysShorts({super.key});

  @override
  State<TodaysShorts> createState() => _TodaysShortsState();
}

class _TodaysShortsState extends State<TodaysShorts> {
  String? _word;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final s = _shortsOf(context);
    if (s == null) return;
    final r = await s.service.today();
    if (!mounted) return;
    setState(() {
      if (r.ok) s.today = r.value;
      _word = r.ok ? null : r.word;
    });
  }

  @override
  Widget build(BuildContext context) {
    final five = _shortsOf(context)?.today;
    return Section(
      ShortWords.shortsTitle,
      child: five == null
          ? (_word == null
                ? const Txt.sub(ShortWords.reading, muted: true)
                : Stacked([
                    Txt.sub(ShortWords.refusal(_word), muted: true),
                    CapsuleButton(label: 'Try again', tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
                  ], gap: 10))
          : five.isEmpty
          ? const Txt.sub(ShortWords.none, muted: true)
          : Stacked([for (final (i, s) in five.indexed) ShortCard(short: s, place: ShortWords.ofFive(i, five.length))]),
    );
  }
}

/// The video, or a still frame where nothing plays (the atlas and the tests): her title and first line on the stack.
class _Frame extends StatelessWidget {
  const _Frame(this.short);

  final Short short;

  @override
  Widget build(BuildContext context) {
    final live = _shortsOf(context);
    final c = Porcelain.of(context).colors;
    final p = Porcelain.of(context);
    // what shows before the first frame plays: her topic and length on top, her first line at the foot
    final still = Container(
      color: c.stack1,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              KindPill(label: short.topic, palette: PorcelainKind.visit.palette(p.colors)),
              KindPill(label: ShortWords.length(short.seconds), palette: PorcelainKind.later.palette(p.colors)),
            ],
          ),
          const Spacer(),
          if (short.captions.isNotEmpty) PorcelainCard(child: Txt.sub('“${short.captions.first}”')),
        ],
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(PorcelainRadius.hero),
      child: AspectRatio(
        aspectRatio: 9 / 14,
        child: live != null && live.realVideo
            ? ShortVideo(link: () => live.service.videoUrl(short.videoPath), still: still)
            : still,
      ),
    );
  }
}

/// SHORT: the short playing, her captions, Follow, Report in two taps, her page.
class LiveShort extends StatefulWidget {
  const LiveShort({super.key});

  @override
  State<LiveShort> createState() => _LiveShortState();
}

class _LiveShortState extends State<LiveShort> {
  String? _said;
  var _busy = false;

  Short? get _s => _shortsOf(context)?.open;

  Future<void> _follow(Short s) async {
    final live = _shortsOf(context)!;
    setState(() => _busy = true);
    final w = await live.service.follow(s.doctor.id, on: !s.following);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (w == null) {
        live.open = s.copyWith(following: !s.following);
        live.today = [
          for (final t in live.today ?? const <Short>[])
            t.doctor.id == s.doctor.id ? t.copyWith(following: !s.following) : t,
        ];
      }
      _said = w == null ? null : ShortWords.refusal(w);
    });
  }

  Future<void> _report(Short s) async {
    final why = await showPorcelainSheet<String>(
      context,
      title: ShortWords.reportTitle,
      builder: (c) => ListCard(
        children: [
          for (final MapEntry(key: k, value: v) in ShortWords.reportWhy.entries)
            ListRow(title: v, onTap: () => Navigator.of(c).pop(k)),
        ],
      ),
    );
    if (why == null || !mounted) return;
    final w = await _shortsOf(context)!.service.report(s.id, why);
    if (!mounted) return;
    setState(() => _said = w == null ? ShortWords.reportSent : ShortWords.refusal(w));
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final c = Porcelain.of(context).colors;
    if (s == null) {
      return DetailScaffold(
        title: ShortWords.shortsTitle,
        onBack: () => back(context),
        sections: const [Txt.sub(ShortWords.gone, muted: true)],
      );
    }
    return DetailScaffold(
      title: s.title,
      onBack: () => back(context),
      hero: Txt.sub([s.doctor.title, ?s.doctor.speciality, s.doctor.verified].join(' · '), muted: true),
      sections: [
        _Frame(s),
        Section(
          ShortWords.captions,
          child: PorcelainCard(child: Stacked([for (final l in s.captions) Txt.sub(l)], gap: 8)),
        ),
        Txt.sub(ShortWords.education, muted: true),
        Wrapped([
          CapsuleButton(
            label: s.following ? ShortWords.following : ShortWords.follow,
            tone: CapsuleTone.white,
            busy: _busy,
            onPressed: () => unawaited(_follow(s)),
          ),
          CapsuleButton(label: ShortWords.report, tone: CapsuleTone.white, onPressed: () => unawaited(_report(s))),
        ]),
        if (_said != null)
          Semantics(
            liveRegion: true,
            child: Txt.sub(_said!, color: _said == ShortWords.reportSent ? c.ink : c.errorDeep),
          ),
        Txt.caption(ShortWords.followLine),
        Txt.caption(ShortWords.noComments),
      ],
      action: dock(ShortWords.doctorPage, () => _openDoctor(context, s.doctor)),
    );
  }
}

/// DOC's part: Follow, and the doctor's shorts that are out.
class DoctorShorts extends StatefulWidget {
  const DoctorShorts({super.key, required this.doctorId});

  final String doctorId;

  @override
  State<DoctorShorts> createState() => _DoctorShortsState();
}

class _DoctorShortsState extends State<DoctorShorts> {
  List<Short>? _shorts;
  bool? _following;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final live = _shortsOf(context);
    if (live == null) return;
    final (r, f) = await (live.service.doctorShorts(widget.doctorId), live.service.following()).wait;
    if (!mounted) return;
    setState(() {
      _shorts = r.value ?? const [];
      _following = f.value?.any((d) => d.id == widget.doctorId) ?? false;
    });
  }

  Future<void> _follow() async {
    final live = _shortsOf(context)!;
    setState(() => _busy = true);
    final on = !(_following ?? false);
    final w = await live.service.follow(widget.doctorId, on: on);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (w == null) _following = on;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_shortsOf(context) == null) return const SizedBox.shrink();
    final shorts = _shorts;
    return Stacked([
      Wrapped([
        CapsuleButton(
          label: (_following ?? false) ? ShortWords.following : ShortWords.follow,
          tone: CapsuleTone.white,
          busy: _busy || _following == null,
          onPressed: _following == null ? null : () => unawaited(_follow()),
        ),
      ]),
      const Txt.caption(ShortWords.followLine),
      if (shorts != null && shorts.isNotEmpty)
        Section(ShortWords.doctorShorts, child: Stacked([for (final s in shorts) ShortCard(short: s)])),
    ], gap: 10);
  }
}

/// T9: the doctors you follow, with Unfollow.
class LiveFollowing extends StatefulWidget {
  const LiveFollowing({super.key});

  @override
  State<LiveFollowing> createState() => _LiveFollowingState();
}

class _LiveFollowingState extends State<LiveFollowing> {
  List<ShortDoctor>? _list;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final r = await _shortsOf(context)!.service.following();
    if (mounted) setState(() => _list = r.value ?? const []);
  }

  Future<void> _unfollow(ShortDoctor d) async {
    final w = await _shortsOf(context)!.service.follow(d.id, on: false);
    if (w == null && mounted) setState(() => _list = [...?_list]..removeWhere((x) => x.id == d.id));
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return PlainPage(
      title: ShortWords.followingTitle,
      children: [
        const Txt.sub(ShortWords.followLine, muted: true),
        if (list == null)
          const Txt.caption(ShortWords.reading)
        else if (list.isEmpty)
          const Txt.sub(ShortWords.followingNone)
        else
          ListCard(
            children: [
              for (final d in list)
                ListRow(
                  title: d.title,
                  subtitle: d.speciality,
                  leading: const IconCircle(glyph: RisoGlyph.care, kind: PorcelainKind.visit),
                  onTap: () => _openDoctor(context, d),
                  below: CapsuleButton(
                    label: ShortWords.unfollow,
                    tone: CapsuleTone.white,
                    onPressed: () => unawaited(_unfollow(d)),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// T7: what you reported, and what the team decided.
class LiveReports extends StatefulWidget {
  const LiveReports({super.key});

  @override
  State<LiveReports> createState() => _LiveReportsState();
}

class _LiveReportsState extends State<LiveReports> {
  List<ShortReport>? _list;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final r = await _shortsOf(context)!.service.myReports();
    if (mounted) setState(() => _list = r.value ?? const []);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return PlainPage(
      title: ShortWords.yourReports,
      children: [
        if (list == null)
          const Txt.caption(ShortWords.reading)
        else if (list.isEmpty)
          const Txt.sub('Nothing reported. Report a short from its page, in two taps.')
        else
          ListCard(
            children: [
              for (final r in list)
                ListRow(
                  title: r.title,
                  subtitle: '${ShortWords.reportWhy[r.why] ?? r.why} · ${ShortWords.outcome(r.outcome)}',
                  leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.later),
                ),
            ],
          ),
      ],
    );
  }
}
