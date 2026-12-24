// Scans (`20261224180000_imaging`), through the app's own SupabaseImagingService, against the real ApneDoctors project.
// Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/imaging_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No scan centre is
// approved live yet, so this proves the other side: signed out nothing opens; a new account has no scans, books nothing
// before agreeing to care, reads and changes no centre's day, booking or Form F, and has no scan reports to see
// (IM-03, IM-06, IM-07).
@TestOn('vm')
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/imaging.dart';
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

  const someone = '00000000-0000-0000-0000-000000000000';
  final tomorrow = clock.now().add(const Duration(days: 1));

  test('IM-06 signed out, no centre, scan, Form F or report opens', () async {
    final s = SupabaseImagingService(client);
    expect((await s.mine()).ok, isFalse);
    expect((await s.centres(someone)).ok, isFalse);
    expect((await s.day(someone, tomorrow)).ok, isFalse);
    expect((await s.formF(someone)).ok, isFalse);
    expect((await s.myReports()).ok, isFalse);
  }, skip: !live);

  test('IM-03 IM-06 IM-07 a new account has no scans, books nothing before care and reads no centre\'s work', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseImagingService(client);
    // the patient's side: no scans, someone else's prescription isn't theirs, nothing booked before agreeing to care
    expect((await s.mine()).value, isEmpty);
    expect((await s.centres(someone)).word, 'not_found');
    expect((await s.slots(someone, tomorrow)).value, isEmpty);
    final book = await s.book(
      prescription: someone,
      written: 'USG abdomen',
      study: someone,
      room: someone,
      startsAt: tomorrow,
      pregnant: false,
    );
    expect(book.word, 'consent_needed');
    expect((await s.cancel(someone)).word, 'not_found');
    // the centre's side: not in any centre, and no booking or Form F of anyone's
    expect((await s.day(someone, tomorrow)).word, 'not_in_org');
    expect((await s.setup(someone)).word, 'not_in_org');
    expect((await s.booking(someone)).word, 'not_found');
    expect((await s.formF(someone)).word, 'not_found');
    expect((await s.sign(someone)).word, 'not_found');
    // the doctor's side: nothing of anyone's, and a note on someone else's report is refused
    expect((await s.myReports()).value, isEmpty);
    expect((await s.note(someone, 'Looks fine')).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
