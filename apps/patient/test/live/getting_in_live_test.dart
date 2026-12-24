// Getting in, in the plan's order, as the real app saves it (LiveHost), against the real ApneDoctors Supabase project.
// Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/getting_in_live_test.dart
// Uses a Supabase test number (a fixed code, no SMS is sent); the code is given at run time, never in the repo. Each
// call below is the one LiveHost makes, with the values it makes them with, so the APK can't send something the live
// server refuses. The account it makes is deleted afterwards through the Management API.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/app/live_host.dart' show liveCard;
import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test(
    'J-01 live: Welcome to Today in the plan\'s order; every save the APK makes, accepted by the live server, '
    'once, in order (GI-33 GI-85 EN-08)',
    () async {
      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final today = istToday(DateTime.now());

      // G3 → G4: Get started makes the account with the code
      expect(await SupabasePhoneCodeSender(client).send(phone, create: true), isA<CodeSent>());
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final account = SupabaseAccountService(client);
      final made = await account.load();
      expect((made as AccountLoaded).view.profile.onboardingStep, OnboardingStep.basics);

      // About you: the short name, the rest, the birth month, the gender
      final basics = await SupabaseBasicsSaver(client).save(
        Basics(firstName: 'Priya', lastName: 'K. Sharma', gender: Gender.woman, birth: BirthMonth(today.year - 22, 3)),
      );
      expect(basics, isA<Saved>().having((s) => s.nextStep, 'next', 'data_consent'));

      // G10 your rules: I agree, the optional uses off
      final agreed = await SupabaseConsentSaver(client)
          .agree(noticeVersion: Notice.version, improve: false, research: false);
      expect(agreed, isA<Agreed>().having((a) => a.nextStep, 'next', 'space'));

      // G8 your health (what LiveHost keeps): a true minus from the chips, allergies as typed, a doctor's words
      final setup = LiveSetup()
        ..blood = 'O−'
        ..allergies = ['Penicillin', 'Mango skin']
        ..words = 'My doctor asked for a blood test';
      // … and the server's space step is passed (her space opens later, from Today)
      final passed = await SupabaseSpaceService(client).skip();
      expect(passed, isA<SpaceSaved>().having((s) => s.nextStep, 'next', 'health'));

      // G9 who to call: the medical ID, as liveCard makes it, saved (GI-85: kept on the phone first, in the app)
      setup.call = const LiveContact(name: 'Asha', relation: 'mumma', phone: '9876543210');
      final card = liveCard(setup);
      expect(card.blood, BloodGroup.oNeg, reason: 'the minus G8 writes reaches the card');
      final cards = SupabaseCardService(client);
      final saved = await cards.save(card);
      expect(saved, isA<CardSaved>().having((s) => s.nextStep, 'next', 'notifications'), reason: '$saved');

      // MD17 your day, as LiveHost sends it: breakfast usually skipped → morning medicines at waking + 15 minutes
      const day = MedDay(wake: 7 * 60, breakfast: 7 * 60 + 15, lunch: 13 * 60, dinner: 20 * 60 + 30, sleep: 23 * 60);
      final meds = SupabaseMedsService(client);
      expect(await meds.saveDay(null, day), isNull, reason: 'the live server takes the day');
      final dayBack = (await meds.view()).day;
      expect(
        [dayBack?.wake, dayBack?.breakfast, dayBack?.lunch, dayBack?.dinner, dayBack?.sleep],
        [day.wake, day.breakfast, day.lunch, day.dinner, day.sleep],
      );

      // AP what your assistant may do: reading your care at Ask first or Allowed
      expect(await SupabaseCompanionService(client).saveSettings(const AiSettings(readCare: true)), isNull);

      // G16 notifications: Turn on (the phone said yes); this finishes setup
      final notified = await SupabaseNotifyService(client).save(const NotifyChoices(), osAllowed: true);
      expect(notified, isA<NotifySaved>().having((s) => s.nextStep, 'next', 'done'), reason: '$notified');

      // EN's "Today" step reads the account: done, with the card and who they are
      final back = (await account.load()) as AccountLoaded;
      expect(back.view.profile.onboardingStep, OnboardingStep.done);
      expect(back.view.profile.firstName, 'Priya');
      expect(back.view.card?.blood, BloodGroup.oNeg);
      expect(back.view.card?.allergies, ['Penicillin', 'Mango skin']);
      expect([for (final c in back.view.card?.contacts ?? const <CardContact>[]) c.name], ['Asha']);

      // GI-33: Get started again on another phone finds this account and says so on Today
      final landing = landingFor(back.view.profile, door: Door.getStarted, now: DateTime.now());
      expect(landing, isA<LandToday>().having((l) => l.alreadyHad, 'alreadyHad', isTrue));

      await account.signOut();
      expect(client.auth.currentSession, isNull);
    },
    skip: !live || testCode3.isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );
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
