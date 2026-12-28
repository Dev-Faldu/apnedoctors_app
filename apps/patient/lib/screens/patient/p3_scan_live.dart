// Scans (plan "Partners": I1–I3 seen from the patient; deep 06's "book what the doctor wrote"; look 6c). In the real app
// every screen here runs on `20261224180000_imaging` (deployed 2026-12-24, IM-01–IM-10): the patient books the scan
// their doctor wrote at the one centre they pick (by how many of the scans it does in its own words, then price, never
// by who pays), in a free slot of a room of its kind; an ultrasound asks once whether it's during a pregnancy, and then
// for her declaration that she doesn't want to know the baby's sex, which the law requires (PCPNDT); the report under
// the release rule, as the radiologist wrote it. In the atlas Kamla's scan at Clearview Imaging lives in memory.
//
// We copy, never interpret: the findings and impression exactly as the radiologist wrote them. The images stay in the
// centre's own archive; the report carries its viewer link. Paying in the app says it switches on soon.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/imaging.dart';
import '../../features/partners/imaging_memory.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';

const _part = 'Tests and records';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

LiveScans _priya() {
  final s = MemoryImagingService.sample();
  return LiveScans(() => s)
    ..sending = (id: 'rx-priya-scan', doctor: 'Neha Joshi', forName: 'Priya Sharma', written: const ['USG obstetric']);
}

/// SCAN and SCAN-mine, in the atlas with Kamla's scan in each state.
final List<ScreenEntry> scanPatientScreens = [
  _e('SCAN', 'Book a scan from the prescription', (c) => LiveBookScan(sample: LiveScans.sample())),
  _e('SCAN-slot', 'Book a scan: the slot', (c) => LiveBookScan(sample: LiveScans.sample(), slot: true)),
  _e('SCAN-pregnant', 'Book a scan: during a pregnancy', (c) => LiveBookScan(sample: _priya(), slot: true)),
  _e('SCAN-mine', 'Your scan, booked', (c) => LiveScanPage(sample: LiveScans.sample(status: ScanStatus.booked))),
  _e('SCAN-done', 'Your scan, done', (c) => LiveScanPage(sample: LiveScans.sample(status: ScanStatus.scanned))),
  _e('SCAN-wait', 'Scan report in, waiting for the doctor', (c) {
    return LiveScanPage(sample: LiveScans.sample(status: ScanStatus.signed));
  }),
  _e('SCAN-report', 'Scan report with the doctor’s note', (c) {
    return LiveScanPage(sample: LiveScans.sample(status: ScanStatus.signed, noted: true));
  }),
  _e('SCAN-24h', 'Scan report, 24 hours after signing', (c) {
    return LiveScanPage(sample: LiveScans.sample(status: ScanStatus.signed, released: true));
  }),
];

abstract final class ScanCopy {
  static const title = 'Book your scan';
  static String fromDoctor(String doctor, String who) => 'From Dr $doctor’s prescription, for $who.';
  static const search = 'Centre name or city';
  static const byWhat = 'By how many of these scans each centre does in its own words, then price. Never by who pays.';
  static const none = 'No scan centre takes these through ApneDoctors here yet.';
  static const noneLine = 'You can still take your prescription to any scan centre.';
  static String does(int n, int of) => n == of ? 'Does all $of' : 'Does $n of $of in its own words';
  static String licences(ScanCentre c) =>
      [if (c.pcpndt case final p?) 'PCPNDT $p', if (c.aerb case final a?) 'AERB $a'].join(' · ');
  static const next = 'Next';
  static const pickFirst = 'Pick a centre first.';
  static String which(String written) => '“$written”, as your doctor wrote it';
  static String study(ScanStudy t) => '${t.name} · ${rupees(t.pricePaise)} · ${t.minutes} min';
  static const day = 'Day';
  static const time = 'Time';
  static const noSlots = 'No free time this day. Pick another day.';
  static const pregnantQ = 'Is this scan during a pregnancy?';
  static const pregnantWhy =
      'The law asks every ultrasound centre this, and keeps a form (Form F) for a scan in pregnancy. Only the centre '
      'and the state see it.';
  static const yes = 'Yes';
  static const no = 'No';
  static const declare = 'I don’t want to know the baby’s sex, and I know the centre can’t tell me';
  static const declareWhy = 'Telling or asking the baby’s sex is against the law in India. It’s never written down.';
  static String whatGoes(String centre, String doctor) =>
      'Only $centre gets this scan: its name as Dr $doctor wrote it, whose it is, when, and your answer above. Never your '
      'words to the doctor, your card or the doctor’s notes.';
  static String book(String centre) => 'Book at $centre';
  static const pay = 'Pay at the centre. Paying in the app switches on soon.';

  static const steps = ['Booked', 'Here', 'Scanned', 'Signed'];
  static String when(DateTime t, DateTime now) => BookCopy.when(t, now);
  static String where(ScanMine s) => [s.centre, ?s.room, ?s.city].join(' · ');
  static const prep = 'Before you go';
  static const cancel = 'Cancel this scan';
  static const cancelAsk = 'Cancel this scan?';
  static const cancelLine = 'The slot goes back to the centre. You can book again, here or anywhere.';
  static const cancelYes = 'Yes, cancel';
  static const keep = 'Keep it';
  static const cancelled = 'You cancelled this scan.';
  static const missed = 'You didn’t come for this scan. Book again when you can.';
  static const bookAgain = 'Book it again';
  static const doneLine = 'The radiologist writes the report. It comes here.';
  static String looking(String? doctor, DateTime? at, DateTime now) =>
      'Dr ${doctor ?? 'your doctor'} is looking at it. It opens here with their note${at == null ? '' : ', or at '
                '${BookCopy.when(at, now)}'}.';
  static const report = 'The report';
  static const findings = 'Findings';
  static const impression = 'Impression';
  static String signedBy(ScanMine s, DateTime now) =>
      ['Signed by Dr ${s.signer ?? ''}', if (s.signedAt case final t?) BookCopy.when(t, now)].join(' · ');
  static String noteFrom(String? doctor) => 'Dr ${doctor ?? 'your doctor'}’s note';
  static const asWritten = 'These are the radiologist’s own words. We don’t explain or interpret reports.';
  static const askDoctor = 'A doctor can tell you what this means';
  static const images = 'Open the images';
  static const imagesLine = 'In the centre’s own viewer. The images stay with the centre.';
  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notFound = 'This scan isn’t here any more.';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => 'Agree to your rules for care first (You → Your rules).',
    'parent_needed' => 'A parent’s okay comes first for this.',
    'not_signed' => 'Your doctor hasn’t signed this prescription yet.',
    'not_on_prescription' => 'Book only what your doctor wrote.',
    'centre_unavailable' => 'This centre can’t take scans right now. Pick another.',
    'centre_paused' => 'This centre has paused new scans. Pick another.',
    'pregnant_asked' => 'Answer whether it’s during a pregnancy first.',
    'declaration_needed' => 'Tick the declaration first. The law asks for it.',
    'slot_taken' => 'Someone just took that time. Pick another.',
    'already_booked' => 'This scan is already booked. Cancel it first to book again.',
    'too_late' => 'It’s too late to cancel this one.',
    'off' => 'Scans switch on soon.',
    _ => 'That didn’t go through. Check your connection and try again.',
  };
}

LiveScans _scansOf(BuildContext context, LiveScans? sample) =>
    LiveWorld.maybeOf(context)?.scans ?? sample ?? LiveScans.sample();

/// Reads the patient's scans, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveScans? _o;
  LiveScans get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveScans s, {bool repeat = true}) {
    _o = s;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (reading) return;
    reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      reading = false;
      if (r.value case final got?) {
        o.kept = got;
        failed = null;
      } else {
        failed = r.word;
      }
    });
  }

  bool get waitingFirst => !started || (o.kept == null && failed == null);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------------------------------------------- SCAN

/// SCAN: pick one centre for the doctor's scans, then a day and a free time for each, the pregnancy question and the
/// declaration for an ultrasound, and book; each booked scan then opens as it moves (SCAN-mine).
class LiveBookScan extends StatefulWidget {
  const LiveBookScan({super.key, this.sample, this.slot = false});
  final LiveScans? sample;

  /// Open on the slot step with the first centre picked (the atlas's SCAN-slot).
  final bool slot;

  @override
  State<LiveBookScan> createState() => _LiveBookScanState();
}

class _LiveBookScanState extends State<LiveBookScan> with _Reads {
  final _query = TextEditingController();
  List<ScanCentre>? _centres;
  String? _searchFailed;
  String? _picked;
  bool _slotStep = false;
  String? _written;
  DateTime? _day;
  ScanSlot? _slot;
  List<ScanSlot>? _slots;
  bool? _pregnant;
  bool _declared = false;
  String? _said;
  bool _busy = false;
  Timer? _typing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_scansOf(context, widget.sample), repeat: false);
    unawaited(_search(first: widget.slot));
  }

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search({bool first = false}) async {
    final rx = o.sending;
    if (rx == null) return;
    final q = _query.text.trim();
    final r = await o.service.centres(rx.id, query: q.isEmpty ? null : q);
    if (!mounted) return;
    setState(() {
      _searchFailed = r.word;
      if (r.value case final got?) {
        _centres = got;
        if (!got.any((c) => c.id == _picked)) _picked = null;
      }
    });
    if (first && (_centres?.isNotEmpty ?? false)) {
      _picked = _centres!.first.id;
      await _toSlots();
    }
  }

  ScanCentre? get _centre => _centres?.where((c) => c.id == _picked).firstOrNull;

  /// The doctor's scans this centre does that aren't booked yet.
  List<({String written, ScanStudy study})> get _open {
    final c = _centre;
    if (c == null) return const [];
    final live = {
      for (final s in o.kept ?? const <ScanMine>[])
        if (s.prescription == o.sending?.id && s.status.live) s.written.toLowerCase(),
    };
    return [
      for (final x in c.scans)
        if (!live.contains(x.written.toLowerCase())) x,
    ];
  }

  ({String written, ScanStudy study})? get _current =>
      _open.where((x) => x.written == _written).firstOrNull ?? _open.firstOrNull;

  Future<void> _toSlots() async {
    if (_centre == null) {
      setState(() => _said = ScanCopy.pickFirst);
      return;
    }
    setState(() {
      _slotStep = true;
      _said = null;
    });
    // the first of the next seven days with a free time
    final cur = _current;
    if (_day == null && cur != null) {
      final today = istDay(clock.now());
      for (var i = 0; i < 7; i++) {
        final r = await o.service.slots(cur.study.id, today.add(Duration(days: i)));
        if (!mounted) return;
        if (r.value?.isNotEmpty ?? false) {
          _day = today.add(Duration(days: i));
          break;
        }
      }
    }
    _day ??= istDay(clock.now());
    await _readSlots();
  }

  Future<void> _readSlots() async {
    final cur = _current;
    final day = _day;
    if (cur == null || day == null) return;
    final r = await o.service.slots(cur.study.id, day);
    if (!mounted) return;
    setState(() {
      _slots = r.value ?? const [];
      if (_slot != null && !(_slots!.any((s) => s.roomId == _slot!.roomId && s.startsAt == _slot!.startsAt))) {
        _slot = null;
      }
    });
  }

  Future<void> _book() async {
    final rx = o.sending, cur = _current, slot = _slot;
    if (rx == null || cur == null || _busy) return;
    if (slot == null) {
      setState(() => _said = ScanCopy.noSlots);
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.book(
      prescription: rx.id,
      written: cur.written,
      study: cur.study.id,
      room: slot.roomId,
      startsAt: slot.startsAt,
      pregnant: cur.study.kind == ScanKind.ultrasound ? _pregnant : null,
      declared: _declared,
    );
    if (!mounted) return;
    if (r.value case final id?) {
      o.open = id;
      await read();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _slot = null;
        _pregnant = null;
        _declared = false;
        _written = null;
      });
      to(context, 'SCAN-mine');
      return;
    }
    setState(() {
      _busy = false;
      _said = ScanCopy.refusal(r.word);
    });
    if (r.word == 'slot_taken') await _readSlots();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final rx = started ? o.sending : null;
    final centres = _centres;
    final centre = _centre;
    if (rx == null) {
      return DetailScaffold(
        title: ScanCopy.title,
        onBack: () => back(context),
        sections: const [Txt.sub(ScanCopy.notFound, muted: true)],
      );
    }
    if (!_slotStep) {
      return DetailScaffold(
        title: ScanCopy.title,
        onBack: () => back(context),
        action: centres == null || centres.isEmpty ? null : dock(ScanCopy.next, () => unawaited(_toSlots())),
        hero: Stacked([
          Txt.sub(ScanCopy.fromDoctor(rx.doctor, rx.forName), muted: true),
          PzInput(
            controller: _query,
            hint: ScanCopy.search,
            icon: RisoGlyph.search,
            onChanged: (_) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 350), () => unawaited(_search()));
            },
          ),
        ], gap: 10),
        sections: [
          if (centres == null && _searchFailed == null)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (centres == null)
            Stacked([
              Txt.sub(_searchFailed == 'off' ? ScanCopy.refusal('off') : ScanCopy.neverRead, muted: true),
              if (_searchFailed != 'off')
                CapsuleButton(label: ScanCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => _search()),
            ])
          else if (centres.isEmpty)
            const Stacked([Txt.title(ScanCopy.none), Txt.sub(ScanCopy.noneLine, muted: true)], gap: 4)
          else ...[
            const Txt.caption(ScanCopy.byWhat),
            ListCard(
              children: [
                for (final x in centres)
                  ListRow(
                    title: x.name,
                    subtitle: [
                      ScanCopy.does(x.scans.length, rx.written.length),
                      rupees(x.scans.fold(0, (a, s) => a + s.study.pricePaise)),
                      ?x.city,
                    ].join(' · '),
                    leading: const IconCircle(glyph: RisoGlyph.camera, kind: PorcelainKind.report),
                    trailing: x.id == _picked ? StatePill('Picked', tone: Tone.done) : null,
                    below: ScanCopy.licences(x).isEmpty ? null : Txt.caption(ScanCopy.licences(x)),
                    onTap: () => setState(() {
                      _picked = x.id;
                      _said = null;
                    }),
                  ),
              ],
            ),
          ],
          if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        ],
      );
    }
    final cur = _current;
    final today = istDay(now);
    final ultrasound = cur?.study.kind == ScanKind.ultrasound;
    return DetailScaffold(
      title: centre?.name ?? ScanCopy.title,
      onBack: () => setState(() => _slotStep = false),
      action: cur == null || centre == null
          ? null
          : dock(ScanCopy.book(centre.name), () => unawaited(_book()), busy: _busy),
      hero: Stacked([
        Txt.sub(ScanCopy.fromDoctor(rx.doctor, rx.forName), muted: true),
        if (cur != null) ...[Txt.title(ScanCopy.which(cur.written)), Txt.sub(ScanCopy.study(cur.study), muted: true)],
      ], gap: 6),
      sections: [
        if (cur == null)
          Stacked([
            const Txt.sub(ScanCopy.cantReach, muted: true),
            CapsuleButton(label: ScanCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
          ])
        else ...[
          if (_open.length > 1)
            Wrapped([
              for (final x in _open)
                PzChip(
                  x.written,
                  on: x.written == cur.written,
                  kind: PorcelainKind.report,
                  onTap: () {
                    setState(() {
                      _written = x.written;
                      _slot = null;
                    });
                    unawaited(_readSlots());
                  },
                ),
            ]),
          if (cur.study.prep case final p?) Section(ScanCopy.prep, child: PorcelainCard(child: Txt.sub(p))),
          const Txt.label(ScanCopy.day),
          Wrapped([
            for (var i = 0; i < 7; i++)
              PzChip(
                BookCopy.day(today.add(Duration(days: i, hours: 1)), now),
                on: today.add(Duration(days: i)) == _day,
                kind: PorcelainKind.report,
                onTap: () {
                  setState(() {
                    _day = today.add(Duration(days: i));
                    _slot = null;
                  });
                  unawaited(_readSlots());
                },
              ),
          ]),
          const Txt.label(ScanCopy.time),
          if (_slots == null)
            const Skeleton(child: SkeletonBlock(height: 48))
          else if (_slots!.isEmpty)
            const Txt.sub(ScanCopy.noSlots, muted: true)
          else
            Wrapped([
              for (final s in _slots!.take(18))
                PzChip(
                  '${BookCopy.time(s.startsAt)} · ${s.room}',
                  on: _slot?.roomId == s.roomId && _slot?.startsAt == s.startsAt,
                  kind: PorcelainKind.report,
                  onTap: () => setState(() => _slot = s),
                ),
            ]),
          if (ultrasound) ...[
            Section(
              ScanCopy.pregnantQ,
              child: Stacked([
                const Txt.sub(ScanCopy.pregnantWhy, muted: true),
                Wrapped([
                  PzChip(
                    ScanCopy.no,
                    on: _pregnant == false,
                    kind: PorcelainKind.report,
                    onTap: () {
                      setState(() {
                        _pregnant = false;
                        _declared = false;
                      });
                    },
                  ),
                  PzChip(
                    ScanCopy.yes,
                    on: _pregnant == true,
                    kind: PorcelainKind.report,
                    onTap: () {
                      setState(() => _pregnant = true);
                    },
                  ),
                ]),
              ], gap: 8),
            ),
            if (_pregnant == true)
              Stacked([
                ToggleRow(
                  ScanCopy.declare,
                  on: _declared,
                  kind: PorcelainKind.report,
                  onChanged: (v) => setState(() => _declared = v),
                ),
                const Txt.caption(ScanCopy.declareWhy),
              ], gap: 6),
          ],
          Txt.caption(ScanCopy.whatGoes(centre?.name ?? '', rx.doctor)),
          const Txt.caption(ScanCopy.pay),
        ],
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- SCAN-mine

/// SCAN-mine: one scan as it moves: booked (when, where, what to do before, cancel before it starts), here, scanned,
/// signed under the release rule ("Dr … is looking at it" until the note, or 24 hours after signing), then the report
/// exactly as the radiologist wrote it, the doctor's note, and the images in the centre's own viewer.
class LiveScanPage extends StatefulWidget {
  const LiveScanPage({super.key, this.sample});
  final LiveScans? sample;

  @override
  State<LiveScanPage> createState() => _LiveScanPageState();
}

class _LiveScanPageState extends State<LiveScanPage> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_scansOf(context, widget.sample));
  }

  Future<void> _cancel(ScanMine s) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: ScanCopy.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(ScanCopy.cancelLine, muted: true),
        CapsuleButton(label: ScanCopy.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: ScanCopy.keep,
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
    final r = await o.service.cancel(s.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = ScanCopy.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final s = started ? o.openScan : null;
    if (s == null) {
      return DetailScaffold(
        title: ScanCopy.report,
        onBack: () => back(context),
        sections: [
          if (waitingFirst)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (o.kept == null)
            Stacked([
              const Txt.sub(ScanCopy.neverRead, muted: true),
              CapsuleButton(label: ScanCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
            ])
          else
            const Txt.sub(ScanCopy.notFound, muted: true),
        ],
      );
    }
    final step = switch (s.status) {
      ScanStatus.booked => 0,
      ScanStatus.arrived => 1,
      ScanStatus.scanned => 2,
      ScanStatus.signed => 3,
      _ => -1,
    };
    final canCancel = s.status == ScanStatus.booked && now.isBefore(s.startsAt);
    return DetailScaffold(
      title: s.name,
      onBack: () => back(context),
      action: canCancel ? dock(ScanCopy.cancel, () => unawaited(_cancel(s)), busy: _busy) : null,
      hero: Stacked([
        KindPill(label: s.kind.label, palette: PorcelainKind.report.palette(c)),
        Txt.title(ScanCopy.when(s.startsAt, now)),
        Txt.sub(ScanCopy.where(s), muted: true),
      ], gap: 6),
      sections: [
        if (failed != null) const Txt.sub(ScanCopy.cantReach, muted: true),
        if (step >= 0)
          StatusLine(steps: [for (final x in ScanCopy.steps) (x, null)], current: step)
        else
          Txt.sub(s.status == ScanStatus.cancelled ? ScanCopy.cancelled : ScanCopy.missed, muted: true),
        if (step < 0)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: ScanCopy.bookAgain,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'SCAN'),
            ),
          ),
        if (s.status == ScanStatus.booked)
          if (s.prep case final prep?) Section(ScanCopy.prep, child: PorcelainCard(child: Txt.sub(prep))),
        if (s.status == ScanStatus.booked) const Txt.caption(ScanCopy.pay),
        if (s.status == ScanStatus.scanned || s.status == ScanStatus.arrived)
          const Txt.sub(ScanCopy.doneLine, muted: true),
        if (s.status == ScanStatus.signed && !s.released)
          PorcelainCard(child: Txt.sub(ScanCopy.looking(s.doctor, s.releaseAt, now))),
        if (s.released) ...[
          Section(
            ScanCopy.report,
            child: PorcelainCard(
              child: Stacked([
                if (s.findings case final f?) ...[const Txt.label(ScanCopy.findings), Txt.sub(f)],
                if (s.impression case final i?) ...[const Txt.label(ScanCopy.impression), Txt.sub(i)],
                Txt.caption(ScanCopy.signedBy(s, now)),
              ], gap: 6),
            ),
          ),
          if (s.note case final n?) Section(ScanCopy.noteFrom(s.doctor), child: PorcelainCard(child: Txt.sub(n))),
          const Txt.caption(ScanCopy.asWritten),
          if (scanReportDoc(s) case final d?)
            CapsuleButton(
              label: PaperWords.shareAsPdf,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => unawaited(LiveWorld.read(context)?.save(SharePdf(d))),
            ),
          if (s.viewerUrl case final u?)
            ListCard(
              children: [
                ListRow(
                  title: ScanCopy.images,
                  subtitle: ScanCopy.imagesLine,
                  leading: const IconCircle(glyph: RisoGlyph.camera, kind: PorcelainKind.report),
                  onTap: () => unawaited(launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: ScanCopy.askDoctor,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'F3'),
            ),
          ),
        ],
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}

/// A released scan report as a PDF made on the phone: the findings and impression exactly as the radiologist wrote
/// them, the doctor's note, who signed it and where the images are. Null until it's released (the release rule).
PaperDoc? scanReportDoc(ScanMine s, {DateTime? now}) {
  final at = s.signedAt;
  if (at == null || !s.released || s.status != ScanStatus.signed) return null;
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'Scan report',
    tone: PaperTone.report,
    issuer: s.centre,
    issuerLines: [?s.city],
    reference: '${s.kind.label} · ${s.name}',
    about: [
      ('For', s.forName),
      if (s.scannedAt case final t?) ('Scanned', '${paperDay(t)}, ${BookCopy.time(t)}'),
      ('Signed', '${paperDay(at)}, ${BookCopy.time(at)}'),
      if (s.doctor case final d? when d.isNotEmpty) ('Asked for by', paperDoctor(d)),
    ],
    blocks: [
      if (s.findings case final f?) ...[const PaperHeading(ScanCopy.findings), PaperText(f)],
      if (s.impression case final i?) ...[const PaperHeading(ScanCopy.impression), PaperText(i)],
      if (s.note case final n?) ...[PaperHeading(ScanCopy.noteFrom(s.doctor)), PaperText('“$n”')],
      if (s.viewerUrl case final u?) ...[
        const PaperHeading('The images'),
        const PaperText(ScanCopy.imagesLine, muted: true),
        PaperText(u),
      ],
    ],
    sign: PaperSign(
      label: 'Signed by the radiologist',
      name: paperDoctor(s.signer ?? 'The radiologist'),
      lines: [s.centre],
      at: '${paperWhen(at)} India time',
    ),
    small: const [ScanCopy.asWritten],
    madeAt: made,
    fileName: paperFileName(['scan report', s.kind.label, s.centre], made),
    title: 'Scan report from ${s.centre}',
  );
}
