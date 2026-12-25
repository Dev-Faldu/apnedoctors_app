// ApneDoctors OS, the hospital on the phone (plan "ApneDoctors OS", deep 15): OS1 the command centre, everything by
// role, asking about the hospital, OS2 discharge by noon and the admissions forecast, OS3 reception, OS4 OPD queues,
// OS7 beds, OS12 discharge, OS13 billing, OS14 insurance claims, OS15 emergency. Drawn on the sample hospital in
// memory (`MemoryApneDoctorsOsService`, the rules the server will keep); each role sees and changes only its part.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/apnedoctors_os/apnedoctors_os.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';
import 'os_kit.dart';

const _part = 'The hospital';

ScreenEntry _e(String id, String name, WidgetBuilder b) => osEntry(_part, id, name, b);

final List<ScreenEntry> osHospitalScreens = [
  _e('OS1', 'Command centre', (c) => const OsCommandPage()),
  _e('OS1-nurse', 'Today, as a nurse', (c) => const OsCommandPage(role: OsRole.nurse)),
  _e('OS-all', 'Everything in your hospital', (c) => const OsEverythingPage()),
  _e('OS-all-reception', 'Everything, as reception', (c) => const OsEverythingPage(role: OsRole.reception)),
  _e('OS-ask', 'Ask about your hospital', (c) => const OsAskPage()),
  _e('OS2', 'Discharge by noon and the admissions forecast', (c) => const OsDischargeBoardPage()),
  _e('OS3', 'Reception', (c) => const OsReceptionPage()),
  _e('OS4', 'OPD queues', (c) => const OsQueuesPage()),
  _e('OS7', 'Beds', (c) => const OsBedsPage()),
  _e('OS12', 'Discharge: one patient', (c) => const OsDischargePage()),
  _e('OS13', 'Billing', (c) => const OsBillingPage()),
  _e('OS14', 'Insurance claims', (c) => const OsClaimsPage()),
  _e('OS15', 'Emergency', (c) => const OsErPage()),
];

// ------------------------------------------------------------------------------------------------------------- OS1

/// What needs someone now, ranked: safety first (an early warning score in its high band, a critical value, an
/// ambulance on its way), then money and paperwork. Each says where it came from.
List<({String pill, String title, String line, String go, Tone tone})> osAlerts(OsHospital h) {
  final out = <({String pill, String title, String line, String go, Tone tone})>[];
  final role = h.role;
  bool sees(OsModule m) => m.openFor(role);
  if (sees(OsModule.nursing)) {
    for (final a in h.admissions) {
      final v = h.vitals[a.id]?.firstOrNull;
      if (v == null) continue;
      final s = news2(v);
      if (s.total >= 5) {
        out.add((
          pill: 'NEWS2 ${s.total}',
          title: '${a.name}, ${a.ward}, bed ${a.bed}',
          line:
              '${news2Band(s.total, s.anyThree)} band, from vitals at ${OsWords.time(v.at)}. The nurse and doctor decide.',
          go: 'OS6',
          tone: Tone.error,
        ));
      }
    }
  }
  if (sees(OsModule.lab) || role == OsRole.doctor) {
    for (final s in h.samples.where((s) => s.critical != null)) {
      out.add((
        pill: 'Critical value',
        title: '${s.patient}: ${s.test}',
        line: '${s.critical}. Told to the ward doctor first.',
        go: 'OS9',
        tone: Tone.error,
      ));
    }
  }
  if (sees(OsModule.er)) {
    for (final a in h.ambulances) {
      out.add((
        pill: 'On the way',
        title: '${a.service}, ${a.minutes} min away',
        line: a.summary,
        go: 'OS15',
        tone: Tone.now,
      ));
    }
  }
  if (sees(OsModule.discharge)) {
    final held = h.goingToday.where((a) => !a.readyToGo).length;
    if (held > 0) {
      out.add((
        pill: 'Discharge by noon',
        title: held == 1 ? '1 going home today is held up' : '$held going home today are held up',
        line: 'Each held by something with a name on it.',
        go: 'OS2',
        tone: Tone.warning,
      ));
    }
  }
  if (sees(OsModule.billing)) {
    for (final b in h.bills.values.where((b) => b.pastDeposit && !b.finalised)) {
      final a = h.admission(b.admission);
      out.add((
        pill: 'Past the deposit',
        title: '${a?.name ?? 'A patient'}’s bill',
        line: 'The bill is past what was deposited. They see the running bill in their app.',
        go: 'OS13',
        tone: Tone.warning,
      ));
    }
  }
  if (sees(OsModule.claims)) {
    final flagged = h.claims.where((c) => c.sent == null && claimFlags(c).isNotEmpty).length;
    if (flagged > 0) {
      out.add((
        pill: 'Claims',
        title: flagged == 1 ? '1 claim would likely be refused' : '$flagged claims would likely be refused',
        line: 'Each with its reason, before it’s sent.',
        go: 'OS14',
        tone: Tone.warning,
      ));
    }
  }
  if (sees(OsModule.enquiries)) {
    final open = h.enquiries.where((q) => q.state == EnquiryState.open).toList();
    if (open.isNotEmpty) {
      final oldest = open.map((q) => q.at).reduce((a, b) => a.isBefore(b) ? a : b);
      out.add((
        pill: 'Enquiries',
        title: open.length == 1 ? '1 question waiting for a reply' : '${open.length} questions waiting for a reply',
        line: 'The oldest came in ${OsWords.ago(oldest, h.now)}.',
        go: 'OS21',
        tone: Tone.waiting,
      ));
    }
  }
  return out;
}

class OsCommandPage extends StatefulWidget {
  const OsCommandPage({super.key, this.role = OsRole.admin});
  final OsRole role;

  @override
  State<OsCommandPage> createState() => _OsCommandPageState();
}

class _OsCommandPageState extends State<OsCommandPage> with OsRead {
  int _page = 0;

  @override
  void initState() {
    super.initState();
    startOs(widget.role, every: const Duration(seconds: 20));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final hs = h;
    final alerts = hs == null
        ? const <({String pill, String title, String line, String go, Tone tone})>[]
        : osAlerts(hs);
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: OsWords.app, palette: p.palette),
          if (hs != null) Txt.label('${OsWords.day(hs.today)} · ${hs.city}', muted: true),
        ],
      ),
      greeting: hs?.name ?? OsWords.app,
      rolling: hs == null
          ? null
          : Text(
              '${OsWords.signedInAs} ${hs.me}, ${hs.role.label.toLowerCase()}',
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
      stack:
          waiting() ??
          (alerts.isEmpty
              ? const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Txt.title('Nothing needs you right now'),
                    Txt.sub('Alerts for your part land here first.', muted: true),
                  ],
                )
              : FloatStack(
                  page: _page,
                  onPage: (i) => setState(() => _page = i),
                  cards: [
                    for (final a in alerts)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatePill(a.pill, tone: a.tone),
                          const SizedBox(height: 8),
                          Txt.title(a.title),
                          Txt.sub(a.line, muted: true),
                          const SizedBox(height: 16),
                          CapsuleButton(label: 'Open', expand: true, onPressed: () => to(context, a.go)),
                        ],
                      ),
                  ],
                )),
      sections: hs == null ? const [] : _sections(context, hs),
      bar: osBar(context, 0, widget.role),
    );
  }

  List<Widget> _sections(BuildContext context, OsHospital hs) {
    final waitingOpd = hs.queues.fold(0, (a, q) => a + q.waiting);
    final slowest = [...hs.queues]..sort((a, b) => b.waitMinutes.compareTo(a.waitMinutes));
    final inTheatre = hs.cases.where((x) => x.state == CaseState.inTheatre).toList();
    final next = hs.cases.where((x) => x.state == CaseState.planned).firstOrNull;
    final onShift = hs.staff.where((s) => s.shift == Shift.morning).length;
    final nursesOn = hs.staff.where((s) => s.role == OsRole.nurse && s.shift == Shift.morning).length;
    final nursesNeeded = hs.cover.fold(0, (a, x) => a + x.nursesNeeded);
    return [
      Section(
        'Beds',
        child: Stacked([
          OsPair(
            OsCount('Free', '${hs.bedsIn(BedState.free)}', kind: PorcelainKind.report, onTap: () => to(context, 'OS7')),
            OsCount('Occupied', '${hs.bedsIn(BedState.occupied)}', onTap: () => to(context, 'OS7')),
          ),
          OsPair(
            OsCount('Being cleaned', '${hs.bedsIn(BedState.cleaning)}', kind: PorcelainKind.later),
            OsCount(
              'Going home today',
              '${hs.goingToday.length}',
              kind: PorcelainKind.now,
              onTap: () => to(context, 'OS2'),
            ),
          ),
        ]),
      ),
      Section(
        'OPD',
        child: ListRow(
          leading: const OsCircle(RisoGlyph.ticket),
          title: '$waitingOpd waiting',
          subtitle: slowest.isEmpty
              ? null
              : 'Longest: ${slowest.first.doctor}, about ${OsWords.minutes(slowest.first.waitMinutes)}',
          onTap: () => to(context, 'OS4'),
        ),
      ),
      Section(
        'Operation theatres',
        child: ListRow(
          leading: const OsCircle(RisoGlyph.clock),
          title: inTheatre.isEmpty ? 'No case in theatre' : '${inTheatre.length} in theatre now',
          subtitle: next == null ? 'Nothing else today' : 'Next: ${next.procedure}, ${next.room}',
          onTap: () => to(context, 'OS8'),
        ),
      ),
      Section(
        'Emergency',
        child: ListRow(
          leading: const OsCircle(RisoGlyph.pressure),
          title: '${hs.er.length} in the emergency room',
          subtitle: hs.ambulances.isEmpty ? 'No ambulance on the way' : '${hs.ambulances.length} ambulance on the way',
          onTap: () => to(context, 'OS15'),
        ),
      ),
      Section(
        'Staff',
        child: ListRow(
          leading: const OsCircle(RisoGlyph.patients),
          title: '$onShift on the morning shift',
          subtitle: 'Nurses: $nursesOn on, $nursesNeeded by your cover rules',
          onTap: () => to(context, 'OS17'),
        ),
      ),
    ];
  }
}

// ----------------------------------------------------------------------------------------------------------- OS-all

/// Everything in the hospital this person may open, by role: one list, so a phone holds the whole hospital.
class OsEverythingPage extends StatelessWidget {
  const OsEverythingPage({super.key, this.role = OsRole.admin});
  final OsRole role;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final mods = [
      for (final m in OsModule.values)
        if (m.openFor(role)) m,
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: OsWords.app, palette: p.palette),
      greeting: 'Everything',
      rolling: Text(
        'What a ${role.label.toLowerCase()} opens here. Your admin sets who sees what.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      sections: [
        Section(
          '${mods.length} parts of your hospital',
          child: Stacked([
            for (final m in mods)
              ListRow(leading: OsCircle(osGlyph(m)), title: m.title, subtitle: m.line, onTap: () => to(context, m.id)),
          ], gap: 8),
        ),
      ],
      caughtUp: 'No laptop or PC needed: all of it works on this phone.',
      bar: osBar(context, 3, role),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- OS-ask

/// Asking about the hospital: fixed questions answered by rules over the hospital's own live records, nothing guessed
/// and no model reading any patient.
class OsAskPage extends StatefulWidget {
  const OsAskPage({super.key});

  @override
  State<OsAskPage> createState() => _OsAskPageState();
}

class _OsAskPageState extends State<OsAskPage> with OsRead {
  int? _q;

  static const questions = [
    'How many beds are free?',
    'Who goes home today?',
    'What holds discharges?',
    'Who has waited longest in OPD?',
    'What’s low in the stores?',
  ];

  @override
  void initState() {
    super.initState();
    startOs(OsRole.admin);
  }

  String _answer(OsHospital hs, int q) => switch (q) {
    0 => () {
      final free = hs.beds.where((b) => b.state == BedState.free).toList();
      final byWard = <String, int>{};
      for (final b in free) {
        byWard[b.ward] = (byWard[b.ward] ?? 0) + 1;
      }
      return '${free.length} free: ${byWard.entries.map((e) => '${e.value} in ${e.key}').join(', ')}. '
          '${hs.bedsIn(BedState.cleaning)} more being cleaned.';
    }(),
    1 =>
      hs.goingToday.isEmpty
          ? 'Nobody is expected home today.'
          : hs.goingToday.map((a) => '${a.name} (${a.ward}, bed ${a.bed})${a.readyToGo ? ', ready' : ''}').join('; '),
    2 => () {
      final held = hs.goingToday.where((a) => !a.readyToGo);
      if (held.isEmpty) return 'Nothing: everyone going home today is ready.';
      return held
          .map((a) => '${a.name}: ${a.blockers.map((b) => '${b.label.toLowerCase()} (${b.owner.label})').join(', ')}')
          .join('; ');
    }(),
    3 => () {
      final q = [...hs.queues]..sort((a, b) => b.waitMinutes.compareTo(a.waitMinutes));
      return q.isEmpty
          ? 'Nobody is waiting.'
          : '${q.first.doctor}’s queue: ${q.first.waiting} waiting, about ${OsWords.minutes(q.first.waitMinutes)}.';
    }(),
    _ => () {
      final low = hs.stock.where((s) => s.daysLeft < 7).toList();
      return low.isEmpty
          ? 'Nothing runs out within 7 days.'
          : low.map((s) => '${s.name}: about ${s.daysLeft.floor()} days left').join('; ');
    }(),
  };

  @override
  Widget build(BuildContext context) {
    final hs = h;
    return DetailScaffold(
      title: 'Ask about your hospital',
      hero: const Txt.sub(
        'Answered from your hospital’s live records by fixed rules. It never reads a patient’s notes.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        if (hs != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < questions.length; i++)
                CapsuleButton(
                  label: questions[i],
                  tone: _q == i ? CapsuleTone.ink : CapsuleTone.white,
                  onPressed: () => setState(() => _q = i),
                ),
            ],
          ),
          if (_q case final q?) ...[
            const SizedBox(height: 16),
            PorcelainCard(child: Stacked([Txt.row(questions[q]), Txt(_answer(hs, q))], gap: 8)),
          ],
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- OS2

class OsDischargeBoardPage extends StatefulWidget {
  const OsDischargeBoardPage({super.key});

  @override
  State<OsDischargeBoardPage> createState() => _OsDischargeBoardPageState();
}

class _OsDischargeBoardPageState extends State<OsDischargeBoardPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.admin);
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final going = hs?.goingToday ?? const <OsAdmission>[];
    return DetailScaffold(
      title: 'Discharge by noon',
      hero: hs == null
          ? null
          : Txt.sub(
              '${going.length} expected home today. ${going.where((a) => a.readyToGo).length} ready.',
              muted: true,
            ),
      sections: [
        ?waiting(),
        if (hs != null) ...[
          for (final a in going)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PorcelainCard(
                onTap: () => to(context, 'OS12'),
                child: Stacked([
                  Txt.row('${a.name}, ${a.ward}, bed ${a.bed}'),
                  Txt.sub(a.doctor, muted: true),
                  for (final b in Blocker.values)
                    if (b != Blocker.insurance || a.insured)
                      OsLine(
                        b.label,
                        a.done[b] == null ? 'Waiting · ${b.owner.label}' : 'Done ${OsWords.time(a.done[b]!)}',
                      ),
                ], gap: 4),
              ),
            ),
          Section(
            'Admissions, the next 7 days',
            child: Stacked([
              const Txt.sub(
                'A range from your own last eight weeks on the same weekday, never one number.',
                muted: true,
              ),
              for (var d = 1; d <= 7; d++)
                () {
                  final day = hs.today.add(Duration(days: d));
                  final r = admissionsRange(hs, day.weekday);
                  return OsLine(OsWords.day(day), '${r.low}–${r.high} admissions');
                }(),
            ], gap: 4),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- OS3

class OsReceptionPage extends StatefulWidget {
  const OsReceptionPage({super.key});

  @override
  State<OsReceptionPage> createState() => _OsReceptionPageState();
}

class _OsReceptionPageState extends State<OsReceptionPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.reception, every: const Duration(seconds: 15));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final hs = h;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: OsWords.app, palette: p.palette),
      greeting: 'Reception',
      rolling: hs == null
          ? null
          : Text(
              '${hs.tokens.length} tokens today · desk code ${hs.deskCode}',
              style: PorcelainText.body.copyWith(color: p.colors.muted),
            ),
      stack:
          waiting() ??
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              KindPill(label: 'Desk code', palette: p.palette),
              const SizedBox(height: 8),
              Txt.display(hs!.deskCode, tabular: true),
              const Txt.sub(
                'Patients type it, or scan it on the desk’s poster, to check in from their phone.',
                muted: true,
              ),
            ],
          ),
      sections: hs == null
          ? const []
          : [
              Section(
                'Tokens and walk-ins',
                child: Stacked([
                  for (final t in hs.tokens)
                    ListRow(
                      leading: const OsCircle(RisoGlyph.ticket),
                      title: 'Token ${t.number} · ${t.name}',
                      subtitle: '${t.doctor} · ${t.state}${t.walkIn ? ' · walk-in' : ''}',
                    ),
                ], gap: 8),
              ),
              Section(
                'More at the desk',
                child: Stacked([
                  ListRow(
                    leading: const OsCircle(RisoGlyph.chat),
                    title: OsModule.enquiries.title,
                    subtitle: OsModule.enquiries.line,
                    onTap: () => to(context, 'OS21'),
                  ),
                  ListRow(
                    leading: const OsCircle(RisoGlyph.check),
                    title: OsModule.consent.title,
                    subtitle: OsModule.consent.line,
                    onTap: () => to(context, 'OS22'),
                  ),
                  ListRow(
                    leading: const OsCircle(RisoGlyph.rupee),
                    title: OsModule.estimate.title,
                    subtitle: OsModule.estimate.line,
                    onTap: () => to(context, 'OS24'),
                  ),
                  ListRow(
                    leading: const OsCircle(RisoGlyph.ticket),
                    title: OsModule.balancer.title,
                    subtitle: OsModule.balancer.line,
                    onTap: () => to(context, 'OS4'),
                  ),
                ], gap: 8),
              ),
              const Section(
                'Calls',
                child: SoonCard(
                  title: 'A voice agent for your calls',
                  line:
                      'It says it’s an AI, books and moves visits, hands over to a person any time and never gives '
                      'medical advice. It switches on with a phone line and the private voice service.',
                ),
              ),
            ],
      bar: osBar(context, 2, OsRole.reception),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- OS4

class OsQueuesPage extends StatefulWidget {
  const OsQueuesPage({super.key});

  @override
  State<OsQueuesPage> createState() => _OsQueuesPageState();
}

class _OsQueuesPageState extends State<OsQueuesPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.reception, every: const Duration(seconds: 15));
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final queues = [...?hs?.queues]..sort((a, b) => b.waitMinutes.compareTo(a.waitMinutes));
    return DetailScaffold(
      title: 'OPD queues',
      hero: const Txt.sub(
        'Nobody is moved without the patient’s yes on their phone and the other doctor accepting.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        if (hs != null) ...[
          for (final q in queues)
            ListRow(
              leading: const OsCircle(RisoGlyph.patients),
              title: q.doctor,
              subtitle: '${q.dept} · ${q.waiting} waiting · about ${OsWords.minutes(q.waitMinutes)}',
            ),
          Section(
            'Moves',
            child: Stacked([
              refusalLine(),
              for (final m in hs.moves)
                PorcelainCard(
                  child: Stacked([
                    Wrap(
                      spacing: 8,
                      children: [
                        StatePill(m.state.label, tone: m.state == MoveState.accepted ? Tone.done : Tone.waiting),
                      ],
                    ),
                    Txt.row('${m.patient}, token ${m.token}'),
                    Txt.sub(
                      '${m.to} can see them in ${m.minutesThen} min instead of ${m.minutesNow} with ${m.from}.',
                      muted: true,
                    ),
                    if (m.state == MoveState.suggested)
                      CapsuleButton(
                        label: 'Ask ${m.patient.split(' ').first} on their phone',
                        expand: true,
                        busy: busy,
                        onPressed: () => unawaited(act(() => svc.askMove(m.id))),
                      ),
                    if (m.state == MoveState.patientYes)
                      CapsuleButton(
                        label: '${m.to} accepts',
                        expand: true,
                        busy: busy,
                        onPressed: () => unawaited(act(() => svc.acceptMove(m.id))),
                      ),
                  ], gap: 8),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- OS7

class OsBedsPage extends StatefulWidget {
  const OsBedsPage({super.key, this.role = OsRole.admin});
  final OsRole role;

  @override
  State<OsBedsPage> createState() => _OsBedsPageState();
}

class _OsBedsPageState extends State<OsBedsPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(widget.role, every: const Duration(seconds: 20));
  }

  Tone _tone(BedState s) => switch (s) {
    BedState.free => Tone.done,
    BedState.occupied => Tone.info,
    BedState.cleaning => Tone.waiting,
    BedState.blocked => Tone.warning,
  };

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final hs = h;
    final wards = {for (final b in hs?.beds ?? const <OsBed>[]) b.ward}.toList();
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: OsWords.app, palette: p.palette),
      greeting: 'Beds',
      rolling: hs == null
          ? null
          : Text(
              '${hs.bedsIn(BedState.free)} free · ${hs.bedsIn(BedState.cleaning)} being cleaned',
              style: PorcelainText.body.copyWith(color: p.colors.muted),
            ),
      stack: waiting(),
      sections: hs == null
          ? const []
          : [
              Padding(padding: const EdgeInsets.only(top: 12), child: refusalLine()),
              for (final w in wards)
                Section(
                  w,
                  child: Stacked([
                    for (final b in hs.beds.where((x) => x.ward == w))
                      () {
                        final a = b.admission == null ? null : hs.admission(b.admission!);
                        final free = bedFreeAt(hs, b);
                        return ListRow(
                          leading: const OsCircle(RisoGlyph.patients),
                          title: 'Bed ${b.label}${a == null ? '' : ' · ${a.name}'}',
                          subtitle: a == null
                              ? b.state.label
                              : 'Likely free ${OsWords.dayTime(free!, hs.now)}${a.readyToGo ? '' : ' · held by ${a.blockers.length}'}',
                          trailing: b.state == BedState.cleaning
                              ? CapsuleButton(
                                  label: 'Cleaned',
                                  tone: CapsuleTone.white,
                                  onPressed: busy ? null : () => unawaited(act(() => svc.bedCleaned(b.id))),
                                )
                              : StatePill(b.state.label, tone: _tone(b.state)),
                        );
                      }(),
                  ], gap: 8),
                ),
            ],
      caughtUp: 'When a bed frees up comes from the doctor’s expected day home and what still holds it.',
      bar: osBar(context, 1, widget.role),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS12

/// One patient's way home: every step with whose it is; only that role ticks it (the server checks).
class OsDischargePage extends StatefulWidget {
  const OsDischargePage({super.key, this.admission = 'a1', this.role = OsRole.billing});
  final String admission;
  final OsRole role;

  @override
  State<OsDischargePage> createState() => _OsDischargePageState();
}

class _OsDischargePageState extends State<OsDischargePage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(widget.role);
  }

  @override
  Widget build(BuildContext context) {
    final a = h?.admission(widget.admission);
    return DetailScaffold(
      title: a == null ? 'Discharge' : a.name,
      hero: a == null
          ? null
          : Stacked([
              Txt.sub('${a.ward}, bed ${a.bed} · ${a.doctor} · ${a.payer}', muted: true),
              Txt.sub('“${a.reason}”', muted: true),
              Txt.sub('They and their fam see these steps in their app as they’re ticked.', muted: true),
            ], gap: 4),
      sections: [
        ?waiting(),
        if (a != null) ...[
          for (final b in Blocker.values)
            if (b != Blocker.insurance || a.insured)
              ListRow(
                leading: OsCircle(a.done[b] == null ? RisoGlyph.clock : RisoGlyph.check),
                title: b.label,
                subtitle: a.done[b] == null
                    ? 'Waiting for ${b.owner.label.toLowerCase()}'
                    : 'Done at ${OsWords.time(a.done[b]!)}',
                trailing: a.done[b] == null && (widget.role == b.owner || widget.role == OsRole.admin)
                    ? CapsuleButton(
                        label: 'Done',
                        tone: CapsuleTone.white,
                        onPressed: busy ? null : () => unawaited(act(() => svc.clearBlocker(a.id, b))),
                      )
                    : null,
              ),
          const SizedBox(height: 12),
          refusalLine(),
          if (a.readyToGo) const Txt.row('Ready to go home.'),
        ],
      ],
      action: a == null || a.done[Blocker.bill] != null || widget.role != OsRole.billing
          ? null
          : dock('Open the bill', () => to(context, 'OS13')),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS13

class OsBillingPage extends StatefulWidget {
  const OsBillingPage({super.key});

  @override
  State<OsBillingPage> createState() => _OsBillingPageState();
}

class _OsBillingPageState extends State<OsBillingPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.billing);
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    return DetailScaffold(
      title: 'Billing',
      hero: const Txt.sub(
        'One bill a patient sees in their app as it runs. Most care is exempt from GST; it’s added only '
        'where the law says.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null)
          for (final b in hs.bills.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PorcelainCard(
                child: Stacked([
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatePill(b.finalised ? 'Final' : 'Running', tone: b.finalised ? Tone.done : Tone.waiting),
                      if (b.pastDeposit && !b.finalised) const StatePill('Past the deposit', tone: Tone.warning),
                    ],
                  ),
                  Txt.row(hs.admission(b.admission)?.name ?? ''),
                  for (final l in b.lines) OsLine(l.name, rupees(l.paise)),
                  OsLine('Total', rupees(b.totalPaise), bold: true),
                  if (b.insurerPaise > 0) OsLine('The insurer’s share', '− ${rupees(b.insurerPaise)}'),
                  OsLine('Deposit paid', '− ${rupees(b.depositPaise)}'),
                  OsLine(b.patientPaise >= 0 ? 'They pay' : 'Refund to them', rupees(b.patientPaise.abs()), bold: true),
                  if (!b.finalised)
                    CapsuleButton(
                      label: 'Make it final',
                      expand: true,
                      busy: busy,
                      onPressed: () => unawaited(act(() => svc.finaliseBill(b.admission))),
                    ),
                ], gap: 4),
              ),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS14

class OsClaimsPage extends StatefulWidget {
  const OsClaimsPage({super.key});

  @override
  State<OsClaimsPage> createState() => _OsClaimsPageState();
}

class _OsClaimsPageState extends State<OsClaimsPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.insurance);
  }

  Future<void> _send(OsClaim c) async {
    final flags = claimFlags(c);
    if (flags.isNotEmpty &&
        !await osAsk(context, 'Send it with these noted?', flags.join('\n'), 'Send with these noted')) {
      return;
    }
    await act(() => svc.sendClaim(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    return DetailScaffold(
      title: 'Insurance claims',
      hero: const Txt.sub(
        'What would likely get a claim refused is flagged before it’s sent, each with its reason. '
        'Claims go through NHCX once your hospital is registered; until then, the pack you send.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null)
          for (final c in hs.claims)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PorcelainCard(
                child: Stacked([
                  StatePill(
                    c.sent == null ? 'Not sent' : 'Sent ${OsWords.time(c.sent!)}',
                    tone: c.sent == null ? Tone.waiting : Tone.done,
                  ),
                  Txt.row('${hs.admission(c.admission)?.name ?? ''} · ${c.insurer}'),
                  OsLine('Claimed', rupees(c.amountPaise)),
                  if (c.copayPct > 0) OsLine('Their co-payment, ${c.copayPct}%', rupees(c.copayPaise)),
                  if (c.second case final s?) OsLine('Then claimed from', s),
                  for (final f in claimFlags(c)) Txt.sub(f),
                  if (claimFlags(c).isEmpty) const Txt.sub('Nothing flagged.', muted: true),
                  if (c.sent == null)
                    CapsuleButton(
                      label: 'Send the claim',
                      expand: true,
                      busy: busy,
                      onPressed: () => unawaited(_send(c)),
                    ),
                ], gap: 6),
              ),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS15

class OsErPage extends StatefulWidget {
  const OsErPage({super.key});

  @override
  State<OsErPage> createState() => _OsErPageState();
}

class _OsErPageState extends State<OsErPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.er, every: const Duration(seconds: 10));
  }

  Future<void> _bed(OsErPatient e, OsHospital hs) async {
    final free = hs.beds.where((b) => b.state == BedState.free).toList();
    final bed = await showPorcelainSheet<String>(
      context,
      title: 'A bed for ${e.name}',
      builder: (c) => Stacked([
        for (final b in free)
          ListRow(
            leading: const OsCircle(RisoGlyph.patients),
            title: 'Bed ${b.label}',
            subtitle: b.ward,
            onTap: () => Navigator.of(c).pop(b.id),
          ),
      ], gap: 8),
    );
    if (bed == null) return;
    await act(() => svc.erToBed(e.id, bed));
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final er = [...?hs?.er]
      ..sort((a, b) => a.level != b.level ? a.level.compareTo(b.level) : a.since.compareTo(b.since));
    return DetailScaffold(
      title: 'Emergency',
      hero: hs == null
          ? null
          : Txt.sub(
              '${er.length} here · ${hs.ambulances.length} ambulance on the way · ${hs.bedsIn(BedState.free)} beds free. '
              'Triage uses your hospital’s own scale, 1 most urgent.',
              muted: true,
            ),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null) ...[
          for (final a in hs.ambulances)
            PorcelainCard(
              child: Stacked([
                StatePill('${a.minutes} min away', tone: Tone.now),
                Txt.row(a.service),
                Txt.sub(a.summary, muted: true),
              ], gap: 6),
            ),
          const SizedBox(height: 12),
          for (final e in er)
            ListRow(
              leading: const OsCircle(RisoGlyph.pressure),
              title: 'Level ${e.level} · ${e.name}, ${e.age}',
              subtitle:
                  '${e.words} · waiting ${OsWords.minutes(hs.now.difference(e.since).inMinutes)}'
                  '${e.bed == null ? '' : ' · bed ${e.bed}'}',
              trailing: e.bed == null
                  ? CapsuleButton(
                      label: 'Give a bed',
                      tone: CapsuleTone.white,
                      onPressed: busy ? null : () => unawaited(_bed(e, hs)),
                    )
                  : null,
            ),
        ],
      ],
    );
  }
}
