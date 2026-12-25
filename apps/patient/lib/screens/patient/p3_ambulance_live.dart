// An ambulance from SOS (plan "Partners": A1 a request from SOS, A2 on the way, seen from the patient). In the real app
// every screen here runs on `20261224200000_ambulance` (deployed 2026-12-24, AM-01–AM-10): never instead of 112 or 108,
// which stay first and one tap away on every state. The request goes to partner ambulances on duty within 30 km, who see
// only how far and what's needed until the first to accept takes it with their own estimate; the crew that takes it
// sees the name, number and exact spot, the patient's words about where, and the medical ID only if turned on. No
// consent step first (a medical emergency, DPDP Act s.7(d)). In the atlas Jeevan Ambulance lives in memory.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/ambulance.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Ambulance';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// AMB and AMB-mine, in the atlas with Priya's request in each state.
final List<ScreenEntry> ambulancePatientScreens = [
  _e('AMB', 'Ask for an ambulance', (c) => LiveAskAmbulance(sample: LiveAmbulance.sample())),
  _e('AMB-none', 'No ambulance near you', (c) => LiveAskAmbulance(sample: LiveAmbulance.sample(none: true))),
  _e(
    'AMB-mine',
    'Your request, asking',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.requested)),
  ),
  _e(
    'AMB-way',
    'An ambulance is coming',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.accepted)),
  ),
  _e(
    'AMB-there',
    'They’re with you',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.arrived)),
  ),
  _e(
    'AMB-hospital',
    'On the way to a hospital',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.toHospital)),
  ),
  _e(
    'AMB-er',
    'On the way, their ER told',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.toHospital, er: true)),
  ),
  _e('AMB-done', 'Handed over', (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.handedOver))),
  _e(
    'AMB-expired',
    'Nobody took it',
    (c) => LiveAmbulancePage(sample: LiveAmbulance.sample(status: AmbStatus.expired)),
  ),
];

abstract final class AmbCopy {
  static const title = 'An ambulance';
  static const first = 'Call 112 or 108 first. This never replaces them.';
  static const call112 = 'Call 112';
  static const call108 = 'Call 108';
  static const also = 'Also ask an ambulance near you';
  static const lead =
      'Ambulance services on ApneDoctors within 30 km see how far you are and what’s needed. The first to take it '
      'comes, with their own estimate of the time.';
  static const landmark = 'How to find you (optional)';
  static const landmarkHint = 'A landmark, a gate, a floor';
  static const any = 'Any ambulance';
  static const als = 'Advanced life support';
  static const alsLine = 'Only ambulances with advanced life support are asked.';
  static const card = 'Send my medical ID';
  static const cardLine =
      'Your blood group, allergies and what a doctor told you, as on your card, for the crew and the emergency room '
      'they take you to. Off unless you turn it on.';
  static const whatGoes =
      'The crew that takes it gets your name, your number, your exact spot and your words above, and your medical ID '
      'only if turned on. If they take you to a hospital on ApneDoctors OS, its emergency room gets your name, the '
      'crew’s note and that medical ID, so it’s ready. Nobody else does.';
  static const ask = 'Ask for an ambulance';
  static const noPlace = 'Turn on location so an ambulance can find you. Or call 112 or 108 now.';
  static const noneNear = 'No ambulance on ApneDoctors is on duty near you right now. Call 112 or 108.';
  static const yours = 'Your request';
  static const open = 'Open';

  // the request as it moves
  static const steps = ['Asked', 'Coming', 'With you', 'To hospital', 'Handed over'];
  static String asking(DateTime at, DateTime now) {
    final m = now.difference(at).inMinutes;
    return m < 1 ? 'Asking ambulances near you now.' : 'Asking ambulances near you for $m min.';
  }

  static const askingLine = 'If nobody takes it in 10 minutes, it ends. Keep calling 112 or 108 too.';
  static String coming(MyAmb a) => '${a.service ?? 'An ambulance'} is coming';
  static String vehicle(MyAmb a) =>
      [?a.vehicleReg, if (a.vehicleKind case final k?) k.label, if (a.crewName case final n?) 'with $n'].join(' · ');
  static String eta(int m) => 'Their estimate: about $m min';
  static String km(double k, DateTime? seen, DateTime now) =>
      'About ${k.toStringAsFixed(1)} km away as the crow flies'
      '${seen == null ? '' : ', as of ${BookCopy.time(seen)}'}';
  static const there = 'They’re with you';
  static const thereLine = 'They decide with you where to go next.';
  static String toHospital(String? h) => h == null ? 'On the way to a hospital' : 'On the way to $h';
  static String handed(String? h) => h == null ? 'Handed over at the hospital' : 'Handed over at $h';
  static const erTold = 'Their emergency room knows you’re coming.';
  static String erReady(DateTime t) => 'Their emergency room said it’s ready at ${BookCopy.time(t)}.';
  static const noTransport = 'They didn’t take you anywhere.';
  static const worse = 'If you feel worse, call 112 or 108.';
  static const expired = 'No ambulance on ApneDoctors took it. Call 112 or 108 now.';
  static const cancelled = 'You cancelled it.';
  static const askAgain = 'Ask again';
  static const cancel = 'Cancel the request';
  static const cancelAsk = 'Cancel the ambulance?';
  static const cancelLine = 'Only if you no longer need it. The crew is told at once.';
  static const cancelYes = 'Cancel it';
  static const keep = 'Keep it';
  static const cardSent = 'Your medical ID went with it.';
  static const cardNot = 'Your medical ID didn’t go.';
  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now. Call 112 or 108.';
  static const tryAgain = 'Try again';
  static const notFound = 'No request yet.';
  static const paying = 'Paying for the ambulance happens with the crew.';

  static String refusal(String? w) => switch (w) {
    'none_near' => noneNear,
    'already_live' => 'You already have a request open.',
    'field_invalid:where' => noPlace,
    'field_invalid:landmark' => 'Keep your words under 200 letters.',
    'too_late' => 'They’re already with you, so it can’t be cancelled here.',
    'off' => 'Ambulances on ApneDoctors switch on soon. Call 112 or 108.',
    _ => 'That didn’t go through. Call 112 or 108.',
  };
}

LiveAmbulance _ambOf(BuildContext context, LiveAmbulance? sample) =>
    LiveWorld.maybeOf(context)?.ambulance ?? sample ?? LiveAmbulance.sample();

/// 112 and 108, one tap each, on every state.
class _Calls extends StatelessWidget {
  const _Calls();

  void _dial(BuildContext context, String n) => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: n)));

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(AmbCopy.first),
    Wrapped([
      CapsuleButton(label: AmbCopy.call112, tone: CapsuleTone.sos, onPressed: () => _dial(context, '112')),
      CapsuleButton(label: AmbCopy.call108, tone: CapsuleTone.white, onPressed: () => _dial(context, '108')),
    ]),
  ], gap: 10);
}

/// Reads the patient's request, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveAmbulance? _o;
  LiveAmbulance get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveAmbulance s, {bool repeat = true}) {
    _o = s;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 10), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (reading) return;
    reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      reading = false;
      if (r.ok) {
        o
          ..kept = r.value
          ..read = true;
        failed = null;
      } else {
        failed = r.word;
      }
    });
  }

  bool get waitingFirst => !started || (!o.read && failed == null);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ----------------------------------------------------------------------------------------------------------------- AMB

/// AMB: 112 and 108 first; then also ask a partner ambulance near you, any or advanced life support, how to find you in
/// your words, your medical ID only if you turn it on. The phone's exact spot is read only when you ask.
class LiveAskAmbulance extends StatefulWidget {
  const LiveAskAmbulance({super.key, this.sample});
  final LiveAmbulance? sample;

  @override
  State<LiveAskAmbulance> createState() => _LiveAskAmbulanceState();
}

class _LiveAskAmbulanceState extends State<LiveAskAmbulance> with _Reads {
  final _landmark = TextEditingController();
  bool _als = false;
  bool _card = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_ambOf(context, widget.sample), repeat: false);
  }

  @override
  void dispose() {
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final here = await o.where.here();
    if (!mounted) return;
    if (here == null) {
      setState(() {
        _busy = false;
        _said = AmbCopy.noPlace;
      });
      return;
    }
    final r = await o.service.request(here, landmark: _landmark.text, als: _als, shareCard: _card);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = AmbCopy.refusal(r.word);
    });
    if (r.ok) {
      await read();
      if (mounted) to(context, 'AMB-mine');
    } else if (r.word == 'already_live') {
      await read();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final live = started && (o.kept?.status.live ?? false) ? o.kept : null;
    return DetailScaffold(
      title: AmbCopy.title,
      onBack: () => back(context),
      action: live == null ? dock(AmbCopy.ask, () => unawaited(_ask()), busy: _busy) : null,
      hero: const _Calls(),
      sections: [
        if (live != null)
          ListCard(
            children: [
              ListRow(
                title: AmbCopy.yours,
                subtitle: live.status == AmbStatus.requested
                    ? AmbCopy.asking(live.requestedAt, clock.now())
                    : AmbCopy.coming(live),
                leading: const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.now),
                onTap: () => to(context, 'AMB-mine'),
              ),
            ],
          )
        else ...[
          Section(
            AmbCopy.also,
            child: Stacked([
              const Txt.sub(AmbCopy.lead, muted: true),
              Wrapped([
                PzChip(AmbCopy.any, on: !_als, kind: PorcelainKind.now, onTap: () => setState(() => _als = false)),
                PzChip(AmbCopy.als, on: _als, kind: PorcelainKind.now, onTap: () => setState(() => _als = true)),
              ]),
              if (_als) const Txt.caption(AmbCopy.alsLine),
              const Txt.label(AmbCopy.landmark),
              PzInput(controller: _landmark, hint: AmbCopy.landmarkHint),
              ToggleRow(AmbCopy.card, on: _card, kind: PorcelainKind.now, onChanged: (x) => setState(() => _card = x)),
              const Txt.caption(AmbCopy.cardLine),
            ], gap: 10),
          ),
          const Txt.caption(AmbCopy.whatGoes),
          const Txt.caption(AmbCopy.paying),
        ],
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AMB-mine

/// AMB-mine: the request as it moves: asking (ends after 10 minutes), coming (the service, the vehicle, the crew's
/// first name and their own estimate, how far as the crow flies and as of when), with you, on the way to the hospital
/// they name, handed over; cancel before they arrive. 112 and 108 on every state.
class LiveAmbulancePage extends StatefulWidget {
  const LiveAmbulancePage({super.key, this.sample});
  final LiveAmbulance? sample;

  @override
  State<LiveAmbulancePage> createState() => _LiveAmbulancePageState();
}

class _LiveAmbulancePageState extends State<LiveAmbulancePage> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_ambOf(context, widget.sample));
  }

  Future<void> _cancel(MyAmb a) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: AmbCopy.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(AmbCopy.cancelLine, muted: true),
        CapsuleButton(label: AmbCopy.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: AmbCopy.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.cancel(a.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = AmbCopy.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final a = started ? o.kept : null;
    if (a == null) {
      return DetailScaffold(
        title: AmbCopy.title,
        onBack: () => back(context),
        hero: const _Calls(),
        sections: [
          if (waitingFirst)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (!o.read)
            Stacked([
              const Txt.sub(AmbCopy.neverRead, muted: true),
              CapsuleButton(label: AmbCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
            ])
          else
            const Txt.sub(AmbCopy.notFound, muted: true),
        ],
      );
    }
    final step = switch (a.status) {
      AmbStatus.requested => 0,
      AmbStatus.accepted => 1,
      AmbStatus.arrived => 2,
      AmbStatus.toHospital => 3,
      AmbStatus.handedOver => 4,
      _ => -1,
    };
    final headline = switch (a.status) {
      AmbStatus.requested => AmbCopy.asking(a.requestedAt, now),
      AmbStatus.accepted => AmbCopy.coming(a),
      AmbStatus.arrived => AmbCopy.there,
      AmbStatus.toHospital => AmbCopy.toHospital(a.hospital),
      AmbStatus.handedOver => AmbCopy.handed(a.hospital),
      AmbStatus.noTransport => AmbCopy.noTransport,
      AmbStatus.cancelled => AmbCopy.cancelled,
      AmbStatus.expired => AmbCopy.expired,
    };
    return DetailScaffold(
      title: AmbCopy.title,
      onBack: () => back(context),
      hero: const _Calls(),
      sections: [
        if (failed != null) const Txt.sub(AmbCopy.cantReach, muted: true),
        if (step >= 0) StatusLine(steps: [for (final x in AmbCopy.steps) (x, null)], current: step),
        PorcelainCard(
          child: Stacked([
            Txt.title(headline),
            if (a.status == AmbStatus.requested) const Txt.sub(AmbCopy.askingLine, muted: true),
            if (a.status == AmbStatus.accepted || a.status == AmbStatus.arrived) ...[
              if (AmbCopy.vehicle(a).isNotEmpty) Txt.sub(AmbCopy.vehicle(a)),
              if (a.eta case final m? when a.status == AmbStatus.accepted) Txt.sub(AmbCopy.eta(m)),
              if (a.km case final k?) Txt.caption(AmbCopy.km(k, a.seenAt, now)),
            ],
            if (a.status == AmbStatus.arrived) const Txt.sub(AmbCopy.thereLine, muted: true),
            if (a.erTold && a.status == AmbStatus.toHospital) ...[
              const Txt.sub(AmbCopy.erTold),
              if (a.erSeenAt case final t?) Txt.caption(AmbCopy.erReady(t)),
            ],
            if (a.status == AmbStatus.noTransport) const Txt.sub(AmbCopy.worse, muted: true),
          ], gap: 6),
        ),
        if (a.landmark case final l?) Txt.caption(l),
        Txt.caption(a.cardShared ? AmbCopy.cardSent : AmbCopy.cardNot),
        if (a.status.cancellable)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: AmbCopy.cancel,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_cancel(a)),
            ),
          ),
        if (a.status == AmbStatus.expired || a.status == AmbStatus.cancelled)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: AmbCopy.askAgain, tone: CapsuleTone.white, onPressed: () => to(context, 'AMB')),
          ),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}
