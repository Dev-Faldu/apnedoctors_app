// The specialty tools in the real app (plan/deep/11 S3, plan/deep/12), on `20261229090000_pro_tools`: S3 her Pro, her
// specialty's tools from the server's table, each a switch, any tool from another specialty added, kept while a
// person checks her; P5's Your tools; and each tool that runs on the live server. S7 first: the reviews she set on
// her own signed prescriptions, past their date first, a reminder in her words sent only by her, once in three days.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/pro/machines.dart' show MAnswer;
import '../../features/pro/growth.dart';
import '../../features/pro/iap_2023.dart';
import '../../features/pro/pregnancy.dart';
import '../../features/pro/tools.dart';
import '../../shared/widgets/living_a.dart';
import '../kit.dart';
import 'pro_kit.dart';

part 'pro16_growth.dart';
part 'pro17_pregnancy.dart';

/// Reads what a tool page shows, cache-first: the kept read at once, the server after it; says what happened.
mixin _ToolRead<T extends StatefulWidget> on State<T> {
  LiveTools? tools;
  bool failed = false;
  String? refused;
  bool reading = false;

  LiveTools? get sample;
  Future<void> load();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (tools != null) return;
    final t = sample ?? LiveWorld.maybeOf(context)?.pro?.toolsLive;
    if (t == null) return;
    tools = t;
    unawaited(again());
  }

  Future<void> again() async {
    if (reading) return;
    setState(() => reading = true);
    try {
      await load();
    } finally {
      if (mounted) setState(() => reading = false);
    }
  }

  void outcome(MAnswer<Object?> r) {
    if (!mounted) return;
    setState(() {
      failed = !r.ok;
      refused = switch (r.word) {
        'not_a_doctor' || 'not_a_verified_doctor' || 'off' => r.word,
        _ => null,
      };
    });
  }

  Widget waiting(String label) {
    if (!failed) {
      return Semantics(
        label: label,
        child: const ExcludeSemantics(
          child: Skeleton(
            label: null,
            child: Column(
              children: [
                SkeletonLine(style: PorcelainText.title),
                SizedBox(height: 12),
                SkeletonLine(style: PorcelainText.body, widthFactor: .7),
              ],
            ),
          ),
        ),
      );
    }
    return PorcelainCard(
      child: Stacked([
        const ProIconCircle(RisoGlyph.calendar),
        Txt.title(refused != null ? ToolWords.refusal(refused) : ToolWords.neverRead),
        if (refused == null)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: ToolWords.tryAgain, tone: CapsuleTone.white, busy: reading, onPressed: again),
          ),
      ], gap: 8),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- S3

abstract final class LiveBuiltWords {
  static const title = 'Your Pro, built for you';
  static const core = 'Every Pro has';
  static const always = 'Always on';
  static const addedTitle = 'Added by you';
  static const add = 'Add a tool from another specialty';
  static const addTitle = 'Add a tool';
  static const addNote = 'Your specialty stays as your register says. Only the tool is added.';
  static const rule = 'Every number a tool works out names its formula and source. No tool makes a clinical judgement.';
  static const open = 'Open my Pro';
  static const waiting = 'Kept as you set it. Your Pro opens once a person approves you.';
  static const backToReview = 'Back to my review';
  static const noSpecialty = 'Your specialty';
  static String soonSub(String does) => '$does · switches on soon';
  static const coreTools = <(String, String, RisoGlyph)>[
    ('Today', 'Your day, the next patient, what needs you', RisoGlyph.today),
    ('Briefs', 'Each patient’s story before they walk in', RisoGlyph.records),
    ('The pad', 'Prescriptions you write and sign', RisoGlyph.capsule),
    ('Inbox', 'Critical values, reports and patients’ messages', RisoGlyph.chat),
    ('Letters', 'Referrals and certificates, signed by you', RisoGlyph.degree),
  ];
}

/// S3 in the real app: her specialty as her register entry says, her own tools as switches, tools added from other
/// specialties, the core always on. Every switch is saved on the server; a person approving her opens it all.
class LiveProBuilt extends StatefulWidget {
  const LiveProBuilt({super.key, this.sample, this.sampleName});

  final LiveTools? sample;

  /// The sample doctor's name in the atlas; the real app reads hers.
  final String? sampleName;

  @override
  State<LiveProBuilt> createState() => _LiveProBuiltState();
}

class _LiveProBuiltState extends State<LiveProBuilt> with _ToolRead<LiveProBuilt> {
  final _busy = <String>{};
  String? _error;

  @override
  LiveTools? get sample => widget.sample;

  @override
  Future<void> load() async {
    final t = tools!;
    final r = await t.service.mine();
    if (r.value case final v?) t.mine = v;
    outcome(r);
  }

  Future<void> _set(ToolState s, bool on) async {
    final t = tools!;
    final mine = t.mine;
    if (mine == null || _busy.contains(s.info.id)) return;
    setState(() {
      _busy.add(s.info.id);
      _error = null;
      t.mine = mine.withTool(s.info.id, on);
    });
    final r = await t.service.set(s.info.id, on);
    if (!mounted) return;
    setState(() {
      _busy.remove(s.info.id);
      if (!r.ok) {
        t.mine = t.mine?.withTool(s.info.id, !on);
        _error = ToolWords.refusal(r.word);
      }
    });
  }

  Future<void> _addSheet() => showPorcelainSheet<void>(
    context,
    title: LiveBuiltWords.addTitle,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) {
        final c = Porcelain.of(context).colors;
        final others = [
          for (final s in tools?.mine?.tools ?? const <ToolState>[])
            if (!s.own) s,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in others) ...[
              ChoiceCapsule(
                label: '${s.info.specialty}: ${s.info.name}',
                selected: tools?.mine?.isOn(s.info.id) ?? false,
                onTap: () async {
                  await _set(s, !(tools?.mine?.isOn(s.info.id) ?? false));
                  setSheet(() {});
                },
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            Text(
              LiveBuiltWords.addNote,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
          ],
        );
      },
    ),
  );

  ListRow _row(ToolState s) {
    final on = tools?.mine?.isOn(s.info.id) ?? s.on;
    return ListRow(
      title: s.info.name,
      subtitle: liveTools.contains(s.info.id) ? s.info.does : LiveBuiltWords.soonSub(s.info.does),
      leading: ProIconCircle(s.info.glyph),
      trailing: PzToggle(on: on, label: s.info.name, onChanged: _busy.contains(s.info.id) ? null : (v) => _set(s, v)),
      onTap: _busy.contains(s.info.id) ? null : () => _set(s, !on),
      chevron: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mine = tools?.mine;
    final world = LiveWorld.maybeOf(context);
    final full = world?.pro?.me?.fullName ?? (world?.me.full.isNotEmpty == true ? world!.me.full : widget.sampleName);
    final name = full == null ? null : (full.startsWith('Dr ') ? full : 'Dr $full');
    final approved = mine?.approved ?? true;
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: PorcelainText.row.copyWith(color: c.ink)),
    );
    return DetailScaffold(
      title: LiveBuiltWords.title,
      onBack: () => back(context),
      hero: mine == null ? null : _HerPro(name: name, speciality: mine.speciality),
      sections: [
        if (mine == null)
          waiting(ToolWords.reading)
        else ...[
          if (failed) const Txt.label(ToolWords.cantRead, muted: true),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label(ToolWords.forSpecialty(mine.speciality)),
              if (mine.own.isEmpty)
                const Txt.sub(ToolWords.coreOnly, muted: true)
              else
                ListCard(children: [for (final s in mine.own) _row(s)]),
            ],
          ),
          if (mine.added.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label(LiveBuiltWords.addedTitle),
                ListCard(children: [for (final s in mine.added) _row(s)]),
              ],
            ),
          if (_error case final e?) Semantics(liveRegion: true, child: Txt.label(e, color: c.warningDeep)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(label: LiveBuiltWords.add, onPressed: _addSheet),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label(LiveBuiltWords.core),
              ListCard(
                children: [
                  for (final (t, d, g) in LiveBuiltWords.coreTools)
                    ListRow(
                      title: t,
                      subtitle: d,
                      leading: ProIconCircle(g),
                      trailing: Text(LiveBuiltWords.always, style: PorcelainText.label.copyWith(color: c.muted)),
                      chevron: false,
                    ),
                ],
              ),
            ],
          ),
          Text(LiveBuiltWords.rule, style: PorcelainText.body.copyWith(color: c.muted)),
          if (!approved) Txt.sub(LiveBuiltWords.waiting, color: Porcelain.of(context).palette.deep),
        ],
      ],
      action: mine == null
          ? null
          : approved
          ? CapsuleButton(label: LiveBuiltWords.open, large: true, expand: true, onPressed: () => to(context, 'P5'))
          : CapsuleButton(
              label: LiveBuiltWords.backToReview,
              large: true,
              expand: true,
              onPressed: () => to(context, 'P4'),
            ),
    );
  }
}

/// Her Pro on one card: the a beside her name, Pro and her specialty as indigo pills, and Pro's own bar drawn small.
class _HerPro extends StatelessWidget {
  const _HerPro({this.name, this.speciality});

  final String? name;
  final String? speciality;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pro = p.palette;
    Widget pill(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: pro.fill),
      child: Text(t, style: PorcelainText.label.copyWith(color: pro.deep)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ACircle(size: 44, child: LivingA(size: 24, eyes: c.brandEyes)),
            const SizedBox(width: 12),
            if (name case final n?)
              Expanded(
                child: FitText(n, style: PorcelainText.title.copyWith(color: c.ink)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [pill('Pro'), pill(speciality ?? LiveBuiltWords.noSpecialty)]),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card - 6)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                RisoIcon(RisoGlyph.today, size: 22, color: c.ink),
                RisoIcon(RisoGlyph.patients, size: 22, color: c.muted),
                ACircle(size: 36, child: LivingA(size: 18, eyes: c.brandEyes)),
                RisoIcon(RisoGlyph.chat, size: 22, color: c.muted),
                RisoIcon(RisoGlyph.studio, size: 22, color: c.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------- P5's Your tools

/// P5's Your tools: her list tools that are on and run live (each opens its page), her other tools as one line, and
/// a way to S3. Nothing shows until her tools are read; a read that fails keeps the last one.
class DayTools extends StatefulWidget {
  const DayTools({super.key, this.sample});

  final LiveTools? sample;

  @override
  State<DayTools> createState() => _DayToolsState();
}

class _DayToolsState extends State<DayTools> with _ToolRead<DayTools> {
  @override
  LiveTools? get sample => widget.sample;

  @override
  Future<void> load() async {
    final t = tools!;
    final r = await t.service.mine();
    if (r.value case final v?) t.mine = v;
    outcome(r);
  }

  @override
  Widget build(BuildContext context) {
    final mine = tools?.mine;
    if (mine == null) return const SizedBox.shrink();
    final lists = [
      for (final s in mine.on)
        if (s.info.shape == ToolShape.list && liveTools.contains(s.info.id)) s,
    ];
    return Section(
      ToolWords.yourTools,
      child: ListCard(
        children: [
          for (final s in lists)
            ListRow(
              title: s.info.name,
              subtitle: s.info.does,
              leading: ProIconCircle(s.info.glyph),
              onTap: () => to(context, s.info.id),
            ),
          ListRow(
            title: ToolWords.manage,
            subtitle: ToolWords.manageLine,
            leading: const ProIconCircle(RisoGlyph.studio),
            onTap: () => to(context, 'S3'),
          ),
        ],
      ),
    );
  }
}

/// A patient's page's tools: her tools for one person that are on and run live (S8's growth and vaccines), each
/// opening for them. Nothing shows until her tools are read, or when none is on.
class PatientTools extends StatefulWidget {
  const PatientTools({super.key, required this.patientKey, required this.name, this.sample});

  final String patientKey;
  final String name;
  final LiveTools? sample;

  @override
  State<PatientTools> createState() => _PatientToolsState();
}

class _PatientToolsState extends State<PatientTools> with _ToolRead<PatientTools> {
  @override
  LiveTools? get sample => widget.sample;

  @override
  Future<void> load() async {
    final t = tools!;
    final r = await t.service.mine();
    if (r.value case final v?) t.mine = v;
    outcome(r);
  }

  @override
  Widget build(BuildContext context) {
    final on = [
      for (final s in tools?.mine?.on ?? const <ToolState>[])
        if (s.info.shape == ToolShape.patient && liveTools.contains(s.info.id)) s,
    ];
    if (on.isEmpty) return const SizedBox.shrink();
    return Section(
      ToolWords.yourTools,
      child: ListCard(
        children: [
          for (final s in on)
            ListRow(
              title: s.info.name,
              subtitle: s.info.does,
              leading: ProIconCircle(s.info.glyph),
              onTap: () {
                tools!
                  ..patientKey = widget.patientKey
                  ..patientName = widget.name;
                to(context, s.info.id);
              },
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- S7

abstract final class LiveReviewWords {
  static const title = 'Reviews due';
  static String line(int past, int soon) {
    final p = past == 0
        ? 'Every review you set is still ahead of its date.'
        : '${past == 1 ? '1 patient is' : '$past patients are'} past the review you set.';
    return soon == 0 ? p : '$p $soon coming up this fortnight.';
  }

  static const past = 'Past the date';
  static const soon = 'Coming up';
  static const closed = 'Closed on their own';
  static const remind = 'Remind';
  static const book = 'Offer a time';
  static const send = 'Send';
  static String wrote(ReviewItem r) => 'You wrote “${ToolWords.seeAgain(r.reviewDays)}” on ${_dm(r.setOn)}';
  static String pastBy(ReviewItem r, DateTime today) {
    final d = today.difference(r.reviewOn).inDays;
    return d <= 0 ? 'Due today' : 'Due ${_dm(r.reviewOn)} · ${ToolWords.daysWord(d)} past';
  }

  static String dueOn(ReviewItem r) => 'Due ${_dm(r.reviewOn)}';
  static String closedBy(ReviewItem r, DateTime today) => r.laterDay == null
      ? 'Booked since.'
      : (r.laterDay!.isAfter(today) ? 'Booked for ${_dm(r.laterDay!)}.' : 'Seen on ${_dm(r.laterDay!)}.');
  static String remindedOn(String first, DateTime at) =>
      'You reminded $first ${_dm(at)}, ${BookCopy.time(at)}. No booking yet.';
  static String sentAt(String first, DateTime at) => 'Reminder sent to $first at ${BookCopy.time(at)}';
  static String draft(ReviewItem r, String? doctor, {FreeToken? offer, required DateTime now}) {
    final first = r.name.split(' ').first;
    final when = offer == null
        ? 'Please pick a time that suits you in the app.'
        : '${BookCopy.day(offer.at, now)} at ${BookCopy.time(offer.at)} is free right now, or pick any time in the app.';
    final sign = doctor == null ? '' : ' Dr ${doctor.split(' ').last}';
    return 'Namaste $first, it’s time for the review I asked for on ${_dm(r.setOn)}. $when$sign'.trim();
  }

  static const offerTitle = 'A free time to offer';
  static const offerLine = 'They book it themselves. Nothing is held for them.';
  static const noFree = 'No free tokens in the next 7 days.';
  static const yourWords = 'Your words, sent to their conversation with you.';
  static const rule = 'Only the reviews you set yourself. Nothing is sent to anyone without you.';
  static const noneTitle = 'Nobody is past a review you set';
  static const noneLine = 'When you write “See again in…” on a prescription, its date lands here.';
  static const reading = 'Reading your reviews';
}

/// S7 in the real app: the reviews she set on her own signed prescriptions (`doctor_reviews`), past their date first;
/// Remind sends her words to that person's conversation with her (`doctor_review_remind`), with one of her own free
/// tokens if she offers it (`my_free_tokens`; they book it themselves).
class LiveReviews extends StatefulWidget {
  const LiveReviews({super.key, this.sample});

  final LiveTools? sample;

  @override
  State<LiveReviews> createState() => _LiveReviewsState();
}

class _LiveReviewsState extends State<LiveReviews> with _ToolRead<LiveReviews> {
  final _sent = <String, DateTime>{};

  @override
  LiveTools? get sample => widget.sample;

  @override
  Future<void> load() async {
    final t = tools!;
    final r = await t.service.reviews();
    if (r.value case final v?) t.reviews = v;
    outcome(r);
  }

  Future<void> _remind(ReviewItem r, {required bool offer}) async {
    final t = tools!;
    final world = LiveWorld.maybeOf(context);
    final doctor = world?.pro?.me?.fullName;
    if (offer && t.free == null) {
      final f = await t.service.freeTokens();
      if (f.value case final v?) t.free = v;
      if (!mounted) return;
    }
    final at = await showPorcelainSheet<DateTime>(
      context,
      title: '${offer ? LiveReviewWords.book : LiveReviewWords.remind} ${r.name.split(' ').first}',
      builder: (context) =>
          _RemindSheet(review: r, doctor: doctor, offer: offer, free: offer ? (t.free ?? const []) : null, tools: t),
    );
    if (at == null || !mounted) return;
    setState(() => _sent[r.key] = at);
    final i = t.reviews?.indexWhere((x) => x.key == r.key) ?? -1;
    if (i >= 0) t.reviews![i] = t.reviews![i].reminded(at);
  }

  Widget _row(ReviewItem r, DateTime today) {
    final c = Porcelain.of(context).colors;
    final first = r.name.split(' ').first;
    final sent = _sent[r.key];
    final soon = r.remindedAt != null && clock.now().difference(r.remindedAt!) < const Duration(days: 3);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PatientMark(r.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.sub(r.age == null ? r.name : '${r.name}, ${r.age}', bold: true),
                Text(LiveReviewWords.wrote(r), style: PorcelainText.body.copyWith(color: c.muted)),
                if (r.state == ReviewState.past)
                  Txt.label(LiveReviewWords.pastBy(r, today), color: c.warningDeep, bold: true)
                else
                  Txt.label(LiveReviewWords.dueOn(r), color: c.ink),
                if (sent == null && r.remindedAt != null) ...[
                  const SizedBox(height: 2),
                  Txt.label(LiveReviewWords.remindedOn(first, r.remindedAt!), color: c.ink),
                ],
                const SizedBox(height: 10),
                if (sent != null)
                  Semantics(liveRegion: true, child: TakenPill(label: LiveReviewWords.sentAt(first, sent)))
                else if (!soon)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(
                        label: LiveReviewWords.remind,
                        tone: CapsuleTone.white,
                        onPressed: () => _remind(r, offer: false),
                      ),
                      CapsuleButton(
                        label: LiveReviewWords.book,
                        tone: CapsuleTone.white,
                        onPressed: () => _remind(r, offer: true),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _plain(List<ReviewItem> rows, String Function(ReviewItem) line) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, r) in rows.indexed) ...[
            if (n > 0) Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PatientMark(r.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(r.age == null ? r.name : '${r.name}, ${r.age}', bold: true),
                      Text(line(r), style: PorcelainText.body.copyWith(color: c.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final all = tools?.reviews;
    final today = istDay(clock.now());
    final past = [
      for (final r in all ?? const <ReviewItem>[])
        if (r.state == ReviewState.past) r,
    ];
    final soon = [
      for (final r in all ?? const <ReviewItem>[])
        if (r.state == ReviewState.upcoming) r,
    ];
    final closed = [
      for (final r in all ?? const <ReviewItem>[])
        if (r.state == ReviewState.closed) r,
    ];
    return DetailScaffold(
      title: LiveReviewWords.title,
      onBack: () => back(context),
      hero: all == null ? null : Txt.sub(LiveReviewWords.line(past.length, soon.length), muted: true),
      sections: [
        if (all == null)
          waiting(LiveReviewWords.reading)
        else ...[
          if (failed) const Txt.label(ToolWords.cantRead, muted: true),
          if (past.isEmpty)
            PorcelainCard(
              child: Stacked([
                const ProIconCircle(RisoGlyph.calendar),
                const Txt.title(LiveReviewWords.noneTitle),
                const Txt.sub(LiveReviewWords.noneLine, muted: true),
              ], gap: 8),
            )
          else
            Section(
              LiveReviewWords.past,
              child: PorcelainCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (n, r) in past.indexed) ...[
                      if (n > 0)
                        Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                      _row(r, today),
                    ],
                  ],
                ),
              ),
            ),
          if (soon.isNotEmpty)
            Section(
              LiveReviewWords.soon,
              child: _plain(soon, (r) => '${LiveReviewWords.wrote(r)} · due ${_dm(r.reviewOn)}'),
            ),
          if (closed.isNotEmpty)
            Section(LiveReviewWords.closed, child: _plain(closed, (r) => LiveReviewWords.closedBy(r, today))),
        ],
        const Txt.label(LiveReviewWords.rule, muted: true),
      ],
    );
  }
}

/// The reminder in her words, drafted from the review she set and hers to change; with Offer a time, her own free
/// tokens to put in it. Sent only when she taps Send; a refusal stays above the button.
class _RemindSheet extends StatefulWidget {
  const _RemindSheet({required this.review, required this.tools, this.doctor, required this.offer, this.free});

  final ReviewItem review;
  final LiveTools tools;
  final String? doctor;
  final bool offer;
  final List<FreeToken>? free;

  @override
  State<_RemindSheet> createState() => _RemindSheetState();
}

class _RemindSheetState extends State<_RemindSheet> {
  FreeToken? _offer;
  late final _field = TextEditingController(text: _draft());
  bool _busy = false;
  String? _error;

  String _draft() => LiveReviewWords.draft(widget.review, widget.doctor, offer: _offer, now: clock.now());

  @override
  void initState() {
    super.initState();
    if (widget.offer) {
      _offer = widget.free?.firstOrNull;
      _field.text = _draft();
    }
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.tools.service.remind(widget.review.key, _field.text.trim());
    if (!mounted) return;
    if (r.value case final at?) {
      Navigator.of(context).pop(at);
      return;
    }
    setState(() {
      _busy = false;
      _error = ToolWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.offer) ...[
          Txt.sub(LiveReviewWords.offerTitle, bold: true),
          const SizedBox(height: 4),
          Txt.label(LiveReviewWords.offerLine, muted: true),
          const SizedBox(height: 10),
          if (widget.free?.isEmpty ?? true)
            const Txt.label(LiveReviewWords.noFree, muted: true)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in widget.free!)
                  PzChip(
                    '${BookCopy.day(f.at, now)}, ${BookCopy.time(f.at)}',
                    on: _offer == f,
                    onTap: () => setState(() {
                      _offer = f;
                      _field.text = _draft();
                    }),
                  ),
              ],
            ),
          const SizedBox(height: 16),
        ],
        Txt.label(LiveReviewWords.yourWords, muted: true),
        const SizedBox(height: 8),
        PzInput(controller: _field, lines: 4),
        const SizedBox(height: 12),
        if (_error case final e?) ...[
          Semantics(liveRegion: true, child: Txt.label(e, color: c.warningDeep)),
          const SizedBox(height: 8),
        ],
        CapsuleButton(label: LiveReviewWords.send, expand: true, busy: _busy, onPressed: _send),
      ],
    );
  }
}

/// The day and month in a line ("17 Nov").
String _dm(DateTime d) => '${d.day} ${BookCopy.chipMonth(d)}';
