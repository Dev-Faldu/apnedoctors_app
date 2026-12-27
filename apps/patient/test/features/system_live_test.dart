// SYSF-01 … SYSF-05: what the server asks of every app (X13, X14), read as it sends it; an update needed comes first;
// this build's version is the one in pubspec.yaml; the words of the pause; the call names the deployed function with
// exactly its arguments (none).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/requirements.dart';
import 'package:apnedoctors/screens/patient/p4_system_live.dart';

void main() {
  test('SYSF-01 app_requirements() read as the server sends it, for this phone’s platform', () {
    final m = {
      'min_version': {'android': '0.2.0', 'ios': '0.1.4'},
      'maintenance': {'until': '2026-12-25T10:00:00+00:00'},
    };
    final a = requirementsFrom(m, platform: TargetPlatform.android);
    expect(a.min, const AppVersion(0, 2, 0));
    expect(a.pausedUntil, DateTime.utc(2026, 12, 25, 10));
    expect(requirementsFrom(m, platform: TargetPlatform.iOS).min, const AppVersion(0, 1, 4));
    // nothing paused, nothing named for the platform, or not a version: nothing asked
    final none = requirementsFrom({
      'min_version': {'ios': '0.1.0'},
    }, platform: TargetPlatform.android);
    expect((none.min, none.pausedUntil), (null, null));
    expect(
      requirementsFrom({
        'min_version': {'android': 'soon'},
        'maintenance': {'until': 'after lunch'},
      }, platform: TargetPlatform.android).pausedUntil,
      isNull,
    );
  });

  test('SYSF-02 OP0-02 an update that’s needed comes first; a pause only while its time is still to come', () {
    final now = DateTime.utc(2026, 12, 25, 8);
    const app = AppVersion(0, 1, 0);
    expect(
      requirementFor(null, app: app, now: now),
      isA<RequirementsMet>(),
      reason: 'unreadable never blocks',
    );
    expect(
      requirementFor(
        const AppRequirements(min: AppVersion(0, 1, 0)),
        app: app,
        now: now,
      ),
      isA<RequirementsMet>(),
    );
    final both = AppRequirements(min: const AppVersion(0, 1, 1), pausedUntil: now.add(const Duration(hours: 1)));
    expect((requirementFor(both, app: app, now: now) as NeedsUpdate).min, const AppVersion(0, 1, 1));
    final paused = AppRequirements(min: const AppVersion(0, 1, 0), pausedUntil: now.add(const Duration(hours: 1)));
    expect((requirementFor(paused, app: app, now: now) as PausedUntil).until, now.add(const Duration(hours: 1)));
    final over = AppRequirements(pausedUntil: now.subtract(const Duration(minutes: 1)));
    expect(requirementFor(over, app: app, now: now), isA<RequirementsMet>());
  });

  test('SYSF-03 this build’s version is pubspec.yaml’s', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(AppVersion.tryParse(line.substring('version:'.length)), thisAppVersion);
  });

  test('SYSF-04 back by its time in India: today, or tomorrow, never a made-up time', () {
    final now = DateTime.utc(2026, 12, 25, 6); // 11:30 am in India
    expect(SystemWords.backBy(DateTime.utc(2026, 12, 25, 10), now), 'Back by 3:30 pm');
    expect(SystemWords.backBy(DateTime.utc(2026, 12, 26, 3, 30), now), 'Back tomorrow by 9:00 am');
    expect(SystemWords.needs('0.2.0'), 'Version 0.2.0 or newer');
    expect(SystemWords.backSoon, 'Back soon', reason: 'a pause with no time known never borrows a button’s words');
  });

  test('SYSF-05 the read names the deployed function with exactly its arguments (none), readable signed out', () {
    final src = File('lib/features/launch/requirements.dart').readAsStringSync();
    expect(RegExp(r"rpc<dynamic>\('app_requirements'\)").hasMatch(src), isTrue);
    final migration = File('../../supabase/migrations/20261225190000_app_maintenance.sql').readAsStringSync();
    expect(migration, contains('create or replace function public.app_requirements()'));
    expect(migration, contains('grant execute on function public.app_requirements() to anon, authenticated'));
  });
}
