// ApneDoctors OS, each role's work on the phone (deep 15 and what hospitals buy HMS and CRM software for): OS5 the
// doctor console, OS6 nursing and the handover, OS8 the OT day, OS9 the lab desk, OS10 radiology, OS11 the hospital
// pharmacy, OS16 referrals, OS17 staff and rosters, OS18 stores, OS19 management, OS20 settings, OS21 patient
// enquiries, OS22 consent forms, OS23 the help desk, OS24 cost estimates, OS25 attendance, OS26 who looked.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/apnedoctors_os/apnedoctors_os.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';
import 'os_kit.dart';

const _part = 'Each role’s work';

ScreenEntry _e(String id, String name, WidgetBuilder b) => osEntry(_part, id, name, b);

final List<ScreenEntry> osWorkScreens = [
  _e('OS5', 'Doctor console', (c) => const OsConsolePage()),
  _e('OS6', 'Nursing', (c) => const OsNursingPage()),
  _e('OS6-handover', 'Nursing: the handover for one patient', (c) => const OsHandoverPage()),
  _e('OS8', 'OT schedule', (c) => const OsOtPage()),
  _e('OS9', 'Lab desk', (c) => const OsLabPage()),
  _e('OS10', 'Radiology', (c) => const OsRadiologyPage()),
  _e('OS11', 'Hospital pharmacy', (c) => const OsPharmacyPage()),
  _e('OS16', 'Referrals', (c) => const OsReferralsPage()),
  _e('OS17', 'Staff and rosters', (c) => const OsStaffPage()),
  _e('OS18', 'Stores', (c) => const OsStoresPage()),
  _e('OS19', 'Management', (c) => const OsManagementPage()),
  _e('OS20', 'Hospital settings', (c) => const OsSettingsPage()),
  _e('OS21', 'Patient enquiries', (c) => const OsEnquiriesPage()),
  _e('OS22', 'Consent forms', (c) => const OsConsentPage()),
  _e('OS23', 'Help desk', (c) => const OsHelpDeskPage()),
  _e('OS24', 'Cost estimates', (c) => const OsEstimatePage()),
  _e('OS25', 'Attendance', (c) => const OsAttendancePage()),
  _e('OS26', 'Who looked', (c) => const OsAuditPage()),
];

/// A detail page that reads the hospital as [role] and builds its sections from it.
abstract class OsPage extends StatefulWidget {
  const OsPage({super.key});
  OsRole get role;
  String get title;
  String? get hero => null;
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s);
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) => null;

  @override
  State<OsPage> createState() => OsPageState();
}

class OsPageState extends State<OsPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(widget.role);
  }

  void run(Future<OsAnswer<bool>> Function() f) => unawaited(act(f));

  @override
  Widget build(BuildContext context) {
    final hs = h;
    return DetailScaffold(
      title: widget.title,
      hero: widget.hero == null ? null : Txt.sub(widget.hero!, muted: true),
      sections: [?waiting(), refusalLine(), if (hs != null) ...widget.body(context, hs, this)],
      action: hs == null ? null : widget.dock(context, hs, this),
    );
  }
}

String _news(OsVitals v) {
  final s = news2(v);
  return 'NEWS2 ${s.total} · ${news2Band(s.total, s.anyThree)}';
}

// ------------------------------------------------------------------------------------------------------------- OS5

class OsConsolePage extends OsPage {
  const OsConsolePage({super.key});
  @override
  OsRole get role => OsRole.doctor;
  @override
  String get title => 'Your ward round';
  @override
  String get hero => 'Your patients in the hospital, their latest vitals as numbers and what holds each going home.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final mine = h.admissions.where((a) => a.doctor == h.me).toList();
    // the live hospital: the doctor's name is typed at the desk, so everyone in is listed after the doctor's own
    final others = h.live ? h.admissions.where((a) => a.doctor != h.me).toList() : const <OsAdmission>[];
    Widget card(OsAdmission a) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PorcelainCard(
        child: Stacked([
          Txt.row('${a.name}, ${a.age} · ${a.ward}, bed ${a.bed}'),
          Txt.sub('“${a.reason}”', muted: true),
          if (h.vitals[a.id]?.firstOrNull case final v?) Txt.sub('${_news(v)} at ${OsWords.time(v.at)}'),
          for (final x in h.samples.where((x) => x.admission == a.id && x.critical != null)) ...[
            Txt.row('Critical value: ${x.test}'),
            Txt.sub('${x.critical}, as the lab printed it. You decide what happens next.'),
            CapsuleButton(
              label: 'I’ve seen it',
              tone: CapsuleTone.white,
              expand: true,
              onPressed: s.busy ? null : () => s.run(() => s.svc.work(OsWork.seen(x.id))),
            ),
          ],
          Txt.sub(
            a.readyToGo ? 'Ready to go home' : 'Held by: ${a.blockers.map((b) => b.label.toLowerCase()).join(', ')}',
            muted: true,
          ),
          CapsuleButton(
            label: 'Orders and more',
            tone: CapsuleTone.white,
            expand: true,
            onPressed: s.busy ? null : () => unawaited(_round(context, h, s, a)),
          ),
        ], gap: 4),
      ),
    );
    return [
      if (h.live && h.admissions.isEmpty) const Txt.sub('Nobody is in a bed yet.', muted: true),
      for (final a in mine) card(a),
      if (others.isNotEmpty) Section('Everyone in', child: Stacked([for (final a in others) card(a)], gap: 0)),
      Section(
        'Write',
        child: Stacked([
          ListRow(
            leading: const OsCircle(RisoGlyph.records),
            title: 'Open the pad',
            subtitle: 'The same pad as your clinic: orders, prescriptions, the discharge summary',
            onTap: () => to(context, 'P12'),
          ),
          const SoonCard(
            title: 'The scribe and your ward’s order sets',
            line: 'Speak your round and check the note; it switches on with ApneDoctors’ private AI.',
          ),
        ], gap: 8),
      ),
    ];
  }

  /// One patient's orders: a medicine order exactly as the doctor writes it, a test, a scan, the day home, discharge.
  Future<void> _round(BuildContext context, OsHospital h, OsPageState s, OsAdmission a) async {
    final what = await osPick(context, a.name, [
      ('Write a medicine order', 'dose'),
      ('Ask for a test', 'sample'),
      ('Ask for a scan', 'study'),
      ('Change the expected day home', 'home'),
      ('Their way home', 'way'),
      if (a.readyToGo) ('Discharge them', 'discharge'),
    ]);
    if (what == null || !context.mounted) return;
    switch (what) {
      case 'dose':
        final f = await osForm(
          context,
          'A medicine order',
          'Exactly as you write it; the nurse ticks each dose as given. We never fill in a dose.',
          const [
            OsField('The order', hint: 'Medicine, dose, route, as you write it', long: true),
            OsField('Due at', hint: '14:30 (today; tomorrow if it has passed)'),
          ],
          'Add the order',
        );
        if (f == null) return;
        final m = RegExp(r'^(\d{1,2})[:.](\d{2})$').firstMatch(f[1]);
        final hh = int.tryParse(m?[1] ?? ''), mm = int.tryParse(m?[2] ?? '');
        if (hh == null || mm == null || hh > 23 || mm > 59) {
          s.run(() async => const OsAnswer.no('field_invalid'));
          return;
        }
        var due = DateTime(h.now.year, h.now.month, h.now.day, hh, mm);
        if (due.isBefore(h.now.subtract(const Duration(hours: 1)))) due = due.add(const Duration(days: 1));
        s.run(() => s.svc.work(OsWork.dose(a.id, f[0], due)));
      case 'sample':
        final f = await osForm(context, 'A test', 'The lab sees it on its desk.', const [
          OsField('Test', hint: 'As you write it'),
        ], 'Ask for it');
        if (f == null) return;
        s.run(() => s.svc.work(OsWork.sample(a.id, f[0])));
      case 'study':
        final f = await osForm(context, 'A scan', 'Radiology sees it by your urgency.', const [
          OsField('Study', hint: 'Chest X-ray, as you write it'),
        ], 'Next');
        if (f == null || !context.mounted) return;
        final u = await osPick(context, 'How urgent', [for (final u in Urgency.values) (u.label, u)]);
        if (u == null) return;
        s.run(() => s.svc.work(OsWork.study(a.id, f[0], u)));
      case 'home':
        final f = await osForm(context, 'Expected day home', 'In days from today.', const [
          OsField('Days', hint: '2', number: true),
        ], 'Save');
        final n = f == null ? null : osInt(f[0]);
        if (f == null) return;
        if (n == null || n < 0 || n > 365) {
          s.run(() async => const OsAnswer.no('field_invalid'));
          return;
        }
        s.run(() => s.svc.work(OsWork.expectedHome(a.id, h.today.add(Duration(days: n)))));
      case 'way':
        s.svc.open = a.id;
        to(context, 'OS12');
      case 'discharge':
        if (await osAsk(
          context,
          'Discharge ${a.name}?',
          'Nothing holds them now. Their bed goes to be cleaned.',
          'Discharge',
        )) {
          s.run(() => s.svc.work(OsWork.discharge(a.id)));
        }
    }
  }
}

// ------------------------------------------------------------------------------------------------------------- OS6

class OsNursingPage extends OsPage {
  const OsNursingPage({super.key});
  @override
  OsRole get role => OsRole.nurse;
  @override
  String get title => 'Your patients';
  @override
  String get hero =>
      'Early warning scores are NEWS2 (Royal College of Physicians, 2017) worked out from the vitals you took, '
      'with their published bands. The nurse and doctor decide.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    // the nurse's own unit, set by the admin; with none set, everyone in the hospital
    final ward = h.myUnit ?? h.staff.where((x) => x.name == h.me).firstOrNull?.unit ?? (h.live ? null : 'Ward 2');
    final mine = ward == null || ward.isEmpty
        ? h.admissions
        : h.admissions.where((a) => a.ward == ward || (!h.live && a.ward == 'ICU')).toList();
    return [
      if (h.live && mine.isEmpty)
        Txt.sub(ward == null ? 'Nobody is in a bed yet.' : 'Nobody is in a bed on $ward yet.', muted: true),
      for (final a in mine)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              Txt.row('${a.name} · ${a.ward}, bed ${a.bed}'),
              if (h.vitals[a.id]?.firstOrNull case final v?) ...[
                Txt.sub(_news(v)),
                Txt.sub(
                  'At ${OsWords.time(v.at)}: breathing ${v.resp}, saturation ${v.spo2}%${v.oxygen ? ' on oxygen' : ''}, '
                  'pressure ${v.systolic}, pulse ${v.pulse}, ${v.temp.toStringAsFixed(1)} °C, ${v.avpu.label.toLowerCase()}',
                  muted: true,
                ),
              ],
              if (h.fluids.where((f) => f.admission == a.id).firstOrNull case final f?)
                Txt.sub(
                  'Fluids this shift: in ${f.inMl} ml, out ${f.outMl} ml, balance ${f.balance >= 0 ? '+' : ''}${f.balance} ml',
                  muted: true,
                ),
              for (final d in h.doses.where((d) => d.admission == a.id)) ...[
                const SizedBox(height: 6),
                Txt.row(
                  d.given == null ? 'Due ${OsWords.time(d.due)}' : 'Given ${OsWords.time(d.given!)} by ${d.givenBy}',
                ),
                Txt.sub(d.order, muted: true),
                if (d.given == null)
                  CapsuleButton(
                    label: 'Given',
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: s.busy ? null : () => s.run(() => s.svc.giveDose(d.id)),
                  ),
              ],
              CapsuleButton(
                label: 'Vitals or fluids',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: s.busy ? null : () => unawaited(_chart(context, s, a)),
              ),
              CapsuleButton(
                label: h.handovers[a.id]?.signed == null ? 'Write the handover' : 'Handover signed',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () {
                  s.svc.open = a.id;
                  to(context, 'OS6-handover');
                },
              ),
            ], gap: 6),
          ),
        ),
      Section(
        'Ask pharmacy',
        child: CapsuleButton(
          label: 'Send an indent',
          tone: CapsuleTone.white,
          expand: true,
          onPressed: s.busy
              ? null
              : () async {
                  final f = await osForm(context, 'An indent', 'What your ward needs from pharmacy, one item a line.', [
                    OsField('Ward', initial: ward ?? h.wards.firstOrNull?.name ?? ''),
                    const OsField('Items', hint: 'One a line, as you’d write it', long: true),
                  ], 'Send it');
                  if (f == null) return;
                  s.run(() => s.svc.work(OsWork.indent(f[0], f[1].split('\n'))));
                },
        ),
      ),
    ];
  }

  /// Vitals exactly as taken (NEWS2 is worked out from them), or fluids in and out.
  Future<void> _chart(BuildContext context, OsPageState s, OsAdmission a) async {
    final what = await osPick(context, a.name, [('Vitals as you took them', 'v'), ('Fluids in and out', 'f')]);
    if (what == null || !context.mounted) return;
    if (what == 'f') {
      final f = await osForm(context, 'Fluids', 'In millilitres, since you last wrote them.', const [
        OsField('In (ml)', number: true),
        OsField('Out (ml)', number: true),
      ], 'Save');
      if (f == null) return;
      final i = f[0].isEmpty ? 0 : osInt(f[0]), o = f[1].isEmpty ? 0 : osInt(f[1]);
      s.run(
        () async => i == null || o == null ? const OsAnswer.no('field_invalid') : s.svc.work(OsWork.fluids(a.id, i, o)),
      );
      return;
    }
    final f = await osForm(
      context,
      'Vitals',
      'As you took them. NEWS2 is worked out from these; you and the doctor decide.',
      const [
        OsField('Breaths a minute', number: true),
        OsField('Saturation %', number: true),
        OsField('Systolic pressure', number: true),
        OsField('Pulse', number: true),
        OsField('Temperature °C', number: true),
      ],
      'Next',
    );
    if (f == null || !context.mounted) return;
    final r = osInt(f[0]), sp = osInt(f[1]), sys = osInt(f[2]), pu = osInt(f[3]);
    final t = double.tryParse(f[4].replaceAll(',', '.'));
    if (r == null || sp == null || sys == null || pu == null || t == null) {
      s.run(() async => const OsAnswer.no('field_invalid'));
      return;
    }
    final oxygen = await osPick(context, 'On oxygen?', [('No, room air', false), ('Yes, on oxygen', true)]);
    if (oxygen == null || !context.mounted) return;
    final avpu = await osPick(context, 'How they responded', [for (final x in Avpu.values) (x.label, x)]);
    if (avpu == null) return;
    final v = OsVitals(
      at: DateTime.now(),
      resp: r,
      spo2: sp,
      oxygen: oxygen,
      systolic: sys,
      pulse: pu,
      temp: t,
      avpu: avpu,
    );
    s.run(() => s.svc.work(OsWork.vitals(a.id, v)));
  }
}

/// The shift handover for one patient in SBAR, drafted from the chart by fixed rules; the nurse writes the
/// recommendation and signs it.
class OsHandoverPage extends OsPage {
  const OsHandoverPage({super.key, this.admission});

  /// The patient whose handover this is; null opens the one tapped (the sample's own otherwise).
  final String? admission;
  @override
  OsRole get role => OsRole.nurse;
  @override
  String get title => 'Handover';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final a = h.admission(admission ?? s.svc.open ?? 'a5');
    if (a == null) return [const Txt.sub('Pick a patient on your patients’ page first.', muted: true)];
    final v = h.vitals[a.id]?.firstOrNull;
    final ho = h.handovers[a.id];
    return [
      Txt.row('${a.name}, ${a.age} · ${a.ward}, bed ${a.bed}'),
      const SizedBox(height: 8),
      const Txt.sub('Drafted from the chart. Check every line; write your recommendation; sign it.', muted: true),
      Section(
        'Situation',
        child: Txt('In since ${OsWords.dayTime(a.admitted, h.now)} under ${a.doctor}: “${a.reason}”.'),
      ),
      Section('Background', child: Txt('${a.dept}. Paying: ${a.payer}. Expected home ${OsWords.day(a.expectedHome)}.')),
      Section(
        'Assessment',
        child: Txt(
          v == null
              ? 'No vitals this shift.'
              : '${_news(v)} at ${OsWords.time(v.at)} (breathing ${v.resp}, saturation ${v.spo2}%${v.oxygen ? ' on oxygen' : ''}, '
                    'pressure ${v.systolic}, pulse ${v.pulse}, ${v.temp.toStringAsFixed(1)} °C).',
        ),
      ),
      Section(
        'Recommendation',
        child: Txt(
          ho?.signed == null
              ? 'Yours to write.'
              : '${ho!.recommendation} (signed by ${ho.signedBy}, ${OsWords.time(ho.signed!)})',
        ),
      ),
    ];
  }

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) {
    final id = admission ?? s.svc.open ?? 'a5';
    if (h.admission(id) == null || h.handovers[id]?.signed != null) return null;
    return CapsuleButton(
      label: 'Write the recommendation and sign',
      large: true,
      expand: true,
      busy: s.busy,
      onPressed: () async {
        final w = await osWords(
          context,
          'Your recommendation',
          'For the nurse taking over. Your words only.',
          'What to watch, what’s due',
          'Sign the handover',
        );
        if (w == null) return;
        s.run(() => s.svc.signHandover(id, w));
      },
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- OS8

class OsOtPage extends StatefulWidget {
  const OsOtPage({super.key});

  @override
  State<OsOtPage> createState() => _OsOtPageState();
}

class _OsOtPageState extends State<OsOtPage> with OsRead {
  @override
  void initState() {
    super.initState();
    startOs(OsRole.ot);
  }

  bool _isDay(OsCase c, DateTime d) => (c.day ?? DateTime(d.year, d.month, d.day)) == d;

  List<Widget> _day(OsHospital hs, String label, DateTime d) {
    final plan = otPlan([
      for (final c in hs.cases)
        if (_isDay(c, d)) c,
    ], DateTime(d.year, d.month, d.day, 9));
    final approvedBy = hs.otApproved[d];
    final manager = hs.role == OsRole.ot || !hs.live;
    return [
      Section(
        label,
        child: Stacked([
          if (plan.isEmpty) const Txt.sub('Nothing planned yet.', muted: true),
          for (final room in {for (final x in plan) x.c.room}) ...[
            Txt.row(room),
            for (final x in plan.where((x) => x.c.room == room))
              PorcelainCard(
                child: Stacked([
                  Txt.row('${OsWords.time(x.start)}–${OsWords.time(x.end)} · ${x.c.procedure}'),
                  Txt.sub(
                    '${x.c.surgeon} · ${x.c.patient} · ${x.c.state.label}${x.c.past.isEmpty ? ' · no past times yet: 60 min to start' : ' · from their last ${x.c.past.length}: ${x.c.past.join(', ')} min'}',
                    muted: true,
                  ),
                  if (manager && x.c.state == CaseState.planned) ...[
                    CapsuleButton(
                      label: 'In theatre now',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy
                          ? null
                          : () => unawaited(act(() => svc.work(OsWork.otState(x.c.id, 'in_theatre')))),
                    ),
                    CapsuleButton(
                      label: 'Take it off the list',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy
                          ? null
                          : () async {
                              if (await osAsk(
                                context,
                                'Take it off?',
                                '${x.c.procedure} for ${x.c.patient}.',
                                'Take it off',
                              )) {
                                await act(() => svc.work(OsWork.otState(x.c.id, 'cancelled')));
                              }
                            },
                    ),
                  ],
                  if (manager && x.c.state == CaseState.inTheatre)
                    CapsuleButton(
                      label: 'Done',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: busy ? null : () => unawaited(act(() => svc.work(OsWork.otState(x.c.id, 'done')))),
                    ),
                ], gap: 6),
              ),
          ],
          if (approvedBy != null) Txt.sub('Approved by $approvedBy. Everyone on the list can see it.', muted: true),
          if (approvedBy == null && plan.isNotEmpty && manager)
            CapsuleButton(
              label: 'Approve $label',
              tone: CapsuleTone.white,
              expand: true,
              busy: busy,
              onPressed: () => unawaited(act(() => svc.approveOt(d))),
            ),
        ], gap: 8),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final today = hs?.today ?? DateTime(2026, 12, 24);
    return DetailScaffold(
      title: 'OT schedule',
      hero: const Txt.sub(
        'Each case’s length is that surgeon’s own middle time for it, with 20 minutes to clean between. '
        'A proposal: the OT manager approves.',
        muted: true,
      ),
      sections: [
        ?waiting(),
        refusalLine(),
        if (hs != null) ...[..._day(hs, 'today', today), ..._day(hs, 'tomorrow', today.add(const Duration(days: 1)))],
      ],
      action: hs == null || !(hs.role == OsRole.ot || hs.role == OsRole.doctor || !hs.live)
          ? null
          : CapsuleButton(
              label: 'Add a case',
              large: true,
              expand: true,
              busy: busy,
              onPressed: () async {
                // someone in a bed: their theatre steps reach their app once their stay is linked
                final who = await osPick(context, 'Who is it for?', [
                  for (final a in hs.admissions) ('${a.name} · ${a.ward}, bed ${a.bed}', a.id),
                  ('Someone not in a bed', ''),
                ]);
                if (who == null || !context.mounted) return;
                final f = await osForm(context, 'A case', 'Adding one asks the OT manager to approve that day again.', [
                  const OsField('Today or tomorrow', initial: 'today'),
                  const OsField('Theatre', hint: 'OT 1'),
                  OsField('Surgeon', initial: hs.role == OsRole.doctor ? hs.me : null),
                  const OsField('Procedure', hint: 'As the surgeon writes it'),
                  if (who.isEmpty) const OsField('Patient', hint: 'Their name'),
                ], 'Add it');
                if (f == null) return;
                final day = f[0].toLowerCase().startsWith('tom') ? today.add(const Duration(days: 1)) : today;
                await act(
                  () => svc.work(
                    who.isEmpty
                        ? OsWork.otCase(day, f[1], f[2], f[3], f[4])
                        : OsWork.otBook(who, day, f[1], f[2], f[3]),
                  ),
                );
              },
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- OS9, OS10

class OsLabPage extends OsPage {
  const OsLabPage({super.key});
  @override
  OsRole get role => OsRole.lab;
  @override
  String get title => 'Lab desk';
  @override
  String get hero => 'Samples from the wards. A critical value goes to the ward doctor first, then up the chain.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final order = [...h.samples]..sort((a, b) => (a.critical == null ? 1 : 0).compareTo(b.critical == null ? 1 : 0));
    const next = {'ordered': 'collected', 'collected': 'received', 'received': 'resulted'};
    const verb = {'collected': 'Collected', 'received': 'It’s at the lab', 'resulted': 'Result in'};
    final lab = h.role == OsRole.lab || !h.live;
    return [
      if (h.live && order.isEmpty) const Txt.sub('No samples asked for yet.', muted: true),
      for (final x in order)
        PorcelainCard(
          child: Stacked([
            Row(
              children: [
                Expanded(child: Txt.row('${x.test} · ${x.patient}')),
                if (x.critical != null) const StatePill('Critical', tone: Tone.error),
              ],
            ),
            Txt.sub(
              '${x.ward} · ${sampleStateLabel(x.state)}${x.critical == null ? '' : ' · ${x.critical}, as printed'}'
              '${x.seenBy == null ? '' : ' · seen by ${x.seenBy}'}',
              muted: true,
            ),
            if (next[x.state] case final to? when lab || (h.role == OsRole.nurse && to == 'collected'))
              CapsuleButton(
                label: verb[to]!,
                tone: CapsuleTone.white,
                expand: true,
                onPressed: s.busy ? null : () => s.run(() => s.svc.work(OsWork.sampleState(x.id, to))),
              ),
            if (lab && x.critical == null && (x.state == 'received' || x.state == 'resulted'))
              CapsuleButton(
                label: 'A critical value',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: s.busy
                    ? null
                    : () async {
                        final w = await osWords(
                          context,
                          'A critical value',
                          'Exactly as the machine printed it. The ward doctor sees it first.',
                          'Potassium 6.8 mmol/L',
                          'Raise it',
                        );
                        if (w == null) return;
                        s.run(() => s.svc.work(OsWork.critical(x.id, w)));
                      },
              ),
          ], gap: 4),
        ),
      Section(
        'The lab’s full desk',
        child: ListRow(
          leading: const OsCircle(RisoGlyph.tube),
          title: 'Tubes, machines, quality checks and signed reports',
          subtitle: 'The same lab desk as every ApneDoctors lab',
          onTap: () => to(context, 'L1'),
        ),
      ),
    ];
  }
}

class OsRadiologyPage extends OsPage {
  const OsRadiologyPage({super.key});
  @override
  OsRole get role => OsRole.radiology;
  @override
  String get title => 'Radiology';
  @override
  String get hero => 'By the referring doctor’s urgency, each against your turnaround target.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final list = [...h.studies]
      ..sort(
        (a, b) => a.reported != b.reported
            ? (a.reported ? 1 : 0).compareTo(b.reported ? 1 : 0)
            : a.urgency.index != b.urgency.index
            ? a.urgency.index.compareTo(b.urgency.index)
            : a.asked.compareTo(b.asked),
      );
    return [
      if (h.live && list.isEmpty) const Txt.sub('No studies asked for yet.', muted: true),
      for (final x in list)
        () {
          final waited = h.now.difference(x.asked).inMinutes;
          final over = waited > x.urgency.targetMinutes;
          return ListRow(
            leading: const OsCircle(RisoGlyph.camera),
            title: '${x.urgency.label} · ${x.study} · ${x.patient}',
            subtitle: x.reported
                ? 'Reported'
                : 'Asked by ${x.by} ${OsWords.ago(x.asked, h.now)} · ${over ? 'past' : 'within'} the ${OsWords.minutes(x.urgency.targetMinutes)} target',
            trailing: x.reported || (h.live && h.role != OsRole.radiology)
                ? null
                : CapsuleButton(
                    label: 'Reported',
                    tone: CapsuleTone.white,
                    onPressed: s.busy ? null : () => s.run(() => s.svc.reportStudy(x.id)),
                  ),
          );
        }(),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------ OS11

class OsPharmacyPage extends OsPage {
  const OsPharmacyPage({super.key});
  @override
  OsRole get role => OsRole.pharmacy;
  @override
  String get title => 'Hospital pharmacy';
  @override
  String get hero => 'Indents from the wards, first expiry first out, and the registers filled from what’s dispensed.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    Section(
      'Indents',
      child: Stacked([
        if (h.live && h.indents.isEmpty) const Txt.sub('No indents waiting.', muted: true),
        for (final i in h.indents)
          PorcelainCard(
            child: Stacked([
              Txt.row(i.ward),
              for (final x in i.items) Txt.sub(x, muted: true),
              i.issued
                  ? Txt.sub('Issued${i.issuedBy == null ? '' : ' by ${i.issuedBy}'}', muted: true)
                  : CapsuleButton(
                      label: 'Issue it',
                      expand: true,
                      busy: s.busy,
                      onPressed: () => s.run(() => s.svc.issueIndent(i.id)),
                    ),
            ], gap: 4),
          ),
      ]),
    ),
    Section(
      'NDPS register',
      child: Stacked([
        const Txt.sub('Double-locked; every dose accounted for. Kept as written, never changed.', muted: true),
        for (final n in h.ndps)
          OsLine(
            n.medicine,
            '${n.opening} + ${n.received} − ${n.given}${n.destroyed > 0 ? ' − ${n.destroyed}' : ''} = ${n.balance}',
          ),
        CapsuleButton(
          label: 'Write in the register',
          tone: CapsuleTone.white,
          expand: true,
          onPressed: s.busy ? null : () => unawaited(_ndps(context, h, s)),
        ),
      ], gap: 4),
    ),
    Section(
      'More',
      child: Stacked([
        ListRow(
          leading: const OsCircle(RisoGlyph.records),
          title: 'The H1 register',
          onTap: () => to(context, 'Q5-register'),
        ),
        ListRow(leading: const OsCircle(RisoGlyph.calendar), title: 'Expiry radar', onTap: () => to(context, 'EXPIRY')),
        ListRow(
          leading: const OsCircle(RisoGlyph.capsule),
          title: 'Stock and purchase drafts',
          onTap: () => to(context, 'Q6'),
        ),
      ], gap: 8),
    ),
  ];

  /// One line of the NDPS register: the opening balance once, received, given to a named patient, or destroyed.
  Future<void> _ndps(BuildContext context, OsHospital h, OsPageState s) async {
    final kind = await osPick(context, 'What happened', [
      ('Opening balance (once)', 'opening'),
      ('Received', 'received'),
      ('Given to a patient', 'given'),
      ('Destroyed, witnessed', 'destroyed'),
    ]);
    if (kind == null || !context.mounted) return;
    final f = await osForm(context, 'The register', 'Exactly as counted.', [
      OsField('Medicine', initial: h.ndps.length == 1 ? h.ndps.first.medicine : null, hint: 'Inj. Morphine 10 mg'),
      const OsField('How many', number: true),
      if (kind == 'given') const OsField('Given to', hint: 'The patient’s name'),
    ], 'Write it in');
    if (f == null) return;
    final q = osInt(f[1]);
    s.run(
      () async => q == null
          ? const OsAnswer.no('field_invalid')
          : s.svc.work(OsWork.ndps(f[0], kind, q, patient: kind == 'given' ? f[2] : null)),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS16

class OsReferralsPage extends OsPage {
  const OsReferralsPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Referrals';
  @override
  String get hero => 'In and out. Nothing about a patient goes until they say yes on their phone.';

  Future<void> _decline(BuildContext context, OsPageState s, OsReferral r) async {
    final w = await osForm(
      context,
      'Decline this referral',
      'They and the hospital that sent it read your words.',
      const [OsField('Why', hint: 'No bed in cardiology this week; try Sterling')],
      'Decline',
    );
    if (w != null) s.run(() => s.svc.work(OsWork.referralAnswer(r.id, accept: false, words: w[0])));
  }

  Future<void> _accept(BuildContext context, OsPageState s, OsReferral r) async {
    final w = await osForm(
      context,
      'Accept this referral',
      'Say when to come, in your words. They read it in their app.',
      const [OsField('When to come', hint: 'Monday 10 am, cardiology OPD')],
      'Accept',
    );
    if (w != null) s.run(() => s.svc.work(OsWork.referralAnswer(r.id, accept: true, words: w[0])));
  }

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final role = h.live ? h.role : this.role;
    final answers = role == OsRole.admin || role == OsRole.doctor || role == OsRole.reception;
    final doctor = role == OsRole.admin || role == OsRole.doctor;
    return [
      if (h.live && h.referrals.isEmpty)
        const Txt.sub(
          'No referrals yet. Refer someone from their page once their stay is linked to their app; referrals to you '
          'arrive here once the patient says yes.',
          muted: true,
        ),
      for (final r in h.referrals)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  KindPill(label: r.incoming ? 'To you' : 'From you', palette: Porcelain.of(context).palette),
                  StatePill(osReferralState(r.state), tone: r.consent ? Tone.done : Tone.waiting),
                ],
              ),
              Txt.row('${r.patient} · ${r.incoming ? 'from' : 'to'} ${r.other}${r.city == null ? '' : ', ${r.city}'}'),
              Txt.sub('“${r.why}”', muted: true),
              Txt.sub(
                r.consent
                    ? (r.shared.isEmpty
                          ? 'They said yes. Only their name and age go.'
                          : 'They said yes to: ${r.shared.map((x) => switch (x) {
                              'summary' => 'the summary',
                              'vitals' => 'the latest vitals',
                              _ => x,
                            }).join(', ')}')
                    : 'Waiting for their yes. Nothing has gone.',
                muted: true,
              ),
              if (r.summary case final w? when r.incoming && doctor) PorcelainCard(child: Txt.sub(w)),
              if (r.answer case final w?) Txt.sub('Answer: $w', muted: true),
              if (r.incoming && r.state == 'sent' && answers)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CapsuleButton(label: 'Accept', onPressed: s.busy ? null : () => unawaited(_accept(context, s, r))),
                    CapsuleButton(
                      label: 'Decline',
                      tone: CapsuleTone.white,
                      onPressed: s.busy ? null : () => unawaited(_decline(context, s, r)),
                    ),
                  ],
                ),
              if (!r.incoming && (r.state == 'asked' || r.state == 'sent') && doctor && h.live)
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: 'Take it back',
                    tone: CapsuleTone.white,
                    onPressed: s.busy ? null : () => s.run(() => s.svc.work(OsWork.referralWithdraw(r.id))),
                  ),
                ),
            ], gap: 6),
          ),
        ),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------ OS17

/// The shift India's clock is in now.
Shift osShiftAt(DateTime t) => t.hour >= 7 && t.hour < 15
    ? Shift.morning
    : t.hour >= 15 && t.hour < 23
    ? Shift.evening
    : Shift.night;

class OsStaffPage extends OsPage {
  const OsStaffPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Staff and rosters';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final soon = h.staff.where((x) => x.expires != null && x.expires!.difference(h.today).inDays <= 90).toList();
    final now = h.live ? osShiftAt(h.now) : Shift.morning;
    return [
      Section(
        'Cover, by your rules',
        child: Stacked([
          if (h.cover.isEmpty) const Txt.sub('No cover rule yet. Set one for each ward below.', muted: true),
          for (final c in h.cover)
            () {
              final on = h.staff.where((x) => x.role == OsRole.nurse && x.unit == c.unit && x.shift == now).length;
              return OsLine(
                '${c.unit}: ${c.patients} patients, 1 nurse to ${c.patientsPerNurse}',
                '$on of ${c.nursesNeeded} on${on < c.nursesNeeded ? ' · short' : ''}',
              );
            }(),
          if (h.wards.isNotEmpty)
            CapsuleButton(
              label: 'Set a ward’s cover',
              tone: CapsuleTone.white,
              expand: true,
              onPressed: s.busy
                  ? null
                  : () async {
                      final w = await osPick(context, 'Which ward', [for (final w in h.wards) (w.name, w)]);
                      if (w == null || !context.mounted) return;
                      final f = await osForm(context, 'Cover on ${w.name}', 'Patients for each nurse on shift.', const [
                        OsField('Patients a nurse', hint: '6', number: true),
                      ], 'Save');
                      final n = f == null ? null : osInt(f[0]);
                      if (f == null) return;
                      s.run(
                        () async => n == null ? const OsAnswer.no('field_invalid') : s.svc.work(OsWork.cover(w.id, n)),
                      );
                    },
            ),
        ], gap: 4),
      ),
      Section(
        'Today',
        child: Stacked([
          for (final x in h.staff)
            ListRow(
              leading: const OsCircle(RisoGlyph.patients),
              title: x.name,
              subtitle:
                  '${x.role.label}${x.unit.isEmpty ? '' : ' · ${x.unit}'} · ${x.shift?.label ?? 'Off'}'
                  '${x.registration == null ? '' : ' · ${x.council ?? ''} ${x.registration}'}',
              onTap: s.busy ? null : () => unawaited(_person(context, h, s, x)),
            ),
        ], gap: 8),
      ),
      if (soon.isNotEmpty)
        Section(
          'Registrations running out',
          child: Stacked([
            for (final x in soon)
              OsLine(
                '${x.name} · ${x.council} ${x.registration}',
                'until ${OsWords.day(x.expires!)} ${x.expires!.year}',
              ),
          ], gap: 4),
        ),
      const Section(
        'The roster',
        child: SoonCard(
          title: 'A roster suggested from your rules',
          line: 'Shifts, leave and swaps planned to your cover rules, for you to approve. Set each person’s shift here now.',
        ),
      ),
    ];
  }

  Future<void> _person(BuildContext context, OsHospital h, OsPageState s, OsStaff x) async {
    final id = x.id ?? x.name;
    final what = await osPick(context, x.name, [
      ('Today’s shift', 'shift'),
      ('Their unit and registration', 'details'),
    ]);
    if (what == null || !context.mounted) return;
    if (what == 'shift') {
      final sh = await osPick<Shift?>(context, 'Today’s shift', [
        for (final v in Shift.values) (v.label, v),
        ('Off today', null),
      ]);
      if (!context.mounted) return;
      s.run(() => s.svc.work(OsWork.roster(id, h.today, sh)));
      return;
    }
    final f = await osForm(context, x.name, 'As printed on their registration. Their council checks it, not us.', [
      OsField('Unit', initial: x.unit, hint: 'Ward 2'),
      OsField('Council', initial: x.council, hint: 'Gujarat Nursing Council'),
      OsField('Registration number', initial: x.registration),
      OsField(
        'Valid until (day/month/year)',
        initial: x.expires == null ? null : '${x.expires!.day}/${x.expires!.month}/${x.expires!.year}',
      ),
    ], 'Save');
    if (f == null) return;
    final until = f[3].isEmpty ? null : osDate(f[3]);
    s.run(
      () async => f[3].isNotEmpty && until == null
          ? const OsAnswer.no('field_invalid')
          : s.svc.work(
              OsWork.staff(
                id,
                unit: f[0].isEmpty ? null : f[0],
                council: f[1].isEmpty ? null : f[1],
                registration: f[2].isEmpty ? null : f[2],
                expires: until,
              ),
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS18

class OsStoresPage extends OsPage {
  const OsStoresPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Stores';
  @override
  String get hero =>
      'Days left from your last four weeks’ use. Reorders are drafts: the admin approves, then you send them to your '
      'supplier.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    if (h.live && h.stock.isEmpty) const Txt.sub('Nothing in your stores yet. Add your first item.', muted: true),
    for (final x in h.stock)
      ListRow(
        leading: const OsCircle(RisoGlyph.capsule),
        title: x.name,
        subtitle:
            '${x.stock} ${x.unit} · ${x.perDay == 0 ? 'no use counted yet' : 'about ${x.daysLeft.isInfinite ? 'plenty of' : x.daysLeft.floor()} days left'}'
            '${x.planned > 0 ? ' · ${x.planned} for planned surgery' : ''}'
            '${x.draft > 0 && !x.approved ? ' · draft: order ${x.draft}' : ''}'
            '${x.approved ? ' · approved${x.approvedQty == null ? '' : ': ${x.approvedQty}'}' : ''}',
        onTap: s.busy ? null : () => unawaited(_item(context, h, s, x)),
      ),
  ];

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) =>
      h.live && !{OsRole.pharmacy, OsRole.ot}.contains(h.role)
      ? null
      : CapsuleButton(
          label: 'Add an item',
          large: true,
          expand: true,
          busy: s.busy,
          onPressed: () async {
            final f = await osForm(
              context,
              'A store item',
              'As your supplier names it, and what’s on the shelf now.',
              const [
                OsField('Item', hint: 'Suture 2-0'),
                OsField('Unit', hint: 'box'),
                OsField('On the shelf now', number: true),
              ],
              'Add it',
            );
            if (f == null) return;
            final n = osInt(f[2]);
            s.run(
              () async => n == null ? const OsAnswer.no('field_invalid') : s.svc.work(OsWork.storeItem(f[0], f[1], n)),
            );
          },
        );

  Future<void> _item(BuildContext context, OsHospital h, OsPageState s, OsStock x) async {
    final what = await osPick(context, x.name, [
      ('Received', 'received'),
      ('Used', 'used'),
      ('Counted on the shelf', 'counted'),
      if (x.draft > 0 && !x.approved && (h.role == OsRole.admin || !h.live))
        ('Approve the reorder of ${x.draft}', 'approve'),
    ]);
    if (what == null || !context.mounted) return;
    if (what == 'approve') {
      s.run(() => s.svc.approveReorder(x.id, x.draft));
      return;
    }
    final f = await osForm(context, x.name, 'How many ${x.unit}.', const [OsField('How many', number: true)], 'Save');
    final n = f == null ? null : osInt(f[0]);
    if (f == null) return;
    s.run(() async => n == null ? const OsAnswer.no('field_invalid') : s.svc.work(OsWork.storeMove(x.id, what, n)));
  }
}

// ------------------------------------------------------------------------------------------------------------ OS19

class OsManagementPage extends OsPage {
  const OsManagementPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Management';
  @override
  String get hero => 'Counts and rates only; no patient’s details.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final byDept = <String, int>{};
    if (h.live) {
      byDept.addAll(h.billed);
    } else {
      for (final b in h.bills.values) {
        final d = h.admission(b.admission)?.dept ?? 'Other';
        byDept[d] = (byDept[d] ?? 0) + b.totalPaise;
      }
    }
    final payers = <String, int>{};
    for (final a in h.admissions) {
      final k = a.payer == 'Self'
          ? 'Paying themselves'
          : a.payer == 'PM-JAY'
          ? 'Government scheme'
          : 'Insurance';
      payers[k] = (payers[k] ?? 0) + 1;
    }
    final opdWait = h.queues.isEmpty
        ? 0
        : h.queues.map((q) => q.waitMinutes).reduce((a, b) => a + b) ~/ h.queues.length;
    final enquiryReplies = [
      for (final q in h.enquiries)
        if (q.repliedAt != null) q.repliedAt!.difference(q.at).inMinutes,
    ];
    bool sameDay(DateTime a) => a.year == h.today.year && a.month == h.today.month && a.day == h.today.day;
    return [
      Section(
        h.live ? 'Billed, by department, last 30 days' : 'Billed, by department',
        child: Stacked([
          if (byDept.isEmpty) const Txt.sub('Nothing billed yet.', muted: true),
          for (final e in byDept.entries) OsLine(e.key, rupees(e.value)),
        ], gap: 4),
      ),
      Section(
        'Who pays',
        child: Stacked([
          if (payers.isEmpty) const Txt.sub('Nobody in a bed now.', muted: true),
          for (final e in payers.entries) OsLine(e.key, '${e.value} in now'),
        ], gap: 4),
      ),
      Section(
        'Waiting',
        child: Stacked([
          if (!h.live) OsLine('OPD, the middle queue', 'about ${OsWords.minutes(opdWait)}'),
          OsLine(
            'Going home today, ready',
            '${h.goingToday.where((a) => a.readyToGo).length} of ${h.goingToday.length}',
          ),
          if (enquiryReplies.isNotEmpty)
            OsLine(
              'Enquiries, time to reply',
              'middle ${(([...enquiryReplies]..sort())[enquiryReplies.length ~/ 2])} min',
            ),
        ], gap: 4),
      ),
      Section(
        'Today’s close',
        child: Stacked([
          OsLine('Admitted', '${h.admissions.where((a) => sameDay(a.admitted)).length}'),
          if (!h.live) OsLine('OPD tokens', '${h.tokens.length}'),
          OsLine('Complaints open', '${h.complaints.where((c) => c.answered == null).length}'),
        ], gap: 4),
      ),
      const Section(
        'Quality',
        child: SoonCard(
          title: 'NABH’s quality indicators',
          line: 'Infection rates, returns to the OT, patient feedback: counted from your own records as they build up.',
        ),
      ),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------ OS20

class OsSettingsPage extends OsPage {
  const OsSettingsPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Hospital settings';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final wards = <String, int>{for (final w in h.wards) w.name: 0};
    for (final b in h.beds) {
      wards[b.ward] = (wards[b.ward] ?? 0) + 1;
    }
    Widget add(String label, Future<void> Function() f) => CapsuleButton(
      label: label,
      tone: CapsuleTone.white,
      expand: true,
      onPressed: s.busy ? null : () => unawaited(f()),
    );
    return [
      Section(
        'Departments',
        child: Stacked([
          Txt(h.departments.isEmpty ? 'None yet.' : h.departments.join(' · ')),
          add('Add a department', () async {
            final w = await osWords(
              context,
              'A department',
              'As your hospital names it.',
              'General medicine',
              'Add it',
            );
            if (w != null) s.run(() => s.svc.work(OsWork.dept(w)));
          }),
        ], gap: 6),
      ),
      Section(
        'OPD doctors',
        child: Stacked([
          if (h.queues.isEmpty)
            const Txt.sub('Nobody sits in OPD yet. The desk gives tokens for these doctors.', muted: true),
          for (final q in h.queues)
            ListRow(
              leading: const OsCircle(RisoGlyph.ticket),
              title: q.doctor,
              subtitle: [if (q.dept.isNotEmpty) q.dept, '${q.minutesEach} min a visit', ?q.room].join(' · '),
              onTap: s.busy
                  ? null
                  : () async {
                      final what = await osPick(context, q.doctor, [
                        ('Change the minutes or room', 'edit'),
                        ('Take them off OPD', 'off'),
                      ]);
                      if (what == null || !context.mounted) return;
                      if (what == 'off') {
                        s.run(() => s.svc.work(OsWork.opdDoctorRemove(q.id)));
                        return;
                      }
                      final staff = h.staff.where((x) => x.name == q.doctor).firstOrNull;
                      if (staff != null) await _opdDoctor(context, h, s, staff, q);
                    },
            ),
          add('Add a doctor to OPD', () async {
            final doctors = [
              for (final x in h.staff)
                if (x.role == OsRole.doctor && !h.queues.any((q) => q.doctor == x.name)) x,
            ];
            if (doctors.isEmpty) {
              s.run(() async => const OsAnswer.no('not_a_doctor'));
              return;
            }
            final who = await osPick(context, 'Who sits in OPD', [for (final d in doctors) (d.name, d)]);
            if (who != null && context.mounted) await _opdDoctor(context, h, s, who, null);
          }),
        ], gap: 6),
      ),
      Section(
        'Wards and beds',
        child: Stacked([
          for (final e in wards.entries) OsLine(e.key, '${e.value} beds'),
          add('Add a ward', () async {
            final w = await osWords(context, 'A ward', 'As your hospital names it.', 'Ward 2', 'Add it');
            if (w != null) s.run(() => s.svc.work(OsWork.ward(w)));
          }),
          if (h.wards.isNotEmpty)
            add('Add a bed', () async {
              final ward = await osPick(context, 'Which ward', [for (final w in h.wards) (w.name, w)]);
              if (ward == null || !context.mounted) return;
              final l = await osWords(context, 'A bed on ${ward.name}', 'Its label, as on the bed.', '2-04', 'Add it');
              if (l != null) s.run(() => s.svc.work(OsWork.bed(ward.id, l)));
            }),
        ], gap: 6),
      ),
      Section(
        'People and roles',
        child: Stacked([
          OsLine('People', '${h.staff.length}'),
          const Txt.sub(
            'Invite each person by their phone number with one role; each role sees only its part.',
            muted: true,
          ),
          ListRow(
            leading: const OsCircle(RisoGlyph.patients),
            title: 'Your team',
            subtitle: 'Invite by phone, change a role',
            onTap: () => to(context, 'PT3'),
          ),
        ], gap: 4),
      ),
      Section(
        'Rate plans',
        child: Stacked([
          if (h.rates.isEmpty) const Txt.sub('No rates yet. Estimates are written from these.', muted: true),
          for (final r in h.rates)
            Txt.sub('${r.name}: ${Payer.values.map((p) => '${p.label} ${rupees(r.byPayer[p] ?? 0)}').join(' · ')}'),
          add('Add or change a rate', () async {
            final f = await osForm(context, 'A rate', 'Your own price for each kind of payer, in rupees.', [
              const OsField('Name', hint: 'General ward, a day'),
              for (final p in Payer.values) OsField(p.label, number: true),
            ], 'Save');
            if (f == null) return;
            final paise = {
              for (var i = 0; i < Payer.values.length; i++) Payer.values[i]: osPaise(f[i + 1].isEmpty ? '0' : f[i + 1]),
            };
            s.run(
              () async => paise.values.any((v) => v == null)
                  ? const OsAnswer.no('field_invalid')
                  : s.svc.work(OsWork.rate(f[0], {for (final e in paise.entries) e.key: e.value!})),
            );
          }),
        ], gap: 6),
      ),
      Section('Desk code', child: Txt.row(h.deskCode)),
      Section(
        'Connections',
        child: Stacked([
          ListRow(
            leading: const OsCircle(RisoGlyph.tube),
            title: 'Your machines',
            subtitle: 'Through the ApneDoctors bridge',
            onTap: () => to(context, 'MC1'),
          ),
          const SoonCard(
            title: 'ABDM (HFR) and NHCX',
            line: 'Switch on once ApneDoctors is registered with ABDM and NHCX.',
          ),
        ], gap: 8),
      ),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------ OS21

class OsEnquiriesPage extends OsPage {
  const OsEnquiriesPage({super.key});
  @override
  OsRole get role => OsRole.reception;
  @override
  String get title => 'Patient enquiries';
  @override
  String get hero =>
      'Every question to your hospital, from the app, a call, WhatsApp or the desk, oldest first. '
      'Never ordered by what someone might spend.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final list = [...h.enquiries]
      ..sort((a, b) => a.state != b.state ? a.state.index.compareTo(b.state.index) : a.at.compareTo(b.at));
    return [
      if (h.live && list.isEmpty) const Txt.sub('No enquiries yet.', muted: true),
      for (final q in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatePill(q.state.label, tone: q.state == EnquiryState.open ? Tone.waiting : Tone.done),
                  KindPill(label: q.way.label, palette: Porcelain.of(context).palette),
                ],
              ),
              Txt.row(q.name),
              Txt.sub('“${q.words}”', muted: true),
              Txt.sub(
                q.repliedAt == null
                    ? 'Came in ${OsWords.ago(q.at, h.now)}'
                    : 'Replied in ${q.repliedAt!.difference(q.at).inMinutes} min',
              ),
              if (q.state == EnquiryState.open)
                CapsuleButton(
                  label: 'I’ve replied',
                  expand: true,
                  busy: s.busy,
                  onPressed: () => s.run(() => s.svc.replyEnquiry(q.id, followUp: h.now.add(const Duration(days: 1)))),
                ),
            ], gap: 6),
          ),
        ),
      const Txt.sub('Follow-ups go only to people who said they want them.', muted: true),
    ];
  }

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) => h.live && h.role != OsRole.reception
      ? null
      : CapsuleButton(
          label: 'Write one down',
          large: true,
          expand: true,
          busy: s.busy,
          onPressed: () async {
            final way = await osPick(context, 'How it came in', [
              for (final w in EnquiryWay.values)
                if (w != EnquiryWay.app) (w.label, w),
            ]);
            if (way == null || !context.mounted) return;
            final f = await osForm(context, 'An enquiry', 'Their words, as they said them.', const [
              OsField('Their name'),
              OsField('What they asked', long: true),
            ], 'Save');
            if (f == null) return;
            s.run(() => s.svc.work(OsWork.enquiry(f[0], way, f[1])));
          },
        );
}

// ------------------------------------------------------------------------------------------------------------ OS22

class OsConsentPage extends OsPage {
  const OsConsentPage({super.key});
  @override
  OsRole get role => OsRole.reception;
  @override
  String get title => 'Consent forms';
  @override
  String get hero =>
      'Your hospital’s own words, sent to the patient’s phone. They read it there and sign it themselves; '
      'the signed copy is in their records and yours.';

  Future<void> _send(BuildContext context, OsHospital h, OsPageState s) async {
    final linked = [
      for (final a in h.admissions)
        if (h.links[a.id]?.status == 'linked') a,
    ];
    final a = await osPick(context, 'Send to whom?', [
      for (final x in linked) ('${x.name} · ${x.ward}, bed ${x.bed}', x.id),
    ], line: 'Only stays linked to the patient’s app.');
    if (a == null || !context.mounted) return;
    final got = await osForm(
      context,
      'The form',
      'Your hospital’s own words. They sign with their name, or say no.',
      const [OsField('Title', hint: 'Consent for an X-ray'), OsField('The form, in full', long: true)],
      'Send it',
    );
    if (got != null) s.run(() => s.svc.work(OsWork.form(a, got[0], got[1])));
  }

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    if (h.live) {
      final role = h.role;
      final may = role == OsRole.admin || role == OsRole.reception || role == OsRole.doctor;
      final linked = h.admissions.any((a) => h.links[a.id]?.status == 'linked');
      return [
        if (h.forms.isEmpty)
          const Txt.sub(
            'No forms sent yet. Until a stay is linked to the patient’s app, sign on paper at your desk.',
            muted: true,
          ),
        for (final f in h.forms)
          ListRow(
            leading: OsCircle(f.signed != null ? RisoGlyph.check : RisoGlyph.clock),
            title: '${f.patient} · ${f.title}',
            subtitle: f.signed != null
                ? 'Signed by ${f.signedName} at ${OsWords.time(f.signed!)}'
                : f.declined != null
                ? 'They said no at ${OsWords.time(f.declined!)}'
                : 'Sent by ${f.by} at ${OsWords.time(f.at)}; waiting for them',
          ),
        if (may && linked)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: 'Send a form',
              tone: CapsuleTone.white,
              onPressed: s.busy ? null : () => unawaited(_send(context, h, s)),
            ),
          )
        else if (may)
          const Txt.caption('Forms go only to a stay linked to the patient’s app: give them a code from their page.'),
      ];
    }
    return [
      for (final k in h.consents)
        ListRow(
          leading: OsCircle(k.signed == null ? RisoGlyph.clock : RisoGlyph.check),
          title: '${k.patient} · ${k.form}',
          subtitle: k.signed != null
              ? 'Signed on their phone at ${OsWords.time(k.signed!)}'
              : k.sent != null
              ? 'Sent ${OsWords.time(k.sent!)}; waiting for them'
              : '${k.doctor} · not sent yet',
          trailing: k.sent == null
              ? CapsuleButton(
                  label: 'Send',
                  tone: CapsuleTone.white,
                  onPressed: s.busy ? null : () => s.run(() => s.svc.sendConsent(k.id)),
                )
              : null,
        ),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------ OS23

class OsHelpDeskPage extends OsPage {
  const OsHelpDeskPage({super.key});
  @override
  OsRole get role => OsRole.reception;
  @override
  String get title => 'Help desk';
  @override
  String get hero => 'Each complaint acknowledged within a day and answered within your hospital’s own days.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    if (h.live && h.complaints.isEmpty) const Txt.sub('No complaints written down.', muted: true),
    for (final c in h.complaints)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(
              c.answered != null
                  ? 'Answered'
                  : c.acknowledged == null
                  ? 'Not acknowledged yet'
                  : 'Day ${h.now.difference(c.at).inDays + 1} of ${h.complaintDays}',
              tone: c.answered == null ? Tone.waiting : Tone.done,
            ),
            Txt.row(c.patient),
            Txt.sub('“${c.words}”', muted: true),
            if (c.answer case final a?) Txt.sub('You said: $a'),
            if (c.answered == null && c.acknowledged == null)
              CapsuleButton(
                label: 'Acknowledge it',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: s.busy ? null : () => s.run(() => s.svc.work(OsWork.complaintAck(c.id))),
              ),
            if (c.answered == null)
              CapsuleButton(
                label: 'Answer',
                expand: true,
                busy: s.busy,
                onPressed: () async {
                  final w = await osWords(
                    context,
                    'Your answer',
                    h.live
                        ? 'In your words, kept with the complaint. Tell them too: answers reach their app later.'
                        : 'In your words; they see it in their app.',
                    'What you did',
                    'Save the answer',
                  );
                  if (w == null) return;
                  s.run(() => s.svc.answerComplaint(c.id, w));
                },
              ),
          ], gap: 6),
        ),
      ),
  ];

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) => h.live && h.role != OsRole.reception
      ? null
      : CapsuleButton(
          label: 'Write a complaint down',
          large: true,
          expand: true,
          busy: s.busy,
          onPressed: () async {
            final f = await osForm(context, 'A complaint', 'In their words.', const [
              OsField('Their name'),
              OsField('What happened', long: true),
            ], 'Save');
            if (f == null) return;
            s.run(() => s.svc.work(OsWork.complaint(f[0], f[1])));
          },
        );
}

// ------------------------------------------------------------------------------------------------------------ OS24

class OsEstimatePage extends OsPage {
  const OsEstimatePage({super.key});
  @override
  OsRole get role => OsRole.billing;
  @override
  String get title => 'Cost estimates';
  @override
  String get hero => 'Written before admission from your own rate plan. It changes only with the patient’s yes.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    if (h.live && h.estimates.isEmpty) const Txt.sub('No estimates written yet.', muted: true),
    for (final e in h.estimates)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(
              e.patientYes != null
                  ? 'They said yes'
                  : e.sent == null
                  ? 'Not given yet'
                  : 'Given to them',
              tone: e.sent == null ? Tone.waiting : Tone.done,
            ),
            Txt.row('${e.patient} · ${e.procedure}'),
            Txt.sub('${e.payer.label} rate plan · ${e.daysLow}–${e.daysHigh} days in hospital', muted: true),
            for (final l in e.lines) OsLine(l.name, rupees(l.paise)),
            OsLine('Estimate', rupees(e.totalPaise), bold: true),
            if (e.sent == null)
              CapsuleButton(
                label: 'Give it to them',
                expand: true,
                busy: s.busy,
                onPressed: () => s.run(() => s.svc.sendEstimate(e.id)),
              ),
            if (e.sent != null && e.patientYes == null)
              CapsuleButton(
                label: 'They said yes to it',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: s.busy ? null : () => s.run(() => s.svc.work(OsWork.estimateYes(e.id))),
              ),
          ], gap: 4),
        ),
      ),
  ];

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) =>
      h.live && !{OsRole.billing, OsRole.reception, OsRole.insurance}.contains(h.role)
      ? null
      : CapsuleButton(
          label: 'Write an estimate',
          large: true,
          expand: true,
          busy: s.busy,
          onPressed: () => unawaited(_write(context, h, s)),
        );

  /// Lines come from the hospital's own rates for that payer, one rate name a line; a line can carry its own amount
  /// after a dash ("Implant - 45000").
  Future<void> _write(BuildContext context, OsHospital h, OsPageState s) async {
    final payer = await osPick(context, 'Who pays', [for (final p in Payer.values) (p.label, p)]);
    if (payer == null || !context.mounted) return;
    final f = await osForm(
      context,
      'An estimate',
      h.rates.isEmpty
          ? 'Each line with its amount after a dash, in rupees.'
          : 'A rate’s name takes your ${payer.label.toLowerCase()} price: ${h.rates.map((r) => r.name).join(', ')}. '
                'Anything else, its amount after a dash.',
      const [
        OsField('Their name'),
        OsField('Procedure', hint: 'As the doctor writes it'),
        OsField('Lines', hint: 'One a line', long: true),
        OsField('Days in hospital, fewest', number: true),
        OsField('Days in hospital, most', number: true),
      ],
      'Save it',
    );
    if (f == null) return;
    final lines = <OsBillLine>[];
    var ok = true;
    for (final raw in f[2].split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
      final m = RegExp(r'^(.*?)\s*[-–—:]\s*([₹\d,. ]+)$').firstMatch(raw);
      final rate = h.rates.where((r) => r.name.toLowerCase() == (m?[1] ?? raw).toLowerCase()).firstOrNull;
      final paise = m != null ? osPaise(m[2]!) : rate?.byPayer[payer];
      if (paise == null || paise == 0) {
        ok = false;
        break;
      }
      lines.add(OsBillLine(m?[1] ?? raw, paise));
    }
    final low = osInt(f[3]), high = osInt(f[4]);
    s.run(
      () async => !ok || lines.isEmpty || low == null || high == null
          ? const OsAnswer.no('field_invalid')
          : s.svc.work(
              OsWork.estimate(patient: f[0], procedure: f[1], payer: payer, lines: lines, daysLow: low, daysHigh: high),
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ OS25

class OsAttendancePage extends OsPage {
  const OsAttendancePage({super.key});
  @override
  OsRole get role => OsRole.reception;
  @override
  String get title => 'Attendance';
  @override
  String get hero => 'Start your shift by scanning the desk’s code with this phone, or typing it.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    for (final a in h.attendance)
      OsLine('${a.name} · ${a.role.label}', '${OsWords.time(a.at)}${a.late ? ' · late' : ''}'),
  ];

  @override
  Widget? dock(BuildContext context, OsHospital h, OsPageState s) => h.attendance.any((a) => a.name == h.me)
      ? null
      : CapsuleButton(
          label: 'Start my shift',
          large: true,
          expand: true,
          busy: s.busy,
          onPressed: () async {
            final w = await osWords(
              context,
              'The desk’s code',
              'Six letters and numbers, on the desk’s poster.',
              'SAHY4P',
              'Start my shift',
            );
            if (w == null) return;
            s.run(() => s.svc.checkIn(w));
          },
        );
}

// ------------------------------------------------------------------------------------------------------------ OS26

class OsAuditPage extends OsPage {
  const OsAuditPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Who looked';
  @override
  String get hero =>
      'Every open of a patient’s record, by whom and when. Kept, never deleted; each patient sees their own.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    for (final a in [...h.audit]..sort((x, y) => y.at.compareTo(x.at)))
      ListRow(
        leading: const OsCircle(RisoGlyph.search),
        title: '${a.who} · ${a.role.label}',
        subtitle: '${a.patient} · ${a.what} · ${OsWords.time(a.at)}',
      ),
  ];
}

/// Who sits in OPD (HOP-01): their department, the minutes a visit takes and the room.
Future<void> _opdDoctor(BuildContext context, OsHospital h, OsPageState s, OsStaff who, OsQueue? q) async {
  final dept = h.opdDepts.isEmpty
      ? null
      : await osPick<String?>(context, 'Their department', [
          for (final d in h.opdDepts) (d.name, d.id),
          ('No department', ''),
        ]);
  if (!context.mounted) return;
  final f = await osForm(context, who.name, 'The minutes a visit usually takes, and the room patients go to.', [
    OsField('Minutes a visit', hint: '10', initial: q == null ? null : '${q.minutesEach}', number: true),
    OsField('Room', hint: 'Room 4', initial: q?.room),
  ], 'Save');
  if (f == null) return;
  final minutes = osInt(f[0]);
  s.run(
    () async => minutes == null
        ? const OsAnswer.no('field_invalid')
        : s.svc.work(
            OsWork.opdDoctor(
              who.id ?? who.name,
              dept: (dept ?? q?.deptId)?.isEmpty ?? true ? null : dept ?? q?.deptId,
              minutes: minutes,
              room: f[1].isEmpty ? null : f[1],
            ),
          ),
  );
}
