// Pro, specialty tools (plan "Specialty tools: one set per specialty", S4–S42; deep 12; look 6e). Built one screen at a
// time, in the plan's order. The plan's rule, kept in every tool: the tools calculate scores and charts from standard
// medical formulas and keep records; they don't make clinical judgements. Every number names its formula and source; no
// judgement words beyond a scale's own published band, labelled as the scale's; any target or alert line is the
// doctor's own; anything missing is shown in `warning`, never a verdict colour.
//
// S4, the ortho surgeon's OT list (Dr Vikram Iyer, Zydus Hospital, the sample world's bones-and-joints doctor): a card
// per case with five beads, consent (signed in the app, its form version), fitness (the anaesthetist's pre-anaesthetic
// check, S29, their judgement labelled as theirs), implant (ordered, the size available, in stock at the OT), tests
// filed, and the WHO Surgical Safety Checklist (free to use). Anything missing turns its bead `warning` and shows first
// on the case, with what the agent already did about it while she was away and one next step (S4-01). The WHO
// checklist runs in theatre, Sign in, Time out, Sign out, each tick kept with the time; it waits, never "missing",
// before the case (S4-02). No case today is said in words (S4-03).
//
// S5, the op note: drafted from her dictation into its parts, procedure, findings (her words, never added to), implants,
// closure, post-op orders; a part not said yet stays empty with Dictate, never filled in for her; each part hers to
// change (S5-01). Every implant is logged by scanning its GS1 barcode (the maker's number, lot, use-by, serial) against
// the patient; signing waits for every part and every implant (S5-02). A recall (the maker's notice or CDSCO's) finds
// every patient with an implant from that lot, from what she logged; what to do next is hers (S5-03).
//
// S6, the joint clinic (no surgery): range of movement per joint and direction over visits, typed as measured by her or
// the physio with who measured each, drawn in ink with one indigo line (S6-01); a goal line only if she set one, labelled
// as hers, never a "normal" of ours (S6-02); one measurement is a dot, the line draws from the second (S6-03). Send physio
// plan opens S40's exercise library.
//
// S7, general medicine (Dr Anjali Mehta): only the reviews she set herself ("See again in 3 months"), past their date
// first with how far past and what the agent noticed (a test already filed, a reminder she sent), each with Remind (a
// message drafted in her voice, hers to change, sent only by her) and Book (a free token offered; they choose) (S7-01);
// reviews coming up this fortnight, and the ones that closed on their own while she was away (the patient booked)
// (S7-02); nobody past a review is said in words (S7-03).
//
// S8, paediatrics (Dr Neha Patel, Rainbow Children's): growth on the WHO Child Growth Standards (2006) to 5 years, then
// the WHO 2007 reference or the IAP 2015 charts (her choice): the child's points in ink joined by one indigo line, the
// −2, 0 and +2 curves as hairlines, every measurement with its z-score and the standard named; no word says what a
// z-score means (S8-01). Vaccines due from the national schedule or IAP's (her choice) against what's recorded: Mark
// given records it today, Remind sends the parents her words; a schedule switch changes the list, never the record
// (S8-02). A child's first visit is a dot with its z-score (S8-03).
//
// S9, OB-GYN (Dr Farah Khan, CIMS Hospital): the pregnancy line, forty week beads with today's Now dot, every visit,
// scan and test from her own plan at its week, done in ink, coming up as rings, a test in its window waiting (S9-01);
// a missed visit in `warning` with what the agent did (reminders sent) and Remind or Book (S9-02); the law built in:
// under the PCPNDT Act no tool ever records or shows the baby's sex, said on the page, and no field exists for it (S9-03).
//
// S10, geriatrics (Dr Suresh Nair, Sterling Hospital): every medicine from every doctor in one list, copied as written
// from the prescriptions shared with her, each with who wrote it and when (S10-01); the same salt twice flagged in
// `warning` with both sources, matched by the salt's name only, with Write to the other doctor (a draft, sent by her)
// or I've checked it; never "stop" or "change" (S10-02); interactions switch on with a licensed drug database, so the
// page says nothing is checked yet, and no list we can't license (the AGS Beers criteria) appears (S10-03).
//
// S11, endocrinology (Dr Priyanka Rao, Apollo Hospitals): 14 days of sensor glucose as one standard day, the 14-day
// profile (the "AGP" name is a trademark): per hour of the day the median in ink, the 25th–75th percentile as an indigo
// band, the 5th and 95th as hairlines, every number from the readings with the method named (S11-01). Time in range
// only in the range she set; with none set it says so and never picks one (S11-02). Fewer days than the consensus asks
// (70% of 14) is said in words, the profile still drawn (S11-03).
//
// S12, pulmonology (Dr Kunal Shah, Zydus Hospital): a breathing test imported from the spirometer's export, before and
// after the bronchodilator; predicted values from the GLI equations she chooses (GLI Global, race-neutral, or
// GLI-2012, whose "Other" group is used as it has no Indian equation); every measure with its percent predicted and its
// z-score from the LMS formula, drawn on a ruler (S12-01). The change after the bronchodilator in mL and percent (S12-02).
// No interpretation words anywhere: what it means is her call (S12-03).
//
// S13, infectious disease (Dr Imran Qureshi, CIMS Hospital): a culture result as the lab printed it, the organism, the
// count and every antibiotic with the lab's own S, I or R and MIC (S13-01); flags only from CIMS's own rules (its
// stewardship policy and antibiogram, entered by CIMS in ApneDoctors OS), each labelled as CIMS's with its version, word for
// word; a restricted start waits for his yes or his question (S13-02); none entered: nothing flagged, said so; still
// growing: the lab's stage, nothing guessed (S13-03).
//
// S14, rheumatology (Dr Ritu Malhotra, Sterling Hospital): the 28-joint count on a body diagram facing you (his right on
// your left, said on it), each joint tapped through none, tender, swollen and both, told apart by shape not colour; the
// hands as their own rows so every knuckle is a full-size target (S14-01). DAS28-ESR, DAS28-CRP and CDAI worked out
// live from their published formulas, each named, as a trend with the scale's own published bands labelled as the
// scale's (S14-02). Her global from her own app, his own on a stepper; Save keeps today's point (S14-03).
//
// S15, cardiology (Dr Sanjay Kapoor, CIMS Hospital): ECGs as cards, the machine's PDF or his watch's single lead (only
// with his yes), each with where and when it came from and no reading of ours, not even the watch's label (S15-01); his
// home blood pressure as he typed it (M9), each reading as two dots joined, the average worked out and named (S15-02);
// the stent card from the implant scan, also on his medical ID, white with type, size, date and lot (S15-03). His watch
// not shared: asked, it comes in only with his yes (S15-04).
//
// S16, cardiothoracic (Dr Rohit Bansal, CIMS Hospital): the ICU handover in SBAR, drafted from the chart in ApneDoctors OS while
// he was in OT; situation and background copied with the time of every line (S16-01); assessment and recommendation
// left blank, written only by him, and the handover waits for both (S16-02); a newer chart value since the draft is
// shown in `warning` with Use the newer, never swapped quietly (S16-03).
//
// S17, neurology (Dr Meera Pillai, Apollo Hospitals): his seizure diary synced from his app, every entry as logged, when,
// how long and what happened in his words, with who logged it (his mother, with his yes) (S17-01); how many by week or
// by month counted from the entries' dates, ink bars, zero weeks drawn as zero and said honestly, her own prescription
// change marked from her prescriptions (S17-02); nothing logged since the diary started, said so (S17-03).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'pro15_tools.dart';
import 'pro_kit.dart';

const _part = 'Specialty tools';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proSpecialtyScreens = [
  _e('S4', 'Ortho surgeon: today’s OT', (c) => const ProOt()),
  _e('S4-who', 'Ortho surgeon: the WHO checklist for a case', (c) => const ProOtChecklist()),
  _e('S4-none', 'Ortho surgeon: no cases today', (c) => const ProOt(none: true)),
  _e('S5', 'Ortho surgeon: the op note, drafted from dictation', (c) => const ProOpNote()),
  _e('S5-scan', 'Ortho surgeon: scan the implant’s barcode', (c) => const ProImplantScan()),
  _e('S5-done', 'Ortho surgeon: the op note, ready to sign', (c) => const ProOpNote(done: true)),
  _e('S5-recall', 'Ortho surgeon: a recall finds every patient with that lot', (c) => const ProRecall()),
  _e('S6', 'Ortho, no surgery: the joint clinic', (c) => const ProJoints()),
  _e('S6-first', 'Ortho, no surgery: the first measurement', (c) => const ProJoints(first: true)),
  // in the real app, the reviews she set on her signed prescriptions (pro15_tools.dart)
  _e(
    'S7',
    'General medicine: reviews past the date you set',
    (c) => LiveWorld.maybeOf(c)?.pro != null ? const LiveReviews() : const ProReviews(),
  ),
  _e(
    'S7-mine',
    'General medicine: reviews due, as the server has them',
    (c) => LiveReviews(sample: LiveTools.sample()),
  ),
  _e(
    'S7-mine-none',
    'General medicine: nobody past a review, as the server has them',
    (c) => LiveReviews(sample: LiveTools.sample(none: true)),
  ),
  _e('S7-none', 'General medicine: no one past a review', (c) => const ProReviews(none: true)),
  _e(
    'S8',
    'Paediatrics: growth on WHO charts, vaccines due',
    (c) => LiveWorld.maybeOf(c)?.pro != null ? const LiveGrowth() : const ProGrowth(),
  ),
  _e(
    'S8-mine',
    'Paediatrics: Myra’s growth and doses, as the server has them',
    (c) => LiveGrowth(sample: LiveTools.growth()),
  ),
  _e(
    'S8-mine-one',
    'Paediatrics: one measurement, no dose recorded',
    (c) => LiveGrowth(sample: LiveTools.growth(one: true)),
  ),
  _e(
    'S8-mine-first',
    'Paediatrics: a first visit, no date of birth on file',
    (c) => LiveGrowth(sample: LiveTools.growth(first: true)),
  ),
  _e(
    'S8-mine-none',
    'Paediatrics: opened without a child',
    (c) => LiveGrowth(sample: LiveTools.sample(speciality: 'Paediatrics')),
  ),
  _e('S8-iap', 'Paediatrics: on IAP’s vaccine schedule', (c) => const ProGrowth(iap: true)),
  _e('S8-first', 'Paediatrics: a child’s first visit', (c) => const ProGrowth(first: true)),
  _e('S9', 'OB-GYN: the pregnancy line', (c) => const ProPregnancy()),
  _e('S10', 'Geriatrics: every medicine from every doctor', (c) => const ProAllMeds()),
  _e('S10-one', 'Geriatrics: no salt twice', (c) => const ProAllMeds(one: true)),
  _e('S11', 'Endocrinology: the 14-day profile', (c) => const ProGlucose()),
  _e('S11-unset', 'Endocrinology: no range set yet', (c) => const ProGlucose(range: null)),
  _e('S11-few', 'Endocrinology: 5 days of readings', (c) => const ProGlucose(days: 5)),
  _e('S12', 'Pulmonology: a breathing test against GLI', (c) => const ProSpiro()),
  _e('S12-2012', 'Pulmonology: on GLI-2012', (c) => const ProSpiro(global: false)),
  _e('S13', 'Infectious disease: a culture with the hospital’s rules', (c) => const ProCulture()),
  _e('S13-norules', 'Infectious disease: no hospital rules entered', (c) => const ProCulture(rules: false)),
  _e('S13-growing', 'Infectious disease: still growing', (c) => const ProCulture(growing: true)),
  _e('S14', 'Rheumatology: the 28-joint count and its scores', (c) => const ProJointCount()),
  _e('S14-cdai', 'Rheumatology: CDAI', (c) => const ProJointCount(scale: RaScale.cdai)),
  _e('S15', 'Cardiology: ECGs, home pressure, the stent card', (c) => const ProHeart()),
  _e('S15-watch', 'Cardiology: his watch not shared yet', (c) => const ProHeart(watch: false)),
  _e('S16', 'Cardiothoracic: the ICU handover in SBAR', (c) => const ProHandover()),
  _e('S17', 'Neurology: the seizure diary and how often', (c) => const ProSeizures()),
  _e('S17-month', 'Neurology: by month', (c) => const ProSeizures(byMonth: true)),
  _e('S17-none', 'Neurology: nothing logged yet', (c) => const ProSeizures(none: true)),
];

// ----------------------------------------------------------------------------------------------------------------- S4

/// One of a case's five checks: what it is, how it stands, and the line that says so (from the event that proves it).
typedef OtCheck = ({String name, Check state, String line});

typedef OtCase = ({
  String time,
  String name,
  int age,
  String procedure,
  List<OtCheck> checks,
  String? missing,
  String? didAway,
  String? next,
  String? nextDone,
});

abstract final class OtWords {
  static const title = 'Today’s OT';
  static const where = 'Zydus Hospital · OT 3 · from 9:00';
  static String line(int cases, int missing) => missing == 0
      ? '$cases cases. Every check in place.'
      : '$cases cases. ${missing == 1 ? '1 is missing something' : '$missing are missing something'}.';
  static const missingLabel = 'Missing';
  static const whileAway = 'While you were away';
  static const every = 'Every check';
  static const openWho = 'Open the WHO checklist';
  static const rule =
      'Each tick comes from what proves it: the consent signed in the app, the anaesthetist’s check, the OT store, the '
      'lab. Fitness is the anaesthetist’s judgement, shown as theirs.';
  static const noneTitle = 'No cases in the OT today';
  static const noneLine = 'Cases you book at Zydus Hospital land here with their checks.';
  static const beads = ['Consent', 'Fitness', 'Implant', 'Tests', 'WHO checklist'];
  static const cases = <OtCase>[
    (
      time: '9:00',
      name: 'Ramesh Patel',
      age: 64,
      procedure: 'Total knee replacement, right',
      checks: [
        (name: 'Consent', state: Check.done, line: 'Signed by Ramesh in the app, 7 Dec, 8:12 pm · form v3'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 6 Dec: fit, her words'),
        (name: 'Implant', state: Check.done, line: 'Knee, size 5: ordered, available, in OT 3 since 7:40 am'),
        (name: 'Tests', state: Check.done, line: 'Blood count, kidney tests, ECG: filed 5 Dec'),
        (name: 'WHO checklist', state: Check.waiting, line: 'Runs in theatre: Sign in, Time out, Sign out'),
      ],
      missing: null,
      didAway: null,
      next: null,
      nextDone: null,
    ),
    (
      time: '11:30',
      name: 'Meenakshi Rao',
      age: 58,
      procedure: 'Total hip replacement, left',
      checks: [
        (name: 'Consent', state: Check.done, line: 'Signed by Meenakshi in the app, 6 Dec, 6:40 pm · form v3'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 7 Dec: fit, her words'),
        (name: 'Implant', state: Check.missing, line: 'Hip stem, size 12: ordered; not in OT 3 yet'),
        (name: 'Tests', state: Check.done, line: 'Blood count, kidney tests, ECG, chest X-ray: filed 6 Dec'),
        (name: 'WHO checklist', state: Check.waiting, line: 'Runs in theatre: Sign in, Time out, Sign out'),
      ],
      missing: 'Hip stem, size 12, isn’t in OT 3 yet. The OT store has sizes 11 and 13; the central store has 12.',
      didAway: 'Asked the central store at 7:55 am. No answer yet.',
      next: 'Ask again',
      nextDone: 'Asked the central store again at 10:42. Their answer lands here.',
    ),
    (
      time: '2:30',
      name: 'Sunita Joshi',
      age: 47,
      procedure: 'Knee arthroscopy, left',
      checks: [
        (name: 'Consent', state: Check.missing, line: 'Form v3 sent to Sunita, 7 Dec, 6:10 pm; not signed yet'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 7 Dec: fit, her words'),
        (name: 'Implant', state: Check.done, line: 'No implant for this case'),
        (name: 'Tests', state: Check.done, line: 'Blood count, ECG: filed 6 Dec'),
        (name: 'WHO checklist', state: Check.waiting, line: 'Runs in theatre: Sign in, Time out, Sign out'),
      ],
      missing: 'Sunita hasn’t signed the consent form yet.',
      didAway: 'Sent at 6:10 pm yesterday, reminded at 8:00 am.',
      next: 'Remind her again',
      nextDone: 'Reminded Sunita at 10:42. She can also sign at the desk.',
    ),
  ];
}

/// S4. Today's OT: a card per case, five beads, anything missing first.
class ProOt extends StatefulWidget {
  const ProOt({super.key, this.none = false});

  final bool none;

  @override
  State<ProOt> createState() => _ProOtState();
}

class _ProOtState extends State<ProOt> {
  final _asked = <int>{};

  Future<void> _every(OtCase k) => showPorcelainSheet<void>(
    context,
    title: '${k.name} · ${k.time}',
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(k.procedure, muted: true),
          const SizedBox(height: 12),
          for (final ch in k.checks) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 4), child: CheckBead(ch.state)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(ch.name, bold: true),
                      Text(
                        ch.line,
                        style: PorcelainText.body.copyWith(color: ch.state == Check.missing ? c.warningDeep : c.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          CapsuleButton(
            label: OtWords.openWho,
            expand: true,
            tone: CapsuleTone.white,
            onPressed: () {
              Navigator.of(context).maybePop();
              to(context, 'S4-who');
            },
          ),
        ],
      );
    },
  );

  Widget _case(int i) {
    final c = Porcelain.of(context).colors;
    final k = OtWords.cases[i];
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Txt.title(k.time),
              KindPill(label: 'OT 3', palette: Porcelain.of(context).palette),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              PatientMark(k.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Txt.sub('${k.name}, ${k.age}', bold: true), Txt.label(k.procedure, muted: true)],
                ),
              ),
            ],
          ),
          if (k.missing case final m?) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.label(OtWords.missingLabel, color: c.warningDeep, bold: true),
                  const SizedBox(height: 2),
                  Text(m, style: PorcelainText.body.copyWith(color: c.ink)),
                  const SizedBox(height: 8),
                  Txt.label('${OtWords.whileAway}: ${k.didAway}', color: c.ink),
                  const SizedBox(height: 10),
                  if (_asked.contains(i))
                    Semantics(liveRegion: true, child: TakenPill(label: k.nextDone!))
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(label: k.next!, onPressed: () => setState(() => _asked.add(i))),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Semantics(
            container: true,
            label: [for (final ch in k.checks) '${ch.name}: ${ch.state.name}'].join('. '),
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  for (final ch in k.checks)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CheckBead(ch.state),
                        const SizedBox(width: 6),
                        Txt.label(ch.name, color: ch.state == Check.missing ? c.warningDeep : c.ink),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(label: OtWords.every, onPressed: () => _every(k)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final missing = OtWords.cases.where((k) => k.missing != null).length;
    return DetailScaffold(
      title: OtWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.label(OtWords.where, muted: true),
          const SizedBox(height: 4),
          Text(
            widget.none ? OtWords.noneTitle : OtWords.line(OtWords.cases.length, missing),
            style: PorcelainText.body.copyWith(color: c.ink),
          ),
        ],
      ),
      sections: widget.none
          ? [
              PorcelainCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProIconCircle(RisoGlyph.calendar),
                    const SizedBox(height: 12),
                    const Txt.title(OtWords.noneTitle),
                    const SizedBox(height: 4),
                    Text(OtWords.noneLine, style: PorcelainText.body.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ]
          : [
              // in the OT's own order; what's missing leads inside its case
              for (var i = 0; i < OtWords.cases.length; i++) _case(i),
              Txt.label(OtWords.rule, muted: true),
            ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- S4-who

/// One phase of the WHO Surgical Safety Checklist (2009, free to use) and its items, in plain words.
typedef WhoPhase = ({String name, String when, List<String> items});

abstract final class WhoWords {
  static const title = 'WHO checklist';
  static const who = 'Ramesh Patel, 64 · Total knee replacement, right · OT 3, 9:00';
  static const source = 'WHO Surgical Safety Checklist (2009). Free to use.';
  static const phases = <WhoPhase>[
    (
      name: 'Sign in',
      when: 'Before anaesthesia',
      items: [
        'The patient confirmed who they are, the site, the procedure and the consent',
        'The site is marked',
        'The anaesthesia machine and medicines are checked',
        'The pulse oximeter is on and working',
        'Known allergy asked',
        'Difficult airway or aspiration risk asked',
        'Risk of blood loss over 500 ml asked',
      ],
    ),
    (
      name: 'Time out',
      when: 'Before the incision',
      items: [
        'Everyone said their name and role',
        'The patient, the procedure and where the incision goes, said out loud',
        'Antibiotic prophylaxis given in the last 60 minutes, or not needed',
        'Critical events said: surgeon, anaesthetist, nursing team',
        'Essential imaging is on display',
      ],
    ),
    (
      name: 'Sign out',
      when: 'Before the patient leaves the OT',
      items: [
        'The procedure’s name, said out loud',
        'Instrument, sponge and needle counts complete',
        'Specimens labelled',
        'Equipment problems said',
        'Key concerns for recovery said',
      ],
    ),
  ];
  static String ticked(String time) => 'Ticked at $time';
  static String phaseDone(int n, int of) => '$n of $of';
  static const rule = 'Each tick is kept with its time and who ticked it. Nothing is ticked for you.';
}

/// S4-who. The WHO Surgical Safety Checklist for one case, ticked in theatre; each tick kept with its time.
class ProOtChecklist extends StatefulWidget {
  const ProOtChecklist({super.key});

  @override
  State<ProOtChecklist> createState() => _ProOtChecklistState();
}

class _ProOtChecklistState extends State<ProOtChecklist> {
  // Sign in done at the start of the case; Time out under way.
  late final _ticked = <String, String>{
    for (final item in WhoWords.phases[0].items) item: '8:52',
    WhoWords.phases[1].items[0]: '9:04',
    WhoWords.phases[1].items[1]: '9:04',
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SheetScreen(
      title: WhoWords.title,
      behind: const ProOt(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(WhoWords.who, muted: true),
          const SizedBox(height: 16),
          for (final ph in WhoWords.phases) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Txt.title(ph.name),
                KindPill(
                  label: WhoWords.phaseDone(ph.items.where(_ticked.containsKey).length, ph.items.length),
                  palette: ph.items.every(_ticked.containsKey)
                      ? PorcelainKind.report.palette(c)
                      : RolePalette(fill: c.stack1, deep: c.ink, print: c.ink),
                ),
              ],
            ),
            Txt.label(ph.when, muted: true),
            const SizedBox(height: 8),
            for (final item in ph.items)
              Pressable(
                onTap: () => setState(() => _ticked.containsKey(item) ? _ticked.remove(item) : _ticked[item] = '10:42'),
                semanticLabel: '$item. ${_ticked.containsKey(item) ? WhoWords.ticked(_ticked[item]!) : 'Not ticked'}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: CheckBead(_ticked.containsKey(item) ? Check.done : Check.waiting, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item, style: PorcelainText.body.copyWith(color: c.ink)),
                            if (_ticked[item] case final t?) Txt.caption(WhoWords.ticked(t)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],
          Txt.label(WhoWords.rule, muted: true),
          const SizedBox(height: 4),
          Txt.caption(WhoWords.source),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- S5

typedef OpPart = ({String name, String? words, bool hers});
typedef Implant = ({String name, String? lot});

abstract final class OpWords {
  static const title = 'Op note';
  static const who = 'Ramesh Patel, 64 · Total knee replacement, right · OT 3, 9:00';
  static const stopped = 'Dictation stopped at 10:58';
  static const listening = 'Listening. Say the part’s name to start it.';
  static const goOn = 'Go on dictating';
  static const stop = 'Stop';
  static const fromYou = 'From your dictation';
  static const herWords = 'Your words';
  static const changed = 'Changed by you';
  static const notSaid = 'Not said yet';
  static const dictate = 'Dictate';
  static const change = 'Change';
  static const implants = 'Implants';
  static const implantsLine = 'Logged against Ramesh by barcode, so a recall finds him.';
  static const scan = 'Scan its barcode';
  static String waiting(int parts, int implants) => [
    if (parts > 0) parts == 1 ? '1 part to say' : '$parts parts to say',
    if (implants > 0) implants == 1 ? '1 implant to scan' : '$implants implants to scan',
  ].join(' and ');
  static const sign = 'Sign the op note';
  static const signed = 'Signed at 11:12. In Ramesh’s record, the implants logged against him.';
  static const rule =
      'The note is your words only. Nothing is added to your findings, and nothing is filled in for you.';
  static const postOp = 'Mobilise with the physio tomorrow. Drain out at 48 hours. Review in 2 weeks for the staples.';
  static const parts = <OpPart>[
    (
      name: 'Procedure',
      words:
          'Total knee replacement, right, cemented. Medial parapatellar approach, under spinal anaesthesia by Dr Sen.',
      hers: false,
    ),
    (
      name: 'Findings',
      words: 'Wear in all three compartments, worst medially. Varus of about 8 degrees, corrected.',
      hers: true,
    ),
    (name: 'Closure', words: 'Layered closure, staples to the skin. One drain in place.', hers: false),
    (name: 'Post-op orders', words: null, hers: false),
  ];
  static const logged = <Implant>[
    (name: 'Femoral component, size 5', lot: '23F042'),
    (name: 'Tibial tray, size 5', lot: '24K118'),
  ];
  static const toScan = (name: 'Insert, 10 mm', lot: '24M310');
}

/// S5. The op note: her dictation in its parts, implants logged by barcode, signed once every part and implant is in.
class ProOpNote extends StatefulWidget {
  const ProOpNote({super.key, this.done = false});

  /// Every part said and every implant scanned.
  final bool done;

  @override
  State<ProOpNote> createState() => _ProOpNoteState();
}

class _ProOpNoteState extends State<ProOpNote> {
  late final _words = [for (final p in OpWords.parts) p.words ?? (widget.done ? OpWords.postOp : null)];
  final _changed = <int>{};
  late final _scanned = widget.done;
  var _listening = false;
  int? _for;
  var _signed = false;

  void _dictate(int i) => setState(() {
    _listening = true;
    _for = i;
  });

  void _stop() => setState(() {
    // the dictation lands where it was started; a part is never filled in without her voice
    if (_for case final i?) _words[i] ??= OpWords.postOp;
    _listening = false;
    _for = null;
  });

  Future<void> _change(int i) => showPorcelainSheet<void>(
    context,
    title: OpWords.parts[i].name,
    builder: (context) => ProEditField(
      text: _words[i] ?? '',
      onSave: (t) {
        if (t.isNotEmpty && t != _words[i]) {
          setState(() {
            _words[i] = t;
            _changed.add(i);
          });
        }
      },
    ),
  );

  Widget _part(int i) {
    final c = Porcelain.of(context).colors;
    final part = OpWords.parts[i];
    final words = _words[i];
    final source = _changed.contains(i) ? OpWords.changed : (part.hers ? OpWords.herWords : OpWords.fromYou);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.label(part.name, muted: true, bold: true),
          const SizedBox(height: 2),
          if (words case final w?) ...[
            Text(w, style: PorcelainText.body.copyWith(color: c.ink)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Txt.caption(source),
                if (!_signed) TextLink(label: OpWords.change, onPressed: () => _change(i)),
              ],
            ),
          ] else ...[
            Txt.label(_for == i ? OpWords.listening : OpWords.notSaid, color: c.warningDeep),
            const SizedBox(height: 8),
            if (_for != i)
              CapsuleButton(
                label: OpWords.dictate,
                icon: RisoGlyph.mic,
                tone: CapsuleTone.white,
                onPressed: () => _dictate(i),
              ),
          ],
        ],
      ),
    );
  }

  Widget _implant(Implant m, {required bool logged}) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 4), child: CheckBead(logged ? Check.done : Check.missing)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: PorcelainText.body.copyWith(color: c.ink)),
                if (logged)
                  Txt.label('Lot ${m.lot} · scanned', muted: true)
                else ...[
                  const SizedBox(height: 8),
                  CapsuleButton(
                    label: OpWords.scan,
                    icon: RisoGlyph.camera,
                    tone: CapsuleTone.white,
                    onPressed: () => to(context, 'S5-scan'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final open = _words.where((w) => w == null).length;
    final toScan = _scanned ? 0 : 1;
    final ready = open == 0 && toScan == 0;
    return DetailScaffold(
      title: OpWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.label(OpWords.who, muted: true),
          const SizedBox(height: 12),
          Row(
            children: [
              ProListening(on: _listening),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Txt.label(_listening ? OpWords.listening : OpWords.stopped, color: c.ink),
                ),
              ),
            ],
          ),
          if (!_signed)
            TextLink(
              label: _listening ? OpWords.stop : OpWords.goOn,
              onPressed: _listening ? _stop : () => _dictate(3),
            ),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _part(0),
              _part(1),
              Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 8)),
              Txt.label(OpWords.implants, muted: true, bold: true),
              Txt.caption(OpWords.implantsLine),
              for (final m in OpWords.logged) _implant(m, logged: true),
              _implant(OpWords.toScan, logged: _scanned),
              Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 8)),
              _part(2),
              _part(3),
            ],
          ),
        ),
        Txt.label(OpWords.rule, muted: true),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_signed)
            Semantics(liveRegion: true, child: TakenPill(label: OpWords.signed))
          else ...[
            if (!ready) ...[
              Txt.label(OpWords.waiting(open, toScan), color: c.warningDeep, bold: true),
              const SizedBox(height: 8),
            ],
            CapsuleButton(
              label: OpWords.sign,
              expand: true,
              onPressed: ready ? () => setState(() => _signed = true) : null,
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ S5-scan

abstract final class ScanWords {
  static const hint = 'Hold the implant’s label inside the corners';
  static const read = 'Read from the label';
  static const fields = [
    ('Maker’s number (GTIN)', '08901234567893'),
    ('Lot', '24M310'),
    ('Use by', 'March 2029'),
    ('Serial', '0047'),
  ];
  static const log = 'Log it against Ramesh';
  static const source = 'GS1 unique device identifier, as printed on the label.';
}

/// S5-scan. The implant's GS1 barcode read into the maker's number, lot, use-by and serial, logged against the patient.
class ProImplantScan extends StatelessWidget {
  const ProImplantScan({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return CameraScaffold(
      hint: ScanWords.hint,
      subject: CameraSubject.barcode,
      locked: true,
      bottom: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Txt.label(ScanWords.read, muted: true, bold: true),
              const SizedBox(height: 8),
              for (final (k, v) in ScanWords.fields)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      Txt.label(k, muted: true),
                      Text(
                        v,
                        style: PorcelainText.body.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              CapsuleButton(label: ScanWords.log, expand: true, onPressed: () => back(context)),
              const SizedBox(height: 8),
              Txt.caption(ScanWords.source),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- S5-recall

typedef RecallHit = ({String name, int age, String op});

abstract final class RecallWords {
  static const title = 'A recall';
  static const notice = 'The maker’s field safety notice, 8 Dec: tibial trays, lot 24K118.';
  static const line = '2 of your patients have one from this lot.';
  static const found = 'Found from the implants you logged by barcode.';
  static const message = 'Message';
  static const letter = 'Draft a letter';
  static const rule = 'What to do next is yours. Nothing is sent to them without you.';
  static const hits = <RecallHit>[
    (name: 'Ramesh Patel', age: 64, op: 'Total knee replacement, right · 8 Dec, OT 3'),
    (name: 'Harish Shah', age: 71, op: 'Total knee replacement, left · 2 Oct, OT 3'),
  ];
}

/// S5-recall. A recall notice, and every patient with an implant from that lot, from what she logged.
class ProRecall extends StatelessWidget {
  const ProRecall({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: RecallWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(RecallWords.notice, style: PorcelainText.body.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          Txt.sub(RecallWords.line, bold: true),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (n, h) in RecallWords.hits.indexed) ...[
                if (n > 0) Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PatientMark(h.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Txt.sub('${h.name}, ${h.age}', bold: true),
                          Txt.label(h.op, muted: true),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              CapsuleButton(label: RecallWords.message, onPressed: () => to(context, 'INBOX')),
                              CapsuleButton(
                                label: RecallWords.letter,
                                tone: CapsuleTone.white,
                                onPressed: () => to(context, 'LETTERS'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Txt.label(RecallWords.found, muted: true),
        Txt.label(RecallWords.rule, muted: true),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- S6

/// One measurement: when, the degrees as measured, who measured it.
typedef RomPoint = ({String date, int degrees, String by});

/// A joint's direction of movement and its measurements over visits; her goal, if she set one.
typedef RomLine = ({String direction, List<RomPoint> points, int? goal, String? goalSet});

typedef RomJoint = ({String joint, List<RomLine> lines});

abstract final class RomWords {
  static const title = 'Range of movement';
  static const who = 'Kiran Shah, 27 · seen since 6 Oct';
  static const measured = 'Measured by you or the physio, in degrees, as typed.';
  static String since(int d, String date) => d >= 0 ? '+$d° since $date' : '$d° since $date';
  static String goal(int g) => 'Your goal $g°';
  static String goalSet(String date) => 'Set by you, $date';
  static const noGoal = 'No goal set';
  static const setGoal = 'Set a goal';
  static const changeGoal = 'Change your goal';
  static const add = 'Add today’s measurement';
  static const physio = 'Send physio plan';
  static const firstLine = 'One measurement so far. The line draws from the second.';
  static const rule = 'A goal line is only ever yours. Nothing here says what’s normal.';
  static const save = 'Save';
  static const today = '8 Dec';
  static const joints = <RomJoint>[
    (
      joint: 'Left shoulder',
      lines: [
        (
          direction: 'Flexion',
          points: [
            (date: '6 Oct', degrees: 95, by: 'Dr Vikram Iyer'),
            (date: '20 Oct', degrees: 104, by: 'Ruchi Desai, physio'),
            (date: '3 Nov', degrees: 118, by: 'Ruchi Desai, physio'),
            (date: '17 Nov', degrees: 126, by: 'Dr Vikram Iyer'),
            (date: '24 Nov', degrees: 135, by: 'Ruchi Desai, physio'),
            (date: '1 Dec', degrees: 142, by: 'Dr Vikram Iyer'),
          ],
          goal: 160,
          goalSet: '6 Oct',
        ),
        (
          direction: 'Abduction',
          points: [
            (date: '6 Oct', degrees: 80, by: 'Dr Vikram Iyer'),
            (date: '3 Nov', degrees: 96, by: 'Ruchi Desai, physio'),
            (date: '24 Nov', degrees: 112, by: 'Ruchi Desai, physio'),
            (date: '1 Dec', degrees: 120, by: 'Dr Vikram Iyer'),
          ],
          goal: null,
          goalSet: null,
        ),
        (
          direction: 'External rotation',
          points: [
            (date: '6 Oct', degrees: 20, by: 'Dr Vikram Iyer'),
            (date: '17 Nov', degrees: 34, by: 'Dr Vikram Iyer'),
            (date: '1 Dec', degrees: 45, by: 'Dr Vikram Iyer'),
          ],
          goal: null,
          goalSet: null,
        ),
      ],
    ),
    (
      joint: 'Right knee',
      lines: [
        (
          direction: 'Flexion',
          points: [
            (date: '17 Nov', degrees: 118, by: 'Dr Vikram Iyer'),
            (date: '1 Dec', degrees: 126, by: 'Dr Vikram Iyer'),
          ],
          goal: null,
          goalSet: null,
        ),
      ],
    ),
  ];
}

/// S6. Range of movement per joint and direction over visits: ink points, one indigo line, her goal if she set one.
class ProJoints extends StatefulWidget {
  const ProJoints({super.key, this.first = false});

  /// Only the first visit's measurement.
  final bool first;

  @override
  State<ProJoints> createState() => _ProJointsState();
}

class _ProJointsState extends State<ProJoints> {
  var _joint = 0;
  var _line = 0;
  final _added = <String, int>{};
  final _goals = <String, int>{};

  String get _key => '$_joint/$_line';

  List<RomPoint> _points(RomLine l) => [
    ...(widget.first ? l.points.take(1) : l.points),
    if (_added[_key] case final d?) (date: RomWords.today, degrees: d, by: 'Dr Vikram Iyer'),
  ];

  Future<void> _number(String title, void Function(int) onSave) => showPorcelainSheet<void>(
    context,
    title: title,
    builder: (context) => _Degrees(onSave: onSave),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final joint = RomWords.joints[_joint];
    final line = joint.lines[_line];
    final pts = _points(line);
    final goal = _goals[_key] ?? line.goal;
    final goalSet = _goals.containsKey(_key) ? RomWords.today : line.goalSet;
    final last = pts.last;
    return DetailScaffold(
      title: RomWords.title,
      onBack: () => back(context),
      hero: Txt.label(RomWords.who, muted: true),
      sections: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, j) in RomWords.joints.indexed)
              PzChip(
                j.joint,
                on: i == _joint,
                palette: p.palette,
                onTap: () => setState(() {
                  _joint = i;
                  _line = 0;
                }),
              ),
          ],
        ),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, l) in joint.lines.indexed)
                    ChoiceCapsule(
                      label: l.direction,
                      selected: i == _line,
                      expand: false,
                      onTap: () => setState(() => _line = i),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('${last.degrees}°', style: PorcelainText.display.copyWith(color: c.ink)),
                  if (pts.length > 1)
                    Txt.label(RomWords.since(last.degrees - pts.first.degrees, pts.first.date), muted: true),
                ],
              ),
              Txt.caption('${last.date} · ${last.by}'),
              const SizedBox(height: 12),
              Semantics(
                label:
                    '${line.direction}: ${[for (final pt in pts) '${pt.degrees} degrees on ${pt.date}'].join(', ')}.'
                    '${goal == null ? '' : ' ${RomWords.goal(goal)}.'}',
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 200,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _RomPainter(
                          points: pts,
                          goal: goal,
                          ink: c.ink,
                          line: p.palette.deep,
                          hair: c.hairline,
                          muted: c.muted,
                          card: c.card,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (pts.length == 1) Txt.label(RomWords.firstLine, muted: true),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Txt.label(goal == null ? RomWords.noGoal : '${RomWords.goal(goal)} · ${RomWords.goalSet(goalSet!)}'),
                  TextLink(
                    label: goal == null ? RomWords.setGoal : RomWords.changeGoal,
                    onPressed: () => _number(
                      goal == null ? RomWords.setGoal : RomWords.changeGoal,
                      (d) => setState(() => _goals[_key] = d),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!_added.containsKey(_key))
              CapsuleButton(
                label: RomWords.add,
                onPressed: () => _number('${joint.joint} · ${line.direction}', (d) => setState(() => _added[_key] = d)),
              ),
            CapsuleButton(label: RomWords.physio, tone: CapsuleTone.white, onPressed: () => to(context, 'S40')),
          ],
        ),
        Txt.label(RomWords.measured, muted: true),
        Txt.label(RomWords.rule, muted: true),
      ],
    );
  }
}

/// Degrees typed as measured, 0 to 360, whole numbers only.
class _Degrees extends StatefulWidget {
  const _Degrees({required this.onSave});

  final void Function(int) onSave;

  @override
  State<_Degrees> createState() => _DegreesState();
}

class _DegreesState extends State<_Degrees> {
  final _field = TextEditingController();
  String? _wrong;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PzInput(controller: _field, hint: 'Degrees', keyboardType: TextInputType.number),
        if (_wrong case final w?) ...[const SizedBox(height: 8), Txt.label(w, color: c.warningDeep)],
        const SizedBox(height: 16),
        CapsuleButton(
          label: RomWords.save,
          expand: true,
          onPressed: () {
            final d = int.tryParse(_field.text.trim().replaceAll('°', ''));
            if (d == null || d < 0 || d > 360) {
              setState(() => _wrong = 'Type the degrees as measured, a whole number from 0 to 360.');
              return;
            }
            widget.onSave(d);
            Navigator.of(context).maybePop();
          },
        ),
      ],
    );
  }
}

class _RomPainter extends CustomPainter {
  _RomPainter({
    required this.points,
    required this.goal,
    required this.ink,
    required this.line,
    required this.hair,
    required this.muted,
    required this.card,
    required this.text,
  });

  final List<RomPoint> points;
  final int? goal;
  final Color ink;
  final Color line;
  final Color hair;
  final Color muted;
  final Color card;
  final TextScaler text;

  TextPainter _label(String s, Color colour) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: colour, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final top = math.max(180, ([...points.map((p) => p.degrees), goal ?? 0].reduce(math.max) / 45).ceil() * 45);
    const left = 40.0;
    final bottomLabel = _label('6 Oct', muted).height + 6;
    final chart = Rect.fromLTRB(left, 8, size.width - 8, size.height - bottomLabel);
    double y(num d) => chart.bottom - chart.height * d / top;
    final grid = Paint()
      ..color = hair
      ..strokeWidth = 1;
    for (var d = 0; d <= top; d += 45) {
      canvas.drawLine(Offset(chart.left, y(d)), Offset(chart.right, y(d)), grid);
      final t = _label('$d°', muted);
      t.paint(canvas, Offset(chart.left - t.width - 6, y(d) - t.height / 2));
    }
    if (goal case final g?) {
      final dash = Paint()
        ..color = ink
        ..strokeWidth = 1.4;
      for (var x = chart.left; x < chart.right; x += 9) {
        canvas.drawLine(Offset(x, y(g)), Offset(math.min(x + 5, chart.right), y(g)), dash);
      }
    }
    final n = points.length;
    double x(int i) => n == 1 ? chart.center.dx : chart.left + 12 + (chart.width - 24) * i / (n - 1);
    if (n > 1) {
      final path = Path()..moveTo(x(0), y(points[0].degrees));
      for (var i = 1; i < n; i++) {
        path.lineTo(x(i), y(points[i].degrees));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round,
      );
    }
    for (var i = 0; i < n; i++) {
      final o = Offset(x(i), y(points[i].degrees));
      canvas.drawCircle(o, 5, Paint()..color = card);
      canvas.drawCircle(o, 4, Paint()..color = ink);
    }
    // dates under the first and the last point only, so they never collide
    for (final i in {0, n - 1}) {
      final t = _label(points[i].date, muted);
      final dx = (x(i) - t.width / 2).clamp(chart.left, size.width - t.width);
      t.paint(canvas, Offset(dx, chart.bottom + 6));
    }
  }

  @override
  bool shouldRepaint(_RomPainter old) =>
      old.points != points || old.goal != goal || old.ink != ink || old.line != line || old.text != text;
}

// ----------------------------------------------------------------------------------------------------------------- S7

typedef DueReview = ({String name, int age, String said, String due, String? noticed, String draft});

abstract final class ReviewWords {
  static const title = 'Reviews due';
  static String line(int past, int soon) =>
      '${past == 1 ? '1 patient is' : '$past patients are'} past the review you set. $soon coming up this fortnight.';
  static const past = 'Past the date';
  static const soon = 'Coming up';
  static const closed = 'Closed on their own';
  static const remind = 'Remind';
  static const book = 'Book';
  static const send = 'Send';
  static String reminded(String first) => 'Reminder sent to $first at 10:42';
  static String offered(String first) => 'Offered $first Thursday 11:10, a free token. They choose.';
  static const rule = 'Only the reviews you set yourself. Nothing is sent to anyone without you.';
  static const noneTitle = 'No one is past a review you set';
  static const noneHero = 'Every review you set is still ahead of its date.';
  static const noneLine = 'When you write “See again in…”, the date lands here and the Care agent watches it.';
  static const overdue = <DueReview>[
    (
      name: 'Kamla Devi',
      age: 67,
      said: 'You wrote “See again in 3 months” on 17 Aug',
      due: 'Due 17 Nov · 21 days past',
      noticed: 'You reminded her on 24 Nov. No booking yet.',
      draft:
          'Namaste Kamla ji, it’s time for the review I asked for in August. Thursday at 11:10 is free, or pick any '
          'time in the app. Dr Mehta',
    ),
    (
      name: 'Arvind Kulkarni',
      age: 55,
      said: 'You wrote “Blood test, then see me in 6 weeks” on 13 Oct',
      due: 'Due 24 Nov · 14 days past',
      noticed: 'His blood test was filed on 20 Nov.',
      draft:
          'Hi Arvind, your blood test is in. Let’s go over it at the review I asked for. Thursday at 11:10 is free, or '
          'pick any time in the app. Dr Mehta',
    ),
    (
      name: 'Fatima Sheikh',
      age: 44,
      said: 'You wrote “Review in 1 month” on 3 Nov',
      due: 'Due 3 Dec · 5 days past',
      noticed: null,
      draft: 'Hi Fatima, it’s time for your review. Thursday at 11:10 is free, or pick any time in the app. Dr Mehta',
    ),
  ];
  static const upcoming = [
    ('Sana Shaikh, 24', 'You wrote “Review in 10 days” · due 12 Dec'),
    ('Nitin Joshi, 36', 'You wrote “Review in 2 weeks” · due 15 Dec'),
  ];
  static const closedRows = [('Ananya Gupta, 26', 'Booked her review herself for 10 Dec.')];
}

/// S7. The reviews she set, past their date first, with Remind and Book; coming up; and the ones that closed by themselves.
class ProReviews extends StatefulWidget {
  const ProReviews({super.key, this.none = false});

  final bool none;

  @override
  State<ProReviews> createState() => _ProReviewsState();
}

class _ProReviewsState extends State<ProReviews> {
  final _reminded = <int>{};
  final _offered = <int>{};
  late final _drafts = [for (final r in ReviewWords.overdue) r.draft];

  Future<void> _remind(int i) => showPorcelainSheet<void>(
    context,
    title: '${ReviewWords.remind} ${ReviewWords.overdue[i].name.split(' ').first}',
    builder: (context) => ProEditField(
      text: _drafts[i],
      label: ReviewWords.send,
      lines: 4,
      onSave: (t) => setState(() {
        if (t.isNotEmpty) _drafts[i] = t;
        _reminded.add(i);
      }),
    ),
  );

  Widget _row(int i) {
    final c = Porcelain.of(context).colors;
    final r = ReviewWords.overdue[i];
    final first = r.name.split(' ').first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PatientMark(r.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.sub('${r.name}, ${r.age}', bold: true),
                Text(r.said, style: PorcelainText.body.copyWith(color: c.muted)),
                Txt.label(r.due, color: c.warningDeep, bold: true),
                if (r.noticed case final n?) ...[const SizedBox(height: 2), Txt.label(n, color: c.ink)],
                const SizedBox(height: 10),
                if (_reminded.contains(i))
                  Semantics(liveRegion: true, child: TakenPill(label: ReviewWords.reminded(first)))
                else if (_offered.contains(i))
                  Semantics(liveRegion: true, child: TakenPill(label: ReviewWords.offered(first)))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(label: ReviewWords.remind, onPressed: () => _remind(i)),
                      CapsuleButton(
                        label: ReviewWords.book,
                        tone: CapsuleTone.white,
                        onPressed: () => setState(() => _offered.add(i)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _plain(List<(String, String)> rows) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, (who, line)) in rows.indexed) ...[
            if (n > 0) Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PatientMark(who.split(',').first),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(who, bold: true),
                      Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final none = widget.none;
    return DetailScaffold(
      title: ReviewWords.title,
      onBack: () => back(context),
      hero: Text(
        none ? ReviewWords.noneHero : ReviewWords.line(ReviewWords.overdue.length, ReviewWords.upcoming.length),
        style: PorcelainText.body.copyWith(color: c.ink),
      ),
      sections: [
        if (none)
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProIconCircle(RisoGlyph.calendar),
                const SizedBox(height: 12),
                const Txt.title(ReviewWords.noneTitle),
                const SizedBox(height: 4),
                Text(ReviewWords.noneLine, style: PorcelainText.body.copyWith(color: c.muted)),
              ],
            ),
          )
        else
          Section(
            ReviewWords.past,
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < ReviewWords.overdue.length; i++) ...[
                    if (i > 0)
                      Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                    _row(i),
                  ],
                ],
              ),
            ),
          ),
        Section(ReviewWords.soon, child: _plain(ReviewWords.upcoming)),
        if (!none) Section(ReviewWords.closed, child: _plain(ReviewWords.closedRows)),
        Txt.label(ReviewWords.rule, muted: true),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- S8

/// The WHO Child Growth Standards (2006), girls: the −2, 0 and +2 SD values at these ages (months), as published in the
/// weight-for-age and length-for-age tables. The full LMS tables replace these with the real tool.
abstract final class WhoGirls {
  static const ages = [0, 3, 6, 9, 12, 18, 24];
  static const weight = (
    minus2: [2.4, 4.5, 5.7, 6.5, 7.0, 8.1, 9.0],
    median: [3.2, 5.8, 7.3, 8.2, 8.9, 10.2, 11.5],
    plus2: [4.2, 7.5, 9.3, 10.5, 11.5, 13.2, 14.8],
  );
  static const length = (
    minus2: [45.4, 55.6, 61.2, 65.3, 68.9, 74.9, 80.0],
    median: [49.1, 59.8, 65.7, 70.1, 74.0, 80.7, 86.4],
    plus2: [52.9, 64.0, 70.3, 75.0, 79.2, 86.5, 92.9],
  );

  static double at(List<double> curve, double months) {
    for (var i = 1; i < ages.length; i++) {
      if (months <= ages[i]) {
        final t = (months - ages[i - 1]) / (ages[i] - ages[i - 1]);
        return curve[i - 1] + (curve[i] - curve[i - 1]) * t;
      }
    }
    return curve.last;
  }

  /// The z-score between the published curves at that age.
  static double z(({List<double> minus2, List<double> median, List<double> plus2}) c, double months, double x) {
    final m2 = at(c.minus2, months);
    final m0 = at(c.median, months);
    final p2 = at(c.plus2, months);
    return x <= m0 ? -2 + 2 * (x - m2) / (m0 - m2) : 2 * (x - m0) / (p2 - m0);
  }
}

typedef Measure = ({int months, double kg, double cm, String when});

enum GrowthChart { weight, length }

typedef DueVaccine = ({String name, String window});

abstract final class GrowthWords {
  static const title = 'Growth and vaccines';
  static const who = 'Myra Joshi · 1 year 6 months · girl';
  static const today = 'Weighed and measured today';
  static const chartWeight = 'Weight for age';
  static const chartLength = 'Length for age';
  static const standard = 'WHO Child Growth Standards (2006), girls, 0–5 years';
  static const after5 = 'After 5 years: IAP 2015 charts, your choice';
  static const change = 'Change';
  static const after5Who = 'WHO 2007 reference';
  static const after5Iap = 'IAP 2015 charts for Indian children';
  static String z(double v) => 'z ${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)}';
  static const visits = 'Every measurement';
  static const firstLine = 'The first measurement. The line draws from the next visit.';
  static const vaccines = 'Vaccines due';
  static const national = 'National schedule';
  static const iap = 'IAP 2023';
  static const nationalSource = 'Universal Immunisation Programme (MoHFW), at 16–24 months';
  static const iapSource = 'IAP schedule (2023), at 15–18 months';
  static const notRecorded = 'Not recorded yet';
  static const markGiven = 'Mark given';
  static const given = 'Given today · recorded';
  static const remind = 'Remind her parents';
  static const reminded = 'Her parents were sent your reminder at 10:42.';
  static const recorded = '14 recorded, the last on 9 Sept.';
  static const firstRecorded =
      'Nothing recorded yet, so nothing can be shown as due. Every dose shows here once her vaccination card is added.';
  static const askCard = 'Ask her parents for her card';
  static const askedCard = 'Asked her parents at 10:42 to bring or photograph her card.';
  static const rule =
      'z-scores from the WHO standards; schedules as published. Nothing here says what a number means. A schedule '
      'switch changes what’s due, never what’s recorded.';
  static const measures = <Measure>[
    (months: 0, kg: 3.0, cm: 49.0, when: 'Birth'),
    (months: 2, kg: 5.0, cm: 56.5, when: '2 months'),
    (months: 4, kg: 6.2, cm: 61.0, when: '4 months'),
    (months: 6, kg: 7.0, cm: 64.5, when: '6 months'),
    (months: 9, kg: 7.8, cm: 69.0, when: '9 months'),
    (months: 12, kg: 8.5, cm: 72.5, when: '1 year'),
    (months: 15, kg: 9.2, cm: 76.0, when: '15 months'),
    (months: 18, kg: 9.8, cm: 79.0, when: 'Today, 18 months'),
  ];
  static const nationalDue = <DueVaccine>[
    (name: 'DPT, booster 1', window: '16–24 months'),
    (name: 'MR, dose 2', window: '16–24 months'),
    (name: 'OPV, booster', window: '16–24 months'),
    (name: 'Vitamin A, dose 2', window: '16 months on, every 6 months'),
  ];
  static const iapDue = <DueVaccine>[
    (name: 'MMR, dose 2', window: '15 months'),
    (name: 'Varicella, dose 1', window: '15 months'),
    (name: 'DTwP or DTaP, booster 1', window: '16–18 months'),
    (name: 'Hib, booster 1', window: '16–18 months'),
    (name: 'IPV, booster 1', window: '16–18 months'),
  ];
}

/// S8. Growth on the WHO charts as z-scores, and vaccines due on the schedule she chooses.
class ProGrowth extends StatefulWidget {
  const ProGrowth({super.key, this.iap = false, this.first = false});

  final bool iap;

  /// The child's first visit: one measurement, nothing recorded.
  final bool first;

  @override
  State<ProGrowth> createState() => _ProGrowthState();
}

class _ProGrowthState extends State<ProGrowth> {
  var _chart = GrowthChart.weight;
  late var _iap = widget.iap;
  var _after5Iap = true;
  final _given = <String>{};
  var _reminded = false;

  List<Measure> get _measures => widget.first ? [GrowthWords.measures.last] : GrowthWords.measures;

  ({List<double> minus2, List<double> median, List<double> plus2}) get _curves =>
      _chart == GrowthChart.weight ? WhoGirls.weight : WhoGirls.length;

  double _value(Measure m) => _chart == GrowthChart.weight ? m.kg : m.cm;
  String _unit(double v) => _chart == GrowthChart.weight ? '${v.toStringAsFixed(1)} kg' : '${v.toStringAsFixed(1)} cm';
  double _z(Measure m) => WhoGirls.z(_curves, m.months.toDouble(), _value(m));

  Future<void> _after5() => showPorcelainSheet<void>(
    context,
    title: 'After 5 years',
    builder: (context) => StatefulBuilder(
      builder: (context, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (iap, label) in [(false, GrowthWords.after5Who), (true, GrowthWords.after5Iap)]) ...[
            ChoiceCapsule(
              label: label,
              selected: _after5Iap == iap,
              onTap: () {
                set(() {});
                setState(() => _after5Iap = iap);
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ms = _measures;
    final last = ms.last;
    final due = _iap ? GrowthWords.iapDue : GrowthWords.nationalDue;
    return DetailScaffold(
      title: GrowthWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(GrowthWords.who, bold: true), Txt.label(GrowthWords.today, muted: true)],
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
                  for (final (k, label) in [
                    (GrowthChart.weight, GrowthWords.chartWeight),
                    (GrowthChart.length, GrowthWords.chartLength),
                  ])
                    PzChip(label, on: _chart == k, palette: p.palette, onTap: () => setState(() => _chart = k)),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(_unit(_value(last)), style: PorcelainText.display.copyWith(color: c.ink)),
                  KindPill(label: GrowthWords.z(_z(last)), palette: p.palette),
                ],
              ),
              Txt.caption(GrowthWords.standard),
              const SizedBox(height: 12),
              Semantics(
                label: [for (final m in ms) '${m.when}: ${_unit(_value(m))}, ${GrowthWords.z(_z(m))}'].join('. '),
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 220,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _GrowthPainter(
                          points: [for (final m in ms) (m.months.toDouble(), _value(m))],
                          curves: _curves,
                          ink: c.ink,
                          line: p.palette.deep,
                          hair: c.hairline,
                          curve: c.hairlineStrong,
                          muted: c.muted,
                          card: c.card,
                          text: MediaQuery.textScalerOf(context),
                          unit: _chart == GrowthChart.weight ? 'kg' : 'cm',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (ms.length == 1) ...[const SizedBox(height: 8), Txt.label(GrowthWords.firstLine, muted: true)],
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Txt.label(_after5Iap ? GrowthWords.after5 : 'After 5 years: WHO 2007 reference, your choice'),
                  TextLink(label: GrowthWords.change, onPressed: _after5),
                ],
              ),
            ],
          ),
        ),
        Section(
          GrowthWords.visits,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final m in ms.reversed.take(4))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Txt.sub(m.when, bold: true),
                        Text(_unit(_value(m)), style: PorcelainText.body.copyWith(color: c.ink)),
                        Txt.label(GrowthWords.z(_z(m)), muted: true),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Section(
          GrowthWords.vaccines,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (iap, label) in [(false, GrowthWords.national), (true, GrowthWords.iap)])
                      PzChip(label, on: _iap == iap, palette: p.palette, onTap: () => setState(() => _iap = iap)),
                  ],
                ),
                const SizedBox(height: 8),
                Txt.caption(_iap ? GrowthWords.iapSource : GrowthWords.nationalSource),
                const SizedBox(height: 8),
                if (!widget.first)
                  for (final v in due)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: CheckBead(_given.contains(v.name) ? Check.done : Check.waiting),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Txt.sub(v.name, bold: true),
                                Txt.label(
                                  '${v.window} · ${_given.contains(v.name) ? GrowthWords.given : GrowthWords.notRecorded}',
                                  muted: true,
                                ),
                                if (!_given.contains(v.name))
                                  TextLink(
                                    label: GrowthWords.markGiven,
                                    onPressed: () => setState(() => _given.add(v.name)),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 8),
                Txt.label(widget.first ? GrowthWords.firstRecorded : GrowthWords.recorded, muted: true),
                const SizedBox(height: 12),
                if (_reminded)
                  Semantics(
                    liveRegion: true,
                    child: TakenPill(label: widget.first ? GrowthWords.askedCard : GrowthWords.reminded),
                  )
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CapsuleButton(
                      label: widget.first ? GrowthWords.askCard : GrowthWords.remind,
                      onPressed: () => setState(() => _reminded = true),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Txt.label(GrowthWords.rule, muted: true),
      ],
    );
  }
}

class _GrowthPainter extends CustomPainter {
  _GrowthPainter({
    required this.points,
    required this.curves,
    required this.ink,
    required this.line,
    required this.hair,
    required this.curve,
    required this.muted,
    required this.card,
    required this.text,
    required this.unit,
  });

  final List<(double, double)> points;
  final ({List<double> minus2, List<double> median, List<double> plus2}) curves;
  final Color ink;
  final Color line;
  final Color hair;
  final Color curve;
  final Color muted;
  final Color card;
  final TextScaler text;
  final String unit;

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final lo = (curves.minus2.first / 5).floor() * 5.0;
    final hi = (curves.plus2.last / 5).ceil() * 5.0;
    final step = unit == 'kg' ? 5.0 : 10.0;
    final left = _label('${hi.toInt()}').width + 10;
    final right = _label('+2').width + 10;
    final bottom = _label('24 mo').height + 6;
    final chart = Rect.fromLTRB(left, 8, size.width - right, size.height - bottom);
    double x(double months) => chart.left + chart.width * months / 24;
    double y(double v) => chart.bottom - chart.height * (v - lo) / (hi - lo);
    final grid = Paint()
      ..color = hair
      ..strokeWidth = 1;
    for (var v = (lo / step).ceil() * step; v <= hi; v += step) {
      canvas.drawLine(Offset(chart.left, y(v)), Offset(chart.right, y(v)), grid);
      final t = _label('${v.toInt()}');
      t.paint(canvas, Offset(chart.left - t.width - 6, y(v) - t.height / 2));
    }
    for (final m in [0, 6, 12, 18, 24]) {
      final t = _label(m == 24 ? '24 mo' : '$m');
      t.paint(canvas, Offset((x(m.toDouble()) - t.width / 2).clamp(0, size.width - t.width), chart.bottom + 6));
    }
    // the WHO curves, as hairlines, labelled at their ends
    for (final (c, label) in [(curves.minus2, '−2'), (curves.median, '0'), (curves.plus2, '+2')]) {
      final path = Path()..moveTo(x(0), y(c.first));
      for (var m = 1.0; m <= 24; m += 1) {
        path.lineTo(x(m), y(WhoGirls.at(c, m)));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = curve
          ..style = PaintingStyle.stroke
          ..strokeWidth = label == '0' ? 1.6 : 1.1,
      );
      final t = _label(label);
      t.paint(canvas, Offset(chart.right + 6, y(c.last) - t.height / 2));
    }
    if (points.length > 1) {
      final path = Path()..moveTo(x(points.first.$1), y(points.first.$2));
      for (final pt in points.skip(1)) {
        path.lineTo(x(pt.$1), y(pt.$2));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round,
      );
    }
    for (final pt in points) {
      final o = Offset(x(pt.$1), y(pt.$2));
      canvas.drawCircle(o, 4.5, Paint()..color = card);
      canvas.drawCircle(o, 3.5, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_GrowthPainter old) =>
      old.points != points || old.curves != curves || old.ink != ink || old.line != line || old.text != text;
}

// ----------------------------------------------------------------------------------------------------------------- S9

typedef PlanStop = ({int week, String what, Check state, String line});

abstract final class PregWords {
  static const title = 'Pregnancy line';
  static const who = 'Sneha Desai, 28';
  static const week = '26 weeks today';
  static const dating = 'From your dating scan on 4 Aug · due date 16 March';
  static const plan = 'Your plan, set 18 Aug';
  static const key = 'One bead a week. Bigger beads are stops on your plan: done in ink, to come as rings.';
  static const missed = 'Missed';
  static const remind = 'Remind';
  static const book = 'Book';
  static const reminded = 'Reminder sent to Sneha at 10:42.';
  static const offered = 'Offered Sneha Thursday 11:10, a free token. She chooses.';
  static const law =
      'Under the PCPNDT Act no tool here records or shows the baby’s sex. There is no field for it, on any scan.';
  static const rule = 'Every stop is from your plan; results as filed. Nothing here says what a result means.';
  static const stops = <PlanStop>[
    (week: 8, what: 'Dating scan', state: Check.done, line: '4 Aug · CIMS imaging · your due date set'),
    (week: 10, what: 'First visit, booking bloods', state: Check.done, line: '18 Aug · bloods filed 19 Aug'),
    (week: 12, what: 'NT scan', state: Check.done, line: '1 Sept · report filed'),
    (week: 16, what: 'Visit', state: Check.done, line: '29 Sept'),
    (week: 20, what: 'Anomaly scan', state: Check.done, line: '27 Oct · report filed'),
    (week: 24, what: 'Visit', state: Check.missing, line: 'Was 24 Nov. Reminded 25 Nov and 1 Dec; not booked yet.'),
    (week: 26, what: 'Glucose test', state: Check.waiting, line: 'Ordered by you · window 24–28 weeks, to 22 Dec'),
    (week: 28, what: 'Visit', state: Check.waiting, line: '22 Dec'),
    (week: 32, what: 'Growth scan', state: Check.waiting, line: '19 Jan'),
    (week: 36, what: 'Visit', state: Check.waiting, line: '16 Feb'),
  ];
}

/// S9. The pregnancy line from her plan: forty week beads, every stop at its week, a missed visit flagged.
class ProPregnancy extends StatefulWidget {
  const ProPregnancy({super.key});

  @override
  State<ProPregnancy> createState() => _ProPregnancyState();
}

class _ProPregnancyState extends State<ProPregnancy> {
  var _done = '';

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final missed = PregWords.stops.where((s) => s.state == Check.missing);
    return DetailScaffold(
      title: PregWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(PregWords.who, bold: true),
          Text(PregWords.week, style: PorcelainText.display.copyWith(color: c.ink)),
          Txt.caption(PregWords.dating),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label:
                    'Week 26 of 40. ${[for (final st in PregWords.stops) 'Week ${st.week}: ${st.what}, ${st.state.name}'].join('. ')}',
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 120,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _BeadsPainter(
                          now: 26,
                          stops: {for (final st in PregWords.stops) st.week: st.state},
                          ink: c.ink,
                          ring: c.hairlineStrong,
                          past: c.muted,
                          warn: c.warning,
                          warnDeep: c.warningDeep,
                          brand: c.brand,
                          card: c.card,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Txt.caption(PregWords.key),
            ],
          ),
        ),
        for (final m in missed)
          Container(
            padding: const EdgeInsets.all(PorcelainSpace.s4),
            decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.label('${PregWords.missed} · week ${m.week}', color: c.warningDeep, bold: true),
                const SizedBox(height: 2),
                Txt.sub(m.what, bold: true),
                Text(m.line, style: PorcelainText.body.copyWith(color: c.ink)),
                const SizedBox(height: 10),
                if (_done.isNotEmpty)
                  Semantics(liveRegion: true, child: TakenPill(label: _done))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(
                        label: PregWords.remind,
                        onPressed: () => setState(() => _done = PregWords.reminded),
                      ),
                      CapsuleButton(
                        label: PregWords.book,
                        tone: CapsuleTone.white,
                        onPressed: () => setState(() => _done = PregWords.offered),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        Section(
          PregWords.plan,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final st in PregWords.stops)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: const EdgeInsets.only(top: 4), child: CheckBead(st.state)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Txt.sub('Week ${st.week} · ${st.what}', bold: true),
                              Text(
                                st.line,
                                style: PorcelainText.body.copyWith(
                                  color: st.state == Check.missing ? c.warningDeep : c.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(PorcelainSpace.s4),
          decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RisoIcon(RisoGlyph.lock, size: 22, color: c.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Text(PregWords.law, style: PorcelainText.body.copyWith(color: c.ink)),
              ),
            ],
          ),
        ),
        Txt.label(PregWords.rule, muted: true),
      ],
    );
  }
}

/// Forty week beads in two rows of twenty: past small and muted, today the Now dot, stops on the plan bigger in their
/// state (done ink, to come a ring, missed `warning`).
class _BeadsPainter extends CustomPainter {
  _BeadsPainter({
    required this.now,
    required this.stops,
    required this.ink,
    required this.ring,
    required this.past,
    required this.warn,
    required this.warnDeep,
    required this.brand,
    required this.card,
    required this.text,
  });

  final TextScaler text;
  final int now;
  final Map<int, Check> stops;
  final Color ink;
  final Color ring;
  final Color past;
  final Color warn;
  final Color warnDeep;
  final Color brand;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / 20;
    final labelH = _label('40').height;
    final rowH = (size.height - 2 * labelH) / 2;
    for (var w = 1; w <= 40; w++) {
      final row = (w - 1) ~/ 20;
      final o = Offset(gap * ((w - 1) % 20 + .5), row * (rowH + labelH) + rowH / 2);
      final stop = stops[w];
      final r = stop == null ? math.min(gap * .2, 3.5) : math.min(gap * .4, 8.0);
      if (w == now) {
        canvas.drawCircle(o, math.max(r, 6) + 5, Paint()..color = brand.withValues(alpha: .18));
        canvas.drawCircle(o, math.max(r, 6), Paint()..color = brand);
      } else {
        switch (stop) {
          case Check.done:
            canvas.drawCircle(o, r, Paint()..color = ink);
          case Check.missing:
            canvas.drawCircle(o, r, Paint()..color = warn);
            canvas.drawCircle(
              o,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = warnDeep,
            );
          case Check.waiting:
            canvas.drawCircle(o, r, Paint()..color = card);
            canvas.drawCircle(
              o,
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = ring,
            );
          case null:
            canvas.drawCircle(o, r, Paint()..color = w < now ? past : ring);
        }
      }
      if (w % 10 == 0 || w == 1 || w == 21) {
        final t = _label('$w');
        t.paint(canvas, Offset((o.dx - t.width / 2).clamp(0, size.width - t.width), o.dy + rowH / 2 - 2));
      }
    }
  }

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: past, fontSize: text.scale(12).clamp(12, 15)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_BeadsPainter old) => old.now != now || old.ink != ink || old.brand != brand || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S10

typedef SharedMed = ({String name, String salt, String strength, String how, String by, String when});

abstract final class GeriWords {
  static const title = 'Every medicine';
  static const who = 'Hiralal Shah, 78';
  static String count(int meds, int doctors) => '$meds medicines from $doctors doctors';
  static const read = 'Brought together from 4 prescriptions shared with you, the last on 1 Dec, and his own list.';
  static const twice = 'Same salt twice';
  static String twiceLine(String salt) =>
      '${salt[0].toUpperCase()}${salt.substring(1)}, written by two doctors. Matched by the salt’s name.';
  static const write = 'Write to Dr Vikram Iyer';
  static const checked = 'I’ve checked it';
  static const sent = 'Sent to Dr Vikram Iyer’s inbox at 10:42. You’ll see his reply here.';
  static const kept = 'Checked by you at 10:42. Both stay on the list as written.';
  static const draft =
      'Dr Iyer, Hiralal Shah (78) has pantoprazole 40 mg from Dr Anjali Mehta (2 Oct) and Pantop 40 from you '
      '(17 Nov). Could we talk about it before his next visit? Dr Suresh Nair';
  static const list = 'As written, by time of day';
  static const none = 'No salt appears twice.';
  static const interactionsTitle = 'Interactions switch on soon';
  static const interactionsLine =
      'They need a licensed drug database. Until then nothing here is checked for interactions; this list is not a '
      'safety check.';
  static const rule =
      'Copied from each signed prescription and his own list, as written. Nothing here says to start, stop or change a '
      'medicine.';
  static const meds = <SharedMed>[
    (
      name: 'Amlodipine 5 mg',
      salt: 'amlodipine',
      strength: '5 mg',
      how: '1–0–0 · after breakfast',
      by: 'Dr Anjali Mehta',
      when: '2 Oct',
    ),
    (
      name: 'Pantoprazole 40 mg',
      salt: 'pantoprazole',
      strength: '40 mg',
      how: '1–0–0 · before breakfast',
      by: 'Dr Anjali Mehta',
      when: '2 Oct',
    ),
    (
      name: 'Pantop 40',
      salt: 'pantoprazole',
      strength: '40 mg',
      how: '1–0–0 · before breakfast, 4 weeks',
      by: 'Dr Vikram Iyer',
      when: '17 Nov',
    ),
    (
      name: 'Calcium with vitamin D3',
      salt: 'calcium carbonate, cholecalciferol',
      strength: '500 mg, 250 IU',
      how: '0–1–0 · after lunch',
      by: 'Dr Vikram Iyer',
      when: '17 Nov',
    ),
    (
      name: 'Cetirizine 10 mg',
      salt: 'cetirizine',
      strength: '10 mg',
      how: '0–0–1 · 5 days, to 6 Dec',
      by: 'Dr Rahul Desai',
      when: '1 Dec',
    ),
    (
      name: 'Paracetamol 650 mg',
      salt: 'paracetamol',
      strength: '650 mg',
      how: 'When needed · at most 3 a day, as his doctor told him',
      by: 'His own list',
      when: '20 Nov',
    ),
  ];

  /// Salts written more than once, matched by the salt's name only (no database, no families).
  static Map<String, List<SharedMed>> twiceOver(List<SharedMed> meds) {
    final by = <String, List<SharedMed>>{};
    for (final m in meds) {
      for (final salt in m.salt.split(',').map((s) => s.trim().toLowerCase())) {
        (by[salt] ??= []).add(m);
      }
    }
    return {
      for (final e in by.entries)
        if (e.value.length > 1) e.key: e.value,
    };
  }
}

/// S10. Every medicine from every doctor in one list; the same salt twice flagged; interactions wait for a database.
class ProAllMeds extends StatefulWidget {
  const ProAllMeds({super.key, this.one = false});

  /// The second pantoprazole was never written: no salt twice.
  final bool one;

  @override
  State<ProAllMeds> createState() => _ProAllMedsState();
}

class _ProAllMedsState extends State<ProAllMeds> {
  var _done = '';
  var _writing = false;

  List<SharedMed> get _meds => widget.one
      ? [
          for (final m in GeriWords.meds)
            if (m.name != 'Pantop 40') m,
        ]
      : GeriWords.meds;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final meds = _meds;
    final twice = GeriWords.twiceOver(meds);
    final doctors = {
      for (final m in meds)
        if (m.by.startsWith('Dr ')) m.by,
    }.length;
    return DetailScaffold(
      title: GeriWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(GeriWords.who, bold: true),
          Text(GeriWords.count(meds.length, doctors), style: PorcelainText.headline.copyWith(color: c.ink)),
          const SizedBox(height: 4),
          Txt.label(GeriWords.read, muted: true),
        ],
      ),
      sections: [
        for (final MapEntry(key: salt, value: pair) in twice.entries)
          Container(
            padding: const EdgeInsets.all(PorcelainSpace.s4),
            decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(GeriWords.twice, color: c.warningDeep, bold: true),
                const SizedBox(height: 2),
                Text(GeriWords.twiceLine(salt), style: PorcelainText.body.copyWith(color: c.ink)),
                const SizedBox(height: 8),
                for (final m in pair)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Txt.sub(m.name, bold: true), Txt.label('${m.how} · ${m.by}, ${m.when}')],
                    ),
                  ),
                const SizedBox(height: 10),
                if (_writing)
                  ProEditField(
                    text: GeriWords.draft,
                    label: 'Send',
                    lines: 5,
                    onSave: (_) => setState(() {
                      _writing = false;
                      _done = GeriWords.sent;
                    }),
                  )
                else if (_done.isNotEmpty)
                  Semantics(liveRegion: true, child: TakenPill(label: _done))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      CapsuleButton(label: GeriWords.write, onPressed: () => setState(() => _writing = true)),
                      CapsuleButton(
                        label: GeriWords.checked,
                        tone: CapsuleTone.white,
                        onPressed: () => setState(() => _done = GeriWords.kept),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        if (twice.isEmpty)
          PorcelainCard(
            child: Row(
              children: [
                const CheckBead(Check.done),
                const SizedBox(width: 12),
                Expanded(child: Txt.sub(GeriWords.none, bold: true)),
              ],
            ),
          ),
        Section(
          GeriWords.list,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, m) in meds.indexed) ...[
                  if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: c.hairline),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: CheckBead(
                          m.salt.split(',').any((s) => twice.containsKey(s.trim().toLowerCase()))
                              ? Check.missing
                              : Check.done,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Txt.sub(m.name, bold: true),
                            Txt.label('${m.salt} · ${m.strength}', muted: true),
                            Text(m.how, style: PorcelainText.body.copyWith(color: c.ink)),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: KindPill(label: '${m.by} · ${m.when}', palette: p.palette),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SoonCard(title: GeriWords.interactionsTitle, line: GeriWords.interactionsLine),
        Txt.label(GeriWords.rule, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S11

typedef GlucoseRange = ({int low, int high});

typedef HourBand = ({double p5, double p25, double p50, double p75, double p95});

abstract final class GlucoseWords {
  static const title = '14-day profile';
  static const who = 'Mohan Lal, 52';
  static String source(int days) =>
      days >= 14 ? 'From his sensor through Health Connect, 25 Nov to 8 Dec' : 'From his sensor, $days days to 8 Dec';
  static const method =
      'Each hour of the day across the days: the median (line), the 25th to 75th percentile (band), the 5th and 95th '
      '(hairlines). From the international consensus on sensor metrics (2019).';
  static String inRange(GlucoseRange r) => 'of readings in ${r.low}–${r.high} mg/dL, the range you set on 2 Dec';
  static String belowAbove(GlucoseRange r, int below, int above) =>
      'Below ${r.low}: $below% · Above ${r.high}: $above%';
  static const noRange = 'Time in range shows once you set his range. We never set one.';
  static const setRange = 'Set his range';
  static const changeRange = 'Change his range';
  static const low = 'Low end, mg/dL';
  static const high = 'High end, mg/dL';
  static const save = 'Save range';
  static const wrong = 'Use whole numbers from 40 to 400, the low end below the high.';
  static String coverage(int pct) => 'Readings cover $pct% of 14 days (one every 15 minutes when the sensor is on).';
  static const block = 'The shaded block is your range.';
  static String few(int days) =>
      'Only $days days of readings. The consensus asks for at least 70% of 14 days before reading a profile.';
  static const rule = 'Numbers from his readings. Nothing here says what they mean; the range is yours.';

  /// The p-th percentile of [xs] (0–100), linear between the closest ranks.
  static double percentile(List<double> xs, double p) {
    final s = [...xs]..sort();
    if (s.isEmpty) return double.nan;
    final i = (s.length - 1) * p / 100;
    final lo = i.floor();
    final hi = i.ceil();
    return s[lo] + (s[hi] - s[lo]) * (i - lo);
  }

  /// Sample sensor readings: one every 15 minutes for [days] days, deterministic.
  static List<({int hour, double mg})> readings(int days) {
    var seed = 20261208;
    double noise() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff - .5;
    }

    double around(double h, double at, double width) => math.exp(-math.pow((h - at) / width, 2));
    final out = <({int hour, double mg})>[];
    for (var d = 0; d < days; d++) {
      final dayShift = noise() * 44;
      for (var q = 0; q < 96; q++) {
        // the sensor was off one night (day 4, 2:00 to 9:00): a real gap, counted in the coverage
        if (d == 3 && q >= 8 && q < 36) continue;
        final h = q / 4;
        final mg =
            108 +
            dayShift +
            18 * around(h, 6.5, 1.6) +
            70 * around(h, 9.5, 1.3) +
            62 * around(h, 14.5, 1.4) +
            78 * around(h, 21.5, 1.5) +
            noise() * 74;
        out.add((hour: h.floor(), mg: mg.clamp(48, 330).toDouble()));
      }
    }
    return out;
  }

  static List<HourBand> bands(List<({int hour, double mg})> rs) => [
    for (var h = 0; h < 24; h++)
      () {
        final xs = [
          for (final r in rs)
            if (r.hour == h) r.mg,
        ];
        return (
          p5: percentile(xs, 5),
          p25: percentile(xs, 25),
          p50: percentile(xs, 50),
          p75: percentile(xs, 75),
          p95: percentile(xs, 95),
        );
      }(),
  ];

  /// Percent of readings below, in and above [r], whole numbers adding to 100.
  static ({int below, int inside, int above}) split(List<({int hour, double mg})> rs, GlucoseRange r) {
    final below = rs.where((x) => x.mg < r.low).length;
    final above = rs.where((x) => x.mg > r.high).length;
    final b = (100 * below / rs.length).round();
    final a = (100 * above / rs.length).round();
    return (below: b, inside: 100 - b - a, above: a);
  }
}

/// S11. Fourteen days of sensor glucose as one standard day, and time in the range she set.
class ProGlucose extends StatefulWidget {
  const ProGlucose({super.key, this.range = const (low: 70, high: 180), this.days = 14});

  /// The range she set, or none yet.
  final GlucoseRange? range;
  final int days;

  @override
  State<ProGlucose> createState() => _ProGlucoseState();
}

class _ProGlucoseState extends State<ProGlucose> {
  late GlucoseRange? _range = widget.range;
  late final _readings = GlucoseWords.readings(widget.days);
  late final _bands = GlucoseWords.bands(_readings);

  Future<void> _setRange() => showPorcelainSheet<void>(
    context,
    title: _range == null ? GlucoseWords.setRange : GlucoseWords.changeRange,
    builder: (context) => _RangeSheet(range: _range, onSave: (r) => setState(() => _range = r)),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final r = _range;
    final split = r == null ? null : GlucoseWords.split(_readings, r);
    final coverage = (100 * _readings.length / (14 * 96)).round().clamp(0, 100);
    return DetailScaffold(
      title: GlucoseWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(GlucoseWords.who, bold: true), Txt.label(GlucoseWords.source(widget.days), muted: true)],
      ),
      sections: [
        if (widget.days < 10)
          Container(
            padding: const EdgeInsets.all(PorcelainSpace.s4),
            decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Text(GlucoseWords.few(widget.days), style: PorcelainText.body.copyWith(color: c.ink)),
          ),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (split != null && r != null) ...[
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text('${split.inside}%', style: PorcelainText.display.copyWith(color: c.ink)),
                    Padding(padding: const EdgeInsets.only(bottom: 6), child: Txt.sub('time in range', bold: true)),
                  ],
                ),
                Txt.label(GlucoseWords.inRange(r), muted: true),
                const SizedBox(height: 2),
                Txt.label(GlucoseWords.belowAbove(r, split.below, split.above)),
              ] else ...[
                Txt.sub(GlucoseWords.noRange, bold: true),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(
                  label: r == null ? GlucoseWords.setRange : GlucoseWords.changeRange,
                  tone: r == null ? CapsuleTone.ink : CapsuleTone.white,
                  onPressed: _setRange,
                ),
              ),
            ],
          ),
        ),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: [
                  for (final h in [0, 6, 9, 12, 15, 18, 21])
                    '$h:00, median ${_bands[h].p50.round()} mg/dL, middle half ${_bands[h].p25.round()} to '
                        '${_bands[h].p75.round()}',
                ].join('. '),
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 240,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _ProfilePainter(
                          bands: _bands,
                          range: r,
                          ink: c.ink,
                          band: p.palette.deep.withValues(alpha: .2),
                          hair: c.hairline,
                          edge: c.hairlineStrong,
                          target: c.stack1,
                          muted: c.muted,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Txt.caption(r == null ? GlucoseWords.method : '${GlucoseWords.method} ${GlucoseWords.block}'),
              const SizedBox(height: 4),
              Txt.caption(GlucoseWords.coverage(coverage)),
            ],
          ),
        ),
        Txt.label(GlucoseWords.rule, muted: true),
      ],
    );
  }
}

/// Her range, typed as two whole numbers; the controllers live and die with the sheet.
class _RangeSheet extends StatefulWidget {
  const _RangeSheet({required this.range, required this.onSave});

  final GlucoseRange? range;
  final ValueChanged<GlucoseRange> onSave;

  @override
  State<_RangeSheet> createState() => _RangeSheetState();
}

class _RangeSheetState extends State<_RangeSheet> {
  late final _lo = TextEditingController(text: widget.range == null ? '' : '${widget.range!.low}');
  late final _hi = TextEditingController(text: widget.range == null ? '' : '${widget.range!.high}');
  var _wrong = false;

  @override
  void dispose() {
    _lo.dispose();
    _hi.dispose();
    super.dispose();
  }

  void _save() {
    final l = int.tryParse(_lo.text.trim());
    final h = int.tryParse(_hi.text.trim());
    if (l == null || h == null || l < 40 || h > 400 || l >= h) {
      setState(() => _wrong = true);
      return;
    }
    widget.onSave((low: l, high: h));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Txt.label(GlucoseWords.low),
      const SizedBox(height: 6),
      PzInput(hint: '', controller: _lo, keyboardType: TextInputType.number),
      const SizedBox(height: 12),
      Txt.label(GlucoseWords.high),
      const SizedBox(height: 6),
      PzInput(hint: '', controller: _hi, keyboardType: TextInputType.number),
      if (_wrong) ...[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Txt.label(GlucoseWords.wrong, color: Porcelain.of(context).colors.warningDeep, bold: true),
        ),
      ],
      const SizedBox(height: 16),
      CapsuleButton(label: GlucoseWords.save, onPressed: _save),
    ],
  );
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.bands,
    required this.range,
    required this.ink,
    required this.band,
    required this.hair,
    required this.edge,
    required this.target,
    required this.muted,
    required this.text,
  });

  final List<HourBand> bands;
  final GlucoseRange? range;
  final Color ink;
  final Color band;
  final Color hair;
  final Color edge;
  final Color target;
  final Color muted;
  final TextScaler text;

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const lo = 40.0;
    const hi = 320.0;
    final left = _label('320').width + 8;
    final bottom = _label('24').height + 6;
    final chart = Rect.fromLTRB(left, 6, size.width - 4, size.height - bottom);
    double x(double h) => chart.left + chart.width * h / 24;
    double y(double v) => chart.bottom - chart.height * (v.clamp(lo, hi) - lo) / (hi - lo);
    if (range case final r?) {
      canvas.drawRect(
        Rect.fromLTRB(chart.left, y(r.high.toDouble()), chart.right, y(r.low.toDouble())),
        Paint()..color = target,
      );
    }
    final grid = Paint()
      ..color = hair
      ..strokeWidth = 1;
    for (final v in [40, 120, 200, 280]) {
      canvas.drawLine(Offset(chart.left, y(v.toDouble())), Offset(chart.right, y(v.toDouble())), grid);
      final t = _label('$v');
      t.paint(canvas, Offset(chart.left - t.width - 6, y(v.toDouble()) - t.height / 2));
    }
    for (final h in [0, 6, 12, 18, 24]) {
      final t = _label(h == 24 ? '24:00' : '$h');
      t.paint(canvas, Offset((x(h.toDouble()) - t.width / 2).clamp(0, size.width - t.width), chart.bottom + 6));
    }
    List<Offset> at(double Function(HourBand b) f) => [
      Offset(x(0), y(f(bands.first))),
      for (var h = 0; h < 24; h++) Offset(x(h + .5), y(f(bands[h]))),
      Offset(x(24), y(f(bands.last))),
    ];
    Path smooth(List<Offset> pts, {Path? into}) {
      final path = into ?? (Path()..moveTo(pts.first.dx, pts.first.dy));
      if (into != null) path.lineTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        final a = pts[i - 1];
        final b = pts[i];
        final mx = (a.dx + b.dx) / 2;
        path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      }
      return path;
    }

    final top = at((b) => b.p75);
    final under = at((b) => b.p25).reversed.toList();
    final bandPath = smooth(under, into: smooth(top))..close();
    canvas.drawPath(bandPath, Paint()..color = band);
    for (final f in [(HourBand b) => b.p5, (HourBand b) => b.p95]) {
      canvas.drawPath(
        smooth(at(f)),
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
    }
    canvas.drawPath(
      smooth(at((b) => b.p50)),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ProfilePainter old) =>
      old.range != range || old.ink != ink || old.band != band || old.text != text || old.bands != bands;
}

// ---------------------------------------------------------------------------------------------------------------- S12

/// One measure's reference at this person's age, height and sex: the LMS values from the chosen GLI equation.
typedef Lms = ({double l, double m, double s});

typedef SpiroMeasure = ({String name, String unit, double before, double after, Lms global, Lms gli2012});

abstract final class SpiroWords {
  static const title = 'Breathing test';
  static const who = 'Rajesh Iyer, 55 · male · 172 cm, as entered at the test';
  static const imported = 'Imported from the spirometer’s export, 8 Dec, 10:20 · best of 3 blows, as it chose';
  static const global = 'GLI Global';
  static const gli2012 = 'GLI-2012';
  static const globalSource = 'GLI Global (2022): race-neutral equations, by age, height and sex.';
  static const gli2012Source =
      'GLI-2012: by age, height, sex and group. It has no equation for Indian people; its “Other” group is used.';
  static const before = 'Before';
  static const after = 'After';
  static const when = 'Before and 15 minutes after the bronchodilator, as the spirometer recorded.';
  static String predicted(String v) => 'predicted $v';
  static String pct(int v) => '$v% predicted';
  static String z(double v) => 'z ${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(2)}';
  static String change(String unit, double d, double pct) => unit == 'L'
      ? '${d >= 0 ? '+' : '−'}${(d.abs() * 1000).round()} mL (${d >= 0 ? '+' : '−'}${pct.abs().toStringAsFixed(0)}%) after'
      : '${d >= 0 ? '+' : '−'}${d.abs().toStringAsFixed(2)} after';
  static const method =
      'Percent predicted: measured ÷ predicted. z-score: ((measured ÷ M)^L − 1) ÷ (L × S), the LMS method the GLI '
      'equations use. The ruler runs from z −4 to +2; the line is 0.';
  static const rule = 'Values as the spirometer measured them. What they mean is your call; nothing here says.';
  static const measures = <SpiroMeasure>[
    (
      name: 'FEV1',
      unit: 'L',
      before: 2.41,
      after: 2.63,
      global: (l: 1.15, m: 3.18, s: .118),
      gli2012: (l: 1.22, m: 3.30, s: .115),
    ),
    (
      name: 'FVC',
      unit: 'L',
      before: 3.88,
      after: 3.96,
      global: (l: .95, m: 4.08, s: .112),
      gli2012: (l: .93, m: 4.22, s: .110),
    ),
    (
      name: 'FEV1/FVC',
      unit: '',
      before: .62,
      after: .66,
      global: (l: 6.0, m: .78, s: .076),
      gli2012: (l: 6.3, m: .78, s: .075),
    ),
  ];

  static double zScore(double x, Lms r) => (math.pow(x / r.m, r.l) - 1) / (r.l * r.s);
  static int percent(double x, Lms r) => (100 * x / r.m).round();
  static String value(double v, String unit) => unit == 'L' ? '${v.toStringAsFixed(2)} L' : v.toStringAsFixed(2);
}

/// S12. A breathing test against the GLI equations she chooses: percent predicted and z-scores, no words.
class ProSpiro extends StatefulWidget {
  const ProSpiro({super.key, this.global = true});

  final bool global;

  @override
  State<ProSpiro> createState() => _ProSpiroState();
}

class _ProSpiroState extends State<ProSpiro> {
  late var _global = widget.global;
  var _after = false;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return DetailScaffold(
      title: SpiroWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Txt.sub(SpiroWords.who, bold: true), Txt.label(SpiroWords.imported, muted: true)],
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
                  for (final (g, label) in [(true, SpiroWords.global), (false, SpiroWords.gli2012)])
                    PzChip(label, on: _global == g, palette: p.palette, onTap: () => setState(() => _global = g)),
                ],
              ),
              const SizedBox(height: 8),
              Txt.caption(_global ? SpiroWords.globalSource : SpiroWords.gli2012Source),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (a, label) in [(false, SpiroWords.before), (true, SpiroWords.after)])
                    ChoiceCapsule(
                      label: label,
                      selected: _after == a,
                      expand: false,
                      onTap: () => setState(() => _after = a),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Txt.caption(SpiroWords.when),
            ],
          ),
        ),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, m) in SpiroWords.measures.indexed) ...[
                if (i > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 14), color: c.hairline),
                _SpiroRow(measure: m, global: _global, after: _after),
              ],
            ],
          ),
        ),
        Txt.caption(SpiroWords.method),
        Txt.label(SpiroWords.rule, muted: true),
      ],
    );
  }
}

class _SpiroRow extends StatelessWidget {
  const _SpiroRow({required this.measure, required this.global, required this.after});

  final SpiroMeasure measure;
  final bool global;
  final bool after;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final m = measure;
    final ref = global ? m.global : m.gli2012;
    final x = after ? m.after : m.before;
    final z = SpiroWords.zScore(x, ref);
    final d = m.after - m.before;
    return Semantics(
      label:
          '${m.name}: ${SpiroWords.value(x, m.unit)}, ${SpiroWords.pct(SpiroWords.percent(x, ref))}, ${SpiroWords.z(z)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Txt.sub(m.name, bold: true),
                Text(SpiroWords.value(x, m.unit), style: PorcelainText.headline.copyWith(color: c.ink)),
              ],
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                KindPill(label: SpiroWords.z(z), palette: p.palette),
                Txt.label(SpiroWords.pct(SpiroWords.percent(x, ref)), bold: true),
                Txt.label(SpiroWords.predicted(SpiroWords.value(ref.m, m.unit)), muted: true),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 26 + MediaQuery.textScalerOf(context).scale(12).clamp(12, 16) * 1.5,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _ZRuler(
                    z: z,
                    ink: c.ink,
                    hair: c.hairlineStrong,
                    track: c.stack1,
                    muted: c.muted,
                    text: MediaQuery.textScalerOf(context),
                  ),
                ),
              ),
            ),
            if (after) ...[
              const SizedBox(height: 6),
              Txt.label(SpiroWords.change(m.unit, d, 100 * d / m.before), muted: true),
            ],
          ],
        ),
      ),
    );
  }
}

/// A z-score on a ruler from −4 to +2: the track, a tick at every whole z, the line at 0, the value as an ink dot.
class _ZRuler extends CustomPainter {
  _ZRuler({
    required this.z,
    required this.ink,
    required this.hair,
    required this.track,
    required this.muted,
    required this.text,
  });

  final double z;
  final Color ink;
  final Color hair;
  final Color track;
  final Color muted;
  final TextScaler text;

  @override
  void paint(Canvas canvas, Size size) {
    const lo = -4.0;
    const hi = 2.0;
    double x(double v) => 10 + (size.width - 20) * (v.clamp(lo, hi) - lo) / (hi - lo);
    const mid = 13.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(x(lo), mid - 4, x(hi), mid + 4), const Radius.circular(4)),
      Paint()..color = track,
    );
    for (var v = lo; v <= hi; v++) {
      canvas.drawLine(
        Offset(x(v), mid - (v == 0 ? 11 : 6)),
        Offset(x(v), mid + (v == 0 ? 11 : 6)),
        Paint()
          ..color = hair
          ..strokeWidth = v == 0 ? 1.6 : 1,
      );
      if (v.toInt().isEven) {
        final t = TextPainter(
          text: TextSpan(
            text: v == 0 ? '0' : '${v > 0 ? '+' : '−'}${v.abs().toInt()}',
            style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset((x(v) - t.width / 2).clamp(0, size.width - t.width), mid + 14));
      }
    }
    canvas.drawCircle(Offset(x(z), mid), 7, Paint()..color = track);
    canvas.drawCircle(Offset(x(z), mid), 5.5, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_ZRuler old) => old.z != z || old.ink != ink || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S13

typedef Susceptibility = ({String drug, String letter, String mic});

abstract final class CultureWords {
  static const title = 'Culture result';
  static const who = 'Leela Menon, 61 · Ward 4B, bed 12';
  static const sample = 'Urine, sent 7 Dec, 8:40 pm · CIMS microbiology';
  static const filed = 'Filed 8 Dec, 6:10 am, while you were away';
  static const growingLine = 'Still growing. 18 hours in; the lab reports at 48 hours or sooner.';
  static const organism = 'Escherichia coli';
  static const count = 'More than 100,000 CFU/mL, as printed';
  static const table = 'As the lab printed it';
  static const legend = 'S, I and R and the MICs are the lab’s, on CLSI 2025 breakpoints as it states.';
  static const rules = 'CIMS’s rules';
  static const ruleTag = 'CIMS rule · v3, 1 Nov';
  static const biogramTag = 'CIMS antibiogram · 2025';
  static const restricted =
      'Dr Anjali Mehta asked to start meropenem at 7:02 am. “Carbapenems are restricted: the ID team approves each '
      'start.”';
  static const approve = 'Approve the start';
  static const ask = 'Ask Dr Mehta';
  static const approved = 'Approved by you at 10:42, under CIMS’s rule. Dr Mehta was told.';
  static const asked = 'Sent to Dr Mehta at 10:42. The start waits for your yes.';
  static const draft =
      'Dr Mehta, about meropenem for Leela Menon (61), bed 12: can we talk before it starts? Dr Qureshi';
  static const onNow =
      '“When the lab prints R for a drug the patient is on, tell the treating doctor.” Ceftriaxone: on since 6 Dec; the '
      'lab printed R. Dr Mehta was told at 6:11 am.';
  static const biogram = '“Urine E. coli, 2025: nitrofurantoin S in 91% of 412 isolates; fosfomycin S in 94% of 388.”';
  static const noRules =
      'CIMS hasn’t entered its antibiotic rules yet, so nothing here is flagged. Only CIMS can add them, in ApneDoctors OS.';
  static const rule = 'Results as the lab printed them. Flags are CIMS’s own rules, word for word; we add none.';
  static const rows = <Susceptibility>[
    (drug: 'Ampicillin', letter: 'R', mic: '≥32'),
    (drug: 'Amoxicillin-clavulanate', letter: 'R', mic: '≥32'),
    (drug: 'Ceftriaxone', letter: 'R', mic: '≥64'),
    (drug: 'Ciprofloxacin', letter: 'R', mic: '≥4'),
    (drug: 'Piperacillin-tazobactam', letter: 'S', mic: '8'),
    (drug: 'Nitrofurantoin', letter: 'S', mic: '≤16'),
    (drug: 'Fosfomycin', letter: 'S', mic: '—'),
    (drug: 'Amikacin', letter: 'S', mic: '≤2'),
    (drug: 'Meropenem', letter: 'S', mic: '≤0.25'),
  ];
}

/// One antibiotic as the lab printed it: the name, the lab's letter in a ring, the MIC. At large text the name takes
/// its own line so it never breaks.
class _SusceptibilityRow extends StatelessWidget {
  const _SusceptibilityRow({required this.row});

  final Susceptibility row;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final scaler = MediaQuery.textScalerOf(context);
    final ring = math.max(30.0, scaler.scale(16) * 1.8);
    final stacked = scaler.scale(16) > 22;
    final letter = Container(
      width: ring,
      height: ring,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.hairlineStrong),
      ),
      child: Text(row.letter, style: PorcelainText.row.copyWith(color: c.ink, height: 1)),
    );
    final mic = Text(
      stacked ? 'MIC ${row.mic}' : row.mic,
      textAlign: TextAlign.end,
      style: PorcelainText.body.copyWith(color: c.muted),
    );
    final name = Text(row.drug, style: PorcelainText.body.copyWith(color: c.ink));
    return Semantics(
      label: '${row.drug}: ${row.letter}, MIC ${row.mic}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    name,
                    const SizedBox(height: 4),
                    Row(children: [letter, const SizedBox(width: 12), mic]),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: 8),
                    letter,
                    const SizedBox(width: 10),
                    SizedBox(width: 64, child: mic),
                  ],
                ),
        ),
      ),
    );
  }
}

/// S13. A culture as the lab printed it; flags only from the hospital's own rules, labelled as theirs.
class ProCulture extends StatefulWidget {
  const ProCulture({super.key, this.rules = true, this.growing = false});

  /// Whether CIMS has entered its rules in ApneDoctors OS.
  final bool rules;
  final bool growing;

  @override
  State<ProCulture> createState() => _ProCultureState();
}

class _ProCultureState extends State<ProCulture> {
  var _done = '';
  var _asking = false;

  Widget _flag(BuildContext context, String tag, String text, {List<Widget> then = const []}) {
    final p = Porcelain.of(context);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KindPill(label: tag, palette: p.palette),
          const SizedBox(height: 8),
          Text(text, style: PorcelainText.body.copyWith(color: p.colors.ink)),
          ...then,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: CultureWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(CultureWords.who, bold: true),
          Txt.label(CultureWords.sample, muted: true),
          if (!widget.growing) Txt.label(CultureWords.filed, muted: true),
        ],
      ),
      sections: [
        if (widget.growing)
          PorcelainCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(padding: EdgeInsets.only(top: 4), child: CheckBead(Check.waiting)),
                const SizedBox(width: 12),
                Expanded(child: Txt.sub(CultureWords.growingLine, bold: true)),
              ],
            ),
          )
        else ...[
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  CultureWords.organism,
                  style: PorcelainText.headline.copyWith(color: c.ink, fontStyle: FontStyle.italic),
                ),
                Txt.label(CultureWords.count, muted: true),
                const SizedBox(height: 14),
                Txt.label(CultureWords.table, bold: true),
                const SizedBox(height: 6),
                for (final r in CultureWords.rows) _SusceptibilityRow(row: r),
                const SizedBox(height: 8),
                Txt.caption(CultureWords.legend),
              ],
            ),
          ),
          Section(
            CultureWords.rules,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.rules)
                  SoonCard(title: 'Nothing flagged', line: CultureWords.noRules)
                else ...[
                  _flag(
                    context,
                    CultureWords.ruleTag,
                    CultureWords.restricted,
                    then: [
                      const SizedBox(height: 12),
                      if (_asking)
                        ProEditField(
                          text: CultureWords.draft,
                          label: 'Send',
                          lines: 4,
                          onSave: (_) => setState(() {
                            _asking = false;
                            _done = CultureWords.asked;
                          }),
                        )
                      else if (_done.isNotEmpty)
                        Semantics(liveRegion: true, child: TakenPill(label: _done))
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            CapsuleButton(
                              label: CultureWords.approve,
                              onPressed: () => setState(() => _done = CultureWords.approved),
                            ),
                            CapsuleButton(
                              label: CultureWords.ask,
                              tone: CapsuleTone.white,
                              onPressed: () => setState(() => _asking = true),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _flag(context, CultureWords.ruleTag, CultureWords.onNow),
                  const SizedBox(height: 12),
                  _flag(context, CultureWords.biogramTag, CultureWords.biogram),
                ],
              ],
            ),
          ),
        ],
        Txt.label(CultureWords.rule, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S14

enum JointMark { none, tender, swollen, both }

enum RaScale { esr, crp, cdai }

typedef RaPoint = ({String date, double value});

abstract final class RaWords {
  static const title = 'Joint count';
  static const who = 'Nirmala Joshi, 46';
  static const facing = 'Facing you: her right is on your left.';
  static const herRight = 'Her right';
  static const herLeft = 'Her left';
  static const hands = <String>['Her right hand', 'Her left hand'];
  static const mcp = 'Knuckles (MCP)';
  static const pip = 'Middle joints (PIP; the thumb’s IP)';
  static const fingers = ['1', '2', '3', '4', '5'];
  static const fingerKey = '1 is the thumb, 5 the little finger.';
  static const key = 'Tap a joint: tender (filled), swollen (ring), both, then clear.';
  static String counts(int t, int s) => '$t tender · $s swollen, of 28';
  static const esrLine = 'ESR 22 mm/h, lab, 7 Dec';
  static const crpLine = 'CRP 9 mg/L, lab, 7 Dec';
  static const herGlobal = 'Her global: 50 of 100, from her app this morning';
  static const yourGlobal = 'Your global, 0 to 10';
  static const save = 'Save today’s count';
  static const saved = 'Saved to Nirmala’s record at 10:42, with today’s scores.';
  static const rule = 'Scores from their published formulas. The bands are each scale’s own, labelled as theirs.';
  static const esr = 22.0; // mm/h
  static const crp = 9.0; // mg/L
  static const gh = 50.0; // her global, 0–100

  static String name(RaScale s) => switch (s) {
    RaScale.esr => 'DAS28-ESR',
    RaScale.crp => 'DAS28-CRP',
    RaScale.cdai => 'CDAI',
  };

  static String formula(RaScale s) => switch (s) {
    RaScale.esr => 'DAS28-ESR = 0.56√tender + 0.28√swollen + 0.70 ln(ESR) + 0.014 × her global (Prevoo, 1995).',
    RaScale.crp =>
      'DAS28-CRP = 0.56√tender + 0.28√swollen + 0.36 ln(CRP + 1) + 0.014 × her global + 0.96 (DAS28 authors, 2003).',
    RaScale.cdai => 'CDAI = tender + swollen + her global (0–10) + yours (0–10) (Aletaha and Smolen, 2005).',
  };

  /// The scale's own published bands, as (upper bound, name); the last has no bound.
  static List<(double, String)> bands(RaScale s) => s == RaScale.cdai
      ? const [(2.8, 'remission'), (10, 'low'), (22, 'moderate'), (double.infinity, 'high')]
      : const [(2.6, 'remission'), (3.2, 'low'), (5.1, 'moderate'), (double.infinity, 'high')];

  /// The scale's own published band for [v]: DAS28 remission below 2.6, low to 3.2, moderate to 5.1, high above;
  /// CDAI remission at 2.8 or less, low to 10, moderate to 22, high above.
  static String band(RaScale s, double v) {
    final (n, range) = s == RaScale.cdai
        ? (v <= 2.8
              ? ('remission', '2.8 or less')
              : v <= 10
              ? ('low', 'above 2.8 to 10')
              : v <= 22
              ? ('moderate', 'above 10 to 22')
              : ('high', 'above 22'))
        : (v < 2.6
              ? ('remission', 'below 2.6')
              : v <= 3.2
              ? ('low', '2.6 to 3.2')
              : v <= 5.1
              ? ('moderate', 'above 3.2 to 5.1')
              : ('high', 'above 5.1'));
    return '${name(s)}’s own band: $n, $range';
  }

  static double das28Esr(int t, int sw, double esr, double gh) =>
      .56 * math.sqrt(t) + .28 * math.sqrt(sw) + .70 * math.log(esr) + .014 * gh;
  static double das28Crp(int t, int sw, double crp, double gh) =>
      .56 * math.sqrt(t) + .28 * math.sqrt(sw) + .36 * math.log(crp + 1) + .014 * gh + .96;
  static double cdai(int t, int sw, double pt, double ev) => t + sw + pt + ev;

  static const history = <RaScale, List<RaPoint>>{
    RaScale.esr: [
      (date: '12 Aug', value: 5.62),
      (date: '2 Sept', value: 5.48),
      (date: '7 Oct', value: 5.10),
      (date: '4 Nov', value: 4.71),
    ],
    RaScale.crp: [
      (date: '12 Aug', value: 5.21),
      (date: '2 Sept', value: 5.02),
      (date: '7 Oct', value: 4.80),
      (date: '4 Nov', value: 4.42),
    ],
    RaScale.cdai: [
      (date: '12 Aug', value: 31),
      (date: '2 Sept', value: 28),
      (date: '7 Oct', value: 24),
      (date: '4 Nov', value: 19),
    ],
  };

  /// The big joints on the figure, as (name, x, y) in the figure's box (0–1), her right on the viewer's left.
  static const big = <(String, double, double)>[
    ('Right shoulder', .33, .2),
    ('Left shoulder', .67, .2),
    ('Right elbow', .24, .38),
    ('Left elbow', .76, .38),
    ('Right wrist', .18, .55),
    ('Left wrist', .82, .55),
    ('Right knee', .41, .78),
    ('Left knee', .59, .78),
  ];

  static List<String> all() => [
    for (final (n, _, _) in big) n,
    for (final side in ['Right', 'Left'])
      for (final kind in ['MCP', 'PIP'])
        for (final f in fingers) '$side $kind $f',
  ];

  static const today = <String, JointMark>{
    'Right wrist': JointMark.both,
    'Left wrist': JointMark.tender,
    'Right MCP 2': JointMark.both,
    'Right MCP 3': JointMark.both,
    'Left MCP 2': JointMark.both,
    'Right PIP 2': JointMark.tender,
    'Right PIP 3': JointMark.tender,
  };
}

/// S14. The 28-joint count on a body diagram; DAS28 and CDAI from their formulas, as a trend with the scales' bands.
class ProJointCount extends StatefulWidget {
  const ProJointCount({super.key, this.scale = RaScale.esr});

  final RaScale scale;

  @override
  State<ProJointCount> createState() => _ProJointCountState();
}

class _ProJointCountState extends State<ProJointCount> {
  final _marks = Map<String, JointMark>.of(RaWords.today);
  late var _scale = widget.scale;
  var _yours = 4;
  var _saved = false;

  int get _tender => _marks.values.where((m) => m == JointMark.tender || m == JointMark.both).length;
  int get _swollen => _marks.values.where((m) => m == JointMark.swollen || m == JointMark.both).length;

  double get _score => switch (_scale) {
    RaScale.esr => RaWords.das28Esr(_tender, _swollen, RaWords.esr, RaWords.gh),
    RaScale.crp => RaWords.das28Crp(_tender, _swollen, RaWords.crp, RaWords.gh),
    RaScale.cdai => RaWords.cdai(_tender, _swollen, RaWords.gh / 10, _yours.toDouble()),
  };

  String _fmt(double v) => _scale == RaScale.cdai ? v.toStringAsFixed(1) : v.toStringAsFixed(2);

  void _cycle(String joint) => setState(() {
    final m = _marks[joint] ?? JointMark.none;
    _marks[joint] = JointMark.values[(m.index + 1) % JointMark.values.length];
    _saved = false;
  });

  Widget _joint(String id, String label) {
    final m = _marks[id] ?? JointMark.none;
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: () => _cycle(id),
      semanticLabel:
          '$label: ${m == JointMark.both
              ? 'tender and swollen'
              : m.name == 'none'
              ? 'clear'
              : m.name}',
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: CustomPaint(
            size: const Size(26, 26),
            painter: _JointMarkPainter(mark: m, ink: c.ink, hair: c.hairlineStrong, card: c.card),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final score = _score;
    final points = [...RaWords.history[_scale]!, (date: 'Today', value: score)];
    return DetailScaffold(
      title: RaWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(RaWords.who, bold: true),
          Semantics(liveRegion: true, child: Txt.label(RaWords.counts(_tender, _swollen), bold: true)),
        ],
      ),
      sections: [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [Txt.caption(RaWords.herRight), const Spacer(), Txt.caption(RaWords.herLeft)]),
              AspectRatio(
                aspectRatio: .78,
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _FigurePainter(body: c.stack1)),
                        ),
                      ),
                      for (final (name, x, y) in RaWords.big)
                        Positioned(left: box.maxWidth * x - 22, top: box.maxHeight * y - 22, child: _joint(name, name)),
                    ],
                  ),
                ),
              ),
              Txt.caption(RaWords.facing),
              for (final (i, hand) in RaWords.hands.indexed) ...[
                const SizedBox(height: 16),
                Txt.sub(hand, bold: true),
                for (final kind in ['MCP', 'PIP']) ...[
                  const SizedBox(height: 4),
                  Txt.label(kind == 'MCP' ? RaWords.mcp : RaWords.pip, muted: true),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final f in RaWords.fingers)
                        Column(
                          children: [
                            _joint(
                              '${i == 0 ? 'Right' : 'Left'} $kind $f',
                              '${i == 0 ? 'Right' : 'Left'} $kind, finger $f',
                            ),
                            ExcludeSemantics(child: Txt.caption(f)),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 8),
              Txt.caption(RaWords.fingerKey),
              Txt.caption(RaWords.key),
            ],
          ),
        ),
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sc in RaScale.values)
                    PzChip(
                      RaWords.name(sc),
                      on: _scale == sc,
                      palette: p.palette,
                      onTap: () => setState(() => _scale = sc),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Semantics(
                liveRegion: true,
                child: Text(_fmt(score), style: PorcelainText.display.copyWith(color: c.ink)),
              ),
              Txt.label(RaWords.band(_scale, double.parse(_fmt(score))), bold: true),
              const SizedBox(height: 6),
              Txt.label(switch (_scale) {
                RaScale.esr => '${RaWords.counts(_tender, _swollen)} · ${RaWords.esrLine}',
                RaScale.crp => '${RaWords.counts(_tender, _swollen)} · ${RaWords.crpLine}',
                RaScale.cdai => RaWords.counts(_tender, _swollen),
              }, muted: true),
              Txt.label(RaWords.herGlobal, muted: true),
              if (_scale == RaScale.cdai) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: Txt.sub(RaWords.yourGlobal, bold: true)),
                    _Step(
                      value: _yours,
                      onChanged: (v) => setState(() {
                        _yours = v;
                        _saved = false;
                      }),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Semantics(
                label: [for (final pt in points) '${pt.date}: ${_fmt(pt.value)}'].join('. '),
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 190,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _BandTrendPainter(
                          points: points,
                          bands: RaWords.bands(_scale),
                          top: _scale == RaScale.cdai ? 40 : 8,
                          ink: c.ink,
                          line: p.palette.deep,
                          band: c.stack1,
                          muted: c.muted,
                          card: c.card,
                          text: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Txt.caption(RaWords.formula(_scale)),
              const SizedBox(height: 14),
              if (_saved)
                Semantics(liveRegion: true, child: TakenPill(label: RaWords.saved))
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(label: RaWords.save, onPressed: () => setState(() => _saved = true)),
                ),
            ],
          ),
        ),
        Txt.label(RaWords.rule, muted: true),
      ],
    );
  }
}

/// A whole number from 0 to 10 with − and +, one adjustable control for a screen reader.
class _Step extends StatelessWidget {
  const _Step({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget button(String label, String glyph, int to) => Pressable(
      onTap: to < 0 || to > 10 ? null : () => onChanged(to),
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
    return Semantics(
      value: '$value of 10',
      increasedValue: value < 10 ? '${value + 1} of 10' : null,
      decreasedValue: value > 0 ? '${value - 1} of 10' : null,
      onIncrease: value < 10 ? () => onChanged(value + 1) : null,
      onDecrease: value > 0 ? () => onChanged(value - 1) : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: button('Lower', '−', value - 1)),
          SizedBox(
            width: 44,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: PorcelainText.title.copyWith(color: c.ink),
            ),
          ),
          ExcludeSemantics(child: button('Raise', '+', value + 1)),
        ],
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({required this.body});

  final Color body;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final limb = Paint()
      ..color = body
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * .075;
    canvas.drawCircle(Offset(w * .5, h * .08), h * .062, Paint()..color = body);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(w * .35, h * .16, w * .65, h * .56), Radius.circular(w * .08)),
      Paint()..color = body,
    );
    for (final side in [-1.0, 1.0]) {
      double x(double v) => w * (.5 + side * (.5 - v));
      canvas.drawPath(
        Path()
          ..moveTo(x(.33), h * .2)
          ..lineTo(x(.24), h * .38)
          ..lineTo(x(.18), h * .55)
          ..lineTo(x(.16), h * .62),
        limb,
      );
      canvas.drawPath(
        Path()
          ..moveTo(x(.44), h * .55)
          ..lineTo(x(.41), h * .78)
          ..lineTo(x(.41), h * .97),
        limb,
      );
    }
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.body != body;
}

class _JointMarkPainter extends CustomPainter {
  _JointMarkPainter({required this.mark, required this.ink, required this.hair, required this.card});

  final JointMark mark;
  final Color ink;
  final Color hair;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(o, r - 1, Paint()..color = card);
    final swollen = mark == JointMark.swollen || mark == JointMark.both;
    final tender = mark == JointMark.tender || mark == JointMark.both;
    canvas.drawCircle(
      o,
      r - (swollen ? 2.5 : 4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = swollen ? 4 : 1.5
        ..color = swollen ? ink : hair,
    );
    if (tender) canvas.drawCircle(o, r * .38, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_JointMarkPainter old) => old.mark != mark || old.ink != ink;
}

/// A score over visits: the scale's own bands as alternating stack-1 strips named at their right, ink dots joined by
/// one indigo line, the first and last dates under it.
class _BandTrendPainter extends CustomPainter {
  _BandTrendPainter({
    required this.points,
    required this.bands,
    required this.top,
    required this.ink,
    required this.line,
    required this.band,
    required this.muted,
    required this.card,
    required this.text,
  });

  final List<RaPoint> points;
  final List<(double, String)> bands;
  final double top;
  final Color ink;
  final Color line;
  final Color band;
  final Color muted;
  final Color card;
  final TextScaler text;

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final names = [for (final (_, n) in bands) _label(n)];
    final right = names.map((t) => t.width).reduce(math.max) + 10;
    final bottom = _label('Today').height + 6;
    final chart = Rect.fromLTRB(4, 6, size.width - right, size.height - bottom);
    double y(double v) => chart.bottom - chart.height * v.clamp(0, top) / top;
    var lo = 0.0;
    for (final (i, (hi, _)) in bands.indexed) {
      final h = math.min(hi, top);
      final rect = Rect.fromLTRB(chart.left, y(h), chart.right, y(lo));
      if (i.isEven) canvas.drawRect(rect, Paint()..color = band);
      final t = names[i];
      t.paint(canvas, Offset(chart.right + 8, rect.center.dy - t.height / 2));
      lo = h;
    }
    double x(int i) => chart.left + 14 + (chart.width - 28) * i / math.max(points.length - 1, 1);
    final path = Path()..moveTo(x(0), y(points.first.value));
    for (var i = 1; i < points.length; i++) {
      path.lineTo(x(i), y(points[i].value));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < points.length; i++) {
      final o = Offset(x(i), y(points[i].value));
      canvas.drawCircle(o, 5, Paint()..color = card);
      canvas.drawCircle(o, 4, Paint()..color = ink);
    }
    for (final i in [0, points.length - 1]) {
      final t = _label(points[i].date);
      t.paint(canvas, Offset((x(i) - t.width / 2).clamp(0, size.width - t.width), chart.bottom + 6));
    }
  }

  @override
  bool shouldRepaint(_BandTrendPainter old) =>
      old.points != points || old.bands != bands || old.top != top || old.ink != ink || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S15

typedef Ecg = ({String kind, String from, String when, bool watch});

typedef BpReading = ({String when, int sys, int dia});

abstract final class HeartWords {
  static const title = 'Heart';
  static const who = 'Prakash Mehta, 63';
  static const ecgs = 'ECGs';
  static const pdf = 'The machine’s PDF, as it printed';
  static const watchLead = 'His watch, single lead, 30 seconds';
  static const open = 'Open the PDF';
  static const opens = 'The PDF opens in your phone’s viewer once his records are live.';
  static const noReading = 'We don’t read ECGs. What it shows is your call.';
  static const askWatch = 'Ask for his watch ECGs';
  static const askedWatch = 'Asked at 10:42. They come in only with his yes, through Apple Health.';
  static const notShared = 'His watch ECGs aren’t shared with you.';
  static const pressure = 'Home blood pressure';
  static const pressureFrom = 'As he typed them in his app, 25 Nov to 8 Dec';
  static String average(int n, int sys, int dia) => 'Average of $n readings: $sys/$dia mmHg (the mean of each number)';
  static const stent = 'The stent card';
  static const stentKind = 'Drug-eluting stent, everolimus';
  static const stentSize = '3.0 × 23 mm';
  static const stentWhere = 'LAD, as the procedure note says';
  static const stentDate = 'Placed 2 Dec 2026, CIMS cath lab';
  static const stentLot = 'Lot 24K1092 · GTIN 08717648200311';
  static const stentFrom = 'From the implant scan, 2 Dec';
  static const onId = 'On his medical ID since 2 Dec, with his yes. His lock screen shows it in an emergency.';
  static const rule = 'ECGs as the machines made them; pressures as he typed them. Nothing here reads them.';
  static const list = <Ecg>[
    (kind: '12-lead', from: 'CIMS ECG room', when: '2 Dec, 9:14 am', watch: false),
    (kind: 'Single lead', from: 'His watch, shared with his yes', when: '6 Dec, 11:52 pm', watch: true),
    (kind: '12-lead', from: 'Mehta Clinic', when: '14 Oct, 11:30 am', watch: false),
  ];
  static const readings = <BpReading>[
    (when: '25 Nov, am', sys: 142, dia: 88),
    (when: '26 Nov, am', sys: 138, dia: 86),
    (when: '27 Nov, pm', sys: 146, dia: 90),
    (when: '28 Nov, am', sys: 136, dia: 84),
    (when: '30 Nov, am', sys: 140, dia: 88),
    (when: '1 Dec, pm', sys: 134, dia: 82),
    (when: '3 Dec, am', sys: 130, dia: 80),
    (when: '4 Dec, am', sys: 132, dia: 82),
    (when: '5 Dec, pm', sys: 128, dia: 80),
    (when: '6 Dec, am', sys: 131, dia: 81),
    (when: '7 Dec, am', sys: 126, dia: 78),
    (when: '8 Dec, am', sys: 128, dia: 79),
  ];

  static ({int sys, int dia}) mean(List<BpReading> rs) => (
    sys: (rs.map((r) => r.sys).reduce((a, b) => a + b) / rs.length).round(),
    dia: (rs.map((r) => r.dia).reduce((a, b) => a + b) / rs.length).round(),
  );
}

/// S15. ECGs as cards, his home blood pressure as typed, and the stent card from the implant scan.
class ProHeart extends StatefulWidget {
  const ProHeart({super.key, this.watch = true});

  /// Whether he shares his watch ECGs.
  final bool watch;

  @override
  State<ProHeart> createState() => _ProHeartState();
}

class _ProHeartState extends State<ProHeart> {
  var _asked = false;

  List<Ecg> get _ecgs => [
    for (final e in HeartWords.list)
      if (widget.watch || !e.watch) e,
  ];

  Future<void> _open(Ecg e) => showPorcelainSheet<void>(
    context,
    title: '${e.kind} · ${e.when}',
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(e.from, muted: true),
          const SizedBox(height: 10),
          SizedBox(
            height: 150,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _EcgPainter(grid: c.stack1, trace: c.ink, beats: e.watch ? 9 : 6),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Txt.label(e.watch ? HeartWords.watchLead : HeartWords.pdf),
          const SizedBox(height: 10),
          if (!e.watch) SoonCard(title: HeartWords.open, line: HeartWords.opens),
          const SizedBox(height: 8),
          Txt.caption(HeartWords.noReading),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final avg = HeartWords.mean(HeartWords.readings);
    return DetailScaffold(
      title: HeartWords.title,
      onBack: () => back(context),
      hero: Txt.sub(HeartWords.who, bold: true),
      sections: [
        Section(
          HeartWords.ecgs,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in _ecgs) ...[
                Pressable(
                  onTap: () => _open(e),
                  semanticLabel: '${e.kind} ECG, ${e.from}, ${e.when}',
                  child: PorcelainCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 64,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _EcgPainter(grid: c.stack1, trace: c.ink, beats: e.watch ? 7 : 5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            KindPill(label: e.kind, palette: p.palette),
                            Txt.sub(e.when, bold: true),
                          ],
                        ),
                        Txt.label(e.from, muted: true),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!widget.watch)
                PorcelainCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(HeartWords.notShared, bold: true),
                      const SizedBox(height: 10),
                      if (_asked)
                        Semantics(liveRegion: true, child: TakenPill(label: HeartWords.askedWatch))
                      else
                        CapsuleButton(
                          label: HeartWords.askWatch,
                          tone: CapsuleTone.white,
                          onPressed: () => setState(() => _asked = true),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Section(
          HeartWords.pressure,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Txt.label(HeartWords.pressureFrom, muted: true),
                const SizedBox(height: 10),
                Semantics(
                  label: [for (final r in HeartWords.readings) '${r.when}: ${r.sys} over ${r.dia}'].join('. '),
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: 190,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _PressurePainter(
                            readings: HeartWords.readings,
                            ink: c.ink,
                            hair: c.hairline,
                            muted: c.muted,
                            card: c.card,
                            text: MediaQuery.textScalerOf(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Txt.sub(HeartWords.average(HeartWords.readings.length, avg.sys, avg.dia), bold: true),
              ],
            ),
          ),
        ),
        Section(
          HeartWords.stent,
          child: Container(
            padding: const EdgeInsets.all(PorcelainSpace.s5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(PorcelainRadius.hero),
              border: Border.all(color: c.hairlineStrong),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const ProIconCircle(RisoGlyph.heart),
                    const SizedBox(width: 12),
                    Expanded(child: Txt.label(HeartWords.stentFrom, muted: true)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(HeartWords.stentKind, style: PorcelainText.title.copyWith(color: c.ink)),
                const SizedBox(height: 6),
                Text(HeartWords.stentSize, style: PorcelainText.display.copyWith(color: c.ink)),
                const SizedBox(height: 6),
                Txt.sub(HeartWords.stentWhere),
                Txt.sub(HeartWords.stentDate),
                const SizedBox(height: 10),
                Txt.label(HeartWords.stentLot, muted: true),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(padding: EdgeInsets.only(top: 3), child: CheckBead(Check.done)),
                    const SizedBox(width: 10),
                    Expanded(child: Txt.label(HeartWords.onId)),
                  ],
                ),
              ],
            ),
          ),
        ),
        Txt.label(HeartWords.rule, muted: true),
      ],
    );
  }
}

/// A picture of an ECG page: the paper's grid and a trace, standing for the machine's own image.
class _EcgPainter extends CustomPainter {
  _EcgPainter({required this.grid, required this.trace, required this.beats});

  final Color grid;
  final Color trace;
  final int beats;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 10) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), g);
    }
    for (var y = 0.0; y <= size.height; y += 10) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    final mid = size.height * .58;
    final a = size.height * .42;
    final beat = size.width / beats;
    final path = Path()..moveTo(0, mid);
    for (var i = 0; i < beats; i++) {
      final x0 = i * beat;
      for (final (fx, fy) in const [
        (.12, 0.0),
        (.18, -.12),
        (.24, 0.0),
        (.34, 0.0),
        (.37, .1),
        (.41, -1.0),
        (.45, .28),
        (.49, 0.0),
        (.62, 0.0),
        (.7, -.2),
        (.78, 0.0),
        (1.0, 0.0),
      ]) {
        path.lineTo(x0 + beat * fx, mid + a * fy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = trace
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_EcgPainter old) => old.grid != grid || old.trace != trace || old.beats != beats;
}

/// Home pressures as typed: each reading two ink dots joined, mmHg gridlines, the first and last dates.
class _PressurePainter extends CustomPainter {
  _PressurePainter({
    required this.readings,
    required this.ink,
    required this.hair,
    required this.muted,
    required this.card,
    required this.text,
  });

  final List<BpReading> readings;
  final Color ink;
  final Color hair;
  final Color muted;
  final Color card;
  final TextScaler text;

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const lo = 60.0;
    const hi = 180.0;
    final left = _label('180').width + 8;
    final bottom = _label('8 Dec').height + 6;
    final chart = Rect.fromLTRB(left, 6, size.width - 6, size.height - bottom);
    double y(double v) => chart.bottom - chart.height * (v - lo) / (hi - lo);
    double x(int i) => chart.left + 10 + (chart.width - 20) * i / (readings.length - 1);
    for (final v in [60, 100, 140, 180]) {
      canvas.drawLine(
        Offset(chart.left, y(v.toDouble())),
        Offset(chart.right, y(v.toDouble())),
        Paint()
          ..color = hair
          ..strokeWidth = 1,
      );
      final t = _label('$v');
      t.paint(canvas, Offset(chart.left - t.width - 6, y(v.toDouble()) - t.height / 2));
    }
    for (final (i, r) in readings.indexed) {
      final top = Offset(x(i), y(r.sys.toDouble()));
      final under = Offset(x(i), y(r.dia.toDouble()));
      canvas.drawLine(
        top,
        under,
        Paint()
          ..color = ink
          ..strokeWidth = 2,
      );
      for (final o in [top, under]) {
        canvas.drawCircle(o, 4.5, Paint()..color = card);
        canvas.drawCircle(o, 3.5, Paint()..color = ink);
      }
    }
    for (final i in [0, readings.length - 1]) {
      final t = _label(readings[i].when.split(',').first);
      t.paint(canvas, Offset((x(i) - t.width / 2).clamp(0, size.width - t.width), chart.bottom + 6));
    }
  }

  @override
  bool shouldRepaint(_PressurePainter old) => old.readings != readings || old.ink != ink || old.text != text;
}

// ---------------------------------------------------------------------------------------------------------------- S16

typedef ChartLine = ({String text, String at});

abstract final class SbarWords {
  static const title = 'ICU handover';
  static const who = 'Ramesh Shah, 67 · ICU, bed 3';
  static const drafted = 'Drafted from the chart at 7:30 pm, while you were in OT. For the 8 pm handover.';
  static const to = 'To Dr Kavita Sen, ICU nights';
  static const situation = 'Situation';
  static const background = 'Background';
  static const assessment = 'Assessment';
  static const recommendation = 'Recommendation';
  static const fromChart = 'From the chart';
  static const yours = 'Only you write this. Tap to write.';
  static const byYou = 'Written by you';
  static const newer = 'Newer on the chart, 7:40 pm';
  static const newerLine = 'Pulse 96 · BP 112/70 · SpO2 95% on 2 L';
  static const useNewer = 'Use the newer';
  static const used = 'Updated from the chart, 7:40 pm.';
  static String waiting(List<String> parts) => 'Waiting for your ${parts.join(' and ')}.';
  static const handOver = 'Hand over to Dr Kavita Sen';
  static const handed = 'Handed over at 7:52 pm. Dr Sen has it in her inbox; you’ll see when she opens it.';
  static const rule =
      'Situation and background are copied from the chart with each line’s time. Assessment and recommendation are '
      'yours alone; nothing fills them.';
  static const s = <ChartLine>[
    (text: 'Day 2 after coronary bypass, three grafts, on 6 Dec (your op note).', at: '6 Dec'),
    (text: 'Off the ventilator at 6:40 am today, by Dr Sen.', at: '8 Dec, 6:40 am'),
  ];
  static const b = <ChartLine>[
    (text: 'Allergies: none recorded.', at: '6 Dec'),
    (text: 'Drains: 2, 340 mL since 6 am.', at: '7:00 pm'),
    (text: 'Urine: 1,180 mL since 6 am.', at: '7:00 pm'),
    (text: 'On the chart now: noradrenaline stopped at 2:10 pm; aspirin 75 mg once a day from today.', at: '2:10 pm'),
  ];
  static const vitals = (text: 'Pulse 92 · BP 118/72 · SpO2 96% on 2 L · 37.4 °C', at: '7:00 pm');
  static const vitalsNew = (text: 'Pulse 96 · BP 112/70 · SpO2 95% on 2 L · 37.4 °C', at: '7:40 pm');
}

/// S16. The ICU handover in SBAR: S and B from the chart with every line's time; A and R are his alone.
class ProHandover extends StatefulWidget {
  const ProHandover({super.key});

  @override
  State<ProHandover> createState() => _ProHandoverState();
}

class _ProHandoverState extends State<ProHandover> {
  var _newer = false;
  String? _a;
  String? _r;
  var _editing = '';
  var _handed = false;

  Widget _part(BuildContext context, String letter, String name, Widget body) {
    final p = Porcelain.of(context);
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.palette.fill, shape: BoxShape.circle),
                child: Text(letter, style: PorcelainText.title.copyWith(color: p.palette.deep, height: 1)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Txt.sub(name, bold: true)),
            ],
          ),
          const SizedBox(height: 10),
          body,
        ],
      ),
    );
  }

  Widget _lines(List<ChartLine> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.text, style: PorcelainText.body.copyWith(color: Porcelain.of(context).colors.ink)),
              Txt.caption('${SbarWords.fromChart}, ${l.at}'),
            ],
          ),
        ),
    ],
  );

  Widget _blank(String key, String? value, ValueChanged<String?> set) {
    if (_editing == key) {
      return ProEditField(
        text: value ?? '',
        lines: 4,
        onSave: (t) => setState(() {
          set(t.trim().isEmpty ? null : t.trim());
          _editing = '';
        }),
      );
    }
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: _handed ? null : () => setState(() => _editing = key),
      semanticLabel: value == null
          ? '${key == 'A' ? SbarWords.assessment : SbarWords.recommendation}: empty. '
                '${SbarWords.yours}'
          : null,
      child: value == null
          ? DashedBox(
              child: Padding(
                padding: const EdgeInsets.all(PorcelainSpace.s4),
                child: SizedBox(width: double.infinity, child: Txt.label(SbarWords.yours, muted: true)),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: PorcelainText.body.copyWith(color: c.ink)),
                Txt.caption(SbarWords.byYou),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final missing = [
      if (_a == null) SbarWords.assessment.toLowerCase(),
      if (_r == null) SbarWords.recommendation.toLowerCase(),
    ];
    return DetailScaffold(
      title: SbarWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(SbarWords.who, bold: true),
          Txt.label(SbarWords.to),
          Txt.label(SbarWords.drafted, muted: true),
        ],
      ),
      sections: [
        _part(context, 'S', SbarWords.situation, _lines(SbarWords.s)),
        _part(
          context,
          'B',
          SbarWords.background,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _lines([...SbarWords.b, _newer ? SbarWords.vitalsNew : SbarWords.vitals]),
              const SizedBox(height: 8),
              if (_newer)
                Semantics(liveRegion: true, child: TakenPill(label: SbarWords.used))
              else
                Container(
                  padding: const EdgeInsets.all(PorcelainSpace.s4),
                  decoration: BoxDecoration(
                    color: c.warning,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.label(SbarWords.newer, color: c.warningDeep, bold: true),
                      Text(SbarWords.newerLine, style: PorcelainText.body.copyWith(color: c.ink)),
                      const SizedBox(height: 8),
                      CapsuleButton(
                        label: SbarWords.useNewer,
                        tone: CapsuleTone.white,
                        onPressed: _handed ? null : () => setState(() => _newer = true),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _part(context, 'A', SbarWords.assessment, _blank('A', _a, (v) => _a = v)),
        _part(context, 'R', SbarWords.recommendation, _blank('R', _r, (v) => _r = v)),
        if (_handed)
          Semantics(liveRegion: true, child: TakenPill(label: SbarWords.handed))
        else ...[
          if (missing.isNotEmpty) Txt.label(SbarWords.waiting(missing), color: c.warningDeep, bold: true),
          CapsuleButton(
            label: SbarWords.handOver,
            large: true,
            expand: true,
            onPressed: missing.isEmpty && _editing.isEmpty ? () => setState(() => _handed = true) : null,
          ),
        ],
        Txt.label(SbarWords.rule, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S17

typedef DiaryEntry = ({DateTime at, String howLong, String words, String by});

abstract final class SeizureWords {
  static const title = 'Seizure diary';
  static const who = 'Aditya Verma, 24';
  static const synced = 'Synced from his app this morning, 7:02 am';
  static const started = 'He started the diary on 10 July.';
  static const byWeek = 'By week';
  static const byMonth = 'By month';
  static String since(int n) => '$n logged since your last visit on 4 Nov.';
  static const change = 'Your prescription changed, 4 Nov';
  static String zero(bool month) =>
      'A ${month ? 'month' : 'week'} with no entry shows 0. It can also mean nothing was logged.';
  static const entries = 'Every entry, as logged';
  static const none = 'Nothing logged since he started the diary on 10 July.';
  static const noneLine = 'Entries show here the moment he or someone he allows logs one.';
  static const rule = 'Counted from the dates he logged. His words are his own; nothing here reads them.';
  static final today = DateTime(2026, 12, 8);
  static final changed = DateTime(2026, 11, 4);
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'June', 'July', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
  static String day(DateTime d) => '${d.day} ${months[d.month - 1]}';
  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }

  static final list = <DiaryEntry>[
    (
      at: DateTime(2026, 12, 6, 7, 40),
      howLong: 'About 2 minutes',
      words: '“Woke up on the floor, bit my tongue. Tired all morning.”',
      by: 'Logged by him',
    ),
    (
      at: DateTime(2026, 11, 29, 22, 15),
      howLong: 'About a minute',
      words: '“He stared and didn’t answer, then his right hand shook.”',
      by: 'Logged by his mother, Sunita, with his yes',
    ),
    (
      at: DateTime(2026, 11, 18, 15, 20),
      howLong: 'Under a minute',
      words: '“A strange smell, then I lost a few seconds.”',
      by: 'Logged by him',
    ),
    (at: DateTime(2026, 11, 2, 9, 5), howLong: 'About 2 minutes', words: '“At the bus stop.”', by: 'Logged by him'),
    (at: DateTime(2026, 10, 28, 6, 50), howLong: 'About 3 minutes', words: '“In my sleep.”', by: 'Logged by him'),
    (at: DateTime(2026, 10, 21, 13, 0), howLong: 'Under a minute', words: '“The smell again.”', by: 'Logged by him'),
    (
      at: DateTime(2026, 10, 14, 23, 30),
      howLong: 'About 2 minutes',
      words: '“After a late night.”',
      by: 'Logged by him',
    ),
    (at: DateTime(2026, 10, 3, 8, 15), howLong: 'About a minute', words: '“At breakfast.”', by: 'Logged by him'),
    (at: DateTime(2026, 9, 27, 21, 40), howLong: 'About 2 minutes', words: '“Watching TV.”', by: 'Logged by him'),
    (at: DateTime(2026, 9, 22, 7, 10), howLong: 'About 2 minutes', words: '“Just after waking.”', by: 'Logged by him'),
    (at: DateTime(2026, 8, 30, 18, 0), howLong: 'About a minute', words: '“At college.”', by: 'Logged by him'),
    (at: DateTime(2026, 8, 12, 10, 30), howLong: 'Under a minute', words: '“The smell.”', by: 'Logged by him'),
    (at: DateTime(2026, 7, 19, 16, 45), howLong: 'About 2 minutes', words: '“At home.”', by: 'Logged by him'),
  ];

  static DateTime monday(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

  /// Counts for the last [n] weeks (Monday to Sunday), oldest first, with each week's Monday.
  static List<(DateTime, int)> weeks(List<DiaryEntry> es, int n) {
    final last = monday(today);
    return [
      for (var i = n - 1; i >= 0; i--)
        () {
          final start = DateTime(last.year, last.month, last.day - 7 * i);
          final end = DateTime(start.year, start.month, start.day + 7);
          return (start, es.where((e) => !e.at.isBefore(start) && e.at.isBefore(end)).length);
        }(),
    ];
  }

  /// Counts for the last [n] calendar months, oldest first.
  static List<(DateTime, int)> monthsBack(List<DiaryEntry> es, int n) => [
    for (var i = n - 1; i >= 0; i--)
      () {
        final m = DateTime(today.year, today.month - i);
        return (m, es.where((e) => e.at.year == m.year && e.at.month == m.month).length);
      }(),
  ];
}

/// S17. His seizure diary as logged, and how often by week or month.
class ProSeizures extends StatefulWidget {
  const ProSeizures({super.key, this.byMonth = false, this.none = false});

  final bool byMonth;
  final bool none;

  @override
  State<ProSeizures> createState() => _ProSeizuresState();
}

class _ProSeizuresState extends State<ProSeizures> {
  late var _month = widget.byMonth;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final es = widget.none ? <DiaryEntry>[] : SeizureWords.list;
    final bars = _month ? SeizureWords.monthsBack(es, 6) : SeizureWords.weeks(es, 12);
    final since = es.where((e) => e.at.isAfter(SeizureWords.changed)).length;
    final markAt = _month
        ? null
        : bars.indexWhere(
            (b) => !SeizureWords.changed.isBefore(b.$1) && SeizureWords.changed.difference(b.$1).inDays < 7,
          );
    return DetailScaffold(
      title: SeizureWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(SeizureWords.who, bold: true),
          Txt.label(SeizureWords.synced, muted: true),
          if (!widget.none) Txt.label(SeizureWords.since(since), bold: true),
        ],
      ),
      sections: [
        if (widget.none)
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Txt.sub(SeizureWords.none, bold: true), Txt.label(SeizureWords.noneLine, muted: true)],
            ),
          )
        else ...[
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (m, label) in [(false, SeizureWords.byWeek), (true, SeizureWords.byMonth)])
                      PzChip(label, on: _month == m, palette: p.palette, onTap: () => setState(() => _month = m)),
                  ],
                ),
                const SizedBox(height: 14),
                Semantics(
                  label: [
                    for (final (d, n) in bars)
                      '${_month ? SeizureWords.months[d.month - 1] : 'Week of ${SeizureWords.day(d)}'}: $n',
                  ].join('. '),
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: 200,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _CountBars(
                            bars: [
                              for (final (d, n) in bars)
                                (_month ? SeizureWords.months[d.month - 1] : SeizureWords.day(d), n),
                            ],
                            mark: markAt == null || markAt < 0
                                ? null
                                : markAt + SeizureWords.changed.difference(bars[markAt].$1).inDays / 7,
                            ink: c.ink,
                            hair: c.hairline,
                            mark1: c.hairlineStrong,
                            muted: c.muted,
                            text: MediaQuery.textScalerOf(context),
                            sparse: !_month,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (!_month) Txt.caption('Dashed: ${SeizureWords.change}.'),
                Txt.caption(SeizureWords.zero(_month)),
              ],
            ),
          ),
          Section(
            SeizureWords.entries,
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, e) in es.indexed) ...[
                    if (i > 0)
                      Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Txt.sub('${SeizureWords.day(e.at)}, ${SeizureWords.time(e.at)}', bold: true),
                        KindPill(label: e.howLong, palette: p.palette),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(e.words, style: PorcelainText.body.copyWith(color: c.ink)),
                    Txt.caption(e.by),
                  ],
                ],
              ),
            ),
          ),
        ],
        Txt.label(SeizureWords.started, muted: true),
        Txt.label(SeizureWords.rule, muted: true),
      ],
    );
  }
}

/// Counts as ink bars on a baseline, the number above each, a zero as a short tick; an optional dashed mark before one.
class _CountBars extends CustomPainter {
  _CountBars({
    required this.bars,
    required this.mark,
    required this.ink,
    required this.hair,
    required this.mark1,
    required this.muted,
    required this.text,
    required this.sparse,
  });

  final List<(String, int)> bars;

  /// Where the dashed mark falls, in bars from the left (a week's Wednesday is 2/7 into its bar's slot).
  final double? mark;
  final Color ink;
  final Color hair;
  final Color mark1;
  final Color muted;
  final TextScaler text;

  /// Label only the first, last and marked bars (weeks); otherwise every bar (months).
  final bool sparse;

  TextPainter _label(String s, {Color? color}) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: color ?? muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final top = bars.map((b) => b.$2).fold(1, math.max);
    final lh = _label('0').height;
    final chart = Rect.fromLTRB(2, lh + 6, size.width - 2, size.height - lh - 8);
    final slot = chart.width / bars.length;
    final w = math.min(slot * .56, 28.0);
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      Paint()
        ..color = hair
        ..strokeWidth = 1,
    );
    if (mark case final m?) {
      final x = chart.left + slot * m;
      for (var y = chart.top - lh; y < chart.bottom; y += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + 4, chart.bottom)),
          Paint()
            ..color = mark1
            ..strokeWidth = 1.4,
        );
      }
    }
    for (final (i, (label, n)) in bars.indexed) {
      final cx = chart.left + slot * (i + .5);
      if (n == 0) {
        canvas.drawLine(
          Offset(cx - w / 2, chart.bottom - 1),
          Offset(cx + w / 2, chart.bottom - 1),
          Paint()
            ..color = ink
            ..strokeWidth = 2,
        );
      } else {
        final h = chart.height * n / top;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(cx - w / 2, chart.bottom - h, cx + w / 2, chart.bottom),
            topLeft: const Radius.circular(6),
            topRight: const Radius.circular(6),
          ),
          Paint()..color = ink,
        );
        final t = _label('$n', color: ink);
        t.paint(canvas, Offset(cx - t.width / 2, chart.bottom - h - t.height - 2));
      }
      if (!sparse || i == 0 || i == bars.length - 1 || i == mark?.floor()) {
        final t = _label(label);
        t.paint(canvas, Offset((cx - t.width / 2).clamp(0, size.width - t.width), chart.bottom + 6));
      }
    }
  }

  @override
  bool shouldRepaint(_CountBars old) => old.bars != bars || old.mark != mark || old.ink != ink || old.text != text;
}
