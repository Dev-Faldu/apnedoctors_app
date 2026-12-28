import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/core/pdf/paper.dart';
import 'package:apnedoctors/core/pdf/share_pdf.dart';
import 'package:apnedoctors/features/launch/requirements.dart';
import 'package:apnedoctors/features/network/network.dart' show networkServiceProvider;
import 'package:apnedoctors/features/network/network_memory.dart';
import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/screens/atlas.dart' show atlasRoutes;
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/book/visit_screen.dart' show visitRefreshProvider;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/phone_hint.dart';
import 'package:apnedoctors/features/her/her.dart' show herServiceProvider;
import 'package:apnedoctors/features/her/her_deep.dart' show herDeepServiceProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/fam/fam.dart' show famServiceProvider;
import 'package:apnedoctors/features/records/records.dart' show recordsServiceProvider;
import 'package:apnedoctors/features/reminders/reminders.dart';
import 'package:apnedoctors/features/meds/meds.dart' show medsServiceProvider;
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/pad/plan_screens.dart' show textSharerProvider;
import 'package:apnedoctors/features/pad/rx.dart' show PadService, padServiceProvider, planServiceProvider;
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/pro/doctor.dart';
import 'package:apnedoctors/features/pro/insights.dart';
import 'package:apnedoctors/features/pro/assistant.dart';
import 'package:apnedoctors/features/pro/machines.dart';
import 'package:apnedoctors/features/partners/ambulance.dart' show AmbulanceService, ambulanceServiceProvider;
import 'package:apnedoctors/features/partners/ambulance_memory.dart' show MemoryAmbulanceService;
import 'package:apnedoctors/features/partners/bloodbank.dart' show BloodBankService, bloodBankServiceProvider;
import 'package:apnedoctors/features/partners/bloodbank_memory.dart' show MemoryBloodBankService;
import 'package:apnedoctors/features/partners/equipment.dart' show EquipmentService, equipmentServiceProvider;
import 'package:apnedoctors/features/partners/equipment_memory.dart' show MemoryEquipmentService;
import 'package:apnedoctors/features/abroad/abroad.dart' show AbroadService, abroadServiceProvider;
import 'package:apnedoctors/features/abroad/abroad_memory.dart' show MemoryAbroadService;
import 'package:apnedoctors/features/partners/homecare.dart' show HomeCareService, homeCareServiceProvider;
import 'package:apnedoctors/features/partners/homecare_memory.dart' show MemoryHomeCareService;
import 'package:apnedoctors/features/partners/imaging.dart' show ImagingService, imagingServiceProvider;
import 'package:apnedoctors/features/partners/imaging_memory.dart' show MemoryImagingService;
import 'package:apnedoctors/features/partners/lab.dart' show LabService, labServiceProvider;
import 'package:apnedoctors/features/partners/lab_memory.dart' show MemoryLabService;
import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/anon/anon.dart';
import 'package:apnedoctors/features/pro/followups.dart';
import 'package:apnedoctors/features/pro/patients.dart';
import 'package:apnedoctors/features/pro/practice.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/review/review.dart';
import 'package:apnedoctors/features/review/review_screens.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/features/you/you.dart';

import 'about_driver.dart' show FakeSaver;
import 'account_driver.dart';
import 'companion_driver.dart';
import 'fam_driver.dart' show FakeFamService;
import 'records_driver.dart' show FakeRecordsService;
import 'reminders_driver.dart';
import 'book_driver.dart';
import 'card_driver.dart' show FakeCardService;
import 'consent_driver.dart' show FakeConsentSaver;
import 'journey_server.dart';
import 'space_driver.dart' show FakeSpaceService;
import 'code_driver.dart';
import 'get_started_driver.dart';
import 'harness.dart';
import 'her_deep_driver.dart' show FakeHerDeepService;
import 'her_driver.dart';
import 'notify_driver.dart';
import 'meds_driver.dart';
import 'pad_driver.dart';
import 'parent_driver.dart';
import 'pro_driver.dart';
import 'review_driver.dart';
import 'today_driver.dart';
import 'you_driver.dart';

import 'package:apnedoctors/features/discover/shorts.dart' show shortsServiceProvider;
import 'package:apnedoctors/features/discover/shorts_memory.dart';
import 'package:apnedoctors/features/pro/tools.dart' show MemoryToolsService, toolsServiceProvider;

export 'account_driver.dart';
export 'journey_server.dart';
export 'you_driver.dart';
export 'pro_driver.dart';
export 'book_driver.dart';
export 'meds_driver.dart';
export 'pad_driver.dart';

/// Everything a returning-path test needs to look at afterwards.
typedef AppFlow = ({
  GoRouter router,
  MemoryLaunchStore store,
  FakeAccountService account,
  MemoryAccountMemory memory,
  FakeSender sender,
  FakeVerifier verifier,
  ProviderContainer container,
  List<(String, List<int>)> shared,
  List<Uri> opened,
  List<String> sharedText,
  List<PaperDoc> sharedPdfs,
});

/// The real router with every page, and fakes for the server: the app as someone coming back would meet it.
Future<AppFlow> pumpFlow(
  WidgetTester tester, {
  String initial = '/',
  Object? extra,
  MemoryLaunchStore? store,
  bool porcelainHome = false,
  FakeAccountService? account,
  Remembered? remembered,
  bool signedIn = false,
  bool online = true,
  FakeSender? sender,
  Size size = const Size(390, 844),
  bool reduced = true,
  double textScale = 1,
  Stream<void>? expired,
  bool restore = false,
  Key? key,
  FakeYouService? you,
  bool shareWorks = true,
  FakeCardService? card,
  FakeProService? pro,
  FakeReviewService? review,
  FakeDoctorService? doctor,
  FakePracticeService? practice,
  InsightsService? insights,
  ProAssistantService? assistant,
  PatientsService? patients,
  FollowupsService? followups,
  AnonService? anon,
  MachinesService? machines,
  PartnersService? partners,
  OrdersService? orders,
  LabService? labs,
  ImagingService? imaging,
  HomeCareService? homecare,
  AmbulanceService? ambulance,
  BloodBankService? bloodbank,
  EquipmentService? equipment,
  AbroadService? abroad,
  FakePicker? picker,
  FakeBookService? book,
  DateTime? bookClock,
  FakeLocation? location,
  PadService? pad,
  FakePlanService? plan,
  FakeMedsService? meds,
  MemoryNetworkService? network,
  FakeRecordsService? records,
  FakeFamService? fam,
  FakeHerService? her,
  FakeHerDeepService? herDeep,
  FakeSpaceService? space,
  FakeCompanionService? companion,
  FakeAskService? ask,
  FakeReminderScheduler? reminders,
  NotifyChoices choices = const NotifyChoices(),
  JourneyServer? server,
  LaunchKind launch = LaunchKind.returning,
  bool phoneSaysYes = true,
  List<String>? dialled,
  RequirementsReader? requirements,
}) async {
  setPhone(tester, size);
  final s = store ?? (MemoryLaunchStore()..openedBefore = true);
  final a = account ?? FakeAccountService();
  final m = MemoryAccountMemory(remembered);
  final send = sender ?? FakeSender(next: const CodeSent());
  final verify = FakeVerifier();
  final shared = <(String, List<int>)>[];
  final opened = <Uri>[];
  final sharedText = <String>[];
  final sharedPdfs = <PaperDoc>[];
  if (restore) resetLaunchRestore();
  final r = GoRouter(
    initialLocation: initial,
    initialExtra: extra,
    redirect: restore ? restoreOnLaunch : null,
    // the real app's own pages, by the same routes (journey tests walk exactly the paths people do)
    routes: [...atlasRoutes(), ...appRoutes()],
    errorPageBuilder: appErrorPage,
  );
  late ProviderContainer container;
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context, listen: false);
            return ApneDoctorsApp(routerConfig: r);
          },
        ),
        reducedMotion: reduced,
        textScale: textScale,
        overrides: [
          launchStoreProvider.overrideWithValue(s),
          porcelainHomeProvider.overrideWithValue(porcelainHome),
          launchKindProvider.overrideWithValue(launch),
          doctorsOnlineProvider.overrideWith((ref) => Stream.value(null)),
          accountServiceProvider.overrideWithValue(server?.asAccount ?? a),
          accountMemoryProvider.overrideWithValue(m),
          rememberedAtLaunchProvider.overrideWithValue(remembered),
          signedInProvider.overrideWithValue(signedIn),
          authExpiredProvider.overrideWithValue(expired ?? const Stream<void>.empty()),
          onlineProvider.overrideWith((ref) => Stream.value(online)),
          phoneCodeSenderProvider.overrideWithValue(server?.asSender ?? send),
          phoneHintProvider.overrideWithValue(FakeHint()),
          codeVerifierProvider.overrideWithValue(server?.asVerifier ?? verify),
          basicsSaverProvider.overrideWithValue(server?.asBasics ?? FakeSaver()),
          parentServiceProvider.overrideWithValue(server?.asParent ?? FakeParentService()),
          cardServiceProvider.overrideWithValue(server?.asCard ?? card ?? FakeCardService()),
          notifyServiceProvider.overrideWithValue(server?.asNotify ?? FakeNotifyService()),
          consentSaverProvider.overrideWithValue(server?.asConsent ?? FakeConsentSaver()),
          spaceServiceProvider.overrideWithValue(server?.asSpace ?? space ?? FakeSpaceService()),
          notifyAskerProvider.overrideWithValue(() async => phoneSaysYes),
          kycPickerProvider.overrideWithValue(() async => (name: 'offlineaadhaar.zip', bytes: Uint8List(1200))),
          diallerProvider.overrideWithValue((n) async => dialled?.add(n)),
          // what the server asks of every app (X13, X14): nothing, unless a test says so
          requirementsReaderProvider.overrideWithValue(requirements ?? () async => null),
          herServiceProvider.overrideWithValue(her ?? herWithCycles()),
          herDeepServiceProvider.overrideWithValue(herDeep ?? FakeHerDeepService()),
          askServiceProvider.overrideWithValue(ask ?? FakeAskService()),
          companionServiceProvider.overrideWithValue(companion ?? FakeCompanionService()),
          reminderSchedulerProvider.overrideWithValue(reminders ?? FakeReminderScheduler()),
          recordsServiceProvider.overrideWithValue(records ?? FakeRecordsService()),
          famServiceProvider.overrideWithValue(fam ?? FakeFamService()),
          notifyChoicesReaderProvider.overrideWithValue(() async => choices),
          todayClockProvider.overrideWithValue(() => indiaAt(20)),
          youServiceProvider.overrideWithValue(you ?? FakeYouService()),
          proServiceProvider.overrideWithValue(pro ?? FakeProService()),
          reviewServiceProvider.overrideWithValue(review ?? FakeReviewService(reviewer: false)),
          doctorServiceProvider.overrideWithValue(doctor ?? FakeDoctorService()),
          practiceServiceProvider.overrideWithValue(practice ?? FakePracticeService()),
          insightsServiceProvider.overrideWithValue(insights ?? MemoryInsightsService()),
          proAssistantServiceProvider.overrideWithValue(assistant ?? MemoryProAssistantService()),
          patientsServiceProvider.overrideWithValue(patients ?? MemoryPatientsService()),
          followupsServiceProvider.overrideWithValue(followups ?? MemoryFollowupsService()),
          anonServiceProvider.overrideWithValue(anon ?? MemoryAnonService()),
          shortsServiceProvider.overrideWithValue(MemoryShortsService()),
          toolsServiceProvider.overrideWithValue(MemoryToolsService()),
          machinesServiceProvider.overrideWithValue(machines ?? MemoryMachinesService()),
          partnersServiceProvider.overrideWithValue(partners ?? MemoryPartnersService()),
          ordersServiceProvider.overrideWithValue(orders ?? MemoryOrdersService()),
          labServiceProvider.overrideWithValue(labs ?? MemoryLabService()),
          imagingServiceProvider.overrideWithValue(imaging ?? MemoryImagingService()),
          homeCareServiceProvider.overrideWithValue(homecare ?? MemoryHomeCareService()),
          ambulanceServiceProvider.overrideWithValue(ambulance ?? MemoryAmbulanceService()),
          bloodBankServiceProvider.overrideWithValue(bloodbank ?? MemoryBloodBankService()),
          equipmentServiceProvider.overrideWithValue(equipment ?? MemoryEquipmentService()),
          abroadServiceProvider.overrideWithValue(abroad ?? MemoryAbroadService()),
          reviewClockProvider.overrideWithValue(() => DateTime(2026, 11, 30, 12)),
          docPickerProvider.overrideWithValue(picker ?? FakePicker()),
          bookServiceProvider.overrideWithValue(book ?? FakeBookService()),
          bookClockProvider.overrideWithValue(() => bookClock ?? bookNow),
          locationSourceProvider.overrideWithValue(location ?? FakeLocation()),
          visitRefreshProvider.overrideWithValue(const Duration(seconds: 10)),
          padServiceProvider.overrideWithValue(pad ?? FakePadService()),
          planServiceProvider.overrideWithValue(plan ?? FakePlanService()),
          medsServiceProvider.overrideWithValue(meds ?? FakeMedsService()),
          networkServiceProvider.overrideWithValue(network ?? MemoryNetworkService(me: 'me')),
          textSharerProvider.overrideWithValue((text) async {
            sharedText.add(text);
            return shareWorks;
          }),
          pdfSharerProvider.overrideWithValue((doc) async {
            sharedPdfs.add(doc);
            return shareWorks ? null : 'That didn’t open on this phone.';
          }),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
          fileSharerProvider.overrideWithValue((name, bytes) async {
            shared.add((name, bytes));
            return shareWorks;
          }),
        ],
      ),
    ),
  );
  await tester.pump();
  return (
    router: r,
    store: s,
    account: a,
    memory: m,
    sender: send,
    verifier: verify,
    container: container,
    shared: shared,
    opened: opened,
    sharedText: sharedText,
    sharedPdfs: sharedPdfs,
  );
}

/// Lets a move, a load and the next page's entrance play out.
Future<void> play(WidgetTester tester, [int steps = 4]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }
}

/// The page on top (a pushed page counts).
String where(AppFlow f) => f.router.state.matchedLocation;
