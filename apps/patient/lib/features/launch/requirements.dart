// What the server asks of every app before anything else (GI-15, X13, X14): the oldest version that is still safe to
// use, and a pause the team set for planned work (`public.app_requirements()`, readable signed in or not). Read once at
// launch and again on Check again; when it can't be read the app opens as usual (never blocked for being offline).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backend/backend.dart';
import 'launch_state.dart';

/// This build's version, kept equal to `version:` in pubspec.yaml (a test reads it and fails if they differ).
const thisAppVersion = AppVersion(0, 1, 0);

/// What the server answered.
class AppRequirements {
  const AppRequirements({this.min, this.pausedUntil});

  /// The oldest version still safe on this phone's platform; null when the server names none for it.
  final AppVersion? min;

  /// The end of a pause the team set; null when nothing is paused.
  final DateTime? pausedUntil;
}

/// `app_requirements()` as it comes back, for this phone's platform (iOS or Android; any other reads Android's).
AppRequirements requirementsFrom(Map<String, dynamic> m, {TargetPlatform? platform}) {
  final p = platform ?? defaultTargetPlatform;
  final versions = m['min_version'];
  final key = p == TargetPlatform.iOS || p == TargetPlatform.macOS ? 'ios' : 'android';
  final min = versions is Map ? AppVersion.tryParse(versions[key]?.toString()) : null;
  final pause = m['maintenance'];
  final until = pause is Map ? DateTime.tryParse(pause['until']?.toString() ?? '') : null;
  return AppRequirements(min: min, pausedUntil: until);
}

/// Where the app stands against what the server asks.
sealed class Requirement {
  const Requirement();
}

/// Nothing stops it: the app opens as usual.
class RequirementsMet extends Requirement {
  const RequirementsMet();
}

/// This version is older than the oldest still safe (X13): nothing else opens until it's updated.
class NeedsUpdate extends Requirement {
  const NeedsUpdate(this.min);
  final AppVersion min;
}

/// The team paused ApneDoctors for planned work until [until] (X14).
class PausedUntil extends Requirement {
  const PausedUntil(this.until);
  final DateTime until;
}

/// An update that's needed comes first (GI-15), then a pause still to come; a pause whose time has passed is over.
Requirement requirementFor(AppRequirements? r, {required AppVersion app, required DateTime now}) {
  if (r == null) return const RequirementsMet();
  final min = r.min;
  if (min != null && app < min) return NeedsUpdate(min);
  final until = r.pausedUntil;
  if (until != null && until.isAfter(now)) return PausedUntil(until);
  return const RequirementsMet();
}

/// Reads `app_requirements()`; null when it can't be read (offline, the backend not started, a slow answer).
typedef RequirementsReader = Future<AppRequirements?> Function();

final requirementsReaderProvider = Provider<RequirementsReader>((ref) {
  return () async {
    try {
      final r = await ref.read(supabaseProvider).rpc<dynamic>('app_requirements').timeout(const Duration(seconds: 6));
      return r is Map ? requirementsFrom(Map<String, dynamic>.from(r)) : null;
    } catch (_) {
      return null; // never blocked for being offline (GI-11)
    }
  };
});

/// The last thing the server asked, for X13 and X14 to show (when, which version) and Check again to refresh.
final requirementProvider = NotifierProvider<RequirementNotifier, Requirement>(RequirementNotifier.new);

class RequirementNotifier extends Notifier<Requirement> {
  @override
  Requirement build() => const RequirementsMet();

  void set(Requirement r) => state = r;
}
