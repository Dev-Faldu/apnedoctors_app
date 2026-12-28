// The real app around the drawn screens (memory: SHIP FAST, IN THE NEW SCREENS). The Porcelain screens in
// `lib/screens/` are the product; this host gives them the real person (`LiveMe`, from what About you saved and the
// account) and keeps each answer for real: on this phone (`LaunchStore.setupDraft`) and on the server through the
// services that already exist (the card, the space step, your day, the assistant's settings, notifications, a parent's
// okay). Screens decide nothing about the network; they ask `LiveWorld.save` and say what it answers.
//
// The plan's order after your rules (deep 01): G8 your health → G9 medicines → who to call → MD17 your day → G13 ABHA →
// HT → G15 your apps → AP your assistant → G16 notifications → EN entering → G17 Today the first time → TODAY.
import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../agent/agent.dart' show Loop, LoopKind;
import '../core/backend/backend.dart' show signedInProvider;
import '../core/backend/kept_reads.dart';
import '../features/about_you/basics.dart';
import '../features/account/account.dart';
import '../features/book/book.dart' show Visit, bookServiceProvider, istDay, locationSourceProvider, visitsFrom;
import '../features/card/card.dart';
import '../features/companion/agent.dart' show AgentLink;
import '../features/companion/companion.dart';
import '../features/companion/sos_sheet.dart';
import '../features/companion/work.dart' show WorkReads;
import '../features/consent/consent_screen.dart' show ConsentArrival;
import '../features/launch/launch_store.dart';
import '../features/meds/meds.dart' show DoseStatus, MedCopy, MedDay, MedsView, medsServiceProvider, medsViewFrom;
import '../features/notify/notify.dart';
import '../features/pad/rx.dart' show Prescription, RunningPlan, planServiceProvider, plansFrom, prescriptionFrom;
import '../core/pdf/share_pdf.dart' show pdfSharerProvider;
import '../features/pad/plan_screens.dart' show textSharerProvider;
import '../features/parent/parent.dart';
import '../features/trust/trust.dart' show SupabaseGrievanceService, SupabaseTrustService;
import '../features/pad/rx.dart' show padServiceProvider;
import '../features/network/network.dart' show networkServiceProvider;
import '../features/pro/doctor.dart' show doctorServiceProvider;
import '../features/pro/insights.dart' show insightsServiceProvider;
import '../features/pro/assistant.dart' show proAssistantServiceProvider;
import '../features/pro/machines.dart' show machinesServiceProvider;
import '../features/partners/ambulance.dart' show ambulanceServiceProvider;
import '../features/partners/bloodbank.dart' show bloodBankServiceProvider;
import '../core/backend/backend.dart' show supabaseProvider;
import '../features/apnedoctors_os/apnedoctors_os_live.dart' show SupabaseApneDoctorsOsService;
import '../features/partners/equipment.dart' show equipmentServiceProvider;
import '../features/stay/stay.dart' show stayServiceProvider;
import '../features/pro/followups.dart' show followupsServiceProvider;
import '../features/pro/tools.dart' show toolsServiceProvider;
import '../features/abroad/abroad.dart' show abroadServiceProvider;
import '../features/anon/anon.dart' show anonServiceProvider;
import '../features/discover/shorts.dart' show shortsServiceProvider;
import '../features/discover/video.dart' show PhoneShortCamera;
import '../features/opd/opd.dart' show opdServiceProvider;
import '../features/partners/homecare.dart' show homeCareServiceProvider;
import '../features/partners/imaging.dart' show imagingServiceProvider;
import '../features/partners/lab.dart' show labServiceProvider;
import '../features/partners/orders.dart' show ordersServiceProvider;
import '../features/partners/partners.dart' show partnersServiceProvider;
import '../features/pro/patients.dart' show patientsServiceProvider;
import '../features/pro/practice.dart' show practiceServiceProvider;
import '../features/pro/pro.dart' show ProKind, docPickerProvider, proServiceProvider;
import '../features/fam/fam.dart' show famServiceProvider;
import '../features/her/her.dart' show herServiceProvider;
import '../features/her/her_deep.dart' show herDeepServiceProvider;
import '../features/records/records.dart' show recordsServiceProvider;
import '../features/reminders/reminders.dart' show reminderSyncProvider;
import '../features/space/space.dart';
import '../features/today/ask_sheet.dart';
import '../features/today/today.dart' show TodayCopy;
import '../features/review/review.dart' show reviewServiceProvider;
import '../features/you/you.dart' show fileSharerProvider, youServiceProvider;
import '../screens/atlas.dart' show appLook, appReduceMotion;
import '../screens/kit.dart';
import '../shared/indian_phone.dart';
import 'account_flow.dart' show signOutHere, takeAccount;
import 'app.dart' show Routes;
import 'live_agent.dart';

/// Home is the Porcelain TODAY. The older Today stays only for the older screens' own tests, which reach those screens
/// (still shipped behind TODAY's links) through it; they set this to false.
final porcelainHomeProvider = Provider<bool>((ref) => true);

/// The screens of setup after your rules, in the plan's order. Each opens on top of the last, so Back walks them.
const liveSetupChain = ['G8', 'G9', 'G9-read', 'G9-call', 'MD17', 'G13', 'HT', 'G15', 'AP', 'G16'];

/// Where the plan's IDs live in the real app while their Porcelain screen isn't on the account yet: the working screen
/// that does the same job for real. Anything not here and not drawn live opens "switches on soon", never a sample.
const liveRealRoutes = {
  'YOU': '/s/PF1',
  'R11': '/s/PF3',
  // the reminders this phone has set, and reviewing partners (reviewers only), on their working screens
  'REMINDERS': Routes.reminders,
  'REVIEW': Routes.review,
  // the automations that tell you things, on the companion's screens
  'AI5': Routes.ai,
  'ID': Routes.cardView,
  'HIS': Routes.spaceHome,
  // a doctor's practice, fee and hours, on the live practice service until Porcelain's SCHED-hours replaces it
  'S2': Routes.practice,
  'SCHED': Routes.practice,
  'SCHED-hours': Routes.practice,
  // the prescription pad's home, templates and every prescription signed
  'PADHOME': Routes.padHome,
};

/// Pro, drawn and on the live services (founder, 2026-12-23): a doctor's application (P3 the registration, S1 the
/// specialty, P3c the papers, P3d the selfie and sending it, P4 and P4b where it stands) and their day (P5, from
/// `my_day`). Each token's brief and pad open the live pad (`PBRIEF`, `P12`); the rest of Pro says it switches on soon.
const livePro = ['P3', 'S1', 'P3c', 'P3d', 'P4', 'P4b', 'P5', 'PLIST'];

/// The pad (P12–P25) on the live pad service. P14 (the patient's QR) and P16a (dictation) wait for the camera's
/// handshake and a private transcriber, so they say "switches on soon".
/// The doctor's account in Porcelain on the live services (P11a says money switches on soon; P11b–d and PRONOTE stay
/// soon until payments and push exist).
const liveAccount = ['PROSET', 'P10a', 'P10b', 'L13', 'PROPLAN', 'P11a'];

/// The doctor's assistant on the phone and its log; CDS1 shows its rules and says it switches on soon (PAI2 and PAI3
/// stay soon until patients' messages and automations exist).
const liveAssistant = ['PAI1', 'PAILOG', 'CDS1', 'AIPLAN'];

/// Studio (deep 13): P6 the anonymous questions and P7 the answer; P8a–P8c record a short on this phone, its captions
/// checked, sent to the team or out; P8-mine her shorts. Live (P9a–P9c) opens "switches on soon".
const liveStudio = ['P6', 'P7', 'P8a', 'P8b', 'P8c', 'P8-mine'];

/// S3 her tools, from the server's table per specialty and her own choices, and the specialty tools that run on the
/// live server (deep 12); the others say they switch on soon.
const liveTools = ['S3', 'S7', 'S8', 'S9'];
const liveMachines = ['MC1', 'MC2', 'MC3'];

/// The Partners app's core (deep 14) on `20261224130000_partners`: what you run, your licences (then P3c, P3d and P4,
/// shared with Pro), the team and joining it, the homes, licences with their dates, and your businesses.
const livePartners = ['PT1', 'PT2', 'PT3', 'PT3-join', 'Q1', 'L1', 'PTODAY', 'Q2', 'B1'];

const livePad = ['P12', 'P13', 'P15', 'P16b', 'P17', 'P18', 'P19', 'P20', 'P21', 'P22', 'P23', 'P24', 'P25'];

/// The network and referrals (deep 20): Pro's NET screens and the patient's REFYES and REF, on the live network.
const liveNet = [
  'NET1',
  'NET2',
  'NET2-thread',
  'NET3',
  'NET3-group',
  'NET3-thread',
  'NET5',
  'NET6',
  'NET6-in',
  'NET6-out',
  'REFYES',
  'REF',
];

/// Booking a token, drawn and on the live booking service (F3 → F8). The map (F1) waits for a map service, so it opens
/// the same places as a list.
const liveBooking = ['F3', 'F1-list', 'F2', 'F5', 'F6', 'F7', 'F8'];

/// A place's code from its desk or poster, read by the server (`place_lookup`): V4 finds the place and opens its live
/// page (F2), which is what the hospital landing shows; G18 opens V4 until posters carry a signed link.
const liveCode = ['V4', 'G18'];

/// Location (LP), asked before the phone's own ask when places are sorted by nearest; where you are is never sent. An
/// area typed instead filters places by their own city and PIN code.
const liveWhere = ['LP'];

/// Home and Ask on the account: T3 the inbox as threads, T4 one search (Today's search pill), W6 simple home (from
/// PF5); BAR is Today's own bar.
const liveHome = ['T3', 'T4', 'W6', 'BAR'];

/// The visit day and Care, drawn and on the live booking and plan services: your place live (V6, with its check-in,
/// your turn, the room and the plan arriving), moving a token, your plan, the next morning's question, and Care.
const liveVisit = ['V6', 'MOVE', 'V13', 'V21', 'CARE'];

/// Medicines, drawn and on the live medicines service: your day (MD1, with Taken, Later and a missed one in place),
/// from the doctor, one medicine, adding one in your doctor's words, stock, large type, two weeks and course done.
const liveMeds = ['MD1', 'MD4', 'MD5', 'MD6-words', 'MD7', 'MD8', 'MD8-set', 'MD9', 'MD10', 'MD13', 'MD15', 'MD16'];

/// Your records, drawn and on the live services: the thread (your visits from booking; papers, vaccines and readings
/// from the records service, or "switches on soon" while it isn't on), one visit, search the way you remember it, add a
/// paper as printed, a paper as printed, vaccines, your health ID from your card, readings, one test over the years.
const liveRecords = ['R1', 'X9', 'R2', 'R3', 'R4', 'R4-read', 'REPORT-self', 'R5', 'R9', 'M9', 'R12'];

/// Fam, drawn and on the live fam service, booking and medicines: your fam ranked by what needs you (FAMHOME), someone
/// who shares with you or someone you manage (MEMBER), add with a code (ADDFAM, ADDFAM-code), join with a code or change
/// what someone sees of you (INVITE), their papers as printed (FAMREC, FAMREP), stop looking out for them (Y5c).
const liveFam = ['FAMHOME', 'MEMBER', 'ADDFAM', 'ADDFAM-code', 'INVITE', 'FAMREC', 'FAMREP', 'Y5c', 'WEEKLY'];

/// Her space, drawn and on the live her-space service, kept private in her account (founder, 2026-12-22): turn it on
/// (H2, or why it doesn't open yet), her rhythm (H1), log today, her first period, tell someone, worth a doctor's look,
/// where she is, fertile days, after the birth, gentle days after a loss, her changes and the page for her doctor, yours
/// only yours, her safe circle; asking anonymously (H7) and the plain-box kit (H15) say they switch on soon.
const liveHer = [
  'H2',
  'H1',
  'H3',
  'H4',
  'H5',
  'H6',
  'H7',
  'H8',
  'H9',
  'H10',
  'H11',
  'H12',
  'H12-sum',
  'H13',
  'H14',
  'H15',
];

/// Plan screens that are real on the account as drawn (they show only what the person gave, or nothing).
const liveDrawn = {
  'G11',
  'EN',
  'G17',
  'TODAY',
  'NIGHT',
  ...liveSetupChain,
  ...liveBooking,
  ...liveCode,
  ...liveWhere,
  ...liveHome,
  ...liveReady,
  ...liveMessages,
  ...liveVisit,
  ...liveMeds,
  ...liveRecords,
  ...liveFam,
  ...liveHer,
  ...livePro,
  ...livePad,
  ...liveAccount,
  ...liveAssistant,
  ...liveStudio,
  ...liveTools,
  ...liveMachines,
  ...livePartners,
  ...liveOrders,
  ...liveLabs,
  ...liveImaging,
  ...liveHomeCare,
  ...liveAmbulance,
  ...liveBlood,
  ...liveEquipment,
  ...liveAbroad,
  ...liveStay,
  ...liveOpd,
  ...liveFollowups,
  ...liveAnon,
  ...liveShortsPatient,
  ...liveOs,
  ...liveVisitStates,
  ...liveElsewhere,
  ...liveSystem,
  ...liveAsk,
  ...liveTrust,
  ...liveYou,
  ...liveNet,
  ...liveDesk,
};

/// What the agent did (DID), its desk (WORK) and care threads (CT), on `my_ai_log`, `my_care_threads` and the
/// account's own reads.
const liveDesk = ['DID', 'WORK', 'CT', 'CT-one'];

/// Medicines from a pharmacy (V15, M4, PICKUP) and the pharmacy's side (Q3–Q5), on `20261224140000_pharmacy_orders`.
const liveOrders = ['V15', 'M4', 'PICKUP', 'Q3', 'Q4', 'Q5', 'Q5-register', 'Q6', 'Q6-med', 'EXPIRY', 'PAI4', 'Q7'];

/// Tests from a lab (M6 … R17) and the lab's side (L1–L6, COLROUTE, QFLAG, CHAIN), on `20261224170000_lab_orders`.
const liveLabs = [
  'M6', 'M6-slot', 'M7', 'DOOR', 'DOOR-no', 'JOURNEY', 'JOURNEY-redo', 'REPORT', 'R16', 'R17', // the patient's side
  'L2', 'L1-order', 'L2-visit', 'COLROUTE', 'L3', 'L4', 'QFLAG', 'L5', 'CHAIN', 'L6', 'L6-one', 'L1-tests', // the lab's
  'INBOX', 'INBOX-report', 'INBOX-msg', // the doctor's: critical values first, reports waiting for her note
];

/// Care at home (HCARE, HCARE-mine) and the agency's side (HC1, HC2), on `20261224190000_home_care`.
const liveHomeCare = ['HCARE', 'HCARE-mine', 'HC1', 'HC-visit', 'HC2', 'HC2-one', 'HC-setup'];

/// An ambulance from SOS (AMB, AMB-mine) and the service's side (A1, A2, A2-one, A-setup).
const liveAmbulance = ['AMB', 'AMB-mine', 'A1', 'A2', 'A2-one', 'A-setup'];

/// Blood banks: the centre's shelf and cross-match requests (BB1, BB1-req, BB1-one) and the doctor's (XM1, XM-new,
/// XM-one), on `20261224210000_blood_bank`.
const liveBlood = ['BB1', 'BB1-req', 'BB1-one', 'XM1', 'XM-new', 'XM-one'];

/// ApneDoctors OS on the phone, on `20261225090000_hospital_os`: every screen opens for a hospital's team on the live
/// server, as their own role; parts with no server part yet say they switch on soon.
const liveOs = [
  'OS1', 'OS-all', 'OS-ask', 'OS2', 'OS3', 'OS4', 'OS5', 'OS6', 'OS6-handover', 'OS7', 'OS8', 'OS9', 'OS10', //
  'OS11', 'OS12', 'OS13', 'OS14', 'OS15', 'OS16', 'OS17', 'OS18', 'OS19', 'OS20', 'OS21', 'OS22', 'OS23', //
  'OS24', 'OS25', 'OS26', 'B2',
];

/// The visit day's states, each a state of the one live visit page (V6): opening one opens the token as it stands.
const liveVisitStates = [
  'V3', 'X4', 'V5', 'V10', 'V11', 'V12', 'X6', 'V20', 'DESK', 'F12', 'SUM', 'V18b', 'V16', 'X5', 'X7', //
];

/// READY, the next visit's pack: questions saved for the doctor's brief, the doses and readings to bring.
const liveReady = ['READY'];

/// MSG, messages with your doctor: the doctors who have seen you, and one conversation.
const liveMessages = ['MSG', 'MSG-one'];

/// Plan IDs whose job a live screen already does, opened there (`_go`): Taken, Later, someone's day and a missed one on
/// your day (MD1); the plan's medicines in your day (V14 → MD1); a past visit on the thread (THREAD → R1); today's five and you're caught up (T1, DONE → Discover, which says so when there's nothing new); an old paper of someone you manage (FAMSCAN → R4); book again and a
/// referral (F11, V19 → Care); a dose of someone you manage still open (MISSED → fam).
const liveElsewhere = [
  ...['MD2', 'MD3', 'MD11', 'MD12', 'V14', 'THREAD', 'T1', 'DONE', 'FAMSCAN', 'F11', 'V19', 'MISSED'],
];

/// System in the real app (p4_system_live.dart): signed out by the system (X12, from the launch gate), an update
/// that's needed (X13) and a pause for planned work (X14) from the launch check (`app_requirements()`), a page that
/// didn't open (X15, the router's error page), and what works offline (OFF, from Today's offline line).
const liveSystem = ['X12', 'X13', 'X14', 'X15', 'OFF'];

/// The trust and safety console (deep 16), for the team the server knows: every page reads and acts on the team's own
/// functions and the review functions; a person not on the team is told so by the server.
const liveTrust = [
  'TS1',
  'TS10',
  'TS-all',
  'TS2',
  'TS2-one',
  'TS3',
  'TS4',
  'TS5',
  'NETMOD',
  'TS6',
  'TS7',
  'TS8',
  'TS9',
  'TS11',
  'TS12',
  'TS13',
  'TS14',
  'TS15',
  'CDSREV',
];

/// Ask, Do it for me and the yes before it act on the working Ask sheet (`_askIds`; still the older look until it's
/// redrawn): the step it plans waits for a yes, then runs with Undo.
const liveAsk = ['AI2', 'AI3', 'AI4', 'APPROVE'];

/// Profile on the account (PF1 →), SOS on your own card, Plans as they stand (Free; paying switches on soon), and
/// Discover (it fills as verified doctors post).
const liveYou = [
  'PF1', 'PF1b', 'PF2', 'PF3', 'PF4', 'PF5', 'PF6', 'REMEMBER', 'HOWAI', 'PF7', 'PF8', 'PS2', 'PS7', 'PS8', //
  'SOS1', 'SOS1-calling', 'SOS2', 'SOS5', 'SOS6', 'SOS8', 'PL1', 'PL2', 'PL5', 'DISCOVER',
];

/// Renting equipment (EQUIP, EQUIP-mine) and the shop's side (E1, E1-req, E1-one), on `20261224220000_equipment`.
const liveEquipment = ['EQUIP', 'EQUIP-mine', 'E1', 'E1-req', 'E1-one'];

/// Care in India from abroad (AB0 …), the case manager's desk (TS16) and a hospital's international desk (OS27), on
/// `20261227160000_abroad_care` and the trip (AB10, AB12–AB16) on `20261228120000_abroad_trip`. AB6 (video) and AB9
/// (payments) stay drawn and say soon.
const liveAbroad = [
  'AB0', 'AB1', 'AB1-none', 'AB1-new', 'AB2', 'AB3', 'AB4', 'AB4-send', 'AB5', 'AB7', 'AB7-asked', 'AB7-one', 'AB8', //
  'AB10', 'AB10-new', 'AB11', 'AB12', 'AB12-landed', 'AB13', 'AB14', 'AB14-none', 'AB15', 'AB15-none', 'AB16', //
  'OS27', 'OS27-one', 'OS27-quote', 'OS27-plan', 'OS27-pass', 'OS27-trip', 'TS16', 'TS16-one', 'TS16-trip',
];

/// A hospital stay linked with the patient's yes (Y7 …, HOME), on `20261225130000_hospital_stay`.
const liveStay = ['Y7', 'Y7-join', 'Y7-form', 'Y7-referral', 'Y7-bill', 'Y7-looked', 'Y7-shares', 'Y8a', 'Y8b', 'HOME'];

/// An OPD token from a hospital's desk, followed with the slip's code (G19, G19-yours), on
/// `20261225140000_hospital_opd`; the drawn G19 states (tomorrow, without a number, on another phone) open G19 itself.
const liveOpd = ['G19', 'G19-yours', 'G19-tomorrow', 'G19-claim', 'G19-other'];

/// The doctor's follow-ups, letters and a patient's page (WATCH, LETTERS, PPAGE), and the patient's letters and who
/// looked (R14, R8), on `20261227090000_followups_letters`.
const liveFollowups = ['WATCH', 'LETTERS', 'PPAGE', 'R14', 'R8'];

/// Ask a doctor anonymously (ANON, ANSWER, DOC; H7 and Studio's P6, P7 are listed with their parts), on
/// `20261227100000_anon_questions`.
const liveAnon = ['ANON', 'ANSWER', 'DOC'];

/// Discover's shorts on the live `shorts` functions: a short playing, what you reported, who you follow.
const liveShortsPatient = ['SHORT', 'T7', 'T9'];

/// Scans (SCAN, SCAN-mine), the centre's side (I1–I3) and the doctor's (INBOX-scan), on `20261224180000_imaging`.
const liveImaging = [
  'SCAN',
  'SCAN-slot',
  'SCAN-mine',
  'I1',
  'I-booking',
  'I2',
  'I3',
  'I3-one',
  'I-setup',
  'INBOX-scan',
];

/// The Ask screens of the plan: in the real app they open the assistant, which answers for real (`ask`).
const _askIds = {'AI2', 'AI3', 'AI4', 'AI6', 'VOICE', 'CAMERA', 'TASK', 'APPROVE', 'T15'};

/// Where setup resumes when the app opens again, from the server's step and the screen this phone reached.
String liveResume(String? step, String? at) => switch (step) {
  'parent' => '/s/G11',
  'space' || 'health' => '/s/${const ['G9', 'G9-read', 'G9-call'].contains(at) ? at : 'G8'}',
  'notifications' => '/s/${const ['MD17', 'G13', 'HT', 'G15', 'AP', 'G16'].contains(at) ? at : 'MD17'}',
  'done' => '/s/${const ['EN', 'G17'].contains(at) ? at : 'TODAY'}',
  _ => '/',
};

class LiveHost extends ConsumerStatefulWidget {
  const LiveHost({super.key, required this.child, this.router});

  final Widget child;

  /// Watched so the person is read again after each move (About you saves their name on the way).
  final GoRouter? router;

  @override
  ConsumerState<LiveHost> createState() => _LiveHostState();
}

class _LiveHostState extends ConsumerState<LiveHost> with WidgetsBindingObserver {
  late final LaunchStore _store = ref.read(launchStoreProvider);
  late LiveSetup _setup = _load();
  String? _draftSeen;

  LiveSetup _load() {
    _draftSeen = _store.setupDraft;
    return LiveSetup.decode(_draftSeen)..addListener(_keep);
  }

  void _keep() {
    _draftSeen = _setup.encode();
    unawaited(_store.setSetupDraft(_draftSeen));
  }

  @override
  void initState() {
    super.initState();
    // how the app looks on this phone (PF5): auto (follows the phone) until they choose
    appLook.value = _lookOf(_store.look);
    appReduceMotion.value = _store.reduceMotion;
    widget.router?.routerDelegate.addListener(_moved);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readAgent();
      _keepReminders();
    });
  }

  /// The phone's reminders kept right when the app opens and whenever it comes back, as the older Today did
  /// (`ReminderKeeper`, RE-05): they're planned three days ahead, so without this someone who only opens the app
  /// would stop being reminded. Only once setup is done (notifications are asked for in setup).
  void _keepReminders() {
    if (_store.onboardingStep == 'done') unawaited(ref.read(reminderSyncProvider).sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _readAgent();
      _keepReminders();
    }
  }

  @override
  void didUpdateWidget(LiveHost old) {
    super.didUpdateWidget(old);
    if (old.router != widget.router) {
      old.router?.routerDelegate.removeListener(_moved);
      widget.router?.routerDelegate.addListener(_moved);
    }
  }

  @override
  void dispose() {
    widget.router?.routerDelegate.removeListener(_moved);
    WidgetsBinding.instance.removeObserver(this);
    _setup.removeListener(_keep);
    super.dispose();
  }

  /// After every move: the person may have changed (About you saved, signed out, another account).
  void _moved() {
    if (!mounted) return;
    // the router tells us mid-build: wait for the frame to finish
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _moved());
      return;
    }
    // signed out (the draft was cleared) or another phone's draft: read it again
    if (_store.setupDraft != _draftSeen) {
      _setup.removeListener(_keep);
      _setup = _load();
    }
    // signed out, or not set up yet: nothing of anyone's stays in the agent or a booking
    if (_store.onboardingStep != 'done' && _read != null) {
      _read = null;
      _readAt = null;
      _cache = null;
      _doseUndo.clear();
      _book.startOver();
    }
    // signed out (the choice of Pro goes with it): nothing of a doctor's day stays
    if (_store.proKind == null) {
      _pro.clear();
      _anon.clearDoctor();
    }
    if (_store.onboardingStep != 'done' && _store.proKind == null) _net.clear();
    if (_store.onboardingStep != 'done') {
      _book.following = null;
      _meds
        ..kept.clear()
        ..personId = null
        ..medKey = null
        ..prescriptionId = null
        ..done = null;
      _records.clear();
      _fam.clear();
      _her.clear();
      _orders.clear();
      _labs.clear();
      _scans.clear();
      _homeCare.clear();
      _ambulance.clear();
      _equipment.clear();
      _abroad.clear();
      _stays.clear();
      _followups.clear();
      _anon.clearMine();
      _shorts.clear();
      _opd.clear();
    }
    final path = widget.router?.routerDelegate.currentConfiguration.uri.path ?? '';
    if (path == '/s/TODAY' || path == '/s/NIGHT') _readAgent();
    setState(() {});
  }

  // ---- what the agent knows ----------------------------------------------------------------------------------------

  /// The agent's world from the account, and where its loops lead; null until the first read (Today waits as a
  /// skeleton), then kept and shown at once on every open (cache-first), read again quietly.
  LiveAgentRead? _read;
  DateTime? _readAt;
  bool _reading = false;

  /// A token was just taken: Today waits for the next read instead of showing the world without it.
  bool _stale = false;

  /// The last reads that came back, kept when the next can't reach the account.
  ({List<Visit> visits, MedsView? meds, List<(RunningPlan, Prescription?)> plans})? _cache;

  Future<void> _readAgent({bool force = false}) async {
    if (!mounted || _reading || _store.onboardingStep != 'done') return;
    final at = _readAt;
    if (!force && at != null && clock.now().difference(at) < const Duration(seconds: 30)) return;
    _reading = true;
    Future<T?> safe<T>(Future<T> Function() read) async {
      try {
        return await read();
      } catch (_) {
        return null;
      }
    }

    final visitsRead = safe(() => ref.read(bookServiceProvider).visits());
    final medsRead = safe(() => ref.read(medsServiceProvider).view());
    final plansRead = safe(() => ref.read(planServiceProvider).plans());
    final visits = await visitsRead, meds = await medsRead, running = await plansRead;
    final plans = <(RunningPlan, Prescription?)>[];
    for (final p in (running ?? const <RunningPlan>[]).take(5)) {
      plans.add((p, await safe<Prescription?>(() => ref.read(planServiceProvider).plan(p.visitId))));
    }
    _reading = false;
    if (!mounted || _store.onboardingStep != 'done') return;
    final kept = _cache;
    // what couldn't be read now comes from the last read: this run's, else the one kept on the phone (TODAY-02),
    // and Today says from when
    final phone = ref.read(keptReadsProvider);
    DateTime? asOf;
    void from(DateTime? at) {
      if (at != null && (asOf == null || at.isBefore(asOf!))) asOf = at;
    }

    T? fromPhone<T>(String key, T? Function(Object? raw) parse) {
      final k = phone?.get(key);
      if (k == null) return null;
      from(k.at);
      return parse(k.raw);
    }

    List<Visit>? keptVisits() {
      if (kept != null) from(_freshAt);
      return kept?.visits ?? fromPhone('my_visits', visitsFrom);
    }

    MedsView? keptMeds() {
      if (kept?.meds != null) from(_freshAt);
      return kept?.meds ?? fromPhone('my_medicines', (r) => medsViewFrom(r, istDay(clock.now())));
    }

    List<(RunningPlan, Prescription?)>? keptPlans() {
      if (kept != null) {
        from(_freshAt);
        return kept.plans;
      }
      final running = fromPhone('my_plans', plansFrom);
      return [
        for (final p in (running ?? const <RunningPlan>[]).take(5))
          (p, fromPhone('visit_plan:${p.visitId}', prescriptionFrom)),
      ];
    }

    final now = (
      visits: visits ?? keptVisits() ?? const <Visit>[],
      meds: meds ?? keptMeds(),
      plans: running != null ? plans : (keptPlans() ?? const <(RunningPlan, Prescription?)>[]),
    );
    _cache = now;
    final fresh = visits != null && meds != null && running != null;
    setState(() {
      _read = liveAgentFrom(now: clock.now(), first: _me().first, visits: now.visits, meds: now.meds, plans: now.plans);
      _readAt = clock.now();
      if (fresh) _freshAt = clock.now();
      _asOf = fresh ? null : asOf;
      _stale = false;
    });
  }

  /// When the last read that fully came back was (this run).
  DateTime? _freshAt;

  /// Today shows an older read than now: from when (TODAY-02); null when what it shows was just read.
  DateTime? _asOf;

  /// Doses marked from Today, by card, for Undo.
  final _doseUndo = <String, List<String>>{};

  Future<String?> _markDose(String loop, DoseStatus status, {DateTime? at}) async {
    final d = _read?.doses[loop];
    if (d == null) return 'This one changed. Open your medicines to mark it.';
    final meds = ref.read(medsServiceProvider);
    final kept = <String>[];
    for (final key in d.keys) {
      final r = await meds.log(key, d.day, d.slot, status, at: at);
      final dose = r.dose;
      if (dose == null) {
        for (final id in kept) {
          await meds.undo(id);
        }
        return MedCopy.refused(r.word ?? 'failed');
      }
      kept.add(dose.id);
    }
    _doseUndo[loop] = kept;
    unawaited(ref.read(reminderSyncProvider).sync());
    unawaited(_readAgent(force: true));
    return null;
  }

  Future<String?> _undoDose(String loop) async {
    final ids = _doseUndo.remove(loop) ?? const <String>[];
    final meds = ref.read(medsServiceProvider);
    for (final id in ids) {
      final wrong = await meds.undo(id);
      if (wrong != null) return MedCopy.refused(wrong);
    }
    unawaited(ref.read(reminderSyncProvider).sync());
    unawaited(_readAgent(force: true));
    return null;
  }

  /// A loop's next step where the real app keeps it.
  bool _openLoop(BuildContext context, Loop l) {
    final read = _read;
    if (read == null) return false;
    if (read.visits[l.id] case final v?) {
      _book.following = v;
      context.push('/s/V6');
      return true;
    }
    if (read.doctors[l.id] case final id?) {
      _book
        ..startOver()
        ..doctorId = id;
      context.push('/s/F5');
      return true;
    }
    if (l.kind == LoopKind.dose) {
      _meds.personId = null;
      context.push('/s/MD1');
      return true;
    }
    return false;
  }

  // ---- booking ----------------------------------------------------------------------------------------------------

  late final LiveBook _book = LiveBook(
    service: () => ref.read(bookServiceProvider),
    where: () => ref.read(locationSourceProvider),
    plans: () => ref.read(planServiceProvider),
    onBooked: (_) {
      setState(() => _stale = true);
      unawaited(ref.read(reminderSyncProvider).sync());
      unawaited(_readAgent(force: true));
    },
  );

  // ---- medicines ---------------------------------------------------------------------------------------------------

  late final LiveMeds _meds = LiveMeds(
    service: () => ref.read(medsServiceProvider),
    onChanged: () {
      unawaited(ref.read(reminderSyncProvider).sync());
      unawaited(_readAgent(force: true));
    },
    // the gap between drops a person set (MD8-set) and a gap running (MD8) live on this phone
    gaps: _phoneGaps(_store.medGaps),
    saveGap: (key, seconds) async {
      _meds.gaps[key] = seconds;
      await _store.setMedGaps(jsonEncode(_meds.gaps));
    },
    gapTimer: (at) async {
      await _store.setGapAt(at);
      await ref.read(reminderSyncProvider).sync();
    },
    gapEnds: _store.gapAt,
  );

  static Map<String, int> _phoneGaps(String? json) {
    try {
      final m = jsonDecode(json ?? '{}');
      return {
        if (m is Map)
          for (final e in m.entries)
            if (e.key is String && e.value is int) e.key as String: e.value as int,
      };
    } catch (_) {
      return {};
    }
  }

  // ---- records ----------------------------------------------------------------------------------------------------

  late final LiveRecords _records = LiveRecords(
    service: () => ref.read(recordsServiceProvider),
    book: () => ref.read(bookServiceProvider),
    picker: () => ref.read(docPickerProvider),
    cardOnPhone: () => EmergencyCard.decode(_store.emergencyCard),
    loadCard: () => ref.read(cardServiceProvider).load(),
    onChanged: () => unawaited(ref.read(reminderSyncProvider).sync()),
  );

  // ---- fam --------------------------------------------------------------------------------------------------------

  late final LiveFam _fam = LiveFam(
    service: () => ref.read(famServiceProvider),
    book: () => ref.read(bookServiceProvider),
    meds: () => ref.read(medsServiceProvider),
    onChanged: () => unawaited(_readAgent(force: true)),
  );

  // ---- medicines from a pharmacy ------------------------------------------------------------------------------------

  late final LiveOrders _orders = LiveOrders(() => ref.read(ordersServiceProvider));

  // ---- tests from a lab ---------------------------------------------------------------------------------------------

  late final LiveLabs _labs = LiveLabs(() => ref.read(labServiceProvider));

  // ---- scans --------------------------------------------------------------------------------------------------------

  late final LiveScans _scans = LiveScans(() => ref.read(imagingServiceProvider));

  // ---- care at home -------------------------------------------------------------------------------------------------

  late final LiveHomeCare _homeCare = LiveHomeCare(() => ref.read(homeCareServiceProvider));
  late final LiveEquipment _equipment = LiveEquipment(() => ref.read(equipmentServiceProvider));
  late final LiveAbroad _abroad = LiveAbroad(
    () => ref.read(abroadServiceProvider),
    picker: ref.read(docPickerProvider),
  );
  late final LiveStays _stays = LiveStays(() => ref.read(stayServiceProvider));
  late final LiveFollowups _followups = LiveFollowups(() => ref.read(followupsServiceProvider));
  late final LiveAnon _anon = LiveAnon(() => ref.read(anonServiceProvider));
  late final LiveShorts _shorts = LiveShorts(
    () => ref.read(shortsServiceProvider),
    camera: PhoneShortCamera.new,
    realVideo: true,
  );
  late final LiveOpd _opd = LiveOpd(() => ref.read(opdServiceProvider));
  late final LiveAmbulance _ambulance = LiveAmbulance(
    () => ref.read(ambulanceServiceProvider),
    where: () => ref.read(locationSourceProvider),
  );

  // ---- her space ----------------------------------------------------------------------------------------------------

  late final LiveHer _her = LiveHer(
    service: () => ref.read(herServiceProvider),
    deep: () => ref.read(herDeepServiceProvider),
    space: () => ref.read(spaceServiceProvider),
    you: () => ref.read(youServiceProvider),
    // her cup's nudge lives on this phone, 8 hours on, in private words ("A note for you.")
    cup: (at) async {
      if (_store.cupAt == at) return;
      await _store.setCupAt(at);
      await ref.read(reminderSyncProvider).sync();
    },
    onChanged: () => unawaited(_readAgent(force: true)),
  );

  // ---- Profile ------------------------------------------------------------------------------------------------------

  late final LiveYou _you = LiveYou(
    you: () => ref.read(youServiceProvider),
    companion: () => ref.read(companionServiceProvider),
    card: () => EmergencyCard.decode(_store.emergencyCard),
    share: (name, bytes) => ref.read(fileSharerProvider)(name, bytes),
    signOut: (context, {forget = false}) async {
      _you
        ..kept = null
        ..companionKept = null
        ..didKept = null
        ..workKept = const WorkReads()
        ..threadsKept = null
        ..threadOpen = null;
      await signOutHere(context, forget: forget);
    },
    assistantOff: () => _store.assistantOff,
    setAssistantOff: _store.setAssistantOff,
    look: () => _store.look ?? 'auto',
    setLook: (look) async {
      appLook.value = _lookOf(look);
      await _store.setLook(look);
    },
    reduceMotion: () => _store.reduceMotion,
    setReduceMotion: (on) async {
      appReduceMotion.value = on;
      await _store.setReduceMotion(on);
    },
    changed: () {
      setState(() => _stale = true);
      unawaited(ref.read(reminderSyncProvider).sync());
      unawaited(_readAgent(force: true));
    },
    reviewer: () async {
      try {
        return await ref.read(reviewServiceProvider).amReviewer();
      } catch (_) {
        return false;
      }
    },
  );

  // the trust and safety console (the team the server knows) and a person's own grievances and hold
  late final LiveTrust _trust = LiveTrust(
    trust: () => SupabaseTrustService(ref.read(supabaseProvider)),
    review: () => ref.read(reviewServiceProvider),
    grievances: () => SupabaseGrievanceService(ref.read(supabaseProvider)),
    open: (uri) => ref.read(openerProvider)(uri),
  );

  static PorcelainMode _lookOf(String? look) => switch (look) {
    'day' => PorcelainMode.day,
    'night' => PorcelainMode.night,
    _ => PorcelainMode.auto,
  };

  // ---- Pro ------------------------------------------------------------------------------------------------------

  late final LiveNet _net = LiveNet(
    service: () => ref.read(networkServiceProvider),
    // a referral answered: Today reads again
    onChanged: () => unawaited(_readAgent(force: true)),
  );

  late final LivePro _pro = LivePro(
    apply: () => ref.read(proServiceProvider),
    doctor: () => ref.read(doctorServiceProvider),
    practice: () => ref.read(practiceServiceProvider),
    day: () => ref.read(bookServiceProvider),
    pad: () => ref.read(padServiceProvider),
    picker: () => ref.read(docPickerProvider),
    insights: () => ref.read(insightsServiceProvider),
    assistant: () => ref.read(proAssistantServiceProvider),
    patients: () => ref.read(patientsServiceProvider),
    machines: () => ref.read(machinesServiceProvider),
    partners: () => ref.read(partnersServiceProvider),
    orders: () => ref.read(ordersServiceProvider),
    labs: () => ref.read(labServiceProvider),
    imaging: () => ref.read(imagingServiceProvider),
    homecare: () => ref.read(homeCareServiceProvider),
    ambulance: () => ref.read(ambulanceServiceProvider),
    bloodbank: () => ref.read(bloodBankServiceProvider),
    equipment: () => ref.read(equipmentServiceProvider),
    where: () => ref.read(locationSourceProvider),
    hospital: (org) => SupabaseApneDoctorsOsService(ref.read(supabaseProvider), org),
    followups: () => ref.read(followupsServiceProvider),
    tools: () => ref.read(toolsServiceProvider),
    keepKind: _store.setProKind,
  )..kind = ProKind.from(_store.proKind) ?? ProKind.doctor;

  LiveMe _me() {
    Map<Object?, Object?> j = const {};
    try {
      final d = jsonDecode(_store.savedBasics ?? '{}');
      if (d is Map) j = d;
    } catch (_) {}
    String s(String k) => j[k] is String ? j[k]! as String : '';
    final remembered = ref.watch(rememberedProvider);
    final birth = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(s('birth'));
    int? age = j['age'] is int ? j['age']! as int : null;
    var born = '';
    if (birth != null) {
      final y = int.parse(birth[1]!), m = int.parse(birth[2]!);
      age = ageFrom(BirthMonth(y, m), istToday(clock.now()));
      born = '${_months[m - 1]} $y';
    }
    return LiveMe(
      first: s('first'),
      full: s('full'),
      born: born,
      phone: remembered?.phone.masked ?? '',
      ownDigits: remembered?.national ?? '',
      gender: s('gender'),
      teen: j['teen'] == true,
      age: age,
    );
  }

  static const _months = [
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

  // ---- keeping things ------------------------------------------------------------------------------------------

  /// The same save twice in a row counts once: a second quick tap while the first is on its way gets the same answer,
  /// and one just after it saved changes nothing (J-13). A save that failed can always be tried again.
  String? _onceKey;
  Future<String?>? _onceRun;
  DateTime? _onceSaved;

  static String? _keyOf(LiveSave what) => switch (what) {
    SaveCall(:final contact) => 'call ${contact?.name}|${contact?.relation}|${contact?.phone}',
    SaveNotify(:final kinds, :final quietFrom, :final quietTo, :final lessOnLock) =>
      'notify ${jsonEncode(kinds)}|$quietFrom|$quietTo|$lessOnLock',
    SaveAssistant(:final levels) => 'assistant ${jsonEncode(levels)}',
    AskParent(:final phone, :final whatsapp) => 'parent $phone|$whatsapp',
    AskPhone() => 'phone',
    DoseTaken(:final loop) => 'taken $loop',
    DoseLater(:final loop) => 'later $loop',
    DoseUndo(:final loop) => 'undo $loop',
    _ => null,
  };

  Future<String?> _save(LiveSave what) async {
    final key = _keyOf(what);
    if (key != null && key == _onceKey) {
      if (_onceRun case final running?) return running;
      final at = _onceSaved;
      if (at != null && clock.now().difference(at) < const Duration(seconds: 1)) return null;
    }
    if (key == null) return _saveNow(what);
    final run = _saveNow(what);
    _onceKey = key;
    _onceRun = run;
    _onceSaved = null;
    final wrong = await run;
    if (_onceKey == key && identical(_onceRun, run)) {
      _onceRun = null;
      if (wrong == null) _onceSaved = clock.now();
    }
    return wrong;
  }

  Future<String?> _saveNow(LiveSave what) async {
    switch (what) {
      case SaveHealth(:final blood, :final allergies, :final words):
        _setup
          ..blood = blood
          ..allergies = [...allergies]
          ..words = words.trim()
          ..changed();
        // the server's space step is passed here (her space opens later, from Today); tried again with the card
        if (_store.onboardingStep == 'space') unawaited(_passSpace());
        return null;
      case SaveStrips(:final strips):
        _setup
          ..strips = [...strips]
          ..changed();
        return null;
      case SaveCall(:final contact):
        _setup
          ..call = contact
          ..changed();
        return _saveCard();
      case SaveDay(:final wake, :final breakfast, :final lunch, :final dinner, :final sleep):
        _setup
          ..day = {
            'wake': wake,
            'breakfast': ?breakfast,
            'lunch': lunch,
            'dinner': dinner,
            'sleep': sleep,
            'skips': breakfast == null,
          }
          ..changed();
        unawaited(_saveDay()); // kept on the phone either way; EN tries again (EN-08)
        return null;
      case SaveAssistant(:final levels):
        _setup
          ..assist = {...levels}
          ..changed();
        unawaited(_saveAssistant());
        return null;
      case SaveNotify(:final kinds, :final quietFrom, :final quietTo, :final lessOnLock):
        _setup
          ..notify = {'kinds': kinds, 'quietFrom': quietFrom, 'quietTo': quietTo, 'lessOnLock': lessOnLock}
          ..changed();
        final r = await ref
            .read(notifyServiceProvider)
            .save(
              NotifyChoices(
                visits: kinds['visits'] ?? true,
                medicines: kinds['medicines'] ?? true,
                family: kinds['fam'] ?? true,
                handled: kinds['handled'] ?? true,
              ),
              osAllowed: _setup.phoneYes ?? false,
            );
        switch (r) {
          case NotifySaved(:final nextStep):
            await _store.setOnboardingStep(nextStep);
            return null;
          case NotifyFailed(:final message):
            return message;
        }
      case AskPhone():
        final yes = await ref.read(notifyAskerProvider)();
        _setup
          ..phoneYes = yes
          ..changed();
        return yes ? null : 'no';
      case AskParent(:final phone, :final whatsapp):
        return _askParent(phone, whatsapp: whatsapp);
      case SetupWork(:final what):
        return _work(what);
      case SetupAt(:final id):
        _setup
          ..at = id
          ..changed();
        return null;
      case DoseTaken(:final loop):
        return _markDose(loop, DoseStatus.taken);
      case DoseLater(:final loop, :final minutes):
        return _markDose(loop, DoseStatus.later, at: clock.now().add(Duration(minutes: minutes)));
      case DoseUndo(:final loop):
        return _undoDose(loop);
      case OpenLink(:final uri):
        return await ref.read(openerProvider)(uri) ? null : 'That didn’t open on this phone.';
      case ShareText(:final text):
        return await ref.read(textSharerProvider)(text) ? null : 'That didn’t open on this phone.';
      case SharePdf(:final doc):
        return ref.read(pdfSharerProvider)(doc);
    }
  }

  Future<String?> _passSpace() async {
    final r = await ref.read(spaceServiceProvider).skip();
    switch (r) {
      case SpaceSaved(:final nextStep):
        await _store.setOnboardingStep(nextStep);
        return null;
      case SpaceRefused(:final word):
        return word == 'consent_needed' ? 'Agree to your rules first, then try again.' : _cantSave;
      case SpaceFailed(:final message):
        return message;
    }
  }

  static const _cantSave = 'That didn’t save. Check your connection and try again.';

  /// The medical ID: blood group, allergies, what a doctor told you (in their words, in pieces the card can hold), and
  /// who to call. Saving it moves setup on to your day (`save_emergency_card`).
  Future<String?> _saveCard() async {
    // on this phone first: SOS and the lock screen's medical ID work without the network, saved or not (GI-85)
    final card = liveCard(_setup);
    await _store.setEmergencyCard(card.encode());
    if (_store.onboardingStep == 'space') {
      final wrong = await _passSpace();
      if (wrong != null) return wrong;
    }
    final r = await ref.read(cardServiceProvider).save(card);
    switch (r) {
      case CardSaved(:final nextStep):
        await _store.setOnboardingStep(nextStep);
        return null;
      case CardRefused(:final word):
        return word == 'consent_needed' ? 'Agree to your rules first, then try again.' : _cantSave;
      case CardFailed(:final message):
        return message;
    }
  }

  Future<String?> _saveDay() async {
    final d = _setup.day;
    if (d == null) return null;
    int? at(String k) => d[k] is int ? d[k]! as int : null;
    final wake = at('wake'), lunch = at('lunch'), dinner = at('dinner'), sleep = at('sleep');
    if (wake == null || lunch == null || dinner == null || sleep == null) return null;
    // a skipped breakfast puts morning medicines at waking: the server's day needs a breakfast after waking
    final day = MedDay(wake: wake, breakfast: at('breakfast') ?? wake + 15, lunch: lunch, dinner: dinner, sleep: sleep);
    // a day that crosses midnight (a night shift, MD17-01) stays on this phone: the server's day is one calendar day
    if (!day.valid) return null;
    return ref.read(medsServiceProvider).saveDay(null, day);
  }

  Future<String?> _saveAssistant() async {
    final levels = _setup.assist;
    if (levels == null) return null;
    return ref.read(companionServiceProvider).saveSettings(AiSettings(readCare: (levels['read'] ?? 1) != 0));
  }

  Future<String?> _askParent(String digits, {required bool whatsapp}) async {
    final parsed = parseIndianPhone(digits);
    if (parsed is! PhoneOk) return 'That doesn’t look like an Indian mobile number.';
    final r = await ref.read(parentServiceProvider).ask(parsed);
    switch (r) {
      case Asked() || AskRefused(kind: AskRefusal.alreadyGranted):
        break;
      case AskRefused(:final kind):
        return switch (kind) {
          AskRefusal.ownNumber => ParentCopy.ownNumber,
          AskRefusal.notTeen => 'You’re 18 or over, so you don’t need a parent’s okay.',
          _ => 'That doesn’t look like an Indian mobile number.',
        };
      case AskWait(:final seconds):
        return ParentCopy.wait(seconds);
      case AskFailed(:final message):
        return message;
    }
    final message = ParentCopy.message(firstName: _me().first, parent: parsed);
    final opened = await ref.read(openerProvider)(whatsapp ? whatsappLink(parsed, message) : textLink(parsed, message));
    return opened ? null : (whatsapp ? ParentCopy.noWhatsapp : ParentCopy.noTexts);
  }

  Future<LiveParent?> _parentNow() async {
    final s = await ref.read(parentServiceProvider).status();
    if (s == null) return null;
    return LiveParent(switch (s.state) {
      ParentState.needed => LiveParentState.none,
      ParentState.pending => LiveParentState.waiting,
      ParentState.granted => LiveParentState.okayed,
      ParentState.declined => LiveParentState.notThisTime,
      ParentState.expired => LiveParentState.ranOut,
      ParentState.notNeeded => LiveParentState.notNeeded,
    }, number: s.parent?.display ?? '');
  }

  /// EN's real work, piece by piece. Anything that can't finish says so and is kept to finish later (EN-08).
  Future<String?> _work(String what) async {
    switch (what) {
      case 'reminders':
        final wrong = await _saveDay();
        await ref.read(reminderSyncProvider).sync();
        return wrong;
      case 'card':
        if (_store.emergencyCard == null) await _store.setEmergencyCard(liveCard(_setup).encode());
        return null;
      case 'medicines':
        // the strips stay on this phone, as printed, until a doctor (or they) add how much: we never fill in a dose
        await _store.setSetupDraft(_setup.encode());
        return null;
      case 'sos':
        final card = EmergencyCard.decode(_store.emergencyCard);
        return card != null && card.contacts.isNotEmpty ? null : 'Who to call isn’t on your card yet.';
      case 'today':
        final container = ProviderScope.containerOf(context, listen: false);
        final wrong = await _saveAssistant();
        final load = await ref.read(accountServiceProvider).load();
        if (load case AccountLoaded(:final view)) {
          await takeAccount(container, view);
          return wrong;
        }
        return 'Today will finish getting ready when you’re back online.';
      case 'offline':
        // SOS needs no internet: 112, 108 and the helplines dial from the phone, and the card is kept on it
        return _store.emergencyCard == null && (_setup.call != null || _setup.blood != null)
            ? 'Your card isn’t on this phone yet.'
            : null;
    }
    return null;
  }

  // ---- moving ---------------------------------------------------------------------------------------------------

  /// The last way on, and when: a second quick tap on the same button never opens its screen twice (J-13).
  String? _lastId;
  DateTime? _lastAt;

  bool _go(BuildContext context, String id) {
    final now = clock.now();
    final last = _lastAt;
    if (id == _lastId && last != null && now.difference(last) < const Duration(milliseconds: 700)) return true;
    _lastId = id;
    _lastAt = now;
    if (liveSetupChain.contains(id)) {
      _setup
        ..at = id
        ..changed();
      context.push('/s/$id');
      return true;
    }
    switch (id) {
      case 'G10':
        context.go(Routes.consent, extra: const ConsentArrival());
        return true;
      case 'G7':
        context.go(Routes.aboutYou);
        return true;
      case 'G11':
        context.go('/s/G11');
        return true;
      case 'G11-wait' || 'G11-yes':
        context.push('/s/G11');
        return true;
      case 'EN' || 'G17' || 'TODAY' || 'NIGHT':
        _setup
          ..at = id
          ..changed();
        context.go('/s/$id');
        return true;
      case 'SOS':
        _openSos(context);
        return true;
      case 'F1':
        context.push('/s/F1-list');
        return true;
      case 'F3':
        _book.department = null;
        _book.startOver();
        context.push('/s/F3');
        return true;
      case 'G19-tomorrow' || 'G19-claim' || 'G19-other':
        // the slip's code finds a token for today; what it can't find, the desk can
        context.push('/s/G19');
        return true;
      case 'MD2' || 'MD3' || 'MD11' || 'MD12':
        // Taken, Later, someone's day and a missed one happen on your day itself
        context.push('/s/MD1');
        return true;
      case 'FAMSCAN':
        // an old paper goes into the records of whoever is open (someone you manage, through you), as printed
        _records.personId = _fam.personId;
        context.push('/s/R4');
        return true;
      case 'MD6':
        // the camera's reading waits for its private endpoint: typed, in your doctor's words
        context.push('/s/MD6-words');
        return true;
      case 'PBRIEF' || 'MBRIEF' when _pro.visitId != null:
        // the brief on the live pad service, for the token open on Pro's day (P15, Porcelain)
        context.push('/s/P15');
        return true;
      case 'ROOM' || 'SCRIBE-P' || 'ROOM-pad' when _pro.visitId != null:
        // the room's pad is the pad itself until the scribe has its private endpoint
        context.push('/s/P12');
        return true;
      case 'SIGN' when _pro.visitId != null:
        context.push('/s/P21');
        return true;
      // a partner signed out on PT1: their number first (the partners' door may make an account), then where the
      // application stands
      case 'PT2' when !ref.read(signedInProvider):
        context.push(Routes.partnersSignIn);
        return true;
      // a doctor on PT1: Pro's application, after their number when signed out
      case 'P2':
        _pro.kind = ProKind.doctor;
        unawaited(_store.setProKind(ProKind.doctor.server));
        context.push(ref.read(signedInProvider) ? '/s/P3' : Routes.partnersSignIn);
        return true;
      case 'P1-back':
        // back to their own health: the patient path, where it stands (setup, or Today); the application stays
        unawaited(_store.setProKind(null));
        context.go(Routes.opening);
        return true;
      case 'BAR':
        context.go('/s/TODAY');
        return true;
      case 'LP-near' || 'LP-area' || 'LP-off':
        context.push('/s/LP');
        return true;
      case 'LP-sos':
        // SOS reads your exact spot only when you tap, for the text you send yourself (SOS2)
        context.push('/s/SOS2');
        return true;
      case 'V4-found' || 'V4-fix' || 'V4-wait' || 'G18' || 'G18-closed' || 'G18-moved':
        // the code typed fresh, read by the server; a poster's signed link waits, so its landing is its code (G18-03)
        context.push('/s/V4');
        return true;
      case 'V3' ||
          'V4-desk' ||
          'LP-exact' ||
          'X4' ||
          'V5' ||
          'V10' ||
          'V11' ||
          'V12' ||
          'X6' ||
          'V20' ||
          'DESK' ||
          'F12' ||
          'SUM' ||
          'X5' ||
          'X7':
        // states of the one live visit page (check in, running late, sharing, your turn, in the room, the plan arriving,
        // missed, seen): they open the token as it stands
        _book.following ??= _book.booked;
        context.push(_book.following == null ? '/s/CARE' : '/s/V6');
        return true;
      case 'V18b' || 'V16':
        // did you feel heard, and the tests to book, are on your plan (V13)
        _book.following ??= _book.booked;
        context.push(_book.following == null ? '/s/CARE' : '/s/V13');
        return true;
      case 'V14':
        // the plan's medicines, already placed in your day by your meal times (MD1, MD4 inside it)
        context.push('/s/MD1');
        return true;
      case 'THREAD':
        // a past visit is one stop on your records' thread (R1 → R2)
        context.push('/s/R1');
        return true;
      case 'T1' || 'DONE':
        context.push('/s/DISCOVER');
        return true;
      case 'F11' || 'V19':
        // book again from your doctors, and running referrals, are in Care
        context.push('/s/CARE');
        return true;
      case 'MISSED':
        // a dose of someone you manage still open leads Fam's stack
        context.push('/s/FAMHOME');
        return true;
      case 'V6' || 'V13' || 'MOVE':
        // the visit followed, else the token just taken; with neither, Care shows them all
        _book.following ??= _book.booked;
        if (_book.following == null) {
          context.push('/s/CARE');
          return true;
        }
    }
    if (_askIds.contains(id)) {
      _openAsk(context);
      return true;
    }
    if (liveRealRoutes[id] case final route?) {
      context.push(route);
      return true;
    }
    if (liveDrawn.contains(id)) return false;
    context.push('/soon/$id');
    return true;
  }

  void _openSos(BuildContext context) {
    final card = EmergencyCard.decode(_store.emergencyCard);
    final me = _me();
    _bottom(
      context,
      (close) => SosSheet(
        teen: me.teen,
        contacts: card?.contacts ?? const [],
        firstName: me.first,
        bottomPad: 20,
        onCall: (n) => ref.read(openerProvider)(Uri(scheme: 'tel', path: n)),
        onCard: card == null
            ? null
            : () {
                close();
                context.push(Routes.cardView);
              },
        onAmbulance: () {
          close();
          context.push('/s/AMB');
        },
        onClose: close,
      ),
    );
  }

  void _openAsk(BuildContext context) {
    _bottom(
      context,
      (close) => _AskHost(
        onClose: close,
        onLink: (l) {
          close();
          if (l.route == 'sos') {
            _openSos(context);
          } else {
            context.push(l.route, extra: l.extra);
          }
        },
      ),
    );
  }

  /// A sheet from the bottom over a soft scrim; a tap outside closes it.
  void _bottom(BuildContext context, Widget Function(VoidCallback close) build) {
    final nav = Navigator.of(context);
    nav.push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: const Color(0x66000000),
        transitionDuration: PorcelainTimes.glide,
        reverseTransitionDuration: PorcelainTimes.quick,
        pageBuilder: (context, _, _) => Align(
          alignment: Alignment.bottomCenter,
          child: build(() {
            if (nav.canPop()) nav.pop();
          }),
        ),
        transitionsBuilder: (context, a, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: const Cubic(.2, 1, .3, 1), reverseCurve: Curves.easeInCubic)),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LiveWorld(
    me: _me(),
    setup: _setup,
    save: _save,
    go: _go,
    parentNow: _parentNow,
    agent: _stale ? null : _read?.world,
    yourDay: switch ((_read?.wake, _read?.sleep)) {
      (final w?, final s?) => (wake: w, sleep: s),
      _ => null,
    },
    openLoop: _openLoop,
    book: _book,
    meds: _meds,
    records: _records,
    fam: _fam,
    her: _her,
    orders: _orders,
    labs: _labs,
    scans: _scans,
    homeCare: _homeCare,
    ambulance: _ambulance,
    equipment: _equipment,
    abroad: _abroad,
    stays: _stays,
    opd: _opd,
    followups: _followups,
    anon: _anon,
    shorts: _shorts,
    pro: _pro,
    net: _net,
    you: _you,
    trust: _trust,
    hello: ref.watch(alreadyHadProvider) ? TodayCopy.alreadyHad : null,
    offline: ref.watch(accountReachProvider) == false || _asOf != null
        ? TodayCopy.offlineAsOf(_asOf, clock.now())
        : null,
    helloSeen: () => ref.read(alreadyHadProvider.notifier).set(false),
    child: widget.child,
  );
}

/// The card as setup made it: blood group, allergies, what a doctor told you in their own words (cut only between
/// words, into pieces the card can hold), and who to call first.
EmergencyCard liveCard(LiveSetup s) {
  final words = <String>[];
  for (final part in s.words.split(RegExp(r'[\n;,]+'))) {
    var piece = '';
    for (final w in part.trim().split(RegExp(r'\s+'))) {
      if (w.isEmpty) continue;
      final next = piece.isEmpty ? w : '$piece $w';
      if (next.length > EmergencyCard.maxLength && piece.isNotEmpty) {
        words.add(piece);
        piece = w.length > EmergencyCard.maxLength ? w.substring(0, EmergencyCard.maxLength) : w;
      } else {
        piece = next.length > EmergencyCard.maxLength ? next.substring(0, EmergencyCard.maxLength) : next;
      }
    }
    if (piece.isNotEmpty) words.add(piece);
  }
  final call = s.call;
  return EmergencyCard(
    // G8 draws the minus as a true minus sign (O−); the server's groups are written O-
    blood: BloodGroup.from(s.blood?.replaceAll('−', '-')),
    allergies: [
      for (final a in s.allergies.take(EmergencyCard.maxItems))
        a.length > EmergencyCard.maxLength ? a.substring(0, EmergencyCard.maxLength) : a,
    ],
    conditions: words.take(EmergencyCard.maxItems).toList(),
    contacts: [
      if (call != null)
        CardContact(
          name: call.name.length > EmergencyCard.maxLength
              ? call.name.substring(0, EmergencyCard.maxLength)
              : call.name,
          relation: Relation.from(call.relation) ?? Relation.other,
          phone: call.phone,
        ),
    ],
  );
}

/// The assistant's sheet with its own clock (it breathes while it thinks).
class _AskHost extends StatefulWidget {
  const _AskHost({required this.onClose, required this.onLink});

  final VoidCallback onClose;
  final ValueChanged<AgentLink> onLink;

  @override
  State<_AskHost> createState() => _AskHostState();
}

class _AskHostState extends State<_AskHost> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _time.value = e.inMicroseconds / 1e6)..start();

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AskSheet(time: _time, onClose: widget.onClose, onLink: widget.onLink);
}

/// A plan screen whose live version isn't on the account yet: said plainly, never filled with made-up people.
class LiveSoon extends StatelessWidget {
  const LiveSoon(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) => PorcelainScope(
    mode: PorcelainMode.day,
    child: FullMoment(
      hero: const ACircle(),
      title: 'This part switches on soon',
      line: 'It isn’t connected to your account yet, so it shows nothing rather than something made up.',
      onClose: () => context.canPop() ? context.pop() : context.go('/s/TODAY'),
    ),
  );
}
