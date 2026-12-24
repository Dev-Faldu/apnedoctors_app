// A scan centre's work (plan "Partners": I1, I2, I3; deep 14; look 6f). In the real app every screen here runs on
// `20261224180000_imaging` (deployed 2026-12-24, IM-01–IM-10): the centre's own rooms and studies in its own words; a
// patient books a free slot from their doctor's prescription; the counter marks them arrived, the technician scans,
// only the radiologist (a verified doctor in the team) writes and signs the report; an ultrasound in pregnancy comes
// with her declaration and Form F filled in ahead, signed before the report and filed with the state.
//
// The baby's sex is never recorded anywhere: there is no field for it, and words that would tell it are refused, here
// on the phone and on the server. Images stay in the centre's own archive (PACS); the report carries its viewer link.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/imaging.dart';
import '../../features/partners/imaging_memory.dart';
import '../../features/partners/orders.dart' show rupees;
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners1_core.dart' show PartnerToday;
import 'partners4_lab.dart' show LabFields;

const _part = 'The scan centre';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.imaging, b);

final List<ScreenEntry> imagingScreens = [
  _e('I-home', 'Today: a scan centre', (c) => const PartnerToday(sampleKind: ProKind.imaging)),
  _e('I1', 'Every machine, every slot', (c) => const ScanDayPage()),
  _e('I1-counter', 'The day, at the counter', (c) => const ScanDayPage(sampleRole: TeamRole.counter)),
  _e('I-booking', 'One scan', (c) => const ScanBookingPage(sampleScan: 'sc-3', sampleRole: TeamRole.radiologist)),
  _e('I-booking-room', 'One scan, in the room', (c) {
    return const ScanBookingPage(sampleScan: 'sc-4', sampleRole: TeamRole.technician);
  }),
  _e('I2', 'PCPNDT Form F', (c) => const FormFPage(sampleScan: 'sc-2', sampleRole: TeamRole.radiologist)),
  _e('I2-file', 'Form F, to file', (c) => const FormFPage(sampleScan: 'sc-0')),
  _e('I3', 'Reports', (c) => const ScanReportsPage(sampleRole: TeamRole.radiologist)),
  _e('I3-one', 'One report, signed', (c) => const ScanReportPage(sampleScan: 'sc-1')),
  _e('I-setup', 'Rooms and studies', (c) => const ScanSetupPage()),
];

/// Every word of the centre's side, in one place.
abstract final class ScanWords {
  static const pill = 'Scans';
  static const day = 'Every machine, every slot';
  static String counts(ScanDay d) {
    final all = d.all.where((b) => b.status != ScanStatus.cancelled).toList();
    final waiting = all.where((b) => b.status == ScanStatus.booked).length;
    final here = all.where((b) => b.status == ScanStatus.arrived).length;
    return [
      if (waiting > 0) waiting == 1 ? '1 to come' : '$waiting to come',
      if (here > 0) here == 1 ? '1 waiting here' : '$here waiting here',
      if (d.toSign > 0) d.toSign == 1 ? '1 to report' : '${d.toSign} to report',
      if (d.formFToFile > 0) d.formFToFile == 1 ? '1 Form F to file' : '${d.formFToFile} Form F to file',
    ].join(' · ');
  }

  static String onDuty(List<String> r) =>
      r.isEmpty ? 'No radiologist in the team yet: nothing can be reported' : 'Reporting: Dr ${r.join(', Dr ')}';
  static String roomHours(ScanDayRoom r) => r.open ? '${r.opens}–${r.closes}' : 'Closed this day';
  static String slotsLeft(int n) => n == 0 ? 'Every slot taken' : (n == 1 ? '1 slot free' : '$n slots free');
  static String row(ScanRow b) =>
      [BookCopy.time(b.startsAt), b.name, if (b.pregnant) 'Form F ${formF(b.formF)}'].join(' · ');
  static String formF(FormFState? f) => switch (f) {
    FormFState.filed => 'filed',
    FormFState.signed => 'signed',
    _ => 'ready',
  };
  static String state(ScanStatus s) => switch (s) {
    ScanStatus.booked => 'Booked',
    ScanStatus.arrived => 'Here',
    ScanStatus.scanned => 'Scanned',
    ScanStatus.signed => 'Signed',
    ScanStatus.missed => 'Didn’t come',
    ScanStatus.cancelled => 'Cancelled',
  };
  static Tone tone(ScanStatus s) => switch (s) {
    ScanStatus.arrived => Tone.now,
    ScanStatus.scanned => Tone.waiting,
    ScanStatus.signed => Tone.done,
    ScanStatus.missed || ScanStatus.cancelled => Tone.info,
    _ => Tone.info,
  };
  static const nothing = 'Nothing waits for you';
  static const nothingLine = 'Scans booked from patients’ prescriptions come here, room by room.';
  static const empty = 'No scans booked yet';
  static const emptyLine = 'Patients book your studies from their doctor’s prescription, in a slot you keep free.';
  static String hereCard(String who) => '$who is here';
  static String hereLine(ScanRow b) => '${b.name} · ${BookCopy.time(b.startsAt)}';
  static const openIt = 'Open it';
  static String reportCard(String who) => 'To report: $who';
  static String reportLine(ScanRow b) =>
      b.reported ? 'Written, waiting for the signature' : 'Scanned, nothing written yet';
  static const writeIt = 'Write the report';
  static const signIt = 'Sign it';
  static String fileCard(int n) => n == 1 ? '1 Form F to file' : '$n Form F to file';
  static const fileLine = 'Signed. File it the way your state asks, then type its reference here.';
  static const seeReports = 'See reports';
  static const setup = 'Rooms and studies';
  static const setupLine = 'Each machine’s hours, and your studies in your own words';
  static const reports = 'Reports';
  static const reportsLine = 'Written, signed and delivered';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your centre.';
  static const notInOrg = 'You’re not in a scan centre’s team yet.';
  static String dayChip(DateTime d, DateTime now) => BookCopy.day(d.add(const Duration(hours: 1)), now);

  // one scan
  static String fromDoctor(String? d) => d == null ? 'From their doctor' : 'From Dr $d';
  static const theirWords = 'In the doctor’s words';
  static const prep = 'Preparation';
  static const arrived = 'They’re here';
  static const scanned = 'Scan done';
  static const missed = 'Didn’t come';
  static const missedAsk = 'Mark it as didn’t come?';
  static const missedLine = 'Only once their time has come. Form F not yet signed goes with it.';
  static const formFRow = 'PCPNDT Form F';
  static String formFLine(FormFState? f) => switch (f) {
    FormFState.filed => 'Signed and filed',
    FormFState.signed => 'Signed, to file with the state',
    _ => 'Filled in ahead from the booking, to complete and sign',
  };
  static const pregnancy = 'An ultrasound during a pregnancy';
  static const pregnancyLine = 'She declared she doesn’t want to know the baby’s sex. Nothing here may tell it.';
  static const findings = 'Findings';
  static const impression = 'Impression';
  static const viewer = 'Viewer link (your archive)';
  static const viewerHint = 'https://';
  static const uid = 'Study UID (optional)';
  static const saveReport = 'Save the report';
  static const write = 'Write the report';
  static const change = 'Change it';
  static const sign = 'Sign the report';
  static const signAsk = 'Sign this report?';
  static String signLine(String? who) =>
      'It goes to the doctor who asked for it at once, and to the patient with the doctor’s note, or 24 hours after '
      'signing.${who == null ? '' : ' Signed as Dr $who.'}';
  static const signYes = 'Sign it';
  static const notNow = 'Not now';
  static const onlyRadiologist = 'Only the radiologist writes and signs. Others see that it’s ready.';
  static const noRadiologist = 'Only the radiologist signs: a verified doctor in your team.';
  static const steps = 'How it went';
  static String step(String what, DateTime t, DateTime now) => '$what ${BookCopy.when(t, now)}';
  static const sexNote = 'Nothing about the baby’s sex, by law. Words that would tell it are refused.';

  // Form F
  static const formFTitle = 'Form F';
  static const formFLead = 'Filled in ahead from the booking. Complete it after the scan; the radiologist signs.';
  static const noSexField = 'There is no field for the baby’s sex, anywhere. The law forbids recording it.';
  static const woman = 'The woman';
  static const age = 'Her age';
  static const referrer = 'Referred by';
  static const indication = 'Why the scan is done';
  static const weeks = 'Weeks of pregnancy';
  static const result = 'What the scan showed';
  static String declared(DateTime t, DateTime now) => 'Her declaration: ${BookCopy.when(t, now)}';
  static const save = 'Save Form F';
  static const signForm = 'Sign Form F';
  static const signFormAsk = 'Sign Form F?';
  static const signFormLine = 'Once signed it can’t change. The report can be signed after it.';
  static const fileTitle = 'Filed with the state';
  static const fileRef = 'The state’s reference, as printed';
  static const fileIt = 'Mark it filed';
  static String filed(String ref, DateTime t, DateTime now) => 'Filed ${BookCopy.when(t, now)} · $ref';
  static String signed(String who, DateTime t, DateTime now) => 'Signed by Dr $who, ${BookCopy.when(t, now)}';
  static const keeps = 'It stays with your centre, as the law asks, even when her account goes.';
  static const saved = 'Saved';
  static const save2 = 'Save';

  // reports
  static const toSign = 'To report and sign';
  static const signedToday = 'Signed';
  static const noReports = 'No reports yet';
  static const noReportsLine = 'Scans come here once they’re done, to report and sign.';
  static const delivered = 'Delivered';
  static String deliveredLine(ScanBooking b) => b.noted
      ? 'The doctor added a note: the patient has it'
      : 'With the doctor; the patient has it 24 hours after signing, or with the doctor’s note';
  static const images = 'Images';
  static const openViewer = 'Open the images';
  static const imagesStay = 'Images stay in your own archive. ApneDoctors keeps the link, never the images.';
  static const noViewer = 'No viewer link added';
  static String signedBy(ScanBooking b) => ['Dr ${b.signer ?? ''}', ?b.signerRegistration].join(' · ');

  // setup
  static const rooms = 'Rooms';
  static const studies = 'Studies';
  static const addRoom = 'Add a room';
  static const addStudy = 'Add a study';
  static const roomName = 'Its name';
  static const opens = 'Opens';
  static const closes = 'Closes';
  static const studyName = 'Its name, as you print it';
  static const also = 'Other names doctors write (comma between)';
  static const minutes = 'Minutes a scan takes';
  static const price = 'Price (₹)';
  static const prepHint = 'What the patient does before (optional)';
  static const kind = 'Kind';
  static const days = 'Days';
  static const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static String studyLine(ScanStudy t) =>
      [t.kind.label, rupees(t.pricePaise), '${t.minutes} min', if (t.also.isNotEmpty) t.also.join(', ')].join(' · ');
  static String roomLine(ScanRoom r) {
    final d = r.days.length == 7 ? 'Every day' : [for (final i in r.days) dayNames[i - 1]].join(' ');
    return [r.kind.label, '$d ${r.opens}–${r.closes}'].join(' · ');
  }

  static const matchNote = 'A doctor’s word matches only your study’s name or its other names. Nothing is guessed.';
  static const onlyEdit = 'Only the owner or the radiologist changes these.';

  static String refusal(String? w) => switch (w) {
    'too_late' => 'This has already moved on.',
    'not_arrived' => 'Mark them here first.',
    'too_early' => 'Their time hasn’t come yet.',
    'no_form_f' => 'This scan has no Form F.',
    'already_signed' => 'This is already signed.',
    'not_scanned' => 'The scan isn’t done yet.',
    'form_f_incomplete' => 'Fill in her age, the weeks and the result first.',
    'form_f_first' => 'Sign Form F first. The law asks for it before the report.',
    'report_missing' => 'Write the findings first.',
    'sex_words' => 'Take out any word about the baby’s sex. The law forbids recording it.',
    'not_signed' => 'Form F is signed first.',
    'field_invalid:findings' => 'Write the findings, up to 4,000 letters.',
    'field_invalid:impression' => 'The impression is 2 to 1,000 letters.',
    'field_invalid:viewer_url' => 'The viewer link starts with https://.',
    'field_invalid:study_uid' => 'The study UID is numbers and dots, as your archive shows it.',
    'field_invalid:weeks' => 'Weeks of pregnancy are 4 to 42.',
    'field_invalid:age' => 'Her age is 10 to 60.',
    'field_invalid:indication' => 'Write why the scan is done.',
    'field_invalid:result' => 'Write what the scan showed, up to 1,000 letters.',
    'field_invalid:ref' => 'Type the state’s reference as printed.',
    'field_invalid:name' => 'Give it a name.',
    'field_invalid:days' => 'Pick at least one day.',
    'field_invalid:hours' => 'It closes after it opens.',
    'field_invalid:minutes' => 'A scan takes 5 to 120 minutes.',
    'field_invalid:price' => 'Type the price in rupees.',
    'room_exists' => 'You have a room with that name.',
    'study_exists' => 'You have a study with that name.',
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'off' => 'Scans switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// The scan centre open in the real app, or Clearview Imaging in memory (the atlas): signed in as [role], [scan] open.
LivePartners scanOf(BuildContext context, {TeamRole role = TeamRole.owner, String? scan}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
    org: 'o-scan',
    imaging: MemoryImagingService.sample(role: role),
  )..scanOpen = scan;
}

/// Reads what a centre screen needs once it opens and again every 20 s; keeps the last good read (cache-first).
mixin ScanRead<T extends StatefulWidget> on State<T> {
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
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.imaging))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.imaging)) {
          ps.org = list.where((o) => o.kind == ProKind.imaging).firstOrNull?.id ?? ps.org;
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
        'not_your_part' => ScanWords.notYours,
        'not_in_org' => ScanWords.notInOrg,
        'off' => ScanWords.refusal('off'),
        _ => ScanWords.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org' && refusal != 'off') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: ScanWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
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
Future<bool> scanAsk(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: ScanWords.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ==
    true;

// ------------------------------------------------------------------------------------------------------------------ I1

/// I1: every machine, every slot. The day room by room (each with its hours and the scans in it, in time order), the
/// radiologist reporting, and what waits for this person's part leading the stack: someone here to scan, a scan to
/// report or sign, a signed Form F to file.
class ScanDayPage extends StatefulWidget {
  const ScanDayPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<ScanDayPage> createState() => _ScanDayPageState();
}

class _ScanDayPageState extends State<ScanDayPage> with ScanRead {
  bool _started = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, role: widget.sampleRole));
  }

  DateTime get _day => ps.scanDay ?? istDay(clock.now());

  @override
  Future<String?> load(String org) async {
    final r = await ps.imaging.day(org, _day);
    if (r.value case final got?) {
      ps.scanDays['$org/${_day.toIso8601String()}'] = got;
      return null;
    }
    return r.word;
  }

  void _open(String id, String scan) {
    ps.scanOpen = scan;
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final now = clock.now();
    final org = ps.org;
    final today = istDay(now);
    final d = org == null ? null : ps.scanDays['$org/${_day.toIso8601String()}'];
    final all = d?.all ?? const <ScanRow>[];
    final reads = d?.role == TeamRole.owner || d?.role == TeamRole.radiologist;
    final here = all.where((b) => b.status == ScanStatus.arrived).toList();
    final toReport = all.where((b) => b.status == ScanStatus.scanned).toList();
    final cards = d == null
        ? const <Widget>[]
        : [
            for (final b in here.take(2))
              _card(
                ScanWords.pill,
                p.palette,
                ScanWords.hereCard(b.forName),
                ScanWords.hereLine(b),
                ScanWords.openIt,
                () {
                  _open('I-booking', b.id);
                },
              ),
            if (reads)
              for (final b in toReport.take(2))
                _card(
                  ScanWords.reports,
                  p.palette,
                  ScanWords.reportCard(b.forName),
                  ScanWords.reportLine(b),
                  b.reported ? ScanWords.signIt : ScanWords.writeIt,
                  () => _open('I-booking', b.id),
                ),
            if (d.formFToFile > 0 && d.role != TeamRole.technician)
              _card(
                ScanWords.formFRow,
                RolePalette(fill: p.colors.warning, deep: p.colors.warningDeep, print: p.colors.warningDeep),
                ScanWords.fileCard(d.formFToFile),
                ScanWords.fileLine,
                ScanWords.seeReports,
                () => to(context, 'I3'),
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
          KindPill(label: ProKind.imaging.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: ScanWords.day,
      rolling: d == null || ScanWords.counts(d).isEmpty
          ? null
          : Text(ScanWords.counts(d), style: PorcelainText.body.copyWith(color: p.colors.muted)),
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : d == null
          ? notRead()
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: ScanWords.pill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(all.isEmpty ? ScanWords.empty : ScanWords.nothing),
                Txt.sub(all.isEmpty ? ScanWords.emptyLine : ScanWords.nothingLine, muted: true),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (failed && d != null) const Txt.sub(ScanWords.cantRead, muted: true),
        Wrapped([
          for (var i = 0; i < 7; i++)
            PzChip(
              ScanWords.dayChip(today.add(Duration(days: i)), now),
              on: today.add(Duration(days: i)) == _day,
              kind: PorcelainKind.visit,
              onTap: () {
                setState(() => ps.scanDay = today.add(Duration(days: i)));
                unawaited(read());
              },
            ),
        ]),
        if (d != null) Txt.caption(ScanWords.onDuty(d.radiologists)),
        if (d != null)
          for (final r in d.rooms)
            Section(
              r.name,
              child: Stacked([
                Txt.label('${r.kind.label} · ${ScanWords.roomHours(r)}', muted: true),
                if (r.bookings.isNotEmpty)
                  ListCard(
                    children: [
                      for (final b in r.bookings)
                        ListRow(
                          title: b.forName,
                          subtitle: ScanWords.row(b),
                          leading: const PartnerCircle(RisoGlyph.camera),
                          below: StatePill(ScanWords.state(b.status), tone: ScanWords.tone(b.status)),
                          onTap: () => _open('I-booking', b.id),
                        ),
                    ],
                  ),
              ], gap: 8),
            ),
        if (d != null)
          Section(
            ScanWords.pill,
            child: ListCard(
              children: [
                ListRow(
                  title: ScanWords.reports,
                  subtitle: ScanWords.reportsLine,
                  leading: const PartnerCircle(RisoGlyph.records),
                  onTap: () => to(context, 'I3'),
                ),
                ListRow(
                  title: ScanWords.setup,
                  subtitle: ScanWords.setupLine,
                  leading: const PartnerCircle(RisoGlyph.calendar),
                  onTap: () => to(context, 'I-setup'),
                ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.imaging, 1),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ I-booking

/// One scan: who, which study in the doctor's words, the room and time, the preparation; they're here, the scan done,
/// didn't come; Form F for an ultrasound in pregnancy; the report written and signed by the radiologist, never seen by
/// the counter or the room.
class ScanBookingPage extends StatefulWidget {
  const ScanBookingPage({super.key, this.sampleScan, this.sampleRole = TeamRole.owner});
  final String? sampleScan;
  final TeamRole sampleRole;

  @override
  State<ScanBookingPage> createState() => _ScanBookingPageState();
}

class _ScanBookingPageState extends State<ScanBookingPage> with ScanRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, role: widget.sampleRole, scan: widget.sampleScan), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.scanOpen;
    if (id == null) return 'not_found';
    final r = await ps.imaging.booking(id);
    if (r.value case final got?) {
      ps.scanPages[id] = got;
      return null;
    }
    return r.word;
  }

  ScanBooking? get _b => ps.scanOpen == null ? null : ps.scanPages[ps.scanOpen];

  Future<void> _step(String step) async {
    final b = _b;
    if (b == null || _busy) return;
    if (step == 'missed' && !await scanAsk(context, ScanWords.missedAsk, ScanWords.missedLine, ScanWords.missed)) {
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.imaging.step(b.id, step);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = ScanWords.refusal(r.word);
    });
    await read();
  }

  Future<void> _write(ScanBooking b) async {
    var said = '';
    final saved = await showPorcelainSheet<bool>(
      context,
      title: ScanWords.write,
      builder: (c) => LabFields(
        initial: {'f': b.findings, 'i': b.impression, 'u': b.viewerUrl, 'id': b.studyUid},
        builder: (c, f, set) => Stacked([
          if (b.row.pregnant) const Txt.caption(ScanWords.sexNote),
          const Txt.label(ScanWords.findings),
          PzInput(controller: f['f']!, lines: 5),
          const Txt.label(ScanWords.impression),
          PzInput(controller: f['i']!, lines: 2),
          const Txt.label(ScanWords.viewer),
          PzInput(controller: f['u']!, hint: ScanWords.viewerHint, keyboardType: TextInputType.url),
          const Txt.label(ScanWords.uid),
          PzInput(controller: f['id']!),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: ScanWords.saveReport,
            expand: true,
            onPressed: () async {
              final fi = f['f']!.text, im = f['i']!.text.trim(), u = f['u']!.text.trim(), id = f['id']!.text.trim();
              if (b.row.pregnant && (tellsSex(fi) || tellsSex(im))) {
                set(() => said = ScanWords.refusal('sex_words'));
                return;
              }
              final r = await ps.imaging.saveReport(
                b.id,
                fi,
                im.isEmpty ? null : im,
                u.isEmpty ? null : u,
                id.isEmpty ? null : id,
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = ScanWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (saved == true && mounted) await read();
  }

  Future<void> _sign(ScanBooking b) async {
    if (!await scanAsk(context, ScanWords.signAsk, ScanWords.signLine(null), ScanWords.signYes)) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.imaging.sign(b.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = ScanWords.refusal(r.word);
    });
    await read();
    if (r.ok && mounted) to(context, 'I3-one');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final b = _b;
    if (b == null) {
      return DetailScaffold(
        title: ScanWords.pill,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final reads = b.role == TeamRole.owner || b.role == TeamRole.radiologist;
    final signs = b.maySign;
    final room = b.role != TeamRole.counter;
    final s = b.status;
    final Widget? action = switch (s) {
      ScanStatus.booked => dock(ScanWords.arrived, () => unawaited(_step('arrived')), busy: _busy),
      ScanStatus.arrived when room => dock(ScanWords.scanned, () => unawaited(_step('scanned')), busy: _busy),
      ScanStatus.scanned when reads && b.findings == null => dock(ScanWords.write, () => unawaited(_write(b))),
      ScanStatus.scanned when signs && b.findings != null => dock(
        ScanWords.sign,
        () => unawaited(_sign(b)),
        busy: _busy,
      ),
      _ => null,
    };
    return DetailScaffold(
      title: b.row.forName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        KindPill(label: ScanWords.state(s), palette: p.palette),
        Txt.title(b.row.name),
        Txt.sub(
          [
            ScanWords.dayChip(istDay(b.row.startsAt), now),
            BookCopy.time(b.row.startsAt),
            ?b.room,
            ScanWords.fromDoctor(b.doctor),
          ].join(' · '),
          muted: true,
        ),
      ], gap: 6),
      sections: [
        Section(ScanWords.theirWords, child: PorcelainCard(child: Txt.sub(b.row.written))),
        if (b.prep case final prep?) Section(ScanWords.prep, child: PorcelainCard(child: Txt.sub(prep))),
        if (b.row.pregnant)
          Section(
            ScanWords.pregnancy,
            child: Stacked([
              const Txt.sub(ScanWords.pregnancyLine, muted: true),
              ListCard(
                children: [
                  ListRow(
                    title: ScanWords.formFRow,
                    subtitle: ScanWords.formFLine(b.row.formF),
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: () => to(context, 'I2'),
                  ),
                ],
              ),
            ], gap: 8),
          ),
        if (reads && b.findings != null)
          Section(
            ScanWords.findings,
            child: PorcelainCard(
              child: Stacked([
                Txt.sub(b.findings!),
                if (b.impression case final im?) ...[const Txt.label(ScanWords.impression), Txt.sub(im)],
                if (s == ScanStatus.scanned)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CapsuleButton(
                      label: ScanWords.change,
                      tone: CapsuleTone.white,
                      onPressed: () => unawaited(_write(b)),
                    ),
                  ),
              ], gap: 8),
            ),
          ),
        if (s == ScanStatus.scanned && !reads) const Txt.caption(ScanWords.onlyRadiologist),
        if (s == ScanStatus.scanned && reads && !b.maySign) const Txt.caption(ScanWords.noRadiologist),
        if (s == ScanStatus.signed)
          ListCard(
            children: [
              ListRow(
                title: ScanWords.delivered,
                subtitle: ScanWords.deliveredLine(b),
                leading: const PartnerCircle(RisoGlyph.check),
                onTap: () => to(context, 'I3-one'),
              ),
            ],
          ),
        Section(
          ScanWords.steps,
          child: Stacked([
            if (b.arrivedAt case final t?) Txt.sub(ScanWords.step('Here', t, now), muted: true),
            if (b.scannedAt case final t?) Txt.sub(ScanWords.step('Scanned', t, now), muted: true),
            if (b.reportedAt case final t?) Txt.sub(ScanWords.step('Report written', t, now), muted: true),
            if (b.signedAt case final t?) Txt.sub(ScanWords.step('Signed', t, now), muted: true),
            if (b.arrivedAt == null) Txt.sub(ScanWords.step('Booked for', b.row.startsAt, now), muted: true),
          ], gap: 4),
        ),
        if (s == ScanStatus.booked && !b.row.startsAt.isAfter(now))
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: ScanWords.missed,
              tone: CapsuleTone.white,
              onPressed: () => unawaited(_step('missed')),
            ),
          ),
        // last, just above the docked button the person tapped
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------------ I2

/// I2: PCPNDT Form F, filled in ahead from the booking (her name, her age where the booking knows it, who referred her,
/// why, the day and her declaration), completed after the scan (the weeks and what the scan showed), signed by the
/// radiologist before the report, then filed with the state by its reference. There is no field for the baby's sex.
class FormFPage extends StatefulWidget {
  const FormFPage({super.key, this.sampleScan, this.sampleRole = TeamRole.owner});
  final String? sampleScan;
  final TeamRole sampleRole;

  @override
  State<FormFPage> createState() => _FormFPageState();
}

class _FormFPageState extends State<FormFPage> with ScanRead {
  bool _started = false;
  bool _busy = false;
  String? _said;
  final _age = TextEditingController();
  final _ind = TextEditingController();
  final _weeks = TextEditingController();
  final _result = TextEditingController();
  final _ref = TextEditingController();
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, role: widget.sampleRole, scan: widget.sampleScan), repeat: false);
  }

  @override
  void dispose() {
    for (final c in [_age, _ind, _weeks, _result, _ref]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.scanOpen;
    if (id == null) return 'not_found';
    final r = await ps.imaging.formF(id);
    if (r.value case final got?) {
      ps.scanForms[id] = got;
      final b = await ps.imaging.booking(id);
      if (b.value case final page?) ps.scanPages[id] = page;
      if (!_filled) {
        _filled = true;
        _age.text = got.age?.toString() ?? '';
        _ind.text = got.indication;
        _weeks.text = got.weeks?.toString() ?? '';
        _result.text = got.result ?? '';
      }
      return null;
    }
    return r.word;
  }

  FormF? get _f => ps.scanOpen == null ? null : ps.scanForms[ps.scanOpen];

  Future<bool> _save() async {
    final id = ps.scanOpen;
    if (id == null) return false;
    if (tellsSex(_ind.text) || tellsSex(_result.text)) {
      setState(() => _said = ScanWords.refusal('sex_words'));
      return false;
    }
    final r = await ps.imaging.saveFormF(
      id,
      indication: _ind.text,
      weeks: int.tryParse(_weeks.text.trim()),
      age: int.tryParse(_age.text.trim()),
      result: _result.text.trim().isEmpty ? null : _result.text,
    );
    if (!mounted) return false;
    setState(() => _said = r.ok ? ScanWords.saved : ScanWords.refusal(r.word));
    return r.ok;
  }

  Future<void> _run(Future<void> Function() body) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    await body();
    if (!mounted) return;
    setState(() => _busy = false);
    await read();
  }

  Future<void> _sign() => _run(() async {
    if (!await _save() || !mounted) return;
    if (!await scanAsk(context, ScanWords.signFormAsk, ScanWords.signFormLine, ScanWords.signForm)) return;
    final r = await ps.imaging.signFormF(ps.scanOpen!);
    if (!mounted) return;
    setState(() => _said = r.ok ? null : ScanWords.refusal(r.word));
  });

  Future<void> _file() => _run(() async {
    final r = await ps.imaging.filedFormF(ps.scanOpen!, _ref.text);
    if (!mounted) return;
    setState(() => _said = r.ok ? null : ScanWords.refusal(r.word));
  });

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final f = _f;
    if (f == null) {
      return DetailScaffold(
        title: ScanWords.formFTitle,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final signed = f.signedAt != null;
    final role = ps.scanPages[ps.scanOpen]?.role;
    final mayFill = !signed && role != TeamRole.counter;
    return DetailScaffold(
      title: ScanWords.formFTitle,
      onBack: () => back(context),
      action: !signed && f.maySign
          ? dock2(
              ScanWords.signForm,
              () => unawaited(_sign()),
              ScanWords.save,
              () => unawaited(
                _run(() async {
                  await _save();
                }),
              ),
            )
          : mayFill
          ? dock(ScanWords.save, () => unawaited(_run(() async => await _save())), busy: _busy)
          : signed && f.filedAt == null && role != TeamRole.technician
          ? dock(ScanWords.fileIt, () => unawaited(_file()), busy: _busy)
          : null,
      hero: Stacked([
        KindPill(label: 'PCPNDT', palette: Porcelain.of(context).palette),
        Txt.title(f.woman),
        Txt.sub(ScanWords.declared(f.declaredAt, now), muted: true),
      ], gap: 6),
      sections: [
        const Txt.sub(ScanWords.formFLead, muted: true),
        PorcelainCard(child: Txt.sub(ScanWords.noSexField, color: c.ink)),
        Section(ScanWords.referrer, child: Txt.sub(['Dr ${f.referrer}', ?f.referrerRegistration].join(' · '))),
        if (mayFill) ...[
          const Txt.label(ScanWords.age),
          PzInput(controller: _age, keyboardType: TextInputType.number),
          const Txt.label(ScanWords.indication),
          PzInput(controller: _ind, lines: 2),
          const Txt.label(ScanWords.weeks),
          PzInput(controller: _weeks, keyboardType: TextInputType.number),
          const Txt.label(ScanWords.result),
          PzInput(controller: _result, lines: 3),
        ] else
          PorcelainCard(
            child: Stacked([
              Line2(ScanWords.age, f.age?.toString() ?? '—'),
              Line2(ScanWords.weeks, f.weeks?.toString() ?? '—'),
              const Txt.label(ScanWords.indication),
              Txt.sub(f.indication),
              const Txt.label(ScanWords.result),
              Txt.sub(f.result ?? '—'),
            ], gap: 6),
          ),
        if (signed) Txt.sub(ScanWords.signed(f.signer ?? '', f.signedAt!, now), muted: true),
        if (signed && f.filedAt == null && role != TeamRole.technician) ...[
          const Txt.label(ScanWords.fileRef),
          PzInput(controller: _ref),
        ],
        if (f.filedAt case final t?) Txt.sub(ScanWords.filed(f.filedRef ?? '', t, now), muted: true),
        const Txt.caption(ScanWords.keeps),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------------ I3

/// I3: reports. Scans to report and sign first (oldest first), then what was signed; each delivered like the lab's:
/// to the doctor who asked for it at once, to the patient with the doctor's note or 24 hours after signing.
class ScanReportsPage extends StatefulWidget {
  const ScanReportsPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<ScanReportsPage> createState() => _ScanReportsPageState();
}

class _ScanReportsPageState extends State<ScanReportsPage> with ScanRead {
  bool _started = false;
  final _days = <ScanDay>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final today = istDay(clock.now());
    final got = <ScanDay>[];
    for (var i = 0; i < 2; i++) {
      final r = await ps.imaging.day(org, today.subtract(Duration(days: i)));
      if (r.value case final d?) {
        got.add(d);
        ps.scanDays['$org/${d.day.toIso8601String()}'] = d;
      } else if (i == 0) {
        return r.word;
      }
    }
    _days
      ..clear()
      ..addAll(got);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final now = clock.now();
    final rows = [for (final d in _days) ...d.all];
    final toSign = rows.where((b) => b.status == ScanStatus.scanned).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final signed = rows.where((b) => b.status == ScanStatus.signed).toList()
      ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    void open(String id, ScanRow b) {
      ps.scanOpen = b.id;
      to(context, id);
    }

    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          KindPill(label: ProKind.imaging.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: ScanWords.reports,
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 120))
          : _days.isEmpty
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: ScanWords.reports, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(
                  toSign.isEmpty ? (signed.isEmpty ? ScanWords.noReports : ScanWords.nothing) : ScanWords.toSign,
                ),
                Txt.sub(
                  toSign.isEmpty
                      ? ScanWords.noReportsLine
                      : toSign.map((b) => '${b.forName} · ${ScanWords.reportLine(b)}').take(2).join('\n'),
                  muted: true,
                ),
              ],
            ),
      sections: [
        if (failed && _days.isNotEmpty) const Txt.sub(ScanWords.cantRead, muted: true),
        if (toSign.isNotEmpty)
          Section(
            ScanWords.toSign,
            child: ListCard(
              children: [
                for (final b in toSign)
                  ListRow(
                    title: b.forName,
                    subtitle: '${b.name} · ${ScanWords.reportLine(b)}',
                    leading: const PartnerCircle(RisoGlyph.camera),
                    onTap: () => open('I-booking', b),
                  ),
              ],
            ),
          ),
        if (signed.isNotEmpty)
          Section(
            ScanWords.signedToday,
            child: ListCard(
              children: [
                for (final b in signed)
                  ListRow(
                    title: b.forName,
                    subtitle: [
                      b.name,
                      ScanWords.dayChip(istDay(b.startsAt), now),
                      if (b.pregnant) 'Form F ${ScanWords.formF(b.formF)}',
                    ].join(' · '),
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: () => open(b.pregnant && b.formF == FormFState.signed ? 'I2' : 'I3-one', b),
                  ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.imaging, 2),
    );
  }
}

/// I3's one report, as signed: the study in the doctor's words, the findings and impression exactly as the radiologist
/// wrote them, who signed with their registration, where it went, and the images in the centre's own viewer.
class ScanReportPage extends StatefulWidget {
  const ScanReportPage({super.key, this.sampleScan});
  final String? sampleScan;

  @override
  State<ScanReportPage> createState() => _ScanReportPageState();
}

class _ScanReportPageState extends State<ScanReportPage> with ScanRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, scan: widget.sampleScan), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.scanOpen;
    if (id == null) return 'not_found';
    final r = await ps.imaging.booking(id);
    if (r.value case final got?) {
      ps.scanPages[id] = got;
      return null;
    }
    return r.word;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final now = clock.now();
    final b = ps.scanOpen == null ? null : ps.scanPages[ps.scanOpen];
    if (b == null) {
      return DetailScaffold(
        title: ScanWords.reports,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    return DetailScaffold(
      title: b.row.forName,
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: ScanWords.state(b.status), palette: p.palette),
        Txt.title(b.row.name),
        Txt.sub(
          [ScanWords.fromDoctor(b.doctor), if (b.signedAt case final t?) BookCopy.when(t, now)].join(' · '),
          muted: true,
        ),
      ], gap: 6),
      sections: [
        Section(ScanWords.theirWords, child: PorcelainCard(child: Txt.sub(b.row.written))),
        if (b.findings case final fi?)
          Section(
            ScanWords.findings,
            child: PorcelainCard(
              child: Stacked([
                Txt.sub(fi),
                if (b.impression case final im?) ...[const Txt.label(ScanWords.impression), Txt.sub(im)],
                if (b.signer != null) Txt.caption(ScanWords.signedBy(b)),
              ], gap: 8),
            ),
          )
        else
          const Txt.sub(ScanWords.onlyRadiologist, muted: true),
        Section(
          ScanWords.images,
          child: Stacked([
            if (b.viewerUrl case final u?)
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(
                  label: ScanWords.openViewer,
                  tone: CapsuleTone.white,
                  icon: RisoGlyph.camera,
                  onPressed: () => unawaited(launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)),
                ),
              )
            else
              const Txt.sub(ScanWords.noViewer, muted: true),
            const Txt.caption(ScanWords.imagesStay),
          ], gap: 8),
        ),
        if (b.status == ScanStatus.signed)
          Section(ScanWords.delivered, child: Txt.sub(ScanWords.deliveredLine(b), muted: true)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- I-setup

/// The centre's rooms (each machine's kind, days and hours) and studies (its own names and the other names doctors
/// write, minutes, price, preparation). Only the owner or the radiologist changes them.
class ScanSetupPage extends StatefulWidget {
  const ScanSetupPage({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<ScanSetupPage> createState() => _ScanSetupPageState();
}

class _ScanSetupPageState extends State<ScanSetupPage> with ScanRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(scanOf(context, role: widget.sampleRole), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.imaging.setup(org);
    if (r.value case final got?) {
      ps.scanSetups[org] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _room([ScanRoom? r]) async {
    var kind = r?.kind ?? ScanKind.ultrasound;
    final days = {
      ...?r?.days,
      if (r == null) ...[1, 2, 3, 4, 5, 6],
    };
    var said = '';
    final saved = await showPorcelainSheet<bool>(
      context,
      title: r == null ? ScanWords.addRoom : r.name,
      builder: (c) => LabFields(
        initial: {'name': r?.name, 'opens': r?.opens ?? '08:00', 'closes': r?.closes ?? '20:00'},
        builder: (c, f, set) => Stacked([
          const Txt.label(ScanWords.kind),
          Wrapped([
            for (final k in ScanKind.values)
              PzChip(k.label, on: kind == k, kind: PorcelainKind.visit, onTap: () => set(() => kind = k)),
          ]),
          const Txt.label(ScanWords.roomName),
          PzInput(controller: f['name']!),
          const Txt.label(ScanWords.days),
          Wrapped([
            for (var i = 1; i <= 7; i++)
              PzChip(
                ScanWords.dayNames[i - 1],
                on: days.contains(i),
                kind: PorcelainKind.visit,
                onTap: () => set(() => days.contains(i) ? days.remove(i) : days.add(i)),
              ),
          ]),
          const Txt.label(ScanWords.opens),
          PzInput(controller: f['opens']!, keyboardType: TextInputType.datetime),
          const Txt.label(ScanWords.closes),
          PzInput(controller: f['closes']!, keyboardType: TextInputType.datetime),
          if (said.isNotEmpty) Txt.sub(said, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: ScanWords.save2,
            expand: true,
            onPressed: () async {
              final got = await ps.imaging.saveRoom(
                ps.org!,
                r?.id,
                ScanRoom(
                  id: r?.id ?? '',
                  kind: kind,
                  name: f['name']!.text,
                  days: days.toList()..sort(),
                  opens: f['opens']!.text.trim(),
                  closes: f['closes']!.text.trim(),
                ),
              );
              if (!c.mounted) return;
              if (got.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = ScanWords.refusal(got.word));
              }
            },
          ),
        ]),
      ),
    );
    if (saved == true && mounted) await read();
  }

  Future<void> _study([ScanStudy? t]) async {
    var kind = t?.kind ?? ScanKind.ultrasound;
    var said = '';
    final saved = await showPorcelainSheet<bool>(
      context,
      title: t == null ? ScanWords.addStudy : t.name,
      builder: (c) => LabFields(
        initial: {
          'name': t?.name,
          'also': t?.also.join(', '),
          'min': '${t?.minutes ?? 20}',
          'price': t == null ? '' : '${t.pricePaise ~/ 100}',
          'prep': t?.prep,
        },
        builder: (c, f, set) => Stacked([
          const Txt.label(ScanWords.kind),
          Wrapped([
            for (final k in ScanKind.values)
              PzChip(k.label, on: kind == k, kind: PorcelainKind.visit, onTap: () => set(() => kind = k)),
          ]),
          const Txt.label(ScanWords.studyName),
          PzInput(controller: f['name']!),
          const Txt.label(ScanWords.also),
          PzInput(controller: f['also']!),
          const Txt.label(ScanWords.minutes),
          PzInput(controller: f['min']!, keyboardType: TextInputType.number),
          const Txt.label(ScanWords.price),
          PzInput(controller: f['price']!, keyboardType: TextInputType.number),
          const Txt.label(ScanWords.prepHint),
          PzInput(controller: f['prep']!, lines: 2),
          if (said.isNotEmpty) Txt.sub(said, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: ScanWords.save2,
            expand: true,
            onPressed: () async {
              final rupee = int.tryParse(f['price']!.text.trim());
              final prep = f['prep']!.text.trim();
              final got = await ps.imaging.saveStudy(
                ps.org!,
                t?.id,
                ScanStudy(
                  id: t?.id ?? '',
                  kind: kind,
                  name: f['name']!.text,
                  also: [
                    for (final a in f['also']!.text.split(','))
                      if (a.trim().isNotEmpty) a.trim(),
                  ],
                  minutes: int.tryParse(f['min']!.text.trim()) ?? 0,
                  pricePaise: rupee == null ? -1 : rupee * 100,
                  prep: prep.isEmpty ? null : prep,
                  reportHours: t?.reportHours ?? 24,
                ),
              );
              if (!c.mounted) return;
              if (got.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = ScanWords.refusal(got.word));
              }
            },
          ),
        ]),
      ),
    );
    if (saved == true && mounted) await read();
  }

  @override
  Widget build(BuildContext context) {
    final org = ps.org;
    final s = org == null ? null : ps.scanSetups[org];
    if (s == null) {
      return DetailScaffold(
        title: ScanWords.setup,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final edit = s.mayEdit;
    return DetailScaffold(
      title: ScanWords.setup,
      onBack: () => back(context),
      sections: [
        Section(
          ScanWords.rooms,
          child: Stacked([
            ListCard(
              children: [
                for (final r in s.rooms)
                  ListRow(
                    title: r.name,
                    subtitle: ScanWords.roomLine(r),
                    leading: const PartnerCircle(RisoGlyph.camera),
                    onTap: edit ? () => unawaited(_room(r)) : null,
                    chevron: edit,
                  ),
              ],
            ),
            if (edit)
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(label: ScanWords.addRoom, tone: CapsuleTone.white, onPressed: () => _room()),
              ),
          ], gap: 8),
        ),
        Section(
          ScanWords.studies,
          child: Stacked([
            ListCard(
              children: [
                for (final t in s.studies)
                  ListRow(
                    title: t.name,
                    subtitle: ScanWords.studyLine(t),
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: edit ? () => unawaited(_study(t)) : null,
                    chevron: edit,
                  ),
              ],
            ),
            if (edit)
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(label: ScanWords.addStudy, tone: CapsuleTone.white, onPressed: () => _study()),
              ),
          ], gap: 8),
        ),
        const Txt.caption(ScanWords.matchNote),
        if (!edit) const Txt.caption(ScanWords.onlyEdit),
        if (failed) const Txt.sub(ScanWords.cantRead, muted: true),
      ],
    );
  }
}
