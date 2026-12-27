import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../shared/indian_phone.dart';
import '../card/card.dart';
import '../get_started/door.dart';
import '../launch/launch_state.dart';
import '../launch/launch_store.dart';
import '../mind/mind.dart' show JournalStore;
import '../space/space.dart';

/// The account as the server knows it, read once after signing in and once at launch
/// (docs/product/specs/getting-in.md, sections 4 and 5). Everything here is read through what is already deployed:
/// `my_launch_state()`, the person's own row of `profiles` (gender), `my_space()` and `my_emergency_card()`.
@immutable
class AccountView {
  const AccountView({
    required this.profile,
    this.gender,
    this.space,
    this.card,
    this.national,
    this.careAgreed = true,
    this.lastName,
    this.birthYear,
    this.birthMonth,
  });

  /// The rest of their name, for the medical ID and a doctor's papers; null before About you.
  final String? lastName;

  /// The birth month, when they gave one (an age alone has no month).
  final int? birthYear, birthMonth;

  /// Their yes to care stands (taken back with a deletion request, kept or not: they agree again first, YOU-26).
  final bool careAgreed;

  final LaunchProfile profile;

  /// The ten digits of the number this account signs in with (from the session), for Welcome back.
  final String? national;

  /// 'woman', 'man', 'another' or 'undisclosed'; null before About you.
  final String? gender;

  /// The space they opened; null before that step.
  final SpaceKind? space;
  final EmergencyCard? card;
}

/// Builds the view from the four answers. Pure, so every shape is tested. A missing profile row (an account made a
/// moment ago, before its row existed) reads as a fresh account at About you.
AccountView accountViewFrom({
  Object? launch,
  Object? profileRow,
  Object? space,
  Object? card,
  String? phone,
  Object? careConsent,
}) {
  final profile = launch is Map ? LaunchProfile.fromJson(launch.cast<String, Object?>()) : const LaunchProfile();
  final gender = profileRow is Map && profileRow['gender'] is String ? profileRow['gender'] as String : null;
  Object? row(String k) => profileRow is Map ? profileRow[k] : null;
  SpaceKind? kind;
  if (space is Map) {
    for (final k in SpaceKind.values) {
      if (k.server == space['kind']) kind = k;
    }
  }
  final parsed = phone == null ? null : parseIndianPhone(phone.startsWith('+') ? phone : '+$phone');
  return AccountView(
    profile: profile,
    gender: gender,
    space: kind,
    card: EmergencyCard.fromJson(card),
    national: parsed is PhoneOk ? parsed.national : null,
    // unknown (not asked) counts as agreed; asked and empty means taken back
    careAgreed: careConsent is! List || careConsent.isNotEmpty,
    lastName: row('last_name') is String ? row('last_name')! as String : null,
    birthYear: row('birth_estimated') == true ? null : (row('birth_year') is int ? row('birth_year')! as int : null),
    birthMonth: row('birth_estimated') == true ? null : (row('birth_month') is int ? row('birth_month')! as int : null),
  );
}

/// What asking the server came to.
sealed class AccountLoad {
  const AccountLoad();
}

class AccountLoaded extends AccountLoad {
  const AccountLoaded(this.view);
  final AccountView view;
}

/// The server no longer accepts this session (revoked, expired, the account deleted elsewhere): GI-10.
class AccountGone extends AccountLoad {
  const AccountGone();
}

/// Offline, slow or down: decide from what the phone saved (GI-11), or offer Try again after a code (GI-114).
class AccountUnreachable extends AccountLoad {
  const AccountUnreachable();
}

/// Talks to the account. Tests swap in their own.
abstract class AccountService {
  Future<AccountLoad> load();

  /// `keep_my_account()`: cancels a scheduled deletion (GI-13). True when the server said yes.
  Future<bool> keep();

  /// Signs out on this phone. The session is deleted here first, then the server is told if it can be (GI-51).
  Future<void> signOut();

  /// GI-51: tells the server to end a session that was signed out while offline, once it can be reached. Quiet: a
  /// failure keeps it for next time; a session the server no longer knows is done.
  Future<void> revokePending();
}

class SupabaseAccountService implements AccountService {
  SupabaseAccountService(this.client, {this.timeout = const Duration(seconds: 8), this.store});
  final SupabaseClient client;

  /// Where a session signed out offline waits to be ended on the server (GI-51).
  final LaunchStore? store;

  /// One try, then the caller decides (GI-66, GI-114).
  final Duration timeout;

  @override
  Future<AccountLoad> load() async {
    final user = client.auth.currentUser;
    if (user == null) return const AccountGone();
    try {
      final answers = await Future.wait<Object?>([
        client.rpc<dynamic>('my_launch_state'),
        client
            .from('profiles')
            .select('gender, last_name, birth_year, birth_month, birth_estimated')
            .eq('id', user.id)
            .maybeSingle(),
        client.rpc<dynamic>('my_space'),
        client.rpc<dynamic>('my_emergency_card'),
        client.from('consents').select('purpose').eq('purpose', 'care').isFilter('withdrawn_at', null),
      ]).timeout(timeout);
      return AccountLoaded(
        accountViewFrom(
          launch: answers[0],
          profileRow: answers[1],
          space: answers[2],
          card: answers[3],
          phone: user.phone,
          careConsent: answers[4],
        ),
      );
    } on PostgrestException catch (e) {
      return accountLoadFor(e);
    } on AuthException {
      return const AccountGone();
    } catch (_) {
      return const AccountUnreachable();
    }
  }

  @override
  Future<bool> keep() async {
    try {
      await client.rpc<dynamic>('keep_my_account').timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    final token = client.auth.currentSession?.accessToken;
    try {
      await client.auth.signOut(scope: SignOutScope.local).timeout(timeout);
    } catch (_) {
      // gotrue deletes the session on this phone before it calls the server, so offline still signs out here; the
      // server is told when it can be reached (GI-51)
      if (token != null) await store?.setPendingRevoke(token);
    }
  }

  @override
  Future<void> revokePending() async {
    final s = store;
    final token = s?.pendingRevoke;
    if (s == null || token == null) return;
    try {
      await client.auth.admin.signOut(token, scope: SignOutScope.local).timeout(timeout);
      await s.setPendingRevoke(null);
    } on AuthException catch (e) {
      // the server no longer takes it (it ended, or its hour ran out): nothing left to tell
      if (e.statusCode == '401' || e.statusCode == '403' || e.statusCode == '404') await s.setPendingRevoke(null);
    } catch (_) {
      // still offline: next time
    }
  }
}

/// A refusal from the database, as an [AccountLoad]. `42501` is `my_launch_state`'s "Sign in first."; a JWT the
/// server won't take is gone too. Anything else is treated as "can't reach it right now", never as signed out.
AccountLoad accountLoadFor(PostgrestException e) {
  final m = e.message.toLowerCase();
  if (e.code == '42501' || e.code == 'PGRST301' || e.code == 'PGRST303' || m.contains('jwt')) {
    return const AccountGone();
  }
  return const AccountUnreachable();
}

final accountServiceProvider = Provider<AccountService>((ref) {
  try {
    return SupabaseAccountService(ref.read(supabaseProvider), store: _storeOrNull(ref));
  } catch (_) {
    return const UnreachableAccountService(); // the backend hasn't started (tests, or a broken install)
  }
});

/// When there is no backend at all: the account simply can't be reached, nothing more.
class UnreachableAccountService implements AccountService {
  const UnreachableAccountService();

  @override
  Future<AccountLoad> load() async => const AccountUnreachable();

  @override
  Future<bool> keep() async => false;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> revokePending() async {}
}

/// Where someone lands once the account has answered.
@immutable
sealed class Landing {
  const Landing();
}

/// GI-16: the account has an under-13 block.
class LandTooYoung extends Landing {
  const LandTooYoung(this.until);
  final DateTime until;
}

/// GI-14
class LandOnHold extends Landing {
  const LandOnHold(this.reason);
  final String? reason;
}

/// GI-13
class LandDeletion extends Landing {
  const LandDeletion(this.on);
  final DateTime on;
}

/// GI-05, GI-06, GI-07: setup's first missing step.
class LandStep extends Landing {
  const LandStep(this.step);
  final OnboardingStep step;
}

/// Setup done. [alreadyHad]: they came in by Get started with a number that already had an account (GI-33).
class LandToday extends Landing {
  const LandToday({this.alreadyHad = false});
  final bool alreadyHad;
}

/// Where the account says to go. Pure, so every row is tested. The order matches the launch router's: the block,
/// the account's status, then setup.
Landing landingFor(LaunchProfile p, {required Door door, required DateTime now, bool careAgreed = true}) {
  final blocked = p.blockedUntil;
  if (blocked != null && blocked.isAfter(now)) return LandTooYoung(blocked);
  if (p.accountStatus == AccountStatus.suspended) return LandOnHold(p.suspendedReason);
  final on = p.deletionScheduledFor;
  if (p.accountStatus == AccountStatus.deletionScheduled && on != null && on.isAfter(now)) return LandDeletion(on);
  // their yes to care was taken back (and the account kept): they agree again before anything is used (YOU-26)
  const afterRules = {OnboardingStep.space, OnboardingStep.health, OnboardingStep.notifications, OnboardingStep.done};
  if (!careAgreed && afterRules.contains(p.onboardingStep)) return const LandStep(OnboardingStep.dataConsent);
  if (p.onboardingStep != OnboardingStep.done) return LandStep(p.onboardingStep);
  return LandToday(alreadyHad: door == Door.getStarted);
}

/// An account the code just made, or one nobody set up (G6): no name, no birth, no partner application, setup at its
/// first step. Sign in offers setup for it, and the server forgets it a day after (`sweep_unset_accounts`, G6-02).
bool noSetupYet(LaunchProfile p) =>
    p.onboardingStep == OnboardingStep.basics &&
    (p.firstName?.trim().isEmpty ?? true) &&
    p.proApplication == null &&
    p.accountStatus == AccountStatus.active;

/// The server's name for a setup step, as this phone keeps it.
String stepWire(OnboardingStep s) => switch (s) {
  OnboardingStep.basics => 'basics',
  OnboardingStep.parent => 'parent',
  OnboardingStep.dataConsent => 'data_consent',
  OnboardingStep.space => 'space',
  OnboardingStep.health => 'health',
  OnboardingStep.notifications => 'notifications',
  OnboardingStep.done => 'done',
};

/// Brings this phone's copies in step with the account (GI-115): the setup step, who they are (name, gender, space,
/// teen), and the emergency card. The account's card wins when it has one; with none there, a card made on this
/// phone stays (it is theirs: signing out clears everything personal, GI-116).
Future<void> applyAccount(LaunchStore store, AccountView v) async {
  final p = v.profile;
  await store.setOnboardingStep(stepWire(p.onboardingStep));
  if (p.onboardingStep == OnboardingStep.basics) {
    // About you resumes with whatever this phone kept (GI-05)
    await store.setBasicsDraft(store.basicsDraft ?? '{}');
  } else {
    await store.setBasicsDraft(null);
  }
  final first = p.firstName;
  if (first != null && first.trim().isNotEmpty) {
    // what this phone already knows from About you (the whole name, the birth month) stays unless the account says more
    Map<Object?, Object?> had = const {};
    try {
      final j = jsonDecode(store.savedBasics ?? '{}');
      if (j is Map) had = j;
    } catch (_) {}
    final last = v.lastName?.trim() ?? '';
    final y = v.birthYear, m = v.birthMonth;
    await store.setSavedBasics(
      jsonEncode({
        'first': first,
        'gender': ?v.gender,
        'teen': p.teen,
        if (v.space != null) 'space': v.space!.server,
        if (last.isNotEmpty) 'full': '${first.trim()} $last' else if (had['full'] is String) 'full': had['full'],
        if (y != null && m != null)
          'birth': '$y-${m.toString().padLeft(2, '0')}'
        else if (had['birth'] is String)
          'birth': had['birth'],
        if (had['age'] is int) 'age': had['age'],
      }),
    );
  }
  final card = v.card;
  if (card != null) await store.setEmergencyCard(card.encode());
  await store.setPendingCode(null);
}

/// Everything personal this phone kept, gone (GI-50, GI-116). The phone's own flags stay: opened before, and an
/// under-13 lock (GI-41).
Future<void> clearPhone(LaunchStore store, [JournalStore? journal]) async {
  await journal?.clear();
  await store.setPendingCode(null);
  await store.setBasicsDraft(null);
  await store.setOnboardingStep(null);
  await store.setSavedBasics(null);
  await store.setEmergencyCard(null);
  await store.setAssistantOff(false);
  await store.setProKind(null);
  await store.setCupAt(null);
  await store.setMedGaps(null);
  await store.setGapAt(null);
  await store.setSetupDraft(null);
  await store.setKeptReads(null);
}

// ---- the remembered account (Welcome back) --------------------------------------------------------------------

/// The account this phone remembers for Welcome back: a first name and the number (GI-118: kept in secure storage,
/// only ever shown masked).
@immutable
class Remembered {
  const Remembered({required this.first, required this.national});
  final String first;

  /// The ten digits.
  final String national;

  PhoneOk get phone => PhoneOk(national);

  /// `+91 98•••••210`
  String get masked => phone.masked;

  String encode() => jsonEncode({'first': first, 'national': national});

  static Remembered? decode(String? s) {
    if (s == null) return null;
    try {
      final m = jsonDecode(s);
      if (m is! Map || m['national'] is! String) return null;
      final n = m['national'] as String;
      if (parseIndianPhone(n) is! PhoneOk) return null;
      return Remembered(first: m['first'] is String ? m['first'] as String : '', national: n);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) => other is Remembered && other.first == first && other.national == national;

  @override
  int get hashCode => Object.hash(first, national);
}

/// Where the remembered account lives. On phones: the Keychain / Android Keystore (flutter_secure_storage).
abstract class AccountMemory {
  Future<Remembered?> read();
  Future<void> write(Remembered r);
  Future<void> forget();
}

class SecureAccountMemory implements AccountMemory {
  SecureAccountMemory([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;
  static const key = 'apnedoctors.remembered';

  @override
  Future<Remembered?> read() async {
    try {
      return Remembered.decode(await _storage.read(key: key));
    } catch (_) {
      return null; // a locked or reset keystore: nothing remembered, never a crash
    }
  }

  @override
  Future<void> write(Remembered r) async {
    try {
      await _storage.write(key: key, value: r.encode());
    } catch (_) {}
  }

  @override
  Future<void> forget() async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }
}

class MemoryAccountMemory implements AccountMemory {
  MemoryAccountMemory([this.value]);
  Remembered? value;

  @override
  Future<Remembered?> read() async => value;

  @override
  Future<void> write(Remembered r) async => value = r;

  @override
  Future<void> forget() async => value = null;
}

final accountMemoryProvider = Provider<AccountMemory>((ref) => MemoryAccountMemory());

/// What was remembered when the app started (read before the first frame, in main).
final rememberedAtLaunchProvider = Provider<Remembered?>((ref) => null);

/// The remembered account, kept in step with its storage.
class RememberedNotifier extends Notifier<Remembered?> {
  @override
  Remembered? build() => ref.read(rememberedAtLaunchProvider);

  Future<void> remember(Remembered r) async {
    state = r;
    await ref.read(accountMemoryProvider).write(r);
  }

  /// "Not you? Remove" and "Sign out and forget me" (GI-52).
  Future<void> forget() async {
    state = null;
    await ref.read(accountMemoryProvider).forget();
  }
}

final rememberedProvider = NotifierProvider<RememberedNotifier, Remembered?>(RememberedNotifier.new);

/// Whether the account could be reached at the last try: null not asked yet, false offline (Today says so, GI-11).
class AccountReachNotifier extends Notifier<bool?> {
  @override
  bool? build() => null;

  void set(bool? reached) => state = reached;
}

final accountReachProvider = NotifierProvider<AccountReachNotifier, bool?>(AccountReachNotifier.new);

/// Get started found an account already on this number, so it signed them in (GI-33): Today says so once.
class AlreadyHadNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool had) => state = had;
}

final alreadyHadProvider = NotifierProvider<AlreadyHadNotifier, bool>(AlreadyHadNotifier.new);

LaunchStore? _storeOrNull(Ref ref) {
  try {
    return ref.read(launchStoreProvider);
  } catch (_) {
    return null;
  }
}
