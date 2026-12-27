// ApneDoctors OS on the phone (founder, 2026-12-25: "make sure that apnedoctors_os is not required its there in the phone itself make
// it handy for all the people … no need of laptop or pc"). A hospital, nursing home or clinic runs its whole operation
// from the same app: each person signs in with their own number and sees only their role's part (deep 15, OS1–OS20, and
// what hospitals buy CRM and HMS software for: enquiries answered on a clock, consent signed on the patient's phone,
// complaints tracked). Pure Dart: the models, the rules and the service; the screens draw what they say.
//
// Rules that never bend here: nothing about a patient moves between people without the patient's yes; staff see only
// their role's part; an early warning score is a number with its published bands and the nurse and doctor decide;
// claims flagged are flagged with their reason, never a silent score; patients are never ranked by what they might
// spend; counts and rates only on Management.

/// Who someone is in the hospital, and what their part is.
enum OsRole {
  admin('Hospital admin'),
  doctor('Doctor'),
  nurse('Nurse'),
  reception('Reception'),
  lab('Lab'),
  radiology('Radiology'),
  pharmacy('Pharmacy'),
  billing('Billing'),
  insurance('Insurance desk'),
  ot('OT manager'),
  er('Emergency');

  const OsRole(this.label);
  final String label;
}

/// Every part of ApneDoctors OS, with who opens it.
enum OsModule {
  command('OS1', 'Command centre', 'Beds, OT, OPD, ER and staff, live'),
  forecast('OS2', 'Admissions and discharge by noon', 'Who goes home today, and what holds each one'),
  reception('OS3', 'Reception', 'Tokens, walk-ins and the desk code'),
  balancer('OS4', 'OPD queues', 'Long queues, and moves the patient says yes to'),
  console('OS5', 'Doctor console', 'Your ward round, orders and the pad'),
  nursing('OS6', 'Nursing', 'Your patients, vitals, rounds and handover'),
  beds('OS7', 'Beds', 'Every bed, and when it frees up'),
  ot('OS8', 'OT schedule', 'The day built from real case lengths'),
  lab('OS9', 'Lab desk', 'Samples from the wards'),
  radiology('OS10', 'Radiology', 'Studies by the referring doctor’s urgency'),
  pharmacy('OS11', 'Hospital pharmacy', 'Indents, the NDPS and H1 registers'),
  discharge('OS12', 'Discharge', 'One checklist for each patient'),
  billing('OS13', 'Billing', 'Bills, deposits and the insurer’s share'),
  claims('OS14', 'Insurance claims', 'Packs, and what would get one refused'),
  er('OS15', 'Emergency', 'Triage, beds and ambulances on the way'),
  referrals('OS16', 'Referrals', 'In and out, each with the patient’s yes'),
  staff('OS17', 'Staff and rosters', 'Shifts, cover and registrations'),
  inventory('OS18', 'Stores', 'Consumables and implants, and reorder drafts'),
  management('OS19', 'Management', 'Revenue, quality and waiting, as counts'),
  settings('OS20', 'Hospital settings', 'Departments, beds, roles and tariffs'),
  enquiries('OS21', 'Patient enquiries', 'Every question answered on a clock'),
  consent('OS22', 'Consent forms', 'Signed by the patient on their own phone'),
  helpdesk('OS23', 'Help desk', 'Complaints, each on the hospital’s own clock'),
  estimate('OS24', 'Cost estimates', 'Written before admission; changes only with their yes'),
  attendance('OS25', 'Attendance', 'Staff scan the desk code at the start of a shift'),
  audit('OS26', 'Who looked', 'Every open of a patient’s record, by whom and when'),
  international('OS27', 'From abroad', 'Cases sent by people who live abroad, quoted line by line');

  const OsModule(this.id, this.title, this.line);
  final String id;
  final String title;
  final String line;

  /// Who opens it (the admin opens everything).
  bool openFor(OsRole r) =>
      r == OsRole.admin ||
      switch (this) {
        OsModule.command || OsModule.beds || OsModule.referrals => true,
        OsModule.forecast ||
        OsModule.discharge => {OsRole.doctor, OsRole.nurse, OsRole.billing, OsRole.insurance}.contains(r),
        OsModule.reception || OsModule.enquiries || OsModule.consent || OsModule.helpdesk => r == OsRole.reception,
        OsModule.estimate => r == OsRole.billing || r == OsRole.reception || r == OsRole.insurance,
        OsModule.attendance => true,
        OsModule.audit => false,
        OsModule.balancer => r == OsRole.reception || r == OsRole.doctor,
        OsModule.console => r == OsRole.doctor,
        OsModule.nursing => r == OsRole.nurse || r == OsRole.doctor,
        OsModule.ot => r == OsRole.ot || r == OsRole.doctor,
        OsModule.lab => r == OsRole.lab,
        OsModule.radiology => r == OsRole.radiology,
        OsModule.pharmacy => r == OsRole.pharmacy,
        OsModule.billing => r == OsRole.billing,
        OsModule.claims => r == OsRole.insurance || r == OsRole.billing,
        OsModule.er => r == OsRole.er || r == OsRole.doctor || r == OsRole.nurse,
        OsModule.staff || OsModule.management || OsModule.settings => false,
        OsModule.inventory => r == OsRole.pharmacy || r == OsRole.ot,
        OsModule.international => r == OsRole.doctor || r == OsRole.billing || r == OsRole.insurance,
      };
}

// --------------------------------------------------------------------------------------------------------------- beds

enum BedState {
  free('Free'),
  occupied('Occupied'),
  cleaning('Being cleaned'),
  blocked('Out of use');

  const BedState(this.label);
  final String label;
}

class OsBed {
  OsBed(this.id, this.ward, this.label, this.state, {this.admission});
  final String id;
  final String ward;
  final String label;
  BedState state;
  String? admission;
}

/// What still holds someone going home (OS2, OS12), each with whose it is.
enum Blocker {
  summary('Summary signed', OsRole.doctor),
  medicines('Medicines ready', OsRole.pharmacy),
  bill('Bill final', OsRole.billing),
  insurance('Insurer’s discharge approval', OsRole.insurance),
  transport('Going home arranged', OsRole.reception);

  const Blocker(this.label, this.owner);
  final String label;
  final OsRole owner;
}

class OsAdmission {
  OsAdmission({
    required this.id,
    required this.name,
    required this.age,
    required this.ward,
    required this.bed,
    required this.doctor,
    required this.dept,
    required this.reason,
    required this.admitted,
    required this.expectedHome,
    required this.payer,
    Map<Blocker, DateTime?>? done,
  }) : done = done ?? {};
  final String id;
  final String name;
  final int age;
  final String ward;
  String bed;
  final String doctor;
  final String dept;

  /// Why they're in, as the doctor wrote it.
  final String reason;
  final DateTime admitted;

  /// The doctor's expected day home.
  DateTime expectedHome;

  /// Self, or the insurer's name.
  final String payer;

  /// Each blocker cleared, and when.
  final Map<Blocker, DateTime?> done;

  bool get insured => payer != 'Self';
  List<Blocker> get blockers => [
    for (final b in Blocker.values)
      if ((b != Blocker.insurance || insured) && done[b] == null) b,
  ];
  bool get readyToGo => blockers.isEmpty;
}

// --------------------------------------------------------------------------------------------------------------- OPD

/// One doctor's OPD today (OS3, OS4): who, their department, minutes a visit, the room, how many wait.
class OsQueue {
  OsQueue(
    this.doctor,
    this.dept,
    this.waiting,
    this.minutesEach, {
    this.available = true,
    this.id = '',
    this.deptId,
    this.room,
    this.mine = false,
    this.nowSeeing,
    this.seen = 0,
  });
  final String doctor;
  final String dept;
  int waiting;
  final int minutesEach;

  /// Taking new tokens (false while paused).
  bool available;
  final String id;
  final String? deptId;
  final String? room;

  /// The reader's own OPD.
  final bool mine;
  int? nowSeeing;
  int seen;
  int get waitMinutes => waiting * minutesEach;
}

enum MoveState {
  suggested('Suggested'),
  asked('Asked the patient'),
  patientYes('The patient said yes'),
  patientNo('They said no'),
  accepted('Moved'),
  declined('Staying'),
  withdrawn('Taken back');

  const MoveState(this.label);
  final String label;
}

/// The server's word for a move's state.
MoveState osMoveState(Object? w) => switch (w) {
  'patient_yes' => MoveState.patientYes,
  'patient_no' => MoveState.patientNo,
  'accepted' => MoveState.accepted,
  'declined' => MoveState.declined,
  'withdrawn' => MoveState.withdrawn,
  'asked' => MoveState.asked,
  _ => MoveState.suggested,
};

/// A move between two doctors of one department (OS4). Nobody moves without the patient's yes and the receiving
/// doctor's.
class OsMove {
  OsMove(
    this.id,
    this.patient,
    this.token,
    this.from,
    this.to,
    this.minutesNow,
    this.minutesThen,
    this.state, {
    this.tokenId = '',
    this.toDoctor = '',
    this.onPhone = false,
    this.mine = false,
    this.patientBy,
  });

  /// Empty for a suggestion nobody has asked yet.
  final String id;
  final String patient;
  final int token;
  final String from;
  final String to;
  final int minutesNow;
  final int minutesThen;
  MoveState state;
  final String tokenId;
  final String toDoctor;

  /// The patient follows the token on their phone, so they're asked there.
  final bool onPhone;

  /// The reader is the receiving doctor.
  final bool mine;

  /// Where the patient answered: on their phone or at the desk.
  String? patientBy;
}

/// A token's place in the queue, in words.
String osTokenWords(String status) => switch (status) {
  'called' => 'Called in',
  'in_room' => 'With the doctor',
  'seen' => 'Seen',
  'missed' => 'Didn’t come',
  'moved' => 'Moved',
  'cancelled' => 'Cancelled',
  _ => 'Waiting',
};

class OsToken {
  OsToken(
    this.number,
    this.name,
    this.doctor,
    this.state, {
    this.walkIn = false,
    this.id = '',
    this.doctorId = '',
    this.status = 'waiting',
    this.age,
    this.words,
    this.onPhone = false,
    this.code,
    this.ahead = 0,
    this.movedFrom,
  });
  final int number;
  final String name;
  final String doctor;

  /// In words (`osTokenWords`).
  String state;
  final bool walkIn;
  final String id;
  final String doctorId;

  /// The server's word: waiting, called, in_room, seen, missed, moved, cancelled.
  String status;
  final int? age;

  /// Why they came, in their own words; only for the desk, the ER, the admin and their own doctor.
  String? words;

  /// They follow their place on their own phone.
  bool onPhone;

  /// The slip's code, for the desk only.
  String? code;
  int ahead;
  final int? movedFrom;
  bool get open => status == 'waiting' || status == 'called' || status == 'in_room';
}

// ---------------------------------------------------------------------------------------------------------------- OT

enum CaseState {
  planned('Planned'),
  inTheatre('In theatre'),
  done('Done');

  const CaseState(this.label);
  final String label;
}

class OsCase {
  OsCase(this.id, this.room, this.surgeon, this.procedure, this.patient, this.past, this.state);
  final String id;
  final String room;
  final String surgeon;
  final String procedure;
  final String patient;

  /// This surgeon's own past minutes for this procedure (the length is their middle one).
  final List<int> past;
  CaseState state;
  DateTime? start;

  /// When it finished (a done case), and the day it's on.
  DateTime? ended;
  DateTime? day;

  /// The admission it's for (a case booked for someone in a bed), whose theatre steps reach their app.
  String? admission;

  int get minutes {
    final s = [...past]..sort();
    return s.isEmpty ? 60 : s[s.length ~/ 2];
  }
}

/// Builds the day (OS8): cases in order, each room's cases back to back with [clean] minutes between, from [opens].
/// A proposal: the OT manager approves it.
List<({OsCase c, DateTime start, DateTime end})> otPlan(List<OsCase> cases, DateTime opens, {int clean = 20}) {
  final next = <String, DateTime>{};
  final out = <({OsCase c, DateTime start, DateTime end})>[];
  for (final c in cases) {
    final at = c.start ?? next[c.room] ?? opens;
    final end = c.ended ?? at.add(Duration(minutes: c.minutes));
    out.add((c: c, start: at, end: end));
    next[c.room] = end.add(Duration(minutes: clean));
  }
  return out;
}

// ---------------------------------------------------------------------------------------------------------------- ER

class OsErPatient {
  OsErPatient(this.id, this.name, this.age, this.level, this.since, this.words, {this.bed});
  final String id;
  final String name;
  final int age;

  /// The hospital's own triage scale, 1 most urgent.
  final int level;
  final DateTime since;

  /// Why they came, in their words or the crew's.
  final String words;
  String? bed;
}

/// The medical ID as the person shared it with the crew, word for word.
typedef OsAmbCard = ({String? blood, List<String> allergies, List<String> conditions});

/// An ambulance on ApneDoctors coming to this ER (`hos_er_ahead`, AE-03): the service, the vehicle as registered, the
/// crew's first name, the person's name as given when they asked, how old as the crew was told or judged, the crew's
/// note in their own words, when the crew said they'd arrive, and the medical ID only if the person shared it. The note
/// and the medical ID only reach the ER's doctors, nurses, emergency staff and admin.
class OsAmbulanceIn {
  OsAmbulanceIn({
    required this.id,
    required this.service,
    this.vehicle,
    this.kind,
    this.crew,
    required this.name,
    this.age,
    this.note,
    required this.dueAt,
    this.handedAt,
    this.card,
    this.cardShared = false,
    this.als = false,
    this.seenAt,
    this.seenBy,
  });
  final String id;
  final String service;
  final String? vehicle;

  /// The vehicle's kind in words (Basic life support, Advanced life support, Patient transport).
  final String? kind;
  final String? crew;
  final String name;
  final int? age;

  /// As the crew wrote it; null for the desk.
  final String? note;

  /// When the crew said they'd arrive: when they left plus their own minutes.
  final DateTime dueAt;

  /// The crew marked them handed over before the ER put them on its board.
  final DateTime? handedAt;
  final OsAmbCard? card;
  final bool cardShared;

  /// The person asked for advanced life support.
  final bool als;

  /// When the ER said it was ready, and who.
  DateTime? seenAt;
  String? seenBy;

  /// Minutes until they're due, never below 0.
  int minutesFrom(DateTime now) => dueAt.isBefore(now) ? 0 : dueAt.difference(now).inMinutes;
}

// ----------------------------------------------------------------------------------------------------------- nursing

enum Avpu {
  alert('Alert'),
  confused('New confusion'),
  voice('Voice'),
  pain('Pain'),
  none('Unresponsive');

  const Avpu(this.label);
  final String label;
}

/// Vitals exactly as the nurse took them.
class OsVitals {
  const OsVitals({
    required this.at,
    required this.resp,
    required this.spo2,
    required this.oxygen,
    required this.systolic,
    required this.pulse,
    required this.temp,
    this.avpu = Avpu.alert,
  });
  final DateTime at;
  final int resp;
  final int spo2;
  final bool oxygen;
  final int systolic;
  final int pulse;
  final double temp;
  final Avpu avpu;
}

/// NEWS2 (Royal College of Physicians, 2017; SpO2 scale 1): each part's points and the total, as published.
({int total, bool anyThree, Map<String, int> parts}) news2(OsVitals v) {
  int resp(int x) => x <= 8
      ? 3
      : x <= 11
      ? 1
      : x <= 20
      ? 0
      : x <= 24
      ? 2
      : 3;
  int spo2(int x) => x <= 91
      ? 3
      : x <= 93
      ? 2
      : x <= 95
      ? 1
      : 0;
  int sbp(int x) => x <= 90
      ? 3
      : x <= 100
      ? 2
      : x <= 110
      ? 1
      : x <= 219
      ? 0
      : 3;
  int pulse(int x) => x <= 40
      ? 3
      : x <= 50
      ? 1
      : x <= 90
      ? 0
      : x <= 110
      ? 1
      : x <= 130
      ? 2
      : 3;
  int temp(double x) => x <= 35.0
      ? 3
      : x <= 36.0
      ? 1
      : x <= 38.0
      ? 0
      : x <= 39.0
      ? 1
      : 2;
  final parts = {
    'Breathing rate': resp(v.resp),
    'Oxygen saturation': spo2(v.spo2),
    'On oxygen': v.oxygen ? 2 : 0,
    'Systolic pressure': sbp(v.systolic),
    'Pulse': pulse(v.pulse),
    'Consciousness': v.avpu == Avpu.alert ? 0 : 3,
    'Temperature': temp(v.temp),
  };
  final total = parts.values.fold(0, (a, b) => a + b);
  return (total: total, anyThree: parts.values.any((p) => p == 3), parts: parts);
}

/// NEWS2's published band for a total (and a 3 in any one part).
String news2Band(int total, bool anyThree) => total >= 7
    ? 'High'
    : total >= 5
    ? 'Medium'
    : anyThree
    ? 'Low-medium: a 3 in one part'
    : 'Low';

/// One dose on a round (OS6): the doctor's order exactly as written, ticked as given.
class OsDose {
  OsDose(this.id, this.admission, this.order, this.due);
  final String id;
  final String admission;
  final String order;
  final DateTime due;
  DateTime? given;
  String? givenBy;
}

class OsHandover {
  OsHandover(this.admission, this.recommendation);
  final String admission;
  String recommendation;
  DateTime? signed;
  String? signedBy;
}

// ------------------------------------------------------------------------------------------------- lab and radiology

enum Urgency {
  stat('Stat', 60),
  urgent('Urgent', 240),
  routine('Routine', 1440);

  const Urgency(this.label, this.targetMinutes);
  final String label;

  /// The hospital's turnaround target.
  final int targetMinutes;
}

class OsSample {
  OsSample(this.id, this.ward, this.patient, this.test, this.state, {this.critical, this.admission, this.seenBy});
  final String? admission;

  /// The doctor who marked the critical value seen.
  final String? seenBy;
  final String id;
  final String ward;
  final String patient;
  final String test;
  String state;

  /// A critical value as printed, told to the ward doctor first.
  final String? critical;
}

class OsStudy {
  OsStudy(
    this.id,
    this.patient,
    this.study,
    this.urgency,
    this.asked,
    this.by, {
    this.reported = false,
    this.admission,
  });
  final String? admission;
  final String id;
  final String patient;
  final String study;
  final Urgency urgency;
  final DateTime asked;
  final String by;
  bool reported;
}

// ---------------------------------------------------------------------------------------------------------- pharmacy

class OsIndent {
  OsIndent(this.id, this.ward, this.items, {this.issued = false, this.issuedBy});
  final String? issuedBy;
  final String id;
  final String ward;
  final List<String> items;
  bool issued;
}

/// One NDPS medicine's register line: every dose accounted for.
class OsNdps {
  OsNdps(this.medicine, this.opening, this.received, this.given, {this.destroyed = 0});
  final String medicine;
  final int opening;
  final int received;
  int given;
  final int destroyed;
  int get balance => opening + received - given - destroyed;
}

// ------------------------------------------------------------------------------------------------- bills and claims

class OsBillLine {
  const OsBillLine(this.name, this.paise, {this.id});
  final String name;
  final int paise;
  final String? id;
}

class OsBill {
  OsBill(this.admission, this.lines, this.depositPaise, {this.insurerPaise = 0});
  final String admission;
  final List<OsBillLine> lines;
  final int depositPaise;
  int insurerPaise;
  bool finalised = false;
  int get totalPaise => lines.fold(0, (a, l) => a + l.paise);
  int get patientPaise => totalPaise - insurerPaise - depositPaise;

  /// The bill has run past what was deposited (MocDoc's billing threshold): the desk and the patient are told.
  bool get pastDeposit => totalPaise - insurerPaise > depositPaise;
}

/// What the insurer's rules ask for, by name.
const claimPapers = [
  'Admission note',
  'Doctor’s notes',
  'Investigation reports',
  'Itemised bill',
  'Discharge summary',
  'Policy card and photo ID',
];

class OsClaim {
  OsClaim({
    required this.id,
    required this.admission,
    required this.insurer,
    required this.amountPaise,
    required this.papers,
    required this.policyDays,
    required this.roomPaise,
    required this.roomLimitPaise,
    required this.sumLeftPaise,
    this.accident = false,
    this.copayPct = 0,
    this.second,
  });
  final String id;
  final String admission;
  final String insurer;

  /// The policy's co-payment, as a percent the patient pays.
  final int copayPct;

  /// A second policy, claimed for what the first doesn't pay.
  final String? second;
  int get copayPaise => (amountPaise * copayPct / 100).round();
  final int amountPaise;
  final Set<String> papers;

  /// Days since the policy started.
  final int policyDays;
  final int roomPaise;
  final int roomLimitPaise;
  final int sumLeftPaise;
  final bool accident;
  DateTime? sent;
}

/// Why a claim would likely be refused (OS14), from fixed rules, each with its reason. Never a silent score.
List<String> claimFlags(OsClaim c) => [
  for (final p in claimPapers)
    if (!c.papers.contains(p)) 'Missing: $p',
  if (c.policyDays < 30 && !c.accident)
    'The policy started ${c.policyDays} days ago. Most policies cover only accidents in the first 30 days.',
  if (c.roomPaise > c.roomLimitPaise)
    'The room costs more a day than the policy’s room limit; the insurer may cut every line in proportion.',
  if (c.amountPaise > c.sumLeftPaise) 'The claim is more than the sum insured left on the policy.',
];

// ---------------------------------------------------------------------------------------------- referrals and staff

class OsReferral {
  OsReferral(
    this.id,
    this.incoming,
    this.patient,
    this.other,
    this.why,
    this.consent,
    this.shared,
    this.state, {
    this.admission,
    this.city,
    this.answer,
    this.summary,
  });
  final String id;
  final bool incoming;
  final String patient;

  /// The doctor or hospital at the other end.
  final String other;
  final String why;
  bool consent;
  final List<String> shared;

  /// The server's own state on the live hospital (asked, sent, patient_no, accepted, declined, withdrawn); words in
  /// the sample.
  String state;

  /// The admission it's for (from you), the other hospital's city, the answer in their words, and the summary as
  /// signed when the patient said yes to it (to you; never for the desk).
  final String? admission;
  final String? city;
  String? answer;
  final String? summary;
}

/// A referral's state in words.
String osReferralState(String s) => switch (s) {
  'asked' => 'Waiting for the patient’s yes',
  'sent' => 'Sent with their yes',
  'patient_no' => 'The patient said no',
  'accepted' => 'Accepted',
  'declined' => 'Declined',
  'withdrawn' => 'Taken back',
  _ => s,
};

/// The link from a stay to the patient's own ApneDoctors account (HST-01): waiting with a code, or linked with what
/// they chose to see. Nothing about the stay reaches them before it's linked.
class OsStayLink {
  OsStayLink(this.admission, this.status, {this.shares = const [], this.code, this.expires});
  final String admission;

  /// waiting or linked.
  String status;
  List<String> shares;
  String? code;
  DateTime? expires;
}

/// A medicine for home, exactly as the doctor wrote it; the patient marks it seen.
class OsHomeMed {
  OsHomeMed(this.id, this.admission, this.line, this.by, {this.seen});
  final String id;
  final String admission;
  final String line;
  final String by;
  DateTime? seen;
}

/// The hospital's own consent form, sent to a linked stay and signed or declined on the patient's phone (OS22).
class OsForm {
  OsForm(
    this.id,
    this.admission,
    this.patient,
    this.title,
    this.by,
    this.at, {
    this.signed,
    this.signedName,
    this.declined,
  });
  final String id;
  final String admission;
  final String patient;
  final String title;
  final String by;
  final DateTime at;
  DateTime? signed;
  String? signedName;
  DateTime? declined;
}

enum Shift {
  morning('Morning, 7–3'),
  evening('Evening, 3–11'),
  night('Night, 11–7');

  const Shift(this.label);
  final String label;
}

class OsStaff {
  OsStaff(this.name, this.role, this.unit, this.shift, {this.council, this.registration, this.expires, this.id});

  /// The member's account (the live hospital), for the roster.
  final String? id;
  final String name;
  final OsRole role;
  final String unit;
  Shift? shift;
  final String? council;
  final String? registration;
  final DateTime? expires;
}

/// The hospital's own cover rule for a unit: at most this many patients for each nurse on a shift.
class OsCover {
  const OsCover(this.unit, this.patientsPerNurse, this.patients, {this.ward});
  final String? ward;
  final String unit;
  final int patientsPerNurse;
  final int patients;
  int get nursesNeeded => (patients / patientsPerNurse).ceil();
}

// ------------------------------------------------------------------------------------------------------------ stores

class OsStock {
  OsStock(this.name, this.unit, this.stock, this.perDay, this.planned, {String? id, this.approvedQty})
    : id = id ?? name;
  final String id;

  /// What the admin approved in the last week.
  final int? approvedQty;
  final String name;
  final String unit;
  final int stock;

  /// The middle use a day over the last four weeks.
  final double perDay;

  /// Needed by the surgeries on the OT list in the next 7 days.
  final int planned;
  bool approved = false;

  double get daysLeft => perDay <= 0 ? double.infinity : (stock - planned) / perDay;

  /// A draft for 14 days of use plus what's planned, less what's on the shelf. The admin approves it.
  int get draft => ((perDay * 14) + planned - stock).ceil().clamp(0, 1 << 30);
}

// ------------------------------------------------------------------------------------- enquiries, consent, help desk

enum EnquiryWay {
  app('In the app'),
  call('A call'),
  walkIn('At the desk'),
  whatsapp('WhatsApp');

  const EnquiryWay(this.label);
  final String label;
}

enum EnquiryState {
  open('Waiting for a reply'),
  replied('Replied'),
  booked('Booked'),
  closed('Closed');

  const EnquiryState(this.label);
  final String label;
}

/// A question to the hospital (OS21). Ordered by how long it has waited, never by what the person might spend.
class OsEnquiry {
  OsEnquiry(this.id, this.name, this.way, this.words, this.at, this.state, {this.dept, this.followUp});
  final String id;
  final String name;
  final EnquiryWay way;

  /// Their words.
  final String words;
  final DateTime at;
  EnquiryState state;
  final String? dept;
  DateTime? repliedAt;
  DateTime? followUp;
}

/// A consent form (OS22): the hospital's own words, sent to the patient's phone, signed there by them.
class OsConsent {
  OsConsent(this.id, this.patient, this.form, this.doctor, {this.sent, this.signed});
  final String id;
  final String patient;
  final String form;
  final String doctor;
  DateTime? sent;
  DateTime? signed;
}

/// A complaint (OS23), with its clock: acknowledged within a day, answered within the hospital's days.
class OsComplaint {
  OsComplaint(this.id, this.patient, this.words, this.at, {this.acknowledged, this.answered, this.answer});
  final String id;
  final String patient;
  final String words;
  final DateTime at;
  DateTime? acknowledged;
  DateTime? answered;
  String? answer;
}

// ------------------------------------------------------------------------------- estimates, attendance, audit, rates

/// Who pays, and so which rate plan a line is priced from (MocDoc's multi-level rate plans).
enum Payer {
  cash('Cash'),
  insurer('Insurance'),
  corporate('Company'),
  scheme('Government scheme');

  const Payer(this.label);
  final String label;
}

/// One service's price on each rate plan, as the hospital set it.
class OsRate {
  const OsRate(this.name, this.byPayer);
  final String name;
  final Map<Payer, int> byPayer;
}

/// A written cost estimate (OS24): the hospital's own package or lines, given before admission. It changes only with
/// the patient's yes; ApneDoctors adds nothing to it.
class OsEstimate {
  OsEstimate(this.id, this.patient, this.procedure, this.payer, this.lines, {this.daysLow = 2, this.daysHigh = 4});
  final String id;
  final String patient;
  final String procedure;
  final Payer payer;
  final List<OsBillLine> lines;
  final int daysLow;
  final int daysHigh;
  DateTime? sent;
  DateTime? patientYes;
  int get totalPaise => lines.fold(0, (a, l) => a + l.paise);
}

/// A shift started by scanning the desk code (OS25).
class OsAttendance {
  const OsAttendance(this.name, this.role, this.at, {this.late = false});
  final String name;
  final OsRole role;
  final DateTime at;
  final bool late;
}

/// One open of a patient's record (OS26): kept, never deleted, shown to the patient too.
class OsAudit {
  const OsAudit(this.who, this.role, this.patient, this.what, this.at);
  final String who;
  final OsRole role;
  final String patient;
  final String what;
  final DateTime at;
}

/// Intake and output for a shift (OS6), in millilitres as measured.
class OsFluids {
  const OsFluids(this.admission, this.inMl, this.outMl);
  final String admission;
  final int inMl;
  final int outMl;
  int get balance => inMl - outMl;
}

// ---------------------------------------------------------------------------------------------------------- hospital

class OsHospital {
  OsHospital({
    required this.name,
    required this.city,
    required this.deskCode,
    required this.role,
    required this.me,
    required this.departments,
    required this.beds,
    required this.admissions,
    required this.queues,
    required this.moves,
    required this.tokens,
    required this.cases,
    required this.er,
    required this.ambulances,
    required this.vitals,
    required this.doses,
    required this.handovers,
    required this.samples,
    required this.studies,
    required this.indents,
    required this.ndps,
    required this.bills,
    required this.claims,
    required this.referrals,
    required this.staff,
    required this.cover,
    required this.stock,
    required this.enquiries,
    required this.consents,
    required this.complaints,
    required this.history,
    required this.tariffs,
    required this.rates,
    required this.estimates,
    required this.attendance,
    required this.audit,
    required this.fluids,
  });
  final String name;
  final String city;
  final String deskCode;
  final OsRole role;
  final String me;
  final List<String> departments;
  final List<OsBed> beds;
  final List<OsAdmission> admissions;
  final List<OsQueue> queues;
  final List<OsMove> moves;
  final List<OsToken> tokens;
  final List<OsCase> cases;
  final List<OsErPatient> er;
  final List<OsAmbulanceIn> ambulances;
  final Map<String, List<OsVitals>> vitals;
  final List<OsDose> doses;
  final Map<String, OsHandover> handovers;
  final List<OsSample> samples;
  final List<OsStudy> studies;
  final List<OsIndent> indents;
  final List<OsNdps> ndps;
  final Map<String, OsBill> bills;
  final List<OsClaim> claims;
  final List<OsReferral> referrals;
  final List<OsStaff> staff;
  final List<OsCover> cover;
  final List<OsStock> stock;
  final List<OsEnquiry> enquiries;
  final List<OsConsent> consents;
  final List<OsComplaint> complaints;

  /// Admissions a day over the last eight weeks, by weekday (Monday first): the forecast's own history.
  final List<List<int>> history;
  final List<OsBillLine> tariffs;
  final List<OsRate> rates;
  final List<OsEstimate> estimates;
  final List<OsAttendance> attendance;
  final List<OsAudit> audit;
  final List<OsFluids> fluids;

  OsAdmission? admission(String id) => admissions.where((a) => a.id == id).firstOrNull;
  int bedsIn(BedState s) => beds.where((b) => b.state == s).length;
  List<OsAdmission> get goingToday => admissions.where((a) => _sameDay(a.expectedHome, today)).toList();

  /// India's day and time the hospital is on (the sample's morning; the live hospital reads the clock).
  DateTime today = DateTime(2026, 12, 24);
  DateTime now = DateTime(2026, 12, 24, 10, 30);

  /// Read from the live server (parts with no server part yet say "switches on soon"); false in the sample.
  bool live = false;

  /// Wards with their ids (for beds and the cover rule), the reader's own unit, the OT days approved and by whom, the
  /// hospital's days to answer a complaint, and what was billed by department in the last 30 days (the admin).
  List<OsWard> wards = [];
  String? myUnit;
  Map<DateTime, String> otApproved = {};
  int complaintDays = 7;
  Map<String, int> billed = {};

  /// Each stay's link to the patient's own account, the summaries as signed, medicines for home, the forms sent to
  /// patients' phones, and the hospitals a referral can go to (HST-01 … HST-09).
  Map<String, OsStayLink> links = {};
  Map<String, ({String words, String by, DateTime at})> summaries = {};
  List<OsHomeMed> homeMeds = [];
  List<OsForm> forms = [];

  /// Whether this reader has an OPD part (the desk, doctors, nurses, the ER and the admin), and the moves worth asking
  /// (HOP-05).
  bool opd = true;
  List<OsMove> suggestions = [];

  /// Departments with their ids, to name an OPD doctor's (the sample's ids are their names).
  List<({String id, String name})> opdDepts = [];
}

class OsWard {
  const OsWard(this.id, this.name);
  final String id;
  final String name;
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The forecast for [weekday] (1 Monday … 7 Sunday): a range from the hospital's own last eight weeks, never one number.
({int low, int high}) admissionsRange(OsHospital h, int weekday) {
  final s = [...h.history[weekday - 1]]..sort();
  if (s.isEmpty) return (low: 0, high: 0);
  return (low: s[(s.length * .25).floor()], high: s[((s.length - 1) * .75).ceil()]);
}

/// When a bed is likely to free up: its patient's expected day home, held by any blocker past noon.
DateTime? bedFreeAt(OsHospital h, OsBed b) {
  final a = b.admission == null ? null : h.admission(b.admission!);
  if (a == null) return null;
  final d = a.expectedHome;
  return DateTime(d.year, d.month, d.day, a.readyToGo ? 11 : 15);
}

// ----------------------------------------------------------------------------------------------------------- service

class OsAnswer<T> {
  const OsAnswer.ok(T this.value) : word = null;
  const OsAnswer.no(String this.word) : value = null;
  final T? value;
  final String? word;
  bool get ok => word == null;
}

abstract class ApneDoctorsOsService {
  /// The admission open on a patient's page (the handover, the discharge, the bill); null opens the sample's own.
  String? open;

  Future<OsAnswer<OsHospital>> hospital();

  /// One change of the hospital's day (OsWork says which, with what).
  Future<OsAnswer<bool>> work(OsWork w);

  /// A token at the desk for someone walking in (HOP-02): the name and age as typed, why in their words.
  Future<OsAnswer<OsSlip>> opdToken(String doctor, {required String name, int? age, String? words});
  Future<OsAnswer<bool>> clearBlocker(String admission, Blocker b);
  Future<OsAnswer<bool>> bedCleaned(String bed);
  Future<OsAnswer<bool>> giveDose(String dose);
  Future<OsAnswer<bool>> signHandover(String admission, String recommendation);
  Future<OsAnswer<bool>> approveOt([DateTime? day]);
  Future<OsAnswer<bool>> issueIndent(String indent);
  Future<OsAnswer<bool>> finaliseBill(String admission);
  Future<OsAnswer<bool>> sendClaim(String claim);
  Future<OsAnswer<bool>> approveReorder(String item, [int? qty]);
  Future<OsAnswer<bool>> erToBed(String patient, String bed, {String? doctor, String? reason, String? payer});
  Future<OsAnswer<bool>> replyEnquiry(String enquiry, {DateTime? followUp});
  Future<OsAnswer<bool>> sendConsent(String consent);
  Future<OsAnswer<bool>> answerComplaint(String complaint, String words);
  Future<OsAnswer<bool>> reportStudy(String study);
  Future<OsAnswer<bool>> sendEstimate(String estimate);
  Future<OsAnswer<bool>> checkIn(String deskCode);

  /// The desk's one-time code linking a stay to the patient's own account (8 characters, a day).
  Future<OsAnswer<({String code, DateTime expires})>> stayCode(String admission);

  /// The hospitals a referral can go to, by name.
  Future<OsAnswer<List<({String id, String name, String city})>>> referralPlaces();
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// One change of the hospital's day: the server function and what it takes. The live hospital sends it as it is (the
/// organisation added where it asks for one); the sample applies the same rules in memory.
class OsWork {
  const OsWork._(this.fn, this.params, {this.org = false});
  final String fn;
  final Map<String, Object?> params;

  /// Whether the server function takes the hospital's organisation (`p_org`).
  final bool org;

  factory OsWork.ward(String name) => OsWork._('hos_ward_save', {'p_name': name}, org: true);
  factory OsWork.bed(String ward, String label) => OsWork._('hos_bed_add', {'p_ward': ward, 'p_label': label});
  factory OsWork.dept(String name) => OsWork._('hos_dept_save', {'p_name': name}, org: true);
  factory OsWork.rate(String name, Map<Payer, int> paise) => OsWork._('hos_rate_save', {
    'p_name': name,
    'p_cash': paise[Payer.cash] ?? 0,
    'p_insurer': paise[Payer.insurer] ?? 0,
    'p_corporate': paise[Payer.corporate] ?? 0,
    'p_scheme': paise[Payer.scheme] ?? 0,
  }, org: true);
  factory OsWork.admit({
    required String bed,
    required String name,
    required int age,
    required String reason,
    required String doctor,
    String? dept,
    String payer = 'Self',
    required DateTime expected,
  }) => OsWork._('hos_admit', {
    'p_bed': bed,
    'p_name': name,
    'p_age': age,
    'p_reason': reason,
    'p_doctor': doctor,
    'p_dept': dept,
    'p_payer': payer,
    'p_expected': _day(expected),
  });
  factory OsWork.vitals(String admission, OsVitals v) => OsWork._('hos_vitals_add', {
    'p_admission': admission,
    'p_resp': v.resp,
    'p_spo2': v.spo2,
    'p_oxygen': v.oxygen,
    'p_systolic': v.systolic,
    'p_pulse': v.pulse,
    'p_temp': v.temp,
    'p_avpu': v.avpu.name,
  });
  factory OsWork.expectedHome(String admission, DateTime day) =>
      OsWork._('hos_expected_home', {'p_admission': admission, 'p_day': _day(day)});
  factory OsWork.discharge(String admission) => OsWork._('hos_discharge', {'p_admission': admission});
  factory OsWork.dose(String admission, String order, DateTime due) =>
      OsWork._('hos_dose_add', {'p_admission': admission, 'p_order': order, 'p_due': due.toUtc().toIso8601String()});
  factory OsWork.fluids(String admission, int inMl, int outMl) =>
      OsWork._('hos_fluid_add', {'p_admission': admission, 'p_in': inMl, 'p_out': outMl});
  factory OsWork.otCase(DateTime day, String room, String surgeon, String procedure, String patient) => OsWork._(
    'hos_ot_case_add',
    {'p_day': _day(day), 'p_room': room, 'p_surgeon': surgeon, 'p_procedure': procedure, 'p_patient': patient},
    org: true,
  );
  factory OsWork.otState(String id, String state) => OsWork._('hos_ot_case_state', {'p_case': id, 'p_state': state});
  factory OsWork.sample(String admission, String test) =>
      OsWork._('hos_sample_add', {'p_admission': admission, 'p_test': test});
  factory OsWork.sampleState(String id, String state) =>
      OsWork._('hos_sample_state', {'p_sample': id, 'p_state': state});
  factory OsWork.critical(String id, String value) =>
      OsWork._('hos_sample_critical', {'p_sample': id, 'p_value': value});
  factory OsWork.seen(String id) => OsWork._('hos_sample_seen', {'p_sample': id});
  factory OsWork.study(String admission, String study, Urgency u) =>
      OsWork._('hos_study_add', {'p_admission': admission, 'p_study': study, 'p_urgency': u.name});
  factory OsWork.indent(String ward, List<String> items) =>
      OsWork._('hos_indent_add', {'p_ward': ward, 'p_items': items}, org: true);
  factory OsWork.ndps(String medicine, String kind, int qty, {String? patient}) => OsWork._('hos_ndps_move', {
    'p_medicine': medicine,
    'p_kind': kind,
    'p_qty': qty,
    'p_patient': patient,
  }, org: true);
  factory OsWork.billLine(String admission, String name, int paise) =>
      OsWork._('hos_bill_line_add', {'p_admission': admission, 'p_name': name, 'p_paise': paise});
  factory OsWork.billLineRemove(String id) => OsWork._('hos_bill_line_remove', {'p_line': id});
  factory OsWork.deposit(String admission, int paise) =>
      OsWork._('hos_deposit_add', {'p_admission': admission, 'p_paise': paise});
  factory OsWork.insurerShare(String admission, int paise) =>
      OsWork._('hos_bill_insurer', {'p_admission': admission, 'p_paise': paise});
  factory OsWork.claim({
    required String admission,
    required DateTime policyStart,
    required int roomPaise,
    required int roomLimitPaise,
    required int sumLeftPaise,
    bool accident = false,
    int copayPct = 0,
    String? second,
  }) => OsWork._('hos_claim_save', {
    'p_admission': admission,
    'p_policy_start': _day(policyStart),
    'p_room': roomPaise,
    'p_room_limit': roomLimitPaise,
    'p_sum_left': sumLeftPaise,
    'p_accident': accident,
    'p_copay': copayPct,
    'p_second': second,
  });
  factory OsWork.paper(String claim, String paper, bool on) =>
      OsWork._('hos_claim_paper', {'p_claim': claim, 'p_paper': paper, 'p_on': on});
  factory OsWork.storeItem(String name, String unit, int stock) =>
      OsWork._('hos_store_item_add', {'p_name': name, 'p_unit': unit, 'p_stock': stock}, org: true);
  factory OsWork.storeMove(String item, String kind, int qty) =>
      OsWork._('hos_store_move', {'p_item': item, 'p_kind': kind, 'p_qty': qty});
  factory OsWork.erAdd(String name, int age, int level, String words) =>
      OsWork._('hos_er_add', {'p_name': name, 'p_age': age, 'p_level': level, 'p_words': words}, org: true);
  factory OsWork.erLeft(String id) => OsWork._('hos_er_left', {'p_er': id});

  /// The ER says it's ready for an ambulance coming (the crew and the person see when).
  factory OsWork.erReady(String request) => OsWork._('hos_er_ready', {'p_request': request});

  /// They've arrived: on the board at [level] on the hospital's own scale, with the crew's note as what brought them;
  /// [name] and [age] only to correct or add what the crew sent.
  factory OsWork.erReceive(String request, int level, {String? name, int? age}) =>
      OsWork._('hos_er_receive', {'p_request': request, 'p_level': level, 'p_name': name, 'p_age': age});
  factory OsWork.staff(String member, {String? unit, String? council, String? registration, DateTime? expires}) =>
      OsWork._('hos_staff_save', {
        'p_member': member,
        'p_unit': unit,
        'p_council': council,
        'p_registration': registration,
        'p_expires': expires == null ? null : _day(expires),
      }, org: true);
  factory OsWork.roster(String member, DateTime day, Shift? shift) =>
      OsWork._('hos_roster_set', {'p_member': member, 'p_day': _day(day), 'p_shift': shift?.name}, org: true);
  factory OsWork.cover(String ward, int perNurse) =>
      OsWork._('hos_cover_set', {'p_ward': ward, 'p_per_nurse': perNurse});
  factory OsWork.complaint(String patient, String words) =>
      OsWork._('hos_complaint_add', {'p_patient': patient, 'p_words': words}, org: true);
  factory OsWork.complaintAck(String id) => OsWork._('hos_complaint_ack', {'p_complaint': id});
  factory OsWork.estimate({
    required String patient,
    required String procedure,
    required Payer payer,
    required List<OsBillLine> lines,
    required int daysLow,
    required int daysHigh,
  }) => OsWork._('hos_estimate_save', {
    'p_patient': patient,
    'p_procedure': procedure,
    'p_payer': payer.name,
    'p_lines': [
      for (final l in lines) {'name': l.name, 'paise': l.paise},
    ],
    'p_low': daysLow,
    'p_high': daysHigh,
  }, org: true);
  factory OsWork.estimateYes(String id) => OsWork._('hos_estimate_yes', {'p_estimate': id});
  factory OsWork.enquiry(String name, EnquiryWay way, String words, {String? dept}) => OsWork._('hos_enquiry_add', {
    'p_name': name,
    'p_way': switch (way) {
      EnquiryWay.app => 'app',
      EnquiryWay.call => 'call',
      EnquiryWay.walkIn => 'walk_in',
      EnquiryWay.whatsapp => 'whatsapp',
    },
    'p_words': words,
    'p_dept': dept,
  }, org: true);

  // ---- the patient's stay (20261225130000_hospital_stay)
  factory OsWork.summary(String admission, String words) =>
      OsWork._('hos_summary_sign', {'p_admission': admission, 'p_words': words});
  factory OsWork.homeMed(String admission, String line) =>
      OsWork._('hos_home_med_add', {'p_admission': admission, 'p_line': line});
  factory OsWork.homeMedRemove(String med) => OsWork._('hos_home_med_remove', {'p_med': med});
  factory OsWork.form(String admission, String title, String words) =>
      OsWork._('hos_form_send', {'p_admission': admission, 'p_title': title, 'p_words': words});
  factory OsWork.referral(String admission, String to, String why, List<String> shares) =>
      OsWork._('hos_referral_add', {'p_admission': admission, 'p_to': to, 'p_why': why, 'p_shares': shares});
  factory OsWork.referralAnswer(String referral, {required bool accept, String? words}) =>
      OsWork._('hos_referral_answer', {'p_referral': referral, 'p_accept': accept, 'p_words': words});
  factory OsWork.referralWithdraw(String referral) => OsWork._('hos_referral_withdraw', {'p_referral': referral});
  factory OsWork.otBook(String admission, DateTime day, String room, String surgeon, String procedure) => OsWork._(
    'hos_ot_book',
    {'p_admission': admission, 'p_day': _day(day), 'p_room': room, 'p_surgeon': surgeon, 'p_procedure': procedure},
  );

  // OPD (OS3, OS4; HOP-01 … HOP-09)
  factory OsWork.opdDoctor(String member, {String? dept, required int minutes, String? room}) => OsWork._(
    'hos_opd_doctor_save',
    {'p_member': member, 'p_department': dept, 'p_minutes': minutes, 'p_room': room},
    org: true,
  );
  factory OsWork.opdPause(String doctor, bool paused) =>
      OsWork._('hos_opd_pause', {'p_doctor': doctor, 'p_paused': paused}, org: true);
  factory OsWork.opdDoctorRemove(String doctor) => OsWork._('hos_opd_doctor_remove', {'p_doctor': doctor}, org: true);

  /// called, in_room, seen, missed, waiting (they turned up after all) or cancelled.
  factory OsWork.opdStep(String token, String to) =>
      OsWork._('hos_opd_step', {'p_token': token, 'p_to': to}, org: true);
  factory OsWork.opdMoveAsk(String token, String toDoctor) =>
      OsWork._('hos_opd_move_ask', {'p_token': token, 'p_to': toDoctor}, org: true);

  /// The patient's yes or no said at the desk (only for someone who doesn't follow the token on their phone).
  factory OsWork.opdMoveDesk(String move, {required bool yes}) =>
      OsWork._('hos_opd_move_desk', {'p_move': move, 'p_yes': yes}, org: true);

  /// The receiving doctor accepts (after the patient's yes) or declines.
  factory OsWork.opdMoveDecide(String move, {required bool accept}) =>
      OsWork._('hos_opd_move_decide', {'p_move': move, 'p_accept': accept}, org: true);
  factory OsWork.opdMoveWithdraw(String move) => OsWork._('hos_opd_move_withdraw', {'p_move': move}, org: true);
}

/// A token given at the desk: its number, the slip's code, the doctor and room, how many are ahead and about how long.
typedef OsSlip = ({String id, int token, String code, String doctor, String? room, int ahead, int minutes});

/// A sample's state as the server says it, in words.
String sampleStateLabel(String s) => switch (s) {
  'ordered' => 'Asked for',
  'collected' => 'Collected',
  'received' => 'At the lab',
  'resulted' => 'Result in',
  _ => s,
};
