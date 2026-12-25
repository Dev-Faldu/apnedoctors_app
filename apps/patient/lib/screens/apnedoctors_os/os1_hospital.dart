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
  _e('OS4-doctor', 'Your OPD, as a doctor', (c) => const OsQueuesPage(role: OsRole.doctor)),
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
        pill: a.handedAt == null ? 'On the way' : 'Here',
        title: OsErWords.coming(a, h.now),
        line: osClinical(role) && a.note != null ? a.note! : OsErWords.who(a),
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
      if (hs.opd)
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
          subtitle: OsErWords.count(hs.ambulances.length),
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

/// The slip's code, easier to read across a counter: "K7M 2QP".
String osSlipCode(String c) => c.length == 6 ? '${c.substring(0, 3)} ${c.substring(3)}' : c;

/// The slip the desk writes: the token, the doctor and room, how long, and the code the patient may type to follow it.
Future<void> osShowSlip(BuildContext context, OsSlip s) => showPorcelainSheet<void>(
  context,
  title: 'Token ${s.token}',
  builder: (c) => Stacked([
    Txt.row([s.doctor, ?s.room].join(' · ')),
    Txt.sub(s.ahead == 0 ? 'Next in line.' : '${s.ahead} ahead, about ${OsWords.minutes(s.minutes)}.', muted: true),
    KindPill(label: 'Code for their slip', palette: Porcelain.of(c).palette),
    Txt.display(osSlipCode(s.code), tabular: true),
    const Txt.sub(
      'Write it on their slip. They can follow their place in ApneDoctors: I have a token, then this code. Nothing '
      'links to their app without their yes.',
      muted: true,
    ),
    CapsuleButton(label: 'Done', expand: true, onPressed: () => Navigator.of(c).pop()),
  ]),
);

class _OsReceptionPageState extends State<OsReceptionPage> with OsRead {
  /// Where the last refusal belongs: giving a token, or a token's step.
  String _at = 'give';

  @override
  void initState() {
    super.initState();
    startOs(OsRole.reception, every: const Duration(seconds: 15));
  }

  bool get _desk => const {OsRole.admin, OsRole.reception, OsRole.er}.contains(h?.role);

  Future<void> _give(OsQueue q) async {
    final got = await osForm(
      context,
      'A token for ${q.doctor}',
      'Their name and age as they say them, and why they came in their own words. Only the desk and their doctor '
          'read why.',
      const [
        OsField('Name', hint: 'As they say it'),
        OsField('Age', hint: 'Years', number: true),
        OsField('Why they came', hint: 'In their words', long: true),
      ],
      'Give the token',
    );
    if (got == null || !mounted || busy) return;
    final age = got[1].isEmpty ? null : osInt(got[1]);
    if (got[1].isNotEmpty && age == null) {
      setState(() {
        _at = 'give';
        word = 'field_invalid';
      });
      return;
    }
    setState(() {
      _at = 'give';
      busy = true;
    });
    final r = await svc.opdToken(q.id, name: got[0], age: age, words: got[2].isEmpty ? null : got[2]);
    if (!mounted) return;
    setState(() {
      busy = false;
      word = r.ok ? null : r.word;
    });
    if (r.value case final slip?) {
      await read();
      if (mounted) await osShowSlip(context, slip);
    }
  }

  Future<void> _token(OsToken t) async {
    final q = h?.queues.where((x) => x.id == t.doctorId).firstOrNull;
    final to = await osPick<String>(context, 'Token ${t.number} · ${t.name}', [
      if (t.code != null) ('Show the slip’s code', 'slip'),
      if (t.status == 'waiting') ('Call them in', 'called'),
      if (t.status == 'waiting' || t.status == 'called') ('They didn’t come', 'missed'),
      if (t.status == 'missed') ('They’re here now', 'waiting'),
      ('Cancel the token', 'cancelled'),
    ], line: '${t.doctor} · ${t.state}');
    if (to == null || !mounted) return;
    if (to == 'slip') {
      await osShowSlip(context, (
        id: t.id,
        token: t.number,
        code: t.code!,
        doctor: t.doctor,
        room: q?.room,
        ahead: t.ahead,
        minutes: t.ahead * (q?.minutesEach ?? 0),
      ));
      return;
    }
    _at = 'tokens';
    await act(() => svc.work(OsWork.opdStep(t.id, to)));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final hs = h;
    final open = [...?hs?.tokens.where((t) => t.open || t.status == 'missed')]
      ..sort((a, b) => a.doctor == b.doctor ? a.number.compareTo(b.number) : a.doctor.compareTo(b.doctor));
    final seen = hs?.tokens.where((t) => t.status == 'seen').length ?? 0;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: OsWords.app, palette: p.palette),
      greeting: 'Reception',
      rolling: hs == null
          ? null
          : Text(
              '${open.length} in OPD now · desk code ${hs.deskCode}',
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
                'Your team types it to start a shift. Patients follow their token with the code on their slip.',
                muted: true,
              ),
            ],
          ),
      sections: hs == null
          ? const []
          : [
              if (!hs.opd)
                const Section('OPD', child: Txt.sub('OPD is for the desk, doctors, nurses and the ER.', muted: true))
              else ...[
                if (_desk)
                  Section(
                    'Give a token',
                    child: Stacked([
                      if (_at == 'give') refusalLine(),
                      if (hs.queues.isEmpty) ...[
                        const Txt.sub('No doctor sits in OPD yet.', muted: true),
                        if (hs.role == OsRole.admin)
                          ListRow(
                            leading: const OsCircle(RisoGlyph.patients),
                            title: 'Add your OPD doctors',
                            subtitle: 'In settings: who, the minutes a visit takes, the room',
                            onTap: () => to(context, 'OS20'),
                          ),
                        if (hs.role != OsRole.admin)
                          const Txt.sub('Your hospital admin adds them in settings.', muted: true),
                      ],
                      for (final q in hs.queues)
                        ListRow(
                          leading: const OsCircle(RisoGlyph.ticket),
                          title: q.doctor,
                          subtitle: q.available
                              ? '${q.waiting} waiting · about ${OsWords.minutes(q.waitMinutes)}'
                              : 'Not taking new tokens right now',
                          onTap: q.available && !busy ? () => unawaited(_give(q)) : null,
                        ),
                    ], gap: 8),
                  ),
                Section(
                  'In OPD now',
                  child: Stacked([
                    if (_at == 'tokens') refusalLine(),
                    if (open.isEmpty) const Txt.sub('Nobody is waiting.', muted: true),
                    for (final t in open)
                      ListRow(
                        leading: const OsCircle(RisoGlyph.ticket, alive: false),
                        title: 'Token ${t.number} · ${t.name}',
                        subtitle: [t.doctor, t.state, if (t.onPhone) 'follows on their phone'].join(' · '),
                        onTap: _desk && !busy ? () => unawaited(_token(t)) : null,
                      ),
                    if (seen > 0) Txt.sub('$seen seen today.', muted: true),
                  ], gap: 8),
                ),
              ],
              Section(
                'More at the desk',
                child: Stacked([
                  ListRow(
                    leading: const OsCircle(RisoGlyph.ticket),
                    title: OsModule.balancer.title,
                    subtitle: OsModule.balancer.line,
                    onTap: () => to(context, 'OS4'),
                  ),
                  ListRow(
                    leading: const OsCircle(RisoGlyph.patients),
                    title: 'Admit someone',
                    subtitle: 'To a free bed',
                    onTap: () => to(context, 'OS7'),
                  ),
                  ListRow(
                    leading: const OsCircle(RisoGlyph.chat),
                    title: 'Help desk',
                    subtitle: 'Complaints on your hospital’s clock',
                    onTap: () => to(context, 'OS23'),
                  ),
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

/// OPD queues (OS4): the desk sees every queue, the moves worth asking and today's asks; a doctor runs their own queue
/// and answers moves to them; nurses and the ER read. Nobody moves without the patient's yes and the receiving doctor's.
class OsQueuesPage extends StatefulWidget {
  const OsQueuesPage({super.key, this.role = OsRole.reception});
  final OsRole role;

  @override
  State<OsQueuesPage> createState() => _OsQueuesPageState();
}

class _OsQueuesPageState extends State<OsQueuesPage> with OsRead {
  /// Where the last refusal belongs: your queue, moves to you, worth asking or today's moves.
  String _at = 'moves';

  @override
  void initState() {
    super.initState();
    startOs(widget.role, every: const Duration(seconds: 15));
  }

  Future<void> _do(String at, OsWork w) async {
    _at = at;
    await act(() => svc.work(w));
  }

  List<Widget> _mine(OsHospital hs) {
    final q = hs.queues.where((x) => x.mine).firstOrNull;
    if (q == null) {
      return [
        const Section(
          'Your OPD',
          child: Txt.sub('You don’t sit in OPD. Your hospital admin adds you in settings.', muted: true),
        ),
      ];
    }
    final mine = [...hs.tokens.where((t) => t.doctorId == q.id && (t.open || t.status == 'missed'))]
      ..sort((a, b) => a.number.compareTo(b.number));
    final moves = hs.moves
        .where((m) => m.mine && (m.state == MoveState.asked || m.state == MoveState.patientYes))
        .toList();
    return [
      Section(
        'Your OPD',
        child: Stacked([
          Txt.sub(
            [
              '${q.waiting} waiting',
              if (q.nowSeeing != null) 'now seeing ${q.nowSeeing}',
              '${q.seen} seen',
              if (!q.available) 'not taking new tokens',
            ].join(' · '),
            muted: true,
          ),
          if (_at == 'mine') refusalLine(),
          for (final t in mine.take(6))
            PorcelainCard(
              child: Stacked([
                Wrap(spacing: 8, children: [StatePill(t.state, tone: t.status == 'in_room' ? Tone.now : Tone.waiting)]),
                Txt.row('Token ${t.number} · ${t.name}${t.age == null ? '' : ', ${t.age}'}'),
                if (t.words case final w?) Txt.sub('“$w”', muted: true),
                if (t.status == 'waiting')
                  CapsuleButton(
                    label: 'Call in',
                    expand: true,
                    busy: busy,
                    onPressed: () => unawaited(_do('mine', OsWork.opdStep(t.id, 'called'))),
                  ),
                if (t.status == 'called')
                  CapsuleButton(
                    label: 'They’re in the room',
                    expand: true,
                    busy: busy,
                    onPressed: () => unawaited(_do('mine', OsWork.opdStep(t.id, 'in_room'))),
                  ),
                if (t.status == 'in_room')
                  CapsuleButton(
                    label: 'Seen',
                    expand: true,
                    busy: busy,
                    onPressed: () => unawaited(_do('mine', OsWork.opdStep(t.id, 'seen'))),
                  ),
                if (t.status == 'waiting' || t.status == 'called')
                  CapsuleButton(
                    label: 'They didn’t come',
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: busy ? null : () => unawaited(_do('mine', OsWork.opdStep(t.id, 'missed'))),
                  ),
                if (t.status == 'missed')
                  CapsuleButton(
                    label: 'They’re here now',
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: busy ? null : () => unawaited(_do('mine', OsWork.opdStep(t.id, 'waiting'))),
                  ),
              ], gap: 8),
            ),
          if (mine.length > 6) Txt.sub('And ${mine.length - 6} more after them.', muted: true),
          CapsuleButton(
            label: q.available ? 'Pause new tokens' : 'Take new tokens again',
            tone: CapsuleTone.white,
            expand: true,
            onPressed: busy ? null : () => unawaited(_do('mine', OsWork.opdPause(q.id, q.available))),
          ),
        ], gap: 8),
      ),
      Section(
        'Moves to you',
        child: Stacked([
          if (_at == 'to_me') refusalLine(),
          if (moves.isEmpty) const Txt.sub('Nobody is waiting to move to you.', muted: true),
          for (final m in moves)
            PorcelainCard(
              child: Stacked([
                Wrap(spacing: 8, children: [StatePill(m.state.label, tone: Tone.waiting)]),
                Txt.row('${m.patient}, token ${m.token} with ${m.from}'),
                Txt.sub(
                  'You can see them in about ${OsWords.minutes(m.minutesThen)} instead of '
                  '${OsWords.minutes(m.minutesNow)}.',
                  muted: true,
                ),
                if (m.state == MoveState.asked) const Txt.sub('Waiting for their yes first.', muted: true),
                if (m.state == MoveState.patientYes)
                  CapsuleButton(
                    label: 'Accept',
                    expand: true,
                    busy: busy,
                    onPressed: () => unawaited(_do('to_me', OsWork.opdMoveDecide(m.id, accept: true))),
                  ),
                CapsuleButton(
                  label: 'Decline',
                  tone: CapsuleTone.white,
                  expand: true,
                  onPressed: busy ? null : () => unawaited(_do('to_me', OsWork.opdMoveDecide(m.id, accept: false))),
                ),
              ], gap: 8),
            ),
        ], gap: 8),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final desk = hs != null && (hs.role == OsRole.admin || hs.role == OsRole.reception);
    final queues = [...?hs?.queues]..sort((a, b) => b.waitMinutes.compareTo(a.waitMinutes));
    final moves = [...?hs?.moves.where((m) => !m.mine || desk)];
    return DetailScaffold(
      title: 'OPD queues',
      hero: const Txt.sub(
        'Nobody is moved without the patient’s yes and the other doctor accepting. Someone who says no keeps their '
        'place.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        if (hs != null && !hs.opd) const Txt.sub('OPD is for the desk, doctors, nurses and the ER.', muted: true),
        if (hs != null && hs.opd) ...[
          if (hs.role == OsRole.doctor) ..._mine(hs),
          Section(
            'Every queue',
            child: Stacked([
              if (queues.isEmpty) const Txt.sub('No doctor sits in OPD yet.', muted: true),
              for (final q in queues)
                ListRow(
                  leading: const OsCircle(RisoGlyph.patients),
                  title: q.doctor,
                  subtitle: [
                    if (q.dept.isNotEmpty) q.dept,
                    '${q.waiting} waiting',
                    'about ${OsWords.minutes(q.waitMinutes)}',
                    if (!q.available) 'paused',
                  ].join(' · '),
                ),
            ], gap: 8),
          ),
          if (desk)
            Section(
              'Worth asking',
              child: Stacked([
                if (_at == 'ask') refusalLine(),
                if (hs.suggestions.isEmpty)
                  const Txt.sub('No move would save anyone 20 minutes right now.', muted: true),
                for (final m in hs.suggestions)
                  PorcelainCard(
                    child: Stacked([
                      Txt.row('${m.patient}, token ${m.token}'),
                      Txt.sub(
                        '${m.to} can see them in about ${OsWords.minutes(m.minutesThen)} instead of '
                        '${OsWords.minutes(m.minutesNow)} with ${m.from}.',
                        muted: true,
                      ),
                      CapsuleButton(
                        label: 'Ask about moving',
                        expand: true,
                        busy: busy,
                        onPressed: () => unawaited(_do('ask', OsWork.opdMoveAsk(m.tokenId, m.toDoctor))),
                      ),
                    ], gap: 8),
                  ),
              ], gap: 8),
            ),
          Section(
            'Moves today',
            child: Stacked([
              if (_at == 'moves') refusalLine(),
              if (moves.isEmpty) const Txt.sub('No moves asked today.', muted: true),
              for (final m in moves)
                PorcelainCard(
                  child: Stacked([
                    Wrap(
                      spacing: 8,
                      children: [
                        StatePill(
                          m.state.label,
                          tone: switch (m.state) {
                            MoveState.accepted => Tone.done,
                            MoveState.asked || MoveState.patientYes => Tone.waiting,
                            _ => Tone.info,
                          },
                        ),
                      ],
                    ),
                    Txt.row('${m.patient}, token ${m.token}'),
                    Txt.sub(
                      '${m.from} to ${m.to}: about ${OsWords.minutes(m.minutesThen)} instead of '
                      '${OsWords.minutes(m.minutesNow)}.',
                      muted: true,
                    ),
                    if (m.state == MoveState.asked && m.onPhone) const Txt.sub('Asked on their phone.', muted: true),
                    if (m.state == MoveState.patientYes) Txt.sub('Waiting for ${m.to} to accept.', muted: true),
                    if (desk && m.state == MoveState.asked && !m.onPhone) ...[
                      CapsuleButton(
                        label: 'They said yes',
                        expand: true,
                        busy: busy,
                        onPressed: () => unawaited(_do('moves', OsWork.opdMoveDesk(m.id, yes: true))),
                      ),
                      CapsuleButton(
                        label: 'They said no',
                        tone: CapsuleTone.white,
                        expand: true,
                        onPressed: busy ? null : () => unawaited(_do('moves', OsWork.opdMoveDesk(m.id, yes: false))),
                      ),
                    ],
                    if (desk && (m.state == MoveState.asked || m.state == MoveState.patientYes))
                      CapsuleButton(
                        label: 'Take it back',
                        tone: CapsuleTone.white,
                        expand: true,
                        onPressed: busy ? null : () => unawaited(_do('moves', OsWork.opdMoveWithdraw(m.id))),
                      ),
                  ], gap: 8),
                ),
            ], gap: 8),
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

  bool _admits(OsHospital hs) =>
      !hs.live || {OsRole.admin, OsRole.reception, OsRole.er, OsRole.doctor}.contains(hs.role);

  /// An admission to this free bed: the name and age as they give them, why in the doctor's words, who pays.
  Future<void> _admit(OsHospital hs, OsBed b) async {
    final f = await osForm(
      context,
      'Admit to bed ${b.label}',
      '${b.ward}. As they give it; why in the doctor’s words.',
      [
        const OsField('Their name'),
        const OsField('Age', number: true),
        const OsField('Why, as the doctor wrote it', long: true),
        OsField('Under', initial: hs.role == OsRole.doctor ? hs.me : null, hint: 'Dr …'),
        OsField('Department', hint: hs.departments.firstOrNull ?? 'General medicine'),
        const OsField('Who pays', initial: 'Self', hint: 'Self, an insurer’s name, PM-JAY'),
        const OsField('Expected home in (days)', initial: '2', number: true),
      ],
      'Admit',
    );
    if (f == null) return;
    final age = osInt(f[1]), days = osInt(f[6]);
    await act(
      () async => age == null || days == null || days < 0
          ? const OsAnswer.no('field_invalid')
          : svc.work(
              OsWork.admit(
                bed: b.id,
                name: f[0],
                age: age,
                reason: f[2],
                doctor: f[3],
                dept: f[4].isEmpty ? null : f[4],
                payer: f[5].isEmpty ? 'Self' : f[5],
                expected: hs.today.add(Duration(days: days)),
              ),
            ),
    );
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
              if (hs.beds.isEmpty)
                Txt.sub(
                  hs.role == OsRole.admin
                      ? 'No beds yet. Add your wards and beds in settings.'
                      : 'No beds yet. Your admin adds wards and beds.',
                  muted: true,
                ),
              if (hs.beds.isEmpty && hs.role == OsRole.admin)
                CapsuleButton(
                  label: 'Open settings',
                  tone: CapsuleTone.white,
                  expand: true,
                  onPressed: () => to(context, 'OS20'),
                ),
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
                          onTap: a == null
                              ? null
                              : () {
                                  svc.open = a.id;
                                  to(context, 'OS12');
                                },
                          trailing: b.state == BedState.cleaning
                              ? CapsuleButton(
                                  label: 'Cleaned',
                                  tone: CapsuleTone.white,
                                  onPressed: busy ? null : () => unawaited(act(() => svc.bedCleaned(b.id))),
                                )
                              : b.state == BedState.free && _admits(hs)
                              ? CapsuleButton(
                                  label: 'Admit',
                                  tone: CapsuleTone.white,
                                  onPressed: busy ? null : () => unawaited(_admit(hs, b)),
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
  const OsDischargePage({super.key, this.admission, this.role = OsRole.billing});

  /// The patient; null opens the one tapped (the sample's own otherwise).
  final String? admission;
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

  static String _code(String c) => c.length == 8 ? '${c.substring(0, 4)}-${c.substring(4)}' : c;

  static const _shareWords = {
    'steps': 'where things are',
    'bill': 'the bill',
    'summary': 'the summary',
    'medicines': 'medicines for home',
  };

  /// HST-01: the desk's one-time code, shown big to read out or show; a new one replaces a waiting one.
  Future<void> _giveCode(OsAdmission a) async {
    if (busy) return;
    setState(() => busy = true);
    final r = await svc.stayCode(a.id);
    if (!mounted) return;
    setState(() {
      busy = false;
      word = r.ok ? null : r.word;
    });
    final got = r.value;
    if (got == null) return;
    await showPorcelainSheet<void>(
      context,
      title: 'Their code',
      builder: (c) => Stacked([
        Txt.display(_code(got.code), tabular: true),
        Txt.sub(
          'They open ApneDoctors, then In hospital, Link a stay, and type it. It works once, until '
          '${OsWords.time(got.expires)} tomorrow. Nothing reaches them until they say yes.',
          muted: true,
        ),
        CapsuleButton(label: 'Done', expand: true, onPressed: () => Navigator.of(c).pop()),
      ]),
    );
    await read();
  }

  Future<void> _summary(OsAdmission a) async {
    final got = await osForm(
      context,
      'The discharge summary',
      'Exactly what they read, signed by you once. It can’t change after.',
      const [OsField('The summary', long: true)],
      'Sign it',
    );
    if (got != null) await act(() => svc.work(OsWork.summary(a.id, got[0])));
  }

  Future<void> _homeMed(OsAdmission a) async {
    final got = await osForm(
      context,
      'A medicine for home',
      'As you’d write it: name, strength, how much, when, for how long.',
      const [OsField('The medicine', hint: 'Tab. Paracetamol 500 mg, when feverish, at most 3 a day, 3 days')],
      'Add it',
    );
    if (got != null) await act(() => svc.work(OsWork.homeMed(a.id, got[0])));
  }

  Future<void> _form(OsAdmission a) async {
    final got = await osForm(
      context,
      'Send a form to their phone',
      'Your hospital’s own words. They read it on their phone and sign with their name, or say no.',
      const [OsField('Title', hint: 'Consent for an X-ray'), OsField('The form, in full', long: true)],
      'Send it',
    );
    if (got != null) await act(() => svc.work(OsWork.form(a.id, got[0], got[1])));
  }

  Future<void> _refer(OsAdmission a) async {
    final places = await svc.referralPlaces();
    if (!mounted) return;
    final list = places.value;
    if (list == null) {
      setState(() => word = places.word);
      return;
    }
    if (list.isEmpty) {
      setState(() => word = 'hospital_unavailable');
      return;
    }
    final to = await osPick(context, 'Refer to which hospital?', [
      for (final x in list) (x.city.isEmpty ? x.name : '${x.name}, ${x.city}', x.id),
    ], line: 'By name. Nothing goes until ${a.name} says yes on their phone.');
    if (to == null || !mounted) return;
    final why = await osForm(context, 'Why', 'In your words; they read it.', const [OsField('Why')], 'Next');
    if (why == null || !mounted) return;
    final shares = await osPick<List<String>>(context, 'What goes if they say yes?', const [
      ('The summary, as signed', ['summary']),
      ('The latest vitals, as taken', ['vitals']),
      ('Both', ['summary', 'vitals']),
      ('Neither: just the name and age', <String>[]),
    ]);
    if (shares == null) return;
    await act(() => svc.work(OsWork.referral(a.id, to, why[0], shares)));
  }

  List<Widget> _stay(BuildContext context, OsHospital hs, OsAdmission a, OsRole role) {
    final link = hs.links[a.id];
    final linked = link?.status == 'linked';
    final doctor = role == OsRole.doctor || role == OsRole.admin;
    final desk = {
      OsRole.reception,
      OsRole.doctor,
      OsRole.nurse,
      OsRole.er,
      OsRole.billing,
      OsRole.admin,
    }.contains(role);
    final summary = hs.summaries[a.id];
    final meds = hs.homeMeds.where((m) => m.admission == a.id).toList();
    final forms = hs.forms.where((f) => f.admission == a.id).toList();
    final refs = hs.referrals.where((r) => !r.incoming && r.admission == a.id).toList();
    return [
      const SizedBox(height: 18),
      const Txt.label('Their app', bold: true),
      if (linked)
        Txt.sub(
          'Linked with their yes. They see '
          '${link!.shares.isEmpty ? 'only forms and referrals' : [for (final x in link.shares) _shareWords[x] ?? x].join(', ')}.',
          muted: true,
        )
      else if (link?.code != null)
        Txt.sub(
          'Code ${_code(link!.code!)} given, until ${OsWords.time(link.expires ?? hs.now)}. Waiting for them to type it.',
          muted: true,
        )
      else
        const Txt.sub(
          'Not linked. Give them a code to type in ApneDoctors; nothing reaches them until they say yes.',
          muted: true,
        ),
      if (!linked && desk)
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: link?.code == null ? 'Give them a code' : 'A new code',
            tone: CapsuleTone.white,
            onPressed: busy ? null : () => unawaited(_giveCode(a)),
          ),
        ),
      if (doctor || summary != null) ...[
        const SizedBox(height: 14),
        const Txt.label('The discharge summary', bold: true),
        if (summary != null) ...[
          PorcelainCard(child: Txt.sub(summary.words)),
          Txt.caption('Signed by ${summary.by}, ${OsWords.time(summary.at)}'),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: 'Write and sign it',
              tone: CapsuleTone.white,
              onPressed: busy ? null : () => unawaited(_summary(a)),
            ),
          ),
      ],
      if (doctor || meds.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Txt.label('Medicines for home', bold: true),
        for (final m in meds)
          ListRow(
            leading: OsCircle(m.seen == null ? RisoGlyph.capsule : RisoGlyph.check),
            title: m.line,
            subtitle: m.seen == null ? 'As ${m.by} wrote it' : 'They said it looks right',
            trailing: doctor && m.seen == null
                ? CapsuleButton(
                    label: 'Take off',
                    tone: CapsuleTone.white,
                    onPressed: busy ? null : () => unawaited(act(() => svc.work(OsWork.homeMedRemove(m.id)))),
                  )
                : null,
          ),
        if (doctor)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: 'Add a medicine for home',
              tone: CapsuleTone.white,
              onPressed: busy ? null : () => unawaited(_homeMed(a)),
            ),
          ),
      ],
      if (forms.isNotEmpty || refs.isNotEmpty) const SizedBox(height: 14),
      for (final f in forms)
        ListRow(
          leading: OsCircle(f.signed != null ? RisoGlyph.check : RisoGlyph.clock),
          title: f.title,
          subtitle: f.signed != null
              ? 'Signed by ${f.signedName} at ${OsWords.time(f.signed!)}'
              : f.declined != null
              ? 'They said no at ${OsWords.time(f.declined!)}'
              : 'Sent ${OsWords.time(f.at)}; waiting for them',
        ),
      for (final r in refs)
        ListRow(
          leading: const OsCircle(RisoGlyph.forward),
          title: 'To ${r.other}',
          subtitle: [osReferralState(r.state), ?r.answer].join(' · '),
        ),
      if (linked && (role == OsRole.reception || doctor))
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: 'Send a form to their phone',
            tone: CapsuleTone.white,
            onPressed: busy ? null : () => unawaited(_form(a)),
          ),
        ),
      if (linked && doctor)
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: 'Refer to another hospital',
            tone: CapsuleTone.white,
            onPressed: busy ? null : () => unawaited(_refer(a)),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final a = hs?.admission(widget.admission ?? svc.open ?? 'a1');
    final role = hs != null && hs.live ? hs.role : widget.role;
    return DetailScaffold(
      title: a == null ? 'Discharge' : a.name,
      hero: a == null
          ? null
          : Stacked([
              Txt.sub('${a.ward}, bed ${a.bed} · ${a.doctor} · ${a.payer}', muted: true),
              Txt.sub('“${a.reason}”', muted: true),
              Txt.sub(
                hs!.links[a.id]?.status == 'linked'
                    ? 'They see these steps in their app as they’re ticked.'
                    : 'These steps reach their app once they link their stay with a code from the desk.',
                muted: true,
              ),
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
                trailing: a.done[b] == null && (role == b.owner || role == OsRole.admin)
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
          ..._stay(context, hs!, a, role),
        ],
      ],
      action: a == null
          ? null
          : a.readyToGo && (role == OsRole.doctor || role == OsRole.admin)
          ? dock('Discharge them', () async {
              if (await osAsk(
                context,
                'Discharge ${a.name}?',
                'Nothing holds them now. Their bed goes to be cleaned.',
                'Discharge',
              )) {
                await act(() => svc.work(OsWork.discharge(a.id)));
              }
            })
          : a.done[Blocker.bill] != null || role != OsRole.billing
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

  bool _bills(OsHospital hs) => !hs.live || hs.role == OsRole.billing || hs.role == OsRole.admin;

  Future<void> _add(String admission) async {
    final kind = await osPick(context, 'Add', [('A line on the bill', 'line'), ('A deposit they paid', 'deposit')]);
    if (kind == null || !mounted) return;
    final f = await osForm(
      context,
      kind == 'line' ? 'A line' : 'A deposit',
      kind == 'line' ? 'From your own rate plan, in rupees.' : 'As they paid it, in rupees.',
      [
        if (kind == 'line') const OsField('What it is', hint: 'General ward, a day'),
        const OsField('Amount', number: true),
      ],
      'Add it',
    );
    if (f == null) return;
    final v = osPaise(f.last);
    await act(
      () async => v == null || v == 0
          ? const OsAnswer.no('field_invalid')
          : svc.work(kind == 'line' ? OsWork.billLine(admission, f[0], v) : OsWork.deposit(admission, v)),
    );
  }

  Future<void> _remove(OsBill b) async {
    final id = await osPick(context, 'Take which line off', [
      for (final l in b.lines)
        if (l.id != null) ('${l.name} · ${rupees(l.paise)}', l.id!),
    ]);
    if (id == null) return;
    await act(() => svc.work(OsWork.billLineRemove(id)));
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    return DetailScaffold(
      title: 'Billing',
      hero: Txt.sub(
        hs != null && hs.live
            ? 'One running bill for each stay, line by line as your desk adds it. Most care is exempt from GST; add '
                  'it only where the law says.'
            : 'One bill a patient sees in their app as it runs. Most care is exempt from GST; it’s added only '
                  'where the law says.',
        muted: true,
      ),
      action: hs == null || !_bills(hs)
          ? null
          : () {
              final open = [
                for (final a in hs.admissions)
                  if (hs.bills[a.id] == null) a,
              ];
              return open.isEmpty
                  ? null
                  : dock('Start a bill', () async {
                      final a = await osPick(context, 'Whose stay', [
                        for (final a in open) ('${a.name} · ${a.ward}, bed ${a.bed}', a.id),
                      ]);
                      if (a != null) await _add(a);
                    });
            }(),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null && hs.live && hs.bills.isEmpty)
          const Txt.sub('No bills yet. Add a stay’s first line below.', muted: true),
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
                  if (!b.finalised && _bills(hs)) ...[
                    CapsuleButton(
                      label: 'Add a line or a deposit',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy ? null : () => unawaited(_add(b.admission)),
                    ),
                    if (b.lines.any((l) => l.id != null))
                      CapsuleButton(
                        label: 'Take a line off',
                        tone: CapsuleTone.white,
                        expand: true,
                        onPressed: busy ? null : () => unawaited(_remove(b)),
                      ),
                  ],
                  if (!b.finalised &&
                      (hs.role == OsRole.insurance || !hs.live) &&
                      (hs.admission(b.admission)?.insured ?? false))
                    CapsuleButton(
                      label: 'The insurer’s share',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy
                          ? null
                          : () async {
                              final f = await osForm(
                                context,
                                'The insurer’s share',
                                'As the insurer approved it, in rupees.',
                                const [OsField('Amount', number: true)],
                                'Save',
                              );
                              final v = f == null ? null : osPaise(f[0]);
                              if (f == null) return;
                              await act(
                                () async => v == null
                                    ? const OsAnswer.no('field_invalid')
                                    : svc.work(OsWork.insurerShare(b.admission, v)),
                              );
                            },
                    ),
                  if (!b.finalised && _bills(hs))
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

  /// The policy's facts as the insurer's papers say them; the flags are worked out from these.
  Future<void> _details(String admission, OsClaim? c) async {
    final hs = h;
    if (hs == null) return;
    String r(int p) => p == 0 ? '' : (p / 100).toStringAsFixed(0);
    final start = hs.today.subtract(Duration(days: c?.policyDays ?? 0));
    final f = await osForm(context, 'The claim', 'As the policy and the bill say them, in rupees.', [
      OsField(
        'Policy started (day/month/year)',
        initial: c == null ? null : '${start.day}/${start.month}/${start.year}',
      ),
      OsField('Room, a day', initial: c == null ? null : r(c.roomPaise), number: true),
      OsField('The policy’s room limit, a day', initial: c == null ? null : r(c.roomLimitPaise), number: true),
      OsField('Sum insured left', initial: c == null ? null : r(c.sumLeftPaise), number: true),
      OsField('Their co-payment %', initial: '${c?.copayPct ?? 0}', number: true),
      OsField('An accident? (yes or no)', initial: (c?.accident ?? false) ? 'yes' : 'no'),
      OsField('A second policy, claimed after', initial: c?.second),
    ], 'Save');
    if (f == null) return;
    final day = osDate(f[0]);
    final room = osPaise(f[1]), limit = osPaise(f[2]), left = osPaise(f[3]), copay = osInt(f[4]);
    await act(
      () async => day == null || room == null || limit == null || left == null || copay == null
          ? const OsAnswer.no('field_invalid')
          : svc.work(
              OsWork.claim(
                admission: admission,
                policyStart: day,
                roomPaise: room,
                roomLimitPaise: limit,
                sumLeftPaise: left,
                accident: f[5].toLowerCase().startsWith('y'),
                copayPct: copay,
                second: f[6].isEmpty ? null : f[6],
              ),
            ),
    );
  }

  Future<void> _papers(OsClaim c) async {
    final paper = await osPick(context, 'Tap a paper to tick or untick it', [
      for (final p in claimPapers) ('${c.papers.contains(p) ? '✓ ' : ''}$p', p),
    ]);
    if (paper == null) return;
    await act(() => svc.work(OsWork.paper(c.id, paper, !c.papers.contains(paper))));
  }

  Future<void> _send(OsClaim c) async {
    final flags = claimFlags(c);
    if (flags.isNotEmpty &&
        !await osAsk(context, 'Send it with these noted?', flags.join('\n'), 'Send with these noted')) {
      return;
    }
    if (h?.live ?? false) {
      if (!mounted ||
          !await osAsk(
            context,
            'Sent the pack yourself?',
            'Until NHCX, your desk sends the pack to the insurer. Mark it sent once it has gone; it can’t change after.',
            'It’s sent',
          )) {
        return;
      }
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
      action: hs == null || (hs.live && hs.role != OsRole.insurance && hs.role != OsRole.admin)
          ? null
          : () {
              final open = [
                for (final a in hs.admissions)
                  if (a.insured && !hs.claims.any((c) => c.admission == a.id)) a,
              ];
              return open.isEmpty
                  ? null
                  : dock('Start a claim', () async {
                      final a = await osPick(context, 'Whose stay', [
                        for (final a in open) ('${a.name} · ${a.payer}', a.id),
                      ]);
                      if (a != null) await _details(a, null);
                    });
            }(),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null && hs.live && hs.claims.isEmpty)
          const Txt.sub('No claims yet. Start one for a stay an insurer pays for.', muted: true),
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
                  OsLine('Papers', '${c.papers.length} of ${claimPapers.length}'),
                  for (final f in claimFlags(c)) Txt.sub(f),
                  if (claimFlags(c).isEmpty) const Txt.sub('Nothing flagged.', muted: true),
                  if (c.sent == null) ...[
                    CapsuleButton(
                      label: 'Papers in the pack',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy ? null : () => unawaited(_papers(c)),
                    ),
                    CapsuleButton(
                      label: 'Change the details',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy ? null : () => unawaited(_details(c.admission, c)),
                    ),
                    CapsuleButton(
                      label: hs.live ? 'Mark it sent' : 'Send the claim',
                      expand: true,
                      busy: busy,
                      onPressed: () => unawaited(_send(c)),
                    ),
                  ],
                ], gap: 6),
              ),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS15

/// Doctors, nurses, emergency staff and the admin read why someone came, the crew's note and the medical ID; the desk
/// sees who and when (the server keeps it so; AE-03).
bool osClinical(OsRole r) => {OsRole.admin, OsRole.er, OsRole.doctor, OsRole.nurse}.contains(r);

/// OS15's words for ambulances coming (AE-03 … AE-05).
abstract final class OsErWords {
  static String count(int n) => switch (n) {
    0 => 'No ambulance on the way',
    1 => '1 ambulance on the way',
    _ => '$n ambulances on the way',
  };

  static String coming(OsAmbulanceIn a, DateTime now) {
    if (a.handedAt != null) return '${a.service} handed over ${a.name}';
    final m = a.minutesFrom(now);
    return m == 0 ? '${a.service}, due now' : '${a.service}, about ${OsWords.minutes(m)} away';
  }

  static String who(OsAmbulanceIn a) => 'Bringing ${a.name}${a.age == null ? '' : ', ${a.age}'}';
  static String due(OsAmbulanceIn a, DateTime now) => a.handedAt != null
      ? 'Handed over at ${OsWords.time(a.handedAt!)}'
      : a.minutesFrom(now) == 0
      ? 'Due now'
      : 'Due ${OsWords.time(a.dueAt)}, their estimate';
  static String vehicle(OsAmbulanceIn a) =>
      [a.service, ?a.vehicle, ?a.kind, if (a.crew case final c?) 'crew: $c'].join(' · ');
  static String card(OsAmbCard c) => [
    'Medical ID: ${c.blood ?? 'blood group not given'}',
    c.allergies.isEmpty ? 'no allergies given' : 'allergic to ${c.allergies.join(', ')}',
    if (c.conditions.isNotEmpty) c.conditions.join(', '),
  ].join(' · ');
  static const noCard = 'They didn’t share their medical ID.';
  static const als = 'They asked for advanced life support.';
  static String ready(OsAmbulanceIn a) =>
      'You said you’re ready${a.seenBy == null ? '' : ' (${a.seenBy})'} at ${OsWords.time(a.seenAt!)}. The crew sees it.';
  static const readyButton = 'We’re ready';
  static const here = 'They’re here';
  static const none =
      'No ambulance on ApneDoctors is coming right now. A crew bringing someone here shows here when '
      'they leave, with their note.';
  static const ageAsk = 'How old?';
  static const ageLine = 'The crew didn’t say. As they or their people give it.';
}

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
    if (bed == null || !mounted) return;
    if (!hs.live) {
      await act(() => svc.erToBed(e.id, bed));
      return;
    }
    final f = await osForm(context, 'To a bed', 'The admission is made with these; why in the doctor’s words.', [
      OsField('Under', initial: hs.role == OsRole.doctor ? hs.me : null, hint: 'Dr …'),
      OsField('Why, as the doctor wrote it', initial: e.words, long: true),
      const OsField('Who pays', initial: 'Self'),
    ], 'Move them');
    if (f == null) return;
    await act(() => svc.erToBed(e.id, bed, doctor: f[0], reason: f[1], payer: f[2].isEmpty ? 'Self' : f[2]));
  }

  Future<void> _here(OsAmbulanceIn a) async {
    final level = await osPick(context, 'Triage level for ${a.name}, your hospital’s scale', [
      for (var i = 1; i <= 5; i++) ('Level $i${i == 1 ? ', most urgent' : ''}', i),
    ]);
    if (level == null || !mounted) return;
    int? age;
    if (a.age == null) {
      final f = await osForm(context, OsErWords.ageAsk, OsErWords.ageLine, const [
        OsField('Age', number: true),
      ], 'Put them on the board');
      if (f == null) return;
      age = osInt(f[0]);
      if (age == null) {
        await act(() async => const OsAnswer.no('field_invalid'));
        return;
      }
    }
    await act(() => svc.work(OsWork.erReceive(a.id, level, age: age)));
  }

  Widget _coming(OsAmbulanceIn a, OsHospital hs) {
    final clinical = osClinical(hs.role);
    return PorcelainCard(
      child: Stacked([
        StatePill(OsErWords.due(a, hs.now), tone: Tone.now),
        Txt.row(OsErWords.who(a)),
        Txt.sub(OsErWords.vehicle(a), muted: true),
        if (clinical && a.note != null) Txt.sub('“${a.note}”'),
        if (clinical) Txt.caption(a.card == null ? OsErWords.noCard : OsErWords.card(a.card!)),
        if (a.als) const Txt.caption(OsErWords.als),
        if (a.seenAt != null) Txt.caption(OsErWords.ready(a)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CapsuleButton(
              label: OsErWords.here,
              tone: CapsuleTone.white,
              onPressed: busy ? null : () => unawaited(_here(a)),
            ),
            if (a.seenAt == null && clinical)
              CapsuleButton(
                label: OsErWords.readyButton,
                tone: CapsuleTone.white,
                onPressed: busy ? null : () => unawaited(act(() => svc.work(OsWork.erReady(a.id)))),
              ),
          ],
        ),
      ], gap: 6),
    );
  }

  Future<void> _arrived() async {
    final level = await osPick(context, 'Triage level, your hospital’s scale', [
      for (var i = 1; i <= 5; i++) ('Level $i${i == 1 ? ', most urgent' : ''}', i),
    ]);
    if (level == null || !mounted) return;
    final f = await osForm(context, 'Arrived', 'As they or their people give it.', const [
      OsField('Their name'),
      OsField('Age', number: true),
      OsField('What brought them, in their words', long: true),
    ], 'Add them');
    if (f == null) return;
    final age = osInt(f[1]);
    await act(
      () async => age == null ? const OsAnswer.no('field_invalid') : svc.work(OsWork.erAdd(f[0], age, level, f[2])),
    );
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
              '${er.length} here · ${OsErWords.count(hs.ambulances.length).toLowerCase()} · '
              '${hs.bedsIn(BedState.free)} beds free. Triage uses your hospital’s own scale, 1 most urgent.',
              muted: true,
            ),
      action:
          hs == null ||
              (hs.live && !{OsRole.admin, OsRole.er, OsRole.doctor, OsRole.nurse, OsRole.reception}.contains(hs.role))
          ? null
          : dock('Someone arrived', _arrived),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null) ...[
          if (hs.ambulances.isEmpty)
            const Txt.sub(OsErWords.none, muted: true)
          else
            Section('On the way', child: Stacked([for (final a in hs.ambulances) _coming(a, hs)], gap: 12)),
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
              onTap: !hs.live || busy
                  ? null
                  : () async {
                      if (await osAsk(
                        context,
                        '${e.name} left?',
                        'Home, another hospital, or they chose to go.',
                        'They left',
                      )) {
                        await act(() => svc.work(OsWork.erLeft(e.id)));
                      }
                    },
            ),
        ],
      ],
    );
  }
}
