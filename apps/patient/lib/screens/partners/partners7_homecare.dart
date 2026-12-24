// A home care agency's work (plan "Partners": HC1 shifts, HC2 the visit note; deep 14; look 6f). In the real app every
// screen here runs on `20261224190000_home_care` (deployed 2026-12-24, HC-01–HC-10): the agency's own services and
// nurses; a patient asks for a visit in a window at their address; the rules propose a nurse (her service, a woman when
// one was asked for, free then, nearest, fewest visits) and the coordinator confirms, gives it to someone else or
// declines with a reason. Nothing is placed by itself. A nurse sees only her own visits, types the patient's code at the
// door, and writes her note in her words: vitals as the numbers she took, the care she gave; she signs it with her
// registration. The counter never reads a note.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/homecare.dart';
import '../../features/partners/homecare_memory.dart';
import '../../features/partners/orders.dart' show rupees;
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners1_core.dart' show PartnerToday;
import 'partners4_lab.dart' show LabFields;

const _part = 'Home care';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.homecare, b);

final List<ScreenEntry> homeCareScreens = [
  _e('HC-home', 'Today: home care', (c) => const PartnerToday(sampleKind: ProKind.homecare)),
  _e('HC1', 'Shifts: visits and who goes', (c) => const CareDayPage()),
  _e('HC1-counter', 'Shifts, at the counter', (c) => const CareDayPage(sampleRole: TeamRole.counter)),
  _e('HC1-nurse', 'A nurse’s visits', (c) => const CareDayPage(sampleRole: TeamRole.nurse)),
  _e('HC-visit', 'One visit, to place', (c) => const CareVisitPage(sampleVisit: 'hv-4')),
  _e('HC-visit-nurse', 'One visit, the nurse’s', (c) {
    return const CareVisitPage(sampleVisit: 'hv-3', sampleRole: TeamRole.nurse, sampleNurse: 'n-rohit');
  }),
  _e('HC2', 'Visit notes', (c) => const CareNotesPage(sampleRole: TeamRole.nurse)),
  _e('HC2-one', 'The visit note, being written', (c) {
    return const CareNotePage(sampleVisit: 'hv-2', sampleRole: TeamRole.nurse);
  }),
  _e('HC2-signed', 'The visit note, signed', (c) => const CareNotePage(sampleVisit: 'hv-1')),
  _e('HC-setup', 'Services and nurses', (c) => const CareSetupPage()),
];

/// Every word of the agency's side, in one place.
abstract final class CareWords {
  static const pill = 'Visits';
  static const day = 'Visits and who goes';
  static String counts(CareDay d) {
    final live = d.visits.where((v) => v.status != CareStatus.declined).toList();
    final toPlace = live.where((v) => v.toPlace).length;
    final out = live.where((v) => v.status == CareStatus.onWay || v.status == CareStatus.arrived).length;
    final done = live.where((v) => v.status == CareStatus.done).length;
    return [
      if (toPlace > 0) toPlace == 1 ? '1 to place' : '$toPlace to place',
      if (out > 0) out == 1 ? '1 out now' : '$out out now',
      if (done > 0) done == 1 ? '1 done' : '$done done',
    ].join(' · ');
  }

  static String window(String slot) => slotLabel(slot);
  static String row(CareVisit v) => [v.name, ?v.nurse, if (v.wantsWoman) 'woman nurse asked'].join(' · ');
  static String state(CareStatus s) => switch (s) {
    CareStatus.requested => 'To place',
    CareStatus.confirmed => 'Confirmed',
    CareStatus.onWay => 'On the way',
    CareStatus.arrived => 'There now',
    CareStatus.done => 'Done',
    CareStatus.declined => 'Declined',
    CareStatus.cancelled => 'Cancelled',
    CareStatus.missed => 'Didn’t happen',
  };
  static Tone tone(CareStatus s) => switch (s) {
    CareStatus.requested => Tone.waiting,
    CareStatus.onWay || CareStatus.arrived => Tone.now,
    CareStatus.done => Tone.done,
    _ => Tone.info,
  };
  static const empty = 'No visits this day';
  static const emptyLine = 'Patients ask for your services here, for a window at their home.';
  static const nothing = 'Nothing waits for you';
  static const nothingLine = 'Every visit this day is placed.';
  static const nurseEmpty = 'No visits for you this day';
  static const nurseEmptyLine = 'Visits your coordinator gives you come here, with the address.';
  static String placeCard(String who) => 'To place: $who';
  static String proposalLine(CareVisit v) {
    final p = v.proposal;
    if (p == null) return v.wantsWoman ? 'A woman nurse was asked for and none is free then.' : 'Nobody is free then.';
    return '${p.name} could go${p.km == null ? '' : ', ${km(p.km!)} away'}. ${window(v.slot)}.';
  }

  static String km(double k) => '${k.toStringAsFixed(1)} km';
  static String give(String name) => 'Give it to ${name.split(' ').first}';
  static const look = 'Look at it';
  static String noteCard(String who) => 'Note to write: $who';
  static const noteLine = 'You’re there. Write what you did, then sign it.';
  static const writeNote = 'Write the note';
  static String nurseRow(CareDayNurse n) => n.visits == 1 ? '1 visit' : '${n.visits} visits';
  static const nurses = 'Nurses this day';
  static const setup = 'Services and nurses';
  static const setupLine = 'What you do in your own words, and who does it';
  static const notes = 'Visit notes';
  static const notesLine = 'Written by your nurses, signed with their registration';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your agency.';
  static const notInOrg = 'You’re not in a home care agency’s team yet.';
  static String dayChip(DateTime d, DateTime now) => BookCopy.day(d.add(const Duration(hours: 1)), now);

  // one visit
  static String when(CareVisit v, DateTime now) =>
      '${BookCopy.day(v.day.add(const Duration(hours: 1)), now)}, ${window(v.slot)}';
  static const where = 'Where';
  static const theirWords = 'In their words';
  static String fromDoctor(String? d) => d == null ? 'From their doctor' : 'From Dr $d, as written';
  static const womanAsked = 'They asked for a woman nurse.';
  static const proposed = 'The rules propose';
  static const proposedWhy = 'Her service, a woman when asked, free then, nearest, then the fewest visits that day.';
  static const others = 'Anyone else who could go';
  static const noOne = 'Nobody who does this is free then.';
  static String candidate(CareCandidate c) => [
    if (c.km != null) '${km(c.km!)} away' else 'distance not known',
    c.visits == 1 ? '1 visit that day' : '${c.visits} visits that day',
  ].join(' · ');
  static const decline = 'Decline';
  static const declineAsk = 'Decline this visit?';
  static const declineHint = 'Tell them why, in a line (they see it)';
  static const declineYes = 'Decline it';
  static const notNow = 'Not now';
  static String declined(String why) => 'Declined: $why';
  static const onWay = 'I’m on my way';
  static const here = 'I’m here';
  static const codeAsk = 'Their code';
  static const codeLine = 'The patient shows a six-letter code on their phone. Type it here.';
  static const codeHint = 'K7PM3Q';
  static const codeYes = 'That’s them';
  static String wrongCode(int left) =>
      left <= 0 ? 'Locked after 5 tries. They make a new code on their phone.' : 'Not the code. $left left.';
  static const locked = 'The code is locked. They make a new one on their phone, then you type it.';
  static const missed = 'Didn’t happen';
  static const missedAsk = 'Mark it as didn’t happen?';
  static const missedLine = 'Only once the window has begun. They’re told.';
  static const missedYes = 'Mark it';
  static String nurseLine(CareVisit v) => v.nurse == null ? 'Not placed yet' : 'Going: ${v.nurse}';
  static const pay = 'They pay at the door. Paying in the app switches on soon.';
  static String price(CareVisit v) => '${rupees(v.pricePaise)} · ${v.minutes} min';

  // HC2
  static const noteTitle = 'Visit note';
  static const noteLead = 'Your words. Vitals as the numbers you took; nothing is worked out for you.';
  static const vitals = 'Vitals';
  static const bpTop = 'Blood pressure, top';
  static const bpBottom = 'Bottom';
  static const pulse = 'Pulse (a minute)';
  static const temp = 'Temperature (°C)';
  static const spo2 = 'Oxygen (%)';
  static const sugar = 'Sugar (mg/dL)';
  static const care = 'Care you gave';
  static const careHint = 'What you did, in your words';
  static const notesLabel = 'Anything else';
  static const save = 'Save the note';
  static const sign = 'Sign the note';
  static const signAsk = 'Sign this note?';
  static String signLine(String? reg) =>
      'Once signed it can’t change, and the patient sees it.${reg == null ? '' : ' Signed with $reg.'}';
  static const signYes = 'Sign it';
  static const saved = 'Saved';
  static const noReg = 'Your registration isn’t on file. Your agency’s owner adds it, then you can sign.';
  static String signedBy(VisitNote n, DateTime now) => [
    if (n.signer case final s?) 'Signed by $s',
    ?n.signerRegistration,
    if (n.signedAt case final t?) BookCopy.when(t, now),
  ].join(' · ');
  static const numbers = 'Type numbers as you took them.';
  static const toWrite = 'To write and sign';
  static const signedNotes = 'Signed';
  static const noNotes = 'No notes yet';
  static const noNotesLine = 'Once you’re at a visit, its note is here to write.';
  static const counterNotes = 'Notes are for the nurse who wrote them and the owner.';

  // setup
  static const services = 'Services';
  static const nursesTitle = 'Nurses';
  static const addService = 'Add a service';
  static const serviceName = 'Its name, as you say it';
  static const also = 'Other names people use (comma between)';
  static const minutes = 'Minutes a visit takes';
  static const priceLabel = 'Price (₹)';
  static const saveService = 'Save';
  static String serviceLine(CareService s) => [
    rupees(s.pricePaise),
    '${s.minutes} min',
    if (s.also.isNotEmpty) s.also.join(', '),
    if (!s.active) 'off',
  ].join(' · ');
  static String nurseLine2(CareNurse n, List<CareService> all) {
    final names = [
      for (final s in all)
        if (n.services.contains(s.id)) s.name,
    ];
    return [
      names.isEmpty ? 'No services yet' : names.join(', '),
      n.registration ?? 'no registration on file',
      if (!n.hasBase) 'where she starts not set',
    ].join(' · ');
  }

  static const registration = 'Nursing council registration, as printed';
  static const herServices = 'What she does';
  static const saveNurse = 'Save';
  static const onlyOwner = 'Only the owner changes these.';
  static const noNurses = 'No nurses in your team yet. Invite them from your team, as a nurse.';
  static const matchNote = 'The rules propose only a nurse who does the service asked for. Nothing is guessed.';

  static String refusal(String? w) => switch (w) {
    'too_late' => 'This has already moved on.',
    'too_early' => 'The window hasn’t begun yet.',
    'not_arrived' => 'Mark yourself there first.',
    'already_signed' => 'This note is already signed.',
    'care_needed' => 'Write the care you gave first.',
    'registration_needed' => noReg,
    'not_her_service' => 'She doesn’t do this service.',
    'woman_asked' => 'They asked for a woman nurse.',
    'nurse_busy' => 'She has another visit in that window.',
    'reason_needed' => 'Write why, in a line.',
    'code_locked' => locked,
    'field_invalid:bp' => 'Blood pressure needs both numbers, the top higher than the bottom.',
    'field_invalid:pulse' => 'The pulse is 20 to 250.',
    'field_invalid:temp' => 'The temperature is 30 to 45 °C.',
    'field_invalid:spo2' => 'Oxygen is 50 to 100%.',
    'field_invalid:sugar' => 'Sugar is 20 to 700, with when it was taken.',
    'field_invalid:care' => 'Care is up to 2,000 letters.',
    'field_invalid:notes' => 'Notes are up to 2,000 letters.',
    'field_invalid:name' => 'Give it a name.',
    'field_invalid:minutes' => 'A visit takes 15 to 480 minutes.',
    'field_invalid:price' => 'Type the price in rupees.',
    'field_invalid:registration' => 'Type the registration as printed.',
    'service_exists' => 'You have a service with that name.',
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'off' => 'Home care switches on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// The agency open in the real app, or CareNest Home Nursing in memory (the atlas): signed in as [role] ([nurse] for a
/// nurse), [visit] open.
LivePartners careOf(BuildContext context, {TeamRole role = TeamRole.owner, String nurse = 'n-meena', String? visit}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
    org: 'o-care',
    homecare: MemoryHomeCareService.sample(role: role, nurse: nurse),
  )..careOpen = visit;
}

/// Reads what an agency screen needs once it opens and again every 20 s; keeps the last good read (cache-first).
mixin CareRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool ready = false;
  bool failed = false;
  String? refusal;
  bool _reading = false;
  Timer? _tick;

  Future<String?> load(String org);

  void startReading(LivePartners p, {bool repeat = true}) {
    ps = p;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.homecare))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.homecare)) {
          ps.org = list.where((o) => o.kind == ProKind.homecare).firstOrNull?.id ?? ps.org;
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
        'not_your_part' => CareWords.notYours,
        'not_in_org' => CareWords.notInOrg,
        'off' => CareWords.refusal('off'),
        _ => CareWords.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org' && refusal != 'off') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: CareWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
      ],
    ],
  );

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

Widget _card(String pill, RolePalette pal, String title, String line, String go, VoidCallback onGo) => Column(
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

/// Asks once before something that can't be undone; true for yes.
Future<bool> careAsk(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: CareWords.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ==
    true;

// ----------------------------------------------------------------------------------------------------------------- HC1

/// HC1: the day's visits by window. For the coordinator, what's still to place leads the stack with the nurse the rules
/// propose (Give it to …, or look at it); every nurse's count for the day. A nurse sees only her own visits, and a note
/// still to write leads.
class CareDayPage extends StatefulWidget {
  const CareDayPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<CareDayPage> createState() => _CareDayPageState();
}

class _CareDayPageState extends State<CareDayPage> with CareRead {
  bool _started = false;
  int _page = 0;
  String? _said;
  final _busy = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(careOf(context, role: widget.sampleRole));
  }

  DateTime get _day => ps.careDay ?? istDay(clock.now());
  String _key(String org) => '$org/${_day.toIso8601String()}';

  @override
  Future<String?> load(String org) async {
    final r = await ps.homecare.day(org, _day);
    if (r.value case final got?) {
      ps.careDays[_key(org)] = got;
      return null;
    }
    return r.word;
  }

  void _open(String id, String visit) {
    ps.careOpen = visit;
    to(context, id);
  }

  Future<void> _give(CareVisit v, CareCandidate c) async {
    if (_busy.contains(v.id)) return;
    setState(() {
      _busy.add(v.id);
      _said = null;
    });
    final r = await ps.homecare.assign(v.id, c.userId);
    if (!mounted) return;
    setState(() {
      _busy.remove(v.id);
      if (!r.ok) _said = CareWords.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final org = ps.org;
    final today = istDay(now);
    final d = org == null ? null : ps.careDays[_key(org)];
    final coordinates = d?.role == TeamRole.owner || d?.role == TeamRole.counter;
    final visits = d?.visits ?? const <CareVisit>[];
    final toPlace = d?.toPlace ?? const <CareVisit>[];
    final toWrite = visits.where((v) => v.status == CareStatus.arrived && !v.noteSigned).toList();
    final cards = d == null
        ? const <Widget>[]
        : [
            if (coordinates)
              for (final v in toPlace.take(3))
                _card(
                  CareWords.pill,
                  p.palette,
                  CareWords.placeCard(v.forName),
                  '${v.name} · ${CareWords.proposalLine(v)}',
                  v.proposal == null ? CareWords.look : CareWords.give(v.proposal!.name),
                  () => v.proposal == null ? _open('HC-visit', v.id) : unawaited(_give(v, v.proposal!)),
                ),
            if (d.role == TeamRole.nurse)
              for (final v in toWrite.take(2))
                _card(
                  CareWords.notes,
                  p.palette,
                  CareWords.noteCard(v.forName),
                  CareWords.noteLine,
                  CareWords.writeNote,
                  () => _open('HC2-one', v.id),
                ),
          ];
    final slots = {for (final v in visits) v.slot}.toList()..sort();
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.homecare.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: CareWords.day,
      rolling: d == null || CareWords.counts(d).isEmpty
          ? null
          : Text(CareWords.counts(d), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : d == null
          ? notRead()
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: CareWords.pill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(
                  d.role == TeamRole.nurse && visits.isEmpty
                      ? CareWords.nurseEmpty
                      : visits.isEmpty
                      ? CareWords.empty
                      : CareWords.nothing,
                ),
                Txt.sub(
                  d.role == TeamRole.nurse && visits.isEmpty
                      ? CareWords.nurseEmptyLine
                      : visits.isEmpty
                      ? CareWords.emptyLine
                      : CareWords.nothingLine,
                  muted: true,
                ),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (failed && d != null) const Txt.sub(CareWords.cantRead, muted: true),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        Wrapped([
          for (var i = 0; i < 7; i++)
            PzChip(
              CareWords.dayChip(today.add(Duration(days: i)), now),
              on: today.add(Duration(days: i)) == _day,
              kind: PorcelainKind.visit,
              onTap: () {
                setState(() => ps.careDay = today.add(Duration(days: i)));
                unawaited(read());
              },
            ),
        ]),
        if (d != null)
          for (final s in slots)
            Section(
              CareWords.window(s),
              child: ListCard(
                children: [
                  for (final v in visits.where((v) => v.slot == s))
                    ListRow(
                      title: v.forName,
                      subtitle: CareWords.row(v),
                      leading: const PartnerCircle(RisoGlyph.heart),
                      below: StatePill(CareWords.state(v.status), tone: CareWords.tone(v.status)),
                      onTap: () => _open('HC-visit', v.id),
                    ),
                ],
              ),
            ),
        if (d != null && coordinates && d.nurses.isNotEmpty)
          Section(
            CareWords.nurses,
            child: ListCard(
              children: [
                for (final n in d.nurses)
                  ListRow(title: n.name, subtitle: CareWords.nurseRow(n), leading: const PartnerCircle(RisoGlyph.care)),
              ],
            ),
          ),
        if (d != null)
          Section(
            CareWords.pill,
            child: ListCard(
              children: [
                ListRow(
                  title: CareWords.notes,
                  subtitle: CareWords.notesLine,
                  leading: const PartnerCircle(RisoGlyph.records),
                  onTap: () => to(context, 'HC2'),
                ),
                if (d.role != TeamRole.nurse)
                  ListRow(
                    title: CareWords.setup,
                    subtitle: CareWords.setupLine,
                    leading: const PartnerCircle(RisoGlyph.care),
                    onTap: () => to(context, 'HC-setup'),
                  ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.homecare, 1),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ HC-visit

/// One visit. For the coordinator: who, the service and window, their words and (owner only) their doctor's lines, the
/// nurse the rules propose and everyone else who could go, Give it to …, Decline with a reason. For the nurse it's hers:
/// the address, I'm on my way, I'm here with their code, didn't happen; then the note.
class CareVisitPage extends StatefulWidget {
  const CareVisitPage({super.key, this.sampleVisit, this.sampleRole = TeamRole.owner, this.sampleNurse = 'n-meena'});
  final String? sampleVisit;
  final TeamRole sampleRole;
  final String sampleNurse;

  @override
  State<CareVisitPage> createState() => _CareVisitPageState();
}

class _CareVisitPageState extends State<CareVisitPage> with CareRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(
      careOf(context, role: widget.sampleRole, nurse: widget.sampleNurse, visit: widget.sampleVisit),
      repeat: false,
    );
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.careOpen;
    if (id == null) return 'not_found';
    final r = await ps.homecare.visit(id);
    if (r.value case final got?) {
      ps.careVisits[id] = got;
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
      if (!r.ok) _said = CareWords.refusal(r.word);
    });
    await read();
  }

  Future<void> _decline(CareVisit v) async {
    var said = '';
    final done = await showPorcelainSheet<bool>(
      context,
      title: CareWords.declineAsk,
      builder: (c) => LabFields(
        initial: const {'why': null},
        builder: (c, f, set) => Stacked([
          PzInput(controller: f['why']!, hint: CareWords.declineHint, lines: 2),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: CareWords.declineYes,
            expand: true,
            onPressed: () async {
              final r = await ps.homecare.decline(v.id, f['why']!.text);
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = CareWords.refusal(r.word));
              }
            },
          ),
          CapsuleButton(
            label: CareWords.notNow,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(c).pop(false),
          ),
        ]),
      ),
    );
    if (done == true && mounted) await read();
  }

  Future<void> _here(CareVisit v) async {
    var said = '';
    final done = await showPorcelainSheet<bool>(
      context,
      title: CareWords.codeAsk,
      builder: (c) => LabFields(
        initial: const {'code': null},
        builder: (c, f, set) => Stacked([
          const Txt.sub(CareWords.codeLine, muted: true),
          PzInput(controller: f['code']!, hint: CareWords.codeHint, big: true),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: CareWords.codeYes,
            expand: true,
            onPressed: () async {
              final r = await ps.homecare.step(v.id, 'arrived', code: f['code']!.text);
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
                return;
              }
              final w = r.word ?? '';
              set(
                () => said = w.startsWith('wrong_code:')
                    ? CareWords.wrongCode(int.tryParse(w.split(':').last) ?? 0)
                    : CareWords.refusal(w),
              );
            },
          ),
        ]),
      ),
    );
    if (done == true && mounted) {
      await read();
      if (mounted) to(context, 'HC2-one');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final v = ps.careOpen == null ? null : ps.careVisits[ps.careOpen];
    if (v == null) {
      return DetailScaffold(
        title: CareWords.pill,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 200)) else notRead()],
      );
    }
    final coordinates = v.role == TeamRole.owner || v.role == TeamRole.counter;
    final placeable = coordinates && (v.status == CareStatus.requested || v.status == CareStatus.confirmed);
    final first = v.status == CareStatus.requested ? v.proposal : null;
    Widget? action;
    if (placeable && first != null) {
      action = dock2(
        CareWords.give(first.name),
        _busy ? null : () => unawaited(_run(() => ps.homecare.assign(v.id, first.userId))),
        CareWords.decline,
        () => unawaited(_decline(v)),
      );
    } else if (placeable) {
      action = dock(CareWords.decline, () => unawaited(_decline(v)));
    } else if (v.mine && v.status == CareStatus.confirmed) {
      action = dock2(
        CareWords.onWay,
        _busy ? null : () => unawaited(_run(() => ps.homecare.step(v.id, 'on_way'))),
        CareWords.here,
        () => unawaited(_here(v)),
      );
    } else if (v.mine && v.status == CareStatus.onWay) {
      action = dock(CareWords.here, () => unawaited(_here(v)));
    } else if (v.mine && v.status == CareStatus.arrived) {
      action = dock(CareWords.writeNote, () => to(context, 'HC2-one'));
    }
    final others = [
      for (final x in v.candidates ?? const <CareCandidate>[])
        if (x.userId != first?.userId) x,
    ];
    return DetailScaffold(
      title: v.forName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: v.name, palette: p.palette),
            StatePill(CareWords.state(v.status), tone: CareWords.tone(v.status)),
          ],
        ),
        Txt.title(CareWords.when(v, now)),
        Txt.sub(CareWords.price(v), muted: true),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(CareWords.cantRead, muted: true),
        if (v.wantsWoman) const Txt.sub(CareWords.womanAsked),
        if (v.declinedReason case final why?) Txt.sub(CareWords.declined(why), muted: true),
        Section(
          CareWords.where,
          child: PorcelainCard(child: Txt.sub([v.address, v.pincode].where((x) => x.isNotEmpty).join(' · '))),
        ),
        if (v.words case final w?) Section(CareWords.theirWords, child: PorcelainCard(child: Txt.sub(w))),
        if (v.rxLines.isNotEmpty)
          Section(
            CareWords.fromDoctor(v.rxDoctor),
            child: PorcelainCard(child: Stacked([for (final l in v.rxLines) Txt.sub(l)], gap: 4)),
          ),
        if (!placeable) Txt.sub(CareWords.nurseLine(v), muted: true),
        if (placeable) ...[
          Section(
            CareWords.proposed,
            child: Stacked([
              if (first != null)
                ListCard(
                  children: [
                    ListRow(
                      title: first.name,
                      subtitle: CareWords.candidate(first),
                      leading: const PartnerCircle(RisoGlyph.care),
                    ),
                  ],
                )
              else
                Txt.sub(v.status == CareStatus.confirmed ? CareWords.nurseLine(v) : CareWords.proposalLine(v)),
              const Txt.caption(CareWords.proposedWhy),
            ], gap: 8),
          ),
          Section(
            CareWords.others,
            child: others.isEmpty
                ? const Txt.sub(CareWords.noOne, muted: true)
                : ListCard(
                    children: [
                      for (final x in others)
                        ListRow(
                          title: x.name,
                          subtitle: CareWords.candidate(x),
                          leading: const PartnerCircle(RisoGlyph.care),
                          trailing: Txt.label(CareWords.give(x.name)),
                          onTap: _busy ? null : () => unawaited(_run(() => ps.homecare.assign(v.id, x.userId))),
                        ),
                    ],
                  ),
          ),
        ],
        if (v.codeLocked && v.mine) const Txt.sub(CareWords.locked),
        if ((v.mine || coordinates) && (v.status == CareStatus.confirmed || v.status == CareStatus.onWay))
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: CareWords.missed,
              tone: CapsuleTone.white,
              onPressed: () async {
                if (await careAsk(context, CareWords.missedAsk, CareWords.missedLine, CareWords.missedYes)) {
                  await _run(() => ps.homecare.step(v.id, 'missed'));
                }
              },
            ),
          ),
        if (v.noteStarted && (v.mine || v.role == TeamRole.owner))
          ListCard(
            children: [
              ListRow(
                title: CareWords.noteTitle,
                subtitle: v.noteSigned ? CareWords.signedNotes : CareWords.toWrite,
                leading: const PartnerCircle(RisoGlyph.records),
                onTap: () => to(context, 'HC2-one'),
              ),
            ],
          ),
        const Txt.caption(CareWords.pay),
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- HC2

/// HC2: visit notes. A nurse's to write and sign, and her signed ones; the owner's signed ones. The counter is told the
/// notes aren't theirs.
class CareNotesPage extends StatefulWidget {
  const CareNotesPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<CareNotesPage> createState() => _CareNotesPageState();
}

class _CareNotesPageState extends State<CareNotesPage> with CareRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(careOf(context, role: widget.sampleRole));
  }

  String _key(String org) => '$org/${istDay(clock.now()).toIso8601String()}';

  @override
  Future<String?> load(String org) async {
    final r = await ps.homecare.day(org, istDay(clock.now()));
    if (r.value case final got?) {
      ps.careDays[_key(org)] = got;
      return null;
    }
    return r.word;
  }

  void _open(String visit) {
    ps.careOpen = visit;
    to(context, 'HC2-one');
  }

  @override
  Widget build(BuildContext context) {
    final org = ps.org;
    final d = org == null ? null : ps.careDays[_key(org)];
    final counter = d?.role == TeamRole.counter;
    final nurse = d?.role == TeamRole.nurse;
    final toWrite = [
      for (final v in d?.visits ?? const <CareVisit>[])
        if (nurse && v.status == CareStatus.arrived) v,
    ];
    final signed = [
      for (final v in d?.visits ?? const <CareVisit>[])
        if (v.noteSigned && !counter) v,
    ];
    final p = Porcelain.of(context);
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: ProKind.homecare.label, palette: p.palette),
      greeting: CareWords.notes,
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 140))
          : d == null
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: CareWords.notes, palette: p.palette),
                const SizedBox(height: 8),
                if (counter)
                  const Txt.sub(CareWords.counterNotes, muted: true)
                else if (toWrite.isNotEmpty) ...[
                  Txt.title(CareWords.noteCard(toWrite.first.forName)),
                  const Txt.sub(CareWords.noteLine, muted: true),
                  const SizedBox(height: 16),
                  CapsuleButton(label: CareWords.writeNote, expand: true, onPressed: () => _open(toWrite.first.id)),
                ] else ...[
                  Txt.title(signed.isEmpty ? CareWords.noNotes : CareWords.nothing),
                  Txt.sub(signed.isEmpty ? CareWords.noNotesLine : CareWords.notesLine, muted: true),
                ],
              ],
            ),
      sections: [
        if (ready && d != null && !counter) ...[
          if (failed) const Txt.sub(CareWords.cantRead, muted: true),
          if (toWrite.isNotEmpty)
            Section(
              CareWords.toWrite,
              child: ListCard(
                children: [
                  for (final v in toWrite)
                    ListRow(
                      title: v.forName,
                      subtitle: '${v.name} · ${CareWords.window(v.slot)}',
                      leading: const PartnerCircle(RisoGlyph.records),
                      below: StatePill(CareWords.state(v.status), tone: CareWords.tone(v.status)),
                      onTap: () => _open(v.id),
                    ),
                ],
              ),
            ),
          if (signed.isNotEmpty)
            Section(
              CareWords.signedNotes,
              child: ListCard(
                children: [
                  for (final v in signed)
                    ListRow(
                      title: v.forName,
                      subtitle: [v.name, CareWords.window(v.slot), ?v.nurse].join(' · '),
                      leading: const PartnerCircle(RisoGlyph.records),
                      onTap: () => _open(v.id),
                    ),
                ],
              ),
            ),
        ],
      ],
      bar: partnerBar(context, ProKind.homecare, 2),
    );
  }
}

/// HC2-one: the note. Hers to write while she's there: vitals as the numbers she took, the care she gave, anything
/// else; saved as she goes; signed once with her registration, then it can't change and the patient sees it. Signed,
/// it reads exactly as written.
class CareNotePage extends StatefulWidget {
  const CareNotePage({super.key, this.sampleVisit, this.sampleRole = TeamRole.owner});
  final String? sampleVisit;
  final TeamRole sampleRole;

  @override
  State<CareNotePage> createState() => _CareNotePageState();
}

class _CareNotePageState extends State<CareNotePage> with CareRead {
  bool _started = false;
  bool _filled = false;
  bool _busy = false;
  String? _said;
  bool _saved = false;
  SugarWhen? _when;
  final _f = {
    for (final k in ['sys', 'dia', 'pulse', 'temp', 'spo2', 'sugar', 'care', 'notes']) k: TextEditingController(),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(careOf(context, role: widget.sampleRole, visit: widget.sampleVisit), repeat: false);
  }

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.careOpen;
    if (id == null) return 'not_found';
    final r = await ps.homecare.visit(id);
    if (r.value case final got?) {
      ps.careVisits[id] = got;
      if (!_filled && got.note != null) {
        _filled = true;
        final n = got.note!;
        _f['sys']!.text = n.bpSys?.toString() ?? '';
        _f['dia']!.text = n.bpDia?.toString() ?? '';
        _f['pulse']!.text = n.pulse?.toString() ?? '';
        _f['temp']!.text = n.tempC?.toStringAsFixed(1) ?? '';
        _f['spo2']!.text = n.spo2?.toString() ?? '';
        _f['sugar']!.text = n.sugar?.toString() ?? '';
        _f['care']!.text = n.care ?? '';
        _f['notes']!.text = n.notes ?? '';
        _when = n.sugarWhen;
      }
      return null;
    }
    return r.word;
  }

  /// The note as typed, or null when a number isn't a number.
  VisitNote? _typed() {
    int? whole(String k) {
      final t = _f[k]!.text.trim();
      return t.isEmpty ? null : int.tryParse(t);
    }

    bool bad(String k, {bool decimal = false}) {
      final t = _f[k]!.text.trim();
      if (t.isEmpty) return false;
      return decimal ? double.tryParse(t) == null : int.tryParse(t) == null;
    }

    if (['sys', 'dia', 'pulse', 'spo2', 'sugar'].any(bad) || bad('temp', decimal: true)) return null;
    final temp = _f['temp']!.text.trim();
    String? words(String k) => _f[k]!.text.trim().isEmpty ? null : _f[k]!.text.trim();
    return VisitNote(
      bpSys: whole('sys'),
      bpDia: whole('dia'),
      pulse: whole('pulse'),
      tempC: temp.isEmpty ? null : double.parse(temp),
      spo2: whole('spo2'),
      sugar: whole('sugar'),
      sugarWhen: whole('sugar') == null ? null : _when,
      care: words('care'),
      notes: words('notes'),
    );
  }

  Future<bool> _save(CareVisit v) async {
    final n = _typed();
    if (n == null) {
      setState(() => _said = CareWords.numbers);
      return false;
    }
    setState(() {
      _busy = true;
      _said = null;
      _saved = false;
    });
    final r = await ps.homecare.saveNote(v.id, n);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _saved = r.ok;
      if (!r.ok) _said = CareWords.refusal(r.word);
    });
    return r.ok;
  }

  Future<void> _sign(CareVisit v) async {
    if (!await _save(v) || !mounted) return;
    if (!await careAsk(context, CareWords.signAsk, CareWords.signLine(null), CareWords.signYes)) return;
    setState(() => _busy = true);
    final r = await ps.homecare.signNote(v.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = CareWords.refusal(r.word);
    });
    await read();
  }

  Widget _field(String label, String key, {TextInputType keyboard = TextInputType.number, int lines = 1}) =>
      Stacked([Txt.label(label), PzInput(controller: _f[key]!, keyboardType: keyboard, lines: lines)], gap: 6);

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final v = ps.careOpen == null ? null : ps.careVisits[ps.careOpen];
    if (v == null) {
      return DetailScaffold(
        title: CareWords.noteTitle,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 200)) else notRead()],
      );
    }
    final note = v.note;
    final signed = note?.signed ?? false;
    final writes = v.mine && v.status == CareStatus.arrived && !signed;
    return DetailScaffold(
      title: CareWords.noteTitle,
      onBack: () => back(context),
      action: writes
          ? v.maySign
                ? dock2(
                    CareWords.sign,
                    _busy ? null : () => unawaited(_sign(v)),
                    CareWords.save,
                    _busy ? null : () => unawaited(_save(v)),
                  )
                : dock(CareWords.save, () => unawaited(_save(v)), busy: _busy)
          : null,
      hero: Stacked([
        KindPill(label: v.name, palette: p.palette),
        Txt.title(v.forName),
        Txt.sub(CareWords.when(v, now), muted: true),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(CareWords.cantRead, muted: true),
        if (!writes && note == null)
          Txt.sub(v.role == TeamRole.counter ? CareWords.counterNotes : CareWords.noNotesLine, muted: true),
        if (!writes && note != null) ...[
          if (note.vitals.isNotEmpty)
            Section(
              CareWords.vitals,
              child: ListCard(
                children: [for (final (k, val) in note.vitals) ListRow(title: val, subtitle: k)],
              ),
            ),
          if (note.care case final care?) Section(CareWords.care, child: PorcelainCard(child: Txt.sub(care))),
          if (note.notes case final n?) Section(CareWords.notesLabel, child: PorcelainCard(child: Txt.sub(n))),
          if (signed) Txt.caption(CareWords.signedBy(note, now)),
        ],
        if (writes) ...[
          const Txt.caption(CareWords.noteLead),
          Section(
            CareWords.vitals,
            child: Stacked([
              _field(CareWords.bpTop, 'sys'),
              _field(CareWords.bpBottom, 'dia'),
              _field(CareWords.pulse, 'pulse'),
              _field(CareWords.temp, 'temp', keyboard: const TextInputType.numberWithOptions(decimal: true)),
              _field(CareWords.spo2, 'spo2'),
              _field(CareWords.sugar, 'sugar'),
              Wrapped([
                for (final w in SugarWhen.values)
                  PzChip(w.label, on: _when == w, kind: PorcelainKind.report, onTap: () => setState(() => _when = w)),
              ]),
            ], gap: 12),
          ),
          _field(CareWords.care, 'care', keyboard: TextInputType.multiline, lines: 4),
          _field(CareWords.notesLabel, 'notes', keyboard: TextInputType.multiline, lines: 3),
          if (!v.maySign) const Txt.sub(CareWords.noReg, muted: true),
          if (_saved) const Txt.caption(CareWords.saved),
        ],
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ HC-setup

/// HC-setup: the agency's services in its own words (price, minutes, other names), and each nurse's services and
/// registration as printed. Only the owner changes them.
class CareSetupPage extends StatefulWidget {
  const CareSetupPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<CareSetupPage> createState() => _CareSetupPageState();
}

class _CareSetupPageState extends State<CareSetupPage> with CareRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(careOf(context, role: widget.sampleRole), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.homecare.setup(org);
    if (r.value case final got?) {
      ps.careSetups[org] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _service(String org, CareService? s) async {
    var said = '';
    final done = await showPorcelainSheet<bool>(
      context,
      title: s?.name ?? CareWords.addService,
      builder: (c) => LabFields(
        initial: {
          'name': s?.name,
          'also': s?.also.join(', '),
          'min': '${s?.minutes ?? 60}',
          'price': s == null ? null : '${s.pricePaise ~/ 100}',
        },
        builder: (c, f, set) => Stacked([
          const Txt.label(CareWords.serviceName),
          PzInput(controller: f['name']!),
          const Txt.label(CareWords.also),
          PzInput(controller: f['also']!),
          const Txt.label(CareWords.minutes),
          PzInput(controller: f['min']!, keyboardType: TextInputType.number),
          const Txt.label(CareWords.priceLabel),
          PzInput(controller: f['price']!, keyboardType: TextInputType.number),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: CareWords.saveService,
            expand: true,
            onPressed: () async {
              final mins = int.tryParse(f['min']!.text.trim());
              final price = int.tryParse(f['price']!.text.trim());
              if (mins == null) return set(() => said = CareWords.refusal('field_invalid:minutes'));
              if (price == null) return set(() => said = CareWords.refusal('field_invalid:price'));
              final r = await ps.homecare.saveService(
                org,
                s?.id,
                CareService(
                  id: s?.id ?? '',
                  name: f['name']!.text,
                  also: [
                    for (final x in f['also']!.text.split(','))
                      if (x.trim().isNotEmpty) x.trim(),
                  ],
                  minutes: mins,
                  pricePaise: price * 100,
                  active: s?.active ?? true,
                ),
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = CareWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true && mounted) await read();
  }

  Future<void> _nurse(String org, CareNurse n, List<CareService> all) async {
    var said = '';
    final picked = {...n.services};
    final done = await showPorcelainSheet<bool>(
      context,
      title: n.name,
      builder: (c) => LabFields(
        initial: {'reg': n.registration},
        builder: (c, f, set) => Stacked([
          const Txt.label(CareWords.herServices),
          Wrapped([
            for (final s in all)
              PzChip(
                s.name,
                on: picked.contains(s.id),
                kind: PorcelainKind.visit,
                onTap: () => set(() => picked.contains(s.id) ? picked.remove(s.id) : picked.add(s.id)),
              ),
          ]),
          const Txt.label(CareWords.registration),
          PzInput(controller: f['reg']!),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: CareWords.saveNurse,
            expand: true,
            onPressed: () async {
              final reg = f['reg']!.text.trim();
              final r = await ps.homecare.saveNurse(
                org,
                n.userId,
                services: picked.toList(),
                registration: reg.isEmpty ? null : reg,
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = CareWords.refusal(r.word));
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
    final org = ps.org;
    final s = org == null ? null : ps.careSetups[org];
    final edit = s?.mayEdit ?? false;
    return DetailScaffold(
      title: CareWords.setup,
      onBack: () => back(context),
      action: edit && org != null ? dock(CareWords.addService, () => unawaited(_service(org, null))) : null,
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 200))
        else if (s == null)
          notRead()
        else ...[
          if (failed) const Txt.sub(CareWords.cantRead, muted: true),
          if (!edit) const Txt.caption(CareWords.onlyOwner),
          Section(
            CareWords.services,
            child: ListCard(
              children: [
                for (final x in s.services)
                  ListRow(
                    title: x.name,
                    subtitle: CareWords.serviceLine(x),
                    leading: const PartnerCircle(RisoGlyph.heart),
                    onTap: edit && org != null ? () => unawaited(_service(org, x)) : null,
                  ),
              ],
            ),
          ),
          const Txt.caption(CareWords.matchNote),
          Section(
            CareWords.nursesTitle,
            child: s.nurses.isEmpty
                ? const Txt.sub(CareWords.noNurses, muted: true)
                : ListCard(
                    children: [
                      for (final n in s.nurses)
                        ListRow(
                          title: n.name,
                          subtitle: CareWords.nurseLine2(n, s.services),
                          leading: const PartnerCircle(RisoGlyph.care),
                          onTap: edit && org != null ? () => unawaited(_nurse(org, n, s.services)) : null,
                        ),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}
