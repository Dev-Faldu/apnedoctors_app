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
    return [
      for (final a in mine)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              Txt.row('${a.name}, ${a.age} · ${a.ward}, bed ${a.bed}'),
              Txt.sub('“${a.reason}”', muted: true),
              if (h.vitals[a.id]?.firstOrNull case final v?) Txt.sub('${_news(v)} at ${OsWords.time(v.at)}'),
              Txt.sub(
                a.readyToGo
                    ? 'Ready to go home'
                    : 'Held by: ${a.blockers.map((b) => b.label.toLowerCase()).join(', ')}',
                muted: true,
              ),
            ], gap: 4),
          ),
        ),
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
    final ward = h.staff.where((x) => x.name == h.me).firstOrNull?.unit ?? 'Ward 2';
    final mine = h.admissions.where((a) => a.ward == ward || a.ward == 'ICU').toList();
    return [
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
                label: h.handovers[a.id]?.signed == null ? 'Write the handover' : 'Handover signed',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => to(context, 'OS6-handover'),
              ),
            ], gap: 6),
          ),
        ),
    ];
  }
}

/// The shift handover for one patient in SBAR, drafted from the chart by fixed rules; the nurse writes the
/// recommendation and signs it.
class OsHandoverPage extends OsPage {
  const OsHandoverPage({super.key, this.admission = 'a5'});
  final String admission;
  @override
  OsRole get role => OsRole.nurse;
  @override
  String get title => 'Handover';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final a = h.admission(admission);
    if (a == null) return const [];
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
    if (h.handovers[admission]?.signed != null) return null;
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
        s.run(() => s.svc.signHandover(admission, w));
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
  bool _approved = false;

  @override
  void initState() {
    super.initState();
    startOs(OsRole.ot);
  }

  @override
  Widget build(BuildContext context) {
    final hs = h;
    final plan = hs == null
        ? const <({OsCase c, DateTime start, DateTime end})>[]
        : otPlan(hs.cases, DateTime(2026, 12, 24, 9));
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
        for (final room in {for (final x in plan) x.c.room})
          Section(
            room,
            child: Stacked([
              for (final x in plan.where((x) => x.c.room == room))
                ListRow(
                  leading: OsCircle(x.c.state == CaseState.done ? RisoGlyph.check : RisoGlyph.clock),
                  title: '${OsWords.time(x.start)}–${OsWords.time(x.end)} · ${x.c.procedure}',
                  subtitle:
                      '${x.c.surgeon} · ${x.c.patient} · ${x.c.state.label} · from their last ${x.c.past.length}: '
                      '${x.c.past.join(', ')} min',
                ),
            ], gap: 8),
          ),
        if (_approved)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Txt.row('Approved. Everyone on the list can see it.'),
          ),
      ],
      action: hs == null || _approved
          ? null
          : CapsuleButton(
              label: 'Approve the day',
              large: true,
              expand: true,
              busy: busy,
              onPressed: () async {
                if (await act(() => svc.approveOt()) && mounted) setState(() => _approved = true);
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
    return [
      for (final x in order)
        ListRow(
          leading: const OsCircle(RisoGlyph.tube),
          title: '${x.test} · ${x.patient}',
          subtitle: '${x.ward} · ${x.state}${x.critical == null ? '' : ' · ${x.critical}'}',
          trailing: x.critical == null ? null : const StatePill('Critical', tone: Tone.error),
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
            trailing: x.reported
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
        for (final i in h.indents)
          PorcelainCard(
            child: Stacked([
              Txt.row(i.ward),
              for (final x in i.items) Txt.sub(x, muted: true),
              i.issued
                  ? const StatePill('Issued', tone: Tone.done)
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
        const Txt.sub('Double-locked; every dose accounted for.', muted: true),
        for (final n in h.ndps) OsLine(n.medicine, '${n.opening} + ${n.received} − ${n.given} = ${n.balance}'),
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

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    for (final r in h.referrals)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            Wrap(
              spacing: 8,
              children: [
                KindPill(label: r.incoming ? 'To you' : 'From you', palette: Porcelain.of(context).palette),
                StatePill(r.state, tone: r.consent ? Tone.done : Tone.waiting),
              ],
            ),
            Txt.row('${r.patient} · ${r.incoming ? 'from' : 'to'} ${r.other}'),
            Txt.sub('“${r.why}”', muted: true),
            Txt.sub(
              r.consent ? 'They said yes to: ${r.shared.join(', ')}' : 'Waiting for their yes. Nothing has gone.',
              muted: true,
            ),
          ], gap: 4),
        ),
      ),
  ];
}

// ------------------------------------------------------------------------------------------------------------ OS17

class OsStaffPage extends OsPage {
  const OsStaffPage({super.key});
  @override
  OsRole get role => OsRole.admin;
  @override
  String get title => 'Staff and rosters';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) {
    final soon = h.staff.where((x) => x.expires != null && x.expires!.difference(h.today).inDays <= 90).toList();
    return [
      Section(
        'Cover, by your rules',
        child: Stacked([
          for (final c in h.cover)
            () {
              final on = h.staff
                  .where((x) => x.role == OsRole.nurse && x.unit == c.unit && x.shift == Shift.morning)
                  .length;
              return OsLine(
                '${c.unit}: ${c.patients} patients, 1 nurse to ${c.patientsPerNurse}',
                '$on of ${c.nursesNeeded} on${on < c.nursesNeeded ? ' · short' : ''}',
              );
            }(),
        ], gap: 4),
      ),
      Section(
        'On shift',
        child: Stacked([
          for (final x in h.staff)
            ListRow(
              leading: const OsCircle(RisoGlyph.patients),
              title: x.name,
              subtitle: '${x.role.label} · ${x.unit} · ${x.shift?.label ?? 'Off'}',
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
          line: 'Shifts, leave and swaps planned to your cover rules, for you to approve. It switches on next.',
        ),
      ),
    ];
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
      'Days left from your last four weeks’ use and the surgeries already on the list. Reorders are drafts: '
      'you approve, then you send them to your supplier.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    for (final x in h.stock)
      ListRow(
        leading: const OsCircle(RisoGlyph.capsule),
        title: x.name,
        subtitle:
            '${x.stock} ${x.unit} · about ${x.daysLeft.isInfinite ? 'plenty of' : x.daysLeft.floor()} days left'
            '${x.planned > 0 ? ' · ${x.planned} for planned surgery' : ''}'
            '${x.draft > 0 ? ' · draft: order ${x.draft}' : ''}',
        trailing: x.draft == 0
            ? null
            : x.approved
            ? const StatePill('Approved', tone: Tone.done)
            : CapsuleButton(
                label: 'Approve',
                tone: CapsuleTone.white,
                onPressed: s.busy ? null : () => s.run(() => s.svc.approveReorder(x.name)),
              ),
      ),
  ];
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
    for (final b in h.bills.values) {
      final d = h.admission(b.admission)?.dept ?? 'Other';
      byDept[d] = (byDept[d] ?? 0) + b.totalPaise;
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
    return [
      Section(
        'Billed, by department',
        child: Stacked([for (final e in byDept.entries) OsLine(e.key, rupees(e.value))], gap: 4),
      ),
      Section('Who pays', child: Stacked([for (final e in payers.entries) OsLine(e.key, '${e.value} in now')], gap: 4)),
      Section(
        'Waiting',
        child: Stacked([
          OsLine('OPD, the middle queue', 'about ${OsWords.minutes(opdWait)}'),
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
          OsLine('Admitted', '${h.admissions.where((a) => a.admitted.day == h.today.day).length}'),
          OsLine('OPD tokens', '${h.tokens.length}'),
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
    final wards = <String, int>{};
    for (final b in h.beds) {
      wards[b.ward] = (wards[b.ward] ?? 0) + 1;
    }
    return [
      Section('Departments', child: Txt(h.departments.join(' · '))),
      Section('Beds', child: Stacked([for (final e in wards.entries) OsLine(e.key, '${e.value} beds')], gap: 4)),
      Section(
        'People and roles',
        child: Stacked([
          OsLine('People', '${h.staff.length}'),
          const Txt.sub(
            'Invite each person by their phone number with one role; each role sees only its part.',
            muted: true,
          ),
        ], gap: 4),
      ),
      Section(
        'Rate plans',
        child: Stacked([
          for (final r in h.rates)
            Txt.sub('${r.name}: ${Payer.values.map((p) => '${p.label} ${rupees(r.byPayer[p] ?? 0)}').join(' · ')}'),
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

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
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

// ------------------------------------------------------------------------------------------------------------ OS23

class OsHelpDeskPage extends OsPage {
  const OsHelpDeskPage({super.key});
  @override
  OsRole get role => OsRole.reception;
  @override
  String get title => 'Help desk';
  @override
  String get hero => 'Each complaint acknowledged within a day and answered within your hospital’s 7 days.';

  @override
  List<Widget> body(BuildContext context, OsHospital h, OsPageState s) => [
    for (final c in h.complaints)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(
              c.answered == null ? 'Day ${h.now.difference(c.at).inDays + 1} of 7' : 'Answered',
              tone: c.answered == null ? Tone.waiting : Tone.done,
            ),
            Txt.row(c.patient),
            Txt.sub('“${c.words}”', muted: true),
            if (c.answer case final a?) Txt.sub('You said: $a'),
            if (c.answered == null)
              CapsuleButton(
                label: 'Answer',
                expand: true,
                busy: s.busy,
                onPressed: () async {
                  final w = await osWords(
                    context,
                    'Your answer',
                    'In your words; they see it in their app.',
                    'What you did',
                    'Send the answer',
                  );
                  if (w == null) return;
                  s.run(() => s.svc.answerComplaint(c.id, w));
                },
              ),
          ], gap: 6),
        ),
      ),
  ];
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
    for (final e in h.estimates)
      PorcelainCard(
        child: Stacked([
          StatePill(
            e.sent == null ? 'Not sent' : 'Sent to their phone',
            tone: e.sent == null ? Tone.waiting : Tone.done,
          ),
          Txt.row('${e.patient} · ${e.procedure}'),
          Txt.sub('${e.payer.label} rate plan · ${e.daysLow}–${e.daysHigh} days in hospital', muted: true),
          for (final l in e.lines) OsLine(l.name, rupees(l.paise)),
          OsLine('Estimate', rupees(e.totalPaise), bold: true),
          if (e.sent == null)
            CapsuleButton(
              label: 'Send it to their phone',
              expand: true,
              busy: s.busy,
              onPressed: () => s.run(() => s.svc.sendEstimate(e.id)),
            ),
        ], gap: 4),
      ),
  ];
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
