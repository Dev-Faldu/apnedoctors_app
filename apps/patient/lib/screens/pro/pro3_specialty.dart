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

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Specialty tools';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proSpecialtyScreens = [
  _e('S4', 'Ortho surgeon: today’s OT', (c) => const ProOt()),
  _e('S4-who', 'Ortho surgeon: the WHO checklist for a case', (c) => const ProOtChecklist()),
  _e('S4-none', 'Ortho surgeon: no cases today', (c) => const ProOt(none: true)),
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
        (name: 'Consent', state: Check.done, line: 'Signed by Ramesh in the app, 18 Dec, 8:12 pm · form v3'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 19 Dec: fit, her words'),
        (name: 'Implant', state: Check.done, line: 'Knee, size 5: ordered, available, in OT 3 since 7:40 am'),
        (name: 'Tests', state: Check.done, line: 'Blood count, kidney tests, ECG: filed 17 Dec'),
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
        (name: 'Consent', state: Check.done, line: 'Signed by Meenakshi in the app, 19 Dec, 6:40 pm · form v3'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 20 Dec: fit, her words'),
        (name: 'Implant', state: Check.missing, line: 'Hip stem, size 12: ordered; not in OT 3 yet'),
        (name: 'Tests', state: Check.done, line: 'Blood count, kidney tests, ECG, chest X-ray: filed 19 Dec'),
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
        (name: 'Consent', state: Check.missing, line: 'Form v3 sent to Sunita, 20 Dec, 6:10 pm; not signed yet'),
        (name: 'Fitness', state: Check.done, line: 'Dr Kavita Sen’s pre-anaesthetic check, 20 Dec: fit, her words'),
        (name: 'Implant', state: Check.done, line: 'No implant for this case'),
        (name: 'Tests', state: Check.done, line: 'Blood count, ECG: filed 19 Dec'),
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
