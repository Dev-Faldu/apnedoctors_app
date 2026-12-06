import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/book/visit_screen.dart' show visitRefreshProvider;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/phone_hint.dart';
import 'package:apnedoctors/features/her/her.dart' show herServiceProvider;
import 'package:apnedoctors/features/launch/launch_gate.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/fam/fam.dart' show famServiceProvider;
import 'package:apnedoctors/features/records/records.dart' show recordsServiceProvider;
import 'package:apnedoctors/features/reminders/reminders.dart';
import 'package:apnedoctors/features/meds/meds.dart' show medsServiceProvider;
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/pad/plan_screens.dart' show textSharerProvider;
import 'package:apnedoctors/features/pad/rx.dart' show padServiceProvider, planServiceProvider;
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/pro/doctor.dart';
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
import 'code_driver.dart';
import 'get_started_driver.dart';
import 'harness.dart';
import 'her_driver.dart';
import 'notify_driver.dart';
import 'meds_driver.dart';
import 'pad_driver.dart';
import 'parent_driver.dart';
import 'pro_driver.dart';
import 'review_driver.dart';
import 'today_driver.dart';
import 'you_driver.dart';

export 'account_driver.dart';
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
});

/// The real router with every page, and fakes for the server: the app as someone coming back would meet it.
Future<AppFlow> pumpFlow(
  WidgetTester tester, {
  String initial = '/',
  Object? extra,
  MemoryLaunchStore? store,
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
  FakePicker? picker,
  FakeBookService? book,
  DateTime? bookClock,
  FakeLocation? location,
  FakePadService? pad,
  FakePlanService? plan,
  FakeMedsService? meds,
  FakeCompanionService? companion,
  FakeAskService? ask,
  FakeReminderScheduler? reminders,
  NotifyChoices choices = const NotifyChoices(),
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
  if (restore) resetLaunchRestore();
  final r = GoRouter(
    initialLocation: initial,
    initialExtra: extra,
    redirect: restore ? restoreOnLaunch : null,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            LaunchGate(arrival: state.extra is WelcomeArrival ? state.extra! as WelcomeArrival : null),
      ),
      GoRoute(path: Routes.getStarted, pageBuilder: getStartedPage),
      GoRoute(path: Routes.signIn, pageBuilder: signInPage),
      GoRoute(path: Routes.code, pageBuilder: codePage),
      GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
      GoRoute(path: Routes.consent, pageBuilder: consentPage),
      GoRoute(path: Routes.parent, pageBuilder: parentPage),
      GoRoute(path: Routes.parentAnswer, pageBuilder: parentAnswerPage),
      GoRoute(path: Routes.space, pageBuilder: spacePage),
      GoRoute(path: Routes.card, pageBuilder: cardPage),
      GoRoute(path: Routes.notify, pageBuilder: notifyPage),
      GoRoute(path: Routes.today, pageBuilder: todayPage),
      GoRoute(path: Routes.cardView, pageBuilder: cardViewPage),
      GoRoute(path: Routes.her, pageBuilder: herPage),
      GoRoute(path: Routes.opening, pageBuilder: openingPage),
      GoRoute(path: Routes.onHold, pageBuilder: onHoldPage),
      GoRoute(path: Routes.deletion, pageBuilder: deletionPage),
      GoRoute(path: Routes.you, pageBuilder: youPage),
      GoRoute(path: Routes.partners, pageBuilder: partnersPage),
      GoRoute(path: Routes.partnersJoin, pageBuilder: partnersJoinPage),
      GoRoute(path: Routes.partnersSignIn, pageBuilder: partnersSignInPage),
      GoRoute(path: Routes.application, pageBuilder: applicationPage),
      GoRoute(path: Routes.practice, pageBuilder: practicePage),
      GoRoute(path: Routes.review, pageBuilder: reviewPage),
      GoRoute(path: Routes.reviewApplication, pageBuilder: reviewApplicationPage),
      GoRoute(path: Routes.reviewPhoto, pageBuilder: reviewPhotoPage),
      ...careRoutes,
    ],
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
          launchKindProvider.overrideWithValue(LaunchKind.returning),
          doctorsOnlineProvider.overrideWith((ref) => Stream.value(null)),
          accountServiceProvider.overrideWithValue(a),
          accountMemoryProvider.overrideWithValue(m),
          rememberedAtLaunchProvider.overrideWithValue(remembered),
          signedInProvider.overrideWithValue(signedIn),
          authExpiredProvider.overrideWithValue(expired ?? const Stream<void>.empty()),
          onlineProvider.overrideWith((ref) => Stream.value(online)),
          phoneCodeSenderProvider.overrideWithValue(send),
          phoneHintProvider.overrideWithValue(FakeHint()),
          codeVerifierProvider.overrideWithValue(verify),
          basicsSaverProvider.overrideWithValue(FakeSaver()),
          parentServiceProvider.overrideWithValue(FakeParentService()),
          cardServiceProvider.overrideWithValue(card ?? FakeCardService()),
          notifyServiceProvider.overrideWithValue(FakeNotifyService()),
          herServiceProvider.overrideWithValue(herWithCycles()),
          askServiceProvider.overrideWithValue(ask ?? FakeAskService()),
          companionServiceProvider.overrideWithValue(companion ?? FakeCompanionService()),
          reminderSchedulerProvider.overrideWithValue(reminders ?? FakeReminderScheduler()),
          recordsServiceProvider.overrideWithValue(FakeRecordsService()),
          famServiceProvider.overrideWithValue(FakeFamService()),
          notifyChoicesReaderProvider.overrideWithValue(() async => choices),
          todayClockProvider.overrideWithValue(() => indiaAt(20)),
          youServiceProvider.overrideWithValue(you ?? FakeYouService()),
          proServiceProvider.overrideWithValue(pro ?? FakeProService()),
          reviewServiceProvider.overrideWithValue(review ?? FakeReviewService(reviewer: false)),
          doctorServiceProvider.overrideWithValue(doctor ?? FakeDoctorService()),
          practiceServiceProvider.overrideWithValue(practice ?? FakePracticeService()),
          reviewClockProvider.overrideWithValue(() => DateTime(2026, 11, 30, 12)),
          docPickerProvider.overrideWithValue(picker ?? FakePicker()),
          bookServiceProvider.overrideWithValue(book ?? FakeBookService()),
          bookClockProvider.overrideWithValue(() => bookClock ?? bookNow),
          locationSourceProvider.overrideWithValue(location ?? FakeLocation()),
          visitRefreshProvider.overrideWithValue(const Duration(seconds: 10)),
          padServiceProvider.overrideWithValue(pad ?? FakePadService()),
          planServiceProvider.overrideWithValue(plan ?? FakePlanService()),
          medsServiceProvider.overrideWithValue(meds ?? FakeMedsService()),
          textSharerProvider.overrideWithValue((text) async {
            sharedText.add(text);
            return shareWorks;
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
