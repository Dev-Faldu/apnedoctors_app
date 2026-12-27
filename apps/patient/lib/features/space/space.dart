import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;

/// GS6 your space, the welcome (the whole app, decided, 2026-11-29): every person gets a private space, shaped by the
/// gender they chose (a default, never a lock). Her space for girls and women is built first and deepest.
enum SpaceKind {
  her('her'),
  his('his'),
  your('your');

  const SpaceKind(this.server);
  final String server;

  /// The space a gender opens first (About you's server words: woman, man, another, undisclosed).
  static SpaceKind forGender(String? gender) => switch (gender) {
    'woman' => SpaceKind.her,
    'man' => SpaceKind.his,
    _ => SpaceKind.your,
  };
}

/// Where she is right now, in her space. Teens see only the first-period stages and just care.
enum HerStage {
  periods('periods', 'My periods'),
  firstPeriodWaiting('first_period_waiting', 'My first period hasn’t come yet'),
  trying('trying', 'Trying for a baby'),
  pregnant('pregnant', 'Pregnant'),
  afterBirth('after_birth', 'Just had a baby'),
  changing('changing', 'My cycle is changing'),
  justCare('just_care', 'Just care, no tracking');

  const HerStage(this.server, this.label);
  final String server;
  final String label;

  /// Age-right choices: no fertility, pregnancy or menopause stages under 18 (the server checks this too).
  static List<HerStage> forAge({required bool teen}) => teen
      ? const [HerStage.periods, HerStage.firstPeriodWaiting, HerStage.justCare]
      : const [
          HerStage.periods,
          HerStage.trying,
          HerStage.pregnant,
          HerStage.afterBirth,
          HerStage.changing,
          HerStage.justCare,
        ];
}

/// What your space can be about. Teens don't see pregnancy.
enum SpaceTopic {
  periods('periods', 'Periods'),
  pregnancy('pregnancy', 'Pregnancy'),
  mensHealth('mens_health', 'Men’s health'),
  mind('mind', 'Mind'),
  bodyQuestions('body_questions', 'Questions about my body');

  const SpaceTopic(this.server, this.label);
  final String server;
  final String label;

  static List<SpaceTopic> forAge({required bool teen}) =>
      teen ? values.where((t) => t != SpaceTopic.pregnancy).toList() : values;
}

/// The words of each space (sentence case; headlines lowercase, as on Welcome).
abstract final class SpaceCopy {
  static String headline(SpaceKind k) => k == SpaceKind.your ? 'a space\nfor you.' : 'this space\nis yours.';

  static String lede(SpaceKind k, {required String name, required bool teen}) {
    final who = name.trim().isEmpty ? '' : '${name.trim()}, ';
    final line = switch (k) {
      SpaceKind.her =>
        teen
            ? 'from your first period on: a place that’s only yours.'
            : 'from your periods to every stage of life: a place that’s only yours.',
      SpaceKind.his => 'a private place for the things that matter to you.',
      SpaceKind.your => 'a private place, about what you choose.',
    };
    return who.isEmpty ? '${line[0].toUpperCase()}${line.substring(1)}' : '$who$line';
  }

  static String about(SpaceKind k) => switch (k) {
    SpaceKind.her => 'Your periods, your body, your questions.',
    SpaceKind.his => 'The questions you’d rather not ask out loud.',
    SpaceKind.your => 'You choose what it’s about.',
  };
  static String locked({required bool teen}) =>
      'Locked with your face. Never in your family view.${teen ? ' Hidden from your parent too.' : ''}';
  static String doctor(SpaceKind k) => switch (k) {
    SpaceKind.her => 'A woman doctor answers anything. Your name never shows.',
    SpaceKind.his => 'A male doctor answers. Your name never shows.',
    SpaceKind.your => 'A verified doctor answers. Your name never shows.',
  };

  static const open = 'Open my space';
  static const opening = 'Opening';
  static const notNow = 'Not now';
  static const skip = 'Skip for now';
  static const next = 'Continue';
  static const later = 'Later';

  static const whereHeadline = 'where are you\nright now?';
  static const whereWhy = 'Each one changes what you see. Change it any time.';
  static const topicsHeadline = 'what should it\nbe about?';
  static const topicsWhy = 'Pick any. Change them any time.';

  static const readyHeadline = 'your space\nis ready.';
  static const readyWhy = 'It waits for you on Today. Only you can open it.';

  static const consentFirst = 'Agree to your rules first, then open your space.';

  // her space is only for women: confirmed once with UIDAI's Aadhaar offline file (founder, 2026-11-29)
  static const onlyWomen = 'Only women can open it. You confirm it once, privately, with Aadhaar.';
  static const confirmHeadline = 'only for\nwomen.';
  static const confirmWhy =
      'Confirm it once with Aadhaar. We read only that you’re a woman, then delete the file. We never keep your '
      'Aadhaar number.';
  static const confirmSteps = [
    'Open myAadhaar and choose Offline eKYC.',
    'Enter your Aadhaar number and the code UIDAI sends you.',
    'Pick a 4-digit share code, then download the file.',
  ];
  static const openUidai = 'Open myAadhaar';
  static const chooseFile = 'Choose the file';
  static String fileChosen(String name) => name;
  static const shareCodeLabel = 'Your 4-digit share code';
  static const confirm = 'Confirm';
  static const checking = 'Checking';
  static const notWomanHeadline = 'this space is\nfor women.';
  static const notWomanWhy = 'Your Aadhaar says otherwise, so her space stays closed. A space of your own is waiting.';
  static String womanProblem(WomanResult r) => switch (r) {
    WomanResult.identityInUse => 'This Aadhaar has already confirmed another account.',
    WomanResult.notMatching => 'This Aadhaar’s birth year isn’t the one you gave us. Use your own Aadhaar.',
    WomanResult.wrongCode => 'That share code doesn’t open this file. Check the 4 digits you picked.',
    WomanResult.invalid => 'This isn’t a file from UIDAI. Download it again from myAadhaar.',
    WomanResult.stale => 'This file is more than 3 days old. Download a new one from myAadhaar.',
    _ => 'We can’t check it right now. Try again in a minute.',
  };
  static const notSaved = 'That didn’t save. Try again in a moment.';

  /// What the a's choice line says on the gender step, for each choice.
  static String genderNote(String gender) => switch (gender) {
    'woman' => 'A space just for you is waiting.',
    'man' => 'Got it. Everything in ApneDoctors is here for you.',
    'another' => 'You’ll choose what your space is about.',
    _ => 'That’s okay. Your space is still yours.',
  };
}

/// Whether the signed-in person has confirmed with Aadhaar, whether her space opens for them now, and whether the
/// Aadhaar check is at its door (founder, 2026-12-22: "Woman now, Aadhaar soon").
@immutable
class GenderCheck {
  const GenderCheck({required this.checked, required this.woman, bool? opens, this.needsCheck = true})
    : opens = opens ?? woman;
  final bool checked;

  /// Aadhaar said woman (F, or T).
  final bool woman;

  /// Her space opens for them now: Aadhaar said woman, or About you said woman while the check isn't at the door.
  final bool opens;

  /// The Aadhaar check is at the door (true from a server that doesn't say: it was before 2026-12-22).
  final bool needsCheck;

  /// The server's reply, read carefully: a server that doesn't know "opens" answers as it did, Aadhaar only.
  static GenderCheck? fromReply(Object? r) => r is Map
      ? GenderCheck(
          checked: r['checked'] == true,
          woman: r['woman'] == true,
          opens: r['opens'] is bool ? r['opens'] as bool : null,
          needsCheck: r['needs_check'] is bool ? r['needs_check'] as bool : true,
        )
      : null;
}

/// What the server made of an Aadhaar offline file (the verify-woman edge function).
enum WomanResult { woman, notWoman, identityInUse, notMatching, wrongCode, invalid, stale, failed }

/// The server's word as a result. Pure, so it is tested.
WomanResult womanResultFor(Object? word) => switch (word) {
  'woman' => WomanResult.woman,
  'not_woman' => WomanResult.notWoman,
  'identity_in_use' => WomanResult.identityInUse,
  'not_matching' => WomanResult.notMatching,
  'wrong_code' => WomanResult.wrongCode,
  'invalid' => WomanResult.invalid,
  'stale' => WomanResult.stale,
  _ => WomanResult.failed,
};

/// What happened when someone opened or skipped their space.
sealed class SpaceResult {
  const SpaceResult();
}

/// Saved; setup goes on to [nextStep] ('health': the emergency card).
class SpaceSaved extends SpaceResult {
  const SpaceSaved(this.nextStep);
  final String nextStep;
}

/// Refused by the server: [word] is its error word (consent_needed, stage_not_for_age, …).
class SpaceRefused extends SpaceResult {
  const SpaceRefused(this.word);
  final String word;
}

class SpaceFailed extends SpaceResult {
  const SpaceFailed(this.message);
  final String message;
}

/// Talks to the server about a person's space. Screens ask; tests swap in their own.
abstract class SpaceService {
  Future<SpaceResult> open(SpaceKind kind, {HerStage? stage, List<SpaceTopic> topics = const []});
  Future<SpaceResult> skip();

  /// Null when it couldn't be checked.
  Future<GenderCheck?> genderCheck();

  /// Sends UIDAI's file and her share code to the server, which checks UIDAI's signature and keeps only the answer.
  Future<WomanResult> confirmWoman(Uint8List zip, String shareCode);
}

class SupabaseSpaceService implements SpaceService {
  SupabaseSpaceService(this.client, {this.timeout = const Duration(seconds: 15)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<SpaceResult> open(SpaceKind kind, {HerStage? stage, List<SpaceTopic> topics = const []}) =>
      _call('set_my_space', {
        'kind': kind.server,
        'stage': stage?.server,
        'topics': [for (final t in topics) t.server],
      });

  @override
  Future<SpaceResult> skip() => _call('finish_onboarding_step', {'step': 'space'});

  @override
  Future<GenderCheck?> genderCheck() async {
    try {
      return GenderCheck.fromReply(await client.rpc<dynamic>('my_gender_check').timeout(timeout));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<WomanResult> confirmWoman(Uint8List zip, String shareCode) async {
    try {
      final r = await client.functions
          .invoke('verify-woman', body: {'zip': base64Encode(zip), 'shareCode': shareCode})
          .timeout(const Duration(seconds: 40));
      return womanResultFor(r.data is Map ? (r.data as Map)['result'] : null);
    } on FunctionException catch (e) {
      return womanResultFor(e.details is Map ? (e.details as Map)['result'] : null);
    } catch (_) {
      return WomanResult.failed;
    }
  }

  Future<SpaceResult> _call(String fn, Map<String, dynamic> params) async {
    try {
      final r = await client.rpc<dynamic>(fn, params: params).timeout(timeout);
      return spaceResultFromReply(r);
    } on PostgrestException catch (e) {
      return SpaceRefused(e.message);
    } catch (_) {
      return const SpaceFailed(SendCopy.unreachable);
    }
  }
}

/// The server's reply as a result. Pure, so it is tested.
@visibleForTesting
SpaceResult spaceResultFromReply(Object? r) {
  final next = r is Map ? r['next_step'] : null;
  return next is String ? SpaceSaved(next) : const SpaceFailed(SendCopy.unreachable);
}

final spaceServiceProvider = Provider<SpaceService>((ref) => SupabaseSpaceService(ref.read(supabaseProvider)));

/// A file chosen from the phone: its name and bytes.
typedef KycFile = ({String name, Uint8List bytes});

/// Opens the phone's file picker for UIDAI's ZIP. Null when nothing was chosen. Tests swap in their own.
final kycPickerProvider = Provider<Future<KycFile?> Function()>(
  (ref) => () async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['zip']);
      if (f == null) return null;
      return (name: f.name, bytes: await f.readAsBytes());
    } catch (_) {
      return null;
    }
  },
);
