// The doctor's Inbox on the live lab service (plan "Pro": Inbox, "red flags on top with no draft"; deep 14 L5 and L6;
// look 6e). A critical value from a lab reaches the doctor who asked for the test first, as a red flag with no draft:
// she sees it and decides, and the lab's chain stops for everyone once she has. A signed report waits for her note
// before the patient sees it (or for 24 hours, the release rule). Her note is her own words; nothing is drafted for her.
// Patients' messages are here too (pro13_messages.dart); messages with doctors and partners are one row away.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/imaging.dart';
import '../../features/partners/imaging_memory.dart';
import '../../features/partners/lab.dart';
import '../../features/partners/lab_memory.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro13_messages.dart' show ProPatientMessages;
import 'pro2_the_day.dart' show ProTodayWords;
import 'pro_kit.dart';

/// The atlas's sample doctor for the lab inbox: Dr Asha Rao, who asked for Anil's and Sana's tests.
MemoryLabService _sampleLabs() => MemoryLabService.sample(doctorMe: true);

final List<ScreenEntry> proLabInboxScreens = [
  ScreenEntry('INBOX-labs', 'Inbox: a critical value and reports', (c) => const LiveProInbox(), part: _part),
  ScreenEntry('INBOX-report', 'A report in, with your note', (c) => const LiveProReport(), part: _part),
  ScreenEntry('INBOX-scan', 'A scan report in, with your note', (c) => const LiveProScanReport(), part: _part),
];

const _part = 'Pro · The day';

abstract final class ProLabWords {
  static const inbox = 'Inbox';
  static const flag = 'Critical value';
  static String flagTitle(LabCritical c) => c.forName;
  static String flagLine(LabCritical c) =>
      '${c.test ?? c.result.name} ${[c.result.value, ?c.result.unit].join(' ')}'
      '${c.result.flag == null ? '' : ', marked ${c.result.flag}'} · ${c.lab}';
  static const noDraft = 'A red flag has no draft. You decide what happens next.';
  static const seen = 'I’ve seen it';
  static const seenDone = 'Seen. The lab’s chain stops here.';
  static const criticals = 'Critical values';
  static const open = 'Open';
  static String criticalSub(LabCritical c, DateTime now) =>
      c.open ? '${flagLine(c)} · ${BookCopy.when(c.createdAt, now)}' : 'Seen ${BookCopy.when(c.ackedAt!, now)}';
  static const reports = 'Reports in';
  static String reportSub(LabReport r, DateTime now) => [
    r.lab,
    if (r.signedAt != null) BookCopy.when(r.signedAt!, now),
    if (r.note == null) 'Waiting for your note' else 'Your note sent',
  ].join(' · ');
  static const scans = 'Scan reports';
  static const scan = 'Scan report';
  static String scanSub(ScanReport r, DateTime now) => [
    r.name,
    r.centre,
    if (r.signedAt != null) BookCopy.when(r.signedAt!, now),
    if (r.note == null) 'Waiting for your note' else 'Your note sent',
  ].join(' · ');
  static String scanSigned(ScanReport r, DateTime now) => [
    r.signer == null ? 'Signed' : 'Signed by Dr ${r.signer}',
    if (r.signedAt != null) BookCopy.when(r.signedAt!, now),
  ].join(', ');
  static const asWritten = 'Exactly as the radiologist wrote it.';
  static const findings = 'Findings';
  static const impression = 'Impression';
  static const images = 'Open the images';
  static const imagesLine = 'In the centre’s own viewer; the images stay with the centre.';
  static const messages = 'Doctors and partners';
  static const messagesLine = 'Messages, groups and referrals';
  static const nothing = 'Nothing needs you';
  static const nothingLine = 'Critical values and reports from labs come here first.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notDoctor = 'Only verified doctors have this inbox.';

  // one report
  static const report = 'Report';
  static String signedBy(LabReport r, DateTime now) => [
    r.signer == null ? 'Signed' : 'Signed by ${r.signer}',
    if (r.signedAt != null) BookCopy.when(r.signedAt!, now),
  ].join(', ');
  static const copy = 'Values as the lab printed them, with the lab’s own ranges and marks.';
  static const yourNote = 'Your note to them';
  static const noteHint = 'In your own words: what it means for them and what to do next.';
  static const noteWaits =
      'They see the report with your note. Without one, it reaches them 24 hours after signing; until then they see '
      'that you’re looking at it.';
  static const send = 'Send my note';
  static String sent(DateTime at, DateTime now) => 'Sent ${BookCopy.when(at, now)}';
  static String refusal(String? w) => switch (w) {
    'field_invalid:note' => 'Write 2 to 600 letters.',
    'sex_words' => 'Take out any word about the baby’s sex. The law forbids recording it.',
    'not_signed' => 'The lab hasn’t signed it yet.',
    'not_your_part' => 'Only the doctor who asked for these tests writes the note.',
    'not_a_verified_doctor' => notDoctor,
    _ => 'That didn’t go through. Try again.',
  };
}

/// Reads the doctor's lab inbox once it opens and every 20 s; keeps the last good read.
mixin _InboxRead<T extends StatefulWidget> on State<T> {
  late LabService labs;
  late ImagingService imaging;
  LivePro? pro;
  List<LabCritical>? crit;
  List<LabReport>? reports;
  List<ScanReport>? scans;
  bool ready = false;
  bool failed = false;
  String? word;
  Timer? _tick;
  bool _reading = false;

  void start() {
    pro = LiveWorld.maybeOf(context)?.pro;
    labs = pro?.doctorLabs ?? _sampleLabs();
    imaging = pro?.doctorImaging ?? MemoryImagingService.sample(doctorMe: true);
    crit = pro?.criticalsKept;
    reports = pro?.reportsKept;
    scans = pro?.scanReportsKept;
    ready = crit != null;
    unawaited(read());
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    final c = await labs.myCriticals();
    final r = await labs.myReports();
    final sc = await imaging.myReports();
    _reading = false;
    if (!mounted) return;
    setState(() {
      ready = true;
      failed = !c.ok || !r.ok;
      word = c.word ?? r.word;
      // (pro?.x = got is null when there is no LivePro, as in the atlas: keep it in two steps)
      if (c.value case final got?) {
        crit = got;
        pro?.criticalsKept = got;
      }
      if (r.value case final got?) {
        reports = got;
        pro?.reportsKept = got;
      }
      if (sc.value case final got?) {
        scans = got;
        pro?.scanReportsKept = got;
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// The Inbox (Pro's bar): a critical value on top, red, with no draft; reports in, those waiting for her note first;
/// messages with doctors and partners one row away.
class LiveProInbox extends StatefulWidget {
  const LiveProInbox({super.key});

  @override
  State<LiveProInbox> createState() => _LiveProInboxState();
}

class _LiveProInboxState extends State<LiveProInbox> with _InboxRead {
  bool _started = false;
  int _page = 0;
  String? _busy;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    start();
  }

  Future<void> _seen(LabCritical x) async {
    if (_busy != null) return;
    setState(() {
      _busy = x.id;
      _said = null;
    });
    final r = await labs.seen(x.id);
    if (!mounted) return;
    if (r.ok) HapticFeedback.mediumImpact();
    await read();
    if (!mounted) return;
    setState(() {
      _busy = null;
      _said = r.ok ? ProLabWords.seenDone : ProLabWords.refusal(r.word);
    });
  }

  void _openReport(LabReport r) {
    if (pro != null) pro!.reportOpen = r.id;
    to(context, 'INBOX-report');
  }

  void _openScan(ScanReport r) {
    if (pro != null) pro!.scanReportOpen = r.id;
    to(context, 'INBOX-scan');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final open = [...?crit?.where((x) => x.open)];
    final shut = [...?crit?.where((x) => !x.open)];
    final rs = [...?reports]..sort((a, b) => (a.note == null ? 0 : 1).compareTo(b.note == null ? 0 : 1));
    final waiting = rs.where((r) => r.waitsForNote).toList();
    final ss = [...?scans]..sort((a, b) => (a.note == null ? 0 : 1).compareTo(b.note == null ? 0 : 1));
    final scanWaiting = ss.where((r) => r.waitsForNote).toList();
    final sos = RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos);
    final cards = [
      for (final x in open)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: ProLabWords.flag, palette: sos),
            const SizedBox(height: 8),
            Txt.title(ProLabWords.flagTitle(x)),
            Txt.sub(ProLabWords.flagLine(x), muted: true),
            const SizedBox(height: 6),
            const Txt.caption(ProLabWords.noDraft),
            const SizedBox(height: 16),
            CapsuleButton(label: ProLabWords.seen, expand: true, busy: _busy == x.id, onPressed: () => _seen(x)),
          ],
        ),
      for (final r in waiting.take(2))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: ProLabWords.report, palette: PorcelainKind.report.palette(c)),
            const SizedBox(height: 8),
            Txt.title(r.forName),
            Txt.sub(ProLabWords.reportSub(r, now), muted: true),
            const SizedBox(height: 16),
            CapsuleButton(label: ProLabWords.yourNote, expand: true, onPressed: () => _openReport(r)),
          ],
        ),
      for (final r in scanWaiting.take(2))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: ProLabWords.scan, palette: PorcelainKind.report.palette(c)),
            const SizedBox(height: 8),
            Txt.title(r.forName),
            Txt.sub(ProLabWords.scanSub(r, now), muted: true),
            const SizedBox(height: 16),
            CapsuleButton(label: ProLabWords.yourNote, expand: true, onPressed: () => _openScan(r)),
          ],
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
          KindPill(label: ProTodayWords.pro, palette: p.palette),
          Txt.label(dayLine(now), muted: true),
        ],
      ),
      greeting: ProLabWords.inbox,
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : crit == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Txt.sub(word == 'not_a_verified_doctor' ? ProLabWords.notDoctor : ProLabWords.neverRead, muted: true),
                if (word != 'not_a_verified_doctor') ...[
                  const SizedBox(height: 12),
                  CapsuleButton(label: ProLabWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
                ],
              ],
            )
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: ProLabWords.inbox, palette: PorcelainKind.report.palette(c)),
                const SizedBox(height: 8),
                const Txt.title(ProLabWords.nothing),
                const Txt.sub(ProLabWords.nothingLine, muted: true),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, muted: true)),
        if (failed && crit != null) const Txt.sub(ProLabWords.cantRead, muted: true),
        if (open.isNotEmpty || shut.isNotEmpty)
          Section(
            ProLabWords.criticals,
            child: ListCard(
              children: [
                for (final x in [...open, ...shut])
                  ListRow(
                    title: x.forName,
                    subtitle: ProLabWords.criticalSub(x, now),
                    leading: ProIconCircle(x.open ? RisoGlyph.bell : RisoGlyph.check),
                    trailing: x.open ? StatePill(ProLabWords.open, tone: Tone.error) : null,
                  ),
              ],
            ),
          ),
        if (rs.isNotEmpty)
          Section(
            ProLabWords.reports,
            child: ListCard(
              children: [
                for (final r in rs)
                  ListRow(
                    title: r.forName,
                    subtitle: ProLabWords.reportSub(r, now),
                    leading: const ProIconCircle(RisoGlyph.tube),
                    onTap: () => _openReport(r),
                  ),
              ],
            ),
          ),
        if (ss.isNotEmpty)
          Section(
            ProLabWords.scans,
            child: ListCard(
              children: [
                for (final r in ss)
                  ListRow(
                    title: r.forName,
                    subtitle: ProLabWords.scanSub(r, now),
                    leading: const ProIconCircle(RisoGlyph.camera),
                    onTap: () => _openScan(r),
                  ),
              ],
            ),
          ),
        ListCard(
          children: [
            ListRow(
              title: ProLabWords.messages,
              subtitle: ProLabWords.messagesLine,
              leading: const ProIconCircle(RisoGlyph.chat),
              onTap: () => to(context, 'NET2'),
            ),
          ],
        ),
        if (pro case final pr?) ProPatientMessages(pro: pr),
      ],
      caughtUp: null,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 2,
        waiting: 0,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }
}

/// One report in: every value as the lab printed it, who signed and when, and the doctor's note in her own words
/// (sent once; the patient then sees the report with it).
class LiveProReport extends StatefulWidget {
  const LiveProReport({super.key});

  @override
  State<LiveProReport> createState() => _LiveProReportState();
}

class _LiveProReportState extends State<LiveProReport> with _InboxRead {
  bool _started = false;
  final _note = TextEditingController();
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    start();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  LabReport? get _r {
    final id = pro?.reportOpen;
    final list = reports ?? const <LabReport>[];
    // the atlas opens the first report waiting for a note
    return id == null
        ? (list.where((r) => r.waitsForNote).firstOrNull ?? list.firstOrNull)
        : list.where((r) => r.id == id).firstOrNull;
  }

  Future<void> _send(LabReport r) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final a = await labs.note(r.id, _note.text.trim());
    if (!mounted) return;
    if (a.ok) HapticFeedback.mediumImpact();
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = a.ok ? null : ProLabWords.refusal(a.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final r = _r;
    if (r == null) {
      return DetailScaffold(
        title: ProLabWords.report,
        onBack: () => back(context),
        sections: [
          if (!ready)
            const Skeleton(child: SkeletonBlock(height: 160))
          else
            Txt.sub(failed ? ProLabWords.neverRead : ProLabWords.nothingLine, muted: true),
        ],
      );
    }
    final canNote = r.status == LabStatus.signed && r.note == null;
    return DetailScaffold(
      title: r.forName,
      onBack: () => back(context),
      action: canNote ? dock(ProLabWords.send, () => _send(r), busy: _busy) : null,
      hero: Stacked([
        KindPill(label: ProLabWords.report, palette: PorcelainKind.report.palette(c)),
        Txt.title(r.lab),
        Txt.sub(ProLabWords.signedBy(r, now), muted: true),
      ], gap: 6),
      sections: [
        PorcelainCard(
          child: Stacked([
            for (final x in r.results) LabValue(x.name, [x.value, ?x.unit].join(' '), range: x.range, mark: x.flag),
          ], gap: 0),
        ),
        const Txt.caption(ProLabWords.copy),
        Section(
          ProLabWords.yourNote,
          child: r.note != null
              ? Stacked([
                  Txt.sub(r.note!),
                  if (r.notedAt != null) Txt.caption(ProLabWords.sent(r.notedAt!, now)),
                ], gap: 6)
              : Stacked([
                  PzInput(controller: _note, hint: ProLabWords.noteHint, lines: 4),
                  const Txt.caption(ProLabWords.noteWaits),
                ], gap: 8),
        ),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

/// One scan report in: the findings and impression exactly as the radiologist wrote them, who signed and when, the
/// images in the centre's own viewer, and the doctor's note in her own words (sent once; the patient then sees the
/// report with it).
class LiveProScanReport extends StatefulWidget {
  const LiveProScanReport({super.key});

  @override
  State<LiveProScanReport> createState() => _LiveProScanReportState();
}

class _LiveProScanReportState extends State<LiveProScanReport> with _InboxRead {
  bool _started = false;
  final _note = TextEditingController();
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    start();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  ScanReport? get _r {
    final id = pro?.scanReportOpen;
    final list = scans ?? const <ScanReport>[];
    return id == null
        ? (list.where((r) => r.waitsForNote).firstOrNull ?? list.firstOrNull)
        : list.where((r) => r.id == id).firstOrNull;
  }

  Future<void> _send(ScanReport r) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final a = await imaging.note(r.id, _note.text.trim());
    if (!mounted) return;
    if (a.ok) HapticFeedback.mediumImpact();
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = a.ok ? null : ProLabWords.refusal(a.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final r = _r;
    if (r == null) {
      return DetailScaffold(
        title: ProLabWords.scan,
        onBack: () => back(context),
        sections: [
          if (!ready)
            const Skeleton(child: SkeletonBlock(height: 160))
          else
            Txt.sub(failed ? ProLabWords.neverRead : ProLabWords.nothingLine, muted: true),
        ],
      );
    }
    return DetailScaffold(
      title: r.forName,
      onBack: () => back(context),
      action: r.note == null ? dock(ProLabWords.send, () => _send(r), busy: _busy) : null,
      hero: Stacked([
        KindPill(label: r.kind.label, palette: PorcelainKind.report.palette(c)),
        Txt.title(r.name),
        Txt.sub('${r.centre} · ${ProLabWords.scanSigned(r, now)}', muted: true),
      ], gap: 6),
      sections: [
        PorcelainCard(
          child: Stacked([
            if (r.findings case final f?) ...[const Txt.label(ProLabWords.findings), Txt.sub(f)],
            if (r.impression case final i?) ...[const Txt.label(ProLabWords.impression), Txt.sub(i)],
          ], gap: 6),
        ),
        const Txt.caption(ProLabWords.asWritten),
        if (r.viewerUrl case final u?)
          ListCard(
            children: [
              ListRow(
                title: ProLabWords.images,
                subtitle: ProLabWords.imagesLine,
                leading: const ProIconCircle(RisoGlyph.camera),
                onTap: () => unawaited(launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)),
              ),
            ],
          ),
        Section(
          ProLabWords.yourNote,
          child: r.note != null
              ? Txt.sub(r.note!)
              : Stacked([
                  PzInput(controller: _note, hint: ProLabWords.noteHint, lines: 4),
                  const Txt.caption(ProLabWords.noteWaits),
                ], gap: 8),
        ),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}
