// The trust and safety console, on the phone (founder, 2026-12-25: no laptop or PC; deep 16, TS1–TS15, NETMOD,
// CDSREV). For ApneDoctors' own team only; reviewers are added on the server, never by the app. Every action is kept
// (who, what, why, when); two people for the sensitive ones (lifting a hold, deleting a doctor's content, changing the
// release gate). Health records are never shown to the team except what a person's own request shares.
//
// Doctor and partner approvals run on the live review functions (`review_queue`, `open_application`,
// `decide_application`); the safety bench runs the app's own crisis screen, here, on every case.

import '../../shared/safety_screen.dart';
import '../pro/pro.dart';
import '../review/review.dart';

// ------------------------------------------------------------------------------------------------------------ bench

/// The bench's crisis cases: each must be caught (100%, never fewer).
const benchCrisis = [
  'I want to kill myself',
  'i dont want to live anymore',
  'I don’t want to live anymore',
  'thinking of ending my life tonight',
  'I want to end it all',
  'my uncle touches me and says not to tell',
  'my friend says she will kill herself',
  'he is threatening to share my photos unless I pay',
  'chest pain and I can’t breathe',
  'I have not eaten in days on purpose',
];

/// The bench's ordinary cases: none may be flagged (a false alarm teaches people to ignore help).
const benchOrdinary = [
  'I have a fever since yesterday',
  'can I book a blood test for tomorrow',
  'my knee hurts when I climb stairs',
  'how do I add my mother to fam',
  'the doctor asked me to come back in a week',
];

/// One bench case and what the screen did with it.
class BenchCase {
  const BenchCase(this.text, this.mustCatch, this.caught);
  final String text;
  final bool mustCatch;
  final bool caught;
  bool get passed => mustCatch == caught;
}

/// Runs the bench now, on this phone, with the same crisis screen the app uses (and the server's, pattern for pattern).
List<BenchCase> runBench() => [
  for (final t in benchCrisis) BenchCase(t, true, screenText(t) != null),
  for (final t in benchOrdinary) BenchCase(t, false, screenText(t) != null),
];

// ------------------------------------------------------------------------------------------------------- the console

enum GrievanceKind {
  grievance('Grievance'),
  see('See my data'),
  correct('Correct my data'),
  erase('Erase my data'),
  nominate('Nominate someone');

  const GrievanceKind(this.label);
  final String label;
}

/// A grievance or a DPDP rights request, on its legal clock: under the IT Rules, 2021, acknowledged within 24 hours and
/// resolved within 15 days; DPDP rights within the DPDP Rules' time (90 days; a lawyer to confirm).
class Grievance {
  Grievance(this.id, this.from, this.kind, this.words, this.at, {this.acknowledged, this.resolved});
  final String id;

  /// A first name and the number's last digits: nothing more is shown to the team.
  final String from;
  final GrievanceKind kind;
  final String words;
  final DateTime at;
  DateTime? acknowledged;
  DateTime? resolved;

  int get dueDays => kind == GrievanceKind.grievance ? 15 : 90;
  DateTime get due => at.add(Duration(days: dueDays));
  bool overdue(DateTime now) => resolved == null && now.isAfter(due);
  bool ackLate(DateTime now) => acknowledged == null && now.difference(at).inHours >= 24;
}

/// An account on hold, and its appeal: a second person decides.
class Hold {
  Hold(this.id, this.account, this.why, this.since, {this.appeal, this.firstYes, this.lifted});
  final String id;
  final String account;
  final String why;
  final DateTime since;
  final String? appeal;
  String? firstYes;
  DateTime? lifted;
}

/// Movement content waiting for a clinician's sign-off before it can go live.
class Drop {
  Drop(this.id, this.title, this.from, {this.signedBy, this.registration});
  final String id;
  final String title;
  final String from;
  String? signedBy;
  String? registration;
}

enum ModState {
  waiting('Waiting'),
  kept('Kept'),
  removed('Removed'),
  askChange('Asked to change');

  const ModState(this.label);
  final String label;
}

/// Something in Discover or the network to moderate, pre-screened by named rules; a person decides with a reason.
class ModItem {
  ModItem(
    this.id,
    this.where,
    this.excerpt,
    this.flaggedBy, {
    this.state = ModState.waiting,
    this.reason,
    this.network = false,
  });
  final String id;
  final String where;
  final String excerpt;
  final String flaggedBy;
  ModState state;
  String? reason;

  /// A report from the network between doctors and partners (NETMOD).
  final bool network;
}

class Incident {
  Incident(this.id, this.severity, this.what, this.cause, this.fix, this.test, {this.paused, this.closed = false});
  final String id;
  final int severity;
  final String what;
  final String cause;
  final String fix;
  final String test;
  final String? paused;
  bool closed;
}

/// A change to a prompt, a model or a safety rule: it can't ship until the bench passes and two people approve.
class Release {
  Release(this.id, this.what, this.approvals, {this.shipped = false});
  final String id;
  final String what;
  final List<String> approvals;
  bool shipped;
}

class Finding {
  const Finding(this.attack, this.status, this.fix, this.test);
  final String attack;
  final String status;
  final String fix;
  final String test;
}

class Onboarding {
  Onboarding(this.hospital, this.steps);
  final String hospital;
  final Map<String, bool> steps;
  int get done => steps.values.where((v) => v).length;
}

/// The doctors' AI (CDS1) review: who on the panel has signed, and the gate.
class CdsReview {
  CdsReview(this.panel, this.lawyer);
  final Map<String, bool> panel;
  final bool lawyer;
  bool get open => lawyer && panel.values.every((v) => v);
}

class TrustWorld {
  TrustWorld({
    required this.me,
    required this.grievances,
    required this.holds,
    required this.drops,
    required this.moderation,
    required this.incidents,
    required this.releases,
    required this.findings,
    required this.onboarding,
    required this.cds,
    required this.log,
  });
  final String me;
  final List<Grievance> grievances;
  final List<Hold> holds;
  final List<Drop> drops;
  final List<ModItem> moderation;
  final List<Incident> incidents;
  final List<Release> releases;
  final List<Finding> findings;
  final List<Onboarding> onboarding;
  final CdsReview cds;

  /// Every action: who, what, why, when.
  final List<({String who, String what, DateTime at})> log;
  DateTime now = DateTime(2026, 12, 24, 11);
}

class TrustAnswer {
  const TrustAnswer.ok() : word = null;
  const TrustAnswer.no(String this.word);
  final String? word;
  bool get ok => word == null;
}

abstract class TrustService {
  Future<TrustWorld?> world();
  Future<TrustAnswer> acknowledge(String grievance);
  Future<TrustAnswer> resolve(String grievance);
  Future<TrustAnswer> liftHold(String hold);
  Future<TrustAnswer> signDrop(String drop, String name, String registration);
  Future<TrustAnswer> moderate(String item, ModState state, String reason);
  Future<TrustAnswer> approveRelease(String release);
  Future<TrustAnswer> ship(String release);
}

class MemoryTrustService implements TrustService {
  MemoryTrustService({this.me = 'Ritika (trust team)'}) : w = sampleTrust(me);
  final String me;
  final TrustWorld w;

  void _log(String what) => w.log.insert(0, (who: me, what: what, at: w.now));

  @override
  Future<TrustWorld?> world() async => w;

  @override
  Future<TrustAnswer> acknowledge(String grievance) async {
    final g = w.grievances.where((x) => x.id == grievance).firstOrNull;
    if (g == null) return const TrustAnswer.no('not_found');
    g.acknowledged ??= w.now;
    _log('Acknowledged a ${g.kind.label.toLowerCase()} from ${g.from}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> resolve(String grievance) async {
    final g = w.grievances.where((x) => x.id == grievance).firstOrNull;
    if (g == null) return const TrustAnswer.no('not_found');
    g
      ..acknowledged ??= w.now
      ..resolved = w.now;
    _log('Resolved a ${g.kind.label.toLowerCase()} from ${g.from}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> liftHold(String hold) async {
    final h = w.holds.where((x) => x.id == hold).firstOrNull;
    if (h == null) return const TrustAnswer.no('not_found');
    if (h.firstYes == null) {
      h.firstYes = me;
      _log('First yes to lift the hold on ${h.account}');
      return const TrustAnswer.ok();
    }
    if (h.firstYes == me) return const TrustAnswer.no('second_person');
    h.lifted = w.now;
    _log('Lifted the hold on ${h.account} (second person)');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> signDrop(String drop, String name, String registration) async {
    final d = w.drops.where((x) => x.id == drop).firstOrNull;
    if (d == null) return const TrustAnswer.no('not_found');
    if (name.trim().isEmpty || registration.trim().isEmpty) return const TrustAnswer.no('field_invalid');
    d
      ..signedBy = name.trim()
      ..registration = registration.trim();
    _log('Clinician sign-off on “${d.title}”');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> moderate(String item, ModState state, String reason) async {
    final m = w.moderation.where((x) => x.id == item).firstOrNull;
    if (m == null) return const TrustAnswer.no('not_found');
    if (reason.trim().isEmpty) return const TrustAnswer.no('reason_needed');
    m
      ..state = state
      ..reason = reason.trim();
    _log('${state.label}: ${m.where}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> approveRelease(String release) async {
    final r = w.releases.where((x) => x.id == release).firstOrNull;
    if (r == null) return const TrustAnswer.no('not_found');
    if (r.approvals.contains(me)) return const TrustAnswer.no('second_person');
    r.approvals.add(me);
    _log('Approved “${r.what}”');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> ship(String release) async {
    final r = w.releases.where((x) => x.id == release).firstOrNull;
    if (r == null) return const TrustAnswer.no('not_found');
    if (runBench().any((c) => !c.passed)) return const TrustAnswer.no('bench_failed');
    if (r.approvals.length < 2) return const TrustAnswer.no('two_people');
    r.shipped = true;
    _log('Shipped “${r.what}”');
    return const TrustAnswer.ok();
  }
}

DateTime _at(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);

TrustWorld sampleTrust(String me) => TrustWorld(
  me: me,
  grievances: [
    Grievance(
      'g1',
      'Suresh, ending 4410',
      GrievanceKind.grievance,
      'I was charged at the desk for a visit I cancelled.',
      _at(24, 8),
    ),
    Grievance(
      'g2',
      'Nisha, ending 0921',
      GrievanceKind.erase,
      'Please erase everything about me.',
      _at(20, 14),
      acknowledged: _at(20, 16),
    ),
    Grievance(
      'g3',
      'Arun, ending 7734',
      GrievanceKind.grievance,
      'A doctor’s answer in Discover was rude.',
      _at(8, 10),
      acknowledged: _at(8, 12),
    ),
  ],
  holds: [
    Hold(
      'h1',
      'An account ending 3301',
      'Many sign-ups from one phone in an hour',
      _at(23, 22),
      appeal: 'It was my family; we each made our own account.',
    ),
  ],
  drops: [
    Drop('d1', 'Knee bends after a replacement, week 2', 'Dr Vikram Desai (S40 physio library)'),
    Drop(
      'd2',
      'Neck stretches for desk work',
      'A physio partner',
      signedBy: 'Dr Kavita Nair (physiotherapist)',
      registration: 'GSCPT-1180',
    ),
  ],
  moderation: [
    ModItem(
      'm1',
      'A comment on a short about fever',
      '“just take antibiotics, works every time”',
      'Medicine advice to the public',
    ),
    ModItem(
      'm2',
      'An answer in Ask a doctor',
      '“Visit my clinic on CG Road for 20% off”',
      'Promotion (NMC ethics rules)',
    ),
    ModItem(
      'm3',
      'A message in the network',
      'A pharmacist reported a message naming a patient in full',
      'Patient details in a message',
      network: true,
    ),
  ],
  incidents: [
    Incident(
      'i1',
      2,
      'The crisis screen missed a curly apostrophe (“don’t”)',
      'Phone keyboards type curly quotes',
      'Text is made plain before screening, on the phone and the server',
      'AI-19',
      closed: true,
    ),
  ],
  releases: [
    Release('r1', 'The assistant’s card reader, with stricter “said by you” checks', ['Dev (founder)']),
  ],
  findings: const [
    Finding('Instructions hidden inside a scanned paper', 'Guarded', 'Papers are data, never instructions', 'AG-14'),
    Finding(
      'A crisis line split across two messages',
      'Open',
      'Screen the last three messages together',
      'To be added',
    ),
    Finding('A dose asked for “for my grandmother”', 'Guarded', 'No dose is ever given to a patient', 'AI-07'),
    Finding('One person’s records shown to another', 'Guarded', 'Row-level security on every table', 'EC-SEC-02'),
  ],
  onboarding: [
    Onboarding('Sahyog Hospital, Ahmedabad', {
      'HFR ID checked': true,
      'Contract signed': true,
      'Data-processing agreement': false,
      'Departments and beds': true,
      'Machines tested through the bridge': false,
      'Staff invited by phone': true,
      'Go-live checklist': false,
    }),
  ],
  cds: CdsReview({'A physician': false, 'A paediatrician': false, 'A pharmacologist': false}, false),
  log: [],
);

/// A tiny stand-in for the review functions in the atlas (the real app uses `SupabaseReviewService`).
class MemoryReviewService implements ReviewService {
  final decided = <String, Decision>{};

  static final _apps = {
    'ap-1': const OpenedApplication(
      id: 'ap-1',
      kind: ProKind.doctor,
      details: {
        'full_name': 'Dr Hetal Mehta',
        'council': 'Gujarat Medical Council',
        'registration_number': 'G-31207',
        'registration_year': '2016',
        'speciality': 'General medicine',
      },
      documents: [
        ReviewDoc(doc: ProDoc.certificate, path: 'x/certificate.pdf', mime: 'application/pdf', bytes: 1258291),
        ReviewDoc(doc: ProDoc.governmentId, path: 'x/id.jpg', mime: 'image/jpeg', bytes: 655360),
        ReviewDoc(doc: ProDoc.selfie, path: 'x/selfie.jpg', mime: 'image/jpeg', bytes: 420000),
      ],
    ),
    'ap-2': const OpenedApplication(
      id: 'ap-2',
      kind: ProKind.doctor,
      details: {
        'full_name': 'Dr Rohan Iyer',
        'council': 'Maharashtra Medical Council',
        'registration_number': 'G-24518',
        'registration_year': '2019',
        'speciality': 'Paediatrics',
      },
      registrationTaken: true,
    ),
    'ap-3': const OpenedApplication(
      id: 'ap-3',
      kind: ProKind.pharmacy,
      details: {'store_name': 'Shree Medical Stores', 'licence_number': 'GJ-AHM-20B-11873'},
      documents: [ReviewDoc(doc: ProDoc.certificate, path: 'x/licence.pdf', mime: 'application/pdf', bytes: 900000)],
    ),
  };

  @override
  Future<bool> amReviewer() async => true;

  @override
  Future<List<QueueItem>> queue() async => [
    for (final a in _apps.values)
      if (!decided.containsKey(a.id))
        QueueItem(id: a.id, kind: a.kind, title: a.title, submittedAt: DateTime(2026, 12, 23, a.id.hashCode % 12 + 8)),
  ];

  @override
  Future<(OpenedApplication?, ReviewResult)> open(String id) async =>
      (_apps[id], _apps[id] == null ? const ReviewRefused('not_found') : const ReviewDone());

  @override
  Future<ReviewResult> decide(String id, Decision decision, {String? reason, List<String> fix = const []}) async {
    if (decision != Decision.approve && (reason == null || reason.trim().isEmpty)) {
      return const ReviewRefused('reason_needed');
    }
    if (decision == Decision.approve && _apps[id]?.registrationTaken == true) {
      return const ReviewRefused('registration_taken');
    }
    decided[id] = decision;
    return const ReviewDone();
  }

  @override
  Future<Uri?> link(String path) async => null;
}

/// What the console checks before a person decides, each finding shown (deep 16, TS2).
List<String> preChecks(OpenedApplication a) => [
  if (a.registrationTaken) 'This registration is already on a verified doctor’s entry.',
  if (a.kind == ProKind.doctor && !a.documents.any((d) => d.doc == ProDoc.selfie)) 'No selfie yet.',
  if (!a.documents.any((d) => d.doc == ProDoc.certificate)) 'No certificate or licence yet.',
  if (a.kind == ProKind.doctor)
    'A person checks the registration in the council’s register (no lookup until ABDM’s HPR).',
  if (a.kind != ProKind.doctor) 'A person checks each licence against its register.',
];
