// The case manager's desk, in the trust console (plan deep 18: a named person on every case, never medical advice).
// TS16 their cases, what needs them first (a message, a hospital past its time), and cases waiting for someone; TS16-one
// one case whole: the person's words, files (each open kept in their Who looked), the hospitals and their quotes, the
// plan, the trip estimates they add, and the messages. On `20261227160000_abroad_care` (`cm_cases` … `cm_trip_add`);
// case managers are added by the team in SQL.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/abroad/abroad.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';
import '../patient/p5_abroad_live.dart' show AbSum;

const _part = 'Cases from abroad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => Porcelain(data: Porcelain.of(c).withRole(PorcelainRole.trust), child: b(c)),
  part: _part,
  app: 'Trust console',
);

final List<ScreenEntry> trustAbroadScreens = [
  _e('TS16', 'Cases from abroad', (c) => CmCasesPage(sample: LiveAbroad.sample(manager: true))),
  _e('TS16-one', 'One case from abroad', (c) => CmCasePage(sample: LiveAbroad.sample(manager: true))),
  _e(
    'TS16-trip',
    'A case in India, the check-ins',
    (c) => CmCasePage(sample: LiveAbroad.sample(manager: true, stage: AbStage.inIndia)),
  ),
];

LiveAbroad _abOf(BuildContext context, LiveAbroad? sample) =>
    LiveWorld.maybeOf(context)?.abroad ?? sample ?? LiveAbroad.sample(manager: true);

abstract final class CmCopy {
  static const title = 'Cases from abroad';
  static const hero = 'You help with the trip, the papers and the replies. Never medical advice: the doctors decide.';
  static const yours = 'Your cases';
  static const waiting = 'Waiting for someone';
  static const none = 'No case is yours yet.';
  static const take = 'Take it';
  static const notOkay = 'Not okay today';
  static const missed = 'No check-in today';
  static const landing = 'Their landing';
  static const landingLine = 'Who meets them and where they stay, in your words. They read it on their landing page.';
  static const landingWrite = 'Write who meets them';
  static const landingChange = 'Change their landing';
  static const today = 'Today’s check-in';
  static String unread(int n) => n == 1 ? '1 new message' : '$n new messages';
  static String late(int n) => n == 1 ? '1 hospital past its time' : '$n hospitals past their time';
  static const words = 'In their words';
  static const files = 'Their files';
  static const filesLine = 'Each open is kept in their Who looked.';
  static const hospitals = 'Hospitals asked';
  static const trip = 'Trip estimates';
  static const tripLine = 'Your estimates sit beside their own, each marked as yours.';
  static const add = 'Add an estimate';
  static const messages = 'Messages';
  static const reply = 'Write to them';
  static const send = 'Send';
}

// ------------------------------------------------------------------------------------------------------------ TS16

class CmCasesPage extends StatefulWidget {
  const CmCasesPage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<CmCasesPage> createState() => _CmCasesPageState();
}

class _CmCasesPageState extends State<CmCasesPage> {
  LiveAbroad? _o;
  String? _failed;
  String? _bad;
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_o != null) return;
    _o = _abOf(context, widget.sample);
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final r = await _o!.service.cmCases();
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) _o!.board = got;
      _failed = r.ok ? null : r.word;
    });
  }

  Future<void> _take(CmRow r) async {
    final res = await _o!.service.cmTake(r.id);
    if (!mounted) return;
    setState(() => _bad = res.ok ? null : AbroadWords.refusal(res.word));
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    final b = _o?.board;
    if (b == null) {
      return DetailScaffold(
        title: CmCopy.title,
        hero: const Txt.sub(CmCopy.hero, muted: true),
        sections: [
          if (_failed == null)
            const Skeleton(child: SkeletonBlock(height: 160))
          else
            Txt.sub(_failed == 'failed' ? AbroadWords.refusal(null) : AbroadWords.refusal(_failed), muted: true),
        ],
      );
    }
    return DetailScaffold(
      title: CmCopy.title,
      hero: Txt.sub('${b.name} · ${CmCopy.hero}', muted: true),
      sections: [
        Section(
          CmCopy.yours,
          child: b.mine.isEmpty
              ? const Txt.sub(CmCopy.none, muted: true)
              : ListCard(
                  children: [
                    for (final r in b.ranked)
                      ListRow(
                        leading: r.unread > 0 || r.notOkay || r.missed ? const NewDot() : null,
                        title: '${r.firstName ?? 'Someone'} · ${countryName(r.country)}',
                        subtitle: [
                          if (r.notOkay) CmCopy.notOkay,
                          if (r.missed) CmCopy.missed,
                          r.treatment.label,
                          AbroadWords.stage(r.stage),
                          if (r.unread > 0) CmCopy.unread(r.unread),
                          if (r.late > 0) CmCopy.late(r.late),
                        ].join(' · '),
                        onTap: () {
                          _o!.cmOpen = r.id;
                          to(context, 'TS16-one');
                        },
                      ),
                  ],
                ),
        ),
        if (b.waiting.isNotEmpty)
          Section(
            CmCopy.waiting,
            child: ListCard(
              children: [
                for (final r in b.waiting)
                  ListRow(
                    title: '${countryName(r.country)} · ${r.treatment.label}',
                    subtitle: r.updatedAt == null ? null : 'Opened ${abDay(r.updatedAt!.toLocal())}',
                    chevron: false,
                    trailing: CapsuleButton(
                      label: CmCopy.take,
                      tone: CapsuleTone.white,
                      onPressed: () => unawaited(_take(r)),
                    ),
                  ),
              ],
            ),
          ),
        if (_bad case final w?) Txt.sub(w),
        if (_failed != null) const Txt.caption('Can’t reach ApneDoctors. Showing what was read last.'),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- TS16-one

class CmCasePage extends StatefulWidget {
  const CmCasePage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<CmCasePage> createState() => _CmCasePageState();
}

class _CmCasePageState extends State<CmCasePage> {
  LiveAbroad? _o;
  final _text = TextEditingController();
  String? _failed;
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_o != null) return;
    _o = _abOf(context, widget.sample);
    unawaited(_read());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final o = _o!;
    final id = o.cmOpen ?? (await o.service.cmCases()).value?.mine.firstOrNull?.id;
    if (id == null || !mounted) {
      if (mounted) setState(() => _failed = 'not_found');
      return;
    }
    o.cmOpen = id;
    final r = await o.service.cmCase(id);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) o.cmKept = got;
      _failed = r.ok ? null : r.word;
    });
  }

  Future<void> _reply(AbCase k) async {
    final w = _text.text.trim();
    if (w.isEmpty || _busy) return;
    setState(() => _busy = true);
    final r = await _o!.service.cmReply(k.id, w);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = r.ok ? null : AbroadWords.refusal(r.word);
      if (r.ok) _text.clear();
    });
    if (r.ok) await _read();
  }

  Future<void> _open(AbFile f) async {
    final r = await _o!.service.fileLink(f.id);
    if (!mounted) return;
    if (r.value case final link?) {
      await LiveWorld.read(context)?.save(OpenLink(Uri.parse(link)));
    } else {
      setState(() => _bad = AbroadWords.refusal(r.word));
    }
  }

  Future<void> _estimate(AbCase k) async {
    final what = await showPorcelainSheet<AbTripKind>(
      context,
      title: CmCopy.add,
      builder: (c) => Stacked([
        for (final t in AbTripKind.values)
          CapsuleButton(label: t.label, tone: CapsuleTone.white, expand: true, onPressed: () => Navigator.of(c).pop(t)),
      ], gap: 8),
    );
    if (what == null || !mounted) return;
    final got = await showPorcelainSheet<(String, String)>(context, title: what.label, builder: (c) => _Estimate());
    if (got == null || !mounted) return;
    final rs = double.tryParse(got.$2.replaceAll(RegExp(r'[₹,\s]'), ''));
    if (rs == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    final r = await _o!.service.cmTripAdd(k.id, what, got.$1, (rs * 100).round());
    if (!mounted) return;
    setState(() => _bad = r.ok ? null : AbroadWords.refusal(r.word));
    if (r.ok) await _read();
  }

  Future<void> _setLanding(AbCase k) async {
    final t = k.journey.travel;
    final got = await showPorcelainSheet<(String, String)>(
      context,
      title: CmCopy.landing,
      builder: (c) => _Landing(pickup: t?.pickupWords ?? '', stay: t?.stayWords ?? ''),
    );
    if (got == null || !mounted) return;
    final r = await _o!.service.cmLanding(k.id, pickup: got.$1, stay: got.$2);
    if (!mounted) return;
    setState(() => _bad = r.ok ? null : TripWords.refusal(r.word));
    if (r.ok) await _read();
  }

  Widget _landing(AbCase k) {
    final c = Porcelain.of(context).colors;
    final t = k.journey.travel;
    final today = k.journey.today(clock.now());
    final set = t?.pickupWords != null || t?.stayWords != null;
    return Section(
      CmCopy.landing,
      child: Stacked([
        ListCard(
          children: [
            ListRow(title: TripWords.pickup, subtitle: t?.pickupWords ?? 'Not written yet', chevron: false),
            ListRow(title: TripWords.stay, subtitle: t?.stayWords ?? 'Not written yet', chevron: false),
            if (k.journey.landed)
              ListRow(
                title: CmCopy.today,
                subtitle: today == null
                    ? CmCopy.missed
                    : '${today.okay ? 'Okay' : CmCopy.notOkay}${today.words == null ? '' : ' · “${today.words}”'}',
                chevron: false,
              ),
          ],
        ),
        Txt.caption(CmCopy.landingLine, color: c.muted),
        CapsuleButton(
          label: set ? CmCopy.landingChange : CmCopy.landingWrite,
          tone: CapsuleTone.white,
          onPressed: () => unawaited(_setLanding(k)),
        ),
      ], gap: 8),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final k = _o?.cmKept?.id == _o?.cmOpen ? _o?.cmKept : null;
    if (k == null) {
      return DetailScaffold(
        title: 'A case',
        sections: [
          if (_failed == null)
            const Skeleton(child: SkeletonBlock(height: 200))
          else
            Txt.sub(AbroadWords.refusal(_failed), muted: true),
        ],
      );
    }
    return DetailScaffold(
      title: '${k.firstName ?? 'Someone'}${k.age == null ? '' : ', ${k.age}'}',
      hero: Txt.sub('${countryName(k.country)} · ${k.treatment.label} · ${AbroadWords.stage(k.stage)}', muted: true),
      sections: [
        Section(
          CmCopy.words,
          child: PorcelainCard(
            child: Stacked([
              Txt.sub('“${k.words}”'),
              if (k.cities.isNotEmpty) Txt.caption(k.cities.map((m) => m.label).join(', '), color: c.muted),
              Txt.caption(
                [
                  k.passportOk == true ? 'Passport ticked' : 'Passport not ticked yet',
                  k.awayOk == true ? 'can be away' : 'time away not ticked yet',
                  if (k.companion == true) 'someone comes with them',
                ].join(' · '),
                color: c.muted,
              ),
            ], gap: 6),
          ),
        ),
        Section(
          CmCopy.files,
          child: Stacked([
            if (k.files.isEmpty) const Txt.sub('No files yet.', muted: true),
            if (k.files.isNotEmpty)
              ListCard(
                children: [
                  for (final f in k.files)
                    ListRow(
                      title: f.name,
                      subtitle: f.sharedWith.isEmpty ? 'Not sent to a hospital' : 'With ${f.sharedWith.join(', ')}',
                      onTap: () => unawaited(_open(f)),
                    ),
                ],
              ),
            const Txt.caption(CmCopy.filesLine),
          ], gap: 8),
        ),
        Section(
          CmCopy.hospitals,
          child: k.requests.isEmpty
              ? const Txt.sub('None asked yet.', muted: true)
              : ListCard(
                  children: [
                    for (final r in k.requests)
                      ListRow(
                        title: r.hospital,
                        subtitle: [
                          AbroadWords.ask(r.status),
                          if (r.current case final q?) '${rupees(q.packagePaise)}, version ${q.version}',
                          if (r.late(now)) 'past its time: chase it',
                        ].join(' · '),
                        chevron: false,
                      ),
                  ],
                ),
        ),
        if (k.plan case final p?)
          ListRow(
            title: p.answer == null
                ? 'A plan waits for their yes'
                : (p.answer == 'yes' ? 'They said yes' : 'They said no'),
            subtitle: '${p.signedName} · ${abDay(p.firstDay)}',
            chevron: false,
          ),
        if (k.agreedPlan != null) _landing(k),
        Section(
          CmCopy.trip,
          child: Stacked([
            for (final t in k.trip) AbSum(t.what.label, t.paise, covers: '${t.words}${t.byManager ? ' · yours' : ''}'),
            Txt.caption(CmCopy.tripLine, color: c.muted),
            CapsuleButton(label: CmCopy.add, tone: CapsuleTone.white, onPressed: () => unawaited(_estimate(k))),
          ], gap: 6),
        ),
        Section(
          CmCopy.messages,
          child: Stacked([
            for (final m in k.messages.skip(math.max(0, k.messages.length - 20)))
              Bubble(
                m.words,
                mine: m.fromManager,
                who: m.fromManager ? null : k.firstName,
                time: abDay(m.at.toLocal()),
              ),
            PzInput(controller: _text, hint: CmCopy.reply, lines: 3),
          ], gap: 8),
        ),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_bad case final w?) Padding(padding: const EdgeInsets.only(bottom: 10), child: Txt.sub(w)),
          dock(CmCopy.send, _busy ? null : () => unawaited(_reply(k)), busy: _busy),
        ],
      ),
    );
  }
}

class _Landing extends StatefulWidget {
  const _Landing({required this.pickup, required this.stay});
  final String pickup;
  final String stay;

  @override
  State<_Landing> createState() => _LandingState();
}

class _LandingState extends State<_Landing> {
  late final _pickup = TextEditingController(text: widget.pickup);
  late final _stay = TextEditingController(text: widget.stay);

  @override
  void dispose() {
    _pickup.dispose();
    _stay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(CmCopy.landingLine, muted: true),
    const Txt.row(TripWords.pickup),
    PzInput(controller: _pickup, hint: 'Suresh, at gate 4 with a sign', lines: 2),
    const Txt.row(TripWords.stay),
    PzInput(controller: _stay, hint: 'Riverfront Residency, 10 minutes from the hospital', lines: 2),
    CapsuleButton(label: 'Save', onPressed: () => Navigator.of(context).pop((_pickup.text.trim(), _stay.text.trim()))),
  ], gap: 10);
}

class _Estimate extends StatefulWidget {
  @override
  State<_Estimate> createState() => _EstimateState();
}

class _EstimateState extends State<_Estimate> {
  final _words = TextEditingController();
  final _rs = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    _rs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.row('What it covers'),
    PzInput(controller: _words, hint: 'Newark to Ahmedabad and back, their dates'),
    const Txt.row('About how much, in rupees'),
    PzInput(controller: _rs, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
    CapsuleButton(
      label: CmCopy.add,
      expand: true,
      onPressed: () => Navigator.of(context).pop((_words.text.trim(), _rs.text.trim())),
    ),
  ], gap: 8);
}
