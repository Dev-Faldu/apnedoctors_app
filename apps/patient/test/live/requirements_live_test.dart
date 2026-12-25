// What every app needs (`app_requirements()`, `20261225190000_app_maintenance`), through the app's own launch check,
// against the real ApneDoctors project, signed out. Off by default:
//   flutter test --dart-define=LIVE=true test/live/requirements_live_test.dart
// Proves this build is new enough and nothing is paused, so the live app opens as usual (SYS-L01).
@TestOn('vm')
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/requirements.dart';

const live = bool.fromEnvironment('LIVE');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('SYS-L01 signed out, the launch check reads the live answer: this build opens, nothing paused', () async {
    final container = ProviderContainer(overrides: [supabaseProvider.overrideWithValue(client)]);
    addTearDown(container.dispose);
    final r = await container.read(requirementsReaderProvider)();
    expect(r, isNotNull, reason: 'anyone can read it, signed in or not');
    expect(r!.min, isNotNull);
    expect(r.min! < thisAppVersion || r.min == thisAppVersion, isTrue, reason: 'live needs ${r.min}');
    expect(r.pausedUntil, isNull);
    expect(requirementFor(r, app: thisAppVersion, now: clock.now()), isA<RequirementsMet>());
    expect(requirementFor(r, app: const AppVersion(0, 0, 1), now: clock.now()), isA<NeedsUpdate>());
  }, skip: !live);
}

class _RealNetwork extends HttpOverrides {}
