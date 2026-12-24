// The Partners app's core (`20261224130000_partners`), through the app's own SupabasePartnersService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/partners_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No partner is
// approved live yet, so this proves the other side: signed out nothing opens, and a new account belongs to no business,
// reads no team or licences, can't invite, and a made-up code joins nothing (PN-02, PN-04, PN-06).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/partners.dart';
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

  test('PN-02 signed out, no business opens', () async {
    final s = SupabasePartnersService(client);
    expect((await s.orgs()).ok, isFalse);
    expect((await s.join('KM7Q2H3P')).ok, isFalse);
  }, skip: !live);

  test('PN-04 a new account is in no business: no home, team or licences, no invites, no code joins', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabasePartnersService(client);
    expect((await s.orgs()).value, isEmpty);
    const someone = '00000000-0000-0000-0000-000000000000';
    expect((await s.home(someone)).word, 'not_in_org');
    expect((await s.team(someone)).word, 'not_in_org');
    expect((await s.licences(someone)).word, 'not_in_org');
    expect((await s.invite(someone, '9876543210', 'Mona', TeamRole.counter)).word, 'not_in_org');
    expect((await s.saveLicence(someone, 'gstin', '24ABCDE1234F1Z5', null)).word, 'not_in_org');
    expect((await s.join('KM7Q2H3P')).word, 'code_wrong');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
