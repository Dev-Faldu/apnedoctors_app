// Patient: referrals (deep 20, section 2). REFYES a doctor wants to refer you: who, why in their words, exactly what goes
// and to whom; Yes or Not now, and saying no never changes your care (NET-15: the yes covers only what was shown). REF
// your referral: where it stands, the times offered and Book, the letter back once signed. On the live network in the
// real app (LiveWorld.net), a sample in the atlas.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/network/network.dart';
import '../../features/network/network_memory.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Referrals';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

LiveNet _sample({RefStatus status = RefStatus.waitingPatient, bool urgent = false}) {
  final s = NetSample.patient(status: status, urgent: urgent);
  final n = LiveNet(service: () => s);
  unawaited(s.mine().then((r) => n.referral = r.value?.firstOrNull));
  return n;
}

final List<ScreenEntry> referralScreens = [
  _e('REFYES', 'A doctor wants to refer you', (c) => ReferYesScreen(sample: _sample())),
  _e('REFYES-urgent', 'A doctor wants to refer you: urgent', (c) => ReferYesScreen(sample: _sample(urgent: true))),
  _e('REF', 'Your referral: with the doctor', (c) => ReferralPage(sample: _sample(status: RefStatus.waitingDoctor))),
  _e('REF-times', 'Your referral: times offered', (c) => ReferralPage(sample: _sample(status: RefStatus.accepted))),
  _e('REF-letter', 'Your referral: the letter back', (c) => ReferralPage(sample: _sample(status: RefStatus.letter))),
  _e(
    'REF-declined',
    'Your referral: they can’t take it',
    (c) => ReferralPage(sample: _sample(status: RefStatus.declined)),
  ),
];

LiveNet _netOf(BuildContext context, LiveNet? sample) => LiveWorld.maybeOf(context)?.net ?? sample ?? _sample();

Widget _doctor(RefDoctor d) => PorcelainCard(
  child: Row(
    children: [
      Initial(d.name, kind: PorcelainKind.visit, size: 44),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Txt.row(d.shown),
            Txt.sub([?d.title, ?d.place].join(' · '), muted: true),
            if (d.council != null) Txt.label('${d.council} · ${d.registration ?? ''}', muted: true),
          ],
        ),
      ),
    ],
  ),
);

/// The referral open, filled in a moment after the first frame in the atlas.
mixin _Open<T extends StatefulWidget> on State<T> {
  LiveNet? get sample;
  LiveNet get net => _netOf(context, sample);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }
}

// ---------------------------------------------------------------------------------------------------------- REFYES

class ReferYesScreen extends StatefulWidget {
  const ReferYesScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<ReferYesScreen> createState() => _ReferYesScreenState();
}

class _ReferYesScreenState extends State<ReferYesScreen> with _Open {
  bool _busy = false;
  String? _refused;

  @override
  LiveNet? get sample => widget.sample;

  Future<void> _answer(Referral r, bool yes) async {
    if (_busy) return;
    setState(() => _busy = true);
    final a = await net.service.answer(r.id, yes: yes);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = a.ok ? null : NetWords.referRefused(a.word!);
    });
    if (!a.ok) return;
    net
      ..referral = a.value
      ..mine = null;
    net.onChanged?.call();
    unawaited(HapticFeedback.selectionClick());
    to(context, 'REF');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final r = net.referral;
    if (r == null) return const DetailScaffold(title: NetWords.yourReferral);
    if (r.status != RefStatus.waitingPatient) return ReferralPage(sample: widget.sample);
    final what = [
      for (final s in RefShare.values)
        if (r.share.contains(s)) NetWords.patientShare[s]!,
    ];
    return DetailScaffold(
      title: r.forSelf ? NetWords.wantsToRefer(r.from) : NetWords.wantsToReferFor(r.from, r.patientFirst),
      hero: Stacked([const Txt.label(NetWords.toWhom, muted: true), _doctor(r.to)], gap: 8),
      sections: [
        Section(NetWords.whyTheirWords, child: PorcelainCard(child: Txt('“${r.why}”'))),
        Section(
          NetWords.whatGoes,
          child: Stacked([
            if (what.isEmpty)
              const PorcelainCard(child: Txt.sub(NetWords.goesNothing))
            else
              ListCard(
                children: [for (final w in what) kindRow(w, glyph: RisoGlyph.records, kind: PorcelainKind.report)],
              ),
            const Txt.label(NetWords.nothingElse, muted: true),
          ], gap: 8),
        ),
        if (r.urgent)
          PorcelainCard(
            color: c.sosSoft,
            child: Stacked([
              const Txt.sub(NetWords.urgentPatient),
              CapsuleButton(
                label: NetWords.call108,
                icon: RisoGlyph.phone,
                onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '108'))),
              ),
            ], gap: 10),
          ),
        if (_refused case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
        Text(NetWords.never(r.from), style: PorcelainText.sub.copyWith(color: c.muted)),
      ],
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CapsuleButton(
            label: NetWords.yes,
            large: true,
            expand: true,
            busy: _busy,
            onPressed: () => unawaited(_answer(r, true)),
          ),
          const SizedBox(height: 10),
          CapsuleButton(
            label: NetWords.notNow,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: _busy ? null : () => unawaited(_answer(r, false)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- REF

class ReferralPage extends StatefulWidget {
  const ReferralPage({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<ReferralPage> createState() => _ReferralPageState();
}

class _ReferralPageState extends State<ReferralPage> with _Open {
  @override
  LiveNet? get sample => widget.sample;

  /// Book with the doctor who accepted: the real app's booking from F5, with the referral kept so it moves on once
  /// booked; the atlas opens F5.
  void _book(Referral r) {
    final book = LiveWorld.maybeOf(context)?.book;
    if (book != null) {
      book
        ..startOver()
        ..doctorId = r.to.id
        ..referral = r.id;
    }
    to(context, 'F5');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final r = net.referral;
    if (r == null) return const DetailScaffold(title: NetWords.yourReferral);
    final step = NetWords.stepOf(r.status);
    final stopped = const {
      RefStatus.notNow,
      RefStatus.declined,
      RefStatus.withdrawn,
      RefStatus.expired,
    }.contains(r.status);
    final now = clock.now();
    return DetailScaffold(
      title: NetWords.yourReferral,
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: NetWords.patientStatus(r), palette: PorcelainKind.visit.palette(p.colors), now: !stopped),
          ],
        ),
        Txt.sub('${r.from.shown} → ${r.to.shown}', muted: true),
        Steps(NetWords.steps, current: step, failedAt: stopped ? step : null),
      ], gap: 12),
      sections: [
        if (r.status == RefStatus.waitingPatient)
          CapsuleButton(label: 'See what goes', large: true, expand: true, onPressed: () => to(context, 'REFYES')),
        if (r.times.isNotEmpty && r.status == RefStatus.accepted)
          Section(
            NetWords.bookOne,
            child: Stacked([
              ListCard(
                children: [
                  for (final t in r.times)
                    kindRow(BookCopy.when(t, now), glyph: RisoGlyph.calendar, kind: PorcelainKind.visit),
                ],
              ),
              CapsuleButton(label: NetWords.book, large: true, expand: true, onPressed: () => _book(r)),
            ], gap: 12),
          ),
        if (r.letter case final w?) Section(NetWords.letterBack, child: PorcelainCard(child: Txt(w))),
        if (r.declineReason case final w?) Section('In ${r.to.shown}’s words', child: PorcelainCard(child: Txt(w))),
        if (stopped && r.status != RefStatus.notNow)
          CapsuleButton(label: 'Find a doctor', tone: CapsuleTone.white, onPressed: () => to(context, 'F3')),
        if (r.status == RefStatus.notNow)
          Txt.sub('${r.from.shown} can ask again if you change your mind.', muted: true),
        Section('To', child: _doctor(r.to)),
        Section(NetWords.whyTheirWords, child: PorcelainCard(child: Txt('“${r.why}”'))),
      ],
    );
  }
}
