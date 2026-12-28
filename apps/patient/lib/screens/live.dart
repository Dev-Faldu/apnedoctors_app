// The real app around the drawn screens (founder, 2026-12-16: "I need every screen we built in this real product").
// Inside a LiveWorld a screen shows the person using the app and saves for real; outside one (the atlas, the screen
// tests) the very same screen keeps its sample people. Screens read it with LiveWorld.maybeOf(context) and never import
// a service: the app (lib/app) answers each LiveSave with the real one.
import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../agent/agent.dart';
import '../core/pdf/paper.dart';
import '../features/apnedoctors_os/apnedoctors_os.dart' show ApneDoctorsOsService;
import '../features/book/book.dart'
    show BookService, Department, Here, LocationSource, MyDay, Person, TokenTime, Visit, VisitStatus, istDay;
import '../features/card/card.dart' show EmergencyCard;
import '../features/fam/fam.dart' show FamMember, FamService, FamView, FamWeek;
import '../features/her/her.dart' show HerService, HerSpaceData;
import '../features/her/her_deep.dart' show HerDeepService, HerMore;
import '../features/meds/meds.dart' show Medicine, MedsService, MedsView;
import '../features/network/network.dart' show NetPerson, NetThread, NetworkService, Referral;
import '../features/partners/orders.dart'
    show MemoryOrdersService, OrderStatus, OrdersService, OrgOrder, OrgOrders, PharmacyOrder;
import '../features/partners/ambulance.dart';
import '../features/partners/ambulance_memory.dart';
import '../features/partners/bloodbank.dart';
import '../features/partners/bloodbank_memory.dart';
import '../features/partners/equipment.dart';
import '../features/partners/equipment_memory.dart';
import '../features/opd/opd.dart';
import '../features/stay/stay.dart';
import '../features/partners/homecare.dart';
import '../features/partners/homecare_memory.dart';
import '../features/partners/imaging.dart';
import '../features/partners/imaging_memory.dart';
import '../features/partners/lab.dart'
    show LabCritical, LabOrderMine, LabOrgOrder, LabOrgOrders, LabReport, LabService, LabStatus, LabTest, QcTest;
import '../features/partners/lab_memory.dart' show MemoryLabService;
import '../features/partners/stock.dart' show MoneyView, StockView;
import '../features/partners/partners.dart' show Licence, MemoryPartnersService, Org, OrgHome, PartnersService, Team;
import '../features/pad/rx.dart'
    show DoctorWords, PadService, PlanService, Prescription, RxHistoryRow, RxItem, RxTemplate;
import '../features/pro/doctor.dart' show DoctorService, MyDoctor;
import '../features/pro/insights.dart' show InsightsService, PracticeWeek;
import '../features/pro/assistant.dart' show ProAssistantService;
import '../features/discover/shorts.dart' show Short, ShortsService, TrustShorts;
import '../features/discover/shorts_memory.dart' show MemoryShortsService, sampleShorts;
import '../features/discover/video.dart' show ShortCamera;
import '../features/pro/machines.dart' show Bridge, MachinesService;
import '../features/pro/patients.dart' show PatientsService, MyPatient;
import '../features/pro/practice.dart' show MyPractice, PracticeService;
import '../features/pro/tools.dart';
import '../features/pro/pro.dart' show DevicePicker, DocPicker, ProApplication, ProKind, ProService;
import '../features/records/records.dart' show ReadingKind, RecordsService, RecordsView;
import '../features/review/review.dart' show ReviewService;
import '../features/trust/trust.dart' show GrievanceService, TrustService, TrustWorld;
import '../features/space/space.dart' show GenderCheck, SpaceService;
import '../features/companion/companion.dart' show AiUse, CompanionService, CompanionView;
import '../features/companion/did.dart' show AiStep;
import '../features/companion/threads.dart' show CareThread;
import '../features/companion/work.dart' show WorkReads;
import '../features/you/you.dart' show YouData, YouService;
import '../features/abroad/abroad.dart'
    show AbHome, AbHospital, AbStage, AbCase, AbroadService, CmBoard, DeskAbroad, DeskRequest;
import '../features/abroad/abroad_memory.dart' show MemoryAbroadService;
import '../features/anon/anon.dart' show AnonQuestion, AnonService, DoctorPublicPage, sampleAnon;
import '../features/pro/followups.dart'
    show DoctorLetter, DoctorLook, FollowupsService, PatientPage, WatchItem, sampleFollowups;

/// Who is using the app, as the screens need them.
@immutable
class LiveMe {
  const LiveMe({
    required this.first,
    this.full = '',
    this.born = '',
    this.phone = '',
    this.ownDigits = '',
    this.gender = '',
    this.teen = false,
    this.age,
  });

  /// The short name Today greets them by ("Priya").
  final String first;

  /// The whole name as typed ("Priya Sharma"), for the medical ID and a doctor's papers.
  final String full;

  /// "March 2004", or empty when this phone doesn't know it.
  final String born;

  /// Masked, as the phone shows it ("+91 98••• ••210").
  final String phone;

  /// Their own ten digits, only to say "that's your own number" (G9-05); never shown.
  final String ownDigits;

  /// As the server keeps it: 'woman', 'man', 'another', 'undisclosed', or empty.
  final String gender;
  final bool teen;

  /// Their age in whole years, when this phone knows their birth month (a teen's slip says "Aarav, 15").
  final int? age;

  bool get woman => gender == 'woman';
  bool get man => gender == 'man';

  String get name => full.trim().isEmpty ? first : full;

  /// "Priya's", or "My" when there's no name yet.
  String get possessive => first.isEmpty ? 'My' : '$first’s';

  @override
  bool operator ==(Object other) =>
      other is LiveMe &&
      other.first == first &&
      other.full == full &&
      other.born == born &&
      other.phone == phone &&
      other.ownDigits == ownDigits &&
      other.gender == gender &&
      other.teen == teen &&
      other.age == age;

  @override
  int get hashCode => Object.hash(first, full, born, phone, ownDigits, gender, teen, age);
}

/// A medicine typed as printed on its strip (the camera's reading waits for the private AI endpoint).
@immutable
class LiveStrip {
  const LiveStrip({required this.name, this.strength = '', this.how = ''});
  final String name;

  /// As printed, with its unit ("500 mg"), or empty.
  final String strength;

  /// How the doctor told them to take it, in their words; empty means "Not sure: ask your doctor". Never filled in by us.
  final String how;

  Map<String, String> toJson() => {'name': name, 'strength': strength, 'how': how};

  static LiveStrip? fromJson(Object? j) {
    if (j is! Map || j['name'] is! String) return null;
    return LiveStrip(
      name: j['name'] as String,
      strength: j['strength'] is String ? j['strength'] as String : '',
      how: j['how'] is String ? j['how'] as String : '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LiveStrip && other.name == name && other.strength == strength && other.how == how;

  @override
  int get hashCode => Object.hash(name, strength, how);
}

/// Who to call first, as the card keeps them.
@immutable
class LiveContact {
  const LiveContact({required this.name, required this.relation, required this.phone});
  final String name;

  /// The card's word for who they are ('mumma', 'papa', 'didi', 'bhai', 'partner', 'friend', 'other').
  final String relation;

  /// Ten digits.
  final String phone;

  Map<String, String> toJson() => {'name': name, 'relation': relation, 'phone': phone};

  static LiveContact? fromJson(Object? j) {
    if (j is! Map || j['name'] is! String || j['relation'] is! String || j['phone'] is! String) return null;
    return LiveContact(name: j['name'] as String, relation: j['relation'] as String, phone: j['phone'] as String);
  }
}

/// What setup has gathered on this phone, kept until each part is saved (closing the app never loses it).
class LiveSetup extends ChangeNotifier {
  LiveSetup([Map<String, Object?> j = const {}]) {
    blood = j['blood'] is String ? j['blood'] as String : null;
    allergies = [for (final a in (j['allergies'] is List ? j['allergies'] as List : const [])) ?a is String ? a : null];
    words = j['words'] is String ? j['words'] as String : '';
    strips = [for (final s in (j['strips'] is List ? j['strips'] as List : const [])) ?LiveStrip.fromJson(s)];
    call = LiveContact.fromJson(j['call']);
    day = j['day'] is Map ? (j['day'] as Map).cast<String, Object?>() : null;
    at = j['at'] is String ? j['at'] as String : null;
    assist = j['assist'] is Map
        ? {
            for (final e in (j['assist'] as Map).entries)
              if (e.key is String && e.value is int) e.key as String: e.value as int,
          }
        : null;
    phoneYes = j['phoneYes'] is bool ? j['phoneYes'] as bool : null;
    notify = j['notify'] is Map ? (j['notify'] as Map).cast<String, Object?>() : null;
  }

  static LiveSetup decode(String? s) {
    try {
      final j = jsonDecode(s ?? '{}');
      return LiveSetup(j is Map ? j.cast<String, Object?>() : const {});
    } catch (_) {
      return LiveSetup();
    }
  }

  String? blood;
  List<String> allergies = [];
  String words = '';
  List<LiveStrip> strips = [];
  LiveContact? call;

  /// Your day in minutes from midnight: wake, breakfast (null when usually skipped), lunch, dinner, sleep.
  Map<String, Object?>? day;

  /// The plan screen setup reached, so a reopened app comes back to it ('MD17', 'G13', 'HT', 'G15', 'AP', 'G16',
  /// 'EN', 'G17').
  String? at;

  /// What the assistant may do (AP), job by job: 0 off, 1 ask first, 2 allowed. Null before AP.
  Map<String, int>? assist;

  /// The phone's own answer to notifications (G16); null before it was asked.
  bool? phoneYes;

  /// Which nudges, quiet hours and "say less on the lock screen" (G16), as chosen.
  Map<String, Object?>? notify;

  void changed() => notifyListeners();

  String encode() => jsonEncode({
    'blood': ?blood,
    'allergies': allergies,
    'words': words,
    'strips': [for (final s in strips) s.toJson()],
    'call': ?call?.toJson(),
    'day': ?day,
    'at': ?at,
    'assist': ?assist,
    'phoneYes': ?phoneYes,
    'notify': ?notify,
  });
}

/// One thing a screen asks the real app to keep. The app answers null when it's kept, or the words to show.
sealed class LiveSave {
  const LiveSave();
}

/// G8: blood group, allergies and what a doctor told you, in their words.
class SaveHealth extends LiveSave {
  const SaveHealth({required this.blood, required this.allergies, required this.words});
  final String? blood;
  final List<String> allergies;
  final String words;
}

/// G9: the strips, as printed.
class SaveStrips extends LiveSave {
  const SaveStrips(this.strips);
  final List<LiveStrip> strips;
}

/// G9: who to call; this saves the medical ID to the account.
class SaveCall extends LiveSave {
  const SaveCall(this.contact);
  final LiveContact? contact;
}

/// MD17: your day, minutes from midnight.
class SaveDay extends LiveSave {
  const SaveDay({
    required this.wake,
    required this.breakfast,
    required this.lunch,
    required this.dinner,
    required this.sleep,
  });
  final int wake;
  final int? breakfast;
  final int lunch;
  final int dinner;
  final int sleep;
}

/// AP: each job at Off (0), Ask first (1) or Allowed (2).
class SaveAssistant extends LiveSave {
  const SaveAssistant(this.levels);
  final Map<String, int> levels;
}

/// G16: which kinds may come, quiet hours, and saying less on the lock screen. The app asks the phone first.
class SaveNotify extends LiveSave {
  const SaveNotify({required this.kinds, required this.quietFrom, required this.quietTo, required this.lessOnLock});
  final Map<String, bool> kinds;
  final int quietFrom;
  final int quietTo;
  final bool lessOnLock;
}

/// G16: just ask the phone (no save); answers 'yes' or 'no'.
class AskPhone extends LiveSave {
  const AskPhone();
}

/// G11: send a parent the okay; answers null when sent.
class AskParent extends LiveSave {
  const AskParent(this.phone, {this.whatsapp = true});
  final String phone;
  final bool whatsapp;
}

/// EN's real work, one piece at a time ('reminders', 'card', 'medicines', 'sos', 'today', 'help', 'offline').
class SetupWork extends LiveSave {
  const SetupWork(this.what);
  final String what;
}

/// A setup screen reached (kept so a reopened app comes back to it).
class SetupAt extends LiveSave {
  const SetupAt(this.id);
  final String id;
}

/// Today's dose card (TODAY-05): Taken marks every dose of that moment still open, at once, with Undo (tier 1).
class DoseTaken extends LiveSave {
  const DoseTaken(this.loop);
  final String loop;
}

/// Later: the moment waits [minutes], at the top of the day; nobody else is told.
class DoseLater extends LiveSave {
  const DoseLater(this.loop, {this.minutes = 30});
  final String loop;
  final int minutes;
}

/// Undo of Taken or Later on that card.
class DoseUndo extends LiveSave {
  const DoseUndo(this.loop);
  final String loop;
}

/// A link the phone opens itself: directions in the maps app, or a number to dial.
class OpenLink extends LiveSave {
  const OpenLink(this.uri);
  final Uri uri;
}

/// Text the person sends on with the phone's own share sheet (their plan, in the doctor's words only).
class ShareText extends LiveSave {
  const ShareText(this.text);
  final String text;
}

/// A paper made as a PDF on the phone from the record and handed to the phone's share sheet (save, print, send).
class SharePdf extends LiveSave {
  const SharePdf(this.doc);
  final PaperDoc doc;
}

/// Booking a token (F3 → F8), on the live booking service. What's picked on one screen is read on the next; nothing is
/// booked until F7's button, once.
class LiveBook {
  LiveBook({required this._service, required this._where, required this._plans, this.onBooked});

  // read when first used: the services start only when someone books
  final BookService Function() _service;
  final LocationSource Function() _where;
  final PlanService Function() _plans;
  BookService get service => _service();
  LocationSource get where => _where();

  /// Sharing for today, the plan as the doctor writes and signs it, the next morning's question.
  PlanService get plans => _plans();

  /// A token was taken, moved, cancelled or checked in: Today and the reminders read again.
  final void Function(Visit visit)? onBooked;

  /// The visit the visit day (V6) follows, and the plan (V13) reads: set by whoever opens it (F8's Follow my place,
  /// a visit card on Today, a row in Care).
  Visit? following;

  Department? department;
  String? placeId;
  String? doctorId;
  TokenTime? token;

  /// Who the token is for: null for the person on this phone.
  Person? person;

  /// MSG: the conversation open (MSG-one): the doctor, and whose it is (null for the person on this phone).
  String? msgDoctor;
  String? msgPerson;

  /// Booking from a referral (REF): once booked, the referral moves on.
  String? referral;
  String reason = '';
  Visit? booked;

  /// F3-03: only women doctors, chosen on F3 for a private topic; kept on this phone, never saved or shared.
  bool womenOnly = false;

  /// Where they are, when they asked for nearest (it stays on this phone).
  Here? here;

  /// An area typed instead of location (LP-03): the places there by their city and PIN code; no location used.
  ({String name, String pin})? area;

  /// Starting again from the kind of doctor: what was picked after it goes.
  void startOver() {
    placeId = null;
    doctorId = null;
    token = null;
    person = null;
    reason = '';
    booked = null;
    referral = null;
  }
}

/// Medicines on the live service (MD1 →): whose day is open, the medicine open on one medicine's page (MD5), the course
/// just finished (MD16), and the last good read, shown at once the next time (cache-first).
class LiveMeds {
  LiveMeds({required this._service, this.onChanged, Map<String, int>? gaps, this.saveGap, this.gapTimer, this.gapEnds})
    : gaps = {...?gaps};

  final MedsService Function() _service;
  MedsService get service => _service();

  /// A dose was marked or undone, or a medicine added, stopped or counted, or the day changed: Today and the
  /// reminders read again.
  final VoidCallback? onChanged;

  /// Whose medicines: null for the person on this phone, else someone they manage (MD11, "Ba's day, through you").
  String? personId;

  /// The medicine one medicine's page (MD5) shows.
  String? medKey;

  /// The prescription "From the doctor" (MD4) shows.
  String? prescriptionId;

  /// The course just finished, and how it went (taken of due, late): MD16.
  (Medicine, (int, int, int))? done;

  /// The last read that came back, per person, kept when the next can't reach the account.
  final Map<String?, MedsView> kept = {};

  /// The gap between drops or puffs the person set from what their doctor or pharmacist told them (MD8-set), by
  /// medicine, kept on this phone. The doctor's own gap on the prescription always comes first; none is ever made up.
  final Map<String, int> gaps;

  /// Keeps [gaps] on this phone.
  final Future<void> Function(String key, int seconds)? saveGap;

  /// A gap started (MD8): its one reminder on this phone at the time given, or none.
  final Future<void> Function(DateTime? at)? gapTimer;

  /// When the gap running now ends, and for which medicine (MD8).
  DateTime? gapEnds;
  String? gapKey;

  /// The gap for [m]: the doctor's, else the one the person set, else none.
  int? gapFor(Medicine m) => m.item.gapSeconds ?? gaps[m.key];
}

/// Your records on the live service (R1 →): whose records are open, the paper, visit, test or reading kind a screen
/// shows, and the last good reads (cache-first). Visits come from booking, which is live; papers, vaccines and readings
/// from the records service, which says when it isn't switched on yet ([RecordsView.on]).
class LiveRecords {
  LiveRecords({
    required this._service,
    required this._book,
    required this._picker,
    required this.cardOnPhone,
    required this.loadCard,
    this.onChanged,
  });

  final RecordsService Function() _service;
  final BookService Function() _book;
  final DocPicker Function() _picker;
  RecordsService get service => _service();
  BookService get book => _book();

  /// Photos and files for a paper: the camera, or a file on the phone.
  DocPicker get picker => _picker();

  /// Your emergency card as kept on this phone (it works without the internet), and as the account has it.
  final EmergencyCard? Function() cardOnPhone;
  final Future<EmergencyCard?> Function() loadCard;

  /// A paper, vaccine or reading was kept or removed: the reminders read again (a vaccine due reminds you).
  final VoidCallback? onChanged;

  /// Whose records: null for the person on this phone, else someone they manage.
  String? personId;

  /// The paper (REPORT-self), the visit (R2) and the test (R12) a screen shows.
  String? paperId;
  String? visitId;
  String? testName;

  /// The kind of reading M9 shows.
  ReadingKind reading = ReadingKind.bp;

  /// The last read that came back, per person, kept when the next can't reach the account.
  final Map<String?, RecordsView> kept = {};
  List<Visit>? visits;
  List<Person> people = const [];

  /// Everything of anyone's goes (signing out).
  void clear() {
    kept.clear();
    visits = null;
    people = const [];
    personId = paperId = visitId = testName = null;
    reading = ReadingKind.bp;
  }
}

/// Fam on the live service (FAMHOME →): two kinds of person, kept apart everywhere. Someone with their own account
/// shares by their own choice ([FamService]: every look of yours is in their "who looked"); someone you manage lives
/// inside your account, and you act for them (their day and records, through you). The last good reads are kept
/// (cache-first); fam says when it isn't switched on in the account yet ([FamView.on]).
class LiveFam {
  LiveFam({required this._service, required this._book, required this._meds, this.onChanged});

  final FamService Function() _service;
  final BookService Function() _book;
  final MedsService Function() _meds;
  FamService get service => _service();
  BookService get book => _book();
  MedsService get meds => _meds();

  /// Something changed that Today shows ("I'm okay" said, someone joined or stopped): Today reads again.
  final VoidCallback? onChanged;

  /// Your fam as last read, and the people you manage, the visits you booked and their days (all inside your account).
  FamView? kept;
  List<Person>? people;
  List<Visit>? visits;
  final Map<String, MedsView> days = {};

  /// Who a member's page (MEMBER) shows: someone who shares with you ([linkId]) or someone you manage ([personId]).
  String? linkId;
  String? personId;

  /// What they share, as last opened (each opening is written in their "who looked"), per link.
  final Map<String, FamMember> members = {};

  /// The paper of theirs FAMREP shows.
  String? paperId;

  /// INVITE: what [watcherId] may see of you; null joins with a code instead.
  String? watcherId;

  /// ADDFAM → ADDFAM-code: who the code was made for, and the code.
  ({String name, String code})? made;

  /// The person ADDFAM starts with (one you booked for), by name.
  String? suggest;

  /// WEEKLY as last read (each reading is a look, written in their "who looked").
  FamWeek? week;

  /// Everything of anyone's goes (signing out).
  void clear() {
    kept = null;
    people = null;
    visits = null;
    days.clear();
    members.clear();
    linkId = personId = paperId = watcherId = suggest = null;
    made = null;
    week = null;
  }
}

/// Her space on the live service (H2 →): her rhythm and logs, kept private in her account and read by her alone
/// (founder, 2026-12-22). Who opens it is the server's to say ([GenderCheck.opens]: Woman in About you now, the Aadhaar
/// check at the door later). The last good reads are kept (cache-first), and go when she signs out.
class LiveHer {
  LiveHer({
    required this._service,
    required this._deep,
    required this._space,
    required this._you,
    required this.cup,
    this.onChanged,
  });

  final HerService Function() _service;
  final HerDeepService Function() _deep;
  final SpaceService Function() _space;
  final YouService Function() _you;
  HerService get service => _service();
  HerDeepService get deep => _deep();
  SpaceService get space => _space();
  YouService get you => _you();

  /// Her cup's nudge, 8 hours on, set on this phone in private words (null takes it away).
  final Future<void> Function(DateTime? at) cup;

  /// Something Today shows changed (her day): Today reads again.
  final VoidCallback? onChanged;

  /// Whether her space opens for her, as last read.
  GenderCheck? door;

  /// Her ring and her logs, as last read.
  HerSpaceData? kept;
  HerMore? more;

  /// "Help make ApneDoctors better" (with her name taken off), as last read; null until read.
  bool? improve;

  /// Tell someone (H5) drafts the message after a loss.
  bool tellLoss = false;

  /// Everything of hers goes (signing out).
  void clear() {
    door = null;
    kept = null;
    more = null;
    improve = null;
    tellLoss = false;
  }
}

/// Pro on the live services (founder, 2026-12-23: "i have doubt that everythign is not coneect dtafbase backend with the
/// frontend"): the doctor's application, who they are once approved, their practice, their day and the pad. What was
/// read last is kept, so each screen opens at once and reads again quietly (cache-first, like the patient side).
/// The network on the live service (deep 20): what's open on the next screen, and the last good read of each list
/// (cache-first: shown at once next time, with "showing what was read last" if the account can't be reached).
class LiveNet {
  LiveNet({required this._service, this.onChanged});

  // read the first time a network screen opens
  final NetworkService Function() _service;
  late final NetworkService service = _service();

  /// A referral was answered or booked, a token moved: Care and Today read again.
  final VoidCallback? onChanged;

  /// The conversation open (NET2's thread, NET3's group).
  NetThread? thread;

  /// The doctor picked on NET1 for a referral (NET5).
  NetPerson? referTo;

  /// The token a referral is for (NET5): set by the doctor's day or picked on NET5.
  String? visitId;

  /// The referral open (NET6's one, REFYES, REF), and whether it's one sent to this doctor.
  Referral? referral;
  bool incoming = false;

  List<NetPerson>? people;
  List<NetThread>? threads;
  ({List<Referral> out, List<Referral> incoming})? proReferrals;
  List<Referral>? mine;

  void clear() {
    thread = null;
    referTo = null;
    visitId = null;
    referral = null;
    people = null;
    threads = null;
    proReferrals = null;
    mine = null;
  }
}

class LivePro {
  LivePro({
    required this._apply,
    required this._doctor,
    required this._practice,
    required this._day,
    required this._pad,
    required this._picker,
    required this._insights,
    required this._assistant,
    required this._patients,
    required this._machines,
    required this._partners,
    this.orders,
    this.labs,
    this.imaging,
    this.homecare,
    this.ambulance,
    this.bloodbank,
    this.equipment,
    this.where,
    this.hospital,
    this.followups,
    this.tools,
    this.keepKind,
    this.onChanged,
  });

  // Each service is read the first time a Pro screen uses it, never while the patient app builds.
  final ProService Function() _apply;
  final DoctorService Function() _doctor;
  final PracticeService Function() _practice;
  final BookService Function() _day;
  final PadService Function() _pad;
  final DocPicker Function() _picker;
  final InsightsService Function() _insights;
  final ProAssistantService Function() _assistant;
  final PatientsService Function() _patients;
  final MachinesService Function() _machines;
  final PartnersService Function() _partners;

  /// A pharmacy's orders (`org_orders` … `org_h1_register`); none outside the real app.
  final OrdersService Function()? orders;

  /// A lab's orders (`org_lab_orders` … `org_criticals`) and the doctor's critical values and reports (`my_criticals`,
  /// `my_lab_reports`); in memory outside the real app.
  final LabService Function()? labs;

  /// A scan centre's day, bookings, Form F and reports, and the doctor's signed scan reports; in memory outside the real
  /// app.
  final ImagingService Function()? imaging;

  /// A home care agency's visits and notes (`homecare_*`); a sample agency in memory when not given.
  final HomeCareService Function()? homecare;

  /// An ambulance service's vehicles, requests and jobs (`ambulance_*`); a sample service in memory when not given.
  final AmbulanceService Function()? ambulance;

  /// Where the phone is, for a crew on duty.
  final LocationSource Function()? where;

  /// A blood centre's bags and requests, and the doctor's own cross-match requests (`blood_*`); in memory outside the
  /// real app.
  final BloodBankService Function()? bloodbank;

  /// An equipment rental shop's items and rentals (`equipment_*`); in memory outside the real app.
  final EquipmentService Function()? equipment;

  /// A hospital's ApneDoctors OS (`hos_*`) for one business; the sample hospital outside the real app.
  final ApneDoctorsOsService Function(String org)? hospital;

  /// Follow-ups, letters and a patient's page (`doctor_watch`, `doctor_letters`, `doctor_patient_page`); the sample
  /// doctor's in memory when not given.
  final FollowupsService Function()? followups;

  /// Her specialty tools (`my_pro_tools`, `pro_tool_*`, `doctor_reviews`); Dr Anjali Mehta's in memory when not given.
  final ToolsService Function()? tools;

  /// S3 and every tool as last read, and the patient a tool is open for.
  late final LiveTools toolsLive = LiveTools(tools ?? (() => _sampleTools));
  late final ToolsService _sampleTools = MemoryToolsService.sample();

  /// WATCH, LETTERS and PPAGE as last read, and the patient open.
  late final LiveFollowups after = LiveFollowups(followups ?? (() => _sampleAfter));
  late final FollowupsService _sampleAfter = sampleFollowups();

  /// The doctor's side of blood banks: her cross-match requests and the centres, each read kept.
  late final BloodBankService doctorBlood = bloodbank?.call() ?? MemoryBloodBankService.sample();
  List<XmRequest>? xmKept;
  List<BloodCentre>? centresKept;
  String? xmOpen;

  /// The doctor's side of imaging: signed scan reports waiting for her note, each read kept.
  late final ImagingService doctorImaging = imaging?.call() ?? MemoryImagingService.sample(doctorMe: true);
  List<ScanReport>? scanReportsKept;
  String? scanReportOpen;

  /// The doctor's side of the lab: critical values first, then reports to note (L5, R17), each read kept.
  late final LabService doctorLabs = labs?.call() ?? MemoryLabService();
  List<LabCritical>? criticalsKept;
  List<LabReport>? reportsKept;
  String? reportOpen;

  /// MSG, the doctor's side: the patient's conversation open (INBOX-msg).
  String? msgThread;

  /// What this phone applies as (P3c, P3d, P4 read it): a doctor, or the partner chosen on PT1.
  ProKind kind = ProKind.doctor;

  /// The partner's businesses, team and licences (PT1–PT3, Q1, Q2, L1), cache-first.
  LivePartners get partners => _partnersMade ??= LivePartners(
    _partners(),
    orders: orders?.call(),
    labs: labs?.call(),
    imaging: imaging?.call(),
    homecare: homecare?.call(),
    ambulance: ambulance?.call(),
    bloodbank: bloodbank?.call(),
    equipment: equipment?.call(),
    where: where?.call(),
    hospital: hospital,
  );
  LivePartners? _partnersMade;

  /// The application (`save_pro_application`, `pro-docs`, `submit_pro_application`).
  late final ProService apply = _apply();

  /// Who they are once approved (`my_doctor`) and "I'm here" (`set_doctor_presence`).
  late final DoctorService doctor = _doctor();

  /// Fee, clinic and hours (`my_practice`, `save_my_practice`, `save_my_hours`).
  late final PracticeService practice = _practice();

  /// Their day (`my_day`, `mark_visit`, `set_bookings_paused`).
  late final BookService day = _day();

  /// Files and photos for the papers and the selfie.
  late final DocPicker picker = _picker();

  /// Their practice by week, counts only (`my_practice_weeks`).
  late final InsightsService insights = _insights();

  /// The assistant's log (`pro_log`, `my_pro_log`: fixed codes only).
  late final ProAssistantService assistant = _assistant();

  /// Her patients (`my_patients`), and the list as last read (PLIST, cache-first).
  late final PatientsService patients = _patients();
  List<MyPatient>? patientsRead;

  /// Her boxes and the machines each has heard (`my_bridges`), as last read (MC1, cache-first), and the machine open.
  late final MachinesService machines = _machines();
  List<Bridge>? bridgesRead;
  String? machineOpen;

  /// The practice as last read (PROSET, L13); the weeks as last read (P10a).
  MyPractice? practiceRead;
  List<PracticeWeek>? weeks;

  /// Keeps "this phone is a doctor's" (the launch store), so the app reopens in Pro; null clears it.
  final Future<void> Function(String? kind)? keepKind;

  /// Something changed that other screens show (a token moved, a prescription signed).
  final VoidCallback? onChanged;

  /// The application as last read.
  ProApplication? app;

  /// The approved doctor as last read; null before approval.
  MyDoctor? me;

  /// Today as last read.
  MyDay? today;

  /// The brief and the pad as this phone holds them (P12–P25).
  late final LivePad pad = LivePad(service: _pad, today: () => day.day(istDay(clock.now())), onChanged: onChanged);

  /// Marks a token seen (P23's "Seen, back to Today"). Null when done; otherwise the refusal's word.
  Future<String?> seen(String visitId) => day.advance(visitId, VisitStatus.done);

  /// The token open in the brief, the room and the pad.
  String? get visitId => pad.visitId;
  set visitId(String? id) => pad.visitId = id;

  void clear() {
    after.clear();
    toolsLive.clear();
    app = null;
    me = null;
    today = null;
    kind = ProKind.doctor;
    pad.clear();
    criticalsKept = null;
    reportsKept = null;
    reportOpen = null;
    // only what was made: clearing never reaches a service a phone never used (signing out of a patient's account)
    _partnersMade?.clear();
  }
}

/// Medicines from a pharmacy as this phone holds them (V15, M4, PICKUP): the prescription being sent, the order open,
/// and the last read of the patient's orders (cache-first).
class LiveOrders {
  LiveOrders(this._service);

  /// The orders in memory with the server's own rules, for the atlas and the screen tests: Kamla's prescription from
  /// Dr Asha Rao and, when [status] is given, her order at Shree Medical in that state.
  factory LiveOrders.sample({OrderStatus? status, bool swap = false, bool missing = false, String how = 'pickup'}) {
    final s = MemoryOrdersService.sample();
    final o = LiveOrders(() => s)
      ..sending = (
        id: 'rx-kamla',
        doctor: 'Asha Rao',
        forName: 'Kamla Sharma',
        forSelf: true,
        medicines: const ['ORS sachet', 'Azithral 500 tablet'],
      );
    if (status != null) o.open = s.patientOrder(status, swap: swap, missing: missing, how: how);
    return o;
  }

  final OrdersService Function() _service;
  OrdersService get service => _service();

  /// The signed prescription V15 sends: its id, its doctor and whose it is.
  ({String id, String doctor, String forName, bool forSelf, List<String> medicines})? sending;

  /// The order a screen shows.
  String? open;

  /// The last read of `my_orders`.
  List<PharmacyOrder>? kept;

  PharmacyOrder? get openOrder => kept?.where((o) => o.id == open).firstOrNull;

  /// The live order for the prescription being sent, if there is one.
  PharmacyOrder? get liveForSending => kept?.where((o) => o.prescriptionId == sending?.id && o.status.live).firstOrNull;

  void clear() {
    sending = null;
    open = null;
    kept = null;
  }
}

/// Tests from a lab as this phone holds them (M6 … R17): the prescription's tests being sent, the order open, and the
/// last read of the patient's lab orders (cache-first).
class LiveLabs {
  LiveLabs(this._service);

  /// Kamla's prescription from Dr Asha Rao (CBC, Sugar fasting, Vitamin D) and, when [status] is given, her order at
  /// Pathcare Labs in that state, in memory with the server's own rules.
  factory LiveLabs.sample({
    LabStatus? status,
    bool home = true,
    bool self = false,
    bool noted = false,
    bool day = false,
    bool critical = false,
    bool seen = true,
    bool onWay = false,
  }) {
    final s = MemoryLabService.sample();
    final l = LiveLabs(() => s)
      ..sending = (
        id: 'rx-kamla',
        doctor: 'Asha Rao',
        forName: 'Kamla Sharma',
        forSelf: true,
        tests: const ['CBC', 'Sugar fasting', 'Vitamin D'],
      );
    if (status != null) {
      l.open = s.patientOrder(
        status,
        home: home,
        self: self,
        noted: noted,
        day: day,
        critical: critical,
        seen: seen,
        onWay: onWay,
      );
    }
    return l;
  }

  final LabService Function() _service;
  LabService get service => _service();

  /// The signed prescription M6 sends: its id, its doctor, whose it is and the tests as the doctor wrote them.
  ({String id, String doctor, String forName, bool forSelf, List<String> tests})? sending;

  /// The order a screen shows.
  String? open;

  /// The last read of `my_lab_orders`.
  List<LabOrderMine>? kept;

  LabOrderMine? get openOrder => kept?.where((o) => o.id == open).firstOrNull;

  /// The live order for the prescription being sent, if there is one.
  LabOrderMine? get liveForSending => kept?.where((o) => o.prescriptionId == sending?.id && o.status.live).firstOrNull;

  void clear() {
    sending = null;
    open = null;
    kept = null;
  }
}

/// Scans as this phone holds them (SCAN → SCAN-mine): the prescription's scans being booked, the scan open, and the
/// last read of the patient's scans (cache-first).
class LiveScans {
  LiveScans(this._service);

  /// Kamla's prescription from Dr Asha Rao (USG abdomen, Chest X-ray) and, when [status] is given, her scan at
  /// Clearview Imaging in that state, in memory with the server's own rules.
  factory LiveScans.sample({ScanStatus? status, bool noted = false, bool released = false, bool xray = false}) {
    final s = MemoryImagingService.sample();
    final l = LiveScans(() => s)
      ..sending = (
        id: 'rx-kamla-scan',
        doctor: 'Asha Rao',
        forName: 'Kamla Sharma',
        written: const ['USG abdomen', 'Chest X-ray'],
      );
    if (status != null) l.open = s.patientScan(status, noted: noted, released: released, xray: xray);
    return l;
  }

  final ImagingService Function() _service;
  ImagingService get service => _service();

  /// The signed prescription SCAN books from: its id, its doctor, whose it is and everything the doctor wrote to test.
  ({String id, String doctor, String forName, List<String> written})? sending;

  /// The scan a screen shows.
  String? open;

  /// The last read of `my_imaging`.
  List<ScanMine>? kept;

  ScanMine? get openScan => kept?.where((o) => o.id == open).firstOrNull;

  void clear() {
    sending = null;
    open = null;
    kept = null;
  }
}

/// Home care as this phone holds it (HCARE, HCARE-mine): the prescription it may carry, the visit open, the last read.
class LiveHomeCare {
  LiveHomeCare(this._service);

  /// CareNest Home Nursing in memory; with [status], Priya's visit there in that state; with [fromPlan], Dr Asha Rao's
  /// signed plan for Priya (its advice) goes with the ask if she says so.
  factory LiveHomeCare.sample({CareStatus? status, bool fromPlan = true}) {
    final s = MemoryHomeCareService.sample();
    s.addPrescription('rx-priya-care', 'Asha Rao', 'Priya Sharma', const [
      'Keep the wound dry',
      'Change the dressing every second day',
    ]);
    final l = LiveHomeCare(() => s);
    if (fromPlan) {
      l.sending = (
        id: 'rx-priya-care',
        doctor: 'Asha Rao',
        forName: 'Priya Sharma',
        advice: const ['Keep the wound dry', 'Change the dressing every second day'],
      );
    }
    if (status != null) {
      s.patientVisit(status);
      l.open = 'mine-1';
    }
    return l;
  }

  final HomeCareService Function() _service;
  HomeCareService get service => _service();

  /// The signed plan an ask can carry (only if the patient says so): its id, doctor, whose and the advice as written.
  ({String id, String doctor, String forName, List<String> advice})? sending;

  /// The visit a screen shows.
  String? open;

  /// The last read of `my_homecare`.
  List<MyCareVisit>? kept;

  MyCareVisit? get openVisit => kept?.where((v) => v.id == open).firstOrNull;

  void clear() {
    sending = null;
    open = null;
    kept = null;
  }
}

/// A place that doesn't move: the atlas's sample phone.
class FixedHere implements LocationSource {
  const FixedHere(this.at);
  final Here? at;

  @override
  Future<Here?> here() async => at;

  @override
  Future<bool> settings() async => false;
}

/// An ambulance from SOS as this phone holds it (AMB, AMB-mine): the last read of the patient's own request.
class LiveAmbulance {
  LiveAmbulance(this._service, {LocationSource Function()? where})
    // ignore: prefer_initializing_formals
    : _where = where;

  /// Jeevan Ambulance in memory; with [status], Priya's request there in that state ([er]: to a hospital on
  /// ApneDoctors OS whose ER was told and said it's ready).
  factory LiveAmbulance.sample({AmbStatus? status, bool none = false, bool er = false}) {
    final s = MemoryAmbulanceService.sample();
    if (none) {
      for (final v in s.vehicles.values) {
        v.onDuty = null;
      }
    }
    if (status != null) s.patientRequest(status, er: er);
    return LiveAmbulance(() => s);
  }

  final AmbulanceService Function() _service;
  AmbulanceService get service => _service();
  final LocationSource Function()? _where;

  /// Where the phone is (the exact spot, as SOS may); Satellite, Ahmedabad in the atlas.
  LocationSource get where =>
      _where?.call() ?? const FixedHere(Here(MemoryAmbulanceService.homeLat, MemoryAmbulanceService.homeLng));

  /// The last read of `my_ambulance` (null: never asked); [read] once a read has landed.
  MyAmb? kept;
  bool read = false;

  void clear() {
    kept = null;
    read = false;
  }
}

/// Renting equipment as this phone holds it (EQUIP, EQUIP-mine): the shops and the patient's own rentals, each read
/// kept, and the rental open.
class LiveEquipment {
  LiveEquipment(this._service);

  /// Sahara Medical Rentals in memory; with [status], Priya's wheelchair rental there in that state.
  factory LiveEquipment.sample({RentStatus? status}) {
    final s = MemoryEquipmentService.sample();
    final l = LiveEquipment(() => s);
    if (status != null) {
      s.patientRental(status);
      l.open = 'mine-1';
    }
    return l;
  }

  final EquipmentService Function() _service;
  EquipmentService get service => _service();

  /// The last reads of `equipment_shops` and `my_rentals`.
  List<EqShop>? shops;
  List<EqRental>? kept;

  /// The rental a screen shows.
  String? open;

  EqRental? get openRental => kept?.where((r) => r.id == open).firstOrNull;

  void clear() {
    shops = null;
    kept = null;
    open = null;
  }
}

/// A hospital stay as this phone holds it (Y7-join → Y7, Y8a, Y8b, HOME, Y7-form, Y7-referral): the patient's linked
/// stays, the last read kept, and the stay and form open.
class LiveStays {
  LiveStays(this._service);

  /// Ba's stay at Sahyog Hospital in memory; with [home], she's home again.
  factory LiveStays.sample({bool home = false, bool waiting = true, bool none = false}) {
    final s = none ? MemoryStayService() : MemoryStayService.sample(home: home, waiting: waiting);
    final l = LiveStays(() => s);
    if (!none) l.open = 'stay-1';
    return l;
  }

  final StayService Function() _service;
  StayService get service => _service();

  /// The last read of `my_stays`.
  List<Stay>? kept;

  /// The stay a screen shows, and the form or referral open on it.
  String? open;
  String? form;
  String? referral;

  Stay? get openStay => kept?.where((s) => s.id == open).firstOrNull ?? kept?.firstOrNull;

  void clear() {
    kept = null;
    open = null;
    form = null;
    referral = null;
  }
}

/// OPD tokens from a hospital's desk this account follows (G19): the last read of `my_opd_tokens` and the one open.
/// WATCH, LETTERS and PPAGE on the doctor's side, R14 and R8 on the patient's (`20261227090000_followups_letters`):
/// each read kept until the next lands (cache-first), and the patient open.
/// Ask a doctor anonymously, both sides (`20261227100000_anon_questions`): your questions as last read, today's shared
/// answers, a doctor's page open; for a doctor, the questions waiting and the one being answered.
/// Discover's shorts (SHORT, T1, T7, T9, DOC's shorts), the doctor's own (P8a–P8c, P8-mine) and the team's review
/// (TS-shorts), on the live `shorts` functions and Storage. [camera] records on a phone; null draws a stand-in.
class LiveShorts {
  LiveShorts(this._service, {this.camera, this.realVideo = false});

  factory LiveShorts.sample({bool reviewer = false, bool doctor = false, bool teen = false}) {
    final s = MemoryShortsService(
      shorts: sampleShorts(DateTime.utc(2026, 12, 8, 4)),
      reviewer: reviewer,
      teen: teen,
      doctor: doctor ? sampleShorts(DateTime.utc(2026, 12, 8, 4))[1].doctor : null,
    );
    return LiveShorts(() => s);
  }

  final ShortsService Function() _service;
  ShortsService get service => _service();

  /// The phone's camera, for P8a; null in tests and the atlas.
  final ShortCamera Function()? camera;

  /// Plays files from their links (a phone); false draws a still frame.
  final bool realVideo;

  List<Short>? today;
  Short? open;
  List<Short>? mine;
  TrustShorts? team;

  void clear() {
    today = null;
    open = null;
    mine = null;
    team = null;
  }
}

class LiveAnon {
  LiveAnon(this._service);

  factory LiveAnon.sample({bool none = false, bool teen = false}) {
    final s = sampleAnon(none: none, teen: teen);
    return LiveAnon(() => s);
  }

  final AnonService Function() _service;
  AnonService get service => _service();

  List<AnonQuestion>? mine;
  List<AnonQuestion>? discover;
  final Map<String, DoctorPublicPage> pages = {};
  String? doctorOpen;

  /// The doctor's side: what's waiting, and the question open in P7.
  List<AnonQuestion>? waiting;
  AnonQuestion? answering;

  /// The patient's side: their questions, today's answers and a doctor's page.
  void clearMine() {
    mine = null;
    discover = null;
    pages.clear();
    doctorOpen = null;
  }

  /// The doctor's side: what's waiting and the question open.
  void clearDoctor() {
    waiting = null;
    answering = null;
  }

  void clear() {
    clearMine();
    clearDoctor();
  }
}

/// S3 and the specialty tools as this phone holds them: her tools, S7's reviews and her free tokens, and each tool's
/// entries for a patient, each as last read (cache-first); the patient a tool is open for.
class LiveTools {
  LiveTools(this._service);

  factory LiveTools.sample({bool none = false, String speciality = 'General medicine', bool approved = true}) {
    final s = MemoryToolsService.sample(none: none)
      ..speciality = speciality
      ..approved = approved;
    return LiveTools(() => s);
  }

  /// Myra Joshi's growth and doses with Dr Neha Patel (paediatrics), open as S8 is from her page.
  factory LiveTools.growth({bool first = false, bool one = false}) {
    final s = MemoryToolsService.growth(first: first, one: one);
    return LiveTools(() => s)
      ..patientKey = 'myra'
      ..patientName = 'Myra Joshi';
  }

  /// Sneha Desai's pregnancy line with Dr Farah Khan (OB-GYN), open as S9 is from her page.
  factory LiveTools.pregnancy({bool first = false, bool closed = false}) {
    final s = MemoryToolsService.pregnancy(first: first, closed: closed);
    return LiveTools(() => s)
      ..patientKey = 'sneha'
      ..patientName = 'Sneha Desai';
  }

  final ToolsService Function() _service;
  late final ToolsService service = _service();

  ProTools? mine;
  List<ReviewItem>? reviews;
  List<FreeToken>? free;

  /// Each tool's entries for a patient, by her list's key and the tool.
  final Map<(String, String), List<ToolEntry>> entries = {};

  /// The patient a tool is open for: her list's key and their name as booked.
  String? patientKey;
  String? patientName;

  /// When a tool last wrote to someone, by her list's key and the tool.
  final Map<(String, String), DateTime?> notes = {};

  void clear() {
    mine = null;
    reviews = null;
    free = null;
    entries.clear();
    notes.clear();
    patientKey = null;
    patientName = null;
  }
}

class LiveFollowups {
  LiveFollowups(this._service);

  factory LiveFollowups.sample({bool quiet = false, bool none = false}) {
    final s = sampleFollowups(quiet: quiet, none: none);
    return LiveFollowups(() => s);
  }

  final FollowupsService Function() _service;
  FollowupsService get service => _service();

  List<WatchItem>? watch;
  List<DoctorLetter>? letters;

  /// Each patient's page as last read, by her list's key; the one open.
  final Map<String, PatientPage> pages = {};
  String? pageKey;

  /// The patient's side: their signed letters and who looked, per person (null for themselves).
  final Map<String?, List<DoctorLetter>> mine = {};
  final Map<String?, List<DoctorLook>> looks = {};

  void clear() {
    watch = null;
    letters = null;
    pages.clear();
    pageKey = null;
    mine.clear();
    looks.clear();
  }
}

class LiveOpd {
  LiveOpd(this._service);

  /// Pooja Patel's token 20 at Sahyog Hospital in memory; [none] follows nothing yet.
  factory LiveOpd.sample({bool none = false, bool asked = true}) {
    final s = none ? MemoryOpdService(asked: asked) : MemoryOpdService.sample(asked: asked);
    return LiveOpd(() => s);
  }

  final OpdService Function() _service;
  OpdService get service => _service();

  List<OpdToken>? kept;
  String? open;

  OpdToken? get openToken =>
      kept?.where((t) => t.id == open).firstOrNull ?? kept?.where((t) => t.open).firstOrNull ?? kept?.firstOrNull;

  void clear() {
    kept = null;
    open = null;
  }
}

/// A partner's businesses as this phone holds them: the one open, and each read kept until the next one lands
/// (cache-first: a read that can't reach the server keeps the last).
class LivePartners {
  LivePartners(
    this.service, {
    this.org,
    OrdersService? orders,
    LabService? labs,
    ImagingService? imaging,
    HomeCareService? homecare,
    AmbulanceService? ambulance,
    BloodBankService? bloodbank,
    EquipmentService? equipment,
    LocationSource? where,
    this.hospital,
  }) : where = where ?? const FixedHere(Here(23.04, 72.55)),
       bloodbank = bloodbank ?? MemoryBloodBankService(),
       equipment = equipment ?? MemoryEquipmentService(),
       orders = orders ?? MemoryOrdersService(),
       labs = labs ?? MemoryLabService(),
       imaging = imaging ?? MemoryImagingService(),
       homecare = homecare ?? MemoryHomeCareService(),
       ambulance = ambulance ?? MemoryAmbulanceService();

  /// A sample business in memory, for the atlas and the screen tests ([org]: `o-shree` the pharmacy, `o-path` the lab),
  /// with Shree Medical's orders in every state.
  factory LivePartners.sample({
    String org = 'o-shree',
    MemoryOrdersService? orders,
    MemoryLabService? labs,
    MemoryImagingService? imaging,
    MemoryHomeCareService? homecare,
    MemoryAmbulanceService? ambulance,
    MemoryBloodBankService? bloodbank,
    MemoryEquipmentService? equipment,
  }) => LivePartners(
    MemoryPartnersService.sample(),
    org: org,
    orders: orders ?? MemoryOrdersService.sample(),
    labs: labs ?? MemoryLabService.sample(),
    imaging: imaging ?? MemoryImagingService.sample(),
    homecare: homecare ?? MemoryHomeCareService.sample(),
    ambulance: ambulance ?? MemoryAmbulanceService.sample(),
    bloodbank: bloodbank ?? MemoryBloodBankService.sample(),
    equipment: equipment ?? MemoryEquipmentService.sample(),
  );

  /// `my_orgs`, `org_home`, `org_team`, `org_invite` … `save_org_licence`.
  final PartnersService service;

  /// A hospital's ApneDoctors OS on the live server (`hos_board` …), for the business open; none outside the real app,
  /// where OS draws its sample hospital.
  final ApneDoctorsOsService Function(String org)? hospital;
  final _os = <String, ApneDoctorsOsService>{};
  ApneDoctorsOsService? get os {
    final o = org;
    final make = hospital;
    if (o == null || make == null) return null;
    return _os[o] ??= make(o);
  }

  /// A pharmacy's orders (Q3–Q5): `org_orders`, `org_order`, `order_accept` … `org_h1_register`.
  final OrdersService orders;

  /// A lab's orders, tubes, results, quality control and critical values (L1–L6, COLROUTE, QFLAG, CHAIN).
  final LabService labs;

  /// A scan centre's day, its rooms and studies, its bookings and Form F (I1–I3, `org_imaging_day` …).
  final ImagingService imaging;

  /// The centre's reads, each kept until the next lands; the day shown and the booking open (I1, I2, I3).
  final scanDays = <String, ScanDay>{};
  final scanSetups = <String, ScanSetup>{};
  final scanPages = <String, ScanBooking>{};
  final scanForms = <String, FormF>{};
  String? scanOpen;
  DateTime? scanDay;

  /// A home care agency's day, its services and nurses, its visits and notes (HC1, HC2, `org_homecare_day` …).
  final HomeCareService homecare;

  /// The agency's reads, each kept until the next lands; the day shown and the visit open.
  final careDays = <String, CareDay>{};
  final careSetups = <String, CareSetup>{};
  final careVisits = <String, CareVisit>{};
  String? careOpen;
  DateTime? careDay;

  /// An ambulance service's vehicles, the requests near it and its jobs (A1, A2, `ambulance_board` …).
  final AmbulanceService ambulance;

  /// Where this phone is, for a crew on duty; a fixed place near Satellite, Ahmedabad in the atlas.
  final LocationSource where;

  /// The service's reads, each kept until the next lands; the job open.
  final ambBoards = <String, AmbBoard>{};
  final ambSetups = <String, AmbSetup>{};
  final ambJobs = <String, AmbJob>{};
  String? ambOpen;

  /// A blood centre's bags and cross-match requests (BB1, `blood_stock` …).
  final BloodBankService bloodbank;

  /// The centre's reads, each kept until the next lands; the request open.
  final bbStocks = <String, BloodStock>{};
  final bbBoards = <String, XmBoard>{};
  String? bbOpen;

  /// An equipment rental shop's items and rentals (E1, `equipment_board` …).
  final EquipmentService equipment;

  /// The shop's reads, each kept until the next lands; the rental open.
  final eqBoards = <String, EqBoard>{};
  String? eqOpen;

  /// The lab's reads, each kept until the next lands; the order open (L3, L4, L6).
  final labOrders = <String, LabOrgOrders>{};
  final labPages = <String, LabOrgOrder>{};
  final labTests = <String, List<LabTest>>{};
  final labQc = <String, List<QcTest>>{};
  final labCriticals = <String, List<LabCritical>>{};
  String? labOrder;
  String? labCritical;

  /// The order open (Q4, Q5), and each read kept until the next lands.
  String? order;
  final orgOrders = <String, OrgOrders>{};
  final orderPages = <String, OrgOrder>{};

  /// The shop's stock and money as last read (Q6, EXPIRY, PAI4, Q7), and the medicine open on Q6-med (its key).
  final stockViews = <String, StockView>{};
  final money = <String, MoneyView>{};
  String? stockOpen;

  /// The business open; null until one is picked (the first of [orgs]).
  String? org;

  List<Org>? orgs;
  final homes = <String, OrgHome>{};
  final teams = <String, Team>{};
  final licences = <String, ({bool paused, List<Licence> licences})>{};

  OrgHome? get home => org == null ? null : homes[org];

  void clear() {
    org = null;
    orgs = null;
    homes.clear();
    teams.clear();
    licences.clear();
    order = null;
    orgOrders.clear();
    orderPages.clear();
    stockViews.clear();
    money.clear();
    stockOpen = null;
    labOrders.clear();
    labPages.clear();
    labTests.clear();
    labQc.clear();
    labCriticals.clear();
    labOrder = null;
    labCritical = null;
    scanDays.clear();
    scanSetups.clear();
    scanPages.clear();
    scanForms.clear();
    scanOpen = null;
    scanDay = null;
    careDays.clear();
    careSetups.clear();
    careVisits.clear();
    careOpen = null;
    careDay = null;
    ambBoards.clear();
    ambSetups.clear();
    ambJobs.clear();
    ambOpen = null;
    bbStocks.clear();
    bbBoards.clear();
    bbOpen = null;
    eqBoards.clear();
    eqOpen = null;
  }
}

/// The pad as this phone holds it: the token open, the prescription as last read (cache-first), the line being
/// written, and what the doctor writes often. Every line and dose in it is the doctor's own.
class LivePad extends ChangeNotifier {
  LivePad({required this._service, required this.today, this.onChanged});

  /// Something on the pad changed on another screen (a line saved, the rest saved, a template used).
  void changed() => notifyListeners();

  final PadService Function() _service;

  /// `visit_brief`, `pad_*`, templates, `my_prescriptions`, `my_words`.
  late final PadService service = _service();

  /// Today's tokens, for the pad's home and finding a patient.
  final Future<MyDay> Function() today;

  /// A prescription was signed (Today and Care read again).
  final VoidCallback? onChanged;

  /// The token whose pad is open.
  String? visitId;

  /// Its prescription as last read; kept when the next read can't reach the server.
  Prescription? rx;

  /// The line being changed (P18 for an existing line), null for a new one.
  RxItem? editing;

  /// A name chosen before the dose (a chip on P17, or dictated), so P18 opens on it.
  String? name;

  /// A medicine the doctor kept despite the stated allergy (P19), for this line only.
  String? keptAllergy;

  /// A signed prescription opened from history or find a patient (P21 read-only), not the one being written.
  String? signedVisit;

  DoctorWords? words;
  List<RxTemplate>? templates;
  List<RxHistoryRow>? history;
  MyDay? day;

  /// Opens [id]'s pad: a different token forgets the last one's prescription and the line in progress.
  void open(String id) {
    if (visitId != id) rx = null;
    visitId = id;
    editing = null;
    name = null;
    keptAllergy = null;
  }

  void clear() {
    visitId = null;
    rx = null;
    editing = null;
    name = null;
    keptAllergy = null;
    signedVisit = null;
    words = null;
    templates = null;
    history = null;
    day = null;
  }
}

/// Where a teen's ask for a parent's okay stands (G11), as the server keeps it.
enum LiveParentState { none, waiting, okayed, notThisTime, ranOut, notNeeded }

class LiveParent {
  const LiveParent(this.state, {this.number = ''});
  final LiveParentState state;

  /// The number they asked, as the phone writes it ("98240 11223"); empty before they ask.
  final String number;
}

/// The real app around the drawn screens.
class LiveWorld extends InheritedWidget {
  const LiveWorld({
    super.key,
    required this.me,
    required this.setup,
    required this.save,
    required this.go,
    this.parentNow,
    this.agent,
    this.yourDay,
    this.openLoop,
    this.book,
    this.meds,
    this.records,
    this.fam,
    this.her,
    this.orders,
    this.labs,
    this.scans,
    this.homeCare,
    this.ambulance,
    this.equipment,
    this.abroad,
    this.stays,
    this.opd,
    this.followups,
    this.anon,
    this.shorts,
    this.pro,
    this.net,
    this.you,
    this.trust,
    this.hello,
    this.offline,
    this.helloSeen,
    required super.child,
  });

  final LiveMe me;
  final LiveSetup setup;

  /// Keeps one thing for real: null when kept, else what to tell the person.
  final Future<String?> Function(LiveSave what) save;

  /// Opens [id] the real app's way; false lets the screen's own route open it.
  final bool Function(BuildContext context, String id) go;

  /// G11: where a parent's okay stands on the server; null when it can't be reached (the screen keeps what it shows).
  final Future<LiveParent?> Function()? parentNow;

  /// What the agent knows of this person's world, from their account (deep 19). Empty until something real is there:
  /// Today never fills a brief with anything they didn't do or get.
  final AgentWorld? agent;

  AgentWorld get world => agent ?? AgentWorld(const []);

  /// Your own wake and sleep, minutes from midnight, once you've set your day (MD17); null before.
  final ({int wake, int sleep})? yourDay;

  /// Whether India's [now] is your own night (NIGHT-01): Today then shows only what matters tonight.
  bool nightAt(DateTime now) => switch (yourDay) {
    final d? => Brief.asleep(now, wake: d.wake, sleep: d.sleep),
    _ => false,
  };

  /// Opens a loop's next step where the real app keeps it (a visit's live place, the doctor to book again); false lets
  /// the screen open the plan ID the loop names.
  final bool Function(BuildContext context, Loop loop)? openLoop;

  /// Booking on the live service (F3 → F8); null in the atlas, which keeps the sample places.
  final LiveBook? book;

  /// Medicines on the live service (MD1 →); null in the atlas, which keeps the sample medicines.
  final LiveMeds? meds;

  /// Your records on the live service (R1 →); null in the atlas, which keeps the sample records.
  final LiveRecords? records;

  /// Fam on the live service (FAMHOME →); null in the atlas, which keeps the sample fam.
  final LiveFam? fam;

  /// Her space on the live service (H2 →); null in the atlas, which keeps the sample rhythm.
  final LiveHer? her;

  /// Medicines from a pharmacy on the live service (V15, M4, PICKUP); null in the atlas, which keeps a sample order.
  final LiveOrders? orders;

  /// Tests from a lab on the live service (M6 … R17); null in the atlas, which keeps a sample order.
  final LiveLabs? labs;

  /// Scans on the live service (SCAN, SCAN-mine); null in the atlas, which keeps a sample scan.
  final LiveScans? scans;

  /// Home care: asking an agency for a visit, and the visit as it moves (HCARE, HCARE-mine).
  final LiveHomeCare? homeCare;

  /// An ambulance from SOS, never instead of 112 or 108 (AMB, AMB-mine).
  final LiveAmbulance? ambulance;

  /// Renting equipment from one shop, and the rental as it moves (EQUIP, EQUIP-mine).
  final LiveEquipment? equipment;

  /// Care in India from abroad: the person's case (AB0 …), the case manager's desk (TS16) and a hospital's (OS27).
  final LiveAbroad? abroad;

  /// A hospital stay linked with the patient's yes (Y7-join, Y7, Y8a, Y8b, HOME, Y7-form, Y7-referral).
  final LiveStays? stays;

  /// OPD tokens from a hospital's desk this account follows (G19, `opd`).
  final LiveOpd? opd;

  /// Letters from your doctors (R14) and the doctors who looked (R8).
  final LiveFollowups? followups;

  /// Asking a doctor anonymously (ANON, ANSWER, DOC, H7) and, for a doctor, Studio's questions (P6, P7).
  final LiveAnon? anon;

  /// Discover's shorts, a doctor's own and the team's review.
  final LiveShorts? shorts;

  /// Pro on the live services (P2 →); null in the atlas, which keeps Dr Anjali Mehta's sample day.
  final LivePro? pro;

  /// The network (doctors and partners) and referrals (both sides); null in the atlas, whose screens bring a sample.
  final LiveNet? net;

  /// Profile on the account (PF1 →): your rules, notifications, the assistant and what it remembers, your card on this
  /// phone, the look, download, delete and sign out; null in the atlas, which keeps the sample person.
  final LiveYou? you;

  /// The trust and safety console on the live server (TS10 …, for the team the server knows) and a person's own
  /// grievances and hold (PS7, X16); null in the atlas, whose console keeps the sample team.
  final LiveTrust? trust;

  /// A line Today says once, as it opens (GI-33: "You already had an account, so we signed you in."); null for none.
  final String? hello;

  /// What Today says when the account can't be reached and it shows what's on the phone (GI-11); null when reached.
  final String? offline;

  /// Today has said [hello]; it isn't said again.
  final VoidCallback? helloSeen;

  static LiveWorld? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LiveWorld>();

  /// For taps and callbacks: no rebuild dependency.
  static LiveWorld? read(BuildContext context) => context.getInheritedWidgetOfExactType<LiveWorld>();

  @override
  bool updateShouldNotify(LiveWorld old) =>
      me != old.me || setup != old.setup || agent != old.agent || hello != old.hello || offline != old.offline;
}

/// Care in India from abroad as this phone holds it (`my_abroad`, `cm_cases`, `desk_abroad` …), each read kept until the
/// next lands; what a screen opens (a quote, a case for the case manager, a request at the desk).
class LiveAbroad {
  LiveAbroad(this._service, {DocPicker? picker, this.sampleFees = false}) : picker = picker ?? const DevicePicker();

  /// Maya's case in memory at [stage] (none when [empty]), living in [home]; the hospitals and fees are samples.
  factory LiveAbroad.sample({
    AbStage stage = AbStage.quotes,
    bool empty = false,
    String? home = 'US',
    bool manager = false,
    bool openFirst = false,
    bool deskFirst = false,
  }) {
    final s = empty
        ? (MemoryAbroadService(home: home, fees: (fee: 2500000, share: 0.08))
            ..managers.add((id: 'cm-ritika', name: 'Ritika')))
        : MemoryAbroadService.sample(stage: stage);
    if (empty) s.home = home;
    if (manager) s.asManager = 'cm-ritika';
    final l = LiveAbroad(() => s, sampleFees: true);
    if (openFirst || deskFirst) {
      // the first hospital's quote, or its request at the desk, as Maya's case has them
      unawaited(
        s.mine().then((r) {
          final first = r.value?.kase?.requests.firstOrNull;
          if (openFirst) l.quoteOpen = first?.current?.id;
          if (deskFirst) l.deskOpen = first?.id;
        }),
      );
    }
    return l;
  }

  final AbroadService Function() _service;
  AbroadService get service => _service();
  final DocPicker picker;

  /// Marks the atlas's numbers as samples (never in the real app).
  final bool sampleFees;

  /// The last read of `my_abroad`, and of the hospitals for the case.
  AbHome? kept;
  List<AbHospital>? hospitals;

  /// The quote a screen shows.
  String? quoteOpen;

  /// The case manager's board and the case open.
  CmBoard? board;
  String? cmOpen;
  AbCase? cmKept;

  /// The hospital's desk and the request open there.
  DeskAbroad? desk;
  String? deskOpen;
  DeskRequest? deskKept;

  void clear() {
    kept = null;
    hospitals = null;
    quoteOpen = null;
    board = null;
    cmOpen = null;
    cmKept = null;
    desk = null;
    deskOpen = null;
    deskKept = null;
  }
}

/// Profile on the account (PF1 →). The account's own answers (`YouService`, `CompanionService`) and what this phone
/// keeps (the card, the look, the assistant switch); the last good read is kept, shown at once the next time.
class LiveYou {
  LiveYou({
    required this._you,
    required this._companion,
    required this.card,
    required this.share,
    required this.signOut,
    required this.assistantOff,
    required this.setAssistantOff,
    required this.look,
    required this.setLook,
    required this.reduceMotion,
    required this.setReduceMotion,
    required this.reviewer,
    this.changed,
  });

  /// A step was undone on the server (DID): Today and the reminders read again.
  final VoidCallback? changed;

  final YouService Function() _you;
  final CompanionService Function() _companion;
  YouService get service => _you();
  CompanionService get companion => _companion();

  /// The medical ID as kept on this phone (it works without the network); null when there's none.
  final EmergencyCard? Function() card;

  /// Offers a file to the phone's share sheet (Download it all); false when it couldn't.
  final Future<bool> Function(String name, List<int> bytes) share;

  /// Signs out on this phone (GI-50); [forget] also forgets the remembered account (GI-52). Then Welcome back.
  final Future<void> Function(BuildContext context, {bool forget}) signOut;

  final bool Function() assistantOff;
  final Future<void> Function(bool off) setAssistantOff;

  /// 'day', 'night' or 'auto'.
  final String Function() look;
  final Future<void> Function(String look) setLook;
  final bool Function() reduceMotion;
  final Future<void> Function(bool on) setReduceMotion;

  /// Whether this person reviews partners for ApneDoctors (the server decides, PR6); false when it can't be asked.
  final Future<bool> Function() reviewer;

  /// The last good reads, shown at once the next time (cache-first); gone with the session.
  YouData? kept;
  CompanionView? companionKept;

  /// Your plan's assistant and its limits, as last read.
  AiUse? aiUseKept;

  /// The agent's log (DID) and the desk's reads (WORK), as last read.
  List<AiStep>? didKept;
  WorkReads workKept = const WorkReads();

  /// The care threads (CT) as last worked out, and the one open (CT-one).
  List<CareThread>? threadsKept;
  String? threadOpen;
}

/// The trust and safety console on the live server, and a person's own grievances and hold. The services are made
/// once (the console keeps why it was refused); the last good read of the team's world is kept, shown at once.
class LiveTrust {
  LiveTrust({required this._trust, required this._review, required this._grievances, required this.open});

  final TrustService Function() _trust;
  final ReviewService Function() _review;
  final GrievanceService Function() _grievances;
  late final TrustService service = _trust();
  late final ReviewService review = _review();
  late final GrievanceService grievances = _grievances();

  /// Opens a link on this phone (a document for one minute); false when it couldn't.
  final Future<bool> Function(Uri uri) open;

  /// The last good read of the team's world, and the application open on TS2-one.
  TrustWorld? kept;
  String? application;
}

/// India's wall clock at a moment, read with .hour and .day (UTC-flagged, so nothing shifts it): how Today and the agent
/// see the real person's day, wherever the phone thinks it is.
DateTime indiaTime(DateTime t) => t.toUtc().add(const Duration(hours: 5, minutes: 30));

/// "Tuesday, 16 December", the way Today writes the date.
String dayLine(DateTime d) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
}
