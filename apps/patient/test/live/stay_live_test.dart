// A hospital stay (`stay_preview`, `stay_join`, `my_stays` and the hospital's `hos_stay_code`), through the app's own
// SupabaseStayService and SupabaseApneDoctorsOsService, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/stay_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No hospital is
// approved live yet, so this proves the other side: signed out nothing opens; a new account that hasn't agreed to
// care links nothing and reads no stay (HST-02); and nobody outside a hospital's team makes a code, signs a summary,
// sends a form or refers (HST-01, HST-05 … HST-08).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/stay/stay.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');
const someone = '00000000-0000-0000-0000-000000000000';

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('HST-L14 signed out, no stay is looked up or read', () async {
    final s = SupabaseStayService(client);
    expect((await s.preview('ABCD2345')).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
  }, skip: !live);

  test('HST-L14 a new account links nothing before care, and makes no hospital’s code', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseStayService(client);
    expect((await s.preview('ABCD-2345')).word, 'consent_needed');
    expect((await s.join('ABCD2345', null, {StayShare.steps})).word, 'consent_needed');
    expect((await s.mine()).word, 'consent_needed');
    final os = SupabaseApneDoctorsOsService(client, someone);
    expect((await os.stayCode(someone)).word, 'not_found');
    expect((await os.referralPlaces()).word, 'not_in_org');
    for (final w in [
      OsWork.summary(someone, 'Admitted and watched; home tomorrow.'),
      OsWork.homeMed(someone, 'Tab. X 1 mg, once a day'),
      OsWork.form(someone, 'X-ray consent', 'I agree to an X-ray; the risks were explained to me.'),
      OsWork.referral(someone, someone, 'A heart check', const ['summary']),
    ]) {
      expect((await os.work(w)).word, 'not_found', reason: w.fn);
    }
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
