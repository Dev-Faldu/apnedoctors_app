// Profile (PF1 →): the account's own You and companion services, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/profile_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/features/companion/companion.dart';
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

  test(
    'PF-L14 Profile on the live account: rules, notifications, download, the assistant, its memory, delete',
    () async {
      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final sent = await SupabasePhoneCodeSender(client).send(phone);
      expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final y = DateTime.now().year;
      await SupabaseBasicsSaver(client)
          .save(Basics(firstName: 'Priya', lastName: 'Shah', gender: Gender.woman, birth: BirthMonth(y - 24, 3)));
      await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false);

      // PF1 / PF3: the account as it is
      final you = SupabaseYouService(client);
      final d = (await you.load())!;
      expect([d.lastName, d.since != null, d.careSince != null], ['Shah', true, true]);
      expect(await you.setUse('research', true), YouSave.saved);
      expect((await you.load())!.research, isTrue);
      expect(await you.setUse('research', false), YouSave.saved);

      // PF4: a kind switched off and kept
      expect(await you.saveNotify(const NotifyChoices(medicines: false), osAllowed: false), YouSave.saved);
      expect((await you.load())!.notify!.medicines, isFalse);

      // PF8: download it all is this person's own
      final doc = (await you.export())!;
      expect((jsonDecode(utf8.decode(exportBytes(doc))) as Map)['profile']['first_name'], 'Priya');

      // PF6 / REMEMBER: the assistant's settings and memory, on the account
      final companion = SupabaseCompanionService(client);
      expect(await companion.saveSettings(const AiSettings(readCare: false)), isNull);
      expect((await companion.view()).settings.readCare, isFalse);
      final r = await companion.remember('Ba prefers mornings');
      expect(r.word, isNull, reason: '${r.word}');
      expect((await companion.view()).memory.map((m) => m.text), contains('Ba prefers mornings'));
      expect(await companion.forget(r.fact!.id), isNull);
      expect((await companion.view()).memory, isEmpty);

      // PF8: asking to delete locks it now and sets the day
      final del = await you.requestDeletion();
      expect(del, isA<DeletionSet>());
      await client.auth.signOut();
    },
    skip: !live || testCode3.isEmpty,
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
