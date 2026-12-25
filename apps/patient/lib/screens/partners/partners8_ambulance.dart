// An ambulance service's work (plan "Partners": A1 a request from SOS, A2 on the way; deep 14; look 6f). In the real app
// every screen here runs on `20261224200000_ambulance` (deployed 2026-12-24, AM-01–AM-10): the service's own vehicles;
// a crew on duty with one of them and the phone's place; a patient's request from SOS offered to on-duty vehicles within
// 30 km, who see only how far and what's needed until the first to accept takes it with their own estimate; then who,
// where, their words, their number and the medical ID if shared; arrived, on the way to a hospital, handed over.
// Never instead of 112 or 108.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/ambulance.dart';
import '../../features/partners/ambulance_memory.dart';
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners1_core.dart' show PartnerToday;
import 'partners4_lab.dart' show LabFields;

const _part = 'Ambulance';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.ambulance, b);

final List<ScreenEntry> ambulanceScreens = [
  _e('A-home', 'Today: ambulance', (c) => const PartnerToday(sampleKind: ProKind.ambulance)),
  _e('A1', 'Requests near you, and on duty', (c) => const AmbBoardPage()),
  _e('A1-counter', 'Requests, at the counter', (c) => const AmbBoardPage(sampleRole: TeamRole.counter)),
  _e('A1-off', 'Requests, off duty', (c) => const AmbBoardPage(sampleMe: 'u-new')),
  _e('A2', 'Jobs: taken and done', (c) => const AmbJobsPage()),
  _e('A2-one', 'One job: on the way', (c) => const AmbJobPage(sampleJob: 'ar-3', sampleMe: 'u-kiran')),
  _e(
    'A2-er',
    'One job: their ER told',
    (c) => const AmbJobPage(sampleJob: 'ar-3', sampleMe: 'u-kiran', sampleEr: true),
  ),
  _e('A-setup', 'Vehicles', (c) => const AmbSetupPage(sampleRole: TeamRole.owner)),
];

/// Every word of the service's side, in one place.
abstract final class AmbWords {
  static const pill = 'Requests';
  static const board = 'Requests near you';
  static String counts(AmbBoard b) {
    final on = b.vehicles.where((v) => v.onDuty != null).length;
    return [
      b.open.isEmpty ? 'None waiting' : (b.open.length == 1 ? '1 waiting' : '${b.open.length} waiting'),
      on == 1 ? '1 vehicle on duty' : '$on vehicles on duty',
      if (b.live.isNotEmpty) b.live.length == 1 ? '1 on a job' : '${b.live.length} on a job',
    ].join(' · ');
  }

  static String km(double? k) => k == null ? 'distance not known' : '${k.toStringAsFixed(1)} km away';
  static String waiting(DateTime at, DateTime now) {
    final m = now.difference(at).inMinutes;
    return m < 1 ? 'asked just now' : (m == 1 ? 'waiting 1 min' : 'waiting $m min');
  }

  static String openTitle(AmbOpen o) => o.als ? 'Advanced life support, ${km(o.km)}' : 'An ambulance, ${km(o.km)}';
  static String openLine(AmbOpen o, DateTime now) => '${waiting(o.requestedAt, now)}. Who and where once you take it.';
  static const take = 'Take it';
  static const takeAsk = 'Your own estimate';
  static const takeLine = 'How many minutes to reach them, as you judge it. They see it as yours.';
  static String minutes(int m) => '$m min';
  static const takeYes = 'Take it';
  static const nothing = 'No request waiting near you';
  static const nothingLine = 'Requests within 30 km of a vehicle on duty come here.';
  static const offDuty = 'You’re off duty';
  static const offDutyLine = 'Go on duty with a vehicle to see requests near it.';
  static const onDuty = 'On duty';
  static String onWith(AmbVehicle v) => 'On duty with ${v.registration}';
  static const freshLine = 'Your place is sent every 30 seconds while this page is open.';
  static const goOn = 'Go on duty';
  static const goOff = 'Go off duty';
  static const pickVehicle = 'Which vehicle?';
  static const noPlace = 'Can’t read where you are. Turn on location to go on duty.';
  static const vehicles = 'Vehicles';
  static String vehicleLine(AmbVehicle v, DateTime now) => [
    v.kind.label,
    if (!v.active) 'off the road' else if (v.onDuty case final n?) 'on duty: $n' else 'off duty',
    if (v.job != null) 'on a job',
    if (v.seenAt case final t? when v.onDuty != null) 'seen ${BookCopy.when(t, now).toLowerCase()}',
  ].join(' · ');
  static const jobs = 'Jobs';
  static const jobsLine = 'Taken today, as they moved';
  static const noJobs = 'No jobs yet today';
  static const setup = 'Vehicles';
  static const setupLine = 'Each as registered; only the owner changes them';
  static const paused = 'New requests are paused: a required licence has lapsed. Change it in Licences.';
  static const never112 = 'Never instead of 112 or 108: patients are told to call them as well.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your service.';
  static const notInOrg = 'You’re not in an ambulance service’s team yet.';

  static String state(AmbStatus s) => switch (s) {
    AmbStatus.requested => 'Waiting',
    AmbStatus.accepted => 'On the way',
    AmbStatus.arrived => 'With them',
    AmbStatus.toHospital => 'To hospital',
    AmbStatus.handedOver => 'Handed over',
    AmbStatus.noTransport => 'Not taken anywhere',
    AmbStatus.cancelled => 'Cancelled',
    AmbStatus.expired => 'Nobody took it',
  };
  static Tone tone(AmbStatus s) => switch (s) {
    AmbStatus.accepted || AmbStatus.arrived || AmbStatus.toHospital => Tone.now,
    AmbStatus.handedOver || AmbStatus.noTransport => Tone.done,
    _ => Tone.info,
  };

  // one job
  static String eta(AmbJob j) => j.eta == null ? '' : 'Your estimate: about ${j.eta} min';
  static const call = 'Call them';
  static String callLabel(String? phone) => phone == null ? 'Call them' : 'Call +91 ${_spaced(phone)}';
  static String _spaced(String p) {
    final d = p.startsWith('91') && p.length == 12 ? p.substring(2) : p;
    return d.length == 10 ? '${d.substring(0, 5)} ${d.substring(5)}' : d;
  }

  static const where = 'Where';
  static const directions = 'Directions';
  static const theirWords = 'How to find them, in their words';
  static const card = 'Their medical ID, as they keep it';
  static const noCard = 'They didn’t send their medical ID.';
  static String blood(String g) => 'Blood group $g';
  static String allergies(List<String> a) => 'Allergies: ${a.join(', ')}';
  static String conditions(List<String> c) => 'In their words: ${c.join(', ')}';
  static const arrived = 'We’re with them';
  static const toHospital = 'On the way to a hospital';
  static const hospitalAsk = 'Which hospital?';
  static const hospitalHint = 'Its name, as you say it';
  static const hospitalYes = 'We’re on our way';
  static const handed = 'Handed over';
  static const handedAsk = 'Handed over at the hospital?';
  static const handedLine = 'The job ends and the vehicle is free again.';
  static const handedYes = 'Handed over';
  static const noTransport = 'Not taken anywhere';
  static const noTransportAsk = 'Not taken to a hospital?';
  static const noTransportLine = 'The job ends here. They’re told.';
  static const noTransportYes = 'End the job';
  static const notNow = 'Not now';
  static const onOs = 'On ApneDoctors OS: their emergency room is told you’re coming';
  static const another = 'Another hospital';
  static const anotherLine = 'Not on ApneDoctors OS: nobody there is told by us.';
  static const noneOnOs = 'No hospital is on ApneDoctors OS yet. Type its name below.';
  static String erAsk(String h) => 'Tell $h';
  static const erLead =
      'Their emergency room sees your service, vehicle and first name, their name, how old, your note and when you’ll '
      'arrive. Their doctors and nurses also see the medical ID, only if it was sent to you.';
  static const noteHint = 'What their ER should know, in your words';
  static const ageHint = 'About how old, as told or as you judge (optional)';
  static const minutesHint = 'Your minutes to get there';
  static const erYes = 'Tell their ER, we’re on our way';
  static const erPick = 'Pick a hospital on ApneDoctors OS and its emergency room is told you’re coming.';
  static String erTold(AmbJob j) =>
      ['Their emergency room was told', if (j.erMinutes case final m?) 'you’d be there in about $m min'].join(': ');
  static String erReady(DateTime t) => 'Their ER said it’s ready at ${BookCopy.time(t)}.';
  static String erBoard(DateTime t) => 'On their ER board since ${BookCopy.time(t)}.';
  static const erNotTold = 'This hospital isn’t on ApneDoctors OS, so nobody there was told by us.';
  static String toWhere(String h) => 'To $h';
  static const steps = ['Taken', 'With them', 'To hospital', 'Handed over'];
  static String times(AmbJob j, DateTime now) => [
    'Asked ${BookCopy.when(j.requestedAt, now).toLowerCase()}',
    if (j.acceptedAt case final t?) 'taken ${BookCopy.when(t, now).toLowerCase()}',
    if (j.arrivedAt case final t?) 'with them ${BookCopy.when(t, now).toLowerCase()}',
  ].join(' · ');

  // setup
  static const addVehicle = 'Add a vehicle';
  static const registration = 'Registration, as on the vehicle';
  static const kind = 'What it is';
  static const active = 'On the road';
  static const save = 'Save';

  static String refusal(String? w) => switch (w) {
    'taken' => 'Another crew took it first, or it ended.',
    'too_far' => 'This vehicle is more than 30 km away now.',
    'needs_als' => 'They asked for advanced life support.',
    'on_a_job' => 'This vehicle is on a job.',
    'vehicle_off' => 'Put the vehicle on duty first.',
    'vehicle_busy' => 'Someone else is on duty with this vehicle.',
    'on_duty_elsewhere' => 'You’re on duty with another vehicle. Go off duty there first.',
    'org_paused' => paused,
    'not_arrived' => 'Mark yourself with them first.',
    'too_early' => 'Mark the way to the hospital first.',
    'too_late' => 'This has already moved on.',
    'vehicle_exists' => 'You have a vehicle with that registration.',
    'owner_only' => 'Only the owner changes vehicles.',
    'field_invalid:registration' => 'Type the registration as it is on the vehicle (GJ 01 AB 1234).',
    'field_invalid:hospital' => 'Type the hospital’s name.',
    'hospital_unknown' => 'That hospital isn’t on ApneDoctors OS now. Type its name instead.',
    'field_invalid:note' => 'Write a short note for their ER.',
    'field_invalid:minutes' => 'Give your minutes to get there, 1 to 180.',
    'field_invalid:age' => 'Give an age from 0 to 120, or leave it empty.',
    'field_invalid:eta' => 'Pick your estimate in minutes.',
    'field_invalid:where' => noPlace,
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'off' => 'Ambulance requests switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// The service open in the real app, or Jeevan Ambulance in memory (the atlas), signed in as [role] ([me] is who).
LivePartners ambOf(BuildContext context, {TeamRole role = TeamRole.driver, String me = 'u-ramesh', String? job}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
    org: MemoryAmbulanceService.org,
    ambulance: MemoryAmbulanceService.sample(role: role, me: me),
  )..ambOpen = job;
}

/// Reads what a service screen needs once it opens and again every [every]; keeps the last good read (cache-first).
mixin AmbRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool ready = false;
  bool failed = false;
  String? refusal;
  bool _reading = false;
  Timer? _tick;

  Future<String?> load(String org);

  void startReading(LivePartners p, {Duration? every = const Duration(seconds: 10)}) {
    ps = p;
    unawaited(read());
    if (every != null) _tick = Timer.periodic(every, (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.ambulance))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.ambulance)) {
          ps.org = list.where((o) => o.kind == ProKind.ambulance).firstOrNull?.id ?? ps.org;
        }
      }
    }
    final org = ps.org;
    final w = org == null ? 'not_in_org' : await load(org);
    _reading = false;
    if (!mounted) return;
    setState(() {
      ready = true;
      failed = w != null;
      refusal = w;
    });
  }

  Widget notRead() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Txt.sub(switch (refusal) {
        'not_your_part' => AmbWords.notYours,
        'not_in_org' => AmbWords.notInOrg,
        'off' => AmbWords.refusal('off'),
        _ => AmbWords.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org' && refusal != 'off') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: AmbWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
      ],
    ],
  );

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

Future<bool> ambAsk(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: AmbWords.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ==
    true;

// ------------------------------------------------------------------------------------------------------------------ A1

/// A1: requests waiting within 30 km of the service's free vehicles on duty, nearest first, with only how far and
/// what's needed; Take it with your own estimate. On duty with a vehicle and the phone's place (kept fresh every 30
/// seconds while open), or off duty. The vehicles and who's on each.
class AmbBoardPage extends StatefulWidget {
  const AmbBoardPage({super.key, this.sampleRole = TeamRole.driver, this.sampleMe = 'u-ramesh'});
  final TeamRole sampleRole;
  final String sampleMe;

  @override
  State<AmbBoardPage> createState() => _AmbBoardPageState();
}

class _AmbBoardPageState extends State<AmbBoardPage> with AmbRead {
  bool _started = false;
  int _page = 0;
  String? _said;
  bool _busy = false;
  Timer? _fresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(ambOf(context, role: widget.sampleRole, me: widget.sampleMe));
    _fresh = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(_sendPlace()));
  }

  @override
  void dispose() {
    _fresh?.cancel();
    super.dispose();
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.ambulance.board(org);
    if (r.value case final got?) {
      ps.ambBoards[org] = got;
      return null;
    }
    return r.word;
  }

  AmbBoard? get _b => ps.org == null ? null : ps.ambBoards[ps.org];

  Future<void> _sendPlace() async {
    final v = _b?.mine;
    if (v == null) return;
    final here = await ps.where.here();
    if (here != null) await ps.ambulance.where(v.id, here);
  }

  Future<void> _run(Future<MAnswer<Object?>> Function() call, {String? then}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = AmbWords.refusal(r.word);
    });
    await read();
    if (r.ok && then != null && mounted) to(context, then);
  }

  Future<void> _goOn(AmbBoard b) async {
    final free = [
      for (final v in b.vehicles)
        if (v.active && v.onDuty == null) v,
    ];
    if (free.isEmpty) return;
    var picked = free.first.id;
    if (free.length > 1) {
      final got = await showPorcelainSheet<String>(
        context,
        title: AmbWords.pickVehicle,
        builder: (c) => ListCard(
          children: [
            for (final v in free)
              ListRow(
                title: v.registration,
                subtitle: v.kind.label,
                leading: const PartnerCircle(RisoGlyph.pin),
                onTap: () => Navigator.of(c).pop(v.id),
              ),
          ],
        ),
      );
      if (got == null || !mounted) return;
      picked = got;
    }
    final here = await ps.where.here();
    if (!mounted) return;
    if (here == null) {
      setState(() => _said = AmbWords.noPlace);
      return;
    }
    await _run(() => ps.ambulance.duty(picked, true, at: here));
  }

  Future<void> _take(AmbOpen o) async {
    final v = o.vehicle ?? _b?.mine?.id;
    if (v == null) return;
    final eta = await showPorcelainSheet<int>(
      context,
      title: AmbWords.takeAsk,
      builder: (c) => Stacked([
        const Txt.sub(AmbWords.takeLine, muted: true),
        Wrapped([
          for (final m in const [5, 10, 15, 20, 30, 45])
            PzChip(AmbWords.minutes(m), kind: PorcelainKind.now, onTap: () => Navigator.of(c).pop(m)),
        ]),
      ]),
    );
    if (eta == null || !mounted) return;
    ps.ambOpen = o.id;
    await _run(() => ps.ambulance.accept(o.id, v, eta), then: 'A2-one');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final b = _b;
    final mine = b?.mine;
    final drives = b != null && const [TeamRole.owner, TeamRole.driver, TeamRole.nurse].contains(b.role);
    final myJob = mine?.job;
    final cards = b == null
        ? const <Widget>[]
        : [
            if (myJob != null)
              _card(
                p.palette,
                AmbWords.state(AmbStatus.accepted),
                AmbWords.onWith(mine!),
                AmbWords.freshLine,
                AmbWords.jobs,
                () {
                  ps.ambOpen = myJob;
                  to(context, 'A2-one');
                },
              ),
            for (final o in b.open.take(3))
              _card(
                p.palette,
                o.als ? 'ALS' : AmbWords.pill,
                AmbWords.openTitle(o),
                AmbWords.openLine(o, now),
                AmbWords.take,
                _busy ? null : () => unawaited(_take(o)),
              ),
          ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.ambulance.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: AmbWords.board,
      rolling: b == null ? null : Text(AmbWords.counts(b), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : b == null
          ? notRead()
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: AmbWords.pill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(drives && mine == null ? AmbWords.offDuty : AmbWords.nothing),
                Txt.sub(drives && mine == null ? AmbWords.offDutyLine : AmbWords.nothingLine, muted: true),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (failed && b != null) const Txt.sub(AmbWords.cantRead, muted: true),
        if (b != null && b.paused) Txt.sub(AmbWords.paused, color: c.warningDeep),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (b != null && drives)
          Section(
            AmbWords.onDuty,
            child: mine == null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: CapsuleButton(
                      label: AmbWords.goOn,
                      onPressed: _busy || !b.vehicles.any((v) => v.active && v.onDuty == null)
                          ? null
                          : () => unawaited(_goOn(b)),
                    ),
                  )
                : Stacked([
                    Txt.title('${mine.registration} · ${mine.kind.label}'),
                    const Txt.sub(AmbWords.freshLine, muted: true),
                    if (mine.job == null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CapsuleButton(
                          label: AmbWords.goOff,
                          tone: CapsuleTone.white,
                          onPressed: _busy ? null : () => unawaited(_run(() => ps.ambulance.duty(mine.id, false))),
                        ),
                      ),
                  ], gap: 8),
          ),
        if (b != null && b.open.length > 3)
          Section(
            AmbWords.pill,
            child: ListCard(
              children: [
                for (final o in b.open.skip(3))
                  ListRow(
                    title: AmbWords.openTitle(o),
                    subtitle: AmbWords.waiting(o.requestedAt, now),
                    leading: const PartnerCircle(RisoGlyph.pin),
                    onTap: () => unawaited(_take(o)),
                  ),
              ],
            ),
          ),
        if (b != null)
          Section(
            AmbWords.vehicles,
            child: ListCard(
              children: [
                for (final v in b.vehicles)
                  ListRow(
                    title: v.registration,
                    subtitle: AmbWords.vehicleLine(v, now),
                    leading: const PartnerCircle(RisoGlyph.pin),
                  ),
                ListRow(
                  title: AmbWords.setup,
                  subtitle: AmbWords.setupLine,
                  leading: const PartnerCircle(RisoGlyph.care),
                  onTap: () => to(context, 'A-setup'),
                ),
              ],
            ),
          ),
        const Txt.caption(AmbWords.never112),
      ],
      bar: partnerBar(context, ProKind.ambulance, 1),
    );
  }

  Widget _card(RolePalette pal, String pill, String title, String line, String go, VoidCallback? onGo) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      KindPill(label: pill, palette: pal),
      const SizedBox(height: 8),
      Txt.title(title),
      Txt.sub(line, muted: true),
      const SizedBox(height: 16),
      CapsuleButton(label: go, expand: true, onPressed: onGo),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------------ A2

/// A2: the service's jobs, live first, then today's, each as it moved.
class AmbJobsPage extends StatefulWidget {
  const AmbJobsPage({super.key, this.sampleRole = TeamRole.driver});
  final TeamRole sampleRole;

  @override
  State<AmbJobsPage> createState() => _AmbJobsPageState();
}

class _AmbJobsPageState extends State<AmbJobsPage> with AmbRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(ambOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.ambulance.board(org);
    if (r.value case final got?) {
      ps.ambBoards[org] = got;
      return null;
    }
    return r.word;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final now = clock.now();
    final b = ps.org == null ? null : ps.ambBoards[ps.org];
    final live = b?.live ?? const <AmbJob>[];
    final done = [
      for (final j in b?.jobs ?? const <AmbJob>[])
        if (!j.status.live) j,
    ];
    Widget row(AmbJob j) => ListRow(
      title: j.forName,
      subtitle: [?j.vehicleReg, if (j.hospital case final h?) AmbWords.toWhere(h)].join(' · '),
      leading: const PartnerCircle(RisoGlyph.pin),
      below: StatePill(AmbWords.state(j.status), tone: AmbWords.tone(j.status)),
      onTap: () {
        ps.ambOpen = j.id;
        to(context, 'A2-one');
      },
    );
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: ProKind.ambulance.label, palette: p.palette),
      greeting: AmbWords.jobs,
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 140))
          : b == null
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: AmbWords.jobs, palette: p.palette),
                const SizedBox(height: 8),
                if (live.isNotEmpty) ...[
                  Txt.title('${live.first.forName}: ${AmbWords.state(live.first.status).toLowerCase()}'),
                  Txt.sub(AmbWords.times(live.first, now), muted: true),
                  const SizedBox(height: 16),
                  CapsuleButton(
                    label: AmbWords.jobs,
                    expand: true,
                    onPressed: () {
                      ps.ambOpen = live.first.id;
                      to(context, 'A2-one');
                    },
                  ),
                ] else ...[
                  Txt.title(done.isEmpty ? AmbWords.noJobs : AmbWords.nothing),
                  const Txt.sub(AmbWords.jobsLine, muted: true),
                ],
              ],
            ),
      sections: [
        if (failed && b != null) const Txt.sub(AmbWords.cantRead, muted: true),
        if (live.isNotEmpty)
          Section(AmbWords.state(AmbStatus.accepted), child: ListCard(children: [for (final j in live) row(j)])),
        if (done.isNotEmpty) Section(AmbWords.jobsLine, child: ListCard(children: [for (final j in done) row(j)])),
      ],
      bar: partnerBar(context, ProKind.ambulance, 2),
    );
  }
}

/// A2-one: one job. Who, their number to call, where with directions and their words, the medical ID only if they
/// sent it; then each step: with them, on the way to a hospital (named as the crew says it), handed over, or not
/// taken anywhere (asked first).
class AmbJobPage extends StatefulWidget {
  const AmbJobPage({super.key, this.sampleJob, this.sampleMe = 'u-ramesh', this.sampleEr = false});
  final String? sampleJob;
  final String sampleMe;

  /// In the atlas: the sample job on its way to a hospital on ApneDoctors OS, its ER told and ready.
  final bool sampleEr;

  @override
  State<AmbJobPage> createState() => _AmbJobPageState();
}

class _AmbJobPageState extends State<AmbJobPage> with AmbRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final p = ambOf(context, me: widget.sampleMe, job: widget.sampleJob);
    if (widget.sampleEr && widget.sampleJob != null) {
      if (p.ambulance case final MemoryAmbulanceService m) m.sampleToEr(widget.sampleJob!);
    }
    startReading(p);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.ambOpen;
    if (id == null) return 'not_found';
    final r = await ps.ambulance.job(id);
    if (r.value case final got?) {
      ps.ambJobs[id] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _run(Future<MAnswer<Object?>> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = AmbWords.refusal(r.word);
    });
    await read();
  }

  /// Which hospital: one on ApneDoctors OS (its ER is told, with the crew's note) or another typed by name.
  Future<void> _toHospital(AmbJob j) async {
    final org = ps.org;
    final list = org == null ? null : (await ps.ambulance.hospitals(org)).value;
    if (!mounted) return;
    final picked = await showPorcelainSheet<Object>(
      context,
      title: AmbWords.hospitalAsk,
      builder: (c) => LabFields(
        initial: const {'h': null},
        builder: (c, f, set) => Stacked([
          if (list == null || list.isEmpty)
            const Txt.sub(AmbWords.noneOnOs, muted: true)
          else ...[
            const Txt.caption(AmbWords.onOs),
            for (final h in list)
              ListRow(
                leading: const PartnerCircle(RisoGlyph.care),
                title: h.name,
                subtitle: h.city,
                onTap: () => Navigator.of(c).pop(h),
              ),
          ],
          Section(
            AmbWords.another,
            child: Stacked([
              const Txt.caption(AmbWords.anotherLine),
              PzInput(controller: f['h']!, hint: AmbWords.hospitalHint),
              CapsuleButton(
                label: AmbWords.hospitalYes,
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => Navigator.of(c).pop(f['h']!.text),
              ),
            ], gap: 8),
          ),
        ], gap: 8),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked is String) {
      await _run(() => ps.ambulance.step(j.id, 'to_hospital', hospital: picked));
      return;
    }
    final h = picked as AmbHospital;
    final told = await showPorcelainSheet<({String note, int? age, int? minutes})>(
      context,
      title: AmbWords.erAsk(h.name),
      builder: (c) => LabFields(
        initial: const {'note': null, 'age': null, 'minutes': null},
        builder: (c, f, set) => Stacked([
          const Txt.sub(AmbWords.erLead, muted: true),
          PzInput(controller: f['note']!, hint: AmbWords.noteHint, lines: 3),
          PzInput(controller: f['age']!, hint: AmbWords.ageHint, keyboardType: TextInputType.number),
          PzInput(controller: f['minutes']!, hint: AmbWords.minutesHint, keyboardType: TextInputType.number),
          CapsuleButton(
            label: AmbWords.erYes,
            expand: true,
            onPressed: () => Navigator.of(c).pop((
              note: f['note']!.text,
              age: int.tryParse(f['age']!.text.trim()),
              minutes: int.tryParse(f['minutes']!.text.trim()),
            )),
          ),
        ], gap: 10),
      ),
    );
    if (told == null || !mounted) return;
    final m = told.minutes;
    if (m == null) {
      setState(() => _said = AmbWords.refusal('field_invalid:minutes'));
      return;
    }
    await _run(() => ps.ambulance.toEr(j.id, h.id, told.note, told.age, m));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final j = ps.ambOpen == null ? null : ps.ambJobs[ps.ambOpen];
    if (j == null) {
      return DetailScaffold(
        title: AmbWords.jobs,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 200)) else notRead()],
      );
    }
    final step = switch (j.status) {
      AmbStatus.accepted => 0,
      AmbStatus.arrived => 1,
      AmbStatus.toHospital => 2,
      AmbStatus.handedOver || AmbStatus.noTransport => 3,
      _ => -1,
    };
    final action = switch (j.status) {
      AmbStatus.accepted => dock(
        AmbWords.arrived,
        () => unawaited(_run(() => ps.ambulance.step(j.id, 'arrived'))),
        busy: _busy,
      ),
      AmbStatus.arrived => dock2(
        AmbWords.toHospital,
        _busy ? null : () => unawaited(_toHospital(j)),
        AmbWords.noTransport,
        () async {
          if (await ambAsk(context, AmbWords.noTransportAsk, AmbWords.noTransportLine, AmbWords.noTransportYes)) {
            await _run(() => ps.ambulance.step(j.id, 'no_transport'));
          }
        },
      ),
      AmbStatus.toHospital => dock(AmbWords.handed, () async {
        if (await ambAsk(context, AmbWords.handedAsk, AmbWords.handedLine, AmbWords.handedYes)) {
          await _run(() => ps.ambulance.step(j.id, 'handed_over'));
        }
      }, busy: _busy),
      _ => null,
    };
    final card = j.card;
    return DetailScaffold(
      title: j.forName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: j.als ? 'ALS' : ProKind.ambulance.label, palette: p.palette),
            StatePill(AmbWords.state(j.status), tone: AmbWords.tone(j.status)),
          ],
        ),
        Txt.title([?j.vehicleReg, if (j.hospital case final h?) AmbWords.toWhere(h)].join(' · ')),
        Txt.sub(AmbWords.times(j, now), muted: true),
        if (j.eta != null && j.status == AmbStatus.accepted) Txt.sub(AmbWords.eta(j), muted: true),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(AmbWords.cantRead, muted: true),
        if (step >= 0) StatusLine(steps: [for (final x in AmbWords.steps) (x, null)], current: step),
        if (j.status.live && j.phone != null)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: AmbWords.callLabel(j.phone),
              tone: CapsuleTone.white,
              icon: RisoGlyph.phone,
              onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '+${j.phone}'))),
            ),
          ),
        Section(
          AmbWords.where,
          child: Stacked([
            if (j.landmark case final l?) PorcelainCard(child: Txt.sub(l)),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: AmbWords.directions,
                tone: CapsuleTone.white,
                icon: RisoGlyph.pin,
                onPressed: () => LiveWorld.read(context)
                    ?.save(OpenLink(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${j.lat},${j.lng}'))),
              ),
            ),
            if (j.km != null && j.status == AmbStatus.accepted) Txt.caption(AmbWords.km(j.km)),
          ], gap: 8),
        ),
        Section(
          AmbWords.card,
          child: card == null
              ? const Txt.sub(AmbWords.noCard, muted: true)
              : PorcelainCard(
                  child: Stacked([
                    if (card.bloodGroup case final g?) Txt.title(AmbWords.blood(g)),
                    if (card.allergies.isNotEmpty) Txt.sub(AmbWords.allergies(card.allergies)),
                    if (card.conditions.isNotEmpty) Txt.sub(AmbWords.conditions(card.conditions)),
                  ], gap: 6),
                ),
        ),
        if (j.status == AmbStatus.arrived) const Txt.caption(AmbWords.erPick),
        if (j.erTold) ...[
          Txt.sub(AmbWords.erTold(j)),
          if (j.erNote case final n?) Txt.caption('“$n”'),
          if (j.erSeenAt case final t?) Txt.caption(AmbWords.erReady(t)),
          if (j.erReceivedAt case final t?) Txt.caption(AmbWords.erBoard(t)),
        ] else if (j.status == AmbStatus.toHospital)
          const Txt.caption(AmbWords.erNotTold),
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- A-setup

/// A-setup: the service's vehicles, each as registered (basic life support, advanced life support or patient
/// transport), on the road or not. Only the owner changes them.
class AmbSetupPage extends StatefulWidget {
  const AmbSetupPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<AmbSetupPage> createState() => _AmbSetupPageState();
}

class _AmbSetupPageState extends State<AmbSetupPage> with AmbRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(ambOf(context, role: widget.sampleRole), every: null);
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.ambulance.setup(org);
    if (r.value case final got?) {
      ps.ambSetups[org] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _vehicle(String org, AmbVehicle? v) async {
    var said = '';
    var kind = v?.kind ?? AmbKind.bls;
    var active = v?.active ?? true;
    final done = await showPorcelainSheet<bool>(
      context,
      title: v?.registration ?? AmbWords.addVehicle,
      builder: (c) => LabFields(
        initial: {'reg': v?.registration},
        builder: (c, f, set) => Stacked([
          const Txt.label(AmbWords.registration),
          PzInput(controller: f['reg']!, hint: 'GJ 01 AB 1234'),
          const Txt.label(AmbWords.kind),
          Wrapped([
            for (final k in AmbKind.values)
              PzChip(k.label, on: kind == k, kind: PorcelainKind.now, onTap: () => set(() => kind = k)),
          ]),
          ToggleRow(AmbWords.active, on: active, kind: PorcelainKind.now, onChanged: (x) => set(() => active = x)),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: AmbWords.save,
            expand: true,
            onPressed: () async {
              final r = await ps.ambulance.saveVehicle(org, v?.id, f['reg']!.text, kind, active: active);
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = AmbWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true && mounted) await read();
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final org = ps.org;
    final s = org == null ? null : ps.ambSetups[org];
    final edit = s?.mayEdit ?? false;
    return DetailScaffold(
      title: AmbWords.setup,
      onBack: () => back(context),
      action: edit && org != null ? dock(AmbWords.addVehicle, () => unawaited(_vehicle(org, null))) : null,
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 200))
        else if (s == null)
          notRead()
        else ...[
          if (failed) const Txt.sub(AmbWords.cantRead, muted: true),
          if (!edit) const Txt.caption(AmbWords.setupLine),
          ListCard(
            children: [
              for (final v in s.vehicles)
                ListRow(
                  title: v.registration,
                  subtitle: AmbWords.vehicleLine(v, now),
                  leading: const PartnerCircle(RisoGlyph.pin),
                  onTap: edit && org != null ? () => unawaited(_vehicle(org, v)) : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}
