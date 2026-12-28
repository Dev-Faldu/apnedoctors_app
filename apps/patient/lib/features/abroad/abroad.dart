import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../partners/orders.dart' show rupees;
import '../partners/partners.dart' show MAnswer;
import '../pro/pro.dart' show PickedDoc;

export '../partners/partners.dart' show MAnswer;

part 'abroad_trip.dart';

// Care in India, from abroad (plan deep 18), on `20261227160000_abroad_care` (AB-01–AB-15). Where you live (AB0); a case
// in your words for an adult who lives abroad; its file in your own folder of the private records bucket; a named case
// manager; the hospitals that take cases from abroad, the metros you chose first, then every other city, each group by
// name, never by who pays; your case sent only where you say with only the files you tick; quotes written line by line
// with both of ApneDoctors' fees on each (the same for every hospital, from one setting the team sets); choosing; the
// signed plan and your yes; the care pass at that hospital's desk. We never say what treatment anyone needs: their own
// doctor does, and the hospital's doctors after they examine them.

/// What your own doctor told you you need: the server's fixed list, in a person's words.
enum AbTreatment {
  dentalImplants('dental_implants', 'Dental implants', AbGroup.teeth),
  dentalFullMouth('dental_full_mouth', 'Work on most of my teeth', AbGroup.teeth),
  dentalOther('dental_other', 'Other dental work', AbGroup.teeth),
  kneeReplacement('knee_replacement', 'A knee replacement', AbGroup.joints),
  hipReplacement('hip_replacement', 'A hip replacement', AbGroup.joints),
  jointOther('joint_other', 'Other joint surgery', AbGroup.joints),
  spineSurgery('spine_surgery', 'Spine surgery', AbGroup.joints),
  cataract('cataract', 'Cataract surgery', AbGroup.eyes),
  visionCorrection('vision_correction', 'Vision correction, like LASIK', AbGroup.eyes),
  eyeOther('eye_other', 'Other eye care', AbGroup.eyes),
  heartBypass('heart_bypass', 'Heart bypass surgery', AbGroup.heart),
  heartValve('heart_valve', 'A heart valve procedure', AbGroup.heart),
  heartAngioplasty('heart_angioplasty', 'An angioplasty or a stent', AbGroup.heart),
  heartOther('heart_other', 'Other heart care', AbGroup.heart),
  cancerSurgery('cancer_surgery', 'Cancer surgery', AbGroup.cancer),
  cancerTreatment('cancer_treatment', 'Cancer treatment, like chemotherapy or radiation', AbGroup.cancer),
  kidneyTransplant('kidney_transplant', 'A kidney transplant', AbGroup.transplant),
  liverTransplant('liver_transplant', 'A liver transplant', AbGroup.transplant),
  boneMarrowTransplant('bone_marrow_transplant', 'A bone marrow transplant', AbGroup.transplant),
  fertilityIvf('fertility_ivf', 'IVF and fertility care', AbGroup.fertility),
  cosmeticSurgery('cosmetic_surgery', 'Cosmetic surgery', AbGroup.looks),
  hairTransplant('hair_transplant', 'A hair transplant', AbGroup.looks),
  entSurgery('ent_surgery', 'Ear, nose or throat surgery', AbGroup.surgery),
  womensSurgery('womens_surgery', 'Women’s health surgery', AbGroup.surgery),
  urology('urology', 'Urology', AbGroup.surgery),
  brainSurgery('brain_surgery', 'Brain surgery', AbGroup.surgery),
  healthCheck('health_check', 'A full health check', AbGroup.check),
  other('other', 'Something else', AbGroup.check);

  const AbTreatment(this.key, this.label, this.group);
  final String key;
  final String label;
  final AbGroup group;

  static AbTreatment from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => other);
}

enum AbGroup {
  teeth('Teeth'),
  joints('Joints and spine'),
  eyes('Eyes'),
  heart('Heart'),
  cancer('Cancer care'),
  transplant('Transplants'),
  fertility('Fertility'),
  looks('Cosmetic and hair'),
  surgery('Other surgery'),
  check('A health check, or something else');

  const AbGroup(this.label);
  final String label;
}

/// The metros with international flights, first (founder, 2026-12-27); every other city's hospitals come after them.
enum AbMetro {
  delhi('delhi', 'Delhi NCR'),
  mumbai('mumbai', 'Mumbai'),
  bengaluru('bengaluru', 'Bengaluru'),
  chennai('chennai', 'Chennai'),
  hyderabad('hyderabad', 'Hyderabad'),
  kolkata('kolkata', 'Kolkata'),
  ahmedabad('ahmedabad', 'Ahmedabad'),
  pune('pune', 'Pune');

  const AbMetro(this.key, this.label);
  final String key;
  final String label;

  static AbMetro? from(Object? k) => values.where((x) => x.key == k).firstOrNull;
}

enum AbFileKind {
  scan('scan', 'A scan, like a CT or MRI'),
  xray('xray', 'An X-ray'),
  dental('dental', 'A dental scan'),
  letter('letter', 'Your doctor’s letter'),
  medicines('medicines', 'Your medicines, as written'),
  report('report', 'A test report'),
  passport('passport', 'Your passport’s photo page'),
  other('other', 'Something else');

  const AbFileKind(this.key, this.label);
  final String key;
  final String label;

  static AbFileKind from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => other);
}

enum AbTripKind {
  flights('flights', 'Flights'),
  stay('stay', 'A stay near the hospital'),
  attendant('attendant', 'Someone coming with you'),
  visa('visa', 'Visas'),
  localTravel('local_travel', 'Getting around'),
  meals('meals', 'Meals'),
  other('other', 'Something else');

  const AbTripKind(this.key, this.label);
  final String key;
  final String label;

  static AbTripKind from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => other);
}

/// Where the case stands, worked out on the server from what has happened (never typed).
enum AbStage {
  file('file'),
  asked('asked'),
  quotes('quotes'),
  chosen('chosen'),
  plan('plan'),
  going('going'),
  inIndia('in_india'),
  home('home'),
  closed('closed');

  const AbStage(this.key);
  final String key;
  static AbStage from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => file);
}

enum AbAsk {
  asked('asked'),
  quoted('quoted'),
  chosen('chosen'),
  declined('declined'),
  withdrawn('withdrawn');

  const AbAsk(this.key);
  final String key;
  static AbAsk from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => asked);
  bool get open => this == asked || this == quoted || this == chosen;
}

enum AbQuoteStatus {
  draft('draft'),
  sent('sent'),
  chosen('chosen'),
  superseded('superseded');

  const AbQuoteStatus(this.key);
  final String key;
  static AbQuoteStatus from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => sent);
}

/// The countries people most often come from, with their names; the server takes any two-letter code.
const abroadCountries = <(String, String)>[
  ('US', 'United States'),
  ('GB', 'United Kingdom'),
  ('CA', 'Canada'),
  ('AU', 'Australia'),
  ('NZ', 'New Zealand'),
  ('AE', 'United Arab Emirates'),
  ('SA', 'Saudi Arabia'),
  ('QA', 'Qatar'),
  ('KW', 'Kuwait'),
  ('OM', 'Oman'),
  ('BH', 'Bahrain'),
  ('SG', 'Singapore'),
  ('MY', 'Malaysia'),
  ('DE', 'Germany'),
  ('NL', 'Netherlands'),
  ('IE', 'Ireland'),
  ('KE', 'Kenya'),
  ('TZ', 'Tanzania'),
  ('NG', 'Nigeria'),
  ('ZA', 'South Africa'),
  ('BD', 'Bangladesh'),
  ('NP', 'Nepal'),
  ('LK', 'Sri Lanka'),
  ('MV', 'Maldives'),
];

/// The country as it sits in a sentence: in the United States, in Canada.
String countryIn(String? code) => switch (code) {
  'US' || 'GB' || 'AE' || 'NL' || 'MV' => 'the ${countryName(code)}',
  _ => countryName(code),
};

String countryName(String? code) =>
    code == 'IN' ? 'India' : abroadCountries.where((c) => c.$1 == code).firstOrNull?.$2 ?? (code ?? '');

DateTime? _t(Object? v) => v == null ? null : DateTime.tryParse('$v');
DateTime? _day(Object? v) {
  final d = _t(v);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

int _i(Object? v, [int or = 0]) => (v as num?)?.toInt() ?? or;
double? _n(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
List<String> _strs(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];
List<Map<String, dynamic>> _maps(Object? v) => [for (final x in (v as List? ?? const [])) (x as Map).cast()];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class AbManager {
  const AbManager({required this.name, this.fromHour = 9, this.toHour = 18});
  static AbManager? from(Object? r) {
    if (r is! Map) return null;
    return AbManager(name: '${r['name'] ?? ''}', fromHour: _i(r['from_hour'], 9), toHour: _i(r['to_hour'], 18));
  }

  final String name;

  /// India's hours (0–24).
  final int fromHour;
  final int toHour;
}

class AbFile {
  const AbFile({required this.id, required this.kind, required this.name, this.addedAt, this.sharedWith = const []});
  factory AbFile.from(Map<String, dynamic> r) => AbFile(
    id: '${r['id']}',
    kind: AbFileKind.from(r['kind']),
    name: '${r['name'] ?? ''}',
    addedAt: _t(r['added_at']),
    sharedWith: _strs(r['shared_with']),
  );
  final String id;
  final AbFileKind kind;
  final String name;
  final DateTime? addedAt;

  /// The hospitals it went to (only open requests, in the order they were asked).
  final List<String> sharedWith;
}

class AbQuoteLine {
  const AbQuoteLine({required this.what, required this.paise, this.included = true});
  factory AbQuoteLine.from(Map<String, dynamic> r) =>
      AbQuoteLine(what: '${r['what'] ?? ''}', paise: _i(r['paise']), included: r['included'] != false);
  final String what;
  final int paise;

  /// Part of the package; a line not included is written as what it would cost, never added in.
  final bool included;
  Map<String, Object?> toJson() => {'what': what, 'paise': paise, 'included': included};
}

/// A quote as the hospital wrote it, every part complete, with both of ApneDoctors' fees stamped on it when it was sent.
class AbQuote {
  const AbQuote({
    required this.id,
    required this.requestId,
    required this.version,
    required this.status,
    required this.doctorName,
    required this.doctorReg,
    this.packageWords,
    required this.firstDay,
    required this.firstTime,
    required this.nightsHospital,
    required this.nightsCity,
    this.implant,
    required this.notIncluded,
    required this.complicationRule,
    required this.validUntil,
    required this.packagePaise,
    this.caseFeePaise,
    this.hospitalShare,
    this.sharePaise,
    this.savedAt,
    this.sentAt,
    this.lines = const [],
  });

  factory AbQuote.from(Map<String, dynamic> r) => AbQuote(
    id: '${r['id']}',
    requestId: '${r['request_id']}',
    version: _i(r['version'], 1),
    status: AbQuoteStatus.from(r['status']),
    doctorName: '${r['doctor_name'] ?? ''}',
    doctorReg: '${r['doctor_reg'] ?? ''}',
    packageWords: r['package_words'] as String?,
    firstDay: _day(r['first_day']) ?? DateTime.utc(2027),
    firstTime: '${r['first_time'] ?? '09:00'}',
    nightsHospital: _i(r['nights_hospital']),
    nightsCity: _i(r['nights_city'], 1),
    implant: r['implant'] as String?,
    notIncluded: '${r['not_included'] ?? ''}',
    complicationRule: '${r['complication_rule'] ?? ''}',
    validUntil: _day(r['valid_until']) ?? DateTime.utc(2027),
    packagePaise: _i(r['package_paise']),
    caseFeePaise: (r['case_fee_paise'] as num?)?.toInt(),
    hospitalShare: _n(r['hospital_share']),
    sharePaise: (r['share_paise'] as num?)?.toInt(),
    savedAt: _t(r['saved_at']),
    sentAt: _t(r['sent_at']),
    lines: [for (final l in _maps(r['lines'])) AbQuoteLine.from(l)],
  );

  final String id;
  final String requestId;
  final int version;
  final AbQuoteStatus status;
  final String doctorName;
  final String doctorReg;
  final String? packageWords;
  final DateTime firstDay;

  /// India's time, 'HH:MM'.
  final String firstTime;
  final int nightsHospital;
  final int nightsCity;
  final String? implant;
  final String notIncluded;
  final String complicationRule;
  final DateTime validUntil;

  /// The included lines, added up on the server.
  final int packagePaise;

  /// ApneDoctors' case manager fee, paid by the person.
  final int? caseFeePaise;

  /// The share of the package the hospital pays ApneDoctors, from its own price (never added to the person's).
  final double? hospitalShare;
  final int? sharePaise;
  final DateTime? savedAt;
  final DateTime? sentAt;
  final List<AbQuoteLine> lines;

  /// The last day in India: the first day plus the nights in the city.
  DateTime get lastDay => firstDay.add(Duration(days: nightsCity));
  bool expired(DateTime today) => validUntil.isBefore(DateTime.utc(today.year, today.month, today.day));
}

class AbPlan {
  const AbPlan({
    required this.id,
    required this.quoteId,
    required this.words,
    required this.mayChange,
    required this.firstDay,
    required this.firstTime,
    required this.nightsHospital,
    required this.nightsCity,
    required this.signedName,
    this.signedAt,
    this.answer,
    this.answeredAt,
    this.code,
  });

  static AbPlan? from(Object? raw) {
    if (raw is! Map) return null;
    final r = raw.cast<String, dynamic>();
    return AbPlan(
      id: '${r['id']}',
      quoteId: '${r['quote_id']}',
      words: '${r['words'] ?? ''}',
      mayChange: '${r['may_change'] ?? ''}',
      firstDay: _day(r['first_day']) ?? DateTime.utc(2027),
      firstTime: '${r['first_time'] ?? '09:00'}',
      nightsHospital: _i(r['nights_hospital']),
      nightsCity: _i(r['nights_city'], 1),
      signedName: '${r['signed_name'] ?? ''}',
      signedAt: _t(r['signed_at']),
      answer: r['answer'] as String?,
      answeredAt: _t(r['answered_at']),
      code: r['code'] as String?,
    );
  }

  final String id;
  final String quoteId;
  final String words;
  final String mayChange;
  final DateTime firstDay;
  final String firstTime;
  final int nightsHospital;
  final int nightsCity;
  final String signedName;
  final DateTime? signedAt;

  /// 'yes', 'no' or null while it waits for the person.
  final String? answer;
  final DateTime? answeredAt;

  /// The care pass's code, once the person says yes.
  final String? code;

  bool get waiting => answer == null;
  DateTime get lastDay => firstDay.add(Duration(days: nightsCity));
}

class AbRequest {
  const AbRequest({
    required this.id,
    required this.orgId,
    required this.hospital,
    this.city,
    this.accreditations = const [],
    this.files = const [],
    this.sentAt,
    this.dueAt,
    required this.status,
    this.declinedWords,
    this.quotes = const [],
  });

  factory AbRequest.from(Map<String, dynamic> r) => AbRequest(
    id: '${r['id']}',
    orgId: '${r['org_id']}',
    hospital: '${r['hospital'] ?? ''}',
    city: r['city'] as String?,
    accreditations: _strs(r['accreditations']),
    files: _strs(r['files']),
    sentAt: _t(r['sent_at']),
    dueAt: _t(r['due_at']),
    status: AbAsk.from(r['status']),
    declinedWords: r['declined_words'] as String?,
    quotes: [for (final q in _maps(r['quotes'])) AbQuote.from(q)],
  );

  final String id;
  final String orgId;
  final String hospital;
  final String? city;
  final List<String> accreditations;
  final List<String> files;
  final DateTime? sentAt;
  final DateTime? dueAt;
  final AbAsk status;
  final String? declinedWords;

  /// Every version sent, oldest first (a draft is never in it).
  final List<AbQuote> quotes;

  /// The version to read: the chosen one if any, else the newest sent.
  AbQuote? get current =>
      quotes.where((q) => q.status == AbQuoteStatus.chosen).firstOrNull ??
      quotes.where((q) => q.status == AbQuoteStatus.sent).lastOrNull;

  /// A newer version than the one chosen, waiting for the person to choose it.
  AbQuote? get newer {
    final c = quotes.where((q) => q.status == AbQuoteStatus.chosen).firstOrNull;
    if (c == null) return null;
    return quotes.where((q) => q.status == AbQuoteStatus.sent && q.version > c.version).lastOrNull;
  }

  bool late(DateTime now) => status == AbAsk.asked && dueAt != null && dueAt!.isBefore(now);
}

class AbTripLine {
  const AbTripLine({
    required this.id,
    required this.what,
    required this.words,
    required this.paise,
    this.byManager = false,
  });
  factory AbTripLine.from(Map<String, dynamic> r) => AbTripLine(
    id: '${r['id']}',
    what: AbTripKind.from(r['what']),
    words: '${r['words'] ?? ''}',
    paise: _i(r['paise']),
    byManager: r['by_manager'] == true,
  );
  final String id;
  final AbTripKind what;
  final String words;
  final int paise;

  /// An estimate your case manager added (else your own).
  final bool byManager;
}

class AbMessage {
  const AbMessage({required this.id, required this.fromManager, required this.words, required this.at, this.seenAt});
  factory AbMessage.from(Map<String, dynamic> r) => AbMessage(
    id: '${r['id']}',
    fromManager: r['from_manager'] == true,
    words: '${r['words'] ?? ''}',
    at: _t(r['at']) ?? DateTime.utc(2026),
    seenAt: _t(r['seen_at']),
  );
  final String id;
  final bool fromManager;
  final String words;
  final DateTime at;
  final DateTime? seenAt;
}

class AbLook {
  const AbLook({required this.who, this.file, required this.at});
  factory AbLook.from(Map<String, dynamic> r) =>
      AbLook(who: '${r['who'] ?? ''}', file: r['file'] as String?, at: _t(r['at']) ?? DateTime.utc(2026));
  final String who;
  final String? file;
  final DateTime at;
}

class AbCase {
  const AbCase({
    required this.id,
    required this.country,
    required this.treatment,
    required this.words,
    this.cities = const [],
    this.fromDate,
    this.toDate,
    this.passportOk,
    this.awayOk,
    this.companion,
    this.homeQuote,
    this.homeCurrency,
    this.rate,
    required this.open,
    required this.stage,
    this.createdAt,
    this.manager,
    this.files = const [],
    this.requests = const [],
    this.plan,
    this.agreedPlan,
    this.trip = const [],
    this.messages = const [],
    this.looks = const [],
    this.firstName,
    this.age,
    this.journey = const AbJourney(),
  });

  factory AbCase.from(Map<String, dynamic> r) => AbCase(
    id: '${r['id']}',
    country: '${r['country'] ?? ''}',
    treatment: AbTreatment.from(r['treatment']),
    words: '${r['words'] ?? ''}',
    cities: [for (final k in _strs(r['cities'])) ?AbMetro.from(k)],
    fromDate: _day(r['from_date']),
    toDate: _day(r['to_date']),
    passportOk: r['passport_ok'] as bool?,
    awayOk: r['away_ok'] as bool?,
    companion: r['companion'] as bool?,
    homeQuote: _n(r['home_quote']),
    homeCurrency: r['home_currency'] as String?,
    rate: _n(r['rate']),
    open: r['status'] != 'closed',
    stage: AbStage.from(r['stage']),
    createdAt: _t(r['created_at']),
    manager: AbManager.from(r['manager']),
    files: [for (final f in _maps(r['files'])) AbFile.from(f)],
    requests: [for (final q in _maps(r['requests'])) AbRequest.from(q)],
    plan: AbPlan.from(r['plan']),
    agreedPlan: AbPlan.from(r['agreed_plan']),
    trip: [for (final t in _maps(r['trip'])) AbTripLine.from(t)],
    messages: [for (final m in _maps(r['messages'])) AbMessage.from(m)],
    looks: [for (final l in _maps(r['looks'])) AbLook.from(l)],
    firstName: r['first_name'] as String?,
    age: (r['age'] as num?)?.toInt(),
    journey: AbJourney.from(r),
  );

  final String id;
  final String country;
  final AbTreatment treatment;
  final String words;
  final List<AbMetro> cities;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool? passportOk;
  final bool? awayOk;
  final bool? companion;

  /// Your quote at home, in its own currency, with the rate your bank gives (your own sums).
  final double? homeQuote;
  final String? homeCurrency;
  final double? rate;
  final bool open;
  final AbStage stage;
  final DateTime? createdAt;
  final AbManager? manager;
  final List<AbFile> files;
  final List<AbRequest> requests;

  /// The newest plan the hospital signed (waiting, said yes or no).
  final AbPlan? plan;

  /// The plan you said yes to, which the care pass carries.
  final AbPlan? agreedPlan;
  final List<AbTripLine> trip;
  final List<AbMessage> messages;
  final List<AbLook> looks;

  /// Only in the case manager's read.
  final String? firstName;
  final int? age;

  /// The trip after the plan's yes (part 2).
  final AbJourney journey;

  bool get canSend => open && passportOk == true && awayOk == true;
  List<AbRequest> get openRequests => [
    for (final r in requests)
      if (r.status.open) r,
  ];
  AbRequest? get chosen => requests.where((r) => r.status == AbAsk.chosen).firstOrNull;

  /// The quote you chose (its newest chosen version).
  AbQuote? get chosenQuote => chosen?.quotes.where((q) => q.status == AbQuoteStatus.chosen).firstOrNull;

  /// The request a plan belongs to.
  AbRequest? requestOf(String quoteId) => requests.where((r) => r.quotes.any((q) => q.id == quoteId)).firstOrNull;
  AbQuote? quote(String id) => [for (final r in requests) ...r.quotes].where((q) => q.id == id).firstOrNull;
  int get unread => [
    for (final m in messages)
      if (m.fromManager && m.seenAt == null) m,
  ].length;
  int get tripPaise => trip.fold(0, (a, t) => a + t.paise);
}

/// `my_abroad`: where you live, whether you're an adult, and your open case (or the last one closed).
class AbHome {
  const AbHome({this.home, this.adult = true, this.kase});
  factory AbHome.from(Map<String, dynamic> r) => AbHome(
    home: r['home'] as String?,
    adult: r['adult'] != false,
    kase: r['case'] is Map ? AbCase.from((r['case'] as Map).cast()) : null,
  );
  final String? home;
  final bool adult;
  final AbCase? kase;

  bool get abroad => home != null && home != 'IN';
}

class AbHospital {
  const AbHospital({
    required this.orgId,
    required this.name,
    this.city,
    this.metro,
    this.accreditations = const [],
    this.replyHours = 72,
    this.first = false,
    this.asked = false,
  });
  factory AbHospital.from(Map<String, dynamic> r) => AbHospital(
    orgId: '${r['org_id']}',
    name: '${r['name'] ?? ''}',
    city: r['city'] as String?,
    metro: AbMetro.from(r['metro']),
    accreditations: _strs(r['accreditations']),
    replyHours: _i(r['reply_hours'], 72),
    first: r['first'] == true,
    asked: r['asked'] == true,
  );
  final String orgId;
  final String name;
  final String? city;
  final AbMetro? metro;
  final List<String> accreditations;
  final int replyHours;

  /// In the metros you chose (or a metro, when you chose none): these come first.
  final bool first;
  final bool asked;
}

// ---------------------------------------------------------------------------------------------- the case manager

class CmRow {
  const CmRow({
    required this.id,
    this.firstName,
    required this.country,
    required this.treatment,
    required this.stage,
    this.updatedAt,
    this.unread = 0,
    this.late = 0,
    this.notOkay = false,
    this.missed = false,
  });
  factory CmRow.from(Map<String, dynamic> r) => CmRow(
    id: '${r['id']}',
    firstName: r['first_name'] as String?,
    country: '${r['country'] ?? ''}',
    treatment: AbTreatment.from(r['treatment']),
    stage: AbStage.from(r['stage']),
    updatedAt: _t(r['updated_at']),
    unread: _i(r['unread']),
    late: _i(r['late']),
    notOkay: r['not_okay'] == true,
    missed: r['missed'] == true,
  );
  final String id;
  final String? firstName;
  final String country;
  final AbTreatment treatment;
  final AbStage stage;
  final DateTime? updatedAt;
  final int unread;
  final int late;

  /// Today's check-in isn't okay (AB-20).
  final bool notOkay;

  /// In India, past noon, and no check-in yet today.
  final bool missed;
}

class CmBoard {
  const CmBoard({required this.name, this.mine = const [], this.waiting = const []});
  factory CmBoard.from(Map<String, dynamic> r) => CmBoard(
    name: '${r['name'] ?? ''}',
    mine: [for (final x in _maps(r['mine'])) CmRow.from(x)],
    waiting: [
      for (final x in _maps(r['waiting']))
        CmRow(
          id: '${x['id']}',
          country: '${x['country'] ?? ''}',
          treatment: AbTreatment.from(x['treatment']),
          stage: AbStage.file,
          updatedAt: _t(x['created_at']),
        ),
    ],
  );
  final String name;
  final List<CmRow> mine;

  /// Cases with nobody yet: only what it is, where from and when, until it's taken.
  final List<CmRow> waiting;

  /// What needs the case manager first: a check-in that isn't okay, one missed, unread messages, then a hospital past
  /// its time.
  List<CmRow> get ranked => [...mine]
    ..sort((a, b) {
      final n = (b.notOkay ? 1 : 0).compareTo(a.notOkay ? 1 : 0);
      if (n != 0) return n;
      final m = (b.missed ? 1 : 0).compareTo(a.missed ? 1 : 0);
      if (m != 0) return m;
      final u = (b.unread > 0 ? 1 : 0).compareTo(a.unread > 0 ? 1 : 0);
      if (u != 0) return u;
      final l = (b.late > 0 ? 1 : 0).compareTo(a.late > 0 ? 1 : 0);
      if (l != 0) return l;
      return (a.updatedAt ?? DateTime.utc(2026)).compareTo(b.updatedAt ?? DateTime.utc(2026));
    });
}

// ---------------------------------------------------------------------------------------------- the hospital's desk

class DeskRow {
  const DeskRow({
    required this.id,
    required this.treatment,
    required this.country,
    this.firstName,
    this.sentAt,
    this.dueAt,
    required this.status,
    this.late = false,
    this.planAnswer,
  });
  factory DeskRow.from(Map<String, dynamic> r) => DeskRow(
    id: '${r['id']}',
    treatment: AbTreatment.from(r['treatment']),
    country: '${r['country'] ?? ''}',
    firstName: r['first_name'] as String?,
    sentAt: _t(r['sent_at']),
    dueAt: _t(r['due_at']),
    status: AbAsk.from(r['status']),
    late: r['late'] == true,
    planAnswer: r['plan_answer'] as String?,
  );
  final String id;
  final AbTreatment treatment;
  final String country;
  final String? firstName;
  final DateTime? sentAt;
  final DateTime? dueAt;
  final AbAsk status;
  final bool late;
  final String? planAnswer;
}

class DeskAbroad {
  const DeskAbroad({
    required this.role,
    this.takesCases = false,
    this.accreditations = const [],
    this.treatments = const [],
    this.replyHours = 72,
    this.feesSet = false,
    this.requests = const [],
  });
  factory DeskAbroad.from(Map<String, dynamic> r) => DeskAbroad(
    role: '${r['role'] ?? ''}',
    takesCases: r['takes_cases'] == true,
    accreditations: _strs(r['accreditations']),
    treatments: [for (final k in _strs(r['treatments'])) AbTreatment.from(k)],
    replyHours: _i(r['reply_hours'], 72),
    feesSet: r['fees_set'] == true,
    requests: [for (final x in _maps(r['requests'])) DeskRow.from(x)],
  );
  final String role;
  final bool takesCases;
  final List<String> accreditations;

  /// What it quotes for; empty is every treatment.
  final List<AbTreatment> treatments;
  final int replyHours;
  final bool feesSet;
  final List<DeskRow> requests;

  bool get admin => role == 'owner' || role == 'admin';
  bool get maySign => admin || role == 'doctor';
}

class DeskRequest {
  const DeskRequest({
    required this.id,
    required this.role,
    required this.status,
    this.sentAt,
    this.dueAt,
    required this.treatment,
    required this.words,
    this.firstName,
    this.age,
    required this.country,
    this.cities = const [],
    this.fromDate,
    this.toDate,
    this.companion,
    this.files = const [],
    this.quotes = const [],
    this.plan,
    this.fullName,
    this.stage = AbStage.file,
    this.journey = const AbJourney(),
  });
  factory DeskRequest.from(Map<String, dynamic> r) => DeskRequest(
    id: '${r['id']}',
    role: '${r['role'] ?? ''}',
    status: AbAsk.from(r['status']),
    sentAt: _t(r['sent_at']),
    dueAt: _t(r['due_at']),
    treatment: AbTreatment.from(r['treatment']),
    words: '${r['words'] ?? ''}',
    firstName: r['first_name'] as String?,
    age: (r['age'] as num?)?.toInt(),
    country: '${r['country'] ?? ''}',
    cities: [for (final k in _strs(r['cities'])) ?AbMetro.from(k)],
    fromDate: _day(r['from_date']),
    toDate: _day(r['to_date']),
    companion: r['companion'] as bool?,
    files: [for (final f in _maps(r['files'])) AbFile.from(f)],
    quotes: [for (final q in _maps(r['quotes'])) AbQuote.from(q)],
    plan: AbPlan.from(r['plan']),
    fullName: r['full_name'] as String?,
    stage: AbStage.from(r['stage']),
    journey: AbJourney.from(r),
  );
  final String id;
  final String role;
  final AbAsk status;
  final DateTime? sentAt;
  final DateTime? dueAt;
  final AbTreatment treatment;
  final String words;
  final String? firstName;
  final int? age;
  final String country;
  final List<AbMetro> cities;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool? companion;
  final List<AbFile> files;

  /// Every version, drafts included (the desk's own).
  final List<AbQuote> quotes;
  final AbPlan? plan;

  /// The whole name, only once the person said yes to a plan here.
  final String? fullName;
  final AbStage stage;

  /// The trip, only once the person said yes to a plan here.
  final AbJourney journey;
  bool get agreed => fullName != null;
  bool get isDoctor => role == 'doctor';
  bool get mayWrite => role == 'owner' || role == 'admin' || role == 'doctor';

  AbQuote? get draft => quotes.where((q) => q.status == AbQuoteStatus.draft).firstOrNull;
  AbQuote? get chosen => quotes.where((q) => q.status == AbQuoteStatus.chosen).firstOrNull;
  AbQuote? get lastSent => quotes.where((q) => q.status != AbQuoteStatus.draft).lastOrNull;
}

/// The care pass, typed at the desk.
class DeskPass {
  const DeskPass({required this.fullName, required this.country, required this.treatment, this.plan, this.quote});
  factory DeskPass.from(Map<String, dynamic> r) => DeskPass(
    fullName: '${r['full_name'] ?? ''}',
    country: '${r['country'] ?? ''}',
    treatment: AbTreatment.from(r['treatment']),
    plan: AbPlan.from(r['plan']),
    quote: r['quote'] is Map ? AbQuote.from((r['quote'] as Map).cast()) : null,
  );
  final String fullName;
  final String country;
  final AbTreatment treatment;
  final AbPlan? plan;
  final AbQuote? quote;
}

/// What the desk writes in a quote (sent as `p_quote`).
class AbQuoteDraft {
  const AbQuoteDraft({
    required this.doctorName,
    required this.doctorReg,
    this.packageWords,
    required this.firstDay,
    required this.firstTime,
    required this.nightsHospital,
    required this.nightsCity,
    this.implant,
    required this.notIncluded,
    required this.complicationRule,
    required this.validUntil,
  });
  final String doctorName;
  final String doctorReg;
  final String? packageWords;
  final DateTime firstDay;
  final String firstTime;
  final int nightsHospital;
  final int nightsCity;
  final String? implant;
  final String notIncluded;
  final String complicationRule;
  final DateTime validUntil;

  Map<String, Object?> toJson() => {
    'doctor_name': doctorName,
    'doctor_reg': doctorReg,
    'package_words': packageWords,
    'first_day': dayKey(firstDay),
    'first_time': firstTime,
    'nights_hospital': nightsHospital,
    'nights_city': nightsCity,
    'implant': implant,
    'not_included': notIncluded,
    'complication_rule': complicationRule,
    'valid_until': dayKey(validUntil),
  };
}

class AbPlanDraft {
  const AbPlanDraft({
    required this.words,
    required this.mayChange,
    required this.firstDay,
    required this.firstTime,
    required this.nightsHospital,
    required this.nightsCity,
    required this.signedName,
  });
  final String words;
  final String mayChange;
  final DateTime firstDay;
  final String firstTime;
  final int nightsHospital;
  final int nightsCity;
  final String signedName;

  Map<String, Object?> toJson() => {
    'words': words,
    'may_change': mayChange,
    'first_day': dayKey(firstDay),
    'first_time': firstTime,
    'nights_hospital': nightsHospital,
    'nights_city': nightsCity,
    'signed_name': signedName,
  };
}

// ---------------------------------------------------------------------------------------------- the rules, in words

/// Money in the person's own currency, the way their bank writes it.
String homeMoney(num amount, String currency) {
  final whole = amount.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  final sign = switch (currency) {
    'USD' => r'$',
    'GBP' => '£',
    'EUR' => '€',
    'CAD' => r'C$',
    'AUD' => r'A$',
    'NZD' => r'NZ$',
    'SGD' => r'S$',
    _ => '$currency ',
  };
  return '$sign$b';
}

/// A sum in rupees at the rate the person typed, in their currency: their own sums, never ours.
String? atYourRate(int paise, double? rate, String? currency) {
  if (rate == null || rate <= 0 || currency == null) return null;
  return 'about ${homeMoney(paise / 100 / rate, currency)} at your rate';
}

String sharePercent(double share) {
  final p = share * 100;
  return p == p.roundToDouble() ? '${p.round()}%' : '${p.toStringAsFixed(1)}%';
}

/// 'HH:MM' India time as people read it: 10:30 am.
String istClock(String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p.first) ?? 0;
  final m = p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0;
  final hour = h % 12 == 0 ? 12 : h % 12;
  return '$hour:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

/// The same moment on this phone's clock, when the phone isn't on India's time; null when it is.
String? yourClock(DateTime day, String hhmm, {Duration? phoneOffset}) {
  final offset = phoneOffset ?? DateTime.now().timeZoneOffset;
  const ist = Duration(hours: 5, minutes: 30);
  if (offset == ist) return null;
  final p = hhmm.split(':');
  final utc = DateTime.utc(
    day.year,
    day.month,
    day.day,
    int.tryParse(p.first) ?? 0,
    p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0,
  ).subtract(ist);
  final local = utc.add(offset);
  final shifted = DateTime.utc(local.year, local.month, local.day) != DateTime.utc(day.year, day.month, day.day);
  final clock = istClock('${local.hour}:${local.minute}');
  return shifted ? '$clock your time, ${abDay(local)}' : '$clock your time';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// 'Tue 12 Jan 2027'.
String abDay(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
String abMonth(DateTime d) => '${_months[d.month - 1]} ${d.year}';

abstract final class AbroadWords {
  static String stage(AbStage s) => switch (s) {
    AbStage.file => 'Your case file',
    AbStage.asked => 'Asked of hospitals',
    AbStage.quotes => 'Quotes to read',
    AbStage.chosen => 'A quote chosen; the plan comes next',
    AbStage.plan => 'A plan waits for your yes',
    AbStage.going => 'Your plan, agreed',
    AbStage.inIndia => 'In India',
    AbStage.home => 'Home again',
    AbStage.closed => 'Closed',
  };

  static String ask(AbAsk s) => switch (s) {
    AbAsk.asked => 'Asked',
    AbAsk.quoted => 'Quoted',
    AbAsk.chosen => 'Chosen',
    AbAsk.declined => 'Can’t take it',
    AbAsk.withdrawn => 'Withdrawn',
  };

  static String nights(int n) => n == 1 ? '1 night' : '$n nights';

  /// Both of ApneDoctors' fees, written on every quote (founder, 2026-12-27).
  static String caseFee(int paise) =>
      'ApneDoctors’ case manager fee, from you: ${rupees(paise)}. The same for every hospital.';
  static String share(double share, int paise) =>
      'This hospital pays ApneDoctors ${sharePercent(share)} of its package, ${rupees(paise)}, out of the price above. '
      'It’s never added to what you pay.';
  static const order = 'In the order they arrived. Never by price, and never by what anyone pays us.';
  static const never =
      'We never say what treatment you need. Your doctor does, and the hospital’s doctors after they '
      'examine you.';
  static String accreditedAs(List<String> a) =>
      a.isEmpty ? 'No accreditation stated' : '${a.join(', ')}, as the hospital states';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => 'Agree to your rules for care first (You → Your rules).',
    'home_needed' => 'Tell us where you live first. This part is for people who live outside India.',
    'adults_only' => 'Care from abroad is for adults for now.',
    'case_open' => 'You already have a case open. Close it to start another.',
    'case_closed' => 'This case is closed.',
    'travel_first' => 'Tick that your passport is valid and that you can be away first.',
    'too_many' => 'Three hospitals can be asked at a time. Withdraw one first.',
    'hospital_unavailable' => 'That hospital isn’t taking cases from abroad right now. Pick another.',
    'already_asked' => 'You’ve already asked that hospital.',
    'quote_expired' => 'This quote is past its valid-until day. Ask your case manager to ask for a new one.',
    'plan_agreed' => 'You’ve already said yes to a plan.',
    'quote_closed' => 'This quote isn’t open any more. Read the newest one.',
    'already_answered' => 'You’ve already answered this plan.',
    'request_closed' => 'This hospital isn’t on your case any more.',
    'file_missing' => 'That file didn’t upload. Check your connection and try again.',
    'already_added' => 'That file is already in your case.',
    'not_a_case_manager' => 'Only ApneDoctors’ case managers open this.',
    'already_taken' => 'Someone else took this case a moment ago.',
    'not_your_part' => 'This part is for the hospital’s admin, doctors, billing and insurance desk.',
    'not_a_hospital' => 'Only a hospital on ApneDoctors OS takes cases from abroad.',
    'not_in_org' => 'You’re not in this hospital’s team.',
    'admin_only' => 'Only the hospital’s admin changes these.',
    'lines_needed' => 'Add at least one line that’s included, with its price.',
    'fees_not_set' => 'ApneDoctors’ fees aren’t set yet, so a quote can’t go. The team sets them.',
    'already_sent' => 'This quote has gone already. Saving again starts the next version.',
    'dates_past' => 'The first day has to be today or later, and the quote has to hold until then.',
    'not_chosen' => 'They haven’t chosen this quote yet.',
    'not_found' => 'This isn’t here any more.',
    'field_invalid' => 'Check what you typed and try again.',
    'off' => 'Care from abroad switches on soon.',
    _ => 'That didn’t go through. Check your connection and try again.',
  };
}

// ---------------------------------------------------------------------------------------------- the service

abstract class AbroadService {
  // the person
  Future<MAnswer<AbHome>> mine();
  Future<MAnswer<String>> setHome(String country);
  Future<MAnswer<String>> open({
    required AbTreatment treatment,
    required String words,
    List<AbMetro> cities,
    DateTime? from,
    DateTime? to,
  });

  /// Only the keys given change: words, cities, from_date, to_date, passport_ok, away_ok, companion, home_quote,
  /// home_currency, rate.
  Future<MAnswer<bool>> update(String kase, Map<String, Object?> fields);
  Future<MAnswer<bool>> close(String kase);

  /// The case and everything in it, its files from storage too.
  Future<MAnswer<bool>> delete(String kase);
  Future<MAnswer<String>> addFile(String kase, AbFileKind kind, String name, PickedDoc doc);
  Future<MAnswer<bool>> removeFile(String file);

  /// A link to the file that lasts a minute (a hospital's or the case manager's open is kept for the person).
  Future<MAnswer<String>> fileLink(String file);
  Future<MAnswer<List<AbHospital>>> hospitals(String kase);
  Future<MAnswer<int>> send(String kase, List<String> orgs, List<String> files);
  Future<MAnswer<bool>> shareFile(String request, String file);
  Future<MAnswer<bool>> withdraw(String request);
  Future<MAnswer<bool>> choose(String quote);

  /// Yes gives the care pass's code; no gives null.
  Future<MAnswer<String?>> answerPlan(String plan, {required bool yes});
  Future<MAnswer<String>> addTrip(String kase, AbTripKind what, String words, int paise);
  Future<MAnswer<bool>> removeTrip(String line);
  Future<MAnswer<bool>> say(String kase, String words);
  Future<MAnswer<bool>> seen(String kase);

  // the case manager
  Future<MAnswer<CmBoard>> cmCases();
  Future<MAnswer<bool>> cmTake(String kase);
  Future<MAnswer<AbCase>> cmCase(String kase);
  Future<MAnswer<bool>> cmReply(String kase, String words);
  Future<MAnswer<String>> cmTripAdd(String kase, AbTripKind what, String words, int paise);

  // the hospital's international desk
  Future<MAnswer<DeskAbroad>> desk(String org);
  Future<MAnswer<bool>> deskSet(
    String org, {
    required bool takes,
    required List<String> accreditations,
    required List<AbTreatment> treatments,
    required int replyHours,
  });
  Future<MAnswer<DeskRequest>> deskRequest(String org, String request);
  Future<MAnswer<String>> quoteSave(String org, String request, AbQuoteDraft quote, List<AbQuoteLine> lines);
  Future<MAnswer<bool>> quoteSend(String org, String quote);
  Future<MAnswer<bool>> decline(String org, String request, String words);
  Future<MAnswer<String>> planSign(String org, String quote, AbPlanDraft plan);
  Future<MAnswer<DeskPass>> pass(String org, String code);

  // Part 2, the trip (AB-16 … AB-25).
  Future<MAnswer<bool>> setTravel(String kase, Map<String, Object?> fields);
  Future<MAnswer<DateTime>> landed(String kase);
  Future<MAnswer<bool>> checkIn(String kase, {required bool okay, String? words});
  Future<MAnswer<DateTime>> homeAgain(String kase);
  Future<MAnswer<bool>> followupDone(String followup, {required bool done});
  Future<MAnswer<bool>> cmLanding(String kase, {required String pickup, required String stay});
  Future<MAnswer<String>> deskInvite(String org, String request, {required String words, required String signedName});
  Future<MAnswer<String>> deskFit(
    String org,
    String request, {
    required DateTime earliest,
    required String words,
    required String signedName,
  });
  Future<MAnswer<String>> deskRecords(String org, String request, AbRecordsDraft pack, {required String signedName});
  Future<MAnswer<String>> deskFollowupAdd(
    String org,
    String request, {
    required DateTime due,
    required AbFollowupKind kind,
    required String words,
  });
  Future<MAnswer<bool>> deskFollowupRemove(String org, String followup);
}

class SupabaseAbroadService implements AbroadService {
  SupabaseAbroadService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions); files need a
  /// client, so they answer `failed` here.
  SupabaseAbroadService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
    : client = null;

  final SupabaseClient? client;
  final Future<Object?> Function(String fn, Map<String, Object?>? params)? rpc;
  static const _limit = Duration(seconds: 12);

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T Function(Object? raw) read) async {
    try {
      final raw = await (rpc?.call(fn, params) ?? client!.rpc<dynamic>(fn, params: params).timeout(_limit));
      return MAnswer.ok(read(raw));
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  static Map<String, dynamic> _map(Object? raw) => (raw as Map? ?? const {}).cast();
  Future<void> _remove(List<String> paths) async {
    final c = client;
    if (paths.isEmpty || c == null) return;
    try {
      await c.storage.from('records').remove(paths).timeout(_limit);
    } catch (_) {} // left behind: they go when the account is erased
  }

  @override
  Future<MAnswer<AbHome>> mine() => _call('my_abroad', null, (r) => AbHome.from(_map(r)));

  @override
  Future<MAnswer<String>> setHome(String country) =>
      _call('abroad_home_set', {'p_country': country}, (r) => '${_map(r)['country']}');

  @override
  Future<MAnswer<String>> open({
    required AbTreatment treatment,
    required String words,
    List<AbMetro> cities = const [],
    DateTime? from,
    DateTime? to,
  }) => _call('abroad_case_open', {
    'p_treatment': treatment.key,
    'p_words': words,
    'p_cities': [for (final c in cities) c.key],
    'p_from': from == null ? null : dayKey(from),
    'p_to': to == null ? null : dayKey(to),
  }, (r) => '$r');

  @override
  Future<MAnswer<bool>> update(String kase, Map<String, Object?> fields) =>
      _call('abroad_case_update', {'p_case': kase, 'p_fields': fields}, (_) => true);

  @override
  Future<MAnswer<bool>> close(String kase) => _call('abroad_case_close', {'p_case': kase}, (_) => true);

  @override
  Future<MAnswer<bool>> delete(String kase) async {
    final r = await _call('abroad_case_delete', {'p_case': kase}, _strs);
    if (r.value case final paths?) await _remove(paths);
    return r.value == null ? MAnswer.no(r.word ?? 'failed') : const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> addFile(String kase, AbFileKind kind, String name, PickedDoc doc) async {
    final c = client;
    final me = c?.auth.currentUser?.id;
    final mime = doc.mime;
    if (c == null || me == null) return const MAnswer.no('failed');
    if (mime == null || doc.size > PickedDoc.maxBytes) return const MAnswer.no('file_missing');
    final path = '$me/abroad/$kase/${DateTime.now().microsecondsSinceEpoch}.${doc.extension}';
    try {
      await c.storage
          .from('records')
          .uploadBinary(path, doc.bytes, fileOptions: FileOptions(contentType: mime))
          .timeout(const Duration(seconds: 60));
    } catch (_) {
      return const MAnswer.no('file_missing');
    }
    final r = await _call('abroad_file_add', {
      'p_case': kase,
      'p_kind': kind.key,
      'p_name': name,
      'p_path': path,
    }, (r) => '$r');
    if (r.value == null) await _remove([path]);
    return r;
  }

  @override
  Future<MAnswer<bool>> removeFile(String file) async {
    final r = await _call('abroad_file_remove', {'p_file': file}, (r) => '$r');
    if (r.value case final path?) await _remove([path]);
    return r.value == null ? MAnswer.no(r.word ?? 'failed') : const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> fileLink(String file) async {
    final r = await _call('abroad_file_open', {'p_file': file}, (r) => '$r');
    final path = r.value;
    final c = client;
    if (path == null) return MAnswer.no(r.word ?? 'failed');
    if (c == null) return const MAnswer.no('failed');
    try {
      return MAnswer.ok(await c.storage.from('records').createSignedUrl(path, 60).timeout(_limit));
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<List<AbHospital>>> hospitals(String kase) =>
      _call('abroad_hospitals', {'p_case': kase}, (r) => [for (final x in _maps(r)) AbHospital.from(x)]);

  @override
  Future<MAnswer<int>> send(String kase, List<String> orgs, List<String> files) =>
      _call('abroad_send', {'p_case': kase, 'p_orgs': orgs, 'p_files': files}, (r) => _i(r));

  @override
  Future<MAnswer<bool>> shareFile(String request, String file) =>
      _call('abroad_share_file', {'p_request': request, 'p_file': file}, (_) => true);

  @override
  Future<MAnswer<bool>> withdraw(String request) => _call('abroad_withdraw', {'p_request': request}, (_) => true);

  @override
  Future<MAnswer<bool>> choose(String quote) => _call('abroad_choose', {'p_quote': quote}, (_) => true);

  @override
  Future<MAnswer<String?>> answerPlan(String plan, {required bool yes}) =>
      _call('abroad_plan_answer', {'p_plan': plan, 'p_yes': yes}, (r) => r == null ? null : '$r');

  @override
  Future<MAnswer<String>> addTrip(String kase, AbTripKind what, String words, int paise) =>
      _call('abroad_trip_add', {'p_case': kase, 'p_what': what.key, 'p_words': words, 'p_paise': paise}, (r) => '$r');

  @override
  Future<MAnswer<bool>> removeTrip(String line) => _call('abroad_trip_remove', {'p_line': line}, (_) => true);

  @override
  Future<MAnswer<bool>> say(String kase, String words) =>
      _call('abroad_say', {'p_case': kase, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<bool>> seen(String kase) => _call('abroad_seen', {'p_case': kase}, (_) => true);

  @override
  Future<MAnswer<CmBoard>> cmCases() => _call('cm_cases', null, (r) => CmBoard.from(_map(r)));

  @override
  Future<MAnswer<bool>> cmTake(String kase) => _call('cm_take', {'p_case': kase}, (_) => true);

  @override
  Future<MAnswer<AbCase>> cmCase(String kase) => _call('cm_case', {'p_case': kase}, (r) => AbCase.from(_map(r)));

  @override
  Future<MAnswer<bool>> cmReply(String kase, String words) =>
      _call('cm_reply', {'p_case': kase, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<String>> cmTripAdd(String kase, AbTripKind what, String words, int paise) =>
      _call('cm_trip_add', {'p_case': kase, 'p_what': what.key, 'p_words': words, 'p_paise': paise}, (r) => '$r');

  @override
  Future<MAnswer<DeskAbroad>> desk(String org) => _call('desk_abroad', {'p_org': org}, (r) => DeskAbroad.from(_map(r)));

  @override
  Future<MAnswer<bool>> deskSet(
    String org, {
    required bool takes,
    required List<String> accreditations,
    required List<AbTreatment> treatments,
    required int replyHours,
  }) => _call('desk_abroad_set', {
    'p_org': org,
    'p_takes': takes,
    'p_accreditations': accreditations,
    'p_treatments': [for (final t in treatments) t.key],
    'p_reply_hours': replyHours,
  }, (_) => true);

  @override
  Future<MAnswer<DeskRequest>> deskRequest(String org, String request) =>
      _call('desk_abroad_request', {'p_org': org, 'p_request': request}, (r) => DeskRequest.from(_map(r)));

  @override
  Future<MAnswer<String>> quoteSave(String org, String request, AbQuoteDraft quote, List<AbQuoteLine> lines) =>
      _call('desk_abroad_quote_save', {
        'p_org': org,
        'p_request': request,
        'p_quote': quote.toJson(),
        'p_lines': [for (final l in lines) l.toJson()],
      }, (r) => '$r');

  @override
  Future<MAnswer<bool>> quoteSend(String org, String quote) =>
      _call('desk_abroad_quote_send', {'p_org': org, 'p_quote': quote}, (_) => true);

  @override
  Future<MAnswer<bool>> decline(String org, String request, String words) =>
      _call('desk_abroad_decline', {'p_org': org, 'p_request': request, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<String>> planSign(String org, String quote, AbPlanDraft plan) =>
      _call('desk_abroad_plan_sign', {'p_org': org, 'p_quote': quote, 'p_plan': plan.toJson()}, (r) => '$r');

  @override
  Future<MAnswer<DeskPass>> pass(String org, String code) =>
      _call('desk_abroad_pass', {'p_org': org, 'p_code': code}, (r) => DeskPass.from(_map(r)));

  @override
  Future<MAnswer<bool>> setTravel(String kase, Map<String, Object?> fields) =>
      _call('abroad_travel_set', {'p_case': kase, 'p_fields': fields}, (_) => true);

  @override
  Future<MAnswer<DateTime>> landed(String kase) =>
      _call('abroad_landed', {'p_case': kase}, (r) => DateTime.tryParse('$r') ?? DateTime.now());

  @override
  Future<MAnswer<bool>> checkIn(String kase, {required bool okay, String? words}) =>
      _call('abroad_check_in', {'p_case': kase, 'p_okay': okay, 'p_words': words}, (_) => true);

  @override
  Future<MAnswer<DateTime>> homeAgain(String kase) =>
      _call('abroad_home_again', {'p_case': kase}, (r) => DateTime.tryParse('$r') ?? DateTime.now());

  @override
  Future<MAnswer<bool>> followupDone(String followup, {required bool done}) =>
      _call('abroad_followup_done', {'p_followup': followup, 'p_done': done}, (_) => true);

  @override
  Future<MAnswer<bool>> cmLanding(String kase, {required String pickup, required String stay}) =>
      _call('cm_landing_set', {'p_case': kase, 'p_pickup': pickup, 'p_stay': stay}, (_) => true);

  @override
  Future<MAnswer<String>> deskInvite(String org, String request, {required String words, required String signedName}) =>
      _call('desk_abroad_invite', {
        'p_org': org,
        'p_request': request,
        'p_words': words,
        'p_signed_name': signedName,
      }, (r) => '$r');

  @override
  Future<MAnswer<String>> deskFit(
    String org,
    String request, {
    required DateTime earliest,
    required String words,
    required String signedName,
  }) => _call('desk_abroad_fit', {
    'p_org': org,
    'p_request': request,
    'p_earliest': dayKey(earliest),
    'p_words': words,
    'p_signed_name': signedName,
  }, (r) => '$r');

  @override
  Future<MAnswer<String>> deskRecords(String org, String request, AbRecordsDraft pack, {required String signedName}) =>
      _call('desk_abroad_records', {
        'p_org': org,
        'p_request': request,
        'p_pack': pack.json,
        'p_signed_name': signedName,
      }, (r) => '$r');

  @override
  Future<MAnswer<String>> deskFollowupAdd(
    String org,
    String request, {
    required DateTime due,
    required AbFollowupKind kind,
    required String words,
  }) => _call('desk_abroad_followup_add', {
    'p_org': org,
    'p_request': request,
    'p_due': dayKey(due),
    'p_kind': kind.key,
    'p_words': words,
  }, (r) => '$r');

  @override
  Future<MAnswer<bool>> deskFollowupRemove(String org, String followup) =>
      _call('desk_abroad_followup_remove', {'p_org': org, 'p_followup': followup}, (_) => true);
}

final abroadServiceProvider = Provider<AbroadService>((ref) => SupabaseAbroadService(ref.watch(supabaseProvider)));
