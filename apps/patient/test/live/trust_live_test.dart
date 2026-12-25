// The trust console and a person's own grievances, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/trust_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. The test account
// is never added to the team: it proves the console stays shut to everyone else.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/trust/trust.dart';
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
    'TR-L12 live: signed out nothing opens; a person files a grievance and reads it; the console stays shut',
    () async {
      // signed out: neither the console nor anyone's grievances
      final trust = SupabaseTrustService(client);
      expect(await trust.world(), isNull);
      expect(
        (await SupabaseGrievanceService(client).file(GrievanceKind.grievance, 'Something went wrong here')).ok,
        isFalse,
      );

      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final sent = await SupabasePhoneCodeSender(client).send(phone);
      expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final y = DateTime.now().year;
      await SupabaseBasicsSaver(client)
          .save(Basics(firstName: 'Priya', lastName: 'Shah', gender: Gender.woman, birth: BirthMonth(y - 24, 3)));
      await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false);

      // a person: a grievance in their words, on its clock; no hold, so nothing to appeal
      final g = SupabaseGrievanceService(client);
      expect((await g.file(GrievanceKind.grievance, 'too short')).word, 'words_short');
      expect((await g.file(GrievanceKind.erase, 'Please erase everything about me.')).ok, isTrue);
      final mine = (await g.mine())!;
      expect(mine.single.kind, GrievanceKind.erase);
      expect(mine.single.due.difference(mine.single.at).inDays, 90);
      expect(mine.single.reply, isNull);
      expect((await g.hold())!.onHold, isFalse);
      expect((await g.appeal('It was a mistake, please lift it')).word, 'not_on_hold');

      // the console: refused to someone not on the team, every action too
      expect(await trust.world(), isNull);
      expect(trust.refused, 'not_a_reviewer');
      expect((await trust.placeHold('9000000001', 'Testing the console')).word, 'not_a_reviewer');
      expect((await trust.acknowledge(mine.single.id)).word, 'not_a_reviewer');
      expect((await trust.recordBench(runBench())).word, 'not_a_reviewer');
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
