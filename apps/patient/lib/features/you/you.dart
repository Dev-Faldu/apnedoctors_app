import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../shared/legal.dart';
import '../consent/consent.dart' show ConsentCopy, Notice;
import '../notify/notify.dart';

/// You (docs/product/specs/you.md, YOU-01–YOU-15): what the account knows about you, your rules, your notification
/// choices, and everything you can download. Every word on the screen is true of the app as it is.

/// The words of You.
abstract final class YouCopy {
  static const title = 'you.';
  static const back = 'Back to Today';
  static String since(DateTime t) {
    final d = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    return 'Here since ${_months[d.month - 1]} ${d.year}';
  }

  // your card
  static const card = 'Your card';
  static const cardWhy = 'Works without internet. Show it to anyone helping you.';
  static const showCard = 'Show it';
  static const changeCard = 'Change it';
  static const makeCard = 'Make your emergency card';
  static const noCardWhy = 'It speaks for you when you can’t: your blood group, allergies and who to call.';

  // your rules
  static const rules = 'Your rules';
  static String careOn(DateTime t) => 'You agreed to care on ${_date(t)}.';
  static const careUnknown = 'You agreed to care when you set up.';
  static const improve = ConsentCopy.improve;
  static const improveSub = ConsentCopy.improveSub;
  static const research = ConsentCopy.research;
  static const researchSub = ConsentCopy.researchSub;
  static const parentFirst = ConsentCopy.parentFirst;
  static const readNotice = 'Read the privacy notice';

  // notifications
  static const notifications = 'Notifications';
  static const quiet = NotifyCopy.quiet;
  static const quietWhy = NotifyCopy.quietWhy;
  static const phoneDecides = 'Your phone decides whether taps can show at all.';
  static const remindersLink = 'Reminders on this phone';

  // the assistant
  static const assistant = 'The assistant';
  static const useIt = 'Use the assistant';
  static const useItWhy = 'On this phone.';
  static const reads =
      'The model reads your first name, whether you’re under 18, and the facts you saved. Your visits and '
      'medicines are matched on this phone, never sent to it.';
  static const keeps = 'It keeps no words: one line per question, and one line for each thing it did with your yes.';
  static const aiLink = 'What it may read and do, its memory, automations';
  static const forgets = 'It forgets your questions when you close Ask.';
  static const runsOn =
      'It runs on Claude, through Anthropic’s paid service: only the lines above and what you type in Ask are '
      'sent to it.';
  static const sos = 'SOS on Today always works, with or without it.';

  // your data
  static const data = 'Your data';
  static const whoLooked = 'Who looked';
  static const onlyYou = 'Only you. No doctor or family member can see your health details yet.';
  static const download = 'Download it all';
  static const downloadWhy = 'A file with everything this app can read about you.';
  static const preparing = 'Getting it ready';
  static const downloadFailed = 'Your file couldn’t be made just now. Try again in a moment.';

  // account
  static const account = 'Account';
  static const signOut = 'Sign out';
  static const signOutForget = 'Sign out and forget me';
  static const signOutWhy = 'Your card, your space and your answers stay safe in your account.';

  // deleting your account (decided: locked now, erased after 30 days; YOU-16–YOU-27)
  static const deleteAccount = 'Delete my account';
  static const takeBackCare = 'Take back your yes to care';
  static const deleteTitle = 'delete your\naccount?';
  static const careTitle = 'take back your\nyes to care?';
  static const careWhy =
      'Looking after your health is what ApneDoctors is for, so taking back this yes works like deleting your account.';
  static const lockedNow = 'From now, nothing about you is used or kept: your card, your space, your answers.';
  static const erasedIn30 = 'In 30 days, all of it is erased for good.';
  static const changeMind = 'Changed your mind? Sign in before then and choose Keep my account.';
  static const copyFirst = 'Want a copy? Download it all first.';
  static const confirmDelete = 'Delete my account';
  static const confirmCare = 'Take it back';
  static const deleting = 'Deleting';
  static const keepIt = 'Keep it';
  static const deletedTitle = 'set to be\ndeleted.';
  static String deletedOn(DateTime t) =>
      'Your account will be erased on ${_date(t)}. You’re signed out on this phone now.';
  static const okay = 'Okay';
  static const deleteNotReady = 'Deleting accounts isn’t switched on yet. It will be soon.';
  static const deleteOnHold = 'Your account is on hold. To ask for it to be deleted, write to our grievance officer.';

  // footer
  static const help =
      'Questions or a complaint? Write to our grievance officer, ${Legal.grievanceOfficer}, at ${Legal.grievanceEmailShown}.';
  static const emergency = 'In an emergency, call 112.';

  // loading
  static const couldNotLoad = 'This couldn’t load just now.';
  static const tryAgain = 'Try again';
  static const notSaved = 'That didn’t save. Try again in a moment.';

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

  static String _date(DateTime t) {
    final d = t.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }
}

/// What You shows from the account. Null fields: not known (left out, never guessed: YOU-02).
@immutable
class YouData {
  const YouData({
    this.lastName,
    this.since,
    this.careSince,
    this.improve = false,
    this.research = false,
    this.notify,
    this.osAllowed = false,
    this.teenWaiting = false,
  });

  final String? lastName;
  final DateTime? since;
  final DateTime? careSince;
  final bool improve;
  final bool research;

  /// Null before any choice was saved.
  final NotifyChoices? notify;

  /// What the phone allowed when they last chose (kept as it was when a choice changes: YOU-06).
  final bool osAllowed;

  /// A teen whose parent hasn't said yes yet: optional uses wait (YOU-05).
  final bool teenWaiting;

  YouData copyWith({bool? improve, bool? research, NotifyChoices? notify}) => YouData(
    lastName: lastName,
    since: since,
    careSince: careSince,
    improve: improve ?? this.improve,
    research: research ?? this.research,
    notify: notify ?? this.notify,
    osAllowed: osAllowed,
    teenWaiting: teenWaiting,
  );
}

/// Builds [YouData] from the account's answers. Pure, so every shape is tested.
YouData youDataFrom({Object? profile, Object? consents, Object? notify}) {
  DateTime? time(Object? raw) => raw is String ? DateTime.tryParse(raw) : null;
  final p = profile is Map ? profile : const {};
  final active = <String, DateTime?>{};
  for (final c in (consents is List ? consents : const [])) {
    if (c is Map && c['withdrawn_at'] == null && c['purpose'] is String) {
      active[c['purpose'] as String] = time(c['granted_at']);
    }
  }
  NotifyChoices? choices;
  var os = false;
  if (notify is Map) {
    bool b(String k) => notify[k] is bool ? notify[k] as bool : true;
    choices = NotifyChoices(
      visits: b('visits'),
      medicines: b('medicines'),
      family: b('family'),
      handled: b('handled'),
      quietNights: b('quiet_nights'),
    );
    os = notify['os_allowed'] == true;
  }
  final last = p['last_name'];
  return YouData(
    lastName: last is String && last.trim().isNotEmpty ? last.trim() : null,
    since: time(p['created_at']),
    careSince: active['care'],
    improve: active.containsKey('improve'),
    research: active.containsKey('research'),
    notify: choices,
    osAllowed: os,
    teenWaiting: p['age_band'] == '13-17' && p['parent_consent'] != 'granted',
  );
}

/// What saving a choice came to.
enum YouSave { saved, failed, parentFirst }

/// What asking to delete the account came to.
sealed class YouDeletion {
  const YouDeletion();
}

/// Set: locked now, erased on [on].
class DeletionSet extends YouDeletion {
  const DeletionSet(this.on);
  final DateTime on;
}

/// It couldn't be asked: [word] is 'not_ready' (the server doesn't have it yet), 'on_hold' or 'failed'.
class DeletionRefused extends YouDeletion {
  const DeletionRefused(this.word);
  final String word;
}

/// Talks to the account for You. Tests swap in their own.
abstract class YouService {
  /// Null: it couldn't be reached (YOU-07).
  Future<YouData?> load();

  /// Turns an optional use ('improve', 'research') on or off.
  Future<YouSave> setUse(String purpose, bool on);

  Future<YouSave> saveNotify(NotifyChoices c, {required bool osAllowed});

  /// Everything this app can read about the person, as one JSON document. Null: it couldn't be made.
  Future<Map<String, Object?>?> export();

  /// `request_account_deletion()`: every consent taken back now, erased after 30 days.
  Future<YouDeletion> requestDeletion();
}

class SupabaseYouService implements YouService {
  SupabaseYouService(this.client, {this.timeout = const Duration(seconds: 12)});
  final SupabaseClient client;
  final Duration timeout;

  String? get _me => client.auth.currentUser?.id;

  @override
  Future<YouData?> load() async {
    final me = _me;
    if (me == null) return null;
    try {
      final r = await Future.wait<Object?>([
        client
            .from('profiles')
            .select('first_name, last_name, created_at, age_band, parent_consent')
            .eq('id', me)
            .maybeSingle(),
        client.from('consents').select('purpose, granted_at, withdrawn_at').isFilter('withdrawn_at', null),
        client.rpc<dynamic>('my_notification_choices'),
      ]).timeout(timeout);
      return youDataFrom(profile: r[0], consents: r[1], notify: r[2]);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<YouSave> setUse(String purpose, bool on) async {
    try {
      if (on) {
        await client
            .rpc<dynamic>('record_consent', params: {'purpose': purpose, 'notice_version': Notice.version})
            .timeout(timeout);
      } else {
        await client.rpc<dynamic>('withdraw_consent', params: {'purpose': purpose}).timeout(timeout);
      }
      return YouSave.saved;
    } on PostgrestException catch (e) {
      return e.message == 'parent_consent_needed' ? YouSave.parentFirst : YouSave.failed;
    } catch (_) {
      return YouSave.failed;
    }
  }

  @override
  Future<YouSave> saveNotify(NotifyChoices c, {required bool osAllowed}) async {
    try {
      await client.rpc<dynamic>('save_notification_choices', params: c.params(osAllowed: osAllowed)).timeout(timeout);
      return YouSave.saved;
    } catch (_) {
      return YouSave.failed;
    }
  }

  @override
  Future<YouDeletion> requestDeletion() async {
    try {
      final r = await client.rpc<dynamic>('request_account_deletion').timeout(timeout);
      return deletionFrom(r);
    } on PostgrestException catch (e) {
      return deletionRefusalFor(e);
    } catch (_) {
      return const DeletionRefused('failed');
    }
  }

  @override
  Future<Map<String, Object?>?> export() async {
    final me = _me;
    if (me == null) return null;
    Future<Object?> maybe(Future<Object?> f) async {
      try {
        return await f.timeout(timeout);
      } catch (_) {
        return null; // a part that doesn't apply (her space for someone without it) is simply left out
      }
    }

    try {
      final profile = await client.from('profiles').select().eq('id', me).maybeSingle().timeout(timeout);
      final consents = await client.from('consents').select().timeout(timeout);
      final parts = await Future.wait<Object?>([
        maybe(client.rpc<dynamic>('my_space')),
        maybe(client.rpc<dynamic>('my_emergency_card')),
        maybe(client.rpc<dynamic>('my_notification_choices')),
        maybe(client.rpc<dynamic>('my_her_space')),
        maybe(client.rpc<dynamic>('my_gender_check')),
        maybe(client.rpc<dynamic>('my_parent_status')),
        maybe(client.rpc<dynamic>('my_her_more')),
        maybe(client.rpc<dynamic>('my_mind')),
        maybe(client.rpc<dynamic>('my_space_home')),
      ]);
      return exportDocument(
        now: DateTime.now(),
        phone: client.auth.currentUser?.phone,
        profile: profile,
        consents: consents,
        space: parts[0],
        card: parts[1],
        notifications: parts[2],
        herSpace: parts[3],
        womenOnlyCheck: parts[4],
        parentStatus: parts[5],
        herSpaceMore: parts[6],
        mind: parts[7],
        spaceHome: parts[8],
      );
    } catch (_) {
      return null;
    }
  }
}

/// The server's answer to a deletion request. Pure.
YouDeletion deletionFrom(Object? r) {
  final on = r is Map && r['deletion_scheduled_for'] is String
      ? DateTime.tryParse(r['deletion_scheduled_for'] as String)
      : null;
  return on == null ? const DeletionRefused('failed') : DeletionSet(on);
}

/// A refusal, in the screen's words: not on the server yet (PGRST202), on hold, or simply failed. Pure.
YouDeletion deletionRefusalFor(PostgrestException e) => switch (e.code) {
  'PGRST202' => const DeletionRefused('not_ready'),
  _ when e.message == 'account_on_hold' => const DeletionRefused('on_hold'),
  _ => const DeletionRefused('failed'),
};

/// The downloaded document: everything readable, labelled in plain words, and what isn't in it (YOU-11). Pure.
Map<String, Object?> exportDocument({
  required DateTime now,
  String? phone,
  Object? profile,
  Object? consents,
  Object? space,
  Object? card,
  Object? notifications,
  Object? herSpace,
  Object? womenOnlyCheck,
  Object? parentStatus,
  Object? herSpaceMore,
  Object? mind,
  Object? spaceHome,
}) => {
  'about': 'Everything the ApneDoctors app can read about you, downloaded by you.',
  'downloaded_at': now.toUtc().toIso8601String(),
  'phone': ?phone,
  'profile': profile,
  'your_rules': consents,
  'your_space': space,
  'emergency_card': card,
  'notification_choices': notifications,
  'her_space': ?herSpace,
  'women_only_check': ?womenOnlyCheck,
  'parent_status': ?parentStatus,
  'her_space_in_depth': ?herSpaceMore,
  'mind_check_ins': ?mind,
  'your_space_days': ?spaceHome,
  'not_in_this_file': [
    'The assistant log: one line per question (when, and how it ended), never your words. It stays on our server.',
    'Your journal: it lives only on your phone, never on our server.',
  ],
};

/// The file's name: `apnedoctors-my-data-2026-11-29.json` (India's date).
String exportFileName(DateTime now) {
  final d = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  String two(int n) => n.toString().padLeft(2, '0');
  return 'apnedoctors-my-data-${d.year}-${two(d.month)}-${two(d.day)}.json';
}

final youServiceProvider = Provider<YouService>((ref) => SupabaseYouService(ref.read(supabaseProvider)));

/// Hands a file to the phone's own share sheet (YOU-10). True when it was offered. Tests swap it.
final fileSharerProvider = Provider<Future<bool> Function(String name, List<int> bytes)>(
  (ref) => (name, bytes) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: 'application/json', name: name)],
          fileNameOverrides: [name],
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  },
);

/// The export as the bytes of a readable JSON file.
List<int> exportBytes(Map<String, Object?> doc) => utf8.encode(const JsonEncoder.withIndent('  ').convert(doc));
