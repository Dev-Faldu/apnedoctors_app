// The returning path through the app's own code, against the real ApneDoctors Supabase project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_1=... test/live/returning_live_test.dart
// Uses Supabase test numbers (fixed codes, no SMS is sent); the codes are given at run time, never in the repo.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode1 = String.fromEnvironment('TEST_CODE_1');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  /// Asks for a code; if Supabase says "wait", waits as long as it says, once (GI-26).
  Future<SendResult> send(PhoneOk phone, {required bool create}) async {
    final sender = SupabasePhoneCodeSender(client);
    var r = await sender.send(phone, create: create);
    if (r is SendWait) {
      await Future<void>.delayed((r.wait ?? const Duration(seconds: 60)) + const Duration(seconds: 2));
      r = await sender.send(phone, create: create);
    }
    return r;
  }

  test('GI-34 GI-113 Sign in with a number that has no account: the app says "sent", no account is made', () async {
    // +91 90000 00003 has no account (checked before and after through the Management API)
    final r = await send(parseIndianPhone('+91 90000 00003') as PhoneOk, create: false);
    expect(r, isA<CodeSent>(), reason: 'Supabase answers otp_disabled; the app must not reveal that');
    expect(
      await SupabaseCodeVerifier(client).verify(parseIndianPhone('+91 90000 00003') as PhoneOk, '000000'),
      isA<VerifyRejected>(),
    );
  }, skip: !live);

  test('GI-05 GI-33 GI-115 an account made by Get started; signed out; Sign in finds the same account', () async {
    final phone = parseIndianPhone('+91 90000 00001') as PhoneOk;
    // Get started: the account is made with the code
    expect(await send(phone, create: true), isA<CodeSent>());
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode1), isA<Verified>());
    final first = client.auth.currentUser!.id;
    final account = SupabaseAccountService(client);
    final made = await account.load();
    expect(made, isA<AccountLoaded>(), reason: '$made');
    final view = (made as AccountLoaded).view;
    expect(view.national, '9000000001');
    expect(view.profile.onboardingStep, OnboardingStep.basics);
    expect(view.space, isNull);
    expect(view.card, isNull);
    final landing = landingFor(view.profile, door: Door.getStarted, now: DateTime.now());
    expect((landing as LandStep).step, OnboardingStep.basics, reason: 'a new account sets up from About you');
    // an active account: keeping it changes nothing and doesn't fail
    expect(await account.keep(), isTrue);

    // GI-50: signing out ends the session on this "phone"
    await account.signOut();
    expect(client.auth.currentSession, isNull);
    expect(await account.load(), isA<AccountGone>(), reason: 'no session, nothing to read (GI-10)');

    // Sign in: never makes an account; the same one comes back, where it left off
    expect(await send(phone, create: false), isA<CodeSent>());
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode1), isA<Verified>());
    expect(client.auth.currentUser!.id, first, reason: 'no second account (GI-33)');
    final again = await account.load();
    expect((again as AccountLoaded).view.profile.onboardingStep, OnboardingStep.basics);
    await account.signOut();
  }, skip: !live || testCode1.isEmpty);
}

class _RealNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final extra = Platform.environment['SSL_CERT_FILE'];
    final ctx = context ?? SecurityContext(withTrustedRoots: true);
    if (extra != null && File(extra).existsSync()) ctx.setTrustedCertificates(extra);
    return super.createHttpClient(ctx)..findProxy = HttpClient.findProxyFromEnvironment;
  }
}
