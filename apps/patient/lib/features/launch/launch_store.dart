import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A code that was sent and not yet entered, kept so closing the app doesn't lose it (GI-29). Lives 10 minutes.
class PendingCode {
  const PendingCode({required this.e164, required this.sentAt, this.sends = 1, this.door = 'get_started'});
  final String e164;
  final DateTime sentAt;
  final int sends;

  /// Which door asked for it (`Door.wire`): reopened, the code screen keeps that door's words, and Sign in never
  /// creates an account.
  final String door;

  bool get signIn => door == 'sign_in';

  Map<String, Object> toJson() => {
    'phone': e164,
    'sentAt': sentAt.millisecondsSinceEpoch,
    'sends': sends,
    if (door != 'get_started') 'door': door,
  };

  static PendingCode? fromJson(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return PendingCode(
        e164: m['phone'] as String,
        sentAt: DateTime.fromMillisecondsSinceEpoch(m['sentAt'] as int),
        sends: (m['sends'] as int?) ?? 1,
        door: m['door'] is String ? m['door'] as String : 'get_started',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Remembers what this device needs at launch: whether ApneDoctors has opened before, and a code waiting to be typed.
abstract class LaunchStore {
  bool get openedBefore;

  /// Marked once Welcome is shown (GI-01): someone who closes the app mid-opening sees it again.
  Future<void> markOpened();

  PendingCode? get pendingCode;

  /// Null forgets it (verified, or the number changed).
  Future<void> setPendingCode(PendingCode? code);

  /// About you, part-way through (JSON, see `BasicsDraft`): what was typed and where they were, so closing the app
  /// loses nothing (GI-05, GI-64). Null once it is saved.
  String? get basicsDraft;
  Future<void> setBasicsDraft(String? json);

  /// Under 13 on this phone: See you at 13 at every launch until then (GI-16, GI-41).
  DateTime? get under13Until;
  Future<void> setUnder13Until(DateTime? until);

  /// Where onboarding stands, as the server last said ('data_consent', 'parent', 'health', …), so a signed-in launch
  /// opens the right screen (GI-05). Null: not known on this phone.
  String? get onboardingStep;
  Future<void> setOnboardingStep(String? step);

  /// Who you are, once About you is saved (JSON: first, gender, teen): which space welcomes you, and how (GS6).
  String? get savedBasics;
  Future<void> setSavedBasics(String? json);

  /// Your emergency card (JSON, see `EmergencyCard`), kept on the phone so it works without internet (GS7).
  String? get emergencyCard;

  /// "Use the assistant" turned off in You, on this phone (YOU-08).
  bool get assistantOff;
  Future<void> setAssistantOff(bool off);
  Future<void> setEmergencyCard(String? json);

  /// The kind of partner chosen on "join as a partner" ('doctor', 'pharmacy', 'lab', 'hospital'): the partner path
  /// resumes there (PR-02, PR-18). Null: the patient path.
  String? get proKind;
  Future<void> setProKind(String? kind);

  /// When she said a cup went in today (her space, HD-01), for its private 8-hour nudge on this phone. Null: none.
  DateTime? get cupAt;
  Future<void> setCupAt(DateTime? at);

  /// The gaps between drops or puffs a person set from what their doctor told them (MD8-set), as JSON (medicine key →
  /// seconds), on this phone only. Cleared on sign out.
  String? get medGaps;
  Future<void> setMedGaps(String? json);

  /// When a drop or puff gap they started ends (MD8), for its one reminder in private words. Null: none running.
  DateTime? get gapAt;
  Future<void> setGapAt(DateTime? at);

  /// Setup after your rules, as far as it got (JSON, see `LiveSetup`): what they told us on G8 and G9, their day, and
  /// the screen they were on, so closing the app loses nothing. Cleared on sign out.
  String? get setupDraft;
  Future<void> setSetupDraft(String? json);

  /// The last answers of the reads Today needs (TODAY-02: visits, medicines, plans), exactly as the server sent them,
  /// with when (JSON, see `KeptReads`), so a phone opened offline shows the last read, marked with its time. Cleared on
  /// sign out.
  String? get keptReads;
  Future<void> setKeptReads(String? json);

  /// GI-51: a session signed out while offline, as its access token, so the server can be told to end it once the
  /// phone is back online. Kept through sign out on purpose (that's when it's set); cleared once the server is told.
  String? get pendingRevoke;
  Future<void> setPendingRevoke(String? token);

  /// How the app looks on this phone (PF5): 'day', 'night' or 'auto' (follows the phone); null: never chosen (auto).
  /// A choice about the phone, not the person: kept on sign out.
  String? get look;
  Future<void> setLook(String? look);

  /// Motion stopped in the app even when the phone's own setting leaves it on (PF5). Kept on sign out.
  bool get reduceMotion;
  Future<void> setReduceMotion(bool on);
}

class PrefsLaunchStore implements LaunchStore {
  PrefsLaunchStore(this._prefs);
  final SharedPreferences _prefs;

  static const key = 'apnedoctors.opened_before';

  @override
  bool get openedBefore => _prefs.getBool(key) ?? false;

  @override
  Future<void> markOpened() => _prefs.setBool(key, true);

  static const pendingKey = 'apnedoctors.pending_code';

  @override
  PendingCode? get pendingCode => PendingCode.fromJson(_prefs.getString(pendingKey));

  @override
  Future<void> setPendingCode(PendingCode? code) =>
      code == null ? _prefs.remove(pendingKey) : _prefs.setString(pendingKey, jsonEncode(code.toJson()));

  static const draftKey = 'apnedoctors.basics_draft';

  @override
  String? get basicsDraft => _prefs.getString(draftKey);

  @override
  Future<void> setBasicsDraft(String? json) =>
      json == null ? _prefs.remove(draftKey) : _prefs.setString(draftKey, json);

  static const under13Key = 'apnedoctors.under13_until';

  @override
  DateTime? get under13Until {
    final ms = _prefs.getInt(under13Key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  @override
  Future<void> setUnder13Until(DateTime? until) =>
      until == null ? _prefs.remove(under13Key) : _prefs.setInt(under13Key, until.millisecondsSinceEpoch);

  static const stepKey = 'apnedoctors.onboarding_step';

  @override
  String? get onboardingStep => _prefs.getString(stepKey);

  @override
  Future<void> setOnboardingStep(String? step) =>
      step == null ? _prefs.remove(stepKey) : _prefs.setString(stepKey, step);

  static const basicsKey = 'apnedoctors.saved_basics';

  @override
  String? get savedBasics => _prefs.getString(basicsKey);

  @override
  Future<void> setSavedBasics(String? json) =>
      json == null ? _prefs.remove(basicsKey) : _prefs.setString(basicsKey, json);

  static const cardKey = 'apnedoctors.emergency_card';

  @override
  String? get emergencyCard => _prefs.getString(cardKey);

  @override
  Future<void> setEmergencyCard(String? json) =>
      json == null ? _prefs.remove(cardKey) : _prefs.setString(cardKey, json);

  static const assistantKey = 'apnedoctors.assistant-off';

  @override
  bool get assistantOff => _prefs.getBool(assistantKey) ?? false;

  @override
  Future<void> setAssistantOff(bool off) => off ? _prefs.setBool(assistantKey, true) : _prefs.remove(assistantKey);

  static const proKey = 'apnedoctors.pro-kind';

  @override
  String? get proKind => _prefs.getString(proKey);

  @override
  Future<void> setProKind(String? kind) => kind == null ? _prefs.remove(proKey) : _prefs.setString(proKey, kind);

  static const cupKey = 'apnedoctors.cup-at';

  @override
  DateTime? get cupAt => DateTime.tryParse(_prefs.getString(cupKey) ?? '')?.toUtc();

  @override
  Future<void> setCupAt(DateTime? at) =>
      at == null ? _prefs.remove(cupKey) : _prefs.setString(cupKey, at.toUtc().toIso8601String());

  static const gapsKey = 'apnedoctors.med-gaps';
  static const gapAtKey = 'apnedoctors.gap-at';

  @override
  String? get medGaps => _prefs.getString(gapsKey);

  @override
  Future<void> setMedGaps(String? json) => json == null ? _prefs.remove(gapsKey) : _prefs.setString(gapsKey, json);

  @override
  DateTime? get gapAt => DateTime.tryParse(_prefs.getString(gapAtKey) ?? '')?.toUtc();

  @override
  Future<void> setGapAt(DateTime? at) =>
      at == null ? _prefs.remove(gapAtKey) : _prefs.setString(gapAtKey, at.toUtc().toIso8601String());

  static const setupKey = 'apnedoctors.setup-draft';

  @override
  String? get setupDraft => _prefs.getString(setupKey);

  @override
  Future<void> setSetupDraft(String? json) => json == null ? _prefs.remove(setupKey) : _prefs.setString(setupKey, json);

  static const keptKey = 'apnedoctors.kept-reads';

  @override
  String? get keptReads => _prefs.getString(keptKey);

  @override
  Future<void> setKeptReads(String? json) => json == null ? _prefs.remove(keptKey) : _prefs.setString(keptKey, json);

  static const revokeKey = 'apnedoctors.pending-revoke';

  @override
  String? get pendingRevoke => _prefs.getString(revokeKey);

  @override
  Future<void> setPendingRevoke(String? token) =>
      token == null ? _prefs.remove(revokeKey) : _prefs.setString(revokeKey, token);

  static const lookKey = 'apnedoctors.look';
  static const motionKey = 'apnedoctors.reduce-motion';

  @override
  String? get look => _prefs.getString(lookKey);

  @override
  Future<void> setLook(String? look) => look == null ? _prefs.remove(lookKey) : _prefs.setString(lookKey, look);

  @override
  bool get reduceMotion => _prefs.getBool(motionKey) ?? false;

  @override
  Future<void> setReduceMotion(bool on) => _prefs.setBool(motionKey, on);
}

class MemoryLaunchStore implements LaunchStore {
  MemoryLaunchStore({this.openedBefore = false});

  @override
  bool openedBefore;

  @override
  Future<void> markOpened() async => openedBefore = true;

  @override
  PendingCode? pendingCode;

  @override
  Future<void> setPendingCode(PendingCode? code) async => pendingCode = code;

  @override
  String? basicsDraft;

  @override
  Future<void> setBasicsDraft(String? json) async => basicsDraft = json;

  @override
  DateTime? under13Until;

  @override
  Future<void> setUnder13Until(DateTime? until) async => under13Until = until;

  @override
  String? onboardingStep;

  @override
  Future<void> setOnboardingStep(String? step) async => onboardingStep = step;

  @override
  String? savedBasics;

  @override
  Future<void> setSavedBasics(String? json) async => savedBasics = json;

  @override
  String? emergencyCard;

  @override
  Future<void> setEmergencyCard(String? json) async => emergencyCard = json;

  @override
  bool assistantOff = false;

  @override
  Future<void> setAssistantOff(bool off) async => assistantOff = off;

  @override
  String? proKind;

  @override
  Future<void> setProKind(String? kind) async => proKind = kind;

  @override
  DateTime? cupAt;

  @override
  Future<void> setCupAt(DateTime? at) async => cupAt = at;

  @override
  String? medGaps;

  @override
  Future<void> setMedGaps(String? json) async => medGaps = json;

  @override
  DateTime? gapAt;

  @override
  Future<void> setGapAt(DateTime? at) async => gapAt = at;

  @override
  String? setupDraft;

  @override
  Future<void> setSetupDraft(String? json) async => setupDraft = json;

  @override
  String? keptReads;

  @override
  Future<void> setKeptReads(String? json) async => keptReads = json;

  @override
  String? pendingRevoke;

  @override
  Future<void> setPendingRevoke(String? token) async => pendingRevoke = token;

  @override
  String? look;

  @override
  Future<void> setLook(String? look) async => this.look = look;

  @override
  bool reduceMotion = false;

  @override
  Future<void> setReduceMotion(bool on) async => reduceMotion = on;
}

final launchStoreProvider = Provider<LaunchStore>((ref) => MemoryLaunchStore());

/// Which opening this launch shows. Decided once per cold start, before the store is updated.
enum LaunchKind { firstOpen, returning }

final launchKindProvider = Provider<LaunchKind>((ref) => throw UnimplementedError('override in main'));
