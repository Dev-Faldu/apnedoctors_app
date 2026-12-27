import 'dart:typed_data';

import 'package:clock/clock.dart';

import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

/// One account on a stand-in server, for journey tests: every screen reads and writes the same state, in the server's
/// own setup order (basics → parent → data_consent → space → health → notifications → done), with its own refusals.
/// Each `as…` getter is the stand-in for one of the app's services, all bound to this one account.
///
/// [down] is the network gone: every call fails the way the real service says it does, and nothing on the server
/// changes. [log] keeps every call in order, so a test can say exactly what reached the server.
class JourneyServer {
  JourneyServer({this.code = '482913'});

  /// The code the text would carry.
  final String code;

  bool down = false;
  final log = <String>[];

  // the account
  String? phone;

  /// Whether the last code asked for may make an account (Get started) or not (Sign in, GI-34).
  bool mayCreate = true;
  bool exists = false;
  bool signedIn = false;
  String? first;
  String? last;
  Gender? gender;
  Birth? birth;
  bool teen = false;
  OnboardingStep step = OnboardingStep.basics;
  ParentConsent parentConsent = ParentConsent.notNeeded;
  PhoneOk? parentPhone;
  DateTime? blockedUntil;
  bool cared = false;
  ({bool improve, bool research})? uses;
  bool aadhaarChecked = false;
  SpaceKind? space;
  EmergencyCard? card;
  NotifyChoices? notify;
  bool? osAllowed;

  /// The teen's parent says yes on their own phone (GS4).
  void parentSaysYes() {
    parentConsent = ParentConsent.granted;
    if (step == OnboardingStep.parent) step = OnboardingStep.dataConsent;
  }

  /// The account as `my_launch_state` and friends describe it.
  AccountView get view => AccountView(
    profile: LaunchProfile(
      firstName: first,
      onboardingStep: step,
      teen: teen,
      parentConsent: parentConsent,
      blockedUntil: blockedUntil,
    ),
    gender: gender?.server,
    space: space,
    card: card,
    national: phone,
    careAgreed: cared || step.index < OnboardingStep.dataConsent.index,
  );

  late final PhoneCodeSender asSender = _Sender(this);
  late final CodeVerifier asVerifier = _Verifier(this);
  late final AccountService asAccount = _Account(this);
  late final BasicsSaver asBasics = _Basics(this);
  late final ParentService asParent = _Parent(this);
  late final ConsentSaver asConsent = _Consent(this);
  late final SpaceService asSpace = _Space(this);
  late final CardService asCard = _Card(this);
  late final NotifyService asNotify = _Notify(this);
}

String wire(OnboardingStep s) => switch (s) {
  OnboardingStep.basics => 'basics',
  OnboardingStep.parent => 'parent',
  OnboardingStep.dataConsent => 'data_consent',
  OnboardingStep.space => 'space',
  OnboardingStep.health => 'health',
  OnboardingStep.notifications => 'notifications',
  OnboardingStep.done => 'done',
};

class _Sender implements PhoneCodeSender {
  _Sender(this.s);
  final JourneyServer s;

  @override
  Future<SendResult> send(PhoneOk phone, {bool create = true}) async {
    s.log.add('send ${phone.national}${create ? '' : ' (sign in)'}');
    if (s.down) return const SendFailed(SendCopy.unreachable);
    s
      ..phone = phone.national
      ..mayCreate = create;
    return const CodeSent(); // Sign in answers the same whether the number has an account or not (GI-34)
  }
}

class _Verifier implements CodeVerifier {
  _Verifier(this.s);
  final JourneyServer s;

  @override
  Future<VerifyResult> verify(PhoneOk phone, String code) async {
    s.log.add('verify $code');
    if (s.down) return const VerifyFailed(SendCopy.unreachable);
    // Sign in never makes an account: a number without one has no code to match (GI-34, GI-113)
    if (code != s.code || (!s.exists && !s.mayCreate)) return const VerifyRejected();
    s.exists = true;
    s.signedIn = true;
    s.phone = phone.national;
    return const Verified();
  }
}

class _Account implements AccountService {
  _Account(this.s);
  final JourneyServer s;

  @override
  Future<AccountLoad> load() async {
    s.log.add('load');
    if (s.down) return const AccountUnreachable();
    if (!s.signedIn) return const AccountGone();
    return AccountLoaded(s.view);
  }

  @override
  Future<bool> keep() async => !s.down;

  @override
  Future<void> signOut() async {
    s.log.add('sign out');
    s.signedIn = false;
  }

  @override
  Future<void> revokePending() async {}
}

class _Basics implements BasicsSaver {
  _Basics(this.s);
  final JourneyServer s;

  @override
  Future<SaveResult> save(Basics basics) async {
    s.log.add('set_basics');
    if (s.down) return const SaveFailed(SendCopy.unreachable);
    final years = ageFrom(basics.birth, istToday(clock.now()));
    if (years < AgeRules.minimum) {
      // nothing about a child is kept; the account waits a day (GI-41)
      s.blockedUntil = clock.now().add(const Duration(hours: 24));
      return const TooYoung();
    }
    if (basics.firstName == null) return const SaveRefused(Refusal.nameNeeded);
    s
      ..first = basics.firstName
      ..last = basics.lastName
      ..gender = basics.gender
      ..birth = basics.birth
      ..teen = years < 18
      ..parentConsent = years < 18 ? ParentConsent.needed : ParentConsent.notNeeded
      ..step = years < 18 ? OnboardingStep.parent : OnboardingStep.dataConsent;
    return Saved(nextStep: wire(s.step), teen: s.teen);
  }

  @override
  Future<void> signOut() async {
    s.log.add('sign out');
    s.signedIn = false;
  }
}

class _Parent implements ParentService {
  _Parent(this.s);
  final JourneyServer s;

  ParentState get _state => switch (s.parentConsent) {
    ParentConsent.notNeeded => ParentState.notNeeded,
    ParentConsent.needed => ParentState.needed,
    ParentConsent.pending => ParentState.pending,
    ParentConsent.granted => ParentState.granted,
    ParentConsent.declined => ParentState.declined,
    ParentConsent.expired => ParentState.expired,
  };

  @override
  Future<AskResult> ask(PhoneOk parent) async {
    s.log.add('ask parent ${parent.national}');
    if (s.down) return const AskFailed(SendCopy.unreachable);
    if (parent.national == s.phone) return const AskRefused(AskRefusal.ownNumber);
    if (!s.teen) return const AskRefused(AskRefusal.notTeen);
    s
      ..parentPhone = parent
      ..parentConsent = ParentConsent.pending;
    return const Asked();
  }

  @override
  Future<ParentStatus?> status() async {
    if (s.down) return null;
    return ParentStatus(state: _state, parent: s.parentPhone);
  }

  @override
  Future<List<ParentRequest>?> pending() async => s.down ? null : const [];

  @override
  Future<AnswerResult> answer(String requestId, {required bool approve}) async => const AnswerClosed();
}

class _Consent implements ConsentSaver {
  _Consent(this.s);
  final JourneyServer s;

  @override
  Future<ConsentResult> agree({required String noticeVersion, required bool improve, required bool research}) async {
    s.log.add('agree_to_care');
    if (s.down) return const ConsentFailed(SendCopy.unreachable);
    if (s.step == OnboardingStep.basics) return const NeedsBasics();
    if (s.teen && s.parentConsent != ParentConsent.granted) return const NeedsParent();
    s
      ..cared = true
      ..uses = (improve: improve, research: research);
    if (s.step.index <= OnboardingStep.dataConsent.index) s.step = OnboardingStep.space;
    return Agreed(wire(s.step));
  }
}

class _Space implements SpaceService {
  _Space(this.s);
  final JourneyServer s;

  SpaceResult _move() {
    if (s.step == OnboardingStep.space) s.step = OnboardingStep.health;
    return SpaceSaved(wire(s.step));
  }

  @override
  Future<SpaceResult> open(SpaceKind kind, {HerStage? stage, List<SpaceTopic> topics = const []}) async {
    s.log.add('set_my_space ${kind.server}');
    if (s.down) return const SpaceFailed(SendCopy.unreachable);
    if (!s.cared) return const SpaceRefused('consent_needed');
    if (kind == SpaceKind.her && !s.aadhaarChecked) return const SpaceRefused('her_needs_check');
    s.space = kind;
    return _move();
  }

  @override
  Future<SpaceResult> skip() async {
    s.log.add('skip space');
    if (s.down) return const SpaceFailed(SendCopy.unreachable);
    if (!s.cared) return const SpaceRefused('consent_needed');
    return _move();
  }

  @override
  Future<GenderCheck?> genderCheck() async {
    s.log.add('my_gender_check');
    if (s.down) return null;
    return GenderCheck(checked: s.aadhaarChecked, woman: s.aadhaarChecked && s.gender == Gender.woman);
  }

  @override
  Future<WomanResult> confirmWoman(Uint8List zip, String shareCode) async {
    s.log.add('verify-woman');
    if (s.down) return WomanResult.failed;
    s.aadhaarChecked = true;
    return s.gender == Gender.woman ? WomanResult.woman : WomanResult.notWoman;
  }
}

class _Card implements CardService {
  _Card(this.s);
  final JourneyServer s;

  @override
  Future<CardResult> save(EmergencyCard card) async {
    s.log.add('save_emergency_card');
    if (s.down) return const CardFailed(CardCopy.notSaved);
    if (!s.cared) return const CardRefused('consent_needed');
    s.card = card;
    if (s.step == OnboardingStep.health) s.step = OnboardingStep.notifications;
    return CardSaved(wire(s.step));
  }

  @override
  Future<EmergencyCard?> load() async => s.down ? null : s.card;
}

class _Notify implements NotifyService {
  _Notify(this.s);
  final JourneyServer s;

  @override
  Future<NotifyResult> save(NotifyChoices c, {required bool osAllowed}) async {
    s.log.add('save_notification_choices');
    if (s.down) return const NotifyFailed(NotifyCopy.notSaved);
    s
      ..notify = c
      ..osAllowed = osAllowed;
    if (s.step == OnboardingStep.notifications) s.step = OnboardingStep.done;
    return NotifySaved(wire(s.step));
  }
}
