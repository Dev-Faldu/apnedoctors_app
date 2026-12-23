// The network, through the app's own service, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/network_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. The account is
// new and not verified, so the network is closed to it, and a patient's referrals are empty: exactly what the screens
// show such a person. The whole chain between doctors is proved on the real migrations in supabase/tests/test_network.py.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/network/network.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('NET-01 signed out, nobody reaches the network', () async {
    final net = SupabaseNetworkService(client);
    final people = await net.people();
    expect(people.ok, isFalse);
    final threads = await net.threads();
    expect(threads.ok, isFalse);
  }, skip: !live);

  test(
    'NET-01 NET-08 an account that isn\'t verified: the network is closed; its referrals are its own, none',
    () async {
      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final sent = await SupabasePhoneCodeSender(client).send(phone);
      expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final net = SupabaseNetworkService(client);

      // exactly the words the screens show: only verified doctors and partners
      expect((await net.people()).word, 'not_in_network');
      expect((await net.threads()).word, 'not_in_network');
      expect((await net.openPair('00000000-0000-0000-0000-000000000000')).word, 'not_in_network');
      expect((await net.makeGroup('ENT in Ahmedabad', 'open', const ['doctor'])).word, 'not_in_network');
      expect((await net.proReferrals()).word, 'not_a_verified_doctor');

      // a referral can't be made or answered for someone else's visit
      final refer = await net.refer(
        visitId: '00000000-0000-0000-0000-000000000000',
        toDoctor: '00000000-0000-0000-0000-000000000000',
        why: 'Please see her.',
        share: const {},
      );
      expect(refer.ok, isFalse);
      final answer = await net.answer('00000000-0000-0000-0000-000000000000', yes: true);
      expect(answer.ok, isFalse);

      // a patient's own referrals need their yes to care first (a new account hasn't given it): Care keeps reading
      // the rest, and the referrals section stays away
      final mine = await net.mine();
      expect((mine.ok, mine.word), (false, 'consent_needed'));
      await client.auth.signOut();
    },
    skip: !live || testCode3.isEmpty,
  );
}

class _RealNetwork extends HttpOverrides {}
