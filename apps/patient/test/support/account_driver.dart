import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/space/space.dart';

/// Stands in for the account in widget tests: answers [answer] (or each of [answers] in turn), counts what was asked.
class FakeAccountService implements AccountService {
  FakeAccountService({AccountLoad? answer, this.answers, this.keeps = true})
    : answer = answer ?? AccountLoaded(account());

  AccountLoad answer;
  List<AccountLoad>? answers;
  bool keeps;
  int loads = 0;
  int kept = 0;
  int signedOut = 0;

  @override
  Future<AccountLoad> load() async {
    loads++;
    final list = answers;
    if (list != null && list.isNotEmpty) return list.removeAt(0);
    return answer;
  }

  @override
  Future<bool> keep() async {
    kept++;
    return keeps;
  }

  @override
  Future<void> signOut() async => signedOut++;

  /// GI-51: how many times the server was told about a session signed out offline.
  int revoked = 0;

  @override
  Future<void> revokePending() async => revoked++;
}

/// An account as the server would describe it.
AccountView account({
  OnboardingStep step = OnboardingStep.basics,
  String? first,
  String? gender,
  SpaceKind? space,
  bool teen = false,
  ParentConsent parent = ParentConsent.notNeeded,
  AccountStatus status = AccountStatus.active,
  DateTime? deletionOn,
  String? holdReason,
  DateTime? blockedUntil,
  EmergencyCard? card,
  String? national = '9876543210',
  ProApplicationState? pro,
}) => AccountView(
  profile: LaunchProfile(
    proApplication: pro,
    firstName: first,
    onboardingStep: step,
    teen: teen,
    parentConsent: parent,
    accountStatus: status,
    deletionScheduledFor: deletionOn,
    suspendedReason: holdReason,
    blockedUntil: blockedUntil,
  ),
  gender: gender,
  space: space,
  card: card,
  national: national,
);

/// A finished account: Priya, her space, setup done.
AccountView doneAccount({EmergencyCard? card}) =>
    account(step: OnboardingStep.done, first: 'Priya', gender: 'woman', space: SpaceKind.her, card: card);
