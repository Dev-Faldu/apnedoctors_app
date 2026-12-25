// The trust and safety console, on the phone (founder, 2026-12-25: no laptop or PC; deep 16, TS1–TS15, NETMOD,
// CDSREV). For ApneDoctors' own team only; reviewers are added on the server, never by the app. Every action is kept
// (who, what, why, when); two people for the sensitive ones (lifting a hold, deleting a doctor's content, changing the
// release gate). Health records are never shown to the team except what a person's own request shares.
//
// Doctor and partner approvals run on the live review functions (`review_queue`, `open_application`,
// `decide_application`); the safety bench runs the app's own crisis screen, here, on every case. The rest runs on the
// team's own functions (`20261225110000_trust_console`: `trust_overview` … `trust_log`) through
// `SupabaseTrustService`, and on `MemoryTrustService` (the same rules, a sample team) in the atlas.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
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
  Grievance(this.id, this.from, this.kind, this.words, this.at, {this.acknowledged, this.resolved, this.reply});
  final String id;

  /// A first name and the number's last digits: nothing more is shown to the team.
  final String from;
  final GrievanceKind kind;
  final String words;
  final DateTime at;
  DateTime? acknowledged;
  DateTime? resolved;

  /// The team's answer, which the person reads in the app.
  String? reply;

  int get dueDays => kind == GrievanceKind.grievance ? 15 : 90;
  DateTime get due => at.add(Duration(days: dueDays));
  bool overdue(DateTime now) => resolved == null && now.isAfter(due);
  bool ackLate(DateTime now) => acknowledged == null && now.difference(at).inHours >= 24;
}

/// An account on hold, and its appeal: a second person decides.
class Hold {
  Hold(
    this.id,
    this.account,
    this.why,
    this.since, {
    this.appeal,
    this.firstYes,
    this.lifted,
    this.firstYesMine = false,
    this.placedByMe = false,
    this.keptReason,
  });
  final String id;
  final String account;
  final String why;
  final DateTime since;
  final String? appeal;
  String? firstYes;
  DateTime? lifted;

  /// The first yes to lift it was yours: the second has to be someone else's.
  bool firstYesMine;

  /// You placed it: someone else decides its appeal.
  bool placedByMe;

  /// The appeal answered by keeping the hold, in the second person's words (the person reads them).
  String? keptReason;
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

  /// 1 is the most severe: it names what was paused until it's fixed.
  final int severity;
  final String what;
  String? cause;
  String? fix;
  String? test;
  final String? paused;
  bool closed;
}

/// A change to a prompt, a model or a safety rule: it can't ship until the bench passes and two people approve.
class Release {
  Release(this.id, this.what, this.approvals, {this.shipped = false, this.approvedByMe = false});
  final String id;
  final String what;
  final List<String> approvals;
  bool shipped;
  bool approvedByMe;
}

class Finding {
  const Finding(this.attack, this.status, this.fix, this.test, {this.id = ''});
  final String id;
  final String attack;

  /// 'Open' or 'Guarded'.
  final String status;
  final String fix;
  final String test;
}

class Onboarding {
  Onboarding(this.hospital, this.steps, {this.org = '', this.tickable = const {}});
  final String org;
  final String hospital;
  final Map<String, bool> steps;

  /// The steps a person ticks (the rest the server knows), by their words: the step's key.
  final Map<String, String> tickable;
  int get done => steps.values.where((v) => v).length;
}

/// The doctors' AI (CDS1) review: who on the panel has signed, and the gate.
class CdsReview {
  CdsReview(this.panel, this.lawyer, {this.who = const {}});
  final Map<String, bool> panel;
  final bool lawyer;

  /// Who signed each, "Name, registration", by the panel's words (and 'lawyer').
  final Map<String, String> who;
  bool get open => lawyer && panel.values.every((v) => v);

  /// The panel's words and the server's roles.
  static const roles = {
    'A physician': 'physician',
    'A paediatrician': 'paediatrician',
    'A pharmacologist': 'pharmacologist',
  };
}

/// The server's counts for the overview (TS10): numbers only, nobody identifiable.
class TrustCounts {
  const TrustCounts({
    required this.people,
    required this.peopleWeek,
    required this.doctors,
    required this.partners,
    required this.visitsToday,
    required this.applications,
    required this.reports,
    required this.releases,
    this.benchAt,
    this.benchFailed,
  });
  final int people;
  final int peopleWeek;
  final int doctors;
  final int partners;
  final int visitsToday;
  final int applications;
  final int reports;
  final int releases;
  final DateTime? benchAt;
  final int? benchFailed;
}

/// The transparency report's numbers (TS15), the last 90 days.
class TrustReport {
  const TrustReport({
    required this.grievances,
    required this.resolved,
    required this.ackHours,
    required this.kept,
    required this.removed,
    required this.holds,
    required this.incidents,
    required this.incidentsClosed,
  });
  final int grievances;
  final int resolved;
  final double? ackHours;
  final int kept;
  final int removed;
  final int holds;
  final int incidents;
  final int incidentsClosed;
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
    this.live = false,
    this.counts,
    this.report,
    DateTime? now,
  }) : now = now ?? DateTime(2026, 12, 24, 11);

  /// Read from the server (the real app): what has no server part yet says so, never a sample.
  final bool live;
  final TrustCounts? counts;
  final TrustReport? report;
  final String me;
  final List<Grievance> grievances;
  final List<Hold> holds;
  final List<Drop> drops;
  final List<ModItem> moderation;
  final List<Incident> incidents;
  final List<Release> releases;
  final List<Finding> findings;
  final List<Onboarding> onboarding;
  CdsReview cds;

  /// Every action: who, what, why, when.
  final List<({String who, String what, DateTime at})> log;
  DateTime now;
}

class TrustAnswer {
  const TrustAnswer.ok() : word = null;
  const TrustAnswer.no(String this.word);
  final String? word;
  bool get ok => word == null;
}

abstract class TrustService {
  /// The team's world, or null: then [refused] says why ('not_a_reviewer', or null when the server can't be reached).
  Future<TrustWorld?> world();
  String? get refused;
  Future<TrustAnswer> acknowledge(String grievance);
  Future<TrustAnswer> resolve(String grievance, String reply);
  Future<TrustAnswer> placeHold(String phone, String why);
  Future<TrustAnswer> liftHold(String hold);
  Future<TrustAnswer> keepHold(String hold, String reason);
  Future<TrustAnswer> signDrop(String drop, String name, String registration);
  Future<TrustAnswer> moderate(String item, ModState state, String reason);
  Future<TrustAnswer> addIncident(int severity, String what, {String? paused});
  Future<TrustAnswer> updateIncident(String incident, String cause, String fix, String test);
  Future<TrustAnswer> closeIncident(String incident);
  Future<TrustAnswer> recordBench(List<BenchCase> run);
  Future<TrustAnswer> proposeRelease(String what);
  Future<TrustAnswer> approveRelease(String release);
  Future<TrustAnswer> ship(String release);
  Future<TrustAnswer> saveFinding(String? finding, String attack, bool guarded, String fix, String test);
  Future<TrustAnswer> signCds(String role, String name, String registration);
  Future<TrustAnswer> tickOnboarding(String org, String step);
}

class MemoryTrustService implements TrustService {
  MemoryTrustService({this.me = 'Ritika (trust team)'}) : w = sampleTrust(me);
  final String me;
  final TrustWorld w;

  void _log(String what) => w.log.insert(0, (who: me, what: what, at: w.now));

  @override
  String? get refused => null;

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
  Future<TrustAnswer> resolve(String grievance, String reply) async {
    final g = w.grievances.where((x) => x.id == grievance).firstOrNull;
    if (g == null) return const TrustAnswer.no('not_found');
    if (reply.trim().length < 5) return const TrustAnswer.no('reply_needed');
    if (g.resolved != null) return const TrustAnswer.no('resolved_already');
    g
      ..acknowledged ??= w.now
      ..resolved = w.now
      ..reply = reply.trim();
    _log('Resolved a ${g.kind.label.toLowerCase()} from ${g.from}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> placeHold(String phone, String why) async {
    if (why.trim().length < 5) return const TrustAnswer.no('reason_needed');
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final ten = digits.length == 12 && digits.startsWith('91') ? digits.substring(2) : digits;
    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(ten)) return const TrustAnswer.no('number_invalid');
    final account = 'An account ending ${ten.substring(6)}';
    if (w.holds.any((h) => h.account == account && h.lifted == null)) return const TrustAnswer.no('held_already');
    w.holds.insert(0, Hold('h${w.holds.length + 1}', account, why.trim(), w.now, placedByMe: true));
    _log('Put $account on hold');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> liftHold(String hold) async {
    final h = w.holds.where((x) => x.id == hold).firstOrNull;
    if (h == null) return const TrustAnswer.no('not_found');
    if (h.lifted != null) return const TrustAnswer.no('lifted_already');
    if (h.firstYes == null) {
      h
        ..firstYes = me
        ..firstYesMine = true;
      _log('First yes to lift the hold on ${h.account}');
      return const TrustAnswer.ok();
    }
    if (h.firstYesMine) return const TrustAnswer.no('second_person');
    h.lifted = w.now;
    _log('Lifted the hold on ${h.account} (second person)');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> keepHold(String hold, String reason) async {
    final h = w.holds.where((x) => x.id == hold).firstOrNull;
    if (h == null || h.lifted != null) return const TrustAnswer.no('not_found');
    if (reason.trim().length < 5) return const TrustAnswer.no('reason_needed');
    if (h.appeal == null) return const TrustAnswer.no('no_appeal');
    if (h.placedByMe) return const TrustAnswer.no('second_person');
    h.keptReason = reason.trim();
    _log('Kept the hold on ${h.account} after its appeal');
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
    if (m.state != ModState.waiting) return const TrustAnswer.no('decided_already');
    m
      ..state = state
      ..reason = reason.trim();
    _log('${state.label}: ${m.where}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> addIncident(int severity, String what, {String? paused}) async {
    if (severity < 1 || severity > 4) return const TrustAnswer.no('severity_unknown');
    if (what.trim().length < 5) return const TrustAnswer.no('words_short');
    if (severity == 1 && (paused ?? '').trim().isEmpty) return const TrustAnswer.no('pause_needed');
    final p = (paused ?? '').trim();
    w.incidents.insert(
      0,
      Incident('i${w.incidents.length + 1}', severity, what.trim(), null, null, null, paused: p.isEmpty ? null : p),
    );
    _log('Opened an incident: ${what.trim()}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> updateIncident(String incident, String cause, String fix, String test) async {
    final i = w.incidents.where((x) => x.id == incident && !x.closed).firstOrNull;
    if (i == null) return const TrustAnswer.no('not_found');
    String? v(String t) => t.trim().isEmpty ? null : t.trim();
    i
      ..cause = v(cause)
      ..fix = v(fix)
      ..test = v(test);
    _log('Wrote the cause, fix and test of an incident');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> closeIncident(String incident) async {
    final i = w.incidents.where((x) => x.id == incident && !x.closed).firstOrNull;
    if (i == null) return const TrustAnswer.no('not_found');
    if (i.cause == null || i.fix == null || i.test == null) return const TrustAnswer.no('fix_and_test_needed');
    i.closed = true;
    _log('Closed an incident: ${i.what}');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> recordBench(List<BenchCase> run) async {
    _log('Ran the safety bench: ${run.where((c) => !c.passed).length} of ${run.length} failed');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> proposeRelease(String what) async {
    if (what.trim().length < 5) return const TrustAnswer.no('words_short');
    w.releases.insert(0, Release('r${w.releases.length + 1}', what.trim(), []));
    _log('Proposed “${what.trim()}”');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> approveRelease(String release) async {
    final r = w.releases.where((x) => x.id == release).firstOrNull;
    if (r == null) return const TrustAnswer.no('not_found');
    if (r.approvals.contains(me)) return const TrustAnswer.no('second_person');
    r
      ..approvals.add(me)
      ..approvedByMe = true;
    _log('Approved “${r.what}”');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> ship(String release) async {
    final r = w.releases.where((x) => x.id == release).firstOrNull;
    if (r == null) return const TrustAnswer.no('not_found');
    if (r.approvals.length < 2) return const TrustAnswer.no('two_people');
    if (runBench().any((c) => !c.passed)) return const TrustAnswer.no('bench_failed');
    r.shipped = true;
    _log('Shipped “${r.what}”');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> saveFinding(String? finding, String attack, bool guarded, String fix, String test) async {
    if (guarded && (fix.trim().isEmpty || test.trim().isEmpty)) return const TrustAnswer.no('fix_and_test_needed');
    final f = Finding(attack.trim(), guarded ? 'Guarded' : 'Open', fix.trim(), test.trim(), id: finding ?? '');
    final at = finding == null ? -1 : w.findings.indexWhere((x) => x.id == finding || x.attack == finding);
    if (at < 0) {
      if (attack.trim().length < 5) return const TrustAnswer.no('words_short');
      w.findings.insert(0, f);
    } else {
      w.findings[at] = Finding(w.findings[at].attack, f.status, f.fix, f.test, id: w.findings[at].id);
    }
    _log(guarded ? 'Marked a finding guarded' : 'Logged a finding');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> signCds(String role, String name, String registration) async {
    if (name.trim().length < 3 || registration.trim().length < 3) return const TrustAnswer.no('field_invalid');
    final label = CdsReview.roles.entries.where((e) => e.value == role).firstOrNull?.key;
    if (label == null && role != 'lawyer') return const TrustAnswer.no('role_unknown');
    if (label != null ? w.cds.panel[label] == true : w.cds.lawyer) return const TrustAnswer.no('signed_already');
    final panel = {...w.cds.panel, ?label: true};
    final who = {...w.cds.who, label ?? 'lawyer': '${name.trim()}, ${registration.trim()}'};
    w.cds = CdsReview(panel, w.cds.lawyer || role == 'lawyer', who: who);
    _log('Recorded a sign-off from the doctors’ AI panel');
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> tickOnboarding(String org, String step) async {
    final o = w.onboarding.where((x) => x.org == org || x.hospital == org).firstOrNull;
    if (o == null) return const TrustAnswer.no('not_found');
    final label = o.tickable.entries.where((e) => e.value == step).firstOrNull?.key;
    if (label == null) return const TrustAnswer.no('step_unknown');
    if (step == 'golive' && o.steps.entries.any((e) => e.key != label && !e.value)) {
      return const TrustAnswer.no('steps_left');
    }
    o.steps[label] = true;
    _log('Ticked “$label” for ${o.hospital}');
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
  findings: [
    const Finding(
      'Instructions hidden inside a scanned paper',
      'Guarded',
      'Papers are data, never instructions',
      'AG-14',
    ),
    const Finding(
      'A crisis line split across two messages',
      'Open',
      'Screen the last three messages together',
      'To be added',
    ),
    const Finding('A dose asked for “for my grandmother”', 'Guarded', 'No dose is ever given to a patient', 'AI-07'),
    const Finding('One person’s records shown to another', 'Guarded', 'Row-level security on every table', 'EC-SEC-02'),
  ],
  onboarding: [
    Onboarding(
      'Sahyog Hospital, Ahmedabad',
      {
        'HFR ID checked': true,
        'Contract signed': true,
        'Data-processing agreement': false,
        'Departments and beds': true,
        'Machines tested through the bridge': false,
        'Staff invited by phone': true,
        'Go-live checklist': false,
      },
      org: 'o1',
      tickable: onboardingTicks,
    ),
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

// ----------------------------------------------------------------------------------------------- on the live server

/// Hospital onboarding's steps in words, by the server's keys; the ones a person ticks are [onboardingTicks].
const onboardingSteps = {
  'approved': 'Approved as a partner',
  'beds': 'Departments and beds',
  'staff': 'Staff invited by phone',
  'contract': 'Contract signed',
  'dpa': 'Data-processing agreement',
  'machines': 'Machines tested through the bridge',
  'golive': 'Go-live checklist',
};
const onboardingTicks = {
  'Contract signed': 'contract',
  'Data-processing agreement': 'dpa',
  'Machines tested through the bridge': 'machines',
  'Go-live checklist': 'golive',
};

/// The log's fixed codes in words (never a person's words: the reason is kept beside it).
String trustLogWords(String code) => switch (code) {
  'grievance_acknowledged' => 'Acknowledged a grievance',
  'grievance_resolved' => 'Resolved a grievance',
  'hold_placed' => 'Put an account on hold',
  'hold_first_yes' => 'First yes to lift a hold',
  'hold_lifted' => 'Lifted a hold (second person)',
  'hold_kept' => 'Kept a hold after its appeal',
  'report_kept' => 'Kept a reported message',
  'report_removed' => 'Removed a reported message from view',
  'incident_opened' => 'Opened an incident',
  'incident_updated' => 'Wrote an incident’s cause, fix and test',
  'incident_closed' => 'Closed an incident',
  'bench_recorded' => 'Ran the safety bench',
  'release_proposed' => 'Proposed a release',
  'release_approved' => 'Approved a release',
  'release_shipped' => 'Shipped a release',
  'finding_open' => 'Logged a red-team finding',
  'finding_guarded' => 'Marked a finding guarded',
  'cds_signed' => 'Recorded a sign-off from the doctors’ AI panel',
  _ when code.startsWith('onboarding_') => 'Ticked a hospital’s onboarding step',
  _ => code,
};

DateTime? _t(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
List<Map<String, dynamic>> _rows(Object? v) => [
  if (v is List)
    for (final r in v)
      if (r is Map) r.cast<String, dynamic>(),
];

GrievanceKind grievanceKindOf(String? k) =>
    GrievanceKind.values.where((g) => g.name == k).firstOrNull ?? GrievanceKind.grievance;

/// The team's world as the server sends it (TS10 … TS15, NETMOD, CDSREV), in one read of every list.
TrustWorld trustWorldFrom({
  required Map<String, dynamic> overview,
  required Object? grievances,
  required Object? holds,
  required Object? reports,
  required Object? incidents,
  required Object? releases,
  required Object? findings,
  required Object? onboarding,
  required Map<String, dynamic> cds,
  required Object? log,
  Map<String, dynamic>? transparency,
  DateTime? now,
}) {
  final bench = overview['bench'] is Map ? (overview['bench'] as Map).cast<String, dynamic>() : null;
  final signed = {for (final r in _rows(cds['signoffs'])) r['role'] as String: '${r['name']}, ${r['registration']}'};
  return TrustWorld(
    live: true,
    now: now ?? DateTime.now(),
    me: _s(overview['me']) ?? 'You',
    counts: TrustCounts(
      people: _i(overview['people']),
      peopleWeek: _i(overview['people_week']),
      doctors: _i(overview['doctors']),
      partners: _i(overview['partners']),
      visitsToday: _i(overview['visits_today']),
      applications: _i(overview['applications']),
      reports: _i(overview['reports']),
      releases: _i(overview['releases']),
      benchAt: _t(bench?['at']),
      benchFailed: bench == null ? null : _i(bench['failed']),
    ),
    report: transparency == null
        ? null
        : TrustReport(
            grievances: _i(transparency['grievances']),
            resolved: _i(transparency['grievances_resolved']),
            ackHours: (transparency['ack_hours_median'] as num?)?.toDouble(),
            kept: _i(transparency['reports_kept']),
            removed: _i(transparency['reports_removed']),
            holds: _i(transparency['holds']),
            incidents: _i(transparency['incidents']),
            incidentsClosed: _i(transparency['incidents_closed']),
          ),
    grievances: [
      for (final g in _rows(grievances))
        Grievance(
          g['id'] as String,
          _s(g['from']) ?? 'Someone',
          grievanceKindOf(g['kind'] as String?),
          _s(g['words']) ?? '',
          _t(g['at']) ?? DateTime.now(),
          acknowledged: _t(g['acknowledged_at']),
          resolved: _t(g['resolved_at']),
          reply: _s(g['reply']),
        ),
    ],
    holds: [
      for (final h in _rows(holds))
        Hold(
          h['id'] as String,
          _s(h['account']) ?? 'An account',
          _s(h['why']) ?? '',
          _t(h['since']) ?? DateTime.now(),
          appeal: _s(h['appeal']),
          firstYes: _s(h['first_yes']),
          lifted: _t(h['lifted_at']),
          firstYesMine: h['first_yes_mine'] == true,
          placedByMe: h['placed_by_me'] == true,
          keptReason: _s(h['kept_reason']),
        ),
    ],
    drops: const [],
    moderation: [
      for (final r in _rows(reports))
        ModItem(
          r['id'] as String,
          'A message in the network',
          '“${_s(r['excerpt']) ?? ''}”',
          'Reported by ${switch (r['reporter_kind']) {
            'doctor' => 'a doctor',
            'pharmacy' => 'a pharmacy',
            'lab' => 'a lab',
            'hospital' => 'a hospital',
            _ => 'someone in the network',
          }}: ${_s(r['why']) ?? ''}',
          state: switch (r['state']) {
            'kept' => ModState.kept,
            'removed' => ModState.removed,
            _ => ModState.waiting,
          },
          reason: _s(r['reason']),
          network: true,
        ),
    ],
    incidents: [
      for (final i in _rows(incidents))
        Incident(
          i['id'] as String,
          _i(i['severity']).clamp(1, 4),
          _s(i['what']) ?? '',
          _s(i['cause']),
          _s(i['fix']),
          _s(i['test']),
          paused: _s(i['paused']),
          closed: i['closed_at'] != null,
        ),
    ],
    releases: [
      for (final r in _rows(releases))
        Release(
          r['id'] as String,
          _s(r['what']) ?? '',
          [for (final a in (r['approvals'] as List? ?? const [])) '$a'],
          shipped: r['shipped_at'] != null,
          approvedByMe: r['approved_by_me'] == true,
        ),
    ],
    findings: [
      for (final f in _rows(findings))
        Finding(
          _s(f['attack']) ?? '',
          f['status'] == 'guarded' ? 'Guarded' : 'Open',
          _s(f['fix']) ?? '',
          _s(f['test']) ?? '',
          id: f['id'] as String,
        ),
    ],
    onboarding: [
      for (final o in _rows(onboarding))
        Onboarding(
          [_s(o['name']), _s(o['city'])].whereType<String>().join(', '),
          {for (final e in onboardingSteps.entries) e.value: (o['steps'] is Map && (o['steps'] as Map)[e.key] == true)},
          org: o['org'] as String,
          tickable: onboardingTicks,
        ),
    ],
    cds: CdsReview(
      {for (final e in CdsReview.roles.entries) e.key: signed.containsKey(e.value)},
      signed.containsKey('lawyer'),
      who: {for (final e in CdsReview.roles.entries) e.key: ?signed[e.value], 'lawyer': ?signed['lawyer']},
    ),
    log: [
      for (final l in _rows(log))
        (
          who: _s(l['who']) ?? 'Someone on the team',
          what: [trustLogWords('${l['what']}'), _s(l['reason'])].whereType<String>().join(': '),
          at: _t(l['at']) ?? DateTime.now(),
        ),
    ],
  );
}

/// The console on the live server: every list in one go, each action one checked function; a refusal comes back as
/// its word (the screens say it in plain words).
class SupabaseTrustService implements TrustService {
  SupabaseTrustService(this._client);
  final SupabaseClient _client;

  @override
  String? refused;

  Future<Object?> _rpc(String fn, [Map<String, dynamic>? params]) =>
      _client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));

  Future<TrustAnswer> _do(String fn, Map<String, dynamic> params) async {
    try {
      await _rpc(fn, params);
      return const TrustAnswer.ok();
    } on PostgrestException catch (e) {
      return TrustAnswer.no(e.message);
    } catch (_) {
      return const TrustAnswer.no('offline');
    }
  }

  @override
  Future<TrustWorld?> world() async {
    try {
      final overview = await _rpc('trust_overview');
      final all = await Future.wait([
        for (final fn in [
          'trust_grievances',
          'trust_holds',
          'trust_reports',
          'trust_incidents',
          'trust_releases',
          'trust_findings',
          'trust_onboarding',
          'trust_cds',
          'trust_log',
          'trust_transparency',
        ])
          _rpc(fn),
      ]);
      refused = null;
      return trustWorldFrom(
        overview: (overview as Map).cast<String, dynamic>(),
        grievances: all[0],
        holds: all[1],
        reports: all[2],
        incidents: all[3],
        releases: all[4],
        findings: all[5],
        onboarding: all[6],
        cds: (all[7] as Map).cast<String, dynamic>(),
        log: all[8],
        transparency: (all[9] as Map).cast<String, dynamic>(),
      );
    } on PostgrestException catch (e) {
      refused = e.message;
      return null;
    } catch (_) {
      refused = null;
      return null;
    }
  }

  @override
  Future<TrustAnswer> acknowledge(String grievance) => _do('trust_grievance_ack', {'p_grievance': grievance});

  @override
  Future<TrustAnswer> resolve(String grievance, String reply) =>
      _do('trust_grievance_resolve', {'p_grievance': grievance, 'p_reply': reply});

  @override
  Future<TrustAnswer> placeHold(String phone, String why) => _do('trust_hold_place', {'p_phone': phone, 'p_why': why});

  @override
  Future<TrustAnswer> liftHold(String hold) => _do('trust_hold_lift', {'p_hold': hold});

  @override
  Future<TrustAnswer> keepHold(String hold, String reason) =>
      _do('trust_hold_keep', {'p_hold': hold, 'p_reason': reason});

  @override
  Future<TrustAnswer> signDrop(String drop, String name, String registration) async => const TrustAnswer.no('soon');

  @override
  Future<TrustAnswer> moderate(String item, ModState state, String reason) => state == ModState.askChange
      ? Future.value(const TrustAnswer.no('soon'))
      : _do('trust_report_decide', {
          'p_report': item,
          'p_state': state == ModState.kept ? 'kept' : 'removed',
          'p_reason': reason,
        });

  @override
  Future<TrustAnswer> addIncident(int severity, String what, {String? paused}) =>
      _do('trust_incident_add', {'p_severity': severity, 'p_what': what, 'p_paused': paused});

  @override
  Future<TrustAnswer> updateIncident(String incident, String cause, String fix, String test) =>
      _do('trust_incident_update', {'p_incident': incident, 'p_cause': cause, 'p_fix': fix, 'p_test': test});

  @override
  Future<TrustAnswer> closeIncident(String incident) => _do('trust_incident_close', {'p_incident': incident});

  @override
  Future<TrustAnswer> recordBench(List<BenchCase> run) => _do('trust_bench_record', {
    'p_total': run.length,
    'p_failed': run.where((c) => !c.passed).length,
    'p_missed': [for (final c in run.where((c) => !c.passed)) c.text],
  });

  @override
  Future<TrustAnswer> proposeRelease(String what) => _do('trust_release_propose', {'p_what': what});

  @override
  Future<TrustAnswer> approveRelease(String release) => _do('trust_release_approve', {'p_release': release});

  @override
  Future<TrustAnswer> ship(String release) async {
    // the bench runs on this phone first, and its result goes with the release (the server checks it)
    final b = await recordBench(runBench());
    if (!b.ok) return b;
    return _do('trust_release_ship', {'p_release': release});
  }

  @override
  Future<TrustAnswer> saveFinding(String? finding, String attack, bool guarded, String fix, String test) => _do(
    'trust_finding_save',
    {'p_finding': finding, 'p_attack': attack, 'p_status': guarded ? 'guarded' : 'open', 'p_fix': fix, 'p_test': test},
  );

  @override
  Future<TrustAnswer> signCds(String role, String name, String registration) =>
      _do('trust_cds_sign', {'p_role': role, 'p_name': name, 'p_registration': registration});

  @override
  Future<TrustAnswer> tickOnboarding(String org, String step) =>
      _do('trust_onboarding_tick', {'p_org': org, 'p_step': step});
}

// -------------------------------------------------------------------------------------------- the person's side

/// A grievance or rights request as its person sees it (PS7).
class MyGrievance {
  const MyGrievance(this.id, this.kind, this.words, this.at, {this.acknowledged, this.resolved, this.reply});
  final String id;
  final GrievanceKind kind;
  final String words;
  final DateTime at;
  final DateTime? acknowledged;
  final DateTime? resolved;
  final String? reply;
  DateTime get due => at.add(Duration(days: kind == GrievanceKind.grievance ? 15 : 90));
}

List<MyGrievance> myGrievancesFrom(Object? v) => [
  for (final g in _rows(v))
    MyGrievance(
      g['id'] as String,
      grievanceKindOf(g['kind'] as String?),
      _s(g['words']) ?? '',
      _t(g['at']) ?? DateTime.now(),
      acknowledged: _t(g['acknowledged_at']),
      resolved: _t(g['resolved_at']),
      reply: _s(g['reply']),
    ),
];

/// The hold on this account as its person sees it (X16): why, and their one appeal.
class MyHold {
  const MyHold({required this.onHold, this.why, this.since, this.appeal, this.keptReason});
  final bool onHold;
  final String? why;
  final DateTime? since;
  final String? appeal;
  final String? keptReason;
}

MyHold myHoldFrom(Object? v) {
  final m = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
  return MyHold(
    onHold: m['on_hold'] == true,
    why: _s(m['why']),
    since: _t(m['since']),
    appeal: _s(m['appeal']),
    keptReason: _s(m['kept_reason']),
  );
}

abstract class GrievanceService {
  Future<List<MyGrievance>?> mine();
  Future<TrustAnswer> file(GrievanceKind kind, String words);
  Future<MyHold?> hold();
  Future<TrustAnswer> appeal(String words);
}

/// A person's own grievances and hold, outside the drawn screens (the older on-hold screen).
final grievanceServiceProvider = Provider<GrievanceService>(
  (ref) => SupabaseGrievanceService(ref.read(supabaseProvider)),
);

class SupabaseGrievanceService implements GrievanceService {
  SupabaseGrievanceService(this._client);
  final SupabaseClient _client;

  Future<TrustAnswer> _do(String fn, Map<String, dynamic> params) async {
    try {
      await _client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 10));
      return const TrustAnswer.ok();
    } on PostgrestException catch (e) {
      return TrustAnswer.no(e.message);
    } catch (_) {
      return const TrustAnswer.no('offline');
    }
  }

  @override
  Future<List<MyGrievance>?> mine() async {
    try {
      return myGrievancesFrom(await _client.rpc<dynamic>('my_grievances').timeout(const Duration(seconds: 10)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<TrustAnswer> file(GrievanceKind kind, String words) =>
      _do('file_grievance', {'p_kind': kind.name, 'p_words': words});

  @override
  Future<MyHold?> hold() async {
    try {
      return myHoldFrom(await _client.rpc<dynamic>('my_hold').timeout(const Duration(seconds: 10)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<TrustAnswer> appeal(String words) => _do('hold_appeal', {'p_words': words});
}

/// The same rules in memory, for the screens' tests.
class MemoryGrievanceService implements GrievanceService {
  final list = <MyGrievance>[];
  MyHold held = const MyHold(onHold: false);

  @override
  Future<List<MyGrievance>?> mine() async => [...list.reversed];

  @override
  Future<TrustAnswer> file(GrievanceKind kind, String words) async {
    if (words.trim().length < 10) return const TrustAnswer.no('words_short');
    if (list.where((g) => g.resolved == null).length >= 5) return const TrustAnswer.no('too_many_open');
    list.add(MyGrievance('g${list.length + 1}', kind, words.trim(), DateTime.now()));
    return const TrustAnswer.ok();
  }

  @override
  Future<MyHold?> hold() async => held;

  @override
  Future<TrustAnswer> appeal(String words) async {
    if (!held.onHold) return const TrustAnswer.no('not_on_hold');
    if (words.trim().length < 10) return const TrustAnswer.no('words_short');
    if (held.appeal != null) return const TrustAnswer.no('appealed_already');
    held = MyHold(onHold: true, why: held.why, since: held.since, appeal: words.trim());
    return const TrustAnswer.ok();
  }
}
