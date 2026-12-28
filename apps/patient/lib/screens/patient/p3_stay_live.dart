// A hospital stay, the patient's side (deep 07 Y7, Y8a, Y8b, HOME; deep 15 OS12, OS16, OS22, OS26). In the real app
// every screen here runs on `20261225130000_hospital_stay` (deployed 2026-12-25, HST-01–HST-14): the desk at a
// hospital on ApneDoctors OS gives a one-time code; the patient types it, sees which hospital asks, and chooses what
// they see, for themselves or someone they manage (nothing ticked). Then: where things are on the way home, the bill,
// the discharge summary exactly as signed, medicines for home exactly as written, the hospital's own forms signed on
// the phone, referrals that go only with their yes, and who in the hospital opened the stay. In the atlas Ba's stay at
// Sahyog Hospital lives in memory.
//
// Copy, never interpret: no step names a condition, nothing explains the summary, nothing changes a dose.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/book/book.dart' show BookCopy, Person;
import '../../features/partners/orders.dart' show rupees;
import '../../features/stay/stay.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'A hospital stay';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// Y7 … HOME, in the atlas with Ba's stay at Sahyog Hospital.
final List<ScreenEntry> stayScreens = [
  _e('Y7', 'In hospital', (c) => LiveStayPage(sample: LiveStays.sample())),
  _e('Y7-none', 'In hospital: nothing linked yet', (c) => LiveStayPage(sample: LiveStays.sample(none: true))),
  _e('Y7-join', 'Link a hospital stay', (c) => LiveStayJoin(sample: LiveStays.sample(none: true))),
  _e('Y7-form', 'A form to sign', (c) => LiveStayForm(sample: LiveStays.sample()..form = 'f1')),
  _e('Y7-form-signed', 'A form, signed', (c) => LiveStayForm(sample: LiveStays.sample()..form = 'f0')),
  _e(
    'Y7-referral',
    'A referral waits for your yes',
    (c) => LiveStayReferral(sample: LiveStays.sample()..referral = 'r1'),
  ),
  _e('Y7-bill', 'The bill', (c) => LiveStayBill(sample: LiveStays.sample())),
  _e('Y7-looked', 'Who in the hospital looked', (c) => LiveStayLooked(sample: LiveStays.sample())),
  _e('Y7-shares', 'What you see of this stay', (c) => LiveStayShares(sample: LiveStays.sample())),
  _e('Y8a', 'The discharge summary', (c) => LiveStaySummary(sample: LiveStays.sample())),
  _e('Y8b', 'Medicines for home', (c) => LiveStayMeds(sample: LiveStays.sample())),
  _e('HOME', 'Home again', (c) => LiveStayHome(sample: LiveStays.sample(home: true, waiting: false))),
];

abstract final class StayCopy {
  static const title = 'In hospital';
  static const noneTitle = 'Nothing linked yet';
  static const noneLine =
      'When someone is admitted to a hospital on ApneDoctors OS, the desk can give a code. Type it here to follow the '
      'stay. Nothing reaches your account until you say yes.';
  static const link = 'Link a stay';
  static const linkAnother = 'Link another stay';

  // Y7-join
  static const joinTitle = 'Link a hospital stay';
  static const joinLead = 'Type the code the hospital’s desk gave you. Any case, with or without dashes.';
  static const codeHint = '8 letters and numbers';
  static const check = 'Check the code';
  static String asks(StayPreview p) => '${p.hospital}${p.city == null ? '' : ', ${p.city}'} asks to link a stay';
  static String whose(StayPreview p, DateTime now) => '${p.name} · in since ${BookCopy.dayInLine(p.admittedAt, now)}';
  static const forWhom = 'Whose stay is it?';
  static const me = 'Mine';
  static String managed(Person p) => '${p.name} · through you';
  static const what = 'What you want to see';
  static const whatLine = 'Nothing is ticked. You can change this or stop any time.';
  static const always =
      'Always shown: forms the hospital sends you to sign, referrals that wait for your yes, and who in the hospital '
      'opened the stay.';
  static const linkIt = 'Link it';
  static const pickOne = 'Pick at least one thing to see.';

  // Y7
  static String at(Stay s) => '${s.personName ?? 'You'}, at ${s.hospital}';
  static String where(Stay s) => [?s.ward, if (s.bed case final b?) 'bed $b'].join(', ');
  static String doctor(String d) => 'Under $d';
  static const notSteps = 'You chose not to see where things are. Change what you see below.';
  static const fromOs = 'From the hospital’s own system. Never clinical detail beyond the step.';
  static const needsYou = 'Needs you';
  static String formRow(StayForm f) => 'Sign or say no: ${f.title}';
  static String referralRow(StayReferral r) => 'A referral to ${r.to} waits for your yes';
  static const medsRow = 'Check the medicines for home';
  static const theStay = 'This stay';
  static const summaryRow = 'The discharge summary';
  static const summaryNot = 'Not written yet';
  static const medsRowTitle = 'Medicines for home';
  static String medsLine(List<StayMed> m) =>
      m.isEmpty ? 'None written yet' : (m.length == 1 ? '1 medicine, as written' : '${m.length} medicines, as written');
  static const billRow = 'The bill';
  static String billLine(StayBill b) =>
      b.lines.isEmpty ? 'Nothing on it yet' : '${rupees(b.totalPaise)} so far · ${rupees(b.leftPaise)} left to pay';
  static const formsRow = 'Forms';
  static String formsLine(List<StayForm> f) => f.length == 1 ? '1 form' : '${f.length} forms';
  static const lookedRow = 'Who in the hospital looked';
  static String lookedLine(List<StayLook> l) => l.isEmpty ? 'Nobody yet' : 'Latest: ${l.first.name}';
  static const sharesRow = 'What you see';
  static String sharesLine(Set<StayShare> s) =>
      s.isEmpty ? 'Only forms and referrals' : [for (final x in s) x.label].join(', ');
  static const home = 'Home again';
  static String expected(DateTime d, DateTime now) => 'Expected home ${BookCopy.dayInLine(d, now)}';

  // the steps
  static const admitted = 'Admitted';
  static const theatrePlanned = 'Theatre planned';
  static const inTheatre = 'In theatre';
  static const outOfTheatre = 'Out of theatre';
  static const ready = 'Ready to go home';
  static const homeStep = 'Home';

  // Y8a
  static const summaryTitle = 'The discharge summary';
  static String signed(String by, DateTime at, DateTime now) => 'Signed by $by, ${BookCopy.when(at, now)}';
  static const asSigned = 'Exactly as the doctor signed it. Nothing added, nothing left out.';
  static const explain = 'Explain it in plain words';
  static const explainSoon = 'Explaining it switches on with ApneDoctors’ private AI. Until then, ask the doctor.';
  static const askDoctor = 'A doctor can tell you what this means';
  static const notShared = 'You chose not to see this. Change what you see on the stay’s page.';
  static const notYet = 'The doctor hasn’t signed it yet. It appears here the moment they do.';

  // Y8b
  static const medsTitle = 'Medicines for home';
  static const medsLead = 'Each one exactly as the doctor wrote it. Only the doctor can change a dose.';
  static const looksRight = 'Looks right';
  static const seenAll = 'You said these look right.';
  static const addToDay = 'Add them to your day';
  static const addLine = 'Add each one in your doctor’s words, so it reminds you at your meal times.';
  static const somethingWrong = 'If something looks wrong, ask the ward before you go home.';

  // Y7-bill
  static const billTitle = 'The bill';
  static const deposit = 'Deposit paid';
  static const insurer = 'The insurer’s share';
  static const total = 'So far';
  static const left = 'Left to pay';
  static const finalised = 'Final';
  static const running = 'The bill runs until the hospital finalises it.';
  static const payAtDesk = 'Pay at the hospital’s desk. Paying in the app switches on soon.';

  // Y7-form
  static String sentBy(StayForm f, DateTime now) => 'Sent by ${f.by}, ${BookCopy.when(f.at, now)}';
  static const readFirst = 'Read it all first. Signing here is the same as signing on paper.';
  static const yourName = 'Type your full name to sign';
  static const nameHint = 'Your full name';
  static const sign = 'Sign it';
  static const decline = 'Not this one';
  static const declineAsk = 'Say no to this form?';
  static const declineLine =
      'The hospital is told. Talk to the ward if you want to change your mind; they can send it again.';
  static const declineYes = 'Yes, say no';
  static const keep = 'Go back';
  static String signedBy(StayForm f, DateTime now) => 'Signed by ${f.signedName}, ${BookCopy.when(f.signedAt!, now)}';
  static String declinedAt(StayForm f, DateTime now) => 'You said no, ${BookCopy.when(f.declinedAt!, now)}';
  static const kept = 'Kept by the hospital as signed. It can’t be changed.';

  // Y7-referral
  static String refTitle(StayReferral r) => 'To ${r.to}';
  static const refPage = 'A referral';
  static String refBy(StayReferral r, String? who) =>
      '${r.by} wants to refer ${who ?? 'you'} to ${r.to}${r.city == null ? '' : ', ${r.city}'}';
  static const refWhy = 'Why, in the doctor’s words';
  static const refGoes = 'What goes if you say yes';
  static String refShare(String s) => switch (s) {
    'summary' => 'The discharge summary, as signed',
    'vitals' => 'The latest vitals, as taken',
    _ => s,
  };
  static const refOnly = 'Only these, and the name and age the desk typed. Nothing else goes.';
  static const refNoChange = 'Saying no never changes your care at this hospital.';
  static const yesSend = 'Yes, send it';
  static const noKeep = 'No, keep it here';
  static String refState(StayReferral r) => switch (r.state) {
    'asked' => 'Waiting for your yes',
    'sent' => 'Sent with your yes. Waiting for them to answer.',
    'patient_no' => 'You said no. Nothing went.',
    'accepted' => 'They said yes${r.answer == null ? '' : ': ${r.answer}'}',
    'declined' => 'They couldn’t take it${r.answer == null ? '' : ': ${r.answer}'}',
    _ => 'Taken back by the hospital',
  };

  // Y7-looked
  static const lookedTitle = 'Who in the hospital looked';
  static const lookedLead = 'Every time someone at the hospital opened this stay. Kept, never changed.';
  static String role(String r) => switch (r) {
    'admin' => 'Admin',
    'doctor' => 'Doctor',
    'nurse' => 'Nurse',
    'reception' => 'Desk',
    'billing' => 'Billing',
    'insurance' => 'Insurance desk',
    'pharmacy' => 'Pharmacy',
    'er' => 'Emergency',
    _ => r,
  };

  // Y7-shares
  static const sharesTitle = 'What you see of this stay';
  static const stop = 'Stop following this stay';
  static const stopAsk = 'Stop following this stay?';
  static const stopLine =
      'It leaves your account at once. To follow it again, ask the desk for a new code. The hospital keeps its own record.';
  static const stopYes = 'Yes, stop';

  // HOME
  static String homeTitle(Stay s) => '${s.personName ?? 'You'}${s.personName == null ? '’re' : ' is'} home.';
  static const homeLine = 'The summary, the medicines for home and the bill are kept here.';
  static const followUp = 'Book the follow-up';
  static const worried = 'If something feels wrong, call 108.';

  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => 'Agree to your rules for care first (You → Your rules).',
    'parent_needed' => 'A parent’s okay comes first for this.',
    'code_wrong' => 'That code isn’t right. Check it with the desk.',
    'code_used' => 'That code has already been used. Ask the desk for a new one.',
    'code_expired' => 'That code ran out (they last a day). Ask the desk for a new one.',
    'not_shared' => 'Turn on “Medicines for home” first.',
    'already_answered' => 'That’s already been answered.',
    'field_invalid:name' => 'Type your full name as letters, 2 to 80 of them.',
    'not_found' => 'This isn’t here any more.',
    'off' => 'Hospital stays switch on soon.',
    _ => 'That didn’t go through. Check your connection and try again.',
  };
}

LiveStays _staysOf(BuildContext context, LiveStays? sample) =>
    LiveWorld.maybeOf(context)?.stays ?? sample ?? LiveStays.sample();

/// Reads the patient's stays, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveStays? _o;
  LiveStays get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveStays s, {bool repeat = true}) {
    _o = s;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(read()));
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

  /// The page while there's no stay to show: a skeleton, Try again, or [none].
  Widget empty(BuildContext context, String title, List<Widget> none) => DetailScaffold(
    title: title,
    onBack: () => back(context),
    sections: [
      if (waitingFirst)
        const Skeleton(child: SkeletonBlock(height: 160))
      else if (o.kept == null)
        Stacked([
          Txt.sub(failed == 'off' ? StayCopy.refusal('off') : StayCopy.neverRead, muted: true),
          if (failed != 'off') CapsuleButton(label: StayCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
        ])
      else
        ...none,
    ],
  );

  Widget? band(Stay s) => s.personName == null ? null : _ThroughYou(s.personName!);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// The lilac band over someone you manage: they live in your account, and you act for them.
class _ThroughYou extends StatelessWidget {
  const _ThroughYou(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: double.infinity,
      color: c.lilac,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
      child: Txt.label('$name is in your account · you act for them', color: c.lilacDeep, bold: true),
    );
  }
}

/// The steps of a stay, as the status line draws them, and the one now happening.
({List<(String, String?)> steps, int current}) stayLine(StaySteps s, {required bool home, required DateTime now}) {
  final steps = <(String, String?)>[(StayCopy.admitted, BookCopy.when(s.admittedAt, now))];
  var current = 1;
  for (final t in s.theatre) {
    switch (t.state) {
      case 'planned':
        steps.add((StayCopy.theatrePlanned, BookCopy.day(t.day.add(const Duration(hours: 1)), now)));
      case 'in_theatre':
        steps.add((StayCopy.inTheatre, t.startedAt == null ? null : BookCopy.when(t.startedAt!, now)));
      default:
        steps.add((StayCopy.inTheatre, t.startedAt == null ? null : BookCopy.when(t.startedAt!, now)));
        steps.add((StayCopy.outOfTheatre, t.endedAt == null ? null : BookCopy.when(t.endedAt!, now)));
    }
  }
  current = steps.length;
  // a theatre step still running is the one happening now
  if (s.theatre.any((t) => t.state == 'in_theatre')) current = steps.length - 1;
  for (final b in s.blockers) {
    steps.add((b.blocker.label, b.clearedAt == null ? null : BookCopy.when(b.clearedAt!, now)));
  }
  if (!s.theatre.any((t) => t.state == 'in_theatre')) {
    final firstOpen = s.blockers.indexWhere((b) => b.clearedAt == null);
    current = firstOpen < 0 ? steps.length : current + firstOpen;
  }
  steps.add((StayCopy.ready, null));
  steps.add((StayCopy.homeStep, s.dischargedAt == null ? null : BookCopy.when(s.dischargedAt!, now)));
  if (home) current = steps.length - 1;
  if (!home && s.readyToGo) current = steps.length - 2;
  return (steps: steps, current: current);
}

// ------------------------------------------------------------------------------------------------------------------ Y7

/// Y7: the stay as it moves: where, under whom, the steps to going home; what needs you (a form, a referral, medicines
/// to check); the summary, the medicines, the bill, forms, who looked and what you see.
class LiveStayPage extends StatefulWidget {
  const LiveStayPage({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayPage> createState() => _LiveStayPageState();
}

class _LiveStayPageState extends State<LiveStayPage> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample));
  }

  Future<void> _go(String id) async {
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final s = started ? o.openStay : null;
    if (s == null) {
      return empty(context, StayCopy.title, [
        const Stacked([Txt.title(StayCopy.noneTitle), Txt.sub(StayCopy.noneLine, muted: true)], gap: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(label: StayCopy.link, onPressed: () => unawaited(_go('Y7-join'))),
        ),
      ]);
    }
    final line = s.steps == null ? null : stayLine(s.steps!, home: s.home, now: now);
    final others = (o.kept ?? const <Stay>[]).where((x) => x.id != s.id).toList();
    return DetailScaffold(
      title: StayCopy.at(s),
      onBack: () => back(context),
      band: band(s),
      hero: Stacked([
        if (s.home)
          const Txt.title(StayCopy.home)
        else if (StayCopy.where(s).isNotEmpty)
          Txt.title(StayCopy.where(s))
        else
          Txt.title(s.name),
        if (s.doctor case final d?) Txt.sub(StayCopy.doctor(d), muted: true),
        if (!s.home && s.expectedHome != null)
          Txt.caption(StayCopy.expected(s.expectedHome!.add(const Duration(hours: 1)), now)),
      ], gap: 4),
      sections: [
        if (failed != null) const Txt.sub(StayCopy.cantReach, muted: true),
        if (s.needsYou)
          Section(
            StayCopy.needsYou,
            child: ListCard(
              children: [
                for (final f in s.forms.where((f) => f.open))
                  ListRow(
                    title: StayCopy.formRow(f),
                    leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.now),
                    onTap: () {
                      o.open = s.id;
                      o.form = f.id;
                      to(context, 'Y7-form');
                    },
                  ),
                for (final r in s.referrals.where((r) => r.waiting))
                  ListRow(
                    title: StayCopy.referralRow(r),
                    leading: const IconCircle(glyph: RisoGlyph.forward, kind: PorcelainKind.now),
                    onTap: () {
                      o.open = s.id;
                      o.referral = r.id;
                      to(context, 'Y7-referral');
                    },
                  ),
                if (s.medicines?.any((m) => m.seenAt == null) ?? false)
                  ListRow(
                    title: StayCopy.medsRow,
                    leading: const IconCircle(glyph: RisoGlyph.capsule, kind: PorcelainKind.now),
                    onTap: () => to(context, 'Y8b'),
                  ),
              ],
            ),
          ),
        if (line case final l?) ...[
          StatusLine(steps: l.steps, current: l.current),
          const Txt.caption(StayCopy.fromOs),
        ] else
          const Txt.sub(StayCopy.notSteps, muted: true),
        Section(
          StayCopy.theStay,
          child: ListCard(
            children: [
              if (s.shares.contains(StayShare.summary))
                ListRow(
                  title: StayCopy.summaryRow,
                  subtitle: s.summary == null
                      ? StayCopy.summaryNot
                      : StayCopy.signed(s.summary!.by, s.summary!.at, now),
                  leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
                  onTap: () => to(context, 'Y8a'),
                ),
              if (s.medicines case final m?)
                ListRow(
                  title: StayCopy.medsRowTitle,
                  subtitle: StayCopy.medsLine(m),
                  leading: const IconCircle(glyph: RisoGlyph.capsule, kind: PorcelainKind.now),
                  onTap: () => to(context, 'Y8b'),
                ),
              if (s.bill case final b?)
                ListRow(
                  title: StayCopy.billRow,
                  subtitle: StayCopy.billLine(b),
                  leading: const IconCircle(glyph: RisoGlyph.rupee, kind: PorcelainKind.later),
                  onTap: () => to(context, 'Y7-bill'),
                ),
              for (final f in s.forms.where((f) => !f.open).take(3))
                ListRow(
                  title: f.title,
                  subtitle: f.signedAt != null ? StayCopy.signedBy(f, now) : StayCopy.declinedAt(f, now),
                  leading: const IconCircle(glyph: RisoGlyph.check, kind: PorcelainKind.report),
                  onTap: () {
                    o.open = s.id;
                    o.form = f.id;
                    to(context, 'Y7-form');
                  },
                ),
              for (final r in s.referrals.where((r) => !r.waiting))
                ListRow(
                  title: StayCopy.refTitle(r),
                  subtitle: StayCopy.refState(r),
                  leading: const IconCircle(glyph: RisoGlyph.forward, kind: PorcelainKind.visit),
                  onTap: () {
                    o.open = s.id;
                    o.referral = r.id;
                    to(context, 'Y7-referral');
                  },
                ),
              ListRow(
                title: StayCopy.lookedRow,
                subtitle: StayCopy.lookedLine(s.looked),
                leading: const IconCircle(glyph: RisoGlyph.eyes, kind: PorcelainKind.later),
                onTap: () => to(context, 'Y7-looked'),
              ),
              ListRow(
                title: StayCopy.sharesRow,
                subtitle: StayCopy.sharesLine(s.shares),
                leading: const IconCircle(glyph: RisoGlyph.lock, kind: PorcelainKind.later),
                onTap: () => to(context, 'Y7-shares'),
              ),
            ],
          ),
        ),
        if (s.home)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: StayCopy.home, tone: CapsuleTone.white, onPressed: () => to(context, 'HOME')),
          ),
        for (final x in others)
          ListRow(
            title: StayCopy.at(x),
            subtitle: x.home ? StayCopy.home : StayCopy.where(x),
            leading: const IconCircle(glyph: RisoGlyph.care, kind: PorcelainKind.visit),
            onTap: () => setState(() => o.open = x.id),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: StayCopy.linkAnother,
            tone: CapsuleTone.white,
            onPressed: () => to(context, 'Y7-join'),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- Y7-join

/// Y7-join: the desk's code, typed any way; who asks; whose stay it is; what to see (nothing ticked); Link it.
class LiveStayJoin extends StatefulWidget {
  const LiveStayJoin({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayJoin> createState() => _LiveStayJoinState();
}

class _LiveStayJoinState extends State<LiveStayJoin> {
  final _code = TextEditingController();
  LiveStays? _o;
  StayPreview? _asks;
  List<Person> _people = const [];
  String? _person;
  final Set<StayShare> _shares = {};
  String? _said;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_o != null) return;
    _o = _staysOf(context, widget.sample);
    unawaited(_readPeople());
  }

  Future<void> _readPeople() async {
    final book = LiveWorld.read(context)?.book;
    List<Person> got;
    try {
      got = book == null
          ? const [Person(id: 'ba', name: 'Kamla Sharma', relation: 'grandmother', birthYear: 1952, age: 74)]
          : await book.service.people();
    } catch (_) {
      got = const [];
    }
    if (mounted) setState(() => _people = got);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await _o!.service.preview(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.value case final p?) {
        _asks = p;
      } else {
        _said = StayCopy.refusal(r.word);
      }
    });
  }

  Future<void> _link() async {
    if (_busy) return;
    if (_shares.isEmpty) {
      setState(() => _said = StayCopy.pickOne);
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await _o!.service.join(_code.text, _person, _shares);
    if (!mounted) return;
    if (r.value case final id?) {
      _o!.open = id;
      final all = await _o!.service.mine();
      if (!mounted) return;
      if (all.value case final got?) _o!.kept = got;
      setState(() => _busy = false);
      to(context, 'Y7');
      return;
    }
    setState(() {
      _busy = false;
      _said = StayCopy.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final p = _asks;
    if (p == null) {
      return DetailScaffold(
        title: StayCopy.joinTitle,
        onBack: () => back(context),
        action: _docked(context, _said, dock(StayCopy.check, () => unawaited(_check()), busy: _busy)),
        hero: const Txt.sub(StayCopy.joinLead, muted: true),
        sections: [PzInput(controller: _code, hint: StayCopy.codeHint, big: true)],
      );
    }
    return DetailScaffold(
      title: StayCopy.joinTitle,
      onBack: () => setState(() => _asks = null),
      action: _docked(context, _said, dock(StayCopy.linkIt, () => unawaited(_link()), busy: _busy)),
      hero: Stacked([Txt.title(StayCopy.asks(p)), Txt.sub(StayCopy.whose(p, now), muted: true)], gap: 4),
      sections: [
        const Txt.label(StayCopy.forWhom),
        Wrapped([
          PzChip(
            StayCopy.me,
            on: _person == null,
            kind: PorcelainKind.visit,
            onTap: () => setState(() => _person = null),
          ),
          for (final x in _people)
            PzChip(
              StayCopy.managed(x),
              on: _person == x.id,
              kind: PorcelainKind.visit,
              onTap: () => setState(() => _person = x.id),
            ),
        ]),
        const Txt.label(StayCopy.what),
        const Txt.caption(StayCopy.whatLine),
        ListCard(
          children: [
            for (final s in StayShare.values)
              ToggleRow(
                s.label,
                subtitle: s.line,
                on: _shares.contains(s),
                onChanged: (v) => setState(() {
                  v ? _shares.add(s) : _shares.remove(s);
                  _said = null;
                }),
              ),
          ],
        ),
        const Txt.caption(StayCopy.always),
      ],
    );
  }
}

/// The page's one action with its refusal just above it, where the tap was.
Widget? _docked(BuildContext context, String? said, Widget? action) => said == null
    ? action
    : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(context).colors.warningDeep)),
          if (action != null) ...[const SizedBox(height: 10), action],
        ],
      );

// ----------------------------------------------------------------------------------------------------------------- Y8a

/// Y8a: the discharge summary exactly as the doctor signed it; explaining it waits for the private AI.
class LiveStaySummary extends StatefulWidget {
  const LiveStaySummary({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStaySummary> createState() => _LiveStaySummaryState();
}

class _LiveStaySummaryState extends State<LiveStaySummary> with _Reads {
  bool _explain = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final s = started ? o.openStay : null;
    if (s == null) return empty(context, StayCopy.summaryTitle, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    final sum = s.summary;
    return DetailScaffold(
      title: StayCopy.summaryTitle,
      onBack: () => back(context),
      band: band(s),
      hero: Stacked([
        Txt.caption('${s.hospital} · ${s.name}'),
        if (sum != null) Txt.sub(StayCopy.signed(sum.by, sum.at, now), muted: true),
      ], gap: 4),
      sections: [
        if (!s.shares.contains(StayShare.summary))
          const Txt.sub(StayCopy.notShared, muted: true)
        else if (sum == null)
          const Txt.sub(StayCopy.notYet, muted: true)
        else ...[
          PorcelainCard(child: Txt(sum.words)),
          const Txt.caption(StayCopy.asSigned),
          if (staySummaryDoc(s) case final d?) _PdfButton(d),
          CapsuleButton(
            label: StayCopy.explain,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => setState(() => _explain = true),
          ),
          if (_explain) Semantics(liveRegion: true, child: const Txt.sub(StayCopy.explainSoon, muted: true)),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: StayCopy.askDoctor,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'F3'),
            ),
          ),
        ],
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- Y8b

/// Y8b: medicines for home, each exactly as written; Looks right once; then add each to your day in the doctor's words.
class LiveStayMeds extends StatefulWidget {
  const LiveStayMeds({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayMeds> createState() => _LiveStayMedsState();
}

class _LiveStayMedsState extends State<LiveStayMeds> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  Future<void> _seen(Stay s) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.medsSeen(s.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = StayCopy.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final s = started ? o.openStay : null;
    if (s == null) return empty(context, StayCopy.medsTitle, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    final meds = s.medicines;
    final open = meds?.any((m) => m.seenAt == null) ?? false;
    return DetailScaffold(
      title: StayCopy.medsTitle,
      onBack: () => back(context),
      band: band(s),
      action: _docked(context, _said, open ? dock(StayCopy.looksRight, () => unawaited(_seen(s)), busy: _busy) : null),
      hero: const Txt.sub(StayCopy.medsLead, muted: true),
      sections: [
        if (meds == null)
          const Txt.sub(StayCopy.notShared, muted: true)
        else if (meds.isEmpty)
          const Txt.sub(StayCopy.notYet, muted: true)
        else ...[
          ListCard(
            children: [
              for (final m in meds)
                ListRow(
                  title: m.line,
                  subtitle: 'As ${m.by} wrote it',
                  leading: IconCircle(
                    glyph: m.seenAt == null ? RisoGlyph.capsule : RisoGlyph.check,
                    kind: PorcelainKind.now,
                  ),
                  chevron: false,
                ),
            ],
          ),
          if (stayMedsDoc(s) case final d?) _PdfButton(d),
          if (!open) ...[
            const Txt.sub(StayCopy.seenAll),
            const Txt.caption(StayCopy.addLine),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: StayCopy.addToDay,
                tone: CapsuleTone.white,
                onPressed: () => to(context, 'MD6'),
              ),
            ),
          ] else
            const Txt.caption(StayCopy.somethingWrong),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- Y7-bill

/// Y7-bill: each line as the hospital wrote it, deposits, the insurer's share, what's left; paid at the desk.
class LiveStayBill extends StatefulWidget {
  const LiveStayBill({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayBill> createState() => _LiveStayBillState();
}

class _LiveStayBillState extends State<LiveStayBill> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  @override
  Widget build(BuildContext context) {
    final s = started ? o.openStay : null;
    if (s == null) return empty(context, StayCopy.billTitle, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    final b = s.bill;
    Widget sum(String t, int p, {bool big = false}) => Row(
      children: [
        Expanded(child: big ? Txt.title(t) : Txt.sub(t)),
        big ? Txt.title(rupees(p), tabular: true) : Txt.sub(rupees(p)),
      ],
    );
    return DetailScaffold(
      title: StayCopy.billTitle,
      onBack: () => back(context),
      band: band(s),
      hero: Txt.caption(s.hospital),
      sections: [
        if (b == null)
          const Txt.sub(StayCopy.notShared, muted: true)
        else ...[
          ListCard(
            children: [for (final l in b.lines) ListRow(title: l.name, subtitle: rupees(l.paise), chevron: false)],
          ),
          PorcelainCard(
            child: Stacked([
              sum(StayCopy.total, b.totalPaise),
              sum(StayCopy.deposit, b.depositPaise),
              if (b.insurerPaise > 0) sum(StayCopy.insurer, b.insurerPaise),
              sum(StayCopy.left, b.leftPaise, big: true),
            ], gap: 8),
          ),
          Txt.caption(b.finalisedAt == null ? StayCopy.running : StayCopy.finalised),
          const Txt.caption(StayCopy.payAtDesk),
          if (stayBillDoc(s) case final d?) _PdfButton(d),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- Y7-form

/// Y7-form: the hospital's own form, read in full; signed with the name typed, or declined (asked first); kept.
class LiveStayForm extends StatefulWidget {
  const LiveStayForm({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayForm> createState() => _LiveStayFormState();
}

class _LiveStayFormState extends State<LiveStayForm> with _Reads {
  final _name = TextEditingController();
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _answer(StayForm f, {required bool sign}) async {
    if (_busy) return;
    if (!sign) {
      final yes = await showPorcelainSheet<bool>(
        context,
        title: StayCopy.declineAsk,
        builder: (c) => Stacked([
          const Txt.sub(StayCopy.declineLine, muted: true),
          CapsuleButton(label: StayCopy.declineYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
          CapsuleButton(
            label: StayCopy.keep,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(c).pop(false),
          ),
        ]),
      );
      if (yes != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.answerForm(f.id, sign: sign, name: sign ? _name.text : null);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = StayCopy.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final s = started ? o.openStay : null;
    final f = s?.forms.where((x) => x.id == o.form).firstOrNull ?? s?.forms.firstOrNull;
    if (s == null || f == null) {
      return empty(context, StayCopy.formsRow, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    }
    return DetailScaffold(
      title: f.title,
      onBack: () => back(context),
      band: band(s),
      action: _docked(
        context,
        _said,
        f.open
            ? dock2(
                StayCopy.sign,
                _busy ? null : () => unawaited(_answer(f, sign: true)),
                StayCopy.decline,
                _busy ? null : () => unawaited(_answer(f, sign: false)),
              )
            : null,
      ),
      hero: Stacked([Txt.caption(s.hospital), Txt.sub(StayCopy.sentBy(f, now), muted: true)], gap: 4),
      sections: [
        PorcelainCard(child: Txt(f.words)),
        if (f.open) ...[
          const Txt.caption(StayCopy.readFirst),
          const Txt.label(StayCopy.yourName),
          PzInput(controller: _name, hint: StayCopy.nameHint, keyboardType: TextInputType.name),
        ] else ...[
          Txt.title(f.signedAt != null ? StayCopy.signedBy(f, now) : StayCopy.declinedAt(f, now)),
          const Txt.caption(StayCopy.kept),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------- Y7-referral

/// Y7-referral: who wants to refer, where, why in their words, exactly what goes; Yes sends only that; No keeps it here.
class LiveStayReferral extends StatefulWidget {
  const LiveStayReferral({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayReferral> createState() => _LiveStayReferralState();
}

class _LiveStayReferralState extends State<LiveStayReferral> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  Future<void> _answer(StayReferral r, {required bool yes}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final a = await o.service.answerReferral(r.id, yes: yes);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!a.ok) _said = StayCopy.refusal(a.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final s = started ? o.openStay : null;
    final r = s?.referrals.where((x) => x.id == o.referral).firstOrNull ?? s?.referrals.firstOrNull;
    if (s == null || r == null) {
      return empty(context, StayCopy.title, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    }
    return DetailScaffold(
      title: StayCopy.refPage,
      onBack: () => back(context),
      band: band(s),
      action: _docked(
        context,
        _said,
        r.waiting
            ? dock2(
                StayCopy.yesSend,
                _busy ? null : () => unawaited(_answer(r, yes: true)),
                StayCopy.noKeep,
                _busy ? null : () => unawaited(_answer(r, yes: false)),
              )
            : null,
      ),
      hero: Stacked([Txt.title(StayCopy.refBy(r, s.personName)), Txt.sub(StayCopy.refState(r), muted: true)], gap: 4),
      sections: [
        Section(StayCopy.refWhy, child: PorcelainCard(child: Txt.sub(r.why))),
        Section(
          StayCopy.refGoes,
          child: ListCard(
            children: [
              for (final x in r.shares)
                ListRow(
                  title: StayCopy.refShare(x),
                  leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
                  chevron: false,
                ),
            ],
          ),
        ),
        const Txt.caption(StayCopy.refOnly),
        if (r.waiting) const Txt.caption(StayCopy.refNoChange),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- Y7-looked

/// Y7-looked: every open of the stay by someone in the hospital, newest first (OS26 shown to the patient).
class LiveStayLooked extends StatefulWidget {
  const LiveStayLooked({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayLooked> createState() => _LiveStayLookedState();
}

class _LiveStayLookedState extends State<LiveStayLooked> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final s = started ? o.openStay : null;
    if (s == null) return empty(context, StayCopy.lookedTitle, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    return DetailScaffold(
      title: StayCopy.lookedTitle,
      onBack: () => back(context),
      band: band(s),
      hero: const Txt.sub(StayCopy.lookedLead, muted: true),
      sections: [
        if (s.looked.isEmpty)
          Txt.sub(StayCopy.lookedLine(s.looked), muted: true)
        else
          ListCard(
            children: [
              for (final l in s.looked)
                ListRow(
                  title: l.name,
                  subtitle: '${StayCopy.role(l.role)} · ${BookCopy.when(l.at, now)}',
                  leading: const IconCircle(glyph: RisoGlyph.eyes, kind: PorcelainKind.later),
                  chevron: false,
                ),
            ],
          ),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- Y7-shares

/// Y7-shares: what you see, changed at once; stop following (asked first), and it leaves your account.
class LiveStayShares extends StatefulWidget {
  const LiveStayShares({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayShares> createState() => _LiveStaySharesState();
}

class _LiveStaySharesState extends State<LiveStayShares> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  Future<void> _set(Stay s, StayShare x, bool on) async {
    if (_busy) return;
    final next = {...s.shares};
    on ? next.add(x) : next.remove(x);
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.setShares(s.id, next);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = StayCopy.refusal(r.word);
    });
    await read();
  }

  Future<void> _stop(Stay s) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: StayCopy.stopAsk,
      builder: (c) => Stacked([
        const Txt.sub(StayCopy.stopLine, muted: true),
        CapsuleButton(label: StayCopy.stopYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: StayCopy.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    final r = await o.service.end(s.id);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _said = StayCopy.refusal(r.word);
      });
      return;
    }
    await read();
    if (!mounted) return;
    setState(() => _busy = false);
    o.open = null;
    back(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final s = started ? o.openStay : null;
    if (s == null) return empty(context, StayCopy.sharesTitle, const [Txt.sub(StayCopy.noneLine, muted: true)]);
    return DetailScaffold(
      title: StayCopy.sharesTitle,
      onBack: () => back(context),
      band: band(s),
      hero: Txt.caption('${s.hospital} · ${s.name}'),
      sections: [
        ListCard(
          children: [
            for (final x in StayShare.values)
              ToggleRow(
                x.label,
                subtitle: x.line,
                on: s.shares.contains(x),
                onChanged: _busy ? null : (v) => unawaited(_set(s, x, v)),
              ),
          ],
        ),
        const Txt.caption(StayCopy.always),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: StayCopy.stop,
            tone: CapsuleTone.white,
            onPressed: _busy ? null : () => unawaited(_stop(s)),
          ),
        ),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- HOME

/// HOME: home again: what the stay left (the summary, the medicines, the bill), the follow-up to book, 108.
class LiveStayHome extends StatefulWidget {
  const LiveStayHome({super.key, this.sample});
  final LiveStays? sample;

  @override
  State<LiveStayHome> createState() => _LiveStayHomeState();
}

class _LiveStayHomeState extends State<LiveStayHome> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_staysOf(context, widget.sample), repeat: false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final s = started ? o.openStay : null;
    if (s == null || !s.home) {
      return empty(context, StayCopy.home, [
        if (s != null) Txt.sub(StayCopy.where(s), muted: true) else const Txt.sub(StayCopy.noneLine, muted: true),
      ]);
    }
    return FullMoment(
      hero: ACircle(size: 150, ring: c.mint, child: const AMark(size: 64, asleep: true)),
      title: StayCopy.homeTitle(s),
      line: StayCopy.homeLine,
      actions: [
        CapsuleButton(label: StayCopy.followUp, expand: true, onPressed: () => to(context, 'F3')),
        CapsuleButton(
          label: StayCopy.summaryRow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => to(context, 'Y8a'),
        ),
        const Txt.caption(StayCopy.worried, center: true),
      ],
      onClose: () => back(context),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- PDFs

/// Who and when, at the top of every paper from a stay.
List<(String, String)> _stayAbout(Stay s) => [
  ('For', s.name),
  ('Admitted', paperDay(s.admittedAt)),
  if (s.dischargedAt case final d?)
    ('Home', paperDay(d))
  else if (s.expectedHome case final e?)
    ('Home expected', paperDay(e)),
  if ([?s.ward, ?s.bed].isNotEmpty) ('Where', [?s.ward, if (s.bed case final b?) 'bed $b'].join(', ')),
  if (s.doctor case final d?) ('Doctor', d),
];

/// The discharge summary as a PDF made on the phone, exactly as the doctor signed it (Y8a-PDF). Null when it isn't
/// shared with this account or not signed yet.
PaperDoc? staySummaryDoc(Stay s, {DateTime? now}) {
  final sum = s.summary;
  if (sum == null || !s.shares.contains(StayShare.summary)) return null;
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'Discharge summary',
    tone: PaperTone.hospital,
    issuer: s.hospital,
    issuerLines: [?s.city],
    reference: 'Signed ${paperDay(sum.at)}',
    about: _stayAbout(s),
    blocks: [
      const PaperHeading('The summary'),
      for (final para in sum.words.split(RegExp(r'\n\s*\n'))) PaperText(para.trim()),
    ],
    sign: PaperSign(
      label: 'Signed in ApneDoctors OS',
      name: sum.by,
      lines: [s.hospital],
      at: '${paperWhen(sum.at)} India time',
    ),
    small: const [StayCopy.asSigned],
    madeAt: made,
    fileName: paperFileName(['discharge summary', s.hospital], made),
    title: 'Discharge summary from ${s.hospital}',
  );
}

/// Medicines for home as a PDF, each line exactly as the doctor wrote it. Null when not shared or none written.
PaperDoc? stayMedsDoc(Stay s, {DateTime? now}) {
  final meds = s.medicines;
  if (meds == null || meds.isEmpty) return null;
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'Medicines for home',
    tone: PaperTone.hospital,
    issuer: s.hospital,
    issuerLines: [?s.city],
    about: _stayAbout(s),
    blocks: [
      const PaperHeading('As the doctor wrote them'),
      PaperMeds([
        for (final m in meds) PaperMed(m.line, lines: ['Written by ${m.by}']),
      ]),
    ],
    small: const [StayCopy.medsLead],
    madeAt: made,
    fileName: paperFileName(['medicines for home', s.hospital], made),
    title: 'Medicines for home from ${s.hospital}',
  );
}

/// The bill as a PDF: each line as the hospital wrote it, the deposit, the insurer's share and what's left. A bill not
/// finalised says it may still change (PDF-15). Null when the bill isn't shared.
PaperDoc? stayBillDoc(Stay s, {DateTime? now}) {
  final b = s.bill;
  if (b == null) return null;
  final made = now ?? clock.now();
  return PaperDoc(
    kind: b.finalisedAt == null ? 'Running bill' : 'Final bill',
    tone: PaperTone.bill,
    issuer: s.hospital,
    issuerLines: [?s.city],
    reference: b.finalisedAt == null ? 'As of ${paperWhen(made)}' : 'Final ${paperDay(b.finalisedAt!)}',
    about: _stayAbout(s),
    stamp: b.finalisedAt == null ? 'A running bill: it changes until the hospital finalises it.' : null,
    blocks: [
      const PaperHeading('Each line, as the hospital wrote it'),
      for (final l in b.lines) PaperSum(l.name, rupees(l.paise)),
      PaperSum(b.finalisedAt == null ? StayCopy.total : 'Total', rupees(b.totalPaise), strong: true),
      PaperSum(StayCopy.deposit, rupees(b.depositPaise)),
      if (b.insurerPaise > 0) PaperSum(StayCopy.insurer, rupees(b.insurerPaise)),
      PaperSum(StayCopy.left, rupees(b.leftPaise), strong: true),
    ],
    small: const ['This is the hospital’s bill as it keeps it. It isn’t a receipt.', StayCopy.payAtDesk],
    madeAt: made,
    fileName: paperFileName([b.finalisedAt == null ? 'running bill' : 'bill', s.hospital], made),
    title: 'Bill from ${s.hospital}',
  );
}

/// The white capsule that shares a paper from a stay as a PDF; any refusal is said under it.
class _PdfButton extends StatefulWidget {
  const _PdfButton(this.doc);
  final PaperDoc doc;

  @override
  State<_PdfButton> createState() => _PdfButtonState();
}

class _PdfButtonState extends State<_PdfButton> {
  String? _wrong;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CapsuleButton(
        label: PaperWords.shareAsPdf,
        tone: CapsuleTone.white,
        expand: true,
        onPressed: () async {
          final w = await LiveWorld.read(context)?.save(SharePdf(widget.doc));
          if (mounted) setState(() => _wrong = w);
        },
      ),
      if (_wrong case final w?)
        Semantics(liveRegion: true, child: Txt.label(w, color: Porcelain.of(context).colors.errorDeep)),
    ],
  );
}
