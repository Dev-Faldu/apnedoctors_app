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
//
// S20, haematology (Dr Nandini Rao, CIMS): blood counts as printed with the lab's range and mark, her own planning line
// dashed and labelled as hers (S20-01); transfusion plan rows, given ones as the day-care nurse recorded them; a new plan
// stays a draft until she sends the cross-match request, which goes only with her yes (S20-02); the blood bank's progress
// as they report it, each step with its time; when the bank can't fill it, their words in `warning` and the plan moved
// only on her word (S20-03).
//
// S21, oncology (Dr Sameer Khanna, HCG Cancer Centre): the regimen's cycles on a line as the doctor set them, a moved
// cycle saying who moved it (S21-01); the labs her protocol asks before the next cycle, with the window, and a slip sent
// to her app only on his yes (S21-02); her side-effect diary in the words of PRO-CTCAE's answers, severe entries on top
// with when they reached him (S21-03); her own words screened on her phone with the app's crisis screen, the entry on top
// with what she was shown first and Call her (S21-04). Every cycle done: the course said done, no labs due.
//
// S22, critical care (Dr Priyanka Menon, Apollo Hospitals, ICU 2): the bed board as tiles, each patient's key lines as
// charted with the time, a line past the ward's charting interval shown in `warning` (S22-01); monitor alerts as live
// rows in the monitor's own words, open ones first, an acknowledgement saying who and when (S22-02); the device gateway
// not connected said so, the board still from the chart, no alert ever made up (S22-03). Alarm limits are the monitors'
// own, as the ward set them; nothing here judges a reading.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../../shared/safety_screen.dart';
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
  _e('S20', 'Haematology: blood counts and transfusion plans', (c) => const ProBlood()),
  _e('S20-ready', 'Haematology: the units reserved', (c) => const ProBlood(bank: BankState.reserved)),
  _e('S20-short', 'Haematology: the blood bank is short', (c) => const ProBlood(bank: BankState.short)),
  _e('S21', 'Oncology: the cycle calendar, labs and her diary', (c) => const ProChemo()),
  _e('S21-crisis', 'Oncology: words screened in her diary', (c) => const ProChemo(crisis: true)),
  _e('S21-done', 'Oncology: every cycle done', (c) => const ProChemo(done: true)),
  _e('S22', 'Critical care: the bed board and monitor alerts', (c) => const ProIcu()),
  _e('S22-quiet', 'Critical care: no open alerts', (c) => const ProIcu(quiet: true)),
  _e('S22-off', 'Critical care: monitors not connected yet', (c) => const ProIcu(gateway: false)),
  _e('S23', 'General surgery: the pre-op checklist', (c) => const ProPreOp()),
  _e('S23-missing', 'General surgery: a consent not signed', (c) => const ProPreOp(open: 1)),
  _e('S23-ready', 'General surgery: every item proved', (c) => const ProPreOp(open: 2)),
  _e('S24', 'Urology: the stent register', (c) => const ProStents()),
  _e('S24-none', 'Urology: no stents in', (c) => const ProStents(none: true)),
  _e('S25', 'ENT: hearing tests overlaid', (c) => const ProHearing()),
  _e('S25-compare', 'ENT: one ear over time', (c) => const ProHearing(mode: 2)),
  _e('S25-one', 'ENT: one test so far', (c) => const ProHearing(one: true)),
  _e('S26', 'Ophthalmology: vision and pressure for each eye', (c) => const ProEyes()),
  _e('S26-logmar', 'Ophthalmology: vision in logMAR', (c) => const ProEyes(logmar: true)),
  _e('S26-first', 'Ophthalmology: a first visit', (c) => const ProEyes(first: true)),
  _e('S27', 'Plastic surgery: six angles, side by side', (c) => const ProPhotos()),
  _e('S27-consent', 'Plastic surgery: today’s yes first', (c) => const ProPhotos(consent: PhotoYes.none)),
  _e('S27-camera', 'Plastic surgery: line up with the outline', (c) => const ProPhotos(camera: 4)),
  _e('S27-first', 'Plastic surgery: a first visit’s camera', (c) => const ProPhotos(camera: 0, first: true)),
  _e('S28', 'Gastroenterology: the scope report in MST terms', (c) => const ProScope()),
  _e('S28-said', 'Gastroenterology: as you said it', (c) => const ProScope(said: true)),
  _e('S28-signed', 'Gastroenterology: the report signed', (c) => const ProScope(signed: true)),
  _e('S29', 'Anaesthesia: the pre-anaesthetic check', (c) => const ProPreAnaesthetic()),
  _e('S29-signed', 'Anaesthesia: the check signed', (c) => const ProPreAnaesthetic(signed: true)),
  _e('S30', 'Emergency: the triage board', (c) => const ProTriage()),
  _e('S30-stale', 'Emergency: the ER board not answering', (c) => const ProTriage(stale: true)),
  _e('S31', 'Dermatology: pins and their photo timeline', (c) => const ProSkin()),
  _e('S31-back', 'Dermatology: the back', (c) => const ProSkin(back: true)),
  _e('S31-none', 'Dermatology: no pins yet', (c) => const ProSkin(none: true)),
  _e('S32', 'Psychiatry: questionnaires over time', (c) => const ProPsychiatry()),
  _e('S32-item9', 'Psychiatry: item 9 above zero', (c) => const ProPsychiatry(item9: true)),
  _e('S32-notes', 'Psychiatry: private notes opened', (c) => const ProPsychiatry(notes: true)),
  _e('S33', 'Rehab: the Barthel Index, half scored', (c) => const ProRehab()),
  _e('S33-done', 'Rehab: the Barthel Index, all ten scored', (c) => const ProRehab(done: true)),
  _e('S34', 'Sports medicine: return to play, stage by stage', (c) => const ProReturnToPlay()),
  _e('S34-back', 'Sports medicine: his words say it came back', (c) => const ProReturnToPlay(back: true)),
  _e('S35', 'Radiology: dictation to report', (c) => const ProRadiology()),
  _e('S35-critical', 'Radiology: a critical finding in the chain', (c) => const ProRadiology(critical: true)),
  _e('S35-signed', 'Radiology: the report signed', (c) => const ProRadiology(signed: true)),
  _e('S36', 'Pathology: the sign-off queue', (c) => const ProSignOff()),
  _e('S36-empty', 'Pathology: nothing to sign', (c) => const ProSignOff(empty: true)),
  _e('S37', 'Dentistry: the tooth chart and plan', (c) => const ProTeeth()),
  _e('S37-sent', 'Dentistry: the plan sent for her yes', (c) => const ProTeeth(sent: true)),
  _e('S38', 'Ayurveda: Prakriti and the pad', (c) => const ProAyurveda()),
  _e('S38-signed', 'Ayurveda: the prescription signed', (c) => const ProAyurveda(signed: true)),
  _e('S39', 'Homoeopathy: case notes and the potency log', (c) => const ProHomoeopathy()),
  _e('S39-signed', 'Homoeopathy: today’s remedy signed', (c) => const ProHomoeopathy(signed: true)),
  _e('S42', 'Optometry: refraction to a glasses prescription', (c) => const ProRefraction()),
  _e('S42-sent', 'Optometry: signed and sent with his yes', (c) => const ProRefraction(sent: true)),
  _e('S41', 'Clinical psychology: notes locked with her key', (c) => const ProTherapyNotes()),
  _e('S41-open', 'Clinical psychology: notes opened with her key', (c) => const ProTherapyNotes(open: true)),
  _e('S41-key', 'Clinical psychology: setting up her key', (c) => const ProTherapyNotes(firstTime: true)),
  _e('S40', 'Physiotherapy: his home exercises and ticks', (c) => const ProPhysio()),
  _e('S40-new', 'Physiotherapy: a new home plan', (c) => const ProPhysio(fresh: true)),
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
  static const fullLine = 'OHIF opens every series from the hospital’s PACS once ApneDoctors OS connects it.';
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

// ---------------------------------------------------------------------------------------------------------------- S20

enum BankState { matching, reserved, short }

typedef CountSeries = ({String name, String unit, double low, double high, List<double> values, int decimals});

typedef Transfusion = ({String when, String what, String where, String note});

abstract final class BloodWords {
  static const title = 'Blood counts and transfusions';
  static const who = 'Fatima Shaikh, 34 · B+';
  static const away = 'While you were away: the blood bank received her sample at 9:40 am.';
  static const dates = ['4 July', '1 Aug', '28 Aug', '25 Sept', '23 Oct', '20 Nov', '7 Dec'];
  static const lab = 'CIMS laboratory';
  static const series = <CountSeries>[
    (
      name: 'Haemoglobin',
      unit: 'g/dL',
      low: 12.0,
      high: 15.5,
      values: [8.6, 8.9, 8.4, 8.8, 8.5, 8.7, 8.3],
      decimals: 1,
    ),
    (
      name: 'Platelets',
      unit: 'lakh/cumm',
      low: 1.5,
      high: 4.1,
      values: [2.4, 2.6, 2.2, 2.5, 2.3, 2.7, 2.4],
      decimals: 1,
    ),
    (
      name: 'WBC',
      unit: '/cumm',
      low: 4000,
      high: 11000,
      values: [6800, 7200, 6400, 7000, 6600, 7400, 6900],
      decimals: 0,
    ),
  ];
  static const yourLine = 9.0;
  static const yourLineLabel = 'Your line for planning: Hb 9.0 · set 2 Oct';
  static String range(CountSeries s) => 'The lab’s range ${_f(s.low, s.decimals)}–${_f(s.high, s.decimals)} ${s.unit}';
  static String mark(CountSeries s, double v) => v < s.low ? 'L' : (v > s.high ? 'H' : '');
  static String _f(double v, int d) => d == 0 ? _thousands(v.round()) : v.toStringAsFixed(d);
  static String _thousands(num v) {
    final n = v.round();
    final t = '$n';
    return t.length > 3 ? '${t.substring(0, t.length - 3)},${t.substring(t.length - 3)}' : t;
  }

  /// What the chart shows: the values, her line, and the nearer edge of the lab's range (both edges when the values sit
  /// inside it), with room above and below.
  static (double, double) domain(CountSeries s, double? line) {
    final vs = s.values;
    final pts = [...vs, ?line];
    if (vs.every((v) => v < s.low)) {
      pts.add(s.low);
    } else if (vs.every((v) => v > s.high)) {
      pts.add(s.high);
    } else {
      pts.addAll([s.low, s.high]);
    }
    final lo = pts.reduce(math.min);
    final hi = pts.reduce(math.max);
    final pad = (hi - lo) * .18;
    return (lo - pad, hi + pad);
  }

  static String value(CountSeries s, double v) {
    final m = mark(s, v);
    return '${_f(v, s.decimals)} ${s.unit}${m.isEmpty ? '' : ' · $m'}';
  }

  static const plans = 'Transfusion plans';
  static const planned = (
    when: 'Thu 10 Dec',
    what: '2 units packed red cells',
    where: 'Day care, bed 4',
    note: 'Planned by you, 7 Dec',
  );
  static const given = <Transfusion>[
    (
      when: '12 Nov',
      what: '2 units packed red cells',
      where: 'Day care, bed 2',
      note: 'Given, as Nurse Rekha recorded · bags BB-24871, BB-24872',
    ),
    (
      when: '15 Oct',
      what: '2 units packed red cells',
      where: 'Day care, bed 4',
      note: 'Given, as Nurse Rekha recorded · bags BB-23110, BB-23111',
    ),
  ];
  static const bank = 'CIMS blood bank';
  static const steps = ['Request sent', 'Sample received', 'Cross-matched', 'Units reserved'];
  static List<String?> times(BankState s) => switch (s) {
    BankState.matching => ['8 Dec, 9:10 am, by you', '9:40 am', null, null],
    BankState.reserved => ['8 Dec, 9:10 am, by you', '9:40 am', '11:05 am', '11:20 am'],
    BankState.short => ['8 Dec, 9:10 am, by you', '9:40 am', '11:05 am', null],
  };
  static const reserved = '2 units B+ reserved · bags BB-25102, BB-25103 · held till Thu 10 Dec, 6 pm';
  static const shortWords =
      '“One unit of B+ is cross-matched. The second comes from the regional bank tomorrow morning.”';
  static const shortFrom = 'CIMS blood bank, 11:20 am';
  static const move = 'Move the plan to Fri 11 Dec';
  static const moved = 'Moved to Fri 11 Dec. The blood bank has the new date.';
  static const reply = 'Reply to the blood bank';
  static const replied = 'Sent to the blood bank';
  static const another = 'Plan another';
  static const draft = 'Draft · not sent to the blood bank';
  static const send = 'Send the cross-match request';
  static const sent = 'Request sent just now. The blood bank’s steps show here as they report them.';
  static const products = ['Packed red cells', 'Platelets', 'Plasma'];
  static const days = ['Wed 9 Dec', 'Thu 10 Dec', 'Fri 11 Dec', 'Sat 12 Dec'];
  static const save = 'Save as a draft';
  static const rule = 'Counts as the lab printed them; steps as the blood bank reported them. The plans are yours.';
}

/// S20. Blood counts as printed, her own planning line, transfusion plans and the blood bank's cross-match steps.
class ProBlood extends StatefulWidget {
  const ProBlood({super.key, this.bank = BankState.matching});

  final BankState bank;

  @override
  State<ProBlood> createState() => _ProBloodState();
}

class _ProBloodState extends State<ProBlood> {
  var _series = 0;
  var _moved = false;
  String? _reply;
  Transfusion? _draft;
  var _draftSent = false;

  Future<void> _plan() => showPorcelainSheet<void>(
    context,
    title: BloodWords.another,
    builder: (context) => _PlanSheet(
      onSave: (t) => setState(() {
        _draft = t;
        _draftSent = false;
      }),
    ),
  );

  Future<void> _write() => showPorcelainSheet<void>(
    context,
    title: BloodWords.reply,
    builder: (context) => ProEditField(
      text: _reply ?? '',
      label: 'Send',
      onSave: (t) {
        if (t.trim().isNotEmpty) setState(() => _reply = t.trim());
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final s = BloodWords.series[_series];
    return DetailScaffold(
      title: BloodWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(BloodWords.who, bold: true), Txt.label(BloodWords.away, muted: true)],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, x) in BloodWords.series.indexed)
                    PzChip(x.name, on: _series == i, palette: p.palette, onTap: () => setState(() => _series = i)),
                ],
              ),
              const SizedBox(height: 14),
              Semantics(
                label: [for (final (i, v) in s.values.indexed) '${BloodWords.dates[i]}: ${BloodWords.value(s, v)}']
                    .join('. '),
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 190,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _CountTrend(
                          series: s,
                          line: _series == 0 ? BloodWords.yourLine : null,
                          ink: c.ink,
                          muted: c.muted,
                          hair: c.hairline,
                          band: c.stack1,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Txt.caption('${BloodWords.range(s)}, shaded. ${BloodWords.lab}, ${BloodWords.dates.first} to 7 Dec.'),
              if (_series == 0) Txt.caption('Dashed: ${BloodWords.yourLineLabel}.'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Txt.label('Latest, 7 Dec', muted: true),
                  KindPill(label: BloodWords.value(s, s.values.last), palette: p.palette),
                ],
              ),
            ],
          ),
        ),
        Section(
          BloodWords.plans,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_draft case final d?) ...[_draftCard(context, d), const SizedBox(height: 12)],
              _plannedCard(context),
              const SizedBox(height: 12),
              PorcelainCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, t) in BloodWords.given.indexed) ...[
                      if (i > 0)
                        Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
                      Txt.sub('${t.when} · ${t.what}', bold: true),
                      Txt.label(t.where, muted: true),
                      Txt.caption(t.note),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(label: BloodWords.another, tone: CapsuleTone.white, onPressed: _plan),
              ),
            ],
          ),
        ),
        Txt.label(BloodWords.rule, muted: true),
      ],
    );
  }

  Widget _plannedCard(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final t = BloodWords.planned;
    final times = BloodWords.times(widget.bank);
    final short = widget.bank == BankState.short && !_moved;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: short ? c.warning : c.hairlineStrong, width: short ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub('${_moved ? 'Fri 11 Dec' : t.when} · ${t.what}', bold: true),
          Txt.label(t.where, muted: true),
          Txt.caption(t.note),
          const SizedBox(height: 12),
          Txt.label('Cross-match · ${BloodWords.bank}', bold: true),
          const SizedBox(height: 6),
          for (final (i, step) in BloodWords.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: CheckBead(times[i] != null ? Check.done : (short && i == 3 ? Check.missing : Check.waiting)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 0,
                      children: [
                        Txt.sub(step, bold: times[i] != null),
                        Txt.label(times[i] ?? (short && i == 3 ? 'Not yet' : 'Waiting'), muted: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (widget.bank == BankState.reserved) ...[const SizedBox(height: 10), TakenPill(label: BloodWords.reserved)],
          if (widget.bank == BankState.short) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(PorcelainSpace.s4),
              decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(BloodWords.shortWords, style: PorcelainText.body.copyWith(color: c.ink)),
                  Txt.caption(BloodWords.shortFrom),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_moved)
              TakenPill(label: BloodWords.moved)
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  CapsuleButton(label: BloodWords.move, onPressed: () => setState(() => _moved = true)),
                  CapsuleButton(label: BloodWords.reply, tone: CapsuleTone.white, onPressed: _write),
                ],
              ),
            if (_reply case final r?) ...[
              const SizedBox(height: 10),
              Txt.label('${BloodWords.replied}: “$r”', muted: true),
            ],
          ],
        ],
      ),
    );
  }

  Widget _draftCard(BuildContext context, Transfusion d) {
    final c = Porcelain.of(context).colors;
    return DashedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub('${d.when} · ${d.what}', bold: true),
          Txt.label(d.where, muted: true),
          const SizedBox(height: 4),
          if (_draftSent)
            TakenPill(label: BloodWords.sent)
          else ...[
            Txt.label(BloodWords.draft, bold: true, color: c.warningDeep),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(label: BloodWords.send, onPressed: () => setState(() => _draftSent = true)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A new plan: what, how many units, which day. Saved only as a draft; nothing goes to the blood bank from here.
class _PlanSheet extends StatefulWidget {
  const _PlanSheet({required this.onSave});

  final ValueChanged<Transfusion> onSave;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  int? _product;
  var _units = 1;
  int? _day;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ready = _product != null && _day != null;
    Widget step(String label, String glyph, int to) => Pressable(
      onTap: to < 1 || to > 4 ? null : () => setState(() => _units = to),
      semanticLabel: label,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: c.hairlineStrong),
        ),
        child: Text(glyph, style: PorcelainText.title.copyWith(color: c.ink, height: 1)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label('What', bold: true),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, x) in BloodWords.products.indexed)
              PzChip(x, on: _product == i, palette: p.palette, onTap: () => setState(() => _product = i)),
          ],
        ),
        const SizedBox(height: 16),
        Txt.label('Units', bold: true),
        const SizedBox(height: 8),
        Semantics(
          value: '$_units',
          increasedValue: _units < 4 ? '${_units + 1}' : null,
          decreasedValue: _units > 1 ? '${_units - 1}' : null,
          onIncrease: _units < 4 ? () => setState(() => _units++) : null,
          onDecrease: _units > 1 ? () => setState(() => _units--) : null,
          child: Row(
            children: [
              step('Fewer units', '−', _units - 1),
              SizedBox(
                width: 56,
                child: Text(
                  '$_units',
                  textAlign: TextAlign.center,
                  style: PorcelainText.title.copyWith(color: c.ink),
                ),
              ),
              step('More units', '+', _units + 1),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Txt.label('When', bold: true),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, x) in BloodWords.days.indexed)
              PzChip(x, on: _day == i, palette: p.palette, onTap: () => setState(() => _day = i)),
          ],
        ),
        const SizedBox(height: 20),
        CapsuleButton(
          label: BloodWords.save,
          large: true,
          expand: true,
          onPressed: ready
              ? () {
                  widget.onSave((
                    when: BloodWords.days[_day!],
                    what: '$_units ${_units == 1 ? 'unit' : 'units'} ${BloodWords.products[_product!].toLowerCase()}',
                    where: 'Day care',
                    note: 'Planned by you, 8 Dec',
                  ));
                  Navigator.of(context).pop();
                }
              : null,
        ),
      ],
    );
  }
}

/// Counts over time as dots joined in ink, every value labelled; the lab's range as a soft band; her own line dashed.
class _CountTrend extends CustomPainter {
  _CountTrend({
    required this.series,
    required this.line,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.band,
    required this.text,
  });

  final CountSeries series;
  final double? line;
  final Color ink;
  final Color muted;
  final Color hair;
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
    final chart = Rect.fromLTRB(10, lh + 8, size.width - 10, size.height - lh - 8);
    final vs = series.values;
    final (lo, hi) = BloodWords.domain(series, line);
    double y(double v) => chart.bottom - chart.height * (v - lo) / (hi - lo);
    double x(int i) => chart.left + chart.width * i / (vs.length - 1);
    final shown = Rect.fromLTRB(chart.left, y(series.high), chart.right, y(series.low)).intersect(chart);
    if (shown.height > 0) {
      canvas.drawRect(shown, Paint()..color = band);
      final f = series.decimals == 0 ? BloodWords._thousands : (double v) => v.toStringAsFixed(series.decimals);
      final t = _t(
        y(series.high) < chart.top
            ? 'Lab’s range from ${f(series.low)}'
            : (y(series.low) > chart.bottom ? 'Lab’s range up to ${f(series.high)}' : 'Lab’s range'),
        muted,
      );
      final inside = shown.height >= t.height + 6;
      t.paint(
        canvas,
        Offset(
          chart.left + 6,
          inside ? shown.center.dy - t.height / 2 : math.min(shown.bottom + 2, chart.bottom - t.height),
        ),
      );
    }
    if (line case final l?) {
      final ly = y(l);
      for (var xx = chart.left; xx < chart.right; xx += 8) {
        canvas.drawLine(
          Offset(xx, ly),
          Offset(math.min(xx + 4, chart.right), ly),
          Paint()
            ..color = ink
            ..strokeWidth = 1.2,
        );
      }
    }
    final path = Path();
    for (final (i, v) in vs.indexed) {
      i == 0 ? path.moveTo(x(i), y(v)) : path.lineTo(x(i), y(v));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final (i, v) in vs.indexed) {
      final o = Offset(x(i), y(v));
      canvas.drawCircle(o, 4.5, Paint()..color = ink);
      if (i.isEven || i == vs.length - 1) {
        final t = _t(series.decimals == 0 ? BloodWords._thousands(v.round()) : v.toStringAsFixed(series.decimals), ink);
        final above = o.dy - t.height - 6;
        final crosses = line != null && y(line!) > above - 2 && y(line!) < o.dy;
        t.paint(
          canvas,
          Offset((o.dx - t.width / 2).clamp(0, size.width - t.width), above < 0 || crosses ? o.dy + 6 : above),
        );
      }
    }
    final a = _t(BloodWords.dates.first, muted);
    final b = _t(BloodWords.dates.last, muted);
    a.paint(canvas, Offset(chart.left - 4, chart.bottom + 6));
    b.paint(canvas, Offset(chart.right - b.width + 4, chart.bottom + 6));
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      Paint()
        ..color = hair
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_CountTrend old) => old.series != series || old.line != line || old.ink != ink || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S21

typedef Cycle = ({int n, DateTime day, String? note});

typedef DiaryAnswer = ({DateTime at, String what, String severity, String? often, String? words});

abstract final class ChemoWords {
  static const title = 'Cycles, labs and her diary';
  static const who = 'Rekha Joshi, 52';
  static const regimen = 'Your regimen: 6 cycles, every 21 days, day 1 in day care';
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'June', 'July', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
  static String day(DateTime d) => '${d.day} ${months[d.month - 1]}';
  static final today = DateTime(2026, 12, 8);
  static final cycles = <Cycle>[
    (n: 1, day: DateTime(2026, 9, 1), note: null),
    (n: 2, day: DateTime(2026, 9, 22), note: null),
    (n: 3, day: DateTime(2026, 10, 13), note: null),
    (n: 4, day: DateTime(2026, 11, 6), note: 'Moved by you from 3 Nov'),
    (n: 5, day: DateTime(2026, 11, 27), note: null),
    (n: 6, day: DateTime(2026, 12, 18), note: null),
  ];
  static String next(Cycle c) => 'Next: cycle ${c.n}, Fri ${day(c.day)}';
  static const doneLine = 'All 6 cycles given as you set them. No labs due.';
  static const labs = 'Before cycle 6';
  static const protocol = 'Your protocol: within 72 hours before day 1';
  static const window = 'Due 15–17 Dec';
  static const labList = ['Complete blood count', 'Creatinine', 'Liver function tests'];
  static const slip = 'Send her the lab slip';
  static const slipSent = 'Sent to her app. She picks the lab and the time.';
  static const diary = 'Her diary';
  static const style =
      'Asked in the style of PRO-CTCAE (US National Cancer Institute), free to use under its terms. Her answers, in its '
      'words.';
  static const reached = 'Reached you at';
  static const reply = 'Reply in her app';
  static const replied = 'Sent to her app';
  static const call = 'Call her';
  static const phone = '9825012345';
  static const screened = 'Her words were screened on her phone. She was shown these first:';
  static const rule = 'Cycles as you set them; her answers in her own words. Nothing here grades or reads them.';

  static final answers = <DiaryAnswer>[
    (
      at: DateTime(2026, 12, 7, 6, 12),
      what: 'Nausea',
      severity: 'Severe',
      often: 'Frequently',
      words: '“Couldn’t keep water down since last night.”',
    ),
    (
      at: DateTime(2026, 12, 6, 20, 30),
      what: 'Fatigue',
      severity: 'Moderate',
      often: null,
      words: '“Slept most of the afternoon.”',
    ),
    (at: DateTime(2026, 12, 5, 9, 0), what: 'Mouth or throat sores', severity: 'Mild', often: null, words: null),
    (at: DateTime(2026, 12, 2, 8, 40), what: 'Nausea', severity: 'Mild', often: 'Occasionally', words: null),
    (
      at: DateTime(2026, 11, 30, 21, 10),
      what: 'Numbness or tingling in hands or feet',
      severity: 'Mild',
      often: null,
      words: null,
    ),
  ];
  static final crisisAnswer = (
    at: DateTime(2026, 12, 7, 23, 40),
    what: 'Sad or unhappy feelings',
    severity: 'Very severe',
    often: 'Almost constantly',
    words: '“I can’t do this anymore. I want to end it.”',
  );

  /// Severe and very severe answers come first, newest first among them; then the rest, newest first.
  static List<DiaryAnswer> ordered(List<DiaryAnswer> all) {
    bool heavy(DiaryAnswer a) => a.severity == 'Severe' || a.severity == 'Very severe';
    final list = [...all]..sort((a, b) => b.at.compareTo(a.at));
    return [...list.where(heavy), ...list.where((a) => !heavy(a))];
  }

  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }
}

/// S21. The cycles on a line, the labs before the next one, and her side-effect diary.
class ProChemo extends ConsumerStatefulWidget {
  const ProChemo({super.key, this.crisis = false, this.done = false});

  final bool crisis;
  final bool done;

  @override
  ConsumerState<ProChemo> createState() => _ProChemoState();
}

class _ProChemoState extends ConsumerState<ProChemo> {
  var _slip = false;
  final _replies = <DateTime, String>{};

  Future<void> _reply(DiaryAnswer a) => showPorcelainSheet<void>(
    context,
    title: ChemoWords.reply,
    builder: (context) => ProEditField(
      text: _replies[a.at] ?? '',
      label: 'Send',
      onSave: (t) {
        if (t.trim().isNotEmpty) setState(() => _replies[a.at] = t.trim());
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final next = widget.done ? null : ChemoWords.cycles.firstWhere((x) => x.day.isAfter(ChemoWords.today));
    final all = [...ChemoWords.answers, if (widget.crisis) ChemoWords.crisisAnswer];
    final ordered = ChemoWords.ordered(all);
    return DetailScaffold(
      title: ChemoWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(ChemoWords.who, bold: true),
          Txt.label(ChemoWords.regimen, muted: true),
          Txt.label(next == null ? ChemoWords.doneLine : ChemoWords.next(next), bold: true),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: [
                  for (final x in ChemoWords.cycles)
                    'Cycle ${x.n}, ${ChemoWords.day(x.day)}, ${widget.done || x.day.isBefore(ChemoWords.today) ? 'given' : 'to come'}',
                ].join('. '),
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 64 + 2.8 * MediaQuery.textScalerOf(context).scale(12).clamp(12, 15),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _CycleLine(
                          cycles: ChemoWords.cycles,
                          given: widget.done
                              ? 6
                              : ChemoWords.cycles.where((x) => x.day.isBefore(ChemoWords.today)).length,
                          ink: c.ink,
                          muted: c.muted,
                          hair: c.hairlineStrong,
                          fill: p.palette.fill,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              for (final x in ChemoWords.cycles)
                if (x.note != null) Txt.caption('Cycle ${x.n}, ${ChemoWords.day(x.day)}: ${x.note}.'),
            ],
          ),
        ),
        if (next != null)
          Section(
            ChemoWords.labs,
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Txt.sub(ChemoWords.window, bold: true),
                  Txt.label(ChemoWords.protocol, muted: true),
                  const SizedBox(height: 6),
                  for (final l in ChemoWords.labList)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          CheckBead(_slip ? Check.waiting : Check.missing),
                          const SizedBox(width: 10),
                          Expanded(child: Txt.sub(l)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_slip)
                    TakenPill(label: ChemoWords.slipSent)
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(label: ChemoWords.slip, onPressed: () => setState(() => _slip = true)),
                    ),
                ],
              ),
            ),
          ),
        Section(
          ChemoWords.diary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, a) in ordered.indexed) ...[if (i > 0) const SizedBox(height: 10), _answer(context, a)],
              const SizedBox(height: 10),
              Txt.caption(ChemoWords.style),
            ],
          ),
        ),
        Txt.label(ChemoWords.rule, muted: true),
      ],
    );
  }

  Widget _answer(BuildContext context, DiaryAnswer a) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final heavy = a.severity == 'Severe' || a.severity == 'Very severe';
    final screened = a.words == null ? null : screenText(a.words!);
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: heavy ? c.warning : c.hairline, width: heavy ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Txt.sub(a.what, bold: true),
              KindPill(label: a.severity, palette: p.palette),
              if (a.often != null) KindPill(label: a.often!, palette: p.palette),
            ],
          ),
          const SizedBox(height: 2),
          Txt.caption(
            heavy
                ? '${ChemoWords.reached} ${ChemoWords.time(a.at)}, ${ChemoWords.day(a.at)}'
                : '${ChemoWords.day(a.at)}, ${ChemoWords.time(a.at)}',
          ),
          if (a.words != null) ...[
            const SizedBox(height: 6),
            Text(a.words!, style: PorcelainText.body.copyWith(color: c.ink)),
          ],
          if (screened != null) ...[
            const SizedBox(height: 10),
            Txt.label(ChemoWords.screened, bold: true, color: c.warningDeep),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final n in screened.calls) KindPill(label: n, palette: p.palette)],
            ),
          ],
          if (heavy) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (screened != null)
                  CapsuleButton(label: ChemoWords.call, onPressed: () => ref.read(diallerProvider)(ChemoWords.phone)),
                CapsuleButton(
                  label: ChemoWords.reply,
                  tone: screened != null ? CapsuleTone.white : CapsuleTone.ink,
                  onPressed: () => _reply(a),
                ),
              ],
            ),
            if (_replies[a.at] case final r?) ...[
              const SizedBox(height: 8),
              Txt.label('${ChemoWords.replied}: “$r”', muted: true),
            ],
          ],
        ],
      ),
    );
  }
}

/// The cycles as beads on a line: given ones filled in ink, the next one ringed in Pro's colour, those to come hollow;
/// each bead with its number and date.
class _CycleLine extends CustomPainter {
  _CycleLine({
    required this.cycles,
    required this.given,
    required this.ink,
    required this.muted,
    required this.hair,
    required this.fill,
    required this.text,
  });

  final List<Cycle> cycles;
  final int given;
  final Color ink;
  final Color muted;
  final Color hair;
  final Color fill;
  final TextScaler text;

  TextPainter _t(String s, Color color, {bool bold = false}) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(
        color: color,
        fontSize: text.scale(12).clamp(12, 15),
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final head = _t('C1', ink, bold: true);
    final cy = head.height + 22;
    const r = 11.0;
    final left = r + 6;
    final right = size.width - r - 6;
    double x(int i) => left + (right - left) * i / (cycles.length - 1);
    final widest = cycles.map((c) => _t(ChemoWords.day(c.day), ink).width).reduce(math.max);
    final stagger = widest + 6 > (right - left) / (cycles.length - 1);
    canvas.drawLine(
      Offset(left, cy),
      Offset(right, cy),
      Paint()
        ..color = hair
        ..strokeWidth = 2,
    );
    if (given > 1) {
      canvas.drawLine(
        Offset(left, cy),
        Offset(x(math.min(given, cycles.length) - 1), cy),
        Paint()
          ..color = ink
          ..strokeWidth = 2.5,
      );
    }
    for (final (i, c) in cycles.indexed) {
      final o = Offset(x(i), cy);
      final isNext = i == given;
      if (i < given) {
        canvas.drawCircle(o, r, Paint()..color = ink);
      } else {
        if (isNext) canvas.drawCircle(o, r + 6, Paint()..color = fill);
        canvas.drawCircle(o, r, Paint()..color = const Color(0x00000000));
        canvas.drawCircle(
          o,
          r,
          Paint()
            ..color = isNext ? ink : hair
            ..style = PaintingStyle.stroke
            ..strokeWidth = isNext ? 2.5 : 1.6,
        );
      }
      final n = _t('C${c.n}', i < given || isNext ? ink : muted, bold: true);
      n.paint(canvas, Offset((o.dx - n.width / 2).clamp(0, size.width - n.width), 0));
      final d = _t(ChemoWords.day(c.day), i < given || isNext ? ink : muted);
      final low = stagger && i.isOdd ? d.height + 2 : 0.0;
      d.paint(canvas, Offset((o.dx - d.width / 2).clamp(0, size.width - d.width), cy + r + 10 + low));
    }
  }

  @override
  bool shouldRepaint(_CycleLine old) => old.given != given || old.ink != ink || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S22

typedef IcuBed = ({
  int bed,
  String? who,
  int? day,
  String? support,
  String? setting,
  List<(String, String)>? vitals,
  int? chartedMin,
  String? empty,
});

typedef MonitorAlert = ({int bed, int atMin, String words, String from, String? ackBy, int? ackMin});

abstract final class IcuWords {
  static const title = 'ICU bed board';
  static const ward = 'ICU 2, Apollo Hospitals · 8 beds · 6 in use';
  static const away = 'While you were away: Nurse Ravi took 2 alerts. One is open.';
  static const now = 19 * 60 + 40;
  static const interval = 60;
  static const intervalLine = 'ICU 2 charts vitals every hour.';
  static String time(int m) {
    final h = (m ~/ 60) % 12 == 0 ? 12 : (m ~/ 60) % 12;
    return '$h:${(m % 60).toString().padLeft(2, '0')} ${m < 720 ? 'am' : 'pm'}';
  }

  static String support(IcuBed b) => b.setting == null ? b.support! : '${b.support}, ${b.setting}';
  static String vitals(IcuBed b) => [for (final (k, v) in b.vitals!) '$k $v'].join(', ');

  static bool late(IcuBed b) => b.chartedMin != null && now - b.chartedMin! > 2 * interval;
  static String charted(IcuBed b) {
    final ago = (now - b.chartedMin!) ~/ 60;
    return late(b) ? 'Charted ${time(b.chartedMin!)}, $ago hours ago' : 'Charted ${time(b.chartedMin!)}';
  }

  static const beds = <IcuBed>[
    (
      bed: 1,
      who: 'Suresh Nair, 58',
      day: 3,
      support: 'Ventilator',
      setting: 'SIMV',
      vitals: [('HR', '96'), ('BP', '118/72'), ('SpO2', '95%')],
      chartedMin: 19 * 60,
      empty: null,
    ),
    (
      bed: 2,
      who: 'Anita Desai, 44',
      day: 1,
      support: 'Oxygen by mask',
      setting: '6 L/min',
      vitals: [('HR', '104'), ('BP', '132/80'), ('SpO2', '92%')],
      chartedMin: 19 * 60,
      empty: null,
    ),
    (
      bed: 3,
      who: 'Harish Rao, 71',
      day: 6,
      support: 'Ventilator',
      setting: 'pressure support',
      vitals: [('HR', '88'), ('BP', '108/64'), ('SpO2', '96%')],
      chartedMin: 19 * 60,
      empty: null,
    ),
    (
      bed: 4,
      who: 'Meena Kulkarni, 63',
      day: 2,
      support: 'Oxygen by prongs',
      setting: '2 L/min',
      vitals: [('HR', '82'), ('BP', '126/78'), ('SpO2', '97%')],
      chartedMin: 16 * 60 + 10,
      empty: null,
    ),
    (
      bed: 5,
      who: 'Vikram Joshi, 35',
      day: 1,
      support: 'Ventilator',
      setting: 'assist control',
      vitals: [('HR', '128'), ('BP', '140/86'), ('SpO2', '94%')],
      chartedMin: 19 * 60,
      empty: null,
    ),
    (
      bed: 6,
      who: null,
      day: null,
      support: null,
      setting: null,
      vitals: null,
      chartedMin: null,
      empty: 'Cleaned 6:10 pm, ready',
    ),
    (
      bed: 7,
      who: 'Farida Begum, 52',
      day: 4,
      support: 'Room air',
      setting: null,
      vitals: [('HR', '78'), ('BP', '122/76'), ('SpO2', '98%')],
      chartedMin: 19 * 60,
      empty: null,
    ),
    (
      bed: 8,
      who: null,
      day: null,
      support: null,
      setting: null,
      vitals: null,
      chartedMin: null,
      empty: 'Being cleaned since 6:40 pm',
    ),
  ];

  static const alerts = <MonitorAlert>[
    (bed: 2, atMin: 19 * 60 + 36, words: 'SpO2 LOW 88', from: 'Bedside monitor', ackBy: null, ackMin: null),
    (
      bed: 5,
      atMin: 19 * 60 + 21,
      words: 'HR HIGH 132',
      from: 'Bedside monitor',
      ackBy: 'Nurse Ravi',
      ackMin: 19 * 60 + 22,
    ),
    (
      bed: 1,
      atMin: 19 * 60 + 5,
      words: 'PEAK PRESSURE HIGH',
      from: 'Ventilator',
      ackBy: 'Nurse Ravi',
      ackMin: 19 * 60 + 5,
    ),
  ];
  static const alertsTitle = 'Alerts from the monitors';
  static const limits = 'In each monitor’s own words. The alarm limits are the monitors’, as the ward set them.';
  static const take = 'I’m on it';
  static String taken(int m) => 'You took it at ${time(m)}. The nurse at the bed sees that.';
  static const quietLine = 'No open alerts. 14 today, every one taken.';
  static const offTitle = 'Monitors aren’t connected yet';
  static const offLine =
      'Alerts show here once the hospital’s device gateway sends them to ApneDoctors OS. Nothing is shown until then.';
  static const bedsTitle = 'Beds';
  static const handover = 'Write the handover';
  static const rule = 'Key lines as charted, with their times. Nothing here reads or grades them.';

  /// Open alerts first, newest first; then the taken ones, newest first.
  static List<MonitorAlert> ordered(List<MonitorAlert> all, Set<int> taken) {
    bool open(MonitorAlert a) => a.ackBy == null && !taken.contains(a.atMin);
    final l = [...all]..sort((a, b) => b.atMin.compareTo(a.atMin));
    return [...l.where(open), ...l.where((a) => !open(a))];
  }
}

/// S22. The ICU bed board and the monitors' alerts.
class ProIcu extends StatefulWidget {
  const ProIcu({super.key, this.quiet = false, this.gateway = true});

  final bool quiet;
  final bool gateway;

  @override
  State<ProIcu> createState() => _ProIcuState();
}

class _ProIcuState extends State<ProIcu> {
  final _taken = <int>{};

  List<MonitorAlert> get _alerts => !widget.gateway
      ? const []
      : widget.quiet
      ? [
          for (final a in IcuWords.alerts)
            if (a.ackBy != null) a,
        ]
      : IcuWords.alerts;

  bool _open(int bed) => _alerts.any((a) => a.bed == bed && a.ackBy == null && !_taken.contains(a.atMin));

  Future<void> _bed(IcuBed b) => showPorcelainSheet<void>(
    context,
    title: 'Bed ${b.bed} · ${b.who}',
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label('Day ${b.day} in ICU 2', muted: true),
          const SizedBox(height: 10),
          _IcuLines(b, big: true),
          Txt.label(IcuWords.charted(b), color: IcuWords.late(b) ? c.warningDeep : null, muted: !IcuWords.late(b)),
          for (final a in _alerts.where((a) => a.bed == b.bed)) ...[
            const SizedBox(height: 10),
            Txt.label('${IcuWords.time(a.atMin)} · ${a.from}: ${a.words}', muted: true),
          ],
          const SizedBox(height: 16),
          CapsuleButton(
            label: IcuWords.handover,
            expand: true,
            onPressed: () {
              Navigator.of(context).pop();
              to(this.context, 'S16');
            },
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ordered = IcuWords.ordered(_alerts, _taken);
    final open = ordered.where((a) => a.ackBy == null && !_taken.contains(a.atMin)).toList();
    return DetailScaffold(
      title: IcuWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(IcuWords.ward, bold: true),
          if (widget.gateway && !widget.quiet) Txt.label(IcuWords.away, muted: true),
        ],
      ),
      sections: [
        Section(
          IcuWords.alertsTitle,
          child: !widget.gateway
              ? SoonCard(title: IcuWords.offTitle, line: IcuWords.offLine)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (open.isEmpty)
                      PorcelainCard(child: Txt.sub(IcuWords.quietLine, bold: true))
                    else
                      for (final a in open) ...[_alert(context, a, open: true), const SizedBox(height: 10)],
                    if (open.isEmpty) const SizedBox(height: 10),
                    PorcelainCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, a) in ordered.where((a) => !open.contains(a)).indexed) ...[
                            if (i > 0)
                              Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                            _alert(context, a, open: false),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Txt.caption(IcuWords.limits),
                  ],
                ),
        ),
        Section(
          IcuWords.bedsTitle,
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = MediaQuery.textScalerOf(context).scale(16) < 24 && box.maxWidth >= 320;
              final w = wide ? (box.maxWidth - 10) / 2 : box.maxWidth;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.label(IcuWords.intervalLine, muted: true),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [for (final b in IcuWords.beds) SizedBox(width: w, child: _tile(context, b))],
                  ),
                ],
              );
            },
          ),
        ),
        Txt.label(IcuWords.rule, muted: true),
      ],
    );
  }

  Widget _alert(BuildContext context, MonitorAlert a, {required bool open}) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mine = _taken.contains(a.atMin);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (open) const LiveDot(),
            KindPill(label: 'Bed ${a.bed}', palette: p.palette),
            Txt.sub(a.words, bold: true),
          ],
        ),
        const SizedBox(height: 2),
        Txt.caption('${IcuWords.time(a.atMin)} · ${a.from}'),
        if (open) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: IcuWords.take, onPressed: () => setState(() => _taken.add(a.atMin))),
          ),
        ] else
          Txt.label(
            mine ? IcuWords.taken(IcuWords.now) : 'Taken by ${a.ackBy} at ${IcuWords.time(a.ackMin!)}',
            muted: true,
          ),
      ],
    );
    if (!open) return body;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: c.warning, width: 1.5),
      ),
      child: body,
    );
  }

  Widget _tile(BuildContext context, IcuBed b) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final alert = _open(b.bed);
    final grow = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final number = Container(
      width: 34 * grow,
      height: 34 * grow,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: b.who == null ? c.stack1 : p.palette.fill, shape: BoxShape.circle),
      child: Text(
        '${b.bed}',
        style: PorcelainText.row.copyWith(
          color: b.who == null ? c.muted : p.palette.deep,
          height: 1,
          fontSize: PorcelainText.row.fontSize! * grow,
        ),
        textScaler: TextScaler.noScaling,
      ),
    );
    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [number, const Spacer(), if (alert) const LiveDot()]),
        const SizedBox(height: 10),
        if (b.who == null) ...[
          Txt.sub('Empty', bold: true, muted: true),
          Txt.caption(b.empty!),
        ] else ...[
          Txt.sub(b.who!, bold: true),
          Txt.caption('Day ${b.day}'),
          const SizedBox(height: 6),
          _IcuLines(b),
          const SizedBox(height: 4),
          Text(
            IcuWords.charted(b),
            style: PorcelainText.caption.copyWith(color: IcuWords.late(b) ? c.warningDeep : c.muted),
          ),
        ],
      ],
    );
    return Pressable(
      onTap: b.who == null ? null : () => _bed(b),
      semanticLabel: b.who == null
          ? 'Bed ${b.bed}, empty. ${b.empty}'
          : 'Bed ${b.bed}, ${b.who}. ${IcuWords.support(b)}. ${IcuWords.vitals(b)}. '
                '${IcuWords.charted(b)}${alert ? '. An alert is open' : ''}',
      child: Container(
        padding: const EdgeInsets.all(PorcelainSpace.s4),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(
            color: alert ? c.warning : (IcuWords.late(b) ? c.warning : c.hairline),
            width: alert ? 1.5 : 1,
          ),
        ),
        child: inner,
      ),
    );
  }
}

/// A bed's support and key lines, each piece whole on its line: "6 L/min" never breaks at its slash.
class _IcuLines extends StatelessWidget {
  const _IcuLines(this.b, {this.big = false});

  final IcuBed b;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final base = (big ? PorcelainText.sub : PorcelainText.label).copyWith(color: c.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          children: [
            Text(b.setting == null ? b.support! : '${b.support},', style: base),
            if (b.setting != null) Text(b.setting!, style: base),
          ],
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 12,
          runSpacing: 2,
          children: [
            for (final (k, v) in b.vitals!)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$k ',
                      style: TextStyle(color: c.muted),
                    ),
                    TextSpan(
                      text: v,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                style: base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S23

typedef PreOpItem = ({String what, bool who, Check state, String proof, String? act, String? acted, bool flips});
typedef PreOpCase = ({String time, String name, String short, String booked, List<PreOpItem> items});

abstract final class PreOpWords {
  static const title = 'Before theatre';
  static const list = 'Tomorrow · OT 3 · Wed 9 Dec';
  static const away =
      'While you were away: the blood bank finished group and save for two of them, and the mesh was '
      'reserved.';
  static String left(int n) =>
      n == 0 ? 'Nothing left on your list.' : '$n ${n == 1 ? 'thing' : 'things'} left on your list.';
  static const listTitle = 'Your list';
  static const whoGroup = 'From the WHO checklist';
  static const ownGroup = 'Apollo’s own';
  static const ready = 'Ready for theatre. Every item proved.';
  static const theatre = 'Sign in, time out and sign out happen in theatre, with the team.';
  static const rule = 'Each tick comes from the event that proved it. Where no event can, it names who ticked it.';
  static const source = 'WHO Surgical Safety Checklist (2009), with the hospital’s own items.';
  static String booked(PreOpCase c) => 'As you booked it: ${c.booked}, ${c.time}';
  static int proved(PreOpCase c, Set<String> acted) => [
    for (final i in c.items)
      if (stateOf(c, i, acted) == Check.done) i,
  ].length;
  static Check stateOf(PreOpCase c, PreOpItem i, Set<String> acted) =>
      i.flips && acted.contains(key(c, i)) ? Check.done : i.state;
  static String key(PreOpCase c, PreOpItem i) => '${c.name}/${i.what}';

  static const cases = <PreOpCase>[
    (
      time: '8:30 am',
      name: 'Ramesh Patel, 47',
      short: 'Ramesh',
      booked: 'open mesh repair, right inguinal hernia',
      items: [
        (
          what: 'Consent signed',
          who: true,
          state: Check.done,
          proof: 'He signed on ApneDoctors, 7 Dec, 4:20 pm. Witness: Sister Leela.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Site marked: right side',
          who: true,
          state: Check.waiting,
          proof: 'Not marked yet. You mark it before he leaves the ward.',
          act: 'I’ve marked it',
          acted: 'Marked by you, 8 Dec, 7:40 pm.',
          flips: true,
        ),
        (
          what: 'Anaesthesia check',
          who: true,
          state: Check.done,
          proof: 'Dr Arvind Rao signed it, 7 Dec, 11:05 am.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Known allergy',
          who: true,
          state: Check.done,
          proof: 'None known. His card and the anaesthesia check agree.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Blood arranged',
          who: true,
          state: Check.done,
          proof: 'Blood bank: group and save done, 8 Dec, 10:12 am.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'CBC',
          who: false,
          state: Check.done,
          proof: 'Filed by Apollo Lab, 7 Dec, 6:40 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'ECG',
          who: false,
          state: Check.done,
          proof: 'Filed by Cardiology, 7 Dec, 12:15 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'PT/INR',
          who: false,
          state: Check.waiting,
          proof: 'Sample taken 8 Dec, 8:30 am. Not filed yet; the lab said by 9 pm.',
          act: 'Remind the lab',
          acted: 'You reminded them at 7:40 pm. It ticks itself when it’s filed.',
          flips: false,
        ),
        (
          what: 'Nothing by mouth from midnight',
          who: false,
          state: Check.waiting,
          proof: 'As you wrote. He confirms in his app at 6 am, and the ward nurse ticks it.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Mesh in OT stock',
          who: false,
          state: Check.done,
          proof: 'OT store reserved it, 8 Dec, 9:40 am.',
          act: null,
          acted: null,
          flips: false,
        ),
      ],
    ),
    (
      time: '10:30 am',
      name: 'Kavita Shah, 38',
      short: 'Kavita',
      booked: 'laparoscopic cholecystectomy',
      items: [
        (
          what: 'Consent signed',
          who: true,
          state: Check.missing,
          proof: 'Not signed. Sent to her app 7 Dec, 4:00 pm; opened, not signed.',
          act: 'Ask her again',
          acted: 'Asked again at 7:40 pm. It’s waiting in her app.',
          flips: false,
        ),
        (
          what: 'Site marked',
          who: true,
          state: Check.done,
          proof: 'Not needed for this procedure, as you set it when you booked.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Anaesthesia check',
          who: true,
          state: Check.done,
          proof: 'Dr Arvind Rao signed it, 8 Dec, 10:30 am.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Known allergy: penicillin',
          who: true,
          state: Check.done,
          proof: 'From her card. The anaesthesia check has it too.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Blood arranged',
          who: true,
          state: Check.done,
          proof: 'Blood bank: group and save done, 8 Dec, 11:02 am.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'CBC',
          who: false,
          state: Check.done,
          proof: 'Filed by Apollo Lab, 7 Dec, 7:05 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'LFT',
          who: false,
          state: Check.done,
          proof: 'Filed by Apollo Lab, 7 Dec, 7:05 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Ultrasound report',
          who: false,
          state: Check.done,
          proof: 'Filed by Radiology, 2 Dec, 3:30 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Nothing by mouth from midnight',
          who: false,
          state: Check.waiting,
          proof: 'As you wrote. She confirms in her app at 6 am, and the ward nurse ticks it.',
          act: null,
          acted: null,
          flips: false,
        ),
      ],
    ),
    (
      time: '12:30 pm',
      name: 'Imran Sheikh, 29',
      short: 'Imran',
      booked: 'excision of the lump, left forearm, under local',
      items: [
        (
          what: 'Consent signed',
          who: true,
          state: Check.done,
          proof: 'He signed on ApneDoctors, 6 Dec, 5:10 pm. Witness: Sister Leela.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Site marked: left forearm',
          who: true,
          state: Check.done,
          proof: 'Marked by you, 8 Dec, 6:15 pm.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Known allergy',
          who: true,
          state: Check.done,
          proof: 'None known. From his card.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Blood arranged',
          who: true,
          state: Check.done,
          proof: 'Not needed for this procedure, as you set it when you booked.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'CBC',
          who: false,
          state: Check.done,
          proof: 'Filed by Apollo Lab, 8 Dec, 9:20 am.',
          act: null,
          acted: null,
          flips: false,
        ),
        (
          what: 'Nothing by mouth',
          who: false,
          state: Check.done,
          proof: 'Not needed under local, as you set it when you booked.',
          act: null,
          acted: null,
          flips: false,
        ),
      ],
    ),
  ];
}

/// S23. Tomorrow's list, each patient's pre-op checklist proved by events.
class ProPreOp extends StatefulWidget {
  const ProPreOp({super.key, this.open = 0});

  final int open;

  @override
  State<ProPreOp> createState() => _ProPreOpState();
}

class _ProPreOpState extends State<ProPreOp> {
  late int _open = widget.open;
  final _acted = <String>{};

  int get _left =>
      [for (final c in PreOpWords.cases) c.items.length - PreOpWords.proved(c, _acted)].fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final pc = PreOpWords.cases[_open];
    final ready = PreOpWords.proved(pc, _acted) == pc.items.length;
    return DetailScaffold(
      title: PreOpWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(PreOpWords.list, bold: true),
          Txt.label('${PreOpWords.away} ${PreOpWords.left(_left)}', muted: true),
        ],
      ),
      sections: [
        Section(
          PreOpWords.listTitle,
          child: PorcelainCard(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final (i, x) in PreOpWords.cases.indexed) _caseRow(context, i, x)],
            ),
          ),
        ),
        Section(
          '${pc.short}’s checklist',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Txt.label(PreOpWords.booked(pc), muted: true),
              const SizedBox(height: 10),
              if (ready) ...[
                PorcelainCard(
                  child: Row(
                    children: [
                      const CheckBead(Check.done, size: 18),
                      const SizedBox(width: 12),
                      Expanded(child: Txt.sub(PreOpWords.ready, bold: true)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              _group(context, pc, PreOpWords.whoGroup, [
                for (final i in pc.items)
                  if (i.who) i,
              ]),
              const SizedBox(height: 10),
              _group(context, pc, PreOpWords.ownGroup, [
                for (final i in pc.items)
                  if (!i.who) i,
              ]),
              const SizedBox(height: 8),
              Txt.caption(PreOpWords.theatre),
            ],
          ),
        ),
        Txt.label(PreOpWords.rule, muted: true),
        Txt.caption(PreOpWords.source),
      ],
    );
  }

  /// Beads grow with the text, up to half again, so a mark never shrinks beside large words.
  double _grow(BuildContext context) => MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);

  Widget _caseRow(BuildContext context, int i, PreOpCase x) {
    final c = Porcelain.of(context).colors;
    final on = i == _open;
    final proved = PreOpWords.proved(x, _acted);
    return Pressable(
      onTap: () => setState(() => _open = i),
      semanticLabel: '${x.time}, ${x.name}. $proved of ${x.items.length} proved${on ? '. Open' : ''}',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: on ? c.stack1 : null,
          borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  x.time,
                  style: PorcelainText.sub.copyWith(
                    color: c.ink,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Txt.sub(x.name, bold: on),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final it in x.items) CheckBead(PreOpWords.stateOf(x, it, _acted), size: 10 * _grow(context)),
                const SizedBox(width: 4),
                Txt.caption('$proved of ${x.items.length} proved'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(BuildContext context, PreOpCase pc, String title, List<PreOpItem> items) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(title, bold: true, muted: true),
          for (final it in items) ...[
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
            _item(context, pc, it),
          ],
        ],
      ),
    );
  }

  Widget _item(BuildContext context, PreOpCase pc, PreOpItem it) {
    final c = Porcelain.of(context).colors;
    final k = PreOpWords.key(pc, it);
    final acted = _acted.contains(k);
    final state = PreOpWords.stateOf(pc, it, _acted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 3 * _grow(context)),
          child: CheckBead(state, size: 16 * _grow(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.sub(it.what, bold: true),
              Text(
                acted && it.flips ? it.acted! : it.proof,
                style: PorcelainText.caption.copyWith(color: state == Check.missing ? c.warningDeep : c.muted),
              ),
              if (acted && !it.flips) Txt.caption(it.acted!),
              if (it.act != null && !acted) ...[
                const SizedBox(height: 8),
                CapsuleButton(label: it.act!, tone: CapsuleTone.white, onPressed: () => setState(() => _acted.add(k))),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S24

typedef Stent = ({
  String name,
  String side,
  String what,
  DateTime placed,
  DateTime? outBy,
  List<DateTime> reminded,
  DateTime? opened,
  String? booked,
  DateTime? removed,
  String? removedBy,
});

abstract final class StentWords {
  static final today = DateTime.utc(2026, 12, 8);
  static final start = DateTime.utc(2026, 9, 1);
  static final end = DateTime.utc(2027, 4, 1);
  static const title = 'Stent register';
  static const away = 'While you were away: Sunita booked her removal for Fri 11 Dec. One reminder went out today.';
  static const needs = 'Needs you';
  static const todayLine = 'The dashed line is today, 8 Dec. A dot is the date you set.';
  static const line = 'On the line';
  static const removedTitle = 'Removed lately';
  static const ruleTitle = 'Your chase rule';
  static const rule =
      'A reminder in their app 7 days before its date, on the day, then every 3 days. A booked removal stops it. '
      'After 14 days past, it comes to you.';
  static const ruleFrom = 'Yours, from your settings.';
  static const never =
      'Every date here is yours, from your op notes. Nothing is guessed, and nothing reaches a patient '
      'beyond your rule.';
  static const noneLine =
      'No stents in right now. When you log one in an op note, it lands here with the date you set.';
  static const desk = 'Ask the desk to call';
  static const desked = 'The desk has it. They call him tomorrow morning and note what he says here.';
  static const call = 'Call him';
  static const phone = '9898012345';
  static const noDate = 'No removal date yet. The register never guesses one.';
  static const spans = <(String, int, int)>[
    ('2 weeks', 14, 0),
    ('4 weeks', 28, 0),
    ('6 weeks', 42, 0),
    ('3 months', 0, 3),
    ('6 months', 0, 6),
  ];
  static const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _day = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static String d(DateTime t) => '${t.day} ${_mon[t.month - 1]}';
  static String wd(DateTime t) => '${_day[t.weekday - 1]} ${d(t)}${t.year != today.year ? ' ${t.year}' : ''}';
  static String month(int m) => _mon[m - 1];
  static int days(DateTime a, DateTime b) => b.difference(a).inDays;

  static DateTime span((String, int, int) s) =>
      s.$3 == 0 ? today.add(Duration(days: s.$2)) : DateTime.utc(today.year, today.month + s.$3, today.day);

  static String status(Stent s) {
    if (s.removed != null) {
      final early = days(s.removed!, s.outBy!);
      final when = early > 0
          ? '$early days before its date'
          : early == 0
          ? 'on its date'
          : '${-early} days past its date';
      return 'Removed ${d(s.removed!)} by ${s.removedBy}, $when.';
    }
    final left = days(today, s.outBy!);
    final base = left < 0
        ? 'Out by ${d(s.outBy!)} · ${-left} days past'
        : left == 0
        ? 'Out by today'
        : 'Out by ${d(s.outBy!)} · in $left days';
    return s.booked == null ? base : '$base · removal booked ${s.booked}';
  }

  static bool past(Stent s) => s.removed == null && s.outBy != null && today.isAfter(s.outBy!);

  /// Handed back to the doctor: past his limit and nothing booked.
  static bool handed(Stent s) => past(s) && s.booked == null && days(s.outBy!, today) > 14;

  static String log(Stent s) {
    if (s.reminded.isEmpty) return 'No reminders yet. The first goes 7 days before its date.';
    final r = [for (final t in s.reminded) d(t)].join(', ');
    final opened = s.opened == null ? 'Not opened yet.' : 'Last opened ${d(s.opened!)}.';
    return 'Reminded in their app: $r. $opened';
  }

  static final stents = <Stent>[
    (
      name: 'Mahesh Iyer, 61',
      side: 'Right ureter',
      what: 'Double-J, 6 Fr, 24 cm',
      placed: DateTime.utc(2026, 10, 9),
      outBy: DateTime.utc(2026, 11, 20),
      reminded: [
        DateTime.utc(2026, 11, 13),
        DateTime.utc(2026, 11, 20),
        DateTime.utc(2026, 11, 23),
        DateTime.utc(2026, 11, 26),
        DateTime.utc(2026, 11, 29),
        DateTime.utc(2026, 12, 2),
      ],
      opened: DateTime.utc(2026, 11, 23),
      booked: null,
      removed: null,
      removedBy: null,
    ),
    (
      name: 'Sunita Verma, 44',
      side: 'Left ureter',
      what: 'Double-J, 6 Fr, 26 cm',
      placed: DateTime.utc(2026, 10, 23),
      outBy: DateTime.utc(2026, 12, 4),
      reminded: [DateTime.utc(2026, 11, 27), DateTime.utc(2026, 12, 4), DateTime.utc(2026, 12, 7)],
      opened: DateTime.utc(2026, 12, 7),
      booked: 'Fri 11 Dec',
      removed: null,
      removedBy: null,
    ),
    (
      name: 'Farhan Qureshi, 33',
      side: 'Left ureter',
      what: 'Double-J, 4.8 Fr, 24 cm',
      placed: DateTime.utc(2026, 11, 24),
      outBy: DateTime.utc(2026, 12, 15),
      reminded: [DateTime.utc(2026, 12, 8)],
      opened: DateTime.utc(2026, 12, 8),
      booked: null,
      removed: null,
      removedBy: null,
    ),
    (
      name: 'Lata Menon, 57',
      side: 'Right ureter',
      what: 'Metal stent, 6 Fr, 26 cm',
      placed: DateTime.utc(2026, 9, 10),
      outBy: DateTime.utc(2027, 3, 10),
      reminded: const [],
      opened: null,
      booked: null,
      removed: null,
      removedBy: null,
    ),
  ];

  static final fresh = (
    name: 'Rohit Jain, 52',
    side: 'Right ureter',
    what: 'Double-J, 6 Fr, 26 cm',
    placed: DateTime.utc(2026, 12, 8),
    outBy: null,
    reminded: const <DateTime>[],
    opened: null,
    booked: null,
    removed: null,
    removedBy: null,
  );

  static final removed = <Stent>[
    (
      name: 'Arjun Malhotra, 39',
      side: 'Left ureter',
      what: 'Double-J, 6 Fr, 26 cm',
      placed: DateTime.utc(2026, 10, 20),
      outBy: DateTime.utc(2026, 12, 4),
      reminded: [DateTime.utc(2026, 11, 27)],
      opened: DateTime.utc(2026, 11, 27),
      booked: null,
      removed: DateTime.utc(2026, 12, 1),
      removedBy: 'you',
    ),
    (
      name: 'Geeta Rao, 66',
      side: 'Right ureter',
      what: 'Double-J, 6 Fr, 24 cm',
      placed: DateTime.utc(2026, 10, 2),
      outBy: DateTime.utc(2026, 11, 13),
      reminded: [DateTime.utc(2026, 11, 6), DateTime.utc(2026, 11, 13), DateTime.utc(2026, 11, 16)],
      opened: DateTime.utc(2026, 11, 16),
      booked: null,
      removed: DateTime.utc(2026, 11, 27),
      removedBy: 'Dr Kiran Shah',
    ),
  ];
}

/// S24. The stent register: every stent on one line to the date its urologist set, chased by their rule.
class ProStents extends ConsumerStatefulWidget {
  const ProStents({super.key, this.none = false});

  final bool none;

  @override
  ConsumerState<ProStents> createState() => _ProStentsState();
}

class _ProStentsState extends ConsumerState<ProStents> {
  DateTime? _freshOut;
  bool _desked = false;

  List<Stent> get _in => widget.none
      ? const []
      : [
          ...StentWords.stents,
          if (_freshOut != null)
            (
              name: StentWords.fresh.name,
              side: StentWords.fresh.side,
              what: StentWords.fresh.what,
              placed: StentWords.fresh.placed,
              outBy: _freshOut,
              reminded: const <DateTime>[],
              opened: null,
              booked: null,
              removed: null,
              removedBy: null,
            ),
        ];

  Future<void> _open(Stent s) => showPorcelainSheet<void>(
    context,
    title: s.name,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.sub('${s.side} · ${s.what}', bold: true),
        Txt.label('In since ${StentWords.d(s.placed)}', muted: true),
        const SizedBox(height: 10),
        Txt.sub(StentWords.status(s)),
        const SizedBox(height: 10),
        Txt.label(StentWords.log(s), muted: true),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final stents = _in;
    final past = stents.where(StentWords.past).length;
    final mahesh = widget.none ? null : StentWords.stents.firstWhere(StentWords.handed);
    return DetailScaffold(
      title: StentWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(
            widget.none ? 'No stents in' : '${stents.length} in now · $past past ${past == 1 ? 'its' : 'their'} date',
            bold: true,
          ),
          if (!widget.none) Txt.label(StentWords.away, muted: true),
        ],
      ),
      sections: [
        if (!widget.none)
          Section(
            StentWords.needs,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _needCard(
                  context,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Txt.sub(mahesh!.name, bold: true),
                      Txt.caption('${mahesh.side} · ${mahesh.what}'),
                      const SizedBox(height: 8),
                      Text(
                        '${StentWords.days(mahesh.outBy!, StentWords.today)} days past its date, '
                        '${StentWords.d(mahesh.outBy!)}',
                        style: PorcelainText.sub.copyWith(color: c.warningDeep, fontWeight: FontWeight.w700),
                      ),
                      Txt.label(
                        '${mahesh.reminded.length} reminders in his app since ${StentWords.d(mahesh.reminded.first)}. '
                        'Last opened ${StentWords.d(mahesh.opened!)}. Your rule handed it to you on 4 Dec.',
                        muted: true,
                      ),
                      const SizedBox(height: 12),
                      if (_desked)
                        TakenPill(label: StentWords.desked)
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            CapsuleButton(label: StentWords.desk, onPressed: () => setState(() => _desked = true)),
                            CapsuleButton(
                              label: StentWords.call,
                              tone: CapsuleTone.white,
                              onPressed: () => ref.read(diallerProvider)(StentWords.phone),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _needCard(
                  context,
                  warn: _freshOut == null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Txt.sub(StentWords.fresh.name, bold: true),
                      Txt.caption('${StentWords.fresh.side} · ${StentWords.fresh.what}'),
                      Txt.caption('Placed today, 11:40 am · from your op note'),
                      const SizedBox(height: 8),
                      if (_freshOut == null) ...[
                        Text(
                          StentWords.noDate,
                          style: PorcelainText.sub.copyWith(color: c.warningDeep, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Txt.label('Out by', muted: true),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final sp in StentWords.spans)
                              PzChip(
                                sp.$1,
                                palette: p.palette,
                                onTap: () => setState(() => _freshOut = StentWords.span(sp)),
                              ),
                          ],
                        ),
                      ] else
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TakenPill(label: 'Out by ${StentWords.wd(_freshOut!)}'),
                            Txt.label('The reminders follow your rule.', muted: true),
                            Pressable(
                              onTap: () => setState(() => _freshOut = null),
                              semanticLabel: 'Change the date',
                              child: Txt.label('Change', bold: true),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Section(
          StentWords.line,
          child: PorcelainCard(
            child: stents.isEmpty
                ? Txt.sub(StentWords.noneLine)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _StentAxis(),
                      for (final s in stents) ...[const SizedBox(height: 14), _row(context, s)],
                      const SizedBox(height: 12),
                      Txt.caption(StentWords.todayLine),
                    ],
                  ),
          ),
        ),
        Section(
          StentWords.removedTitle,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, s) in StentWords.removed.indexed) ...[
                  if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
                  Pressable(
                    onTap: () => _open(s),
                    semanticLabel: '${s.name}, ${s.side}. ${StentWords.status(s)}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Txt.sub(s.name, bold: true),
                        Txt.caption('${s.side} · ${s.what}'),
                        Txt.label(StentWords.status(s), muted: true),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Section(
          StentWords.ruleTitle,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [Txt.sub(StentWords.rule), const SizedBox(height: 6), Txt.caption(StentWords.ruleFrom)],
            ),
          ),
        ),
        Txt.label(StentWords.never, muted: true),
      ],
    );
  }

  Widget _needCard(BuildContext context, {required Widget child, bool warn = true}) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: warn ? c.warning : c.hairline, width: warn ? 1.5 : 1),
      ),
      child: child,
    );
  }

  Widget _row(BuildContext context, Stent s) {
    final c = Porcelain.of(context).colors;
    final past = StentWords.past(s);
    return Pressable(
      onTap: () => _open(s),
      semanticLabel: '${s.name}, ${s.side}. In since ${StentWords.d(s.placed)}. ${StentWords.status(s)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [Txt.sub(s.name, bold: true), Txt.caption(s.side)],
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: const Size.fromHeight(14),
                painter: _StentBar(s: s, ink: c.ink, ahead: c.hairlineStrong, late: c.warning, track: c.hairline),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(StentWords.status(s), style: PorcelainText.caption.copyWith(color: past ? c.warningDeep : c.muted)),
        ],
      ),
    );
  }
}

double _stentX(DateTime t, double w) =>
    (t.difference(StentWords.start).inHours / StentWords.end.difference(StentWords.start).inHours).clamp(0.0, 1.0) * w;

/// The months across the top of the line, and Today.
class _StentAxis extends StatelessWidget {
  const _StentAxis();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final scale = MediaQuery.textScalerOf(context).scale(12).clamp(12.0, 15.0);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.fromHeight(scale * 1.6),
          painter: _AxisPainter(muted: c.muted, ink: c.ink, size: scale),
        ),
      ),
    );
  }
}

class _AxisPainter extends CustomPainter {
  _AxisPainter({required this.muted, required this.ink, required this.size});

  final Color muted;
  final Color ink;
  final double size;

  @override
  void paint(Canvas canvas, Size box) {
    for (var m = 0; m < 7; m++) {
      final t = DateTime.utc(2026, 9 + m, 1);
      final x = _stentX(t, box.width);
      final tp = TextPainter(
        text: TextSpan(
          text: StentWords.month(t.month),
          style: PorcelainText.caption.copyWith(color: muted, fontSize: size),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (x + tp.width <= box.width) tp.paint(canvas, Offset(x, 0));
    }
    final tx = _stentX(StentWords.today, box.width);
    canvas.drawLine(
      Offset(tx, box.height - 3),
      Offset(tx, box.height),
      Paint()
        ..color = ink
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_AxisPainter old) => old.muted != muted || old.size != size || old.ink != ink;
}

/// One stent: in since (ink) to today, ahead to its date (a faint bar), days past its date in `warning`; today dashed.
class _StentBar extends CustomPainter {
  _StentBar({required this.s, required this.ink, required this.ahead, required this.late, required this.track});

  final Stent s;
  final Color ink;
  final Color ahead;
  final Color late;
  final Color track;

  @override
  void paint(Canvas canvas, Size box) {
    final w = box.width;
    final mid = box.height / 2;
    final today = StentWords.today;
    final r = Radius.circular(box.height * 0.3);
    canvas.drawRRect(RRect.fromLTRBR(0, mid - 1, w, mid + 1, const Radius.circular(1)), Paint()..color = track);
    void bar(DateTime a, DateTime b, Color col) {
      final x0 = _stentX(a, w);
      final x1 = _stentX(b, w);
      if (x1 <= x0) return;
      canvas.drawRRect(
        RRect.fromLTRBR(x0, mid - box.height * 0.32, x1, mid + box.height * 0.32, r),
        Paint()..color = col,
      );
    }

    final out = s.outBy!;
    if (today.isAfter(out)) {
      bar(s.placed, out, ink);
      bar(out, today, late);
    } else {
      bar(s.placed, today, ink);
      bar(today, out, ahead);
    }
    final ox = _stentX(out, w);
    canvas.drawCircle(Offset(ox, mid), box.height * 0.42, Paint()..color = today.isAfter(out) ? late : ink);
    final tx = _stentX(today, w);
    final dash = Paint()
      ..color = ink
      ..strokeWidth = 1.2;
    for (var y = 0.0; y < box.height; y += 4) {
      canvas.drawLine(Offset(tx, y), Offset(tx, math.min(y + 2, box.height)), dash);
    }
  }

  @override
  bool shouldRepaint(_StentBar old) => old.s != s || old.ink != ink || old.late != late || old.ahead != ahead;
}

// ---------------------------------------------------------------------------------------------------------------- S25

typedef HearingTest = ({String date, String from, List<int?> r, List<int?> l});

abstract final class HearingWords {
  static const freqs = [250, 500, 1000, 2000, 4000, 8000];
  static const title = 'Hearing tests';
  static const who = 'Neha Kapoor, 34';
  static const away =
      'While you were away: her test of 2 Dec came in from Shalby Audiology’s audiometer. It’s laid over '
      'her test of 12 Mar.';
  static const modes = ['Both ears', 'Right over time', 'Left over time'];
  static const right = 'Right ear';
  static const left = 'Left ear';
  static const air =
      'Air conduction, as the audiometer measured it. Bone conduction and speech scores are in the report.';
  static const avgTitle = 'Four-frequency average';
  static const avgHow =
      'The mean of 0.5, 1, 2 and 4 kHz, rounded to the nearest dB, as the WHO World report on hearing '
      '(2021) averages it.';
  static const oneLine = 'One test so far. The next one lands over this one, so you can compare.';
  static const rule = 'Thresholds as measured. Changes are numbers, never a verdict.';

  static const tests = <HearingTest>[
    (
      date: '12 Mar',
      from: 'Shalby Audiology, 12 Mar, 4:05 pm',
      r: [15, 15, 20, 20, 25, null],
      l: [15, 20, 20, 25, 35, null],
    ),
    (
      date: '2 Dec',
      from: 'Shalby Audiology, 2 Dec, 11:20 am',
      r: [15, 20, 20, 25, 35, 35],
      l: [20, 25, 30, 40, 45, 55],
    ),
  ];

  static String freq(int f) => f >= 1000 ? '${f ~/ 1000} kHz' : '$f Hz';
  static String short(int f) => f >= 1000 ? '${f ~/ 1000}k' : '$f';

  /// The four-frequency average, or null when any of its four was not tested.
  static int? average(List<int?> t) {
    final four = [
      for (final f in [500, 1000, 2000, 4000]) t[freqs.indexOf(f)],
    ];
    if (four.any((v) => v == null)) return null;
    return (four.fold<int>(0, (a, b) => a + b!) / 4).round();
  }

  static String change(int? then, int? now) {
    if (then == null || now == null) return 'not compared';
    final d = now - then;
    return d == 0 ? 'same' : '${d > 0 ? '+' : '−'}${d.abs()} dB';
  }

  static List<String> gaps(HearingTest t) => [
    for (final (i, f) in freqs.indexed)
      if (t.r[i] == null || t.l[i] == null) '${freq(f)} wasn’t tested on ${t.date}.',
  ];
}

/// S25. Hearing tests imported from the audiometer, overlaid and compared.
class ProHearing extends StatefulWidget {
  const ProHearing({super.key, this.mode = 0, this.one = false});

  final int mode;
  final bool one;

  @override
  State<ProHearing> createState() => _ProHearingState();
}

class _ProHearingState extends State<ProHearing> {
  late int _mode = widget.one ? 0 : widget.mode;

  List<HearingTest> get _tests => widget.one ? [HearingWords.tests.last] : HearingWords.tests;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final tests = _tests;
    final now = tests.last;
    final then = tests.length > 1 ? tests.first : null;
    final ear = _mode == 1 ? 'r' : 'l';
    List<int?> pick(HearingTest t) => ear == 'r' ? t.r : t.l;
    final lines = <_AudioLine>[
      if (_mode == 0) ...[
        _AudioLine(now.r, dashed: false, cross: false, color: c.ink),
        _AudioLine(now.l, dashed: true, cross: true, color: c.ink),
      ] else ...[
        _AudioLine(pick(then!), dashed: ear == 'l', cross: ear == 'l', color: c.muted),
        _AudioLine(pick(now), dashed: ear == 'l', cross: ear == 'l', color: c.ink),
      ],
    ];
    final shown = _mode == 0 ? [now] : [then!, now];
    final gaps = [for (final t in shown) ...HearingWords.gaps(t)];
    return DetailScaffold(
      title: HearingWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub('${HearingWords.who} · ${tests.length} hearing ${tests.length == 1 ? 'test' : 'tests'}', bold: true),
          if (!widget.one) Txt.label(HearingWords.away, muted: true),
        ],
      ),
      sections: [
        if (!widget.one)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, m) in HearingWords.modes.indexed)
                PzChip(m, on: _mode == i, palette: p.palette, onTap: () => setState(() => _mode = i)),
            ],
          )
        else
          PorcelainCard(child: Txt.sub(HearingWords.oneLine)),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Txt.sub(
                _mode == 0
                    ? 'Both ears, ${now.date}'
                    : '${ear == 'r' ? HearingWords.right : HearingWords.left}, ${then!.date} and ${now.date}',
                bold: true,
              ),
              const SizedBox(height: 10),
              Semantics(
                label: _summary(shown, ear),
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: const Size.fromHeight(250),
                      painter: _Audiogram(
                        lines: lines,
                        grid: c.hairline,
                        text: c.muted,
                        size: MediaQuery.textScalerOf(context).scale(12).clamp(12.0, 15.0),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: _mode == 0
                    ? [
                        _legend(context, HearingWords.right, dashed: false, cross: false, color: c.ink),
                        _legend(context, HearingWords.left, dashed: true, cross: true, color: c.ink),
                      ]
                    : [
                        _legend(context, then!.date, dashed: ear == 'l', cross: ear == 'l', color: c.muted),
                        _legend(context, now.date, dashed: ear == 'l', cross: ear == 'l', color: c.ink),
                      ],
              ),
              for (final g in gaps) ...[
                const SizedBox(height: 6),
                Text(g, style: PorcelainText.label.copyWith(color: c.warningDeep)),
              ],
            ],
          ),
        ),
        Section(
          'Thresholds, dB HL',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, f) in HearingWords.freqs.indexed) ...[
                  if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
                  Wrap(
                    spacing: 14,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 72 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
                        child: Txt.label(HearingWords.freq(f), bold: true),
                      ),
                      if (_mode == 0) ...[
                        _value(context, 'R', now.r[i]),
                        _value(context, 'L', now.l[i]),
                      ] else ...[
                        _value(context, then!.date, pick(then)[i]),
                        _value(context, now.date, pick(now)[i]),
                        Txt.label(HearingWords.change(pick(then)[i], pick(now)[i]), muted: true),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        Section(
          HearingWords.avgTitle,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in tests)
                  Txt.sub(
                    '${t.date}: right ${HearingWords.average(t.r)} dB HL, left ${HearingWords.average(t.l)} dB HL',
                    bold: t == now,
                  ),
                const SizedBox(height: 6),
                Txt.caption(HearingWords.avgHow),
              ],
            ),
          ),
        ),
        Txt.label('Imported from ${now.from}. ${HearingWords.air}', muted: true),
        Txt.label(HearingWords.rule, muted: true),
      ],
    );
  }

  String _summary(List<HearingTest> shown, String ear) {
    String one(List<int?> t) =>
        [for (final (i, f) in HearingWords.freqs.indexed) '${HearingWords.freq(f)} ${t[i] ?? 'not tested'}'].join(', ');
    if (_mode == 0) {
      final t = shown.last;
      return 'Audiogram, ${t.date}. Right ear: ${one(t.r)}. Left ear: ${one(t.l)}.';
    }
    final name = ear == 'r' ? 'Right ear' : 'Left ear';
    return '$name audiogram. ${[for (final t in shown) '${t.date}: ${one(ear == 'r' ? t.r : t.l)}'].join('. ')}.';
  }

  Widget _value(BuildContext context, String k, int? v) {
    final c = Porcelain.of(context).colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$k ',
            style: TextStyle(color: c.muted),
          ),
          TextSpan(
            text: v == null ? 'not tested' : '$v',
            style: TextStyle(color: v == null ? c.warningDeep : c.ink, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      style: PorcelainText.label.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }

  Widget _legend(
    BuildContext context,
    String label, {
    required bool dashed,
    required bool cross,
    required Color color,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(
        size: const Size(34, 14),
        painter: _LegendMark(_AudioLine(const [], dashed: dashed, cross: cross, color: color)),
      ),
      const SizedBox(width: 6),
      Txt.label(label),
    ],
  );
}

class _AudioLine {
  const _AudioLine(this.values, {required this.dashed, required this.cross, required this.color});

  final List<int?> values;
  final bool dashed;
  final bool cross;
  final Color color;
}

void _audioMark(Canvas canvas, Offset at, _AudioLine l, double r) {
  final paint = Paint()
    ..color = l.color
    ..strokeWidth = 1.8
    ..style = PaintingStyle.stroke;
  if (l.cross) {
    canvas.drawLine(at + Offset(-r, -r), at + Offset(r, r), paint);
    canvas.drawLine(at + Offset(-r, r), at + Offset(r, -r), paint);
  } else {
    canvas.drawCircle(at, r, paint);
  }
}

void _audioSegment(Canvas canvas, Offset a, Offset b, _AudioLine l) {
  final paint = Paint()
    ..color = l.color
    ..strokeWidth = 1.6;
  if (!l.dashed) {
    canvas.drawLine(a, b, paint);
    return;
  }
  final d = b - a;
  final len = d.distance;
  final u = d / len;
  for (var t = 0.0; t < len; t += 9) {
    canvas.drawLine(a + u * t, a + u * math.min(t + 5, len), paint);
  }
}

class _LegendMark extends CustomPainter {
  _LegendMark(this.line);

  final _AudioLine line;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    _audioSegment(canvas, Offset(0, y), Offset(size.width, y), line);
    _audioMark(canvas, Offset(size.width / 2, y), line, 4.5);
  }

  @override
  bool shouldRepaint(_LegendMark old) => old.line.color != line.color || old.line.dashed != line.dashed;
}

/// The audiogram as audiologists draw it: frequency across the top, dB HL from -10 at the top to 120 at the foot.
class _Audiogram extends CustomPainter {
  _Audiogram({required this.lines, required this.grid, required this.text, required this.size});

  final List<_AudioLine> lines;
  final Color grid;
  final Color text;
  final double size;

  static const _lo = -10;
  static const _hi = 120;

  @override
  void paint(Canvas canvas, Size box) {
    TextPainter tp(String s) => TextPainter(
      text: TextSpan(
        text: s,
        style: PorcelainText.caption.copyWith(color: text, fontSize: size, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = tp('120').width + 8;
    final top = size + 8;
    final w = box.width - left - 10;
    final h = box.height - top - 4;
    double x(int i) => left + w * (i / (HearingWords.freqs.length - 1));
    double y(int db) => top + h * ((db - _lo) / (_hi - _lo));
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var db = _lo; db <= _hi; db += 10) {
      canvas.drawLine(Offset(left, y(db)), Offset(left + w, y(db)), g);
      if (db % 20 == 0) {
        final t = tp('$db');
        t.paint(canvas, Offset(left - t.width - 6, y(db) - t.height / 2));
      }
    }
    for (var i = 0; i < HearingWords.freqs.length; i++) {
      canvas.drawLine(Offset(x(i), top), Offset(x(i), top + h), g);
      final t = tp(HearingWords.short(HearingWords.freqs[i]));
      final tx = (x(i) - t.width / 2).clamp(0.0, box.width - t.width);
      t.paint(canvas, Offset(tx, 0));
    }
    for (final l in lines) {
      Offset? prev;
      for (var i = 0; i < l.values.length; i++) {
        final v = l.values[i];
        if (v == null) {
          prev = null;
          continue;
        }
        final at = Offset(x(i), y(v));
        if (prev != null) _audioSegment(canvas, prev, at, l);
        prev = at;
      }
      for (var i = 0; i < l.values.length; i++) {
        final v = l.values[i];
        if (v != null) _audioMark(canvas, Offset(x(i), y(v)), l, 5);
      }
    }
  }

  @override
  bool shouldRepaint(_Audiogram old) => old.lines != lines || old.grid != grid || old.size != size;
}

// ---------------------------------------------------------------------------------------------------------------- S26

typedef EyeImage = ({String kind, String date, String? device, bool fundus});
typedef Eye = ({
  String name,
  String short,
  List<String> va,
  List<int> iop,
  List<String> method,
  int target,
  List<EyeImage> images,
});

abstract final class EyeWords {
  static const title = 'Eyes';
  static const who = 'Sushila Pandya, 63';
  static const visits = ['6 Jan', '17 Mar', '14 Jun', '9 Sep', '2 Dec'];
  static const away =
      'While you were away: the right eye’s OCT of 2 Dec came in from the device. Today’s left pressure, '
      '23, is over the target you set for it, 16.';
  static const recorded = 'As recorded';
  static const logmarChip = 'logMAR';
  static const vision = 'Vision, with glasses';
  static const pressure = 'Pressure, mmHg';
  static const images = 'Images';
  static const formula = 'logMAR is log10 of the Snellen fraction turned over: 6/12 is log10(12 ÷ 6) = 0.30.';
  static const firstLine = 'First visit. Trends start with the next one.';
  static const rule = 'Readings as taken. The target lines are yours; nothing here grades a reading.';
  static const goldmann = 'Goldmann';

  static const eyes = <Eye>[
    (
      name: 'Right eye',
      short: 'OD',
      va: ['6/9', '6/9', '6/9', '6/12', '6/12'],
      iop: [22, 19, 17, 18, 16],
      method: ['Goldmann', 'Goldmann', 'Goldmann', 'Goldmann', 'Goldmann'],
      target: 18,
      images: [
        (kind: 'Fundus', date: '2 Dec', device: 'Topcon TRC-NW8', fundus: true),
        (kind: 'OCT', date: '2 Dec', device: 'Zeiss Cirrus 5000', fundus: false),
        (kind: 'Fundus', date: '14 Jun', device: 'Topcon TRC-NW8', fundus: true),
      ],
    ),
    (
      name: 'Left eye',
      short: 'OS',
      va: ['6/9', '6/12', '6/12', '6/18', '6/24'],
      iop: [26, 21, 18, 20, 23],
      method: ['Goldmann', 'Goldmann', 'Goldmann', 'Non-contact', 'Goldmann'],
      target: 16,
      images: [
        (kind: 'Fundus', date: '2 Dec', device: 'Topcon TRC-NW8', fundus: true),
        (kind: 'OCT', date: '2 Dec', device: null, fundus: false),
        (kind: 'Fundus', date: '14 Jun', device: 'Topcon TRC-NW8', fundus: true),
      ],
    ),
  ];

  static double logmar(String snellen) {
    final parts = snellen.split('/');
    return math.log(double.parse(parts[1]) / double.parse(parts[0])) / math.ln10;
  }

  static String vaShown(String snellen, bool asLogmar) => asLogmar ? logmar(snellen).toStringAsFixed(2) : snellen;

  static String targetLine(Eye e) => 'Dashed: your target for this eye, ${e.target} or under, set 6 Jan.';

  static List<String> methodNotes(Eye e, int from) => [
    for (var i = from; i < e.method.length; i++)
      if (e.method[i] != goldmann) '${visits[i]} was ${e.method[i].toLowerCase()}, not Goldmann: drawn hollow.',
  ];
}

/// S26. Vision and pressure for each eye in two columns, with the devices' images.
class ProEyes extends StatefulWidget {
  const ProEyes({super.key, this.logmar = false, this.first = false});

  final bool logmar;
  final bool first;

  @override
  State<ProEyes> createState() => _ProEyesState();
}

class _ProEyesState extends State<ProEyes> {
  late bool _logmar = widget.logmar;

  int get _from => widget.first ? EyeWords.visits.length - 1 : 0;

  Future<void> _openImage(Eye e, EyeImage im) => showPorcelainSheet<void>(
    context,
    title: '${e.name}, ${im.kind}',
    builder: (context) {
      final earlier = e.images.where((x) => x.kind == im.kind && x != im && x.device != null).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _EyeThumb(im, big: true)),
              if (earlier.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(child: _EyeThumb(earlier.first, big: true)),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Txt.label('From ${im.device}, as DICOM, ${im.date}', muted: true),
          if (earlier.isNotEmpty) Txt.label('Beside it: ${earlier.first.date}', muted: true),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return DetailScaffold(
      title: EyeWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(
            widget.first ? '${EyeWords.who} · first visit, 2 Dec' : '${EyeWords.who} · 5 visits since Jan',
            bold: true,
          ),
          if (!widget.first) Txt.label(EyeWords.away, muted: true),
        ],
      ),
      sections: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PzChip(EyeWords.recorded, on: !_logmar, palette: p.palette, onTap: () => setState(() => _logmar = false)),
            PzChip(EyeWords.logmarChip, on: _logmar, palette: p.palette, onTap: () => setState(() => _logmar = true)),
          ],
        ),
        if (_logmar) Txt.caption(EyeWords.formula),
        if (widget.first) PorcelainCard(child: Txt.sub(EyeWords.firstLine)),
        LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 340 && scale < 1.3;
            final cols = [for (final e in EyeWords.eyes) _eye(context, e)];
            return wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cols[0]),
                      const SizedBox(width: 10),
                      Expanded(child: cols[1]),
                    ],
                  )
                : Column(children: [cols[0], const SizedBox(height: 10), cols[1]]);
          },
        ),
        Txt.label(EyeWords.rule, muted: true),
      ],
    );
  }

  Widget _eye(BuildContext context, Eye e) {
    final c = Porcelain.of(context).colors;
    final last = e.va.length - 1;
    final from = _from;
    final big = PorcelainText.title.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    final logs = [for (var i = from; i <= last; i++) EyeWords.logmar(e.va[i])];
    final notes = EyeWords.methodNotes(e, from);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Txt.sub(e.name, bold: true),
              KindPill(label: e.short, palette: Porcelain.of(context).palette),
            ],
          ),
          const SizedBox(height: 12),
          Txt.caption(EyeWords.vision),
          Text(EyeWords.vaShown(e.va[last], _logmar), style: big),
          Txt.caption('2 Dec'),
          if (!widget.first) ...[
            const SizedBox(height: 6),
            _spark(
              context,
              label:
                  '${e.name} vision: ${[for (var i = 0; i <= last; i++) '${EyeWords.visits[i]} ${EyeWords.vaShown(e.va[i], _logmar)}'].join(', ')}',
              values: logs,
              lo: 0,
              hi: 0.8,
              hollow: const {},
              line: null,
            ),
            const SizedBox(height: 4),
            Txt.caption([for (var i = 0; i <= last; i++) EyeWords.vaShown(e.va[i], _logmar)].join(' · ')),
          ],
          const SizedBox(height: 14),
          Txt.caption(EyeWords.pressure),
          Text('${e.iop[last]}', style: big),
          Txt.caption('${e.method[last]}, 2 Dec'),
          if (!widget.first) ...[
            const SizedBox(height: 6),
            _spark(
              context,
              label:
                  '${e.name} pressure: ${[for (var i = 0; i <= last; i++) '${EyeWords.visits[i]} ${e.iop[i]} ${e.method[i]}'].join(', ')}. '
                  'Your target ${e.target}.',
              values: [for (final v in e.iop) v.toDouble()],
              lo: 10,
              hi: 30,
              hollow: {
                for (var i = 0; i <= last; i++)
                  if (e.method[i] != EyeWords.goldmann) i,
              },
              line: e.target.toDouble(),
            ),
            const SizedBox(height: 4),
            Txt.caption(e.iop.join(' · ')),
            Txt.caption(EyeWords.targetLine(e)),
            for (final n in notes) Txt.caption(n),
          ] else
            Txt.caption('Your target for this eye: ${e.target} or under.'),
          const SizedBox(height: 14),
          Txt.caption(EyeWords.images),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final im in e.images)
                if (!widget.first || im.date == '2 Dec') _imageTile(context, e, im),
            ],
          ),
        ],
      ),
    );
  }

  Widget _imageTile(BuildContext context, Eye e, EyeImage im) {
    final c = Porcelain.of(context).colors;
    final waiting = im.device == null;
    final caption = waiting ? '${im.kind}, ${im.date}: the device hasn’t sent it yet' : '${im.kind}, ${im.date}';
    final side = 64 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final tile = SizedBox(
      width: side,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          waiting
              ? DashedBox(
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: Center(child: RisoIcon(RisoGlyph.clock, size: 22, color: c.warningDeep)),
                  ),
                )
              : _EyeThumb(im),
          const SizedBox(height: 4),
          Text(caption, style: PorcelainText.caption.copyWith(color: waiting ? c.warningDeep : c.muted)),
        ],
      ),
    );
    if (waiting) {
      return Semantics(
        label: '${e.name}. $caption',
        child: ExcludeSemantics(child: tile),
      );
    }
    return Pressable(onTap: () => _openImage(e, im), semanticLabel: '${e.name}, ${im.kind}, ${im.date}', child: tile);
  }

  Widget _spark(
    BuildContext context, {
    required String label,
    required List<double> values,
    required double lo,
    required double hi,
    required Set<int> hollow,
    required double? line,
  }) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size.fromHeight(44),
            painter: _EyeSpark(
              values: values,
              lo: lo,
              hi: hi,
              hollow: hollow,
              line: line,
              ink: c.ink,
              grid: c.hairline,
              card: c.card,
            ),
          ),
        ),
      ),
    );
  }
}

/// A small line of readings over the visits: dots, a hollow one for another method, her dashed target if she set one.
class _EyeSpark extends CustomPainter {
  _EyeSpark({
    required this.values,
    required this.lo,
    required this.hi,
    required this.hollow,
    required this.line,
    required this.ink,
    required this.grid,
    required this.card,
  });

  final List<double> values;
  final double lo;
  final double hi;
  final Set<int> hollow;
  final double? line;
  final Color ink;
  final Color grid;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 6.0;
    double x(int i) => values.length == 1 ? size.width / 2 : pad + (size.width - 2 * pad) * i / (values.length - 1);
    double y(double v) => pad + (size.height - 2 * pad) * (1 - ((v - lo) / (hi - lo)).clamp(0.0, 1.0));
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), Paint()..color = grid);
    if (line != null) {
      final ly = y(line!);
      final dash = Paint()
        ..color = ink
        ..strokeWidth = 1;
      for (var t = 0.0; t < size.width; t += 7) {
        canvas.drawLine(Offset(t, ly), Offset(math.min(t + 3.5, size.width), ly), dash);
      }
    }
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 1.6;
    for (var i = 1; i < values.length; i++) {
      canvas.drawLine(Offset(x(i - 1), y(values[i - 1])), Offset(x(i), y(values[i])), stroke);
    }
    for (var i = 0; i < values.length; i++) {
      final at = Offset(x(i), y(values[i]));
      if (hollow.contains(i)) {
        canvas.drawCircle(at, 4, Paint()..color = card);
        canvas.drawCircle(
          at,
          4,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      } else {
        canvas.drawCircle(at, 4, Paint()..color = ink);
      }
    }
  }

  @override
  bool shouldRepaint(_EyeSpark old) => old.values != values || old.line != line || old.ink != ink;
}

/// A device image drawn as a stand-in: a fundus (the disc and its vessels) or an OCT line scan (its layers).
class _EyeThumb extends StatelessWidget {
  const _EyeThumb(this.im, {this.big = false});

  final EyeImage im;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final warm = PorcelainKind.now.palette(c);
    final art = RepaintBoundary(
      child: CustomPaint(
        painter: _EyeImagePainter(
          fundus: im.fundus,
          ground: PorcelainColors.night.surface,
          fill: warm.fill,
          deep: warm.deep,
          ink: c.ink,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(PorcelainRadius.chip),
      child: big ? AspectRatio(aspectRatio: 1, child: art) : SizedBox(width: 64, height: 64, child: art),
    );
  }
}

class _EyeImagePainter extends CustomPainter {
  _EyeImagePainter({
    required this.fundus,
    required this.ground,
    required this.fill,
    required this.deep,
    required this.ink,
  });

  final bool fundus;
  final Color ground;
  final Color fill;
  final Color deep;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final w = size.width;
    final h = size.height;
    if (fundus) {
      final centre = Offset(w / 2, h / 2);
      canvas.drawCircle(centre, w * 0.44, Paint()..color = fill);
      final disc = Offset(w * 0.64, h * 0.47);
      final vessel = Paint()
        ..color = deep
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.018)
        ..strokeCap = StrokeCap.round;
      for (final (dx, dy) in [(-0.34, -0.22), (-0.36, 0.2), (-0.08, -0.36), (-0.1, 0.36)]) {
        final path = Path()
          ..moveTo(disc.dx, disc.dy)
          ..quadraticBezierTo(disc.dx + w * dx * 0.4, disc.dy + h * dy * 0.9, disc.dx + w * dx, disc.dy + h * dy);
        canvas.drawPath(path, vessel);
      }
      canvas.drawCircle(disc, w * 0.075, Paint()..color = Color.lerp(fill, PorcelainColors.day.card, 0.6)!);
      canvas.drawCircle(Offset(w * 0.4, h * 0.5), w * 0.05, Paint()..color = deep.withValues(alpha: 0.5));
    } else {
      final band = Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 4; k++) {
        band.strokeWidth = math.max(1.0, h * (k == 1 ? 0.05 : 0.025));
        band.color = k.isEven ? fill : deep;
        final path = Path()..moveTo(w * 0.04, h * (0.42 + k * 0.06));
        for (var i = 1; i <= 20; i++) {
          final t = i / 20;
          final dip = math.exp(-math.pow((t - 0.5) * 6, 2)) * h * 0.1;
          path.lineTo(w * (0.04 + 0.92 * t), h * (0.42 + k * 0.06) + dip);
        }
        canvas.drawPath(path, band);
      }
    }
  }

  @override
  bool shouldRepaint(_EyeImagePainter old) => old.fundus != fundus || old.fill != fill;
}

// ---------------------------------------------------------------------------------------------------------------- S27

enum PhotoYes { none, asked, yes, no }

enum _Angle { front, threeRight, sideRight, threeLeft, sideLeft, below }

abstract final class PhotoWords {
  static const title = 'Photos';
  static const who = 'Anita Desai, 38';
  static const visit = 'Visit 3 · 6 weeks after her surgery on 27 Oct';
  static const firstVisit = 'Visit 1 · before her surgery';
  static const away = 'While you were away: she said yes to today’s photos on her phone at 10:52.';
  static const angles = ['Front', 'Right three-quarter', 'Right side', 'Left three-quarter', 'Left side', 'From below'];
  static const visits = ['Before · 20 Oct', '2 weeks · 10 Nov'];
  static const visitDates = ['20 Oct', '10 Nov'];
  static const yes =
      'Her yes for today: 10:52, on her phone. Her record and her doctors only; never used for anything '
      'else.';
  static const none = 'No photos until she says yes for today. A yes covers this visit only.';
  static const ask = 'Ask on her phone';
  static const rather = 'She’d rather not';
  static const asked = 'Asked on her phone at 11:02. The camera opens when she says yes.';
  static const no = 'No photos today. Kept as her choice; the visit goes on.';
  static const compare = 'Side by side';
  static const compareRule =
      'Same angle, lined up on the last outline. Light as it was in the room. Side by side only: '
      'no score and no measure of change.';
  static const notToday = 'Not taken today';
  static const outline = 'Line her up with the outline from 10 Nov.';
  static const firstOutline = 'First visit: nothing to line up with yet. These become the outlines next time.';
  static const shutter = 'Take the photo';

  static String tilt(int deg) => deg == 0 ? 'Level' : 'Tilted $deg degrees to the left. Level the phone.';
  static String offLevel(int deg) => '$deg degrees off level';
  static String today(int n) => 'Today, $n of 6';
  static String place(int i) => '${angles[i]} · ${i + 1} of 6';
}

/// S27. Guided photos at six angles every visit, behind her yes for today, compared side by side.
class ProPhotos extends StatefulWidget {
  const ProPhotos({super.key, this.consent = PhotoYes.yes, this.camera, this.first = false});

  final PhotoYes consent;
  final int? camera;
  final bool first;

  @override
  State<ProPhotos> createState() => _ProPhotosState();
}

class _ProPhotosState extends State<ProPhotos> {
  late PhotoYes _yes = widget.consent;
  late int? _camera = widget.camera;

  /// Angle → degrees off level when it was taken; missing angles aren't taken yet.
  late final Map<int, int> _taken = widget.first || widget.consent != PhotoYes.yes ? {} : {0: 0, 1: 2, 2: 0, 3: 0};
  int _angle = 2;
  int _visit = 1;

  /// The tilt the phone reads for each angle in this sample: the left side is held a little off.
  int _tiltFor(int i) => i == 4 ? 3 : 0;

  @override
  Widget build(BuildContext context) {
    final cam = _camera;
    if (cam != null) {
      return _PhotoCamera(
        angle: cam,
        tilt: _tiltFor(cam),
        first: widget.first,
        onClose: () => setState(() => _camera = null),
        onTake: () => setState(() {
          _taken[cam] = _tiltFor(cam);
          _camera = null;
        }),
      );
    }
    final p = Porcelain.of(context);
    final c = p.colors;
    return DetailScaffold(
      title: PhotoWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(PhotoWords.who, bold: true),
          Txt.label(widget.first ? PhotoWords.firstVisit : PhotoWords.visit, muted: true),
          if (_yes == PhotoYes.yes && widget.consent == PhotoYes.yes && !widget.first)
            Txt.label(PhotoWords.away, muted: true),
        ],
      ),
      sections: [
        _consentCard(context),
        if (_yes == PhotoYes.yes) ...[
          Section(PhotoWords.today(_taken.length), child: _grid(context)),
          if (!widget.first) Section(PhotoWords.compare, child: _compare(context)),
        ],
        Container(height: 1, color: c.hairline),
        Txt.label('Photos live in her record only. Not for teaching, studio or anything else.', muted: true),
      ],
    );
  }

  Widget _consentCard(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return switch (_yes) {
      PhotoYes.yes => PorcelainCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: RisoIcon(RisoGlyph.check, size: 20, color: c.ink),
            ),
            const SizedBox(width: 10),
            Expanded(child: Txt.sub(PhotoWords.yes)),
          ],
        ),
      ),
      PhotoYes.none => PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Txt.sub(PhotoWords.none, bold: true),
            const SizedBox(height: 12),
            CapsuleButton(label: PhotoWords.ask, onPressed: () => setState(() => _yes = PhotoYes.asked), expand: true),
            const SizedBox(height: 8),
            CapsuleButton(
              label: PhotoWords.rather,
              tone: CapsuleTone.white,
              onPressed: () => setState(() => _yes = PhotoYes.no),
              expand: true,
            ),
          ],
        ),
      ),
      PhotoYes.asked => PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [const LiveDot(), Txt.sub(PhotoWords.asked)],
            ),
            const SizedBox(height: 12),
            CapsuleButton(
              label: PhotoWords.rather,
              tone: CapsuleTone.white,
              onPressed: () => setState(() => _yes = PhotoYes.no),
              expand: true,
            ),
          ],
        ),
      ),
      PhotoYes.no => PorcelainCard(child: Txt.sub(PhotoWords.no)),
    };
  }

  Widget _grid(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        final cols = scale > 1.3 || box.maxWidth < 300 ? 2 : 3;
        final w = (box.maxWidth - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 12,
          children: [
            for (var i = 0; i < 6; i++)
              SizedBox(
                width: w,
                child: Pressable(
                  onTap: () => setState(() {
                    if (_taken.containsKey(i)) {
                      _angle = i;
                    } else {
                      _camera = i;
                    }
                  }),
                  semanticLabel: _taken.containsKey(i)
                      ? '${PhotoWords.angles[i]}, taken. Compare it'
                      : '${PhotoWords.angles[i]}, not taken. Open the camera',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 0.8,
                        child: _taken.containsKey(i)
                            ? _PhotoTile(angle: i, ring: !widget.first && _angle == i)
                            : DashedBox(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      RisoIcon(RisoGlyph.camera, size: 22, color: c.muted),
                                      const SizedBox(height: 4),
                                      Txt.caption('Take'),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 4),
                      Txt.caption(PhotoWords.angles[i]),
                      if ((_taken[i] ?? 0) > 0) Txt.caption(PhotoWords.offLevel(_taken[i]!)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _compare(BuildContext context) {
    final p = Porcelain.of(context);
    final today = _taken.containsKey(_angle);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < 6; i++)
                PzChip(
                  PhotoWords.angles[i],
                  on: _angle == i,
                  palette: p.palette,
                  onTap: () => setState(() => _angle = i),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var v = 0; v < PhotoWords.visits.length; v++)
                PzChip(
                  PhotoWords.visits[v],
                  on: _visit == v,
                  palette: p.palette,
                  onTap: () => setState(() => _visit = v),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _sideBy(
                  context,
                  PhotoWords.visitDates[_visit],
                  AspectRatio(aspectRatio: 0.8, child: _PhotoTile(angle: _angle, earlier: true)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _sideBy(
                  context,
                  today ? 'Today, 8 Dec' : PhotoWords.notToday,
                  AspectRatio(
                    aspectRatio: 0.8,
                    child: today ? _PhotoTile(angle: _angle) : const DashedBox(child: SizedBox.expand()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Txt.caption(PhotoWords.compareRule),
        ],
      ),
    );
  }

  Widget _sideBy(BuildContext context, String date, Widget tile) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [tile, const SizedBox(height: 4), Txt.label(date, bold: true)],
  );
}

/// A photo, drawn as a stand-in: the head at its angle on a soft ground. An earlier one is drawn a touch fuller.
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.angle, this.earlier = false, this.ring = false});

  final int angle;
  final bool earlier;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      decoration: BoxDecoration(
        color: c.stack1,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        border: Border.all(color: ring ? c.ink : c.hairline, width: ring ? 2 : 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _HeadPainter(_Angle.values[angle], stroke: c.ink, fill: c.card, swell: earlier ? 1.04 : 1),
          ),
        ),
      ),
    );
  }
}

/// The guided camera: the last visit's photo at this angle as a faint dashed outline, the live view over it, a level line.
class _PhotoCamera extends StatelessWidget {
  const _PhotoCamera({
    required this.angle,
    required this.tilt,
    required this.first,
    required this.onClose,
    required this.onTake,
  });

  final int angle;
  final int tilt;
  final bool first;
  final VoidCallback onClose;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    const n = PorcelainColors.night;
    final mq = MediaQuery.of(context);
    final level = tilt == 0;
    final pill = BoxDecoration(color: n.card, borderRadius: BorderRadius.circular(PorcelainRadius.pill));
    return PorcelainPage(
      ground: n.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: first
                  ? 'The camera, ${PhotoWords.angles[angle]}. ${PhotoWords.tilt(tilt)}'
                  : 'The camera, ${PhotoWords.angles[angle]}, with the outline from 10 Nov. ${PhotoWords.tilt(tilt)}',
              child: ExcludeSemantics(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _CameraPainter(
                      _Angle.values[angle],
                      tilt: tilt,
                      outline: !first,
                      live: n.ink,
                      faint: n.muted,
                      levelOn: n.mintDeep,
                      fill: n.stack1,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: math.max(mq.padding.top, 16) + 4,
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            child: Row(
              children: [
                PorcelainScope(
                  mode: PorcelainMode.night,
                  child: BackCircle(onPressed: onClose, label: 'Close', glyph: RisoGlyph.close),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: pill,
                    child: Text(PhotoWords.place(angle), style: PorcelainText.label.copyWith(color: n.ink)),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            top: math.max(mq.padding.top, 16) + 4 + 48 + 12,
            bottom: mq.padding.bottom + 24,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: pill,
                      child: Text(
                        first ? PhotoWords.firstOutline : PhotoWords.outline,
                        textAlign: TextAlign.center,
                        style: PorcelainText.sub.copyWith(color: n.ink),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: pill,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (level) ...[
                            RisoIcon(RisoGlyph.check, size: 16, color: n.mintDeep),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              PhotoWords.tilt(tilt),
                              textAlign: TextAlign.center,
                              style: PorcelainText.label.copyWith(color: level ? n.mintDeep : n.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Pressable(
                      onTap: onTake,
                      semanticLabel: PhotoWords.shutter,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: n.ink, width: 4),
                        ),
                        padding: const EdgeInsets.all(5),
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: n.ink, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws a head at one of the six angles in a unit box: a silhouette and the nose's line, no face.
Path _headPath(_Angle a, Size s, {double swell = 1}) {
  final w = s.width;
  final h = s.height;
  Offset o(double x, double y) => Offset(w * (0.5 + (x - 0.5) * swell), h * (0.5 + (y - 0.5) * swell));
  final path = Path();
  bool mirror = a == _Angle.threeLeft || a == _Angle.sideLeft;
  Offset m(double x, double y) => mirror ? o(1 - x, y) : o(x, y);
  switch (a) {
    case _Angle.front:
      path.addOval(Rect.fromCenter(center: o(0.5, 0.44), width: w * 0.42 * swell, height: h * 0.5 * swell));
      path.moveTo(o(0.42, 0.67).dx, o(0.42, 0.67).dy);
      path.lineTo(o(0.42, 0.92).dx, o(0.42, 0.92).dy);
      path.moveTo(o(0.58, 0.67).dx, o(0.58, 0.67).dy);
      path.lineTo(o(0.58, 0.92).dx, o(0.58, 0.92).dy);
      path.moveTo(o(0.5, 0.4).dx, o(0.5, 0.4).dy);
      path.lineTo(o(0.5, 0.5).dx, o(0.5, 0.5).dy);
    case _Angle.threeRight || _Angle.threeLeft:
      final c = m(0.47, 0.44);
      path.addOval(Rect.fromCenter(center: c, width: w * 0.4 * swell, height: h * 0.5 * swell));
      final n0 = m(0.6, 0.38);
      path.moveTo(n0.dx, n0.dy);
      final n1 = m(0.66, 0.5);
      final n2 = m(0.6, 0.52);
      path.lineTo(n1.dx, n1.dy);
      path.lineTo(n2.dx, n2.dy);
      for (final (x0, y0, x1, y1) in [(0.4, 0.67, 0.4, 0.92), (0.56, 0.67, 0.56, 0.92)]) {
        final a0 = m(x0, y0);
        final a1 = m(x1, y1);
        path.moveTo(a0.dx, a0.dy);
        path.lineTo(a1.dx, a1.dy);
      }
    case _Angle.sideRight || _Angle.sideLeft:
      final pts = [
        (0.5, 0.18),
        (0.62, 0.22),
        (0.66, 0.34),
        (0.66, 0.4),
        (0.73, 0.5),
        (0.66, 0.53),
        (0.67, 0.6),
        (0.65, 0.66),
        (0.6, 0.71),
        (0.55, 0.74),
        (0.55, 0.94),
      ];
      final back = [(0.5, 0.18), (0.36, 0.24), (0.3, 0.4), (0.33, 0.56), (0.4, 0.68), (0.4, 0.94)];
      for (final line in [pts, back]) {
        final first = m(line.first.$1, line.first.$2);
        path.moveTo(first.dx, first.dy);
        for (var i = 1; i < line.length; i++) {
          final prev = m(line[i - 1].$1, line[i - 1].$2);
          final cur = m(line[i].$1, line[i].$2);
          final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
          path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
          if (i == line.length - 1) path.lineTo(cur.dx, cur.dy);
        }
      }
    case _Angle.below:
      path.addOval(Rect.fromCenter(center: o(0.5, 0.5), width: w * 0.5 * swell, height: h * 0.42 * swell));
      final t = o(0.5, 0.4);
      final l = o(0.43, 0.56);
      final r = o(0.57, 0.56);
      path.moveTo(t.dx, t.dy);
      path.lineTo(l.dx, l.dy);
      path.lineTo(r.dx, r.dy);
      path.close();
  }
  return path;
}

class _HeadPainter extends CustomPainter {
  _HeadPainter(this.angle, {required this.stroke, required this.fill, this.swell = 1});

  final _Angle angle;
  final Color stroke;
  final Color fill;
  final double swell;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _headPath(angle, size, swell: swell);
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_HeadPainter old) => old.angle != angle || old.stroke != stroke || old.swell != swell;
}

class _CameraPainter extends CustomPainter {
  _CameraPainter(
    this.angle, {
    required this.tilt,
    required this.outline,
    required this.live,
    required this.faint,
    required this.levelOn,
    required this.fill,
  });

  final _Angle angle;
  final int tilt;
  final bool outline;
  final Color live;
  final Color faint;
  final Color levelOn;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width * 0.9, size.height * 0.52);
    final frame = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.4), width: side, height: side * 1.15);
    canvas.save();
    canvas.translate(frame.left, frame.top);
    if (outline) {
      final path = _headPath(angle, frame.size);
      final dash = Paint()
        ..color = faint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 10) {
          canvas.drawPath(metric.extractPath(d, math.min(d + 5, metric.length)), dash);
        }
      }
    }
    canvas.save();
    final centre = Offset(frame.width / 2, frame.height / 2);
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(-tilt * math.pi / 180);
    canvas.translate(-centre.dx + (tilt == 0 ? 0 : 6), -centre.dy + (tilt == 0 ? 0 : 4));
    canvas.drawPath(
      _headPath(angle, frame.size, swell: 0.98),
      Paint()
        ..color = live
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
    canvas.restore();
    final y = frame.center.dy;
    final level = tilt == 0;
    final ref = Paint()
      ..color = faint
      ..strokeWidth = 2;
    canvas.drawLine(Offset(16, y), Offset(40, y), ref);
    canvas.drawLine(Offset(size.width - 40, y), Offset(size.width - 16, y), ref);
    canvas.save();
    canvas.translate(size.width / 2, y);
    canvas.rotate(-tilt * math.pi / 180);
    canvas.drawLine(
      Offset(-size.width / 2 + 48, 0),
      Offset(size.width / 2 - 48, 0),
      Paint()
        ..color = level ? levelOn : live
        ..strokeWidth = level ? 2 : 1.4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CameraPainter old) => old.angle != angle || old.tilt != tilt || old.outline != outline;
}

// ---------------------------------------------------------------------------------------------------------------- S28

typedef ScopeLine = ({String part, String said, String? term, List<String> options, bool missing});
typedef ScopeImage = ({String time, String? site});

abstract final class ScopeWords {
  static const title = 'Scope report';
  static const who = 'Ramesh Joshi, 56';
  static const what = 'Upper GI endoscopy · 8 Dec, 10:40 · Room 2';
  static const away =
      'While you scoped: your dictation became this draft in MST terms. Check each line; nothing goes '
      'anywhere until you sign.';
  static const mst = 'In MST terms';
  static const asSaid = 'As you said it';
  static const mstNote =
      'Terms from the Minimal Standard Terminology for GI endoscopy (MST 3.0, World Endoscopy '
      'Organization). Your words are kept beside each one.';
  static const missing = 'Not in your dictation. Say it or type it; never filled in as normal.';
  static const typeIt = 'Type it';
  static const keepMine = 'Keep my words';
  static const twoTerms = 'Your words fit two MST terms. Pick one, or keep your words.';
  static const conclusion = 'Your conclusion, as you said it. Never drafted.';
  static const images = 'From the scope';
  static const notPlaced = 'Not placed yet: where was it?';
  static const sign = 'Sign the report';
  static const signed =
      'Signed 11:08 by Dr Sanjay Patel. In Ramesh’s records; Dr Anjali Mehta, who sent him, can see '
      'it.';
  static const sites = ['Oesophagus', 'Stomach', 'Duodenum'];

  static const lines = <ScopeLine>[
    (
      part: 'Reason',
      said: 'Burning in the chest for two months, sent by Dr Anjali Mehta.',
      term: 'Heartburn',
      options: [],
      missing: false,
    ),
    (
      part: 'Extent',
      said: 'Reached the second part of the duodenum.',
      term: 'Second part of the duodenum',
      options: [],
      missing: false,
    ),
    (
      part: 'Oesophagus',
      said: 'Small erosions at the lower end, under five millimetres, not joining.',
      term: 'Erosions · distal · non-confluent · under 5 mm',
      options: [],
      missing: false,
    ),
    (
      part: 'Stomach',
      said: 'A bit of redness in the antrum.',
      term: null,
      options: ['Erythema · antrum', 'Congestion · antrum'],
      missing: false,
    ),
    (part: 'Duodenum', said: '', term: null, options: [], missing: true),
    (
      part: 'Interventions',
      said: 'Two biopsies from the antrum.',
      term: 'Biopsy · antrum · 2 samples',
      options: [],
      missing: false,
    ),
    (
      part: 'Conclusion',
      said: 'Findings as above. Biopsies sent. Review with the report.',
      term: null,
      options: [],
      missing: false,
    ),
  ];

  static const dictation = [
    ('10:41', 'Burning in the chest for two months, sent by Dr Anjali Mehta.'),
    ('10:42', 'Small erosions at the lower end, under five millimetres, not joining.'),
    ('10:46', 'A bit of redness in the antrum. Two biopsies from the antrum.'),
    ('10:50', 'Reached the second part of the duodenum.'),
    ('10:53', 'Findings as above. Biopsies sent. Review with the report.'),
  ];

  static const shots = <ScopeImage>[
    (time: '10:42', site: 'Oesophagus'),
    (time: '10:46', site: 'Stomach'),
    (time: '10:47', site: 'Stomach'),
    (time: '10:51', site: null),
  ];

  static String left(int n) => n == 1 ? '1 line to check before you sign.' : '$n lines to check before you sign.';
}

/// S28. The scope report: his dictation in MST terms, every line his to check, the scope's images, his signature.
class ProScope extends StatefulWidget {
  const ProScope({super.key, this.said = false, this.signed = false});

  final bool said;
  final bool signed;

  @override
  State<ProScope> createState() => _ProScopeState();
}

class _ProScopeState extends State<ProScope> {
  late bool _said = widget.said;
  late bool _signed = widget.signed;
  late final Set<int> _checked = widget.signed ? {for (var i = 0; i < ScopeWords.lines.length; i++) i} : {};
  late final Map<int, String> _picked = widget.signed ? {3: 'Erythema · antrum'} : {};
  late final Map<int, String> _typed = widget.signed ? {4: 'No abnormality seen to D2.'} : {};
  late final Map<int, String> _placed = widget.signed ? {3: 'Duodenum'} : {};

  bool _ready(int i) {
    final l = ScopeWords.lines[i];
    if (l.missing) return _typed.containsKey(i);
    if (l.options.isNotEmpty) return _picked.containsKey(i);
    return true;
  }

  int get _left => ScopeWords.lines.length - _checked.length;

  Future<void> _type(int i) => showPorcelainSheet<void>(
    context,
    title: '${ScopeWords.lines[i].part}, in your words',
    builder: (sheet) => ProEditField(
      text: _typed[i] ?? '',
      onSave: (v) {
        if (v.trim().isEmpty) return;
        setState(() => _typed[i] = v.trim());
        Navigator.of(sheet).pop();
      },
    ),
  );

  Future<void> _place(int shot) => showPorcelainSheet<void>(
    context,
    title: 'The ${ScopeWords.shots[shot].time} image',
    builder: (sheet) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final site in ScopeWords.sites)
          PzChip(
            site,
            on: false,
            palette: Porcelain.of(context).palette,
            onTap: () {
              setState(() => _placed[shot] = site);
              Navigator.of(sheet).pop();
            },
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return DetailScaffold(
      title: ScopeWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(ScopeWords.who, bold: true),
          Txt.label(ScopeWords.what, muted: true),
          if (!_signed) Txt.label(ScopeWords.away, muted: true),
        ],
      ),
      sections: [
        if (_signed)
          PorcelainCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: CheckBead(Check.done, size: 18)),
                const SizedBox(width: 10),
                Expanded(child: Txt.sub(ScopeWords.signed)),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PzChip(ScopeWords.mst, on: !_said, palette: p.palette, onTap: () => setState(() => _said = false)),
            PzChip(ScopeWords.asSaid, on: _said, palette: p.palette, onTap: () => setState(() => _said = true)),
          ],
        ),
        if (_said) _dictation(context) else ...[_report(context), Txt.caption(ScopeWords.mstNote)],
        Section(ScopeWords.images, child: _shots(context)),
        if (!_signed) _signBox(context),
      ],
    );
  }

  Widget _dictation(BuildContext context) => PorcelainCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (t, words)) in ScopeWords.dictation.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          Txt.caption(t),
          Txt.sub('“$words”'),
        ],
      ],
    ),
  );

  Widget _report(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final grow = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, l) in ScopeWords.lines.indexed) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.caption(l.part.toUpperCase()),
                      const SizedBox(height: 2),
                      ..._lineBody(context, i, l),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Pressable(
                  onTap: _signed || !_ready(i)
                      ? null
                      : () => setState(() => _checked.contains(i) ? _checked.remove(i) : _checked.add(i)),
                  semanticLabel: _checked.contains(i) ? '${l.part}, checked' : 'Check ${l.part}',
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: CheckBead(
                      _checked.contains(i) ? Check.done : (_ready(i) ? Check.waiting : Check.missing),
                      size: 18 * grow,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _lineBody(BuildContext context, int i, ScopeLine l) {
    final p = Porcelain.of(context);
    final c = p.colors;
    if (l.part == 'Conclusion') {
      return [Txt.sub('“${l.said}”', bold: true), Txt.caption(ScopeWords.conclusion)];
    }
    if (l.missing) {
      final typed = _typed[i];
      if (typed != null) return [Txt.sub(typed, bold: true), Txt.caption('As you typed it, 11:04')];
      return [
        Text(ScopeWords.missing, style: PorcelainText.sub.copyWith(color: c.warningDeep)),
        const SizedBox(height: 8),
        CapsuleButton(label: ScopeWords.typeIt, tone: CapsuleTone.white, onPressed: () => _type(i)),
      ];
    }
    if (l.options.isNotEmpty) {
      final picked = _picked[i];
      return [
        if (picked == null)
          Text(ScopeWords.twoTerms, style: PorcelainText.sub.copyWith(color: c.warningDeep))
        else
          Txt.sub(picked == ScopeWords.keepMine ? '“${l.said}”' : picked, bold: true),
        const SizedBox(height: 8),
        if (!_signed)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in [...l.options, ScopeWords.keepMine])
                PzChip(
                  o,
                  on: picked == o,
                  palette: p.palette,
                  onTap: () => setState(() {
                    _picked[i] = o;
                    _checked.remove(i);
                  }),
                ),
            ],
          ),
        const SizedBox(height: 4),
        Txt.caption('You said: “${l.said}”'),
      ];
    }
    return [Txt.sub(l.term!, bold: true), Txt.caption('You said: “${l.said}”')];
  }

  Widget _shots(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final scaler = MediaQuery.textScalerOf(context);
    // Each tile is at least as wide as its longest word at this text size, so "Oesophagus" never breaks inside.
    final word = (TextPainter(
      text: TextSpan(text: 'Oesophagus', style: PorcelainText.caption),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
    )..layout()).width;
    return LayoutBuilder(
      builder: (context, box) {
        final need = math.max(80.0, word + 4);
        final cols = ((box.maxWidth + 10) / (need + 10)).floor().clamp(1, 4);
        final side = math.min((box.maxWidth - 10 * (cols - 1)) / cols, 160.0);
        return Wrap(
          spacing: 10,
          runSpacing: 12,
          children: [
            for (final (i, shot) in ScopeWords.shots.indexed)
              Builder(
                builder: (context) {
                  final site = _placed[i] ?? shot.site;
                  final tile = SizedBox(
                    width: side,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                          child: SizedBox(
                            width: side,
                            height: side,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _ScopeView(
                                  seed: i,
                                  ground: PorcelainColors.night.surface,
                                  wall: PorcelainKind.now.palette(c).fill,
                                  fold: PorcelainKind.now.palette(c).deep,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Txt.caption(shot.time),
                        Text(
                          site ?? ScopeWords.notPlaced,
                          style: PorcelainText.caption.copyWith(color: site == null ? c.warningDeep : c.muted),
                        ),
                      ],
                    ),
                  );
                  if (site != null || _signed) {
                    return Semantics(
                      label: 'Image ${shot.time}, ${site ?? 'not placed'}',
                      child: ExcludeSemantics(child: tile),
                    );
                  }
                  return Pressable(
                    onTap: () => _place(i),
                    semanticLabel: 'Image ${shot.time}, not placed. Place it',
                    child: tile,
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _signBox(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final left = _left;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (left > 0)
          Text(ScopeWords.left(left), style: PorcelainText.sub.copyWith(color: c.warningDeep))
        else
          Txt.sub('Every line checked.'),
        const SizedBox(height: 10),
        CapsuleButton(
          label: ScopeWords.sign,
          expand: true,
          onPressed: left > 0 ? null : () => setState(() => _signed = true),
        ),
      ],
    );
  }
}

/// A frame from the scope, drawn as a stand-in: the lumen dark in the middle, folds round it.
class _ScopeView extends CustomPainter {
  _ScopeView({required this.seed, required this.ground, required this.wall, required this.fold});

  final int seed;
  final Color ground;
  final Color wall;
  final Color fold;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    canvas.drawCircle(c, r * 0.92, Paint()..color = wall);
    final lumen = c + Offset((seed - 1.5) * r * 0.08, (seed.isEven ? -1 : 1) * r * 0.06);
    final line = Paint()
      ..color = fold
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.04)
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 7; k++) {
      final a = k * math.pi * 2 / 7 + seed * 0.4;
      final from = lumen + Offset(math.cos(a), math.sin(a)) * r * 0.2;
      final to = c + Offset(math.cos(a + 0.25), math.sin(a + 0.25)) * r * 0.82;
      final mid = Offset.lerp(from, to, 0.5)! + Offset(math.cos(a + 1.5), math.sin(a + 1.5)) * r * 0.08;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy),
        line,
      );
    }
    canvas.drawCircle(lumen, r * 0.18, Paint()..color = ground);
  }

  @override
  bool shouldRepaint(_ScopeView old) => old.seed != seed || old.wall != wall;
}

// ---------------------------------------------------------------------------------------------------------------- S29

typedef LabRow = ({String name, String value, String unit, String range, String? mark});

abstract final class AnaesWords {
  static const title = 'Pre-anaesthetic check';
  static const who = 'Kavita Joshi, 52';
  static const list = 'Theatre 2 · Wed 9 Dec, 8:30 am · with Dr Rakesh Iyer';
  static const away =
      'While you were away: her blood results came in from the lab at 4:10 pm and are below. The '
      'fasting note is drafted from your rule; it goes only when you send it.';

  static const history = [
    ('Earlier anaesthesia', 'Once, in 2019. She said there was no problem.', 'Her answer, 7 Dec'),
    ('Stairs', 'She climbs two floors without stopping, she said.', 'Her answer, 7 Dec'),
    ('Snoring', 'She said yes, loud.', 'Her answer, 7 Dec'),
    ('Allergies', 'Penicillin.', 'Her card'),
    ('Medicines', '2, as her doctors wrote them; the list is in her record.', 'Her medicines'),
  ];
  static const historyRule = 'Her own answers and her card, as given. Nothing here is our reading of them.';

  static const mallampati = ['I', 'II', 'III', 'IV'];
  static const neck = ['Full', 'Reduced'];
  static const teeth = ['Own', 'Dentures', 'Loose'];
  static const notEntered = 'Not entered';
  static const airwayRule = 'Only what you enter after you see her. Nothing is filled in for you.';

  static const labs = <LabRow>[
    (name: 'Haemoglobin', value: '12.4', unit: 'g/dL', range: '11.5–15.5', mark: null),
    (name: 'Platelets', value: '2.6', unit: 'lakh/cumm', range: '1.5–4.0', mark: null),
    (name: 'Creatinine', value: '0.8', unit: 'mg/dL', range: '0.5–1.1', mark: null),
    (name: 'Sugar, fasting', value: '104', unit: 'mg/dL', range: '70–100', mark: 'H'),
    (name: 'Potassium', value: '4.1', unit: 'mmol/L', range: '3.5–5.1', mark: null),
  ];
  static const labFrom = 'From Shalby Labs, 8 Dec, 4:10 pm. Values, ranges and marks as the lab printed them.';
  static const inrWait = 'INR: asked 7 Dec, 11:00 am. Not back yet.';
  static const ecg = 'ECG, 12-lead, 7 Dec: the trace is in her record. Read by you; we don’t read ECGs.';

  static const rule = 'Your rule, set 2 Mar: solids 6 hours, clear fluids 2 hours before the list starts.';
  static const solidsH = 6;
  static const fluidsH = 2;
  static const startH = 8;
  static const startM = 30;

  /// The clock time [hoursBefore] hours before a list that starts at [h]:[m], across midnight too.
  static String clock(int h, int m, int hoursBefore) {
    final t = ((h - hoursBefore) % 24 + 24) % 24;
    final h12 = t % 12 == 0 ? 12 : t % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${t < 12 ? 'am' : 'pm'}';
  }

  static String get solids => 'Nothing to eat after ${clock(startH, startM, solidsH)}.';
  static String get fluids => 'Clear fluids only until ${clock(startH, startM, fluidsH)}, then nothing by mouth.';
  static String get draft =>
      'Kavita, for your operation tomorrow at ${clock(startH, startM, 0)}: ${solids[0].toLowerCase()}${solids.substring(1)} '
      '$fluids Dr Nisha Verma';
  static const send = 'Send it to her';
  static const sent = 'Sent to her phone at 5:46 pm.';
  static const changeWords = 'Change the words';

  static const asa = ['I', 'II', 'III', 'IV', 'V', 'VI'];
  static const asaNone = 'Your grade. Never computed or suggested.';
  static const asaWords = 'In ASA’s own words';
  static const asaSource =
      'From the ASA Physical Status Classification System (American Society of Anesthesiologists, '
      'last amended 2020), word for word.';
  static const asaDefs = [
    'A normal healthy patient.',
    'A patient with mild systemic disease.',
    'A patient with severe systemic disease.',
    'A patient with severe systemic disease that is a constant threat to life.',
    'A moribund patient who is not expected to survive without the operation.',
    'A declared brain-dead patient whose organs are being removed for donor purposes.',
  ];
  static const emergency = 'E · emergency';

  static const sign = 'Sign the check';
  static const signed = 'Signed 5:52 pm by Dr Nisha Verma. Ticked on her pre-op list.';
  static const preOp = 'See her pre-op list';

  static String grade(int i, bool e) => 'ASA ${asa[i]}${e ? 'E' : ''}, chosen by you at 5:48 pm.';

  static String still(List<String> missing) => 'Still to enter: ${missing.join(', ')}.';
}

/// S29. The pre-anaesthetic check: her history, the airway you enter, results as printed, fasting from your rule, your grade.
class ProPreAnaesthetic extends StatefulWidget {
  const ProPreAnaesthetic({super.key, this.signed = false});

  final bool signed;

  @override
  State<ProPreAnaesthetic> createState() => _ProPreAnaestheticState();
}

class _ProPreAnaestheticState extends State<ProPreAnaesthetic> {
  late bool _signed = widget.signed;
  late String? _mallampati = 'II';
  late String? _mouth = '4 cm';
  late String? _thyro = widget.signed ? '7 cm' : null;
  late String? _neck = 'Full';
  late String? _teeth = widget.signed ? 'Own' : null;
  late int? _asa = widget.signed ? 1 : null;
  late bool _e = false;
  late bool _sent = widget.signed;
  late String _draft = AnaesWords.draft;

  List<String> get _missing => [
    if (_mallampati == null) 'Mallampati',
    if (_mouth == null) 'mouth opening',
    if (_thyro == null) 'thyromental distance',
    if (_neck == null) 'neck movement',
    if (_teeth == null) 'teeth',
    if (_asa == null) 'ASA grade',
  ];

  Future<void> _enter(String title, String? now, ValueChanged<String> save) => showPorcelainSheet<void>(
    context,
    title: title,
    builder: (sheet) => ProEditField(
      text: now ?? '',
      lines: 1,
      onSave: (v) {
        if (v.trim().isEmpty) return;
        setState(() => save(v.trim()));
        Navigator.of(sheet).pop();
      },
    ),
  );

  Future<void> _asaSheet() => showPorcelainSheet<void>(
    context,
    title: AnaesWords.asaWords,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, d) in AnaesWords.asaDefs.indexed) ...[
          Txt.sub('ASA ${AnaesWords.asa[i]}', bold: true),
          Txt.sub(d),
          const SizedBox(height: 8),
        ],
        Txt.caption(AnaesWords.asaSource),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: AnaesWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(AnaesWords.who, bold: true),
          Txt.label(AnaesWords.list, muted: true),
          if (!_signed) Txt.label(AnaesWords.away, muted: true),
        ],
      ),
      sections: [
        if (_signed)
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(padding: const EdgeInsets.only(top: 2), child: CheckBead(Check.done, size: 18)),
                    const SizedBox(width: 10),
                    Expanded(child: Txt.sub(AnaesWords.signed)),
                  ],
                ),
                const SizedBox(height: 12),
                CapsuleButton(label: AnaesWords.preOp, tone: CapsuleTone.white, onPressed: () => to(context, 'S23')),
              ],
            ),
          ),
        Section('Her history', child: _history(context)),
        Section('Airway', child: _airway(context)),
        Section('Results', child: _results(context)),
        Section('Fasting', child: _fasting(context)),
        Section('ASA grade', child: _grade(context)),
        if (!_signed) ...[
          if (_missing.isNotEmpty)
            Text(AnaesWords.still(_missing), style: PorcelainText.sub.copyWith(color: c.warningDeep))
          else
            Txt.sub('Everything entered.'),
          CapsuleButton(
            label: AnaesWords.sign,
            expand: true,
            onPressed: _missing.isEmpty ? () => setState(() => _signed = true) : null,
          ),
        ],
      ],
    );
  }

  Widget _rule(BuildContext context) => Container(
    height: 1,
    margin: const EdgeInsets.symmetric(vertical: 10),
    color: Porcelain.of(context).colors.hairline,
  );

  Widget _history(BuildContext context) => PorcelainCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (k, v, from)) in AnaesWords.history.indexed) ...[
          if (i > 0) _rule(context),
          Txt.caption(k.toUpperCase()),
          Txt.sub(v),
          Txt.caption(from),
        ],
        _rule(context),
        Txt.caption(AnaesWords.historyRule),
      ],
    ),
  );

  Widget _airway(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    Widget chips(String label, List<String> options, String? now, ValueChanged<String> pick) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.caption(label.toUpperCase()),
        if (now == null) Text(AnaesWords.notEntered, style: PorcelainText.label.copyWith(color: c.warningDeep)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              PzChip(o, on: now == o, palette: p.palette, onTap: _signed ? null : () => setState(() => pick(o))),
          ],
        ),
      ],
    );
    Widget typed(String label, String? now, ValueChanged<String> save) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.caption(label.toUpperCase()),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (now == null)
              Text(AnaesWords.notEntered, style: PorcelainText.sub.copyWith(color: c.warningDeep))
            else
              Txt.sub(now, bold: true),
            if (!_signed)
              Pressable(
                onTap: () => _enter(label, now, save),
                semanticLabel: now == null ? 'Enter $label' : 'Change $label',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Txt.label(now == null ? 'Enter' : 'Change', bold: true),
                ),
              ),
          ],
        ),
      ],
    );
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          chips('Mallampati, as you see it', AnaesWords.mallampati, _mallampati, (v) => _mallampati = v),
          _rule(context),
          typed('Mouth opening', _mouth, (v) => _mouth = v),
          _rule(context),
          typed('Thyromental distance', _thyro, (v) => _thyro = v),
          _rule(context),
          chips('Neck movement', AnaesWords.neck, _neck, (v) => _neck = v),
          _rule(context),
          chips('Teeth', AnaesWords.teeth, _teeth, (v) => _teeth = v),
          _rule(context),
          Txt.caption(AnaesWords.airwayRule),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, l) in AnaesWords.labs.indexed) ...[
            if (i > 0) _rule(context),
            Txt.label(l.name, bold: true),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${l.value} ${l.unit}',
                  style: PorcelainText.sub.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
                Txt.label('Range ${l.range}', muted: true),
                if (l.mark != null) Txt.label('${l.mark}, the lab’s mark', muted: true),
              ],
            ),
          ],
          _rule(context),
          Text(AnaesWords.inrWait, style: PorcelainText.sub.copyWith(color: c.warningDeep)),
          _rule(context),
          Txt.sub(AnaesWords.ecg),
          const SizedBox(height: 8),
          Txt.caption(AnaesWords.labFrom),
        ],
      ),
    );
  }

  Widget _fasting(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.caption(AnaesWords.rule),
          const SizedBox(height: 8),
          Txt.sub(AnaesWords.solids, bold: true),
          Txt.sub(AnaesWords.fluids, bold: true),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
            child: Txt.sub(_draft),
          ),
          const SizedBox(height: 12),
          if (_sent)
            TakenPill(label: AnaesWords.sent)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                CapsuleButton(label: AnaesWords.send, onPressed: () => setState(() => _sent = true)),
                CapsuleButton(
                  label: AnaesWords.changeWords,
                  tone: CapsuleTone.white,
                  onPressed: () => _enter(AnaesWords.changeWords, _draft, (v) => _draft = v),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _grade(BuildContext context) {
    final p = Porcelain.of(context);
    final a = _asa;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub(a == null ? AnaesWords.asaNone : AnaesWords.grade(a, _e), bold: a != null),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, g) in AnaesWords.asa.indexed)
                PzChip(
                  'ASA $g',
                  on: _asa == i,
                  palette: p.palette,
                  onTap: _signed ? null : () => setState(() => _asa = i),
                ),
              PzChip(
                AnaesWords.emergency,
                on: _e,
                palette: p.palette,
                onTap: _signed ? null : () => setState(() => _e = !_e),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Pressable(
            onTap: _asaSheet,
            semanticLabel: AnaesWords.asaWords,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Txt.label(AnaesWords.asaWords, bold: true),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S30

typedef ErPatient = ({
  String name,
  String where,
  String arrived,
  int level,
  int? was,
  String triagedBy,
  String note,
  String? seenBy,
});
typedef Ambulance = ({String unit, String eta, String sent, String words, bool fresh});

abstract final class TriageWords {
  static const title = 'Emergency';
  static const now = '10:14';
  static const place = 'Shalby ER · from ApneDoctors OS · 10:14';
  static const stalePlace = 'Shalby ER · from ApneDoctors OS';
  static const stale = 'Can’t reach the ER board. Showing it as read at 10:12; nothing new is made up.';
  static const away =
      'While you were away: ambulance 2 sent its crew’s words at 10:12. Fatima Khan was re-triaged at '
      '10:11.';
  static const scale = 'Emergency Severity Index (ESI), as Shalby ER triages';
  static const esiWords = 'In ESI’s own words';
  static const esiSource = 'From the Emergency Severity Index Implementation Handbook (ENA, 2023), in short.';
  static const esiDefs = [
    'Needs an immediate life-saving intervention.',
    'A high-risk situation, or new confusion, lethargy or disorientation, or severe pain or distress.',
    'Needs two or more different resources.',
    'Needs one resource.',
    'Needs no resources.',
  ];

  /// Shalby ER's own times to a doctor for each level, in minutes; 0 is at once.
  static const times = [0, 10, 30, 60, 120];
  static const timesNote =
      'The times to a doctor are Shalby ER’s own, set by the ER: at once, 10, 30, 60 and 120 '
      'minutes.';
  static const onWay = 'On the way';
  static const notTriaged = 'Not triaged yet. The triage nurse decides at the door.';
  static const crew = 'The crew’s words';
  static const ready = 'Ask the desk to ready a bay';
  static const asked = 'Desk asked, 10:14';
  static const take = 'I’ll see them';
  static const mine = 'You, from 10:14';
  static const rule = 'Levels are the triage nurse’s, never ours. Nothing here is coloured by level.';

  static const patients = <ErPatient>[
    (
      name: 'Suresh Patel, 64',
      where: 'Resus 1',
      arrived: '10:02',
      level: 1,
      was: null,
      triagedBy: 'Nurse Rekha, 10:02',
      note: 'By ambulance. Not answering when spoken to.',
      seenBy: 'Dr Mehul Shah',
    ),
    (
      name: 'Pooja Nair, 29',
      where: 'Bay 3',
      arrived: '9:51',
      level: 2,
      was: null,
      triagedBy: 'Nurse Rekha, 9:53',
      note: 'Pain she calls ten out of ten.',
      seenBy: 'You',
    ),
    (
      name: 'Harish Kumar, 71',
      where: 'Bay 5',
      arrived: '10:08',
      level: 2,
      was: null,
      triagedBy: 'Nurse Rekha, 10:10',
      note: 'Confused since this morning, his son says.',
      seenBy: null,
    ),
    (
      name: 'Anil Mehra, 45',
      where: 'Bay 7',
      arrived: '9:30',
      level: 3,
      was: null,
      triagedBy: 'Nurse Joseph, 9:34',
      note: 'Belly pain since last night.',
      seenBy: null,
    ),
    (
      name: 'Fatima Khan, 33',
      where: 'Chair 2',
      arrived: '10:00',
      level: 3,
      was: 4,
      triagedBy: 'Nurse Joseph, 10:11',
      note: 'Fever for three days; now dizzy standing up.',
      seenBy: null,
    ),
    (
      name: 'Rohan Das, 19',
      where: 'Chair 4',
      arrived: '9:45',
      level: 4,
      was: null,
      triagedBy: 'Nurse Joseph, 9:47',
      note: 'Cut on his left hand, bleeding stopped.',
      seenBy: null,
    ),
    (
      name: 'Meena Iyer, 8',
      where: 'Chair 6',
      arrived: '10:05',
      level: 5,
      was: null,
      triagedBy: 'Nurse Joseph, 10:06',
      note: 'With her mother. Rash on her arm since yesterday.',
      seenBy: null,
    ),
  ];

  static const ambulances = <Ambulance>[
    (
      unit: '108 · GJ-01-GA-4412',
      eta: 'about 6 min',
      sent: '10:09',
      words: 'Woman, about 70, fell at home, can’t stand, awake and talking.',
      fresh: false,
    ),
    (
      unit: 'Shalby ambulance 2',
      eta: 'about 15 min',
      sent: '10:12',
      words: 'Man, 52, breathless since morning, on oxygen 4 litres.',
      fresh: true,
    ),
  ];

  static int mins(String from, [String to = now]) {
    int m(String t) => int.parse(t.split(':')[0]) * 60 + int.parse(t.split(':')[1]);
    return m(to) - m(from);
  }

  /// The wait past the ER's own time, said with both numbers; null when within it or already seen.
  static String? past(ErPatient p) {
    if (p.seenBy != null) return null;
    final waited = mins(p.arrived);
    final limit = times[p.level - 1];
    if (waited <= limit) return null;
    return limit == 0
        ? 'Waiting $waited min; Shalby’s time for ESI ${p.level} is at once.'
        : 'Waiting $waited min, past Shalby’s $limit for ESI ${p.level}.';
  }

  static String waiting(ErPatient p) => switch (p.seenBy) {
    null => 'Not seen by a doctor yet',
    'You' => 'Seen by you',
    final who => 'Seen by $who',
  };
}

/// S30. The triage board in the hospital's own scale, linked to the ApneDoctors OS ER, with ambulances on the way.
class ProTriage extends StatefulWidget {
  const ProTriage({super.key, this.stale = false});

  final bool stale;

  @override
  State<ProTriage> createState() => _ProTriageState();
}

class _ProTriageState extends State<ProTriage> {
  final Set<int> _mine = {};
  final Set<int> _desk = {};

  Future<void> _esi() => showPorcelainSheet<void>(
    context,
    title: TriageWords.esiWords,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, d) in TriageWords.esiDefs.indexed) ...[
          Txt.sub('ESI ${i + 1}', bold: true),
          Txt.sub(d),
          const SizedBox(height: 8),
        ],
        Txt.caption(TriageWords.esiSource),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final stale = widget.stale;
    return DetailScaffold(
      title: TriageWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!stale) const LiveDot(),
              Txt.sub(stale ? TriageWords.stalePlace : TriageWords.place, bold: true),
            ],
          ),
          if (stale)
            Text(TriageWords.stale, style: PorcelainText.label.copyWith(color: c.warningDeep))
          else
            Txt.label(TriageWords.away, muted: true),
        ],
      ),
      sections: [
        if (!stale) Section(TriageWords.onWay, child: _ambulances(context)),
        _summary(context),
        for (var level = 1; level <= 5; level++) _level(context, level),
        Txt.caption(TriageWords.timesNote),
        Txt.label(TriageWords.rule, muted: true),
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.caption(TriageWords.scale),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var level = 1; level <= 5; level++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(PorcelainRadius.pill),
                  border: Border.all(color: c.hairline),
                ),
                child: Txt.label(
                  'ESI $level · ${TriageWords.patients.where((p) => p.level == level).length}',
                  bold: true,
                ),
              ),
          ],
        ),
        Pressable(
          onTap: _esi,
          semanticLabel: TriageWords.esiWords,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Txt.label(TriageWords.esiWords, bold: true),
          ),
        ),
      ],
    );
  }

  Widget _ambulances(BuildContext context) {
    return Column(
      children: [
        for (final (i, a) in TriageWords.ambulances.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [if (a.fresh) const NewDot(), Txt.sub(a.unit, bold: true), Txt.label(a.eta, muted: true)],
                ),
                const SizedBox(height: 8),
                Txt.caption('${TriageWords.crew}, ${a.sent}'),
                Txt.sub('“${a.words}”'),
                const SizedBox(height: 6),
                Txt.caption(TriageWords.notTriaged),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _desk.contains(i)
                      ? TakenPill(label: TriageWords.asked)
                      : CapsuleButton(
                          label: TriageWords.ready,
                          tone: CapsuleTone.white,
                          onPressed: () => setState(() => _desk.add(i)),
                        ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _level(BuildContext context, int level) {
    final c = Porcelain.of(context).colors;
    final here = [
      for (final (i, p) in TriageWords.patients.indexed)
        if (p.level == level) (i, p),
    ];
    final limit = TriageWords.times[level - 1];
    return Section(
      'ESI $level · ${limit == 0 ? 'a doctor at once' : 'a doctor within $limit min'}',
      child: here.isEmpty
          ? PorcelainCard(child: Txt.sub('Nobody at ESI $level now.'))
          : Column(
              children: [
                for (final (k, (i, p)) in here.indexed) ...[
                  if (k > 0) const SizedBox(height: 10),
                  PorcelainCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [Txt.sub(p.name, bold: true), Txt.label(p.where, muted: true)],
                        ),
                        Txt.label('Came in ${p.arrived} · ${TriageWords.mins(p.arrived)} min ago', muted: true),
                        const SizedBox(height: 6),
                        Txt.sub('“${p.note}”'),
                        Txt.caption('Triage note'),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            children: [
                              if (p.was case final was?)
                                TextSpan(
                                  text: 'ESI $was ',
                                  style: TextStyle(color: c.muted, decoration: TextDecoration.lineThrough),
                                ),
                              TextSpan(
                                text: 'ESI ${p.level}',
                                style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                              ),
                              TextSpan(
                                text: ' · ${p.was == null ? 'set' : 're-triaged'} by ${p.triagedBy}',
                                style: TextStyle(color: c.muted),
                              ),
                            ],
                          ),
                          style: PorcelainText.label,
                        ),
                        const SizedBox(height: 6),
                        if (_mine.contains(i))
                          Txt.sub(TriageWords.mine, bold: true)
                        else
                          Txt.sub(TriageWords.waiting(p)),
                        if (!_mine.contains(i))
                          if (TriageWords.past(p) case final line?)
                            Text(line, style: PorcelainText.sub.copyWith(color: c.warningDeep)),
                        if (p.seenBy == null && !widget.stale) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _mine.contains(i)
                                ? CapsuleButton(
                                    label: 'Undo',
                                    tone: CapsuleTone.white,
                                    onPressed: () => setState(() => _mine.remove(i)),
                                  )
                                : CapsuleButton(label: TriageWords.take, onPressed: () => setState(() => _mine.add(i))),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S31

typedef SkinPhoto = ({String date, String how, bool dermoscopy, bool phone, String? measure});
typedef SkinPin = ({bool back, Offset at, String spot, List<SkinPhoto> photos});

abstract final class SkinWords {
  static const title = 'Skin';
  static const who = 'Nikhil Rao, 34';
  static const away =
      'While you were away: he sent a photo of pin 1 from his phone on 6 Dec. It’s on its timeline, marked '
      'as his.';
  static const yes = 'His yes for photos at this visit: 10:40, for his record and his doctors only.';
  static const front = 'Front';
  static const backSide = 'Back';
  static const facing = 'As he faces you: his left is on your right.';
  static const add = 'Add a pin';
  static const adding = 'Tap the map where it is.';
  static const cancel = 'Cancel';
  static const none = 'No pins yet. Add one where you want to follow a spot over time.';
  static const today = 'Add today’s photo';
  static const todayDone = 'Today’s photo is on the timeline.';
  static const sideBy = 'First and latest';
  static const sideRule = 'Side by side only: no score and no measure of change.';
  static const phoneNote = 'From his phone: light and distance aren’t the clinic’s.';
  static const measureRule = 'Sizes only as you measured them. Nothing is measured from a photo.';

  static const pins = <SkinPin>[
    (
      back: false,
      at: Offset(.76, .34),
      spot: 'Left upper arm, outer side',
      photos: [
        (date: '12 Mar', how: 'Dermatoscope, in clinic', dermoscopy: true, phone: false, measure: '4 mm'),
        (date: '14 Jun', how: 'Dermatoscope, in clinic', dermoscopy: true, phone: false, measure: '4 mm'),
        (date: '9 Sep', how: 'Clinic camera', dermoscopy: false, phone: false, measure: null),
        (date: '6 Dec', how: 'His phone, sent from home', dermoscopy: false, phone: true, measure: null),
      ],
    ),
    (
      back: false,
      at: Offset(.42, .28),
      spot: 'Chest, right of the breastbone',
      photos: [
        (date: '12 Mar', how: 'Clinic camera', dermoscopy: false, phone: false, measure: null),
        (date: '9 Sep', how: 'Clinic camera', dermoscopy: false, phone: false, measure: null),
      ],
    ),
    (
      back: true,
      at: Offset(.62, .27),
      spot: 'Back, right shoulder blade',
      photos: [
        (date: '14 Jun', how: 'Dermatoscope, in clinic', dermoscopy: true, phone: false, measure: '6 mm'),
        (date: '9 Sep', how: 'Dermatoscope, in clinic', dermoscopy: true, phone: false, measure: '6 mm'),
      ],
    ),
  ];

  static String count(int n) => n == 1 ? '1 photo' : '$n photos';
}

/// S31. The body map with numbered pins, each pin's photos over time, the first and the latest side by side.
class ProSkin extends StatefulWidget {
  const ProSkin({super.key, this.back = false, this.none = false});

  final bool back;
  final bool none;

  @override
  State<ProSkin> createState() => _ProSkinState();
}

class _ProSkinState extends State<ProSkin> {
  late bool _back = widget.back;
  late final List<SkinPin> _pins = widget.none ? [] : [...SkinWords.pins];
  late int? _pin = widget.none ? null : (widget.back ? 2 : 0);
  final Set<int> _today = {};
  bool _adding = false;

  static const _mapH = 300.0;

  /// Where a point lands in the drawing's own fractions, in the same box the painter draws the body in.
  Offset _toBody(Offset local, Size size) {
    final w = _mapH * .5;
    final ox = (size.width - w) / 2;
    return Offset((local.dx - ox) / w, local.dy / _mapH);
  }

  void _tapMap(Offset local, Size size) {
    final f = _toBody(local, size);
    if (_adding) {
      if (f.dx < 0 || f.dx > 1 || f.dy < 0 || f.dy > 1) return;
      final i = _pins.length;
      setState(() {
        _pins.add((back: _back, at: f, spot: 'Pin ${i + 1}', photos: const []));
        _pin = i;
        _adding = false;
      });
      _name(i);
      return;
    }
    final w = _mapH * .5;
    for (final (i, p) in _pins.indexed) {
      if (p.back != _back) continue;
      final at = Offset(p.at.dx * w, p.at.dy * _mapH);
      final here = Offset(f.dx * w, f.dy * _mapH);
      if ((at - here).distance < 22) {
        setState(() => _pin = i);
        return;
      }
    }
  }

  Future<void> _name(int i) => showPorcelainSheet<void>(
    context,
    title: 'Where is pin ${i + 1}? In your words',
    builder: (sheet) => ProEditField(
      text: '',
      lines: 1,
      onSave: (v) {
        if (v.trim().isEmpty) return;
        final p = _pins[i];
        setState(() => _pins[i] = (back: p.back, at: p.at, spot: v.trim(), photos: p.photos));
        Navigator.of(sheet).pop();
      },
    ),
  );

  List<SkinPhoto> _photos(int i) => [
    ..._pins[i].photos,
    if (_today.contains(i))
      (date: '8 Dec', how: 'Dermatoscope, in clinic', dermoscopy: true, phone: false, measure: null),
  ];

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pin = _pin;
    return DetailScaffold(
      title: SkinWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub('${SkinWords.who} · ${_pins.length} ${_pins.length == 1 ? 'pin' : 'pins'}', bold: true),
          if (!widget.none) Txt.label(SkinWords.away, muted: true),
          Txt.label(SkinWords.yes, muted: true),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PzChip(SkinWords.front, on: !_back, palette: p.palette, onTap: () => setState(() => _back = false)),
                  PzChip(SkinWords.backSide, on: _back, palette: p.palette, onTap: () => setState(() => _back = true)),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  final size = Size(box.maxWidth, _mapH);
                  final shown = [
                    for (final (i, q) in _pins.indexed)
                      if (q.back == _back) (i, q),
                  ];
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tapMap(d.localPosition, size),
                    child: Semantics(
                      label:
                          '${_back ? 'Back' : 'Front'} of the body. '
                          '${shown.isEmpty ? 'No pins here.' : shown.map((e) => 'Pin ${e.$1 + 1}, ${e.$2.spot}').join('. ')}',
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: size,
                            painter: _SkinMapPainter(
                              back: _back,
                              pins: [for (final (i, q) in shown) (i + 1, q.at, i == pin)],
                              ink: c.ink,
                              print: PorcelainKind.now.palette(c).fill,
                              card: c.card,
                              text: MediaQuery.textScalerOf(context).scale(12).clamp(12.0, 16.0),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Txt.caption(_back ? 'His back, as you see it.' : SkinWords.facing),
              const SizedBox(height: 10),
              if (_adding)
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Txt.sub(SkinWords.adding, bold: true),
                    CapsuleButton(
                      label: SkinWords.cancel,
                      tone: CapsuleTone.white,
                      onPressed: () => setState(() => _adding = false),
                    ),
                  ],
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: SkinWords.add,
                    tone: CapsuleTone.white,
                    onPressed: () => setState(() => _adding = true),
                  ),
                ),
            ],
          ),
        ),
        if (_pins.isEmpty) PorcelainCard(child: Txt.sub(SkinWords.none)),
        if (_pins.isNotEmpty) Section('Pins', child: _list(context)),
        if (pin != null) ..._timeline(context, pin),
        Txt.label(SkinWords.measureRule, muted: true),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, q) in _pins.indexed) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
            Pressable(
              onTap: () => setState(() {
                _pin = i;
                _back = q.back;
              }),
              semanticLabel: 'Pin ${i + 1}, ${q.spot}, ${SkinWords.count(_photos(i).length)}',
              child: Row(
                children: [
                  _PinBadge(i + 1, on: i == _pin),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.sub(q.spot, bold: i == _pin),
                        Txt.caption('${q.back ? 'Back' : 'Front'} · ${SkinWords.count(_photos(i).length)}'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _timeline(BuildContext context, int i) {
    final c = Porcelain.of(context).colors;
    final photos = _photos(i);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final pin = _pins[i];
    return [
      Section(
        'Pin ${i + 1} · ${pin.spot}',
        child: PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (photos.isEmpty) Txt.sub('No photos of this pin yet.'),
              for (final (k, ph) in photos.indexed) ...[
                if (k > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                Builder(
                  builder: (context) {
                    final big = scale > 1.3;
                    final thumb = SizedBox(
                      width: 64 * scale.clamp(1.0, 1.4),
                      height: 64 * scale.clamp(1.0, 1.4),
                      child: _SkinThumb(dermoscopy: ph.dermoscopy, seed: i * 7 + k),
                    );
                    final words = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.sub(ph.date, bold: true),
                        Txt.label(ph.how, muted: true),
                        if (ph.dermoscopy) ...[
                          const SizedBox(height: 4),
                          KindPill(label: 'Dermoscopy', palette: Porcelain.of(context).palette),
                        ],
                        if (ph.measure case final m?) Txt.label('Your measure: $m'),
                      ],
                    );
                    // At large text the photo sits above its words, so "Dermatoscope" never breaks inside.
                    return big
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [thumb, const SizedBox(height: 8), words],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              thumb,
                              const SizedBox(width: 12),
                              Expanded(child: words),
                            ],
                          );
                  },
                ),
              ],
              const SizedBox(height: 12),
              if (_today.contains(i))
                TakenPill(label: SkinWords.todayDone)
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(label: SkinWords.today, onPressed: () => setState(() => _today.add(i))),
                ),
            ],
          ),
        ),
      ),
      if (photos.length >= 2) Section(SkinWords.sideBy, child: _compare(context, i, photos.first, photos.last)),
    ];
  }

  Widget _compare(BuildContext context, int i, SkinPhoto a, SkinPhoto b) {
    Widget one(SkinPhoto ph, int seed) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: _SkinThumb(dermoscopy: ph.dermoscopy, seed: seed),
        ),
        const SizedBox(height: 4),
        Txt.label(ph.date, bold: true),
        Txt.caption(ph.how),
      ],
    );
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (MediaQuery.textScalerOf(context).scale(1) > 1.3)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 200, child: one(a, i * 7)),
                const SizedBox(height: 12),
                SizedBox(width: 200, child: one(b, i * 7 + 3)),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: one(a, i * 7)),
                const SizedBox(width: 10),
                Expanded(child: one(b, i * 7 + 3)),
              ],
            ),
          const SizedBox(height: 10),
          if (a.phone || b.phone) Txt.caption(SkinWords.phoneNote),
          Txt.caption(SkinWords.sideRule),
        ],
      ),
    );
  }
}

class _PinBadge extends StatelessWidget {
  const _PinBadge(this.n, {this.on = false});

  final int n;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final side = 28 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Container(
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? c.ink : c.card,
        shape: BoxShape.circle,
        border: Border.all(color: c.ink, width: 1.6),
      ),
      child: Text(
        '$n',
        style: PorcelainText.label.copyWith(color: on ? c.inkOn : c.ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A skin photo drawn as a stand-in: a patch of skin with a small mark; dermoscopy seen through its round lens.
class _SkinThumb extends StatelessWidget {
  const _SkinThumb({required this.dermoscopy, required this.seed});

  final bool dermoscopy;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final warm = PorcelainKind.now.palette(c);
    return ClipRRect(
      borderRadius: BorderRadius.circular(PorcelainRadius.chip),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SkinThumbPainter(
            dermoscopy: dermoscopy,
            seed: seed,
            ground: PorcelainColors.night.surface,
            skin: warm.fill,
            mark: warm.deep,
          ),
        ),
      ),
    );
  }
}

class _SkinThumbPainter extends CustomPainter {
  _SkinThumbPainter({
    required this.dermoscopy,
    required this.seed,
    required this.ground,
    required this.skin,
    required this.mark,
  });

  final bool dermoscopy;
  final int seed;
  final Color ground;
  final Color skin;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    if (dermoscopy) {
      canvas.drawRect(Offset.zero & size, Paint()..color = ground);
      canvas.drawCircle(c, r * 0.92, Paint()..color = skin);
    } else {
      canvas.drawRect(Offset.zero & size, Paint()..color = skin);
    }
    final blob = Path();
    const n = 9;
    for (var k = 0; k <= n; k++) {
      final a = k * math.pi * 2 / n;
      final wobble = 1 + 0.12 * math.sin(a * 3 + seed);
      final pt = c + Offset(math.cos(a), math.sin(a)) * r * (dermoscopy ? 0.34 : 0.18) * wobble;
      k == 0 ? blob.moveTo(pt.dx, pt.dy) : blob.lineTo(pt.dx, pt.dy);
    }
    blob.close();
    canvas.drawPath(blob, Paint()..color = mark.withValues(alpha: 0.55));
    if (dermoscopy) {
      canvas.drawCircle(c, r * 0.12, Paint()..color = mark.withValues(alpha: 0.8));
    }
  }

  @override
  bool shouldRepaint(_SkinThumbPainter old) => old.seed != seed || old.dermoscopy != dermoscopy || old.skin != skin;
}

/// The body front or back, in riso, with numbered pins; the chosen pin filled.
class _SkinMapPainter extends CustomPainter {
  _SkinMapPainter({
    required this.back,
    required this.pins,
    required this.ink,
    required this.print,
    required this.card,
    required this.text,
  });

  final bool back;
  final List<(int, Offset, bool)> pins;
  final Color ink;
  final Color print;
  final Color card;
  final double text;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = h * .5;
    final ox = (size.width - w) / 2;
    Offset p(double x, double y) => Offset(ox + x * w, y * h);
    final body = Path()
      ..addOval(Rect.fromCenter(center: p(.5, .08), width: w * .26, height: h * .13))
      ..moveTo(p(.3, .2).dx, p(.3, .2).dy)
      ..quadraticBezierTo(p(.5, .16).dx, p(.5, .16).dy, p(.7, .2).dx, p(.7, .2).dy)
      ..lineTo(p(.86, .5).dx, p(.86, .5).dy)
      ..lineTo(p(.78, .52).dx, p(.78, .52).dy)
      ..lineTo(p(.68, .32).dx, p(.68, .32).dy)
      ..lineTo(p(.68, .56).dx, p(.68, .56).dy)
      ..lineTo(p(.64, .97).dx, p(.64, .97).dy)
      ..lineTo(p(.53, .97).dx, p(.53, .97).dy)
      ..lineTo(p(.5, .62).dx, p(.5, .62).dy)
      ..lineTo(p(.47, .97).dx, p(.47, .97).dy)
      ..lineTo(p(.36, .97).dx, p(.36, .97).dy)
      ..lineTo(p(.32, .56).dx, p(.32, .56).dy)
      ..lineTo(p(.32, .32).dx, p(.32, .32).dy)
      ..lineTo(p(.22, .52).dx, p(.22, .52).dy)
      ..lineTo(p(.14, .5).dx, p(.14, .5).dy)
      ..close();
    canvas.save();
    canvas.translate(4, 4);
    canvas.drawPath(body, Paint()..color = print);
    canvas.restore();
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(body, line);
    if (back) {
      canvas.drawLine(p(.5, .2), p(.5, .55), line..strokeWidth = 1.2);
    }
    for (final (n, at, on) in pins) {
      final o = p(at.dx, at.dy);
      final r = text * 0.95;
      canvas.drawCircle(o, r, Paint()..color = on ? ink : card);
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '$n',
          style: PorcelainText.caption.copyWith(
            color: on ? card : ink,
            fontSize: text,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_SkinMapPainter old) => true;
}

// ---------------------------------------------------------------------------------------------------------------- S32

typedef MindScale = ({String name, String source, List<String> items, List<(int, int, String)> bands});

abstract final class PsychWords {
  static const title = 'Psychiatry';
  static const who = 'Kabir Shah, 29 · seeing you at 11:00';
  static const away = 'While you were away: he filled in PHQ-9 and GAD-7 at 9:12, the morning of his visit.';
  static const phone = '9898012345';
  static const dates = ['8 Sep', '6 Oct', '3 Nov', '1 Dec', 'Today'];
  static const answerWords = ['Not at all', 'Several days', 'More than half the days', 'Nearly every day'];
  static const over = 'Over the last 2 weeks, as he answered.';

  static const phq9 = (
    name: 'PHQ-9',
    source: 'PHQ-9: Kroenke, Spitzer and Williams, 2001. Free to use.',
    items: [
      'Little interest or pleasure in doing things',
      'Feeling down or hopeless',
      'Trouble falling or staying asleep, or sleeping too much',
      'Feeling tired or having little energy',
      'Poor appetite or overeating',
      'Feeling bad about yourself',
      'Trouble concentrating',
      'Moving or speaking slowly, or being restless',
      'Thoughts of being better off dead, or of hurting yourself',
    ],
    bands: [(0, 4, 'minimal'), (5, 9, 'mild'), (10, 14, 'moderate'), (15, 19, 'moderately severe'), (20, 27, 'severe')],
  );

  static const gad7 = (
    name: 'GAD-7',
    source: 'GAD-7: Spitzer, Kroenke, Williams and Löwe, 2006. Free to use.',
    items: [
      'Feeling nervous or on edge',
      'Not being able to stop or control worrying',
      'Worrying too much about different things',
      'Trouble relaxing',
      'Being so restless it’s hard to sit still',
      'Becoming easily annoyed or irritable',
      'Feeling afraid, as if something awful might happen',
    ],
    bands: [(0, 4, 'minimal'), (5, 9, 'mild'), (10, 14, 'moderate'), (15, 21, 'severe')],
  );

  /// His answers, each 0 to 3, by date; null where he left one blank.
  static const phqAnswers = <List<int?>>[
    [2, 2, 3, 2, 1, 2, 2, 1, 0],
    [2, 2, 2, 2, 1, 1, 2, 1, 0],
    [1, 2, 2, 1, 1, 1, 1, 1, 0],
    [1, 1, 2, 1, 1, 1, 1, 0, 0],
    [1, 1, 2, 1, 1, 1, 1, 1, 0],
  ];
  static const gadAnswers = <List<int?>>[
    [2, 2, 2, 2, 1, 2, 1],
    [2, 2, 1, 2, null, 2, 1],
    [1, 2, 1, 1, 1, 1, 1],
    [1, 1, 1, 1, 0, 1, 1],
    [1, 1, 1, 1, 1, 1, 1],
  ];

  /// The scale's own scoring: each answer 0 to 3, added up. A blank answer means no score.
  static int? score(List<int?> answers) => answers.contains(null) ? null : answers.fold<int>(0, (sum, a) => sum + a!);

  static int max(MindScale s) => s.items.length * 3;

  static String scored(MindScale s, List<int?> answers) {
    final n = score(answers);
    if (n != null) return '$n of ${max(s)}';
    final blank = [
      for (final (i, a) in answers.indexed)
        if (a == null) i + 1,
    ];
    return 'Not scored: item ${blank.join(', ')} left blank';
  }

  /// The band in the scale's own words, only for its sheet.
  static String band(MindScale s, int n) {
    final b = s.bands.firstWhere((b) => n >= b.$1 && n <= b.$2);
    return '${b.$1}–${b.$2} ${b.$3}';
  }

  static const rule =
      'Scored as the scales say: each answer 0 to 3, added up. One left blank isn’t scored. Nothing here '
      'is coloured by score.';
  static const bandsNote = 'The cut-offs as the authors published them. They aren’t a diagnosis; you decide.';
  static const answers = 'Today’s answers';

  static const alert = 'PHQ-9 item 9 above zero today';
  static const alertAnswer = 'His answer: “Several days”, at 9:12.';
  static const alertShown =
      'It reached you the moment he answered. He was shown the crisis screen at once: Tele-MANAS '
      '14416 and 112, one tap each.';
  static const call = 'Call him';
  static const seen = 'Mark as seen';
  static const seenDone = 'Seen by you, 10:14. Kept with the alert.';

  static const ask = 'Ask him before each visit';
  static const askLine = 'He gets both the evening before. Item 9 above zero always reaches you at once.';

  static const notes = 'Private notes';
  static const locked = 'Locked with your own key';
  static const lockedLine =
      'Not in his brief or his records, and the assistant can’t read them. Only you can open them.';
  static const open = 'Open with your fingerprint';
  static const lock = 'Lock now';
  static const add = 'Add a note';
  static const law = 'Kept private under the Mental Healthcare Act 2017 (section 23, confidentiality).';
  static const sampleNotes = <(String, String)>[
    ('1 Dec', 'Exams in three weeks. Sleep is the hard part. Agreed he keeps the same wake time every day.'),
    ('3 Nov', 'Came with his sister. Talked about the move to Pune and missing home.'),
  ];
}

/// S32. PHQ-9 and GAD-7 over time; item 9 above zero at once; notes behind their own lock.
class ProPsychiatry extends ConsumerStatefulWidget {
  const ProPsychiatry({super.key, this.item9 = false, this.notes = false});

  final bool item9;
  final bool notes;

  @override
  ConsumerState<ProPsychiatry> createState() => _ProPsychiatryState();
}

class _ProPsychiatryState extends ConsumerState<ProPsychiatry> {
  late bool _open = widget.notes;
  bool _seen = false;
  bool _ask = true;
  final List<(String, String)> _notes = [...PsychWords.sampleNotes];

  List<List<int?>> get _phq => [
    ...PsychWords.phqAnswers.take(4),
    if (widget.item9) [...PsychWords.phqAnswers.last.take(8), 1] else PsychWords.phqAnswers.last,
  ];

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: PsychWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(PsychWords.who, bold: true), Txt.label(PsychWords.away, muted: true)],
      ),
      sections: [
        if (widget.item9) _alert(context),
        Section('PHQ-9 over time', child: _scale(context, PsychWords.phq9, _phq)),
        Section('GAD-7 over time', child: _scale(context, PsychWords.gad7, PsychWords.gadAnswers)),
        Txt.label(PsychWords.rule, muted: true),
        PorcelainCard(
          child: ToggleRow(
            PsychWords.ask,
            subtitle: PsychWords.askLine,
            on: _ask,
            onChanged: (v) => setState(() => _ask = v),
          ),
        ),
        Section(PsychWords.notes, child: _notesCard(context)),
      ],
    );
  }

  Widget _alert(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(child: Txt.sub(PsychWords.alert, color: c.ink, bold: true)),
            ],
          ),
          const SizedBox(height: 8),
          Txt.sub(PsychWords.alertAnswer, color: c.ink),
          const SizedBox(height: 4),
          Txt.label(PsychWords.alertShown, color: c.ink),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CapsuleButton(
                label: PsychWords.call,
                icon: RisoGlyph.phone,
                onPressed: () => ref.read(diallerProvider)(PsychWords.phone),
              ),
              if (_seen)
                TakenPill(label: PsychWords.seenDone)
              else
                CapsuleButton(
                  label: PsychWords.seen,
                  tone: CapsuleTone.white,
                  onPressed: () => setState(() => _seen = true),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _scale(BuildContext context, MindScale s, List<List<int?>> all) {
    final c = Porcelain.of(context).colors;
    final scores = [for (final a in all) PsychWords.score(a)];
    final text = MediaQuery.textScalerOf(context).scale(12).clamp(12.0, 15.0);
    final label = [for (final (i, d) in PsychWords.dates.indexed) '$d, ${PsychWords.scored(s, all[i])}'].join('. ');
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: '${s.name} over time. $label',
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: SizedBox(
                  height: 150 + text * 2,
                  child: CustomPaint(
                    painter: _ScorePainter(
                      scores: scores,
                      max: PsychWords.max(s),
                      dates: PsychWords.dates,
                      ink: c.ink,
                      line: c.hairlineStrong,
                      muted: c.muted,
                      card: c.card,
                      text: text,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, d) in PsychWords.dates.indexed) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 6), color: c.hairline),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                Txt.label(i == 4 ? 'Today, 9:12' : d, bold: i == 4),
                Txt.label(
                  PsychWords.scored(s, all[i]),
                  color: scores[i] == null ? c.warningDeep : null,
                  muted: scores[i] != null && i != 4,
                  bold: i == 4,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              CapsuleButton(
                label: PsychWords.answers,
                tone: CapsuleTone.white,
                onPressed: () => _answers(context, s, all.last),
              ),
              CapsuleButton(
                label: 'In ${s.name}’s own words',
                tone: CapsuleTone.white,
                onPressed: () => _bands(context, s, scores.last),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _answers(BuildContext context, MindScale s, List<int?> today) => showPorcelainSheet<void>(
    context,
    title: '${s.name} · today, 9:12',
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(PsychWords.over, muted: true),
          const SizedBox(height: 10),
          for (final (i, item) in s.items.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: s.name == 'PHQ-9' && i == 8 && (today[i] ?? 0) > 0 ? c.sosSoft : null,
                borderRadius: BorderRadius.circular(PorcelainRadius.chip),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.sub('${i + 1}. $item'),
                  Txt.label(
                    today[i] == null ? 'Left blank' : '${PsychWords.answerWords[today[i]!]} · ${today[i]}',
                    muted: true,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Txt.caption(s.source),
        ],
      );
    },
  );

  Future<void> _bands(BuildContext context, MindScale s, int? today) => showPorcelainSheet<void>(
    context,
    title: 'In ${s.name}’s own words',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label(PsychWords.bandsNote, muted: true),
        const SizedBox(height: 10),
        for (final b in s.bands)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Txt.sub('${b.$1}–${b.$2}  ${b.$3}')),
        if (today != null) ...[
          const SizedBox(height: 6),
          Txt.sub('Today’s $today is in its ${PsychWords.band(s, today)} band.', bold: true),
        ],
        const SizedBox(height: 10),
        Txt.caption(s.source),
      ],
    ),
  );

  Widget _notesCard(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (!_open) {
      return PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RisoIcon(RisoGlyph.lock, size: 28, color: c.ink),
                const SizedBox(width: 10),
                Expanded(child: Txt.sub(PsychWords.locked, bold: true)),
              ],
            ),
            const SizedBox(height: 6),
            Txt.label(PsychWords.lockedLine, muted: true),
            const SizedBox(height: 12),
            CapsuleButton(label: PsychWords.open, onPressed: () => setState(() => _open = true)),
            const SizedBox(height: 10),
            Txt.caption(PsychWords.law),
          ],
        ),
      );
    }
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, n) in _notes.indexed) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
            Txt.label(n.$1, bold: true),
            Txt.sub(n.$2),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              CapsuleButton(label: PsychWords.add, tone: CapsuleTone.white, onPressed: () => _add(context)),
              CapsuleButton(
                label: PsychWords.lock,
                tone: CapsuleTone.white,
                icon: RisoGlyph.lock,
                onPressed: () => setState(() => _open = false),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Txt.caption(PsychWords.law),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: 'A note for today',
    builder: (sheet) => ProEditField(
      text: '',
      lines: 4,
      onSave: (v) {
        if (v.trim().isEmpty) return;
        setState(() => _notes.insert(0, ('Today', v.trim())));
        Navigator.of(sheet).pop();
      },
    ),
  );
}

/// Scores as dots joined over time on the scale's own range; a gap where one wasn't scored. One ink for every point.
class _ScorePainter extends CustomPainter {
  _ScorePainter({
    required this.scores,
    required this.max,
    required this.dates,
    required this.ink,
    required this.line,
    required this.muted,
    required this.card,
    required this.text,
  });

  final List<int?> scores;
  final int max;
  final List<String> dates;
  final Color ink;
  final Color line;
  final Color muted;
  final Color card;
  final double text;

  TextPainter _tp(String s, Color color, {bool bold = false}) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(
        color: color,
        fontSize: text,
        height: 1,
        fontWeight: bold ? FontWeight.w700 : null,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final left = _tp('$max', muted).width + 8;
    final top = text + 6;
    final bottom = size.height - text - 10;
    final w = size.width - left - 16;
    double y(int v) => bottom - (bottom - top) * v / max;
    double x(int i) => left + 8 + w * i / (scores.length - 1);
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (final v in [0, max]) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), grid);
      final t = _tp('$v', muted);
      t.paint(canvas, Offset(0, y(v) - t.height / 2));
    }
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < scores.length; i++) {
      final a = scores[i - 1];
      final b = scores[i];
      if (a == null || b == null) continue;
      canvas.drawLine(Offset(x(i - 1), y(a)), Offset(x(i), y(b)), stroke);
    }
    // Dates that would touch the one before are left out, always keeping the last (the screen reader hears them all).
    final labels = [for (final d in dates) _tp(d, muted)];
    double lx(int i) => (x(i) - labels[i].width / 2).clamp(left, size.width - labels[i].width);
    final shown = <int>[];
    for (var i = 0; i < labels.length; i++) {
      if (shown.isEmpty || lx(i) >= lx(shown.last) + labels[shown.last].width + 6) shown.add(i);
    }
    final last = labels.length - 1;
    if (shown.last != last) {
      while (shown.isNotEmpty && lx(shown.last) + labels[shown.last].width + 6 > lx(last)) {
        shown.removeLast();
      }
      shown.add(last);
    }
    for (final i in shown) {
      labels[i].paint(canvas, Offset(lx(i), size.height - labels[i].height));
    }
    for (final (i, v) in scores.indexed) {
      if (v == null) continue;
      final o = Offset(x(i), y(v));
      canvas.drawCircle(o, 5, Paint()..color = ink);
      if (i == scores.length - 1) canvas.drawCircle(o, 9, stroke..strokeWidth = 1.5);
      final n = _tp('$v', ink, bold: true);
      n.paint(canvas, Offset((o.dx - n.width / 2).clamp(left, size.width - n.width), o.dy - n.height - 12));
    }
  }

  @override
  bool shouldRepaint(_ScorePainter old) => old.scores != scores || old.text != text || old.ink != ink;
}

// ---------------------------------------------------------------------------------------------------------------- S33

typedef BarthelItem = ({String name, List<(int, String)> levels});

abstract final class BarthelWords {
  static const title = 'Rehab';
  static const who = 'Lata Joshi, 67 · in rehab since 14 Nov';
  static const away =
      'While you were away: Arun Pillai (physiotherapy) scored 3 items at 9:40 and Nurse Joseph 2 at 7:15. '
      '5 wait for you.';
  static const dates = ['14 Nov', '21 Nov', '28 Nov', '5 Dec', 'Today'];
  static const before = [35, 50, 60, 70];
  static const source = 'Barthel Index: Mahoney and Barthel, 1965, as used in rehabilitation. Its words, its points.';
  static const asks = 'As the index asks: score what she does, not what she could do.';
  static const notYet = 'Not scored yet';
  static const today = 'Today';
  static const save = 'Save today’s score';
  static const saved = 'Saved, 10:14. Added to her line.';
  static const fim = 'FIM';
  static const fimLine = 'The FIM needs a licence from its owner. It switches on once Shalby has one.';
  static const words = 'In the index’s own words';
  static const rule =
      'Each level is chosen by the person who saw her do it. The total is the points added up; nothing '
      'here is coloured by score.';

  static const items = <BarthelItem>[
    (
      name: 'Feeding',
      levels: [(0, 'Unable'), (5, 'Needs help cutting, spreading butter, or a modified diet'), (10, 'Independent')],
    ),
    (name: 'Bathing', levels: [(0, 'Dependent'), (5, 'Independent, or in the shower')]),
    (name: 'Grooming', levels: [(0, 'Needs help with personal care'), (5, 'Independent: face, hair, teeth, shaving')]),
    (
      name: 'Dressing',
      levels: [
        (0, 'Dependent'),
        (5, 'Needs help, but does about half unaided'),
        (10, 'Independent, with buttons, zips, laces'),
      ],
    ),
    (
      name: 'Bowels',
      levels: [(0, 'Incontinent, or needs enemas given'), (5, 'Occasional accident'), (10, 'Continent')],
    ),
    (
      name: 'Bladder',
      levels: [
        (0, 'Incontinent, or catheterised and unable to manage alone'),
        (5, 'Occasional accident'),
        (10, 'Continent'),
      ],
    ),
    (
      name: 'Toilet use',
      levels: [
        (0, 'Dependent'),
        (5, 'Needs some help, but can do something alone'),
        (10, 'Independent: on and off, dressing, wiping'),
      ],
    ),
    (
      name: 'Transfers, bed to chair and back',
      levels: [
        (0, 'Unable, no sitting balance'),
        (5, 'Major help (one or two people, physical), can sit'),
        (10, 'Minor help (verbal or physical)'),
        (15, 'Independent'),
      ],
    ),
    (
      name: 'Mobility on level surfaces',
      levels: [
        (0, 'Immobile, or under 50 yards'),
        (5, 'Wheelchair independent, including corners, over 50 yards'),
        (10, 'Walks with help of one person (verbal or physical), over 50 yards'),
        (15, 'Independent, may use any aid such as a stick, over 50 yards'),
      ],
    ),
    (name: 'Stairs', levels: [(0, 'Unable'), (5, 'Needs help (verbal, physical, carrying aid)'), (10, 'Independent')]),
  ];

  /// What the others scored this morning: item → (points, who).
  static const scoredByOthers = <int, (int, String)>{
    4: (10, 'Nurse Joseph, 7:15'),
    5: (10, 'Nurse Joseph, 7:15'),
    7: (10, 'Arun Pillai, 9:40'),
    8: (10, 'Arun Pillai, 9:40'),
    9: (5, 'Arun Pillai, 9:40'),
  };

  /// The rest as she scores them in the done sample.
  static const yours = <int, int>{0: 10, 1: 0, 2: 5, 3: 10, 6: 5};

  static int max(List<BarthelItem> items) => items.fold(0, (sum, i) => sum + i.levels.last.$1);

  /// The total only when every item has a level; otherwise none.
  static int? total(Map<int, int> points) =>
      points.length < items.length ? null : points.values.fold<int>(0, (sum, p) => sum + p);

  static String left(int n) => n == 1
      ? '1 still to score. The total comes when all ten are in.'
      : '$n still to score. The total comes when all ten are in.';

  static String level(int item, int points) => items[item].levels.firstWhere((l) => l.$1 == points).$2;
}

/// S33. The Barthel Index today, item by item, and its total over time.
class ProRehab extends StatefulWidget {
  const ProRehab({super.key, this.done = false});

  final bool done;

  @override
  State<ProRehab> createState() => _ProRehabState();
}

class _ProRehabState extends State<ProRehab> {
  late final Map<int, int> _points = {
    for (final e in BarthelWords.scoredByOthers.entries) e.key: e.value.$1,
    if (widget.done) ...BarthelWords.yours,
  };
  late final Map<int, String> _by = {
    for (final e in BarthelWords.scoredByOthers.entries) e.key: e.value.$2,
    if (widget.done)
      for (final k in BarthelWords.yours.keys) k: 'You, 10:12',
  };
  late bool _saved = widget.done;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final total = BarthelWords.total(_points);
    final text = MediaQuery.textScalerOf(context).scale(12).clamp(12.0, 15.0);
    final scores = <int?>[...BarthelWords.before, if (_saved) total else null];
    final max = BarthelWords.max(BarthelWords.items);
    return DetailScaffold(
      title: BarthelWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(BarthelWords.who, bold: true), if (!widget.done) Txt.label(BarthelWords.away, muted: true)],
      ),
      sections: [
        Section(
          'Barthel Index over time',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label:
                      'Barthel Index over time. ${[for (final (i, d) in BarthelWords.dates.indexed) '$d, ${scores[i] == null ? 'not saved yet' : '${scores[i]} of $max'}'].join('. ')}',
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: SizedBox(
                        height: 150 + text * 2,
                        child: CustomPaint(
                          painter: _ScorePainter(
                            scores: scores,
                            max: max,
                            dates: BarthelWords.dates,
                            ink: c.ink,
                            line: c.hairlineStrong,
                            muted: c.muted,
                            card: c.card,
                            text: text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Txt.caption(BarthelWords.source),
              ],
            ),
          ),
        ),
        Section(
          BarthelWords.today,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(BarthelWords.asks, bold: true),
                const SizedBox(height: 8),
                for (final (i, item) in BarthelWords.items.indexed) ...[
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
                  _item(context, i, item),
                ],
                Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
                if (total == null)
                  Txt.sub(BarthelWords.left(BarthelWords.items.length - _points.length), color: c.warningDeep)
                else ...[
                  Txt.title('$total of $max'),
                  const SizedBox(height: 10),
                  if (_saved)
                    TakenPill(label: BarthelWords.saved)
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(label: BarthelWords.save, onPressed: () => setState(() => _saved = true)),
                    ),
                ],
              ],
            ),
          ),
        ),
        Txt.label(BarthelWords.rule, muted: true),
        const SoonCard(title: BarthelWords.fim, line: BarthelWords.fimLine),
      ],
    );
  }

  Widget _item(BuildContext context, int i, BarthelItem item) {
    final c = Porcelain.of(context).colors;
    final pts = _points[i];
    final top = item.levels.last.$1;
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final points = Txt.sub(pts == null ? '– of $top' : '$pts of $top', bold: pts != null, muted: pts == null);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.sub(item.name, bold: true),
        if (big) points,
        if (pts == null)
          Txt.label(BarthelWords.notYet, color: c.warningDeep)
        else ...[
          Txt.label(BarthelWords.level(i, pts)),
          Txt.caption(_by[i]!),
        ],
      ],
    );
    return Pressable(
      onTap: _saved ? null : () => _choose(context, i, item),
      semanticLabel: pts == null
          ? '${item.name}, ${BarthelWords.notYet}'
          : '${item.name}, $pts of $top, ${BarthelWords.level(i, pts)}, ${_by[i]}',
      // At large text the points sit under the name, so a long name never squeezes.
      child: big
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: words),
                const SizedBox(width: 10),
                points,
              ],
            ),
    );
  }

  Future<void> _choose(BuildContext context, int i, BarthelItem item) => showPorcelainSheet<void>(
    context,
    title: item.name,
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label('${BarthelWords.words}. ${BarthelWords.asks}', muted: true),
          const SizedBox(height: 10),
          for (final l in item.levels)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () {
                  setState(() {
                    _points[i] = l.$1;
                    _by[i] = 'You, 10:12';
                  });
                  Navigator.of(sheet).pop();
                },
                semanticLabel: '${l.$1} points, ${l.$2}',
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _points[i] == l.$1 ? c.stack1 : c.card,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                    border: Border.all(color: _points[i] == l.$1 ? c.ink : c.hairlineStrong),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 36 * MediaQuery.textScalerOf(sheet).scale(1).clamp(1.0, 2.0),
                        child: Txt.sub('${l.$1}', bold: true),
                      ),
                      Expanded(child: Txt.sub(l.$2)),
                    ],
                  ),
                ),
              ),
            ),
          Txt.caption(BarthelWords.source),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------------------- S34

typedef PlayStage = ({String name, String does});

abstract final class PlayWords {
  static const title = 'Return to play';
  static const who = 'Aditya Rao, 19 · football';
  static const away = 'While you were away: he logged stage 4 at 18:10 yesterday and 8:30 today.';
  static const awayBack = 'While you were away: his words from stage 4 reached you at 8:31.';
  static final now = DateTime(2026, 12, 8, 10, 14);
  static final setOn = DateTime(2026, 12, 1, 18, 0);
  static final cleared = [DateTime(2026, 12, 2, 11, 0), DateTime(2026, 12, 4, 10, 30), DateTime(2026, 12, 7, 10, 0)];

  static const set = 'Stages you set on 1 Dec: the Amsterdam 2022 consensus’s six steps, in its words.';
  static const source =
      'Patricios and others, British Journal of Sports Medicine, 2023 (Amsterdam 2022 consensus). Each '
      'step usually takes at least 24 hours.';
  static const stages = <PlayStage>[
    (name: 'Symptom-limited activity', does: 'Daily activities that don’t make symptoms worse.'),
    (
      name: 'Aerobic exercise',
      does: 'Light, then moderate: walking or a stationary bike, up to about 70% of maximum heart rate.',
    ),
    (
      name: 'Individual sport-specific exercise',
      does: 'Running and drills away from the team. Nothing with a risk of a blow to the head.',
    ),
    (name: 'Non-contact training drills', does: 'Harder drills with the team, such as passing. No contact.'),
    (name: 'Full contact practice', does: 'Normal training, only after a doctor clears it.'),
    (name: 'Return to sport', does: 'Normal game play.'),
  ];

  static const logs = <(String, String)>[
    ('7 Dec, 18:10', '“Passing drills with the team, no contact. Felt fine.”'),
    ('8 Dec, 8:30', '“Slept fine. Nothing new.”'),
  ];
  static const backLog = ('8 Dec, 8:30', '“Headache came back after the sprints last evening.”');
  static const backReached = 'Reached you at 8:31. He was told to stop and rest, and that you’d been told.';
  static const backTo = 'Back to stage 3';
  static const keep = 'Keep him at stage 4';
  static const kept = 'Kept at stage 4 by you, 10:14.';
  static const wentBack = 'Back at stage 3 from 10:14, by you.';

  static const coach = 'Tell his coach when you clear a stage';
  static const coachLine = 'Only the stage, never his words. He said yes on 1 Dec.';
  static const words = 'In the consensus’s own words';
  static const contact = 'Clear for full contact';
  static const contactLine =
      'Your medical clearance for full contact practice, signed with your registration '
      '(Maharashtra Medical Council 2011/04/1876).';
  static const sign = 'Sign and clear';
  static const signedLine = 'Signed by you for full contact.';

  static String when(DateTime t) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${t.day} ${m[t.month - 1]}, ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  static int hours(DateTime from) => now.difference(from).inHours;

  /// The consensus's own minimum; she can still clear sooner, after being asked.
  static bool early(DateTime from) => now.difference(from) < const Duration(hours: 24);

  static String since(DateTime from) {
    final h = hours(from);
    return 'Since ${when(from)} · ${h == 1 ? '1 hour' : '$h hours'}';
  }

  static String soon(DateTime from) {
    final h = hours(from);
    return 'It’s been ${h == 1 ? '1 hour' : '$h hours'}. The consensus asks at least 24 hours a step. Clear it anyway?';
  }
}

/// S34. Return to play as stage beads she clears one by one.
class ProReturnToPlay extends StatefulWidget {
  const ProReturnToPlay({super.key, this.back = false});

  final bool back;

  @override
  State<ProReturnToPlay> createState() => _ProReturnToPlayState();
}

class _ProReturnToPlayState extends State<ProReturnToPlay> {
  late final List<DateTime> _cleared = [...PlayWords.cleared];
  final Set<int> _signed = {};
  String? _choice;
  bool _coach = true;

  /// When she moved him back, the stage starts again from then.
  DateTime? _from;

  int get _at => _cleared.length;
  DateTime get _start => _from ?? (_at == 0 ? PlayWords.setOn : _cleared.last);

  void _add() {
    _cleared.add(PlayWords.now);
    _from = null;
  }

  Future<void> _clear(BuildContext context) async {
    final k = _at;
    final early = PlayWords.early(_start);
    if (k == 4) {
      await showPorcelainSheet<void>(
        context,
        title: PlayWords.contact,
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Txt.sub(PlayWords.contactLine),
            if (early) ...[const SizedBox(height: 10), Txt.label(PlayWords.soon(_start), bold: true)],
            const SizedBox(height: 14),
            CapsuleButton(
              label: PlayWords.sign,
              expand: true,
              onPressed: () {
                setState(() {
                  _signed.add(k);
                  _add();
                });
                Navigator.of(sheet).pop();
              },
            ),
          ],
        ),
      );
      return;
    }
    if (!early) {
      setState(_add);
      return;
    }
    await showPorcelainSheet<void>(
      context,
      title: 'Clear stage ${k + 1}?',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub(PlayWords.soon(_start)),
          const SizedBox(height: 14),
          CapsuleButton(
            label: 'Clear stage ${k + 1}',
            expand: true,
            onPressed: () {
              setState(_add);
              Navigator.of(sheet).pop();
            },
          ),
          const SizedBox(height: 8),
          CapsuleButton(
            label: 'Wait',
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: PlayWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(PlayWords.who, bold: true),
          Txt.label(widget.back ? PlayWords.awayBack : PlayWords.away, muted: true),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final (i, st) in PlayWords.stages.indexed) _stage(context, i, st)],
          ),
        ),
        Txt.label(PlayWords.set, muted: true),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(label: PlayWords.words, tone: CapsuleTone.white, onPressed: () => _words(context)),
        ),
        PorcelainCard(
          child: ToggleRow(
            PlayWords.coach,
            subtitle: PlayWords.coachLine,
            on: _coach,
            onChanged: (v) => setState(() => _coach = v),
          ),
        ),
      ],
    );
  }

  Widget _stage(BuildContext context, int i, PlayStage st) {
    final c = Porcelain.of(context).colors;
    final done = i < _at;
    final current = i == _at;
    final last = i == PlayWords.stages.length - 1;
    final bead = 26 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final backHere = widget.back && current && _choice == null;
    final Widget mark;
    if (done) {
      mark = Container(
        width: bead,
        height: bead,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
        child: RisoIcon(RisoGlyph.check, size: bead * .6, color: c.card),
      );
    } else if (current) {
      mark = Container(
        width: bead,
        height: bead,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.card,
          shape: BoxShape.circle,
          border: Border.all(color: backHere ? c.warning : c.ink, width: 2),
        ),
        child: const NowDot(),
      );
    } else {
      mark = Container(
        width: bead,
        height: bead,
        decoration: BoxDecoration(
          color: c.card,
          shape: BoxShape.circle,
          border: Border.all(color: c.hairlineStrong, width: 1.5),
        ),
      );
    }
    return Semantics(
      container: true,
      label:
          'Stage ${i + 1}, ${st.name}, ${done
              ? 'cleared ${PlayWords.when(_cleared[i])}'
              : current
              ? 'now'
              : 'to come'}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: bead,
              child: Column(
                children: [
                  mark,
                  if (!last) Expanded(child: Container(width: 2, color: done ? c.ink : c.hairlineStrong)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.label('Stage ${i + 1}', muted: true),
                    Txt.sub(st.name, bold: current || done),
                    if (done) ...[
                      Txt.label('Cleared by you, ${PlayWords.when(_cleared[i])}'),
                      if (_signed.contains(i)) Txt.caption(PlayWords.signedLine),
                    ],
                    if (current) ..._now(context, i),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _now(BuildContext context, int i) {
    final c = Porcelain.of(context).colors;
    final logs = i == 3
        ? [PlayWords.logs.first, if (widget.back) PlayWords.backLog else PlayWords.logs.last]
        : const <(String, String)>[];
    return [
      Txt.label(PlayWords.since(_start), muted: true),
      if (_choice == PlayWords.backTo) Txt.label(PlayWords.wentBack),
      const SizedBox(height: 4),
      Txt.caption(PlayWords.stages[i].does),
      for (final (k, l) in logs.indexed) ...[
        const SizedBox(height: 8),
        Container(
          padding: widget.back && k == 1 ? const EdgeInsets.all(10) : EdgeInsets.zero,
          decoration: widget.back && k == 1
              ? BoxDecoration(
                  color: c.warning.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.caption('His words, ${l.$1}'),
              Txt.sub(l.$2),
              if (widget.back && k == 1) Txt.label(PlayWords.backReached, color: c.warningDeep),
            ],
          ),
        ),
      ],
      const SizedBox(height: 10),
      if (widget.back && i == 3 && _choice == null)
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            CapsuleButton(
              label: PlayWords.backTo,
              onPressed: () => setState(() {
                _choice = PlayWords.backTo;
                _cleared.removeLast();
                _from = PlayWords.now;
              }),
            ),
            CapsuleButton(
              label: PlayWords.keep,
              tone: CapsuleTone.white,
              onPressed: () => setState(() => _choice = PlayWords.keep),
            ),
          ],
        )
      else ...[
        if (_choice == PlayWords.keep && i == 3) ...[TakenPill(label: PlayWords.kept), const SizedBox(height: 8)],
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: i == 4 ? PlayWords.contact : 'Clear stage ${i + 1}',
            onPressed: () => _clear(context),
          ),
        ),
      ],
    ];
  }

  Future<void> _words(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: PlayWords.words,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, st) in PlayWords.stages.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Txt.sub('${i + 1}. ${st.name}', bold: true), Txt.label(st.does)],
            ),
          ),
        Txt.caption(PlayWords.source),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------- S35

typedef ReportPart = ({String name, String from, String? words});

abstract final class RadWords {
  static const title = 'Report';
  static const who = 'Mahesh Gupta, 58 · CT chest, no contrast';
  static const away =
      'While you were away: the scanner sent his CT at 9:52. His CT from 14 Jun was found and put beside '
      'it; the request and the technique are filled in from where they came.';
  static const template = 'RadReport’s CT chest template (RSNA, free to use).';
  static const today = 'Today, 9:52';
  static const prior = '14 Jun';
  static const side = 'Side by side';
  static const one = 'Today only';
  static const linked = 'Slices move together';
  static const total = 240;

  static const parts = <ReportPart>[
    (name: 'Clinical information', from: 'From Dr Anjali Mehta’s request', words: 'Cough for six weeks.'),
    (name: 'Comparison', from: 'Found by ApneDoctors in his records', words: 'CT chest, 14 Jun 2026, Shalby.'),
    (name: 'Technique', from: 'From the scanner', words: 'Non-contrast CT of the chest, 1 mm slices.'),
    (
      name: 'Findings',
      from: 'Your words, dictated at 10:02',
      words:
          'Lungs: a 6 mm solid nodule in the right upper lobe, the same size as on 14 Jun. No new nodules. Pleura: no '
          'fluid. Heart and great vessels: normal size. Mediastinum: no enlarged nodes. Bones: no focal lesion.',
    ),
    (name: 'Impression', from: 'Your words', words: null),
  ];

  static const findingsCritical =
      'Lungs: air around the right lung, a large amount, new since 14 Jun. A 6 mm solid '
      'nodule in the right upper lobe, the same size as on 14 Jun. Heart and great vessels: normal size. Mediastinum: no '
      'enlarged nodes. Bones: no focal lesion.';
  static const dictate = 'Dictate';
  static const listening = 'Listening… tap to stop';
  static const heard = 'The 6 mm nodule in the right upper lobe is the same as on 14 Jun.';
  static const heardFrom = 'Your words, dictated at 10:14';
  static const stillToSay = 'Still to say';
  static const asSaid = 'Written as you said it. Check it before you sign.';
  static const type = 'Type it';

  static const critical = 'Mark a critical finding';
  static const criticalTitle = 'A critical finding, in your words';
  static const criticalSample = 'Air around the right lung, a large amount. New since 14 Jun.';
  static const send = 'Send through the critical chain';
  static const chain = 'Shalby’s critical chain, the same as for critical lab values';
  static const chainTimes = 'Shalby’s own times: a read-back within 15 minutes, then the next person.';
  static const steps = <(String, String)>[
    ('Dr Anjali Mehta', 'Who asked for the scan'),
    ('Dr Rakesh Shah', 'Her deputy today'),
    ('Dr Hemant Joshi', 'Head of medicine'),
  ];
  static const called = 'Called 10:05 · 9 minutes, waiting for her read-back';
  static const calledNow = 'Called 10:14 · waiting for her read-back';
  static const readBack = 'She read it back';
  static const readBackDone = 'Read back by Dr Anjali Mehta, 10:14.';

  static const sign = 'Sign the report';
  static const signed = 'Signed 10:22. Sent to Dr Anjali Mehta and to his records.';
  static String left(int n) => n == 1 ? '1 part to check before you sign.' : '$n parts to check before you sign.';
}

/// S35. A report from its template, dictated part by part, beside the earlier scan; the critical chain.
class ProRadiology extends StatefulWidget {
  const ProRadiology({super.key, this.critical = false, this.signed = false});

  final bool critical;
  final bool signed;

  @override
  State<ProRadiology> createState() => _ProRadiologyState();
}

class _ProRadiologyState extends State<ProRadiology> {
  late final List<String?> _words = [for (final p in RadWords.parts) p.words]
    ..[3] = widget.critical ? RadWords.findingsCritical : RadWords.parts[3].words
    ..[4] = widget.signed ? RadWords.heard : null;
  late final List<String> _from = [for (final p in RadWords.parts) p.from]
    ..[4] = widget.signed ? RadWords.heardFrom : RadWords.parts[4].from;
  late final Set<int> _checked = widget.signed ? {0, 1, 2, 3, 4} : {0, 1, 2};
  late bool _signed = widget.signed;
  late bool _chain = widget.critical;
  late String _critical = RadWords.criticalSample;
  bool _read = false;
  bool _side = true;
  bool _linked = true;
  int _slice = 112;
  int _priorSlice = 112;
  int _section = 4;
  bool _listening = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final left = RadWords.parts.length - _checked.length;
    final ready = left == 0 && _words.every((w) => w != null);
    return DetailScaffold(
      title: RadWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(RadWords.who, bold: true), Txt.label(RadWords.away, muted: true)],
      ),
      sections: [
        if (_chain) _chainCard(context),
        _viewer(context),
        Section(
          'The report',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(RadWords.template, muted: true),
                for (final (i, p) in RadWords.parts.indexed) ...[
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  _part(context, i, p),
                ],
                Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                if (_signed)
                  TakenPill(label: RadWords.signed)
                else ...[
                  if (!ready) Txt.label(RadWords.left(left == 0 ? 1 : left), color: c.warningDeep),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(
                        label: RadWords.sign,
                        onPressed: ready ? () => setState(() => _signed = true) : null,
                      ),
                      if (!_chain)
                        CapsuleButton(
                          label: RadWords.critical,
                          tone: CapsuleTone.white,
                          onPressed: () => _markCritical(context),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _viewer(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    Widget pane(String label, int slice, bool prior) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PorcelainRadius.chip),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ScanPainter(
                  slice: slice,
                  prior: prior,
                  ground: PorcelainColors.night.surface,
                  body: PorcelainColors.night.card,
                  lung: PorcelainColors.night.surface,
                  bone: PorcelainColors.night.muted,
                  mark: PorcelainColors.night.ink,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Txt.label(label, bold: true),
        Txt.caption('Slice $slice of ${RadWords.total}'),
      ],
    );
    void step(int d) => setState(() {
      _slice = (_slice + d).clamp(1, RadWords.total);
      if (_linked) _priorSlice = _slice;
    });
    return Section(
      'His scans',
      child: PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PzChip(RadWords.side, on: _side, palette: p.palette, onTap: () => setState(() => _side = true)),
                PzChip(RadWords.one, on: !_side, palette: p.palette, onTap: () => setState(() => _side = false)),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label: _side
                  ? 'Today’s CT, slice $_slice, beside the CT from 14 Jun, slice $_priorSlice'
                  : 'Today’s CT, slice $_slice',
              child: ExcludeSemantics(
                child: _side
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: pane(RadWords.today, _slice, false)),
                          const SizedBox(width: 10),
                          Expanded(child: pane(RadWords.prior, _priorSlice, true)),
                        ],
                      )
                    : pane(RadWords.today, _slice, false),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CapsuleButton(label: 'Back a slice', tone: CapsuleTone.white, onPressed: () => step(-1)),
                CapsuleButton(label: 'Next slice', tone: CapsuleTone.white, onPressed: () => step(1)),
              ],
            ),
            if (_side) ...[
              const SizedBox(height: 6),
              ToggleRow(
                RadWords.linked,
                on: _linked,
                onChanged: (v) => setState(() {
                  _linked = v;
                  if (v) _priorSlice = _slice;
                }),
              ),
            ],
            Txt.caption('Drawn here as a stand-in; the real images open from the hospital’s PACS.', color: c.muted),
          ],
        ),
      ),
    );
  }

  Widget _part(BuildContext context, int i, ReportPart p) {
    final c = Porcelain.of(context).colors;
    final words = _words[i];
    final checked = _checked.contains(i);
    final picked = _section == i && !_signed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Pressable(
              onTap: _signed || words == null
                  ? null
                  : () => setState(() => checked ? _checked.remove(i) : _checked.add(i)),
              semanticLabel: 'Check ${p.name}',
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: CheckBead(checked ? Check.done : (words == null ? Check.missing : Check.waiting), size: 18),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(child: Txt.sub(p.name, bold: true)),
          ],
        ),
        if (words == null)
          Txt.label(RadWords.stillToSay, color: c.warningDeep)
        else ...[
          Txt.sub(words),
          Txt.caption(_from[i]),
        ],
        if (!_signed && i >= 3) ...[
          const SizedBox(height: 8),
          if (_listening && picked)
            Pressable(
              onTap: () => setState(() {
                _listening = false;
                _words[i] = i == 4 ? RadWords.heard : '${_words[i]} ${RadWords.heard}';
                _from[i] = RadWords.heardFrom;
                _checked.remove(i);
              }),
              semanticLabel: RadWords.listening,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.pill)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LiveDot(),
                    const SizedBox(width: 8),
                    Flexible(child: Txt.label(RadWords.listening, bold: true)),
                  ],
                ),
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                CapsuleButton(
                  label: RadWords.dictate,
                  icon: RisoGlyph.mic,
                  tone: CapsuleTone.white,
                  onPressed: () => setState(() {
                    _section = i;
                    _listening = true;
                  }),
                ),
                CapsuleButton(label: RadWords.type, tone: CapsuleTone.white, onPressed: () => _type(context, i, p)),
              ],
            ),
          if (_from[i] == RadWords.heardFrom && !checked) ...[const SizedBox(height: 4), Txt.caption(RadWords.asSaid)],
        ],
      ],
    );
  }

  Future<void> _type(BuildContext context, int i, ReportPart p) => showPorcelainSheet<void>(
    context,
    title: p.name,
    builder: (sheet) => ProEditField(
      text: _words[i] ?? '',
      lines: 4,
      onSave: (v) {
        if (v.trim().isEmpty) return;
        setState(() {
          _words[i] = v.trim();
          _from[i] = 'Your words, typed at 10:14';
          _checked.remove(i);
        });
        Navigator.of(sheet).pop();
      },
    ),
  );

  Future<void> _markCritical(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: RadWords.criticalTitle,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label('${RadWords.chain}. ${RadWords.chainTimes}', muted: true),
        const SizedBox(height: 10),
        ProEditField(
          text: '',
          lines: 3,
          label: RadWords.send,
          onSave: (v) {
            if (v.trim().isEmpty) return;
            setState(() {
              _chain = true;
              _critical = v.trim();
            });
            Navigator.of(sheet).pop();
          },
        ),
      ],
    ),
  );

  Widget _chainCard(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(child: Txt.sub('A critical finding, marked by you', color: c.ink, bold: true)),
            ],
          ),
          const SizedBox(height: 6),
          Txt.sub('“$_critical”', color: c.ink),
          const SizedBox(height: 10),
          Txt.label(RadWords.chain, color: c.ink, bold: true),
          for (final (i, st) in RadWords.steps.indexed) ...[
            const SizedBox(height: 6),
            Txt.sub('${i + 1}. ${st.$1}', color: c.ink, bold: i == 0),
            Txt.label(
              i == 0
                  ? (_read ? RadWords.readBackDone : (widget.critical ? RadWords.called : RadWords.calledNow))
                  : '${st.$2} · only if there’s no read-back',
              color: c.ink,
            ),
          ],
          const SizedBox(height: 8),
          Txt.caption(RadWords.chainTimes, color: c.ink),
          const SizedBox(height: 10),
          if (_read)
            TakenPill(label: RadWords.readBackDone)
          else
            CapsuleButton(label: RadWords.readBack, onPressed: () => setState(() => _read = true)),
        ],
      ),
    );
  }
}

/// A CT slice drawn as a stand-in: the body, two lungs, the spine, and a small round mark near slice 112.
class _ScanPainter extends CustomPainter {
  _ScanPainter({
    required this.slice,
    required this.prior,
    required this.ground,
    required this.body,
    required this.lung,
    required this.bone,
    required this.mark,
  });

  final int slice;
  final bool prior;
  final Color ground;
  final Color body;
  final Color lung;
  final Color bone;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = (slice - 112) / 120;
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final c = Offset(w / 2, h / 2);
    canvas.drawOval(Rect.fromCenter(center: c, width: w * .86, height: h * .62), Paint()..color = body);
    final lw = w * (.28 - t.abs() * .06);
    final lh = h * (.4 - t.abs() * .08);
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(-w * .19, -h * .02), width: lw, height: lh),
      Paint()..color = lung,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(w * .19, -h * .02), width: lw, height: lh),
      Paint()..color = lung,
    );
    canvas.drawCircle(c + Offset(0, h * .2), w * .05, Paint()..color = bone);
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(w * .03, h * .02), width: w * .14, height: h * .16),
      Paint()..color = bone.withValues(alpha: .5),
    );
    // The mark the report talks about, seen only on the slices near 112, on the image's left (his right).
    final near = (slice - 112).abs();
    if (near <= 3) {
      canvas.drawCircle(c + Offset(-w * .21, -h * .1), w * .018 * (1 - near / 4), Paint()..color = mark);
    }
  }

  @override
  bool shouldRepaint(_ScanPainter old) => old.slice != slice || old.prior != prior;
}

// ---------------------------------------------------------------------------------------------------------------- S36

typedef DeltaRule = ({String test, double? abs, double? pct, int days});
typedef LabValue = ({String test, double value, String unit, String range, String? mark, double? before, int? daysAgo});
typedef LabReport = ({String who, String panel, String received, String bench, List<LabValue> values});

abstract final class SignOffWords {
  static const title = 'Sign-off';
  static const lab = 'Shalby Lab · 4 waiting for you';
  static const away =
      'While you were away: 4 reports came off the analysers since 8:30. 2 have a jump from last time, '
      'so they’re first.';
  static const order = 'Jumps from last time first, then oldest first.';
  static const rulesBy = 'Set by Dr Suresh Kulkarni, lab director, 1 Oct 2026. Only the lab director changes these.';
  static const rulesTitle = 'The lab’s delta checks';
  static const asPrinted = 'Values as the analyser gave them, with the lab’s own ranges and marks.';
  static const checked = 'I’ve checked it';
  static const checkedDone = 'Checked by you, 10:14.';
  static const rerun = 'Ask the bench to rerun';
  static const rerunDone = 'Rerun asked, 10:14. Signing waits for it.';
  static const sign = 'Sign and release';
  static const empty = 'Nothing waiting for you. New reports land here as they come off the analysers.';

  static const rules = <DeltaRule>[
    (test: 'Haemoglobin', abs: 2.0, pct: null, days: 7),
    (test: 'Platelets', abs: null, pct: 50, days: 7),
    (test: 'Creatinine', abs: null, pct: 50, days: 7),
    (test: 'Potassium', abs: 1.0, pct: null, days: 2),
  ];

  static const reports = <LabReport>[
    (
      who: 'Arjun Shah, 31',
      panel: 'Lipid profile',
      received: '8:32',
      bench: 'Verified by Ravi (technician), 9:10',
      values: [
        (
          test: 'Total cholesterol',
          value: 182,
          unit: 'mg/dL',
          range: 'under 200',
          mark: null,
          before: null,
          daysAgo: null,
        ),
        (
          test: 'HDL cholesterol',
          value: 46,
          unit: 'mg/dL',
          range: '40 and over',
          mark: null,
          before: null,
          daysAgo: null,
        ),
      ],
    ),
    (
      who: 'Mahesh Gupta, 58',
      panel: 'Complete blood count',
      received: '8:40',
      bench: 'Verified by Priya (technician), 9:22',
      values: [
        (test: 'Haemoglobin', value: 8.1, unit: 'g/dL', range: '13.0–17.0', mark: 'L', before: 11.4, daysAgo: 3),
        (test: 'White cells', value: 7.2, unit: 'thousand/µL', range: '4.0–10.0', mark: null, before: 6.9, daysAgo: 3),
        (test: 'Platelets', value: 210, unit: 'thousand/µL', range: '150–410', mark: null, before: 225, daysAgo: 3),
      ],
    ),
    (
      who: 'Kamla Ben, 72',
      panel: 'Electrolytes',
      received: '8:55',
      bench: 'Verified by Ravi (technician), 9:30',
      values: [
        (test: 'Sodium', value: 138, unit: 'mmol/L', range: '135–145', mark: null, before: 137, daysAgo: 1),
        (test: 'Potassium', value: 4.2, unit: 'mmol/L', range: '3.5–5.1', mark: null, before: 4.0, daysAgo: 1),
      ],
    ),
    (
      who: 'Sunita Rao, 44',
      panel: 'Kidney function',
      received: '9:05',
      bench: 'Verified by Priya (technician), 9:41',
      values: [
        (test: 'Creatinine', value: 1.9, unit: 'mg/dL', range: '0.6–1.1', mark: 'H', before: 1.1, daysAgo: 4),
        (test: 'Urea', value: 42, unit: 'mg/dL', range: '15–40', mark: 'H', before: 30, daysAgo: 4),
      ],
    ),
  ];

  static String num(double v) => v == v.roundToDouble() && v.abs() >= 10 ? v.toStringAsFixed(0) : '$v';

  /// The lab director's delta check for this value, said with both numbers; null when there's no rule, no earlier
  /// result inside the rule's days, or the change is within it.
  static String? delta(LabValue v) {
    final before = v.before;
    final days = v.daysAgo;
    if (before == null || days == null) return null;
    final rule = rules.where((r) => r.test == v.test).firstOrNull;
    if (rule == null || days > rule.days) return null;
    final change = v.value - before;
    final way = change < 0 ? 'Down' : 'Up';
    final ago = days == 1 ? '1 day ago' : '$days days ago';
    if (rule.abs case final a?) {
      if (change.abs() <= a) return null;
      final by = (change.abs() * 10).round() / 10;
      return '$way $by ${v.unit} from ${num(before)}, $ago. The lab’s delta check: ${num(a)} within ${rule.days} days.';
    }
    final pct = (change.abs() / before * 100).round();
    if (pct <= rule.pct!) return null;
    return '$way $pct% from ${num(before)}, $ago. The lab’s delta check: ${rule.pct!.round()}% within ${rule.days} days.';
  }

  static int jumps(LabReport r) => r.values.where((v) => delta(v) != null).length;

  /// Jumps first, then oldest first (their order of arrival).
  static List<LabReport> queue(List<LabReport> all) {
    final idx = {for (final (i, r) in all.indexed) r: i};
    return [...all]..sort((a, b) {
      final j = (jumps(b) > 0 ? 1 : 0) - (jumps(a) > 0 ? 1 : 0);
      return j != 0 ? j : idx[a]!.compareTo(idx[b]!);
    });
  }

  static String jumpPill(int n) => n == 1 ? '1 jump from last time' : '$n jumps from last time';
  static String still(int n) => n == 1 ? '1 jump to look at before you sign.' : '$n jumps to look at before you sign.';
  static String released(String who) =>
      'Released 10:14 to the doctor who asked, and to ${who.split(',').first}’s records.';
}

/// S36. The pathologist's sign-off queue, jumps from last time first.
class ProSignOff extends StatefulWidget {
  const ProSignOff({super.key, this.empty = false});

  final bool empty;

  @override
  State<ProSignOff> createState() => _ProSignOffState();
}

class _ProSignOffState extends State<ProSignOff> {
  late final List<LabReport> _queue = widget.empty ? [] : SignOffWords.queue(SignOffWords.reports);
  final Set<String> _checked = {};
  final Set<String> _rerun = {};
  final List<String> _released = [];
  int _open = 0;

  String _key(LabReport r, LabValue v) => '${r.who}/${v.test}';

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final waiting = [
      for (final r in _queue)
        if (!_released.contains(r.who)) r,
    ];
    return DetailScaffold(
      title: SignOffWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(widget.empty ? 'Shalby Lab' : 'Shalby Lab · ${waiting.length} waiting for you', bold: true),
          if (!widget.empty) Txt.label(SignOffWords.away, muted: true),
        ],
      ),
      sections: [
        if (waiting.isEmpty)
          PorcelainCard(child: Txt.sub(SignOffWords.empty))
        else
          Section(
            'Waiting for you',
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Txt.label(SignOffWords.order, muted: true),
                  for (final (i, r) in waiting.indexed) ...[
                    Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
                    Pressable(
                      onTap: () => setState(() => _open = i),
                      semanticLabel:
                          '${r.who}, ${r.panel}, received ${r.received}'
                          '${SignOffWords.jumps(r) > 0 ? ', ${SignOffWords.jumpPill(SignOffWords.jumps(r))}' : ''}',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Txt.sub(r.who, bold: i == _open),
                          Txt.label('${r.panel} · received ${r.received}', muted: true),
                          if (SignOffWords.jumps(r) > 0) ...[
                            const SizedBox(height: 4),
                            _WarnPill(SignOffWords.jumpPill(SignOffWords.jumps(r))),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (waiting.isNotEmpty) _report(context, waiting[_open.clamp(0, waiting.length - 1)]),
        for (final who in _released) TakenPill(label: SignOffWords.released(who)),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: SignOffWords.rulesTitle,
            tone: CapsuleTone.white,
            onPressed: () => _rules(context),
          ),
        ),
      ],
    );
  }

  Widget _report(BuildContext context, LabReport r) {
    final c = Porcelain.of(context).colors;
    final open = [
      for (final v in r.values)
        if (SignOffWords.delta(v) != null && !_checked.contains(_key(r, v))) v,
    ];
    final reruns = [
      for (final v in r.values)
        if (_rerun.contains(_key(r, v))) v,
    ];
    final ready = open.isEmpty && reruns.isEmpty;
    return Section(
      '${r.who} · ${r.panel}',
      child: PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Txt.label(r.bench, muted: true),
            Txt.caption(SignOffWords.asPrinted),
            for (final v in r.values) ...[
              Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
              _value(context, r, v),
            ],
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
            if (!ready) ...[
              Txt.label(
                reruns.isNotEmpty ? SignOffWords.rerunDone : SignOffWords.still(open.length),
                color: c.warningDeep,
              ),
              const SizedBox(height: 8),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: SignOffWords.sign,
                onPressed: ready
                    ? () => setState(() {
                        _released.add(r.who);
                        _open = 0;
                      })
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _value(BuildContext context, LabReport r, LabValue v) {
    final c = Porcelain.of(context).colors;
    final jump = SignOffWords.delta(v);
    final key = _key(r, v);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Txt.sub(v.test, bold: true),
            Txt.sub('${SignOffWords.num(v.value)} ${v.unit}'),
            if (v.mark case final m?) Txt.label(m, bold: true),
          ],
        ),
        Txt.label('The lab’s range: ${v.range}', muted: true),
        if (v.before != null && jump == null)
          Txt.caption(
            'Last time: ${SignOffWords.num(v.before!)}, ${v.daysAgo == 1 ? '1 day' : '${v.daysAgo} days'} ago',
          ),
        if (jump != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(PorcelainRadius.chip),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(jump, color: c.warningDeep),
                const SizedBox(height: 8),
                if (_checked.contains(key))
                  TakenPill(label: SignOffWords.checkedDone)
                else if (_rerun.contains(key))
                  Txt.label(SignOffWords.rerunDone, bold: true)
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(label: SignOffWords.checked, onPressed: () => setState(() => _checked.add(key))),
                      CapsuleButton(
                        label: SignOffWords.rerun,
                        tone: CapsuleTone.white,
                        onPressed: () => setState(() => _rerun.add(key)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _rules(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: SignOffWords.rulesTitle,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in SignOffWords.rules)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Txt.sub(
              '${r.test}: a change of more than '
              '${r.abs != null ? SignOffWords.num(r.abs!) : '${r.pct!.round()}%'} within ${r.days} days',
            ),
          ),
        const SizedBox(height: 4),
        Txt.caption(SignOffWords.rulesBy),
      ],
    ),
  );
}

class _WarnPill extends StatelessWidget {
  const _WarnPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(PorcelainRadius.pill),
      ),
      child: Txt.label(label, color: c.warningDeep, bold: true),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S37

typedef DentalFee = ({String name, int fee});
typedef PlanRow = ({int? tooth, int fee, String? done});

/// Indian grouping: 16,000; 1,25,000.
String rupees(int n) {
  final s = '$n';
  if (s.length <= 3) return '₹$s';
  final last = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '₹${parts.join(',')},$last';
}

abstract final class TeethWords {
  static const title = 'Teeth';
  static const who = 'Nikita Sharma, 26';
  static const away =
      'While you were away: she asked at 8:12 what her treatment will cost. The estimate below answers it '
      'once you send it.';
  static const facing = 'As you face her: her right is on your left. FDI numbers.';
  static const fees = <DentalFee>[
    (name: 'Filling, composite', fee: 1800),
    (name: 'Root canal treatment', fee: 6500),
    (name: 'Crown, ceramic', fee: 8000),
    (name: 'Extraction', fee: 1200),
    (name: 'Scaling and polishing', fee: 1500),
    (name: 'Sealant', fee: 600),
  ];
  static const feesFrom = 'From your fee list, set 1 Nov.';
  static const removed = {38: 'Removed before, 2021', 48: 'Removed before, 2021'};
  static const plan = <PlanRow>[
    (tooth: 16, fee: 0, done: '2 Dec'),
    (tooth: 36, fee: 1, done: null),
    (tooth: 36, fee: 2, done: null),
    (tooth: null, fee: 4, done: null),
  ];
  static const wholeMouth = 'Whole mouth';
  static const addWhole = 'Add for the whole mouth';
  static const estimateNote = 'An estimate from your fees, not the bill. The bill is what’s done.';
  static const send = 'Send the plan and estimate to her';
  static const sent = 'Sent 10:14. Nothing starts until she says yes in her app.';
  static const changed = 'Changed since you sent it. Send it again for her yes.';
  static const nothing = 'Nothing planned for this tooth.';

  static const _quadrant = {1: 'upper right', 2: 'upper left', 3: 'lower left', 4: 'lower right'};
  static const _kind = {
    1: 'central incisor',
    2: 'lateral incisor',
    3: 'canine',
    4: 'first premolar',
    5: 'second premolar',
    6: 'first molar',
    7: 'second molar',
    8: 'third molar',
  };

  /// FDI: the first digit is the quadrant, the second the tooth counted from the middle.
  static String name(int fdi) => '${_quadrant[fdi ~/ 10]} ${_kind[fdi % 10]}';

  /// As she faces the patient: upper 18→11 then 21→28; lower 48→41 then 31→38.
  static const upper = [18, 17, 16, 15, 14, 13, 12, 11, 21, 22, 23, 24, 25, 26, 27, 28];
  static const lower = [48, 47, 46, 45, 44, 43, 42, 41, 31, 32, 33, 34, 35, 36, 37, 38];

  /// Where each tooth sits on the two arches in a chart of this size.
  static Map<int, Offset> centres(Size size) {
    final out = <int, Offset>{};
    double weight(int t) => switch (t % 10) {
      6 || 7 || 8 => 1.25,
      4 || 5 => .95,
      3 => .9,
      2 => .8,
      _ => .9,
    };
    final cx = size.width / 2;
    final rx = size.width * .42;
    final ry = size.height * .39;
    for (final (row, upper) in [(upper, true), (lower, false)]) {
      final total = row.fold<double>(0, (s, t) => s + weight(t));
      var acc = 0.0;
      for (final t in row) {
        final mid = (acc + weight(t) / 2) / total;
        acc += weight(t);
        final a = math.pi * (1 - mid);
        final cy = upper ? size.height * .47 : size.height * .53;
        out[t] = Offset(cx + rx * math.cos(a), upper ? cy - ry * math.sin(a) : cy + ry * math.sin(a));
      }
    }
    return out;
  }

  static int estimate(List<PlanRow> rows) =>
      rows.where((r) => r.done == null).fold(0, (sum, r) => sum + fees[r.fee].fee);
}

/// S37. The tooth chart, a plan per tooth from her fees, the estimate, and the patient's yes.
class ProTeeth extends StatefulWidget {
  const ProTeeth({super.key, this.sent = false});

  final bool sent;

  @override
  State<ProTeeth> createState() => _ProTeethState();
}

class _ProTeethState extends State<ProTeeth> {
  final List<PlanRow> _plan = [...TeethWords.plan];
  int _tooth = 36;
  late bool _sent = widget.sent;
  bool _changed = false;

  static const _chartH = 310.0;

  void _edit(void Function() f) => setState(() {
    f();
    if (_sent) {
      _sent = false;
      _changed = true;
    }
  });

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final estimate = TeethWords.estimate(_plan);
    final planned = {
      for (final r in _plan)
        if (r.tooth != null && r.done == null) r.tooth!,
    };
    final done = {
      for (final r in _plan)
        if (r.tooth != null && r.done != null) r.tooth!,
    };
    final text = MediaQuery.textScalerOf(context).scale(11).clamp(11.0, 13.0);
    return DetailScaffold(
      title: TeethWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(TeethWords.who, bold: true), Txt.label(TeethWords.away, muted: true)],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final size = Size(box.maxWidth, _chartH);
                  final centres = TeethWords.centres(size);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final hit = centres.entries.reduce(
                        (a, b) => (a.value - d.localPosition).distance < (b.value - d.localPosition).distance ? a : b,
                      );
                      if ((hit.value - d.localPosition).distance < 24) setState(() => _tooth = hit.key);
                    },
                    child: Semantics(
                      label:
                          'Tooth chart. Tooth $_tooth chosen. Planned: ${planned.isEmpty ? 'none' : planned.join(', ')}. '
                          'Done: ${done.isEmpty ? 'none' : done.join(', ')}. Removed before: 38, 48.',
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: size,
                            painter: _TeethPainter(
                              centres: centres,
                              chosen: _tooth,
                              planned: planned,
                              done: done,
                              removed: TeethWords.removed.keys.toSet(),
                              ink: c.ink,
                              muted: c.muted,
                              line: c.hairlineStrong,
                              card: c.card,
                              plannedFill: c.lilac,
                              plannedPrint: c.lilacPrint,
                              doneFill: c.mint,
                              text: text,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              Txt.caption(TeethWords.facing),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _Key(fill: c.lilac, label: 'Planned'),
                  _Key(fill: c.mint, label: 'Done'),
                  _Key(fill: c.card, label: 'Removed before', dashed: true),
                ],
              ),
            ],
          ),
        ),
        Section('Tooth $_tooth · ${TeethWords.name(_tooth)}', child: _toothCard(context)),
        Section('The plan', child: _planCard(context, estimate)),
      ],
    );
  }

  Widget _row(BuildContext context, int i, PlanRow r) {
    final f = TeethWords.fees[r.fee];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.sub('${r.tooth ?? TeethWords.wholeMouth} · ${f.name}', bold: r.done == null),
              Txt.label(
                r.done == null ? '${rupees(f.fee)} · planned' : '${rupees(f.fee)} · done ${r.done}',
                muted: true,
              ),
            ],
          ),
        ),
        if (r.done == null)
          Pressable(
            onTap: () => _edit(() => _plan.removeAt(i)),
            semanticLabel: 'Remove ${f.name}${r.tooth == null ? '' : ' on ${r.tooth}'}',
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: RisoIcon(RisoGlyph.close, size: 18, color: Porcelain.of(context).colors.muted),
            ),
          ),
      ],
    );
  }

  Widget _toothCard(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final rows = [
      for (final (i, r) in _plan.indexed)
        if (r.tooth == _tooth) (i, r),
    ];
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (TeethWords.removed[_tooth] case final why?) Txt.label(why, muted: true),
          if (rows.isEmpty) Txt.sub(TeethWords.nothing),
          for (final (k, (i, r)) in rows.indexed) ...[
            if (k > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
            _row(context, i, r),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: 'Add to tooth $_tooth',
              tone: CapsuleTone.white,
              icon: RisoGlyph.plus,
              onPressed: () => _add(context, _tooth),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard(BuildContext context, int estimate) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, r) in _plan.indexed) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: c.hairline),
            _row(context, i, r),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: TeethWords.addWhole,
              tone: CapsuleTone.white,
              icon: RisoGlyph.plus,
              onPressed: () => _add(context, null),
            ),
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
          Txt.label('Estimate', muted: true),
          Txt.title(rupees(estimate)),
          Txt.caption(TeethWords.estimateNote),
          const SizedBox(height: 12),
          if (_sent)
            TakenPill(label: TeethWords.sent)
          else ...[
            if (_changed) ...[Txt.label(TeethWords.changed, color: c.warningDeep), const SizedBox(height: 8)],
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: TeethWords.send,
                onPressed: estimate == 0 ? null : () => setState(() => _sent = true),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, int? tooth) => showPorcelainSheet<void>(
    context,
    title: tooth == null ? TeethWords.addWhole : 'Add to tooth $tooth',
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(TeethWords.feesFrom, muted: true),
          const SizedBox(height: 10),
          for (final (i, f) in TeethWords.fees.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () {
                  _edit(() => _plan.add((tooth: tooth, fee: i, done: null)));
                  Navigator.of(sheet).pop();
                },
                semanticLabel: '${f.name}, ${rupees(f.fee)}',
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                    border: Border.all(color: c.hairlineStrong),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [Txt.sub(f.name, bold: true), Txt.sub(rupees(f.fee), muted: true)],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Key extends StatelessWidget {
  const _Key({required this.fill, required this.label, this.dashed = false});

  final Color fill;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: dashed ? c.hairlineStrong : c.ink, width: 1.2),
          ),
        ),
        const SizedBox(width: 6),
        Txt.label(label),
      ],
    );
  }
}

/// The two arches as she faces the patient: each tooth an ink outline, a pastel print where it's planned or done,
/// a ring round the chosen one, dashes where a tooth was removed, its FDI number outside the arch.
class _TeethPainter extends CustomPainter {
  _TeethPainter({
    required this.centres,
    required this.chosen,
    required this.planned,
    required this.done,
    required this.removed,
    required this.ink,
    required this.muted,
    required this.line,
    required this.card,
    required this.plannedFill,
    required this.plannedPrint,
    required this.doneFill,
    required this.text,
  });

  final Map<int, Offset> centres;
  final int chosen;
  final Set<int> planned;
  final Set<int> done;
  final Set<int> removed;
  final Color ink;
  final Color muted;
  final Color line;
  final Color card;
  final Color plannedFill;
  final Color plannedPrint;
  final Color doneFill;
  final double text;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = Offset(size.width / 2, size.height / 2);
    for (final e in centres.entries) {
      final t = e.key;
      final o = e.value;
      final molar = t % 10 >= 6;
      final k = (size.width / 300).clamp(1.0, 1.3);
      final w = (molar ? 19.0 : (t % 10 >= 4 ? 15.0 : 13.0)) * k;
      final h = (molar ? 18.0 : 17.0) * k;
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: o, width: w, height: h),
        Radius.circular(molar ? 6 : 7),
      );
      if (removed.contains(t)) {
        final dash = Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        final path = Path()..addRRect(r);
        for (final m in path.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 6) {
            canvas.drawPath(m.extractPath(d, d + 3), dash);
          }
        }
      } else {
        final fill = planned.contains(t) ? plannedFill : (done.contains(t) ? doneFill : card);
        if (planned.contains(t) || done.contains(t)) {
          canvas.drawRRect(r.shift(const Offset(2, 2)), Paint()..color = planned.contains(t) ? plannedPrint : fill);
        }
        canvas.drawRRect(r, Paint()..color = fill);
        canvas.drawRRect(
          r,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      if (t == chosen) {
        canvas.drawRRect(
          r.inflate(4),
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      final out = o - mid;
      final dir = out / (out.distance == 0 ? 1 : out.distance);
      final tp = TextPainter(
        text: TextSpan(
          text: '$t',
          style: PorcelainText.caption.copyWith(
            color: t == chosen ? ink : muted,
            fontSize: text,
            height: 1,
            fontWeight: t == chosen ? FontWeight.w700 : null,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = o + dir * (h / 2 + 6 + tp.height / 2);
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_TeethPainter old) => true;
}

// ---------------------------------------------------------------------------------------------------------------- S38

typedef AyurLine = ({String name, String? words});

abstract final class AyurWords {
  static const title = 'Ayurveda';
  static const who = 'Meera Pillai, 35';
  static const away = 'While you were away: she answered the Prakriti questionnaire at 8:40, all 20 questions.';
  static const questionnaire = 'Prakriti Parikshan, Ministry of Ayush (2024): the questionnaire you chose.';
  static const counts = {'Vata': 7, 'Pitta': 9, 'Kapha': 4};
  static const added = 'Her answers, added up as the questionnaire says: each answer counts towards one dosha.';
  static const yours = 'Her Prakriti, as you record it';
  static const prakriti = ['Vata', 'Pitta', 'Kapha', 'Vata-Pitta', 'Pitta-Kapha', 'Vata-Kapha', 'Sama'];
  static const notYet = 'Not recorded yet. It’s yours to say, not the questionnaire’s.';

  static const formulary = 'From the Ayurvedic Formulary of India. This pad writes from Ayurveda only.';
  static const formulations = [
    'Triphala churna',
    'Ashwagandha churna',
    'Chyavanaprasha',
    'Dashamoola kwatha',
    'Sitopaladi churna',
    'Brahmi ghrita',
    'Avipattikara churna',
  ];
  static const lines = <AyurLine>[
    (name: 'Triphala churna', words: '3 g at bedtime, with warm water, for 30 days.'),
    (name: 'Avipattikara churna', words: null),
  ];
  static const howMuch = 'Write how much, when, with what, and for how long';
  static const typeOne = 'Not in the list? Type its name';
  static const add = 'Add a formulation';
  static const sign = 'Sign the prescription';
  static const signed = 'Signed 10:14 with your registration. Sent to her app and her records.';
  static const namaste = 'NAMASTE codes';
  static const namasteLine =
      'Her Ayurveda terms in your words get NAMASTE’s codes (Ministry of Ayush) once they’re loaded.';

  /// Only formulations the formulary has; anything else (an allopathic medicine included) is refused.
  static String? refuse(String name) {
    final n = name.trim().toLowerCase();
    if (formulations.any((f) => f.toLowerCase() == n)) return null;
    return '“${name.trim()}” isn’t in the Ayurvedic Formulary of India. This pad writes from Ayurveda only.';
  }

  static String left(int n) => n == 1 ? '1 line still needs your words.' : '$n lines still need your words.';
}

/// S38. Prakriti from the questionnaire she chose, and a pad that writes from Ayurveda only.
class ProAyurveda extends StatefulWidget {
  const ProAyurveda({super.key, this.signed = false});

  final bool signed;

  @override
  State<ProAyurveda> createState() => _ProAyurvedaState();
}

class _ProAyurvedaState extends State<ProAyurveda> {
  late final List<AyurLine> _lines = widget.signed
      ? [
          AyurWords.lines.first,
          (name: 'Avipattikara churna', words: '3 g before lunch and dinner, with water, for 15 days.'),
        ]
      : [...AyurWords.lines];
  late String? _prakriti = widget.signed ? 'Vata-Pitta' : null;
  late bool _signed = widget.signed;
  String? _refused;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final total = AyurWords.counts.values.fold(0, (a, b) => a + b);
    final missing = _lines.where((l) => l.words == null).length;
    return DetailScaffold(
      title: AyurWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(AyurWords.who, bold: true), Txt.label(AyurWords.away, muted: true)],
      ),
      sections: [
        Section(
          'Prakriti',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(AyurWords.questionnaire, muted: true),
                const SizedBox(height: 10),
                for (final e in AyurWords.counts.entries) ...[
                  Row(
                    children: [
                      Expanded(child: Txt.sub(e.key, bold: true)),
                      Txt.sub('${e.value} of $total'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PorcelainRadius.pill),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          Expanded(
                            flex: e.value,
                            child: Container(color: c.ink),
                          ),
                          Expanded(
                            flex: total - e.value,
                            child: Container(color: c.stack1),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Txt.caption(AyurWords.added),
                Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
                Txt.label(AyurWords.yours, bold: true),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in AyurWords.prakriti)
                      PzChip(
                        k,
                        on: _prakriti == k,
                        palette: p.palette,
                        onTap: _signed ? null : () => setState(() => _prakriti = k),
                      ),
                  ],
                ),
                if (_prakriti == null) ...[
                  const SizedBox(height: 8),
                  Txt.label(AyurWords.notYet, color: c.warningDeep),
                ],
              ],
            ),
          ),
        ),
        Section(
          'The pad',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(AyurWords.formulary, muted: true),
                for (final (i, l) in _lines.indexed) ...[
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  Pressable(
                    onTap: _signed ? null : () => _write(context, i),
                    semanticLabel: '${l.name}, ${l.words ?? AyurWords.howMuch}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.sub(l.name, bold: true),
                        if (l.words case final w?) Txt.sub(w) else Txt.label(AyurWords.howMuch, color: c.warningDeep),
                      ],
                    ),
                  ),
                ],
                Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                if (_refused case final r?) ...[Txt.label(r, color: c.warningDeep), const SizedBox(height: 8)],
                if (_signed)
                  TakenPill(label: AyurWords.signed)
                else ...[
                  if (missing > 0) ...[
                    Txt.label(AyurWords.left(missing), color: c.warningDeep),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(
                        label: AyurWords.add,
                        tone: CapsuleTone.white,
                        icon: RisoGlyph.plus,
                        onPressed: () => _add(context),
                      ),
                      CapsuleButton(
                        label: AyurWords.sign,
                        onPressed: missing == 0 && _lines.isNotEmpty ? () => setState(() => _signed = true) : null,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SoonCard(title: AyurWords.namaste, line: AyurWords.namasteLine),
      ],
    );
  }

  Future<void> _write(BuildContext context, int i) => showPorcelainSheet<void>(
    context,
    title: _lines[i].name,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label('${AyurWords.howMuch}. In your words; nothing is filled in for you.', muted: true),
        const SizedBox(height: 10),
        ProEditField(
          text: _lines[i].words ?? '',
          lines: 3,
          onSave: (v) {
            if (v.trim().isEmpty) return;
            setState(() => _lines[i] = (name: _lines[i].name, words: v.trim()));
            Navigator.of(sheet).pop();
          },
        ),
      ],
    ),
  );

  void _put(String name) {
    final why = AyurWords.refuse(name);
    setState(() {
      _refused = why;
      if (why == null) {
        final match = AyurWords.formulations.firstWhere((f) => f.toLowerCase() == name.trim().toLowerCase());
        _lines.add((name: match, words: null));
      }
    });
  }

  Future<void> _add(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: AyurWords.add,
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(AyurWords.formulary, muted: true),
          const SizedBox(height: 10),
          for (final f in AyurWords.formulations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () {
                  _put(f);
                  Navigator.of(sheet).pop();
                },
                semanticLabel: f,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                    border: Border.all(color: c.hairlineStrong),
                  ),
                  child: Txt.sub(f),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Txt.label(AyurWords.typeOne, bold: true),
          const SizedBox(height: 6),
          ProEditField(
            text: '',
            lines: 1,
            label: 'Add',
            onSave: (v) {
              if (v.trim().isEmpty) return;
              _put(v);
              Navigator.of(sheet).pop();
            },
          ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------------------- S39

typedef PotencyEntry = ({String date, String remedy, String potency, String dose, String? his, String? hisOn});

abstract final class HomoeoWords {
  static const title = 'Homoeopathy';
  static const who = 'Rajiv Menon, 41';
  static const away = 'While you were away: he wrote at 7:50 how the last two weeks went.';
  static const notes = <(String, String)>[
    ('In his words', '“I wake at 3 and can’t sleep again. Small things make me snap at home.”'),
    ('Mind', 'Irritable in the mornings. Wants things done his way. Worse when contradicted.'),
    ('Generals', 'Chilly. Thirsty for small sips. Likes spicy food. Sleeps on his back.'),
    ('Modalities', 'Worse early morning, after coffee. Better after a nap and in the evening.'),
  ];
  static const notesBy = 'Your case notes, taken 12 Oct, added to on 26 Oct.';
  static const log = <PotencyEntry>[
    (
      date: '12 Oct',
      remedy: 'Nux vomica',
      potency: '30C',
      dose: '2 pills at night for 7 days.',
      his: '“Sleeping better. Still snappy in the mornings.”',
      hisOn: '26 Oct',
    ),
    (
      date: '26 Oct',
      remedy: 'Nux vomica',
      potency: '200C',
      dose: 'One dose, then wait.',
      his: '“Much calmer. Waking at 3 only twice this fortnight.”',
      hisOn: '8 Dec, 7:50',
    ),
  ];
  static const pharmacopoeia = 'From the Homoeopathic Pharmacopoeia of India. This pad writes from homoeopathy only.';
  static const remedies = [
    'Nux vomica',
    'Arsenicum album',
    'Pulsatilla',
    'Sulphur',
    'Lycopodium clavatum',
    'Natrum muriaticum',
    'Bryonia alba',
    'Calcarea carbonica',
  ];
  static const potencies = ['6C', '30C', '200C', '1M', '10M', 'LM1', 'LM2', 'LM3'];
  static const pick = 'Pick a remedy';
  static const potency = 'Potency, yours to pick';
  static const dose = 'How he takes it, in your words';
  static const typeOne = 'Not in the list? Type its name';
  static const sign = 'Sign today’s remedy';
  static const signed = 'Signed 10:14 with your registration. Added to his potency log and sent to his app.';
  static const unread = 'His words, as he wrote them. Nothing here reads them for meaning.';

  /// Only remedies in the pharmacopoeia; anything else (an allopathic medicine included) is refused.
  static String? refuse(String name) {
    final n = name.trim().toLowerCase();
    if (remedies.any((r) => r.toLowerCase() == n)) return null;
    return '“${name.trim()}” isn’t in the Homoeopathic Pharmacopoeia of India. This pad writes from homoeopathy only.';
  }

  /// Earlier potencies of the same remedy, oldest first.
  static String? before(String remedy, List<PotencyEntry> log) {
    final given = [
      for (final e in log)
        if (e.remedy == remedy) '${e.potency} on ${e.date}',
    ];
    return given.isEmpty ? null : 'Given before: ${given.join(', ')}.';
  }

  static List<String> missing(String? remedy, String? potency, String? dose) => [
    if (remedy == null) 'a remedy',
    if (potency == null) 'a potency',
    if (dose == null) 'your words for how he takes it',
  ];
}

/// S39. Case notes in her words, the potency log over time, and today's remedy from homoeopathy only.
class ProHomoeopathy extends StatefulWidget {
  const ProHomoeopathy({super.key, this.signed = false});

  final bool signed;

  @override
  State<ProHomoeopathy> createState() => _ProHomoeopathyState();
}

class _ProHomoeopathyState extends State<ProHomoeopathy> {
  late final List<(String, String)> _notes = [...HomoeoWords.notes];
  late final List<PotencyEntry> _log = [
    ...HomoeoWords.log,
    if (widget.signed)
      (
        date: '8 Dec',
        remedy: 'Nux vomica',
        potency: '200C',
        dose: 'One dose today, then wait four weeks.',
        his: null,
        hisOn: null,
      ),
  ];
  String? _remedy = 'Nux vomica';
  String? _potency;
  String? _dose;
  String? _refused;
  late bool _signed = widget.signed;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: HomoeoWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(HomoeoWords.who, bold: true), Txt.label(HomoeoWords.away, muted: true)],
      ),
      sections: [
        Section(
          'Case notes',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(HomoeoWords.notesBy, muted: true),
                for (final (i, n) in _notes.indexed) ...[
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  Pressable(
                    onTap: () => _editNote(context, i),
                    semanticLabel: '${n.$1}: ${n.$2}. Change it',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Txt.label(n.$1, bold: true), Txt.sub(n.$2)],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Section(
          'Potency log',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, e) in _log.indexed) ...[
                  if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  _entry(context, e),
                ],
                const SizedBox(height: 8),
                Txt.caption(HomoeoWords.unread),
              ],
            ),
          ),
        ),
        if (!_signed) Section('Today’s remedy', child: _pad(context)) else TakenPill(label: HomoeoWords.signed),
      ],
    );
  }

  Widget _entry(BuildContext context, PotencyEntry e) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Txt.label(e.date, muted: true),
            Txt.sub(e.remedy, bold: true),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PorcelainRadius.pill),
                border: Border.all(color: c.ink, width: 1.2),
              ),
              child: Txt.label(e.potency, bold: true),
            ),
          ],
        ),
        Txt.label(e.dose),
        if (e.his case final h?) ...[const SizedBox(height: 6), Txt.caption('His words, ${e.hisOn}'), Txt.sub(h)],
      ],
    );
  }

  Widget _pad(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final missing = HomoeoWords.missing(_remedy, _potency, _dose);
    final before = _remedy == null ? null : HomoeoWords.before(_remedy!, _log);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(HomoeoWords.pharmacopoeia, muted: true),
          const SizedBox(height: 10),
          Pressable(
            onTap: () => _pick(context),
            semanticLabel: _remedy == null ? HomoeoWords.pick : '$_remedy. Change the remedy',
            child: Row(
              children: [
                Expanded(
                  child: _remedy == null ? Txt.sub(HomoeoWords.pick, color: c.warningDeep) : Txt.title(_remedy!),
                ),
                RisoIcon(RisoGlyph.forward, size: 20, color: c.muted),
              ],
            ),
          ),
          if (before != null) Txt.label(before, muted: true),
          if (_refused case final r?) ...[const SizedBox(height: 6), Txt.label(r, color: c.warningDeep)],
          const SizedBox(height: 12),
          Txt.label(HomoeoWords.potency, bold: true),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in HomoeoWords.potencies)
                PzChip(k, on: _potency == k, palette: p.palette, onTap: () => setState(() => _potency = k)),
            ],
          ),
          const SizedBox(height: 12),
          Txt.label(HomoeoWords.dose, bold: true),
          const SizedBox(height: 4),
          Pressable(
            onTap: () => _writeDose(context),
            semanticLabel: _dose ?? HomoeoWords.dose,
            child: _dose == null ? DashedBox(child: Txt.sub('Write it', muted: true)) : Txt.sub(_dose!),
          ),
          const SizedBox(height: 12),
          if (missing.isNotEmpty) ...[
            Txt.label('Still to add: ${missing.join(', ')}.', color: c.warningDeep),
            const SizedBox(height: 8),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: HomoeoWords.sign,
              onPressed: missing.isEmpty
                  ? () => setState(() {
                      _log.add((
                        date: '8 Dec',
                        remedy: _remedy!,
                        potency: _potency!,
                        dose: _dose!,
                        his: null,
                        hisOn: null,
                      ));
                      _signed = true;
                    })
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editNote(BuildContext context, int i) => showPorcelainSheet<void>(
    context,
    title: _notes[i].$1,
    builder: (sheet) => ProEditField(
      text: _notes[i].$2,
      lines: 4,
      onSave: (v) {
        if (v.trim().isEmpty) return;
        setState(() => _notes[i] = (_notes[i].$1, v.trim()));
        Navigator.of(sheet).pop();
      },
    ),
  );

  Future<void> _writeDose(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: HomoeoWords.dose,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label('In your words; nothing is filled in for you.', muted: true),
        const SizedBox(height: 10),
        ProEditField(
          text: _dose ?? '',
          lines: 2,
          onSave: (v) {
            if (v.trim().isEmpty) return;
            setState(() => _dose = v.trim());
            Navigator.of(sheet).pop();
          },
        ),
      ],
    ),
  );

  void _put(String name) {
    final why = HomoeoWords.refuse(name);
    setState(() {
      _refused = why;
      if (why == null) _remedy = HomoeoWords.remedies.firstWhere((r) => r.toLowerCase() == name.trim().toLowerCase());
    });
  }

  Future<void> _pick(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: HomoeoWords.pick,
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(HomoeoWords.pharmacopoeia, muted: true),
          const SizedBox(height: 10),
          for (final r in HomoeoWords.remedies)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () {
                  _put(r);
                  Navigator.of(sheet).pop();
                },
                semanticLabel: r,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _remedy == r ? c.stack1 : c.card,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                    border: Border.all(color: _remedy == r ? c.ink : c.hairlineStrong),
                  ),
                  child: Txt.sub(r),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Txt.label(HomoeoWords.typeOne, bold: true),
          const SizedBox(height: 6),
          ProEditField(
            text: '',
            lines: 1,
            label: 'Use it',
            onSave: (v) {
              if (v.trim().isEmpty) return;
              _put(v);
              Navigator.of(sheet).pop();
            },
          ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------------------- S42

typedef EyeRx = ({int sph, int cyl, int? axis});

abstract final class RefractionWords {
  static const title = 'Refraction';
  static const who = 'Arjun Mehta, 47';
  static const away = 'While you were away: he asked at 9:05 whether his new glasses prescription is ready.';
  static const measured = 'Measured at 10:02. Check each value, then sign.';
  static const steps = 'Sphere and cylinder in 0.25 dioptre steps, written in minus cylinder. Axis 1 to 180 degrees.';
  static const lastOn = '12 Oct 2025';

  /// Hundredths of a dioptre; the axis in degrees; PD in tenths of a millimetre.
  static const EyeRx right = (sph: -175, cyl: -50, axis: 180);
  static const EyeRx left = (sph: -150, cyl: -75, axis: 175);
  static const add = 125;
  static const pd = 630;
  static const EyeRx lastRight = (sph: -150, cyl: -50, axis: 180);
  static const EyeRx lastLeft = (sph: -125, cyl: -50, axis: 170);
  static const lastAdd = 75;
  static const lastPd = 630;

  static final sphValues = [for (var v = -2000; v <= 2000; v += 25) v];
  static final cylValues = [for (var v = -600; v <= 0; v += 25) v];
  static final axisValues = [for (var v = 1; v <= 180; v++) v];
  static final addValues = [0, for (var v = 75; v <= 350; v += 25) v];
  static final pdValues = [for (var v = 500; v <= 750; v += 5) v];

  static String dioptres(int v, {String zero = 'Plano'}) {
    if (v == 0) return zero;
    final a = v.abs();
    return '${v > 0 ? '+' : '−'}${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
  }

  static String pdText(int v) => '${v ~/ 10}${v % 10 == 0 ? '' : '.${v % 10}'} mm';

  /// The standard written form: sphere / cylinder × axis, or DS when there's no cylinder.
  static String line(EyeRx e) =>
      e.cyl == 0 ? '${dioptres(e.sph)} DS' : '${dioptres(e.sph)} / ${dioptres(e.cyl)} ×\u00A0${e.axis ?? '?'}';

  /// Transposition: sphere plus cylinder, the cylinder's sign changed, the axis turned 90 degrees.
  static EyeRx transpose(EyeRx e) {
    if (e.cyl == 0 || e.axis == null) return e;
    final axis = e.axis! <= 90 ? e.axis! + 90 : e.axis! - 90;
    return (sph: e.sph + e.cyl, cyl: -e.cyl, axis: axis);
  }

  /// The reading power: sphere plus add, cylinder and axis kept.
  static EyeRx reading(EyeRx e, int add) => (sph: e.sph + add, cyl: e.cyl, axis: e.axis);

  static List<String> missing(EyeRx r, EyeRx l) => [
    if (r.cyl != 0 && r.axis == null) 'the right eye’s axis',
    if (l.cyl != 0 && l.axis == null) 'the left eye’s axis',
  ];

  static const transposeNote =
      'In plus cylinder, by transposition: sphere plus cylinder, the cylinder’s sign changed, the axis turned 90 degrees.';
  static const readingNote = 'For reading: sphere plus add.';
  static const sign = 'Sign the prescription';
  static const signed = 'Signed 10:14 with your registration. His copy is in his records.';
  static const locked = 'A signed prescription doesn’t change. Write a new one if it must.';
  static const opticians = ['Clear Vision Opticians, Andheri West', 'Nayan Optics, Juhu'];
  static const himself = 'He’ll take his copy himself';
  static const send = 'Ask him to send it';
  static const pickFirst = 'He picks; you ask. Nothing goes without his yes.';
  static const ownCopy = 'His copy is in his records. Nothing goes to an optician.';
  static const onlyThis = 'An optician sees this prescription only, never his records.';
  static String asked(String to) => 'Asked him at 10:14. It goes to $to only when he says yes.';
  static String sent(String to) => 'He said yes at 10:20. Sent to $to. They see this prescription, nothing else.';
}

/// S42. The refraction as measured, a glasses prescription from it, and the optician only with his yes.
class ProRefraction extends StatefulWidget {
  const ProRefraction({super.key, this.sent = false});

  final bool sent;

  @override
  State<ProRefraction> createState() => _ProRefractionState();
}

class _ProRefractionState extends State<ProRefraction> {
  EyeRx _r = RefractionWords.right;
  EyeRx _l = RefractionWords.left;
  int _add = RefractionWords.add;
  int _pd = RefractionWords.pd;
  late bool _signed = widget.sent;
  late String? _to = widget.sent ? RefractionWords.opticians.first : null;
  late bool _asked = widget.sent;

  void _setCyl(bool right, int v) => setState(() {
    final e = right ? _r : _l;
    // A new cylinder needs her axis; none is chosen for her.
    final EyeRx next = (sph: e.sph, cyl: v, axis: v == 0 || e.cyl == 0 ? null : e.axis);
    if (right) {
      _r = next;
    } else {
      _l = next;
    }
  });

  @override
  Widget build(BuildContext context) {
    final missing = RefractionWords.missing(_r, _l);
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: RefractionWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(RefractionWords.who, bold: true), Txt.label(RefractionWords.away, muted: true)],
      ),
      sections: [
        Txt.label(_signed ? RefractionWords.locked : RefractionWords.measured, muted: true),
        for (final right in [true, false]) Section(right ? 'Right eye' : 'Left eye', child: _eye(context, right)),
        Section(
          'Both eyes',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _row(
                  context,
                  'Add',
                  RefractionWords.addValues,
                  _add,
                  (v) => RefractionWords.dioptres(v, zero: 'None'),
                  RefractionWords.dioptres(RefractionWords.lastAdd),
                  (v) => setState(() => _add = v),
                ),
                Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                _row(
                  context,
                  'Pupil distance',
                  RefractionWords.pdValues,
                  _pd,
                  RefractionWords.pdText,
                  RefractionWords.pdText(RefractionWords.lastPd),
                  (v) => setState(() => _pd = v),
                ),
                const SizedBox(height: 8),
                Txt.caption(RefractionWords.steps),
              ],
            ),
          ),
        ),
        Section('Glasses prescription', child: _paper(context, missing)),
        if (_signed) Section('To an optician', child: _optician(context)),
      ],
    );
  }

  Widget _eye(BuildContext context, bool right) {
    final c = Porcelain.of(context).colors;
    final e = right ? _r : _l;
    final last = right ? RefractionWords.lastRight : RefractionWords.lastLeft;
    void set(EyeRx v) => setState(() {
      if (right) {
        _r = v;
      } else {
        _l = v;
      }
    });
    final side = right ? 'right' : 'left';
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(
            context,
            'Sphere',
            RefractionWords.sphValues,
            e.sph,
            RefractionWords.dioptres,
            RefractionWords.dioptres(last.sph),
            (v) => set((sph: v, cyl: e.cyl, axis: e.axis)),
            spoken: '$side sphere',
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
          _row(
            context,
            'Cylinder',
            RefractionWords.cylValues,
            e.cyl,
            (v) => RefractionWords.dioptres(v, zero: 'None'),
            RefractionWords.dioptres(last.cyl, zero: 'None'),
            (v) => _setCyl(right, v),
            spoken: '$side cylinder',
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
          if (e.cyl == 0)
            Txt.label('Axis: none without a cylinder.', muted: true)
          else
            _row(
              context,
              'Axis, in degrees',
              RefractionWords.axisValues,
              e.axis,
              (v) => '$v',
              '${last.axis}',
              (v) => set((sph: e.sph, cyl: e.cyl, axis: v)),
              spoken: '$side axis',
              wrap: true,
              start: 90,
            ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String name,
    List<int> values,
    int? value,
    String Function(int) text,
    String last,
    ValueChanged<int> onChanged, {
    String? spoken,
    bool wrap = false,
    int? start,
  }) {
    final c = Porcelain.of(context).colors;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 6,
      spacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [Txt.sub(name, bold: true), Txt.caption('Last, ${RefractionWords.lastOn}: $last')],
        ),
        _ListStep(
          name: spoken ?? name,
          values: values,
          value: value,
          text: text,
          wrap: wrap,
          start: start,
          empty: 'Set it',
          emptyColor: c.warningDeep,
          onChanged: _signed ? null : onChanged,
        ),
      ],
    );
  }

  Widget _paper(BuildContext context, List<String> missing) {
    final c = Porcelain.of(context).colors;
    final ready = missing.isEmpty;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub('Right  ${RefractionWords.line(_r)}', bold: true),
          Txt.sub('Left  ${RefractionWords.line(_l)}', bold: true),
          Txt.sub('Add  ${RefractionWords.dioptres(_add, zero: 'None')}  ·  PD  ${RefractionWords.pdText(_pd)}'),
          if (ready) ...[
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
            Txt.caption(RefractionWords.transposeNote),
            Txt.label('Right  ${RefractionWords.line(RefractionWords.transpose(_r))}'),
            Txt.label('Left  ${RefractionWords.line(RefractionWords.transpose(_l))}'),
            if (_add > 0) ...[
              const SizedBox(height: 8),
              Txt.caption(RefractionWords.readingNote),
              Txt.label('Right  ${RefractionWords.line(RefractionWords.reading(_r, _add))}'),
              Txt.label('Left  ${RefractionWords.line(RefractionWords.reading(_l, _add))}'),
            ],
          ],
          const SizedBox(height: 12),
          if (_signed)
            TakenPill(label: RefractionWords.signed)
          else ...[
            if (!ready) ...[
              Txt.label('Still to set: ${missing.join(', ')}.', color: c.warningDeep),
              const SizedBox(height: 8),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: RefractionWords.sign,
                onPressed: ready ? () => setState(() => _signed = true) : null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optician(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    if (_asked && _to != null) {
      return widget.sent
          ? TakenPill(label: RefractionWords.sent(_to!))
          : PorcelainCard(child: Txt.sub(RefractionWords.asked(_to!)));
    }
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(RefractionWords.pickFirst, muted: true),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in [...RefractionWords.opticians, RefractionWords.himself])
                PzChip(o, on: _to == o, palette: p.palette, onTap: () => setState(() => _to = o)),
            ],
          ),
          const SizedBox(height: 12),
          if (_to == RefractionWords.himself)
            Txt.sub(RefractionWords.ownCopy)
          else
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: RefractionWords.send,
                onPressed: _to == null ? null : () => setState(() => _asked = true),
              ),
            ),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
          Txt.caption(RefractionWords.onlyThis),
        ],
      ),
    );
  }
}

/// One of a list of values with − and +; one adjustable control for a screen reader. Empty until she sets it.
class _ListStep extends StatelessWidget {
  const _ListStep({
    required this.name,
    required this.values,
    required this.value,
    required this.text,
    required this.onChanged,
    required this.empty,
    required this.emptyColor,
    this.wrap = false,
    this.start,
  });

  final String name;
  final List<int> values;
  final int? value;
  final String Function(int) text;
  final ValueChanged<int>? onChanged;
  final String empty;
  final Color emptyColor;
  final bool wrap;
  final int? start;

  int? _move(int by) {
    if (value == null) return start ?? values[values.length ~/ 2];
    final i = values.indexOf(value!) + by;
    if (i < 0) return wrap ? values.last : null;
    if (i >= values.length) return wrap ? values.first : null;
    return values[i];
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final down = onChanged == null ? null : _move(-1);
    final up = onChanged == null ? null : _move(1);
    Widget button(bool lower, int? to) => Pressable(
      onTap: to == null ? null : () => onChanged!(to),
      semanticLabel: '${lower ? 'Lower' : 'Raise'} $name',
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: to == null ? c.hairline : c.hairlineStrong),
        ),
        child: Text(
          lower ? '−' : '+',
          style: PorcelainText.title.copyWith(color: to == null ? c.muted : c.ink, height: 1),
        ),
      ),
    );
    final shown = value == null ? empty : text(value!);
    return Semantics(
      label: name,
      value: shown,
      increasedValue: up == null ? null : text(up),
      decreasedValue: down == null ? null : text(down),
      onIncrease: up == null ? null : () => onChanged!(up),
      onDecrease: down == null ? null : () => onChanged!(down),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: button(true, down)),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96),
            child: ExcludeSemantics(
              child: Text(
                shown,
                textAlign: TextAlign.center,
                style: PorcelainText.title.copyWith(
                  color: value == null ? emptyColor : c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          ExcludeSemantics(child: button(false, up)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S41

typedef TherapySession = ({int n, String when, String? note});

abstract final class TherapyWords {
  static const title = 'Therapy notes';
  static const who = 'Tanvi Joshi, 24';
  static const away =
      'While you were away: she moved Thursday’s session to Friday, 5 pm, at 8:30. Your notes stayed '
      'locked; the assistant never reads them.';
  static const signedBy = 'Ira Banerjee, clinical psychologist. RCI CRR A28417, checked with RCI’s register on 1 Dec.';
  static const sessions = <TherapySession>[
    (n: 6, when: 'Today, 11:00', note: null),
    (
      n: 5,
      when: 'Tue 1 Dec',
      note: 'Tried the breathing plan at work twice. Sundays still hard. Next: look at Sunday evenings together.',
    ),
    (
      n: 4,
      when: 'Tue 24 Nov',
      note: 'Talked about the move to Pune and her sister. Agreed a plan for the first panicky minute.',
    ),
    (n: 3, when: 'Tue 17 Nov', note: 'Her goals in her words: sleep through Sundays, speak up in team calls.'),
  ];
  static const encrypted =
      'Encrypted on this phone with your key before they’re saved. Nobody else can read them: '
      'not ApneDoctors, not the clinic, not the assistant.';
  static const locked = 'Locked';
  static const open = 'Open with your key';
  static const openUntil = 'Open until 10:19. They lock again after 5 minutes, or when you leave.';
  static const lockNow = 'Lock now';
  static const write = 'Write today’s note';
  static const save = 'Save and lock';
  static const saved = 'Saved 10:14, locked with your key.';
  static const noteToday = 'No note yet for today’s session.';
  static const noPad = 'No pad here. Psychologists don’t prescribe. If a medicine might help, a psychiatrist decides.';
  static const refer = 'Refer to a psychiatrist';
  static const referTo = 'Dr Rajiv Menon, psychiatry';
  static const referNote = 'Your words for Dr Rajiv Menon. She reads them first; they go only with her yes.';
  static const askHer = 'Ask her';
  static const referred = 'Asked her at 10:14. It goes to Dr Rajiv Menon only when she says yes.';
  static const herView =
      'She sees her session times, never your notes. If she asks for her records, what you share is '
      'yours to decide, as the Mental Healthcare Act 2017 (section 25) allows.';

  static const keyTitle = 'Set up your key';
  static const keyLine = 'Your key is this phone’s own lock: your face, fingerprint or PIN.';
  static const code = 'K7QF-2MXR-9TBH-WD4P';
  static const codeLine =
      'Your recovery code, shown once. Write it down somewhere safe: it’s the only way back to your '
      'notes on a new phone. We never see it and can’t recover it. Lose both and the notes are gone.';
  static const written = 'I’ve written it down';
  static const keySet = 'Your key is set. Every note from now on is locked with it.';
}

/// S41. Session notes locked with her own key, no pad, a referral only with the patient's yes.
class ProTherapyNotes extends StatefulWidget {
  const ProTherapyNotes({super.key, this.open = false, this.firstTime = false});

  final bool open;
  final bool firstTime;

  @override
  State<ProTherapyNotes> createState() => _ProTherapyNotesState();
}

class _ProTherapyNotesState extends State<ProTherapyNotes> {
  late bool _open = widget.open;
  late bool _keySet = !widget.firstTime;
  bool _justSet = false;
  final List<TherapySession> _sessions = [...TherapyWords.sessions];
  bool _saved = false;
  bool _referred = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: TherapyWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(TherapyWords.who, bold: true), Txt.label(TherapyWords.away, muted: true)],
      ),
      sections: [
        if (!_keySet)
          _key(context)
        else ...[
          if (_justSet) TakenPill(label: TherapyWords.keySet),
          Section('Sessions', child: _notes(context)),
        ],
        Section(
          'Medicines',
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.sub(TherapyWords.noPad),
                const SizedBox(height: 10),
                if (_referred)
                  TakenPill(label: TherapyWords.referred)
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CapsuleButton(
                      label: TherapyWords.refer,
                      tone: CapsuleTone.white,
                      onPressed: () => _refer(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Txt.label(TherapyWords.herView, muted: true),
        Container(height: 1, color: c.hairline),
        Txt.caption(TherapyWords.signedBy),
      ],
    );
  }

  Widget _key(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RisoIcon(RisoGlyph.lock, size: 28, color: c.ink),
              const SizedBox(width: 10),
              Expanded(child: Txt.title(TherapyWords.keyTitle)),
            ],
          ),
          const SizedBox(height: 8),
          Txt.sub(TherapyWords.keyLine),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PorcelainRadius.chip),
              border: Border.all(color: c.ink, width: 1.4),
            ),
            child: Semantics(
              label: 'Recovery code: ${TherapyWords.code.split('').join(' ')}',
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    for (final pair in [
                      TherapyWords.code.split('-').sublist(0, 2),
                      TherapyWords.code.split('-').sublist(2),
                    ])
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        children: [
                          for (final group in pair)
                            Text(
                              group,
                              style: PorcelainText.title.copyWith(
                                color: c.ink,
                                letterSpacing: 1.5,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Txt.label(TherapyWords.codeLine, color: c.warningDeep),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: TherapyWords.written,
              onPressed: () => setState(() {
                _keySet = true;
                _justSet = true;
              }),
            ),
          ),
          const SizedBox(height: 10),
          Txt.caption(TherapyWords.encrypted),
        ],
      ),
    );
  }

  Widget _notes(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(TherapyWords.encrypted, muted: true),
          const SizedBox(height: 4),
          for (final s in _sessions) ...[
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub('Session ${s.n} · ${s.when}', bold: true),
                      if (!_open && s.note != null)
                        Txt.label(TherapyWords.locked, muted: true)
                      else if (s.note case final n?)
                        Txt.sub(n)
                      else
                        Txt.label(TherapyWords.noteToday, muted: true),
                    ],
                  ),
                ),
                if (!_open && s.note != null) RisoIcon(RisoGlyph.lock, size: 20, color: c.muted),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (_open) ...[
            if (_saved) ...[TakenPill(label: TherapyWords.saved), const SizedBox(height: 10)],
            Txt.caption(TherapyWords.openUntil),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (_sessions.first.note == null)
                  CapsuleButton(label: TherapyWords.write, onPressed: () => _write(context)),
                CapsuleButton(
                  label: TherapyWords.lockNow,
                  tone: CapsuleTone.white,
                  icon: RisoGlyph.lock,
                  onPressed: () => setState(() => _open = false),
                ),
              ],
            ),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: TherapyWords.open,
                icon: RisoGlyph.lock,
                onPressed: () => setState(() => _open = true),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _write(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: 'Session 6 · today',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label(TherapyWords.encrypted, muted: true),
        const SizedBox(height: 10),
        ProEditField(
          text: '',
          lines: 5,
          label: TherapyWords.save,
          onSave: (v) {
            if (v.trim().isEmpty) return;
            setState(() {
              final s = _sessions.first;
              _sessions[0] = (n: s.n, when: s.when, note: v.trim());
              _saved = true;
            });
            Navigator.of(sheet).pop();
          },
        ),
      ],
    ),
  );

  Future<void> _refer(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: TherapyWords.referTo,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Txt.label(TherapyWords.referNote, muted: true),
        const SizedBox(height: 10),
        ProEditField(
          text: '',
          lines: 4,
          label: TherapyWords.askHer,
          onSave: (v) {
            if (v.trim().isEmpty) return;
            setState(() => _referred = true);
            Navigator.of(sheet).pop();
          },
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------- S40

typedef LibraryExercise = ({String name, String steps});
typedef HomeExercise = ({int ex, int? sets, int? reps, Set<String> when});

abstract final class PhysioWords {
  static const title = 'Home exercises';
  static const who = 'Ramesh Kulkarni, 56';
  static const from = 'Referred by Dr Vikram Shah (orthopaedics), 20 Nov.';
  static const away = 'While you were away: he ticked this morning’s set at 7:40 and wrote a line for you.';
  static const awayNew = 'While you were away: Dr Vikram Shah asked at 9:15 for a home plan for him.';

  /// The library's steps. physioReview: a physiotherapist reviews every line before release.
  static const library = <LibraryExercise>[
    (
      name: 'Straight leg raise',
      steps:
          'Lie on your back, the other knee bent. Tighten the thigh of the straight leg, lift it to the height of the '
          'bent knee, hold for 3 seconds, lower slowly.',
    ),
    (
      name: 'Heel slides',
      steps:
          'Lie on your back. Slide the heel towards you as far as is comfortable, hold for 3 seconds, slide it back.',
    ),
    (
      name: 'Thigh squeeze',
      steps: 'Sit with the leg straight. Press the back of the knee down towards the floor, hold for 5 seconds, relax.',
    ),
    (
      name: 'Sit to stand',
      steps: 'Sit near the front of a firm chair. Stand up without your hands if you can, then sit down slowly.',
    ),
    (name: 'Ankle pumps', steps: 'Lying or sitting, point your toes away, then pull them towards you, slowly.'),
    (name: 'Calf raises', steps: 'Hold a counter. Rise onto your toes, hold for 2 seconds, lower slowly.'),
  ];
  static const libraryNote =
      'From the exercise library. Each one’s steps are reviewed by physiotherapists. Videos '
      'switch on soon; the steps are in words for now.';
  static const videoSoon = 'Video switches on soon. The steps in words for now.';
  static const moments = ['Morning', 'Afternoon', 'Evening'];

  static final plan = <HomeExercise>[
    (ex: 0, sets: 3, reps: 10, when: {'Morning', 'Evening'}),
    (ex: 1, sets: 2, reps: 15, when: {'Morning', 'Evening'}),
    (ex: 3, sets: 2, reps: 8, when: {'Evening'}),
  ];

  /// His ticks, oldest first: the last seven days, morning and evening. Today's evening is still to come.
  static const days = ['Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Today'];
  static const ticks = <Set<String>>[
    {'Morning', 'Evening'},
    {'Morning'},
    {'Morning', 'Evening'},
    {},
    {'Evening'},
    {'Morning', 'Evening'},
    {'Morning'},
  ];
  static const ticksNote = 'His ticks, as he marked them. No streaks here, and nothing said about days without one.';
  static const words = <(String, String)>[
    ('Today, 7:40', '“Knee felt stiff on the stairs.”'),
    ('Sat 5 Dec, 8:10 pm', '“Did the evening set after a walk.”'),
  ];
  static const wordsNote = 'His words, as he wrote them. Nothing here reads them for meaning.';

  static const add = 'Add from the library';
  static const setIt = 'Set sets, reps and when';
  static const send = 'Send the plan to him';
  static const sentBefore = 'Sent 20 Nov.';
  static const sent = 'Sent 10:14.';
  static const seesIt = 'He sees it in his app, with each exercise’s steps and his ticks.';
  static const changed = 'Changed since you sent it. Send it again so he sees this plan.';
  static const empty = 'No exercises yet. Add them from the library; the sets, reps and when are yours.';

  static String amount(HomeExercise e) {
    if (e.sets == null || e.reps == null || e.when.isEmpty) return setIt;
    final when = [
      for (final m in moments)
        if (e.when.contains(m)) m.toLowerCase(),
    ];
    final joined = when.length == 1 ? when.first : '${when.sublist(0, when.length - 1).join(', ')} and ${when.last}';
    return '${e.sets} sets of ${e.reps} · $joined';
  }

  static bool ready(List<HomeExercise> p) =>
      p.isNotEmpty && p.every((e) => e.sets != null && e.reps != null && e.when.isNotEmpty);
}

/// S40. A home exercise plan from the library, his ticks as beads, no streaks.
class ProPhysio extends StatefulWidget {
  const ProPhysio({super.key, this.fresh = false});

  final bool fresh;

  @override
  State<ProPhysio> createState() => _ProPhysioState();
}

class _ProPhysioState extends State<ProPhysio> {
  late final List<HomeExercise> _plan = widget.fresh ? [] : [...PhysioWords.plan];
  late bool _sent = !widget.fresh;
  bool _sentNow = false;
  bool _changed = false;

  void _edit(void Function() f) => setState(() {
    f();
    if (_sent) {
      _sent = false;
      _sentNow = false;
      _changed = true;
    }
  });

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: PhysioWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(PhysioWords.who, bold: true),
          Txt.label(PhysioWords.from, muted: true),
          Txt.label(widget.fresh ? PhysioWords.awayNew : PhysioWords.away, muted: true),
        ],
      ),
      sections: [
        if (!widget.fresh) ...[
          Section('His week', child: _week(context)),
          Section(
            'His words',
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, w) in PhysioWords.words.indexed) ...[
                    if (i > 0)
                      Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                    Txt.caption(w.$1),
                    Txt.sub(w.$2),
                  ],
                  const SizedBox(height: 8),
                  Txt.caption(PhysioWords.wordsNote),
                ],
              ),
            ),
          ),
        ],
        Section('The plan', child: _planCard(context)),
      ],
    );
  }

  Widget _week(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final rows = [
      for (final m in PhysioWords.moments)
        if (PhysioWords.plan.any((e) => e.when.contains(m))) m,
    ];
    Widget bead(bool done, bool later) => Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? c.ink : null,
        border: Border.all(color: done ? c.ink : (later ? c.hairline : c.hairlineStrong), width: 1.4),
      ),
    );
    final said = [
      for (final (i, d) in PhysioWords.days.indexed)
        '$d: ${[for (final m in rows) '${m.toLowerCase()} ${PhysioWords.ticks[i].contains(m) ? 'ticked' : (i == 6 && m == 'Evening' ? 'later today' : 'not ticked')}'].join(', ')}',
    ].join('. ');
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'His ticks this week. $said.',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (!large) const SizedBox(width: 80),
                      for (final (i, d) in PhysioWords.days.indexed)
                        Expanded(
                          child: Center(child: Txt.caption(i == 6 ? 'T' : d.substring(0, 1), bold: i == 6)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final m in rows) ...[
                    if (large) Txt.label(m),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          if (!large) SizedBox(width: 80, child: Txt.label(m)),
                          for (final (i, t) in PhysioWords.ticks.indexed)
                            Expanded(child: Center(child: bead(t.contains(m), i == 6 && m == 'Evening'))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Txt.caption(PhysioWords.ticksNote),
        ],
      ),
    );
  }

  Widget _planCard(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final ready = PhysioWords.ready(_plan);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(PhysioWords.libraryNote, muted: true),
          if (_plan.isEmpty) ...[const SizedBox(height: 10), Txt.sub(PhysioWords.empty)],
          for (final (i, e) in _plan.indexed) ...[
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
            _ExerciseCard(
              exercise: PhysioWords.library[e.ex],
              amount: PhysioWords.amount(e),
              set: PhysioWords.amount(e) != PhysioWords.setIt,
              onOpen: () => _open(context, i),
              onRemove: () => _edit(() => _plan.removeAt(i)),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: PhysioWords.add,
              tone: CapsuleTone.white,
              icon: RisoGlyph.plus,
              onPressed: () => _add(context),
            ),
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
          if (_sent) ...[
            TakenPill(label: _sentNow ? PhysioWords.sent : PhysioWords.sentBefore),
            const SizedBox(height: 6),
            Txt.caption(PhysioWords.seesIt),
          ] else ...[
            if (_changed) ...[Txt.label(PhysioWords.changed, color: c.warningDeep), const SizedBox(height: 8)],
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: PhysioWords.send,
                onPressed: ready
                    ? () => setState(() {
                        _sent = true;
                        _sentNow = true;
                        _changed = false;
                      })
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) => showPorcelainSheet<void>(
    context,
    title: PhysioWords.add,
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(PhysioWords.libraryNote, muted: true),
          const SizedBox(height: 10),
          for (final (i, x) in PhysioWords.library.indexed)
            if (!_plan.any((e) => e.ex == i))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Pressable(
                  onTap: () {
                    _edit(() => _plan.add((ex: i, sets: null, reps: null, when: <String>{})));
                    Navigator.of(sheet).pop();
                  },
                  semanticLabel: x.name,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                      border: Border.all(color: c.hairlineStrong),
                    ),
                    child: Txt.sub(x.name),
                  ),
                ),
              ),
        ],
      );
    },
  );

  Future<void> _open(BuildContext context, int i) => showPorcelainSheet<void>(
    context,
    title: PhysioWords.library[_plan[i].ex].name,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final p = Porcelain.of(sheet);
        final c = p.colors;
        final e = _plan[i];
        void put(HomeExercise next) {
          _edit(() => _plan[i] = next);
          setSheet(() {});
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Txt.sub(PhysioWords.library[e.ex].steps),
            const SizedBox(height: 4),
            Txt.caption(PhysioWords.videoSoon),
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
            for (final (name, values, value, setTo) in [
              (
                'Sets',
                [for (var v = 1; v <= 5; v++) v],
                e.sets,
                (int v) => (ex: e.ex, sets: v, reps: e.reps, when: e.when),
              ),
              (
                'Reps',
                [for (var v = 5; v <= 30; v++) v],
                e.reps,
                (int v) => (ex: e.ex, sets: e.sets, reps: v, when: e.when),
              ),
            ]) ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Txt.sub(name, bold: true),
                  _ListStep(
                    name: name,
                    values: values,
                    value: value,
                    text: (v) => '$v',
                    empty: 'Set it',
                    emptyColor: c.warningDeep,
                    start: name == 'Sets' ? 2 : 10,
                    onChanged: (v) => put(setTo(v)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Txt.sub('When', bold: true),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in PhysioWords.moments)
                  PzChip(
                    m,
                    on: e.when.contains(m),
                    palette: p.palette,
                    onTap: () => put((
                      ex: e.ex,
                      sets: e.sets,
                      reps: e.reps,
                      when: e.when.contains(m) ? ({...e.when}..remove(m)) : {...e.when, m},
                    )),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            CapsuleButton(label: 'Done', expand: true, onPressed: () => Navigator.of(sheet).pop()),
          ],
        );
      },
    ),
  );
}

/// One exercise as a video card: the tile (its video switches on soon), the name and her amount.
class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.amount,
    required this.set,
    required this.onOpen,
    required this.onRemove,
  });

  final LibraryExercise exercise;
  final String amount;
  final bool set;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final tile = ExcludeSemantics(
      child: Container(
        width: large ? double.infinity : 96,
        height: 64,
        decoration: BoxDecoration(color: c.lilac, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
        alignment: Alignment.center,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.card),
          alignment: Alignment.center,
          child: CustomPaint(size: const Size(12, 12), painter: _PlayPainter(c.ink)),
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.sub(exercise.name, bold: true),
        Txt.label(amount, color: set ? null : c.warningDeep),
      ],
    );
    return Pressable(
      onTap: onOpen,
      semanticLabel: '${exercise.name}, $amount. Open',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: large
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [tile, const SizedBox(height: 8), words],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      tile,
                      const SizedBox(width: 12),
                      Expanded(child: words),
                    ],
                  ),
          ),
          Pressable(
            onTap: onRemove,
            semanticLabel: 'Remove ${exercise.name}',
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: RisoIcon(RisoGlyph.close, size: 18, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayPainter extends CustomPainter {
  _PlayPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .2, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(size.width * .2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlayPainter old) => old.color != color;
}
