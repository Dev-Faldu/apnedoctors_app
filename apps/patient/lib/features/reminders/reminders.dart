import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/backend/backend.dart';
import '../book/book.dart';
import '../launch/launch_store.dart';
import '../meds/meds.dart';
import '../records/records.dart' show RecordsView, Vaccine, recordsServiceProvider;
import '../notify/notify.dart';
import '../pro/practice.dart' show clock12;

/// Wave B, reminders on this phone (docs/product/specs/reminders.md, RE): your medicine moments, Later, and your
/// tokens, scheduled on the phone itself, so they work without the internet and without a push server. The lock screen
/// never names a medicine, a doctor or a place: "Your 8:30 one." Quiet nights and the kinds you switched off are kept.
/// Push from our server (a doctor calling you in, Handled for you) comes with a Firebase project.

// ---------------------------------------------------------------------------------------------------------------------
// what to remind

enum ReminderKind { medicine, later, visit, cup, vaccine, gap, change }

@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
    this.extra,
  });

  /// Stable across syncs, so the same moment is replaced, never doubled.
  final int id;
  final ReminderKind kind;
  final DateTime at;
  final String title;
  final String body;

  /// Where a tap opens.
  final String route;
  final String? extra;

  @override
  bool operator ==(Object other) =>
      other is Reminder && other.id == id && other.at == at && other.title == title && other.body == body;

  @override
  int get hashCode => Object.hash(id, at, title, body);
}

abstract final class ReminderCopy {
  /// "Your 8:30 one." / "Your 8:30 ones." Never the medicine's name.
  static String medicineTitle(int minute, int count) =>
      'Your ${clock12(minute).replaceAll(RegExp(r'\s?[ap]m'), '')} ${count == 1 ? 'one' : 'ones'}.';
  static const medicineBody = 'Tap when done.';
  static const laterTitle = 'Your later one.';
  static const laterBody = 'It’s time. Tap when done.';
  static String tomorrowTitle(int token, DateTime at) => 'Token $token tomorrow, ${BookCopy.time(at)}.';
  static String soonTitle(int token, DateTime at) => 'Token $token at ${BookCopy.time(at)}.';
  static String beThereBy(DateTime at) => 'Be there by ${BookCopy.time(at.subtract(const Duration(minutes: 15)))}.';
  static String soonBody(DateTime at) => '${beThereBy(at)} Tap to see your place in line.';

  // You → Reminders
  static const label = 'REMINDERS';
  static const title = 'on this\nphone.';
  static const why =
      'Your medicine times, Later, and your tokens. They’re set on this phone, so they come even without '
      'the internet. The lock screen never names a medicine, a doctor or a place.';
  static const nextLabel = 'COMING UP';
  static const none = 'Nothing to remind you of yet. Medicines from a doctor and tokens you book show up here.';
  static const phoneOff = 'Your phone has notifications off for ApneDoctors. Turn them on, and these come.';
  static const turnOn = 'Turn on notifications';
  static const test = 'Send a test reminder';
  static const testSent = 'Sent. It should be on your phone now.';
  static const testTitle = 'A note for you.';
  static const testBody = 'This is how a reminder looks. Nothing private shows here.';
  static const choicesLine = 'Medicine times, visits and quiet nights follow your notification choices.';
  static const pushLater = 'Taps from our server, like your doctor calling you in, come next.';
  static String quieted(int n) => n == 1
      ? '1 falls in quiet nights (10 pm to 7 am), so it stays quiet.'
      : '$n fall in quiet nights (10 pm to 7 am), so they stay quiet.';

  /// Her cup's nudge, 8 hours after she said it went in. The lock screen says nothing more than this (HD-01).
  static const cupTitle = 'A note for you.';
  static const cupBody = 'Tap to open your space.';

  /// A vaccine due, a week before and on the day, as your doctor set it (RC-05). Never its name on the lock screen.
  static const vaccineTitle = 'A note for you.';
  static const vaccineWeekBody = 'Something is due next week. Tap to see.';
  static const vaccineDayBody = 'Something is due today. Tap to see.';
  static const laterSet = 'We’ll remind you on this phone.';

  /// The gap between drops or puffs is up (MD8): private words, never the medicine.
  static const gapTitle = 'Time for the next one.';
  static const gapBody = 'Tap when done.';

  /// A dose in steps changes tomorrow (MD7), said the evening before at 7 pm; never the medicine or the amount.
  static const changeTitle = 'A note for you.';
  static const changeBody = 'One of your doses changes tomorrow. Tap to see.';
  static const laterWaits = 'It waits at the top of your day.';
}

/// Every reminder for the next [days] India days (today included), newest-first never: in time order, at most [cap]
/// (phones keep about 64). Only times still to come; nothing for a moment already marked; nothing in quiet nights when
/// they're on; nothing of a kind switched off.
({List<Reminder> set, int quieted}) planReminders({
  MedsView? meds,
  List<Visit> visits = const [],
  NotifyChoices choices = const NotifyChoices(),
  DateTime? cupAt,
  DateTime? gapAt,
  List<Vaccine> vaccines = const [],
  required DateTime now,
  int days = 3,
  int cap = 60,
}) {
  final out = <Reminder>[];
  var quieted = 0;
  bool quiet(DateTime t) {
    final m = istMinute(t);
    return choices.quietNights && (m >= 22 * 60 || m < 7 * 60);
  }

  void add(Reminder r) {
    if (!r.at.isAfter(now)) return;
    if (quiet(r.at)) {
      quieted++;
      return;
    }
    out.add(r);
  }

  if (meds != null && choices.medicines) {
    final today = istDay(now);
    for (var d = 0; d < days; d++) {
      final day = today.add(Duration(days: d));
      for (final m in momentsOn(meds, day, now)) {
        if (m.state == MomentState.done) continue;
        final open = m.meds.where((x) => x.$2 == null).length;
        if (m.state == MomentState.later && m.until != null) {
          add(
            Reminder(
              id: _id('later', day, m.slot.index),
              kind: ReminderKind.later,
              at: m.until!,
              title: ReminderCopy.laterTitle,
              body: ReminderCopy.laterBody,
              route: '/care/medicines',
            ),
          );
        }
        if (open == 0) continue;
        add(
          Reminder(
            id: _id('med', day, m.slot.index),
            kind: ReminderKind.medicine,
            at: atMinute(day, m.minute),
            title: ReminderCopy.medicineTitle(m.minute, open),
            body: ReminderCopy.medicineBody,
            route: '/care/medicines',
          ),
        );
      }
      // MD7: the evening before a dose in steps changes, at 7 pm (one note for the day, whatever changes)
      if (meds.medicines.any((x) => x.changesTomorrow(day) != null)) {
        add(
          Reminder(
            id: _id('change', day, 0),
            kind: ReminderKind.change,
            at: atMinute(day, 19 * 60),
            title: ReminderCopy.changeTitle,
            body: ReminderCopy.changeBody,
            route: '/care/medicines',
          ),
        );
      }
    }
  }

  // MD8: the gap they started is up; they asked for it this minute, so quiet nights don't hold it back
  if (gapAt != null && gapAt.isAfter(now)) {
    out.add(
      Reminder(
        id: _id('gap', istDay(gapAt), 0),
        kind: ReminderKind.gap,
        at: gapAt,
        title: ReminderCopy.gapTitle,
        body: ReminderCopy.gapBody,
        route: '/care/medicines',
      ),
    );
  }

  if (choices.visits) {
    for (final v in visits) {
      if (v.status != VisitStatus.booked && v.status != VisitStatus.checkedIn) continue;
      final day = istDay(v.startsAt);
      // the evening before, at 7 pm
      add(
        Reminder(
          id: _id('eve', day, v.token, v.id),
          kind: ReminderKind.visit,
          at: atMinute(day.subtract(const Duration(days: 1)), 19 * 60),
          title: ReminderCopy.tomorrowTitle(v.token, v.startsAt),
          body: ReminderCopy.beThereBy(v.startsAt),
          route: '/care',
        ),
      );
      // an hour before
      add(
        Reminder(
          id: _id('soon', day, v.token, v.id),
          kind: ReminderKind.visit,
          at: v.startsAt.subtract(const Duration(hours: 1)),
          title: ReminderCopy.soonTitle(v.token, v.startsAt),
          body: ReminderCopy.soonBody(v.startsAt),
          route: '/care',
        ),
      );
    }
  }

  // her cup, 8 hours on (her space, HD-01): private words, quiet nights kept like every other
  if (cupAt != null) {
    final at = cupAt.add(const Duration(hours: 8));
    add(
      Reminder(
        id: _id('cup', istDay(cupAt), 0),
        kind: ReminderKind.cup,
        at: at,
        title: ReminderCopy.cupTitle,
        body: ReminderCopy.cupBody,
        route: '/her-space',
      ),
    );
  }

  // vaccines due, as set: a week before and on the day, at 9:30 am
  if (choices.visits) {
    for (final v in vaccines) {
      final due = v.dueOn;
      if (v.done || due == null) continue;
      for (final (back, body) in [(7, ReminderCopy.vaccineWeekBody), (0, ReminderCopy.vaccineDayBody)]) {
        add(
          Reminder(
            id: _id('vaccine', due, back, v.id),
            kind: ReminderKind.vaccine,
            at: atMinute(due.subtract(Duration(days: back)), 9 * 60 + 30),
            title: ReminderCopy.vaccineTitle,
            body: body,
            route: '/care/records/vaccines',
          ),
        );
      }
    }
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return (set: out.take(cap).toList(), quieted: quieted);
}

/// A small, stable, positive id from what the reminder is (Android needs a 32-bit int).
int _id(String what, DateTime day, int n, [String extra = '']) {
  var h = 17;
  for (final c in '$what|${day.year}-${day.month}-${day.day}|$n|$extra'.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

NotifyChoices notifyChoicesFrom(Object? raw) {
  if (raw is! Map) return const NotifyChoices();
  bool b(String k) => raw[k] != false;
  return NotifyChoices(
    visits: b('visits'),
    medicines: b('medicines'),
    family: b('family'),
    handled: b('handled'),
    quietNights: b('quiet_nights'),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// the phone

/// The phone's own notifications. Tests swap in their own.
abstract class ReminderScheduler {
  /// Whether the phone lets ApneDoctors notify.
  Future<bool> allowed();

  /// Asks the phone, once, when someone taps Turn on.
  Future<bool> ask();

  /// Replaces every scheduled reminder with [set].
  Future<void> replaceAll(List<Reminder> set);
  Future<void> showNow(Reminder r);
}

/// Where a tapped reminder opens (set once the router exists).
void Function(String route)? onReminderTap;

class PhoneReminderScheduler implements ReminderScheduler {
  PhoneReminderScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();
  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  // the lock screen shows only the app's name and "A note for you" for every reminder (Android's public version)
  static const _android = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Your medicine times and tokens. Never names a medicine, a doctor or a place.',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_a',
    visibility: NotificationVisibility.private,
    category: AndroidNotificationCategory.reminder,
  );
  static const _details = NotificationDetails(
    android: _android,
    iOS: DarwinNotificationDetails(threadIdentifier: 'reminders'),
  );

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_a'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null && p.isNotEmpty) onReminderTap?.call(p);
      },
    );
    _ready = true;
    // opened from a reminder while the app was closed: go where it points (RE-07)
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final p = launch?.notificationResponse?.payload;
    if (launch?.didNotificationLaunchApp == true && p != null && p.isNotEmpty) onReminderTap?.call(p);
  }

  @override
  Future<bool> allowed() async {
    try {
      await _init();
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (a != null) return await a.areNotificationsEnabled() ?? false;
      final i = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (i != null) return (await i.checkPermissions())?.isEnabled ?? false;
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> ask() async {
    try {
      await _init();
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (a != null) return await a.requestNotificationsPermission() ?? false;
      final i = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (i != null) return await i.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    } catch (_) {}
    return false;
  }

  @override
  Future<void> replaceAll(List<Reminder> set) async {
    try {
      await _init();
      await _plugin.cancelAllPendingNotifications();
      for (final r in set) {
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: _details,
          // inexact: the phone may bunch it a few minutes to save battery; no exact-alarm permission needed
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
          payload: r.route,
        );
      }
    } catch (_) {}
  }

  @override
  Future<void> showNow(Reminder r) async {
    try {
      await _init();
      await _plugin.show(id: r.id, title: r.title, body: r.body, notificationDetails: _details, payload: r.route);
    } catch (_) {}
  }
}

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) => PhoneReminderScheduler());

// ---------------------------------------------------------------------------------------------------------------------
// keeping them right

/// Reads your medicines, your tokens and your choices, plans, and hands the plan to the phone. Run when Today opens and
/// after anything that changes a reminder (a dose marked, Later, a token booked, moved or cancelled). If anything can't
/// be read, the reminders already set stay as they are.
class ReminderSync {
  ReminderSync(this._ref);
  final Ref _ref;
  ({List<Reminder> set, int quieted})? last;

  Future<({List<Reminder> set, int quieted})?> plan() async {
    try {
      final now = _ref.read(bookClockProvider)();
      final r = await Future.wait<Object?>([
        _ref.read(medsServiceProvider).view(),
        _ref.read(bookServiceProvider).visits(),
        _ref.read(notifyChoicesReaderProvider)(),
        _ref.read(recordsServiceProvider).view(),
      ]);
      return last = planReminders(
        meds: r[0] as MedsView,
        visits: r[1] as List<Visit>,
        choices: r[2] as NotifyChoices,
        cupAt: _ref.read(launchStoreProvider).cupAt,
        gapAt: _ref.read(launchStoreProvider).gapAt,
        vaccines: (r[3] as RecordsView?)?.vaccines ?? const [],
        now: now,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> sync() async {
    final p = await plan();
    if (p == null) return;
    await _ref.read(reminderSchedulerProvider).replaceAll(p.set);
  }
}

final reminderSyncProvider = Provider<ReminderSync>((ref) => ReminderSync(ref));

/// Your notification choices, as saved (GS8). Tests swap it.
final notifyChoicesReaderProvider = Provider<Future<NotifyChoices> Function()>(
  (ref) => () async {
    final SupabaseClient c = ref.read(supabaseProvider);
    return notifyChoicesFrom(await c.rpc<dynamic>('my_notification_choices').timeout(const Duration(seconds: 10)));
  },
);

/// Keeps the phone's reminders right: syncs when it first appears (Today) and whenever the app comes back to the front.
class ReminderKeeper extends ConsumerStatefulWidget {
  const ReminderKeeper({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ReminderKeeper> createState() => _ReminderKeeperState();
}

class _ReminderKeeperState extends ConsumerState<ReminderKeeper> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() => ref.read(reminderSyncProvider).sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(reminderSyncProvider).sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
