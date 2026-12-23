// Pro, specialty tools, part 2 (S18 onward; S4–S17 are in pro3_specialty.dart). The same rule as part 1: the tools
// calculate scores and charts from standard formulas and keep records; they don't make clinical judgements. Every number
// names its formula and source; no judgement words beyond a scale's own published band, labelled as the scale's; any
// target or alert line is the doctor's own; anything missing is shown in `warning`, never a verdict colour.
//
// S18, neurosurgery (Dr Aman Gupta, Sterling Hospital): two scans side by side in a dark viewer card, the one dark
// surface in Pro, drawn from the night palette's own tokens; each study named with where and when (S18-01); scrolling
// locked by position in the head, not by slice number, so two studies with different slice counts stay level; unlocked,
// each scrolls on its own (S18-02); one study only: shown alone, the side by side said to need two (S18-03). Images as
// the scanners made them; nothing reads them.
//
// S19, nephrology (Dr Farhan Qureshi, Shalby Hospitals): the dialysis week as seven columns, each session as the unit
// recorded it (time on dialysis against the time prescribed, weights, pressures, the unit's own words when it stopped
// early) (S19-01); a session the unit hasn't sent shows in `warning` with Ask the unit, never filled in (S19-02); kidney
// tests as printed with the lab's range, eGFR worked out by CKD-EPI 2021 from creatinine, his age on the day and the sex
// on his record, and not worked out once dialysis starts, since the equation isn't for people on dialysis (S19-03).
// Weights stay doctor-side; the dry weight is the doctor's own (S19-04). Not on dialysis: trends only.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Specialty tools';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proSpecialtyScreens2 = [
  _e('S18', 'Neurosurgery: two scans side by side', (c) => const ProScans()),
  _e('S18-one', 'Neurosurgery: one study so far', (c) => const ProScans(one: true)),
  _e('S19', 'Nephrology: the dialysis week and kidney tests', (c) => const ProKidney()),
  _e('S19-this', 'Nephrology: this week, a record not sent yet', (c) => const ProKidney(thisWeek: true)),
  _e('S19-pre', 'Nephrology: not on dialysis, trends only', (c) => const ProKidney(dialysis: false)),
];

// ---------------------------------------------------------------------------------------------------------------- S18

typedef Study = ({String name, String when, int slices});

abstract final class ScanWords {
  static const title = 'Scans side by side';
  static const who = 'Vinod Sharma, 58';
  static const series = 'MRI brain, axial T2';
  static const studies = <Study>[
    (name: 'Before', when: '2 Sept · Sterling imaging', slices: 24),
    (name: 'Now', when: '8 Dec · CIMS imaging', slices: 30),
  ];
  static String slice(int i, int n) => 'Slice ${i + 1} of $n';
  static const lock = 'Scroll them together';
  static const lockLine = 'Locked by position in the head, not by slice number.';
  static const previous = 'Previous slice';
  static const next = 'Next slice';
  static const drag = 'Drag up or down on a scan to move through it.';
  static const oneLine = 'Only one study so far. The side by side opens when there are two.';
  static const fullTitle = 'The full viewer switches on soon';
  static const fullLine = 'OHIF opens every series from the hospital’s PACS once ApneOS connects it.';
  static const rule = 'Images as the scanners made them. Nothing here reads them; the reports are the radiologists’.';

  /// Where slice [i] of [n] sits in the head, 0 (top) to 1 (base).
  static double at(int i, int n) => n <= 1 ? 0 : i / (n - 1);

  /// The slice of an [n]-slice study at position [f] in the head.
  static int sliceAt(double f, int n) => (f.clamp(0, 1) * (n - 1)).round();
}

/// S18. Two studies side by side in the one dark viewer in Pro, scrolling locked by position.
class ProScans extends StatefulWidget {
  const ProScans({super.key, this.one = false});

  final bool one;

  @override
  State<ProScans> createState() => _ProScansState();
}

class _ProScansState extends State<ProScans> {
  late final _at = [11, 14];
  var _locked = true;
  final _drag = [0.0, 0.0];

  List<Study> get _studies => widget.one ? [ScanWords.studies.last] : ScanWords.studies;

  void _move(int pane, int by) {
    final studies = _studies;
    final n = studies[pane].slices;
    final to = (_at[pane] + by).clamp(0, n - 1);
    if (to == _at[pane]) return;
    setState(() {
      _at[pane] = to;
      if (_locked && studies.length == 2) {
        final other = 1 - pane;
        _at[other] = ScanWords.sliceAt(ScanWords.at(to, n), studies[other].slices);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const night = PorcelainColors.night;
    final studies = _studies;
    return DetailScaffold(
      title: ScanWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(ScanWords.who, bold: true), Txt.label(ScanWords.series, muted: true)],
      ),
      sections: [
        Container(
          padding: const EdgeInsets.all(PorcelainSpace.s4),
          decoration: BoxDecoration(
            color: night.surface,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
            border: Border.all(color: night.hairlineStrong),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, st) in studies.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: _pane(i, st)),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(ScanWords.drag, style: PorcelainText.caption.copyWith(color: night.muted)),
            ],
          ),
        ),
        if (studies.length == 2)
          PorcelainCard(
            child: ToggleRow(
              ScanWords.lock,
              subtitle: ScanWords.lockLine,
              on: _locked,
              onChanged: (v) => setState(() {
                _locked = v;
                if (v) _at[1] = ScanWords.sliceAt(ScanWords.at(_at[0], studies[0].slices), studies[1].slices);
              }),
            ),
          )
        else
          PorcelainCard(child: Txt.sub(ScanWords.oneLine, bold: true)),
        const SoonCard(title: ScanWords.fullTitle, line: ScanWords.fullLine),
        Txt.label(ScanWords.rule, muted: true),
      ],
    );
  }

  Widget _pane(int i, Study st) {
    const night = PorcelainColors.night;
    Widget step(RisoGlyph glyph, String label, int by) => Pressable(
      onTap: () => _move(i, by),
      semanticLabel: '$label, ${st.name}',
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: night.hairlineStrong),
        ),
        child: RisoIcon(glyph, size: 18, color: night.ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(st.name, style: PorcelainText.row.copyWith(color: night.ink)),
        Text(st.when, style: PorcelainText.caption.copyWith(color: night.muted)),
        const SizedBox(height: 8),
        Semantics(
          label: '${st.name}, ${ScanWords.series}, ${ScanWords.slice(_at[i], st.slices)}',
          child: ExcludeSemantics(
            child: GestureDetector(
              onVerticalDragUpdate: (d) {
                _drag[i] += d.delta.dy;
                while (_drag[i].abs() >= 14) {
                  _move(i, _drag[i] > 0 ? 1 : -1);
                  _drag[i] -= 14 * _drag[i].sign;
                }
              },
              onVerticalDragEnd: (_) => _drag[i] = 0,
              child: AspectRatio(
                aspectRatio: .86,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _SlicePainter(
                        at: ScanWords.at(_at[i], st.slices),
                        bright: night.ink,
                        ground: night.surface,
                        seed: i,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(ScanWords.slice(_at[i], st.slices), style: PorcelainText.label.copyWith(color: night.ink)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [step(RisoGlyph.back, ScanWords.previous, -1), step(RisoGlyph.forward, ScanWords.next, 1)],
        ),
      ],
    );
  }
}

/// An axial slice as a picture: the head's outline, the tissue and the fluid spaces in greys drawn from the night
/// palette's ink, sized by where the slice sits in the head. A stand-in for the scanner's own image.
class _SlicePainter extends CustomPainter {
  _SlicePainter({required this.at, required this.bright, required this.ground, required this.seed});

  /// 0 (top of the head) to 1 (base).
  final double at;
  final Color bright;
  final Color ground;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final c = size.center(Offset.zero);
    final girth = math.sin(math.pi * (.15 + .75 * at)).clamp(.25, 1.0);
    final rx = size.width * .4 * girth;
    final ry = size.height * .44 * (.55 + .45 * girth);
    final head = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(head, Paint()..color = bright.withValues(alpha: .82));
    canvas.drawOval(head.deflate(rx * .09), Paint()..color = ground.withValues(alpha: .9));
    canvas.drawOval(head.deflate(rx * .13), Paint()..color = bright.withValues(alpha: .42));
    // the cortex: a folded ring, its radius rippling round the head
    Path ring(double scale, double ripple, int folds) {
      final path = Path();
      for (var k = 0; k <= 180; k++) {
        final a = 2 * math.pi * k / 180;
        final r = scale * (1 + ripple * math.sin(folds * a + seed * .6));
        final pt = c + Offset(math.cos(a) * rx * r, math.sin(a) * ry * r);
        k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      return path..close();
    }

    canvas.drawPath(
      ring(.74, .045, 19),
      Paint()
        ..color = ground.withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawPath(ring(.56, .03, 13), Paint()..color = bright.withValues(alpha: .55));
    // the fluid spaces: two thin crescents curving outward, only through the middle of the head
    if (at > .3 && at < .75) {
      final v = (1 - (at - .52).abs() * 4).clamp(.25, 1.0);
      final fluid = Paint()
        ..color = ground.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = rx * .06;
      for (final side in [-1.0, 1.0]) {
        final box = Rect.fromCenter(
          center: c + Offset(side * rx * .02, -ry * .04),
          width: rx * .5 * v,
          height: ry * .62 * v,
        );
        canvas.drawArc(box, side < 0 ? math.pi * .62 : -math.pi * .38, math.pi * .76, false, fluid);
      }
    }
    canvas.drawLine(
      Offset(c.dx, head.top + ry * .14),
      Offset(c.dx, head.bottom - ry * .14),
      Paint()
        ..color = ground.withValues(alpha: .45)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_SlicePainter old) => old.at != at || old.bright != bright || old.ground != ground;
}

// ---------------------------------------------------------------------------------------------------------------- S19

enum SessionState { recorded, notSent, planned }

typedef DialysisSession = ({
  DateTime day,
  SessionState state,
  int minutes,
  double? before,
  double? after,
  String? bpBefore,
  String? bpAfter,
  String? stopped,
  String? by,
});

typedef KidneyTest = ({DateTime day, double creatinine});

abstract final class KidneyWords {
  static const title = 'Dialysis and kidney tests';
  static const who = 'Suresh Patel, 61';
  static const plan = 'Haemodialysis since 4 Aug · Mon, Wed, Fri · Shalby dialysis unit';
  static const pre = 'Kidney clinic · not on dialysis';
  static const lastWeek = 'Last week';
  static const thisWeek = 'This week';
  static const prescribed = 240;
  static const dry = 'Dry weight you set: 66.0 kg · 12 Nov';
  static const weightsLine = 'Weights stay on your side. His app never shows them.';
  static const notSent = 'Not sent by the unit yet';
  static const notSentLine = 'The session was booked for this morning. Nothing is filled in until the unit sends it.';
  static const ask = 'Ask the unit for it';
  static const asked = 'Asked Shalby dialysis unit at 10:05 am. It shows here when they send it.';
  static const planned = 'Booked with the unit';
  static const tests = 'Kidney tests';
  static const egfr = 'eGFR';
  static const creat = 'Creatinine';
  static const lab = 'Neuberg Diagnostics · range 0.7–1.3 mg/dL, as printed';
  static const started = 'Dialysis started 4 Aug';
  static const noEgfr = 'Not worked out: CKD-EPI isn’t for people on dialysis.';
  static const formula =
      'eGFR by CKD-EPI 2021 (Inker, NEJM 2021): 142 × min(Scr/k, 1)^a × max(Scr/k, 1)^−1.200 × 0.9938^age, × 1.012 if '
      'female; k is 0.7 for a woman, 0.9 for a man; a is −0.241 or −0.302. From creatinine, his age on the day and the '
      'sex on his record.';
  static const nothingWeek = 'Not on dialysis. The dialysis week shows here once a unit records his sessions.';
  static const rule = 'Sessions as the unit recorded them; values as the lab printed them. Nothing here judges them.';
  static final born = DateTime(1965, 3, 14);
  static final dialysisFrom = DateTime(2026, 8, 4);
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'June', 'July', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
  static String day(DateTime d) => '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
  static String hm(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
  static String time(int m) => '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}';

  /// CKD-EPI 2021, creatinine in mg/dL.
  static double egfrOf(double scr, int age, {required bool female}) {
    final k = female ? .7 : .9;
    final a = female ? -.241 : -.302;
    final r = scr / k;
    return 142 *
        math.pow(math.min(r, 1), a) *
        math.pow(math.max(r, 1), -1.2) *
        math.pow(.9938, age) *
        (female ? 1.012 : 1);
  }

  static int ageOn(DateTime d) =>
      d.year - born.year - ((d.month < born.month || (d.month == born.month && d.day < born.day)) ? 1 : 0);

  /// eGFR for a test, or null once dialysis has started.
  static int? egfrFor(KidneyTest t, {required bool dialysis}) =>
      dialysis && !t.day.isBefore(dialysisFrom) ? null : egfrOf(t.creatinine, ageOn(t.day), female: false).round();

  static final tests_ = <KidneyTest>[
    (day: DateTime(2025, 1, 12), creatinine: 3.1),
    (day: DateTime(2025, 4, 18), creatinine: 3.5),
    (day: DateTime(2025, 7, 22), creatinine: 4.0),
    (day: DateTime(2025, 10, 15), creatinine: 4.6),
    (day: DateTime(2026, 1, 20), creatinine: 5.4),
    (day: DateTime(2026, 4, 14), creatinine: 6.3),
    (day: DateTime(2026, 7, 10), creatinine: 7.6),
    (day: DateTime(2026, 10, 9), creatinine: 8.1),
    (day: DateTime(2026, 12, 4), creatinine: 7.8),
  ];

  static DialysisSession _off(DateTime d) => (
    day: d,
    state: SessionState.planned,
    minutes: 0,
    before: null,
    after: null,
    bpBefore: null,
    bpAfter: null,
    stopped: null,
    by: null,
  );

  static List<DialysisSession?> week(bool thisWeek) {
    final monday = thisWeek ? DateTime(2026, 12, 7) : DateTime(2026, 11, 30);
    DateTime d(int i) => DateTime(monday.year, monday.month, monday.day + i);
    if (thisWeek) {
      return [
        (
          day: d(0),
          state: SessionState.notSent,
          minutes: 0,
          before: null,
          after: null,
          bpBefore: null,
          bpAfter: null,
          stopped: null,
          by: null,
        ),
        null,
        _off(d(2)),
        null,
        _off(d(4)),
        null,
        null,
      ];
    }
    return [
      (
        day: d(0),
        state: SessionState.recorded,
        minutes: 240,
        before: 68.6,
        after: 66.3,
        bpBefore: '148/86',
        bpAfter: '130/78',
        stopped: null,
        by: 'Recorded by Nurse Kavya, 12:40 pm',
      ),
      null,
      (
        day: d(2),
        state: SessionState.recorded,
        minutes: 190,
        before: 68.9,
        after: 66.8,
        bpBefore: '152/88',
        bpAfter: '128/76',
        stopped: '“Cramps in the last hour. Stopped at his request.”',
        by: 'Recorded by Nurse Kavya, 1:20 pm',
      ),
      null,
      (
        day: d(4),
        state: SessionState.recorded,
        minutes: 240,
        before: 68.1,
        after: 66.1,
        bpBefore: '144/84',
        bpAfter: '126/74',
        stopped: null,
        by: 'Recorded by Nurse Imran, 12:35 pm',
      ),
      null,
      null,
    ];
  }

  static String columnLabel(DateTime monday, int i, DialysisSession? s) {
    final d = DateTime(monday.year, monday.month, monday.day + i);
    final when = day(d);
    return switch (s?.state) {
      null => '$when: no session',
      SessionState.planned => '$when: $planned',
      SessionState.notSent => '$when: $notSent',
      SessionState.recorded => '$when: ${time(s!.minutes)} of ${time(prescribed)}',
    };
  }
}

/// S19. The dialysis week as the unit recorded it, and kidney tests with eGFR by CKD-EPI 2021.
class ProKidney extends StatefulWidget {
  const ProKidney({super.key, this.thisWeek = false, this.dialysis = true});

  final bool thisWeek;
  final bool dialysis;

  @override
  State<ProKidney> createState() => _ProKidneyState();
}

class _ProKidneyState extends State<ProKidney> {
  late var _this = widget.thisWeek;
  late var _pick = widget.thisWeek ? 0 : 2;
  var _asked = false;
  var _creat = false;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final week = KidneyWords.week(_this);
    final monday = _this ? DateTime(2026, 12, 7) : DateTime(2026, 11, 30);
    final picked = week[_pick];
    final scale = MediaQuery.textScalerOf(context);
    return DetailScaffold(
      title: KidneyWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(KidneyWords.who, bold: true),
          Txt.label(widget.dialysis ? KidneyWords.plan : KidneyWords.pre, muted: true),
        ],
      ),
      sections: [
        if (!widget.dialysis)
          PorcelainCard(child: Txt.sub(KidneyWords.nothingWeek, bold: true))
        else ...[
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (t, label) in [(false, KidneyWords.lastWeek), (true, KidneyWords.thisWeek)])
                      PzChip(
                        label,
                        on: _this == t,
                        palette: p.palette,
                        onTap: () => setState(() {
                          _this = t;
                          _pick = t ? 0 : 2;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, s) in week.indexed)
                      Expanded(
                        child: Pressable(
                          onTap: s == null ? null : () => setState(() => _pick = i),
                          semanticLabel: KidneyWords.columnLabel(monday, i, s),
                          child: SizedBox(
                            height: 168,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _DayColumn(
                                  day: KidneyWords.days[i][0],
                                  date: '${DateTime(monday.year, monday.month, monday.day + i).day}',
                                  session: s,
                                  picked: i == _pick && s != null,
                                  ink: c.ink,
                                  muted: c.muted,
                                  hair: c.hairlineStrong,
                                  warning: c.warningDeep,
                                  fill: p.palette.fill,
                                  text: scale,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (picked != null) _session(context, picked),
        ],
        Section(
          KidneyWords.tests,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (cr, label) in [(false, KidneyWords.egfr), (true, KidneyWords.creat)])
                      PzChip(label, on: _creat == cr, palette: p.palette, onTap: () => setState(() => _creat = cr)),
                  ],
                ),
                const SizedBox(height: 14),
                _trend(context),
                const SizedBox(height: 8),
                if (_creat) Txt.caption(KidneyWords.lab) else Txt.caption(KidneyWords.formula),
                const SizedBox(height: 12),
                for (final (i, t) in KidneyWords.tests_.reversed.indexed) ...[
                  if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  _testRow(context, t),
                ],
              ],
            ),
          ),
        ),
        Txt.label(KidneyWords.rule, muted: true),
      ],
    );
  }

  Widget _session(BuildContext context, DialysisSession s) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final head = Txt.sub('${KidneyWords.day(s.day)} · Shalby dialysis unit', bold: true);
    if (s.state == SessionState.planned) {
      return PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [head, Txt.label(KidneyWords.planned, muted: true)],
        ),
      );
    }
    if (s.state == SessionState.notSent) {
      return Container(
        padding: const EdgeInsets.all(PorcelainSpace.s4),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(color: c.warning, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head,
            const SizedBox(height: 4),
            Txt.sub(KidneyWords.notSent, bold: true, color: c.warningDeep),
            Txt.label(KidneyWords.notSentLine, muted: true),
            const SizedBox(height: 12),
            if (_asked)
              TakenPill(label: KidneyWords.asked)
            else
              CapsuleButton(label: KidneyWords.ask, onPressed: () => setState(() => _asked = true)),
          ],
        ),
      );
    }
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 10, runSpacing: 2, children: [Txt.label(k, muted: true), Txt.sub(v, bold: true)]),
    );
    final off = (s.before! - s.after!).toStringAsFixed(1);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          row(
            'On dialysis',
            '${KidneyWords.time(s.minutes)} of ${KidneyWords.time(KidneyWords.prescribed)} prescribed',
          ),
          if (s.stopped != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(PorcelainSpace.s4),
              decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.label('Stopped early. The unit wrote:', bold: true),
                  Text(s.stopped!, style: PorcelainText.body.copyWith(color: c.ink)),
                ],
              ),
            ),
          row('Weight', '${s.before} kg before · ${s.after} kg after · $off kg off'),
          row('Blood pressure', '${s.bpBefore} before · ${s.bpAfter} after'),
          const SizedBox(height: 8),
          Txt.caption(s.by!),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
          Txt.label(KidneyWords.dry, bold: true),
          Txt.caption(KidneyWords.weightsLine),
        ],
      ),
    );
  }

  Widget _trend(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pts = [
      for (final t in KidneyWords.tests_)
        (t.day, _creat ? t.creatinine : KidneyWords.egfrFor(t, dialysis: widget.dialysis)?.toDouble()),
    ];
    return Semantics(
      label: [
        for (final (d, v) in pts)
          '${KidneyWords.months[d.month - 1]} ${d.year}: ${v == null ? 'not worked out' : (_creat ? '$v mg/dL' : 'eGFR ${v.round()}')}',
      ].join('. '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 180,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _KidneyTrend(
                points: pts,
                started: widget.dialysis ? KidneyWords.dialysisFrom : null,
                range: _creat ? (.7, 1.3) : null,
                decimals: _creat,
                ink: c.ink,
                muted: c.muted,
                hair: c.hairline,
                strong: c.hairlineStrong,
                band: c.stack1,
                text: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _testRow(BuildContext context, KidneyTest t) {
    final p = Porcelain.of(context);
    final e = KidneyWords.egfrFor(t, dialysis: widget.dialysis);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Txt.sub('${t.day.day} ${KidneyWords.months[t.day.month - 1]} ${t.day.year}', bold: true),
            KindPill(label: 'Creatinine ${t.creatinine} mg/dL · H', palette: p.palette),
          ],
        ),
        const SizedBox(height: 2),
        if (e != null)
          Txt.label('eGFR $e · CKD-EPI 2021, at ${KidneyWords.ageOn(t.day)}')
        else
          Txt.label(KidneyWords.noEgfr, muted: true),
      ],
    );
  }
}

/// One day of the week: the day and date on top, a session as a tall frame filled in ink for its time against the time
/// prescribed, booked ones dashed, a record not sent in `warning`, no session a faint dot.
class _DayColumn extends CustomPainter {
  _DayColumn({
    required this.day,
    required this.date,
    required this.session,
    required this.picked,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.warning,
    required this.fill,
    required this.text,
  });

  final String day;
  final String date;
  final DialysisSession? session;
  final bool picked;
  final Color ink;
  final Color muted;
  final Color hair;
  final Color warning;
  final Color fill;
  final TextScaler text;

  TextPainter _t(String s, Color color, {bool bold = false}) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(
        color: color,
        fontSize: text.scale(12).clamp(12, 16),
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final d = _t(day, muted);
    final n = _t(date, ink, bold: true);
    d.paint(canvas, Offset(cx - d.width / 2, 0));
    n.paint(canvas, Offset(cx - n.width / 2, d.height));
    final top = d.height + n.height + 8;
    final foot = _t('4:00', ink).height + 6;
    final w = math.min(size.width - 10, 30.0);
    final frame = Rect.fromLTWH(cx - w / 2, top, w, size.height - top - foot);
    final r = RRect.fromRectAndRadius(frame, const Radius.circular(10));
    final s = session;
    if (s == null) {
      canvas.drawCircle(Offset(cx, frame.center.dy), 2.5, Paint()..color = hair);
      return;
    }
    if (picked) {
      canvas.drawRRect(r.inflate(4), Paint()..color = fill);
    }
    switch (s.state) {
      case SessionState.recorded:
        canvas.drawRRect(
          r,
          Paint()
            ..color = hair
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        final h = frame.height * (s.minutes / KidneyWords.prescribed).clamp(0, 1);
        canvas.save();
        canvas.clipRRect(r);
        canvas.drawRect(Rect.fromLTRB(frame.left, frame.bottom - h, frame.right, frame.bottom), Paint()..color = ink);
        canvas.restore();
        final t = _t(KidneyWords.hm(s.minutes), ink, bold: true);
        t.paint(canvas, Offset(cx - t.width / 2, frame.bottom + 6));
      case SessionState.planned:
        final path = Path()..addRRect(r);
        for (final m in path.computeMetrics()) {
          for (var o = 0.0; o < m.length; o += 8) {
            canvas.drawPath(
              m.extractPath(o, o + 4),
              Paint()
                ..color = hair
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.2,
            );
          }
        }
      case SessionState.notSent:
        canvas.drawRRect(
          r,
          Paint()
            ..color = warning
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        final q = _t('?', warning, bold: true);
        q.paint(canvas, Offset(cx - q.width / 2, frame.center.dy - q.height / 2));
    }
  }

  @override
  bool shouldRepaint(_DayColumn old) =>
      old.session != session || old.picked != picked || old.ink != ink || old.text != text || old.date != date;
}

/// Values over time as dots joined in ink, each labelled; an optional lab range as a soft band; a dashed line where
/// dialysis started, with nothing worked out after it.
class _KidneyTrend extends CustomPainter {
  _KidneyTrend({
    required this.points,
    required this.started,
    required this.range,
    required this.decimals,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.strong,
    required this.band,
    required this.text,
  });

  final List<(DateTime, double?)> points;
  final DateTime? started;
  final (double, double)? range;
  final bool decimals;
  final Color ink;
  final Color muted;
  final Color hair;
  final Color strong;
  final Color band;
  final TextScaler text;

  TextPainter _t(String s, Color color) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: color, fontSize: text.scale(12).clamp(12, 15)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final lh = _t('0', muted).height;
    final chart = Rect.fromLTRB(8, lh + 6, size.width - 8, size.height - lh - 8);
    final t0 = points.first.$1.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.$1.millisecondsSinceEpoch.toDouble();
    double x(DateTime d) => chart.left + chart.width * (d.millisecondsSinceEpoch - t0) / (t1 - t0);
    final vals = [for (final (_, v) in points) ?v];
    final hi = math.max(vals.fold(0.0, math.max), range?.$2 ?? 0) * 1.12;
    double y(double v) => chart.bottom - chart.height * v / hi;
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      Paint()
        ..color = hair
        ..strokeWidth = 1,
    );
    if (range case (final lo, final up)) {
      canvas.drawRect(Rect.fromLTRB(chart.left, y(up), chart.right, y(lo)), Paint()..color = band);
    }
    if (started case final s?) {
      final sx = x(s);
      for (var yy = chart.top - lh; yy < chart.bottom; yy += 7) {
        canvas.drawLine(
          Offset(sx, yy),
          Offset(sx, math.min(yy + 4, chart.bottom)),
          Paint()
            ..color = strong
            ..strokeWidth = 1.4,
        );
      }
    }
    final line = Path();
    var open = false;
    for (final (d, v) in points) {
      if (v == null) {
        open = false;
        continue;
      }
      final o = Offset(x(d), y(v));
      open ? line.lineTo(o.dx, o.dy) : line.moveTo(o.dx, o.dy);
      open = true;
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final (i, (d, v)) in points.indexed) {
      if (v == null) continue;
      final o = Offset(x(d), y(v));
      canvas.drawCircle(o, 4.5, Paint()..color = ink);
      if (i.isEven || i == points.length - 1) {
        final t = _t(decimals ? v.toStringAsFixed(1) : '${v.round()}', ink);
        t.paint(canvas, Offset((o.dx - t.width / 2).clamp(0, size.width - t.width), o.dy - t.height - 6));
      }
    }
    final a = _t('${points.first.$1.year}', muted);
    final b = _t('${points.last.$1.year}', muted);
    a.paint(canvas, Offset(chart.left, chart.bottom + 6));
    b.paint(canvas, Offset(chart.right - b.width, chart.bottom + 6));
  }

  @override
  bool shouldRepaint(_KidneyTrend old) =>
      old.points != points || old.range != range || old.ink != ink || old.text != text || old.started != started;
}
