// You, through the app's own service, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_1=... test/live/you_live_test.dart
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
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode1 = String.fromEnvironment('TEST_CODE_1');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('YOU-02 YOU-04 YOU-06 YOU-10 You reads, saves and downloads what is really there', () async {
    final phone = parseIndianPhone('+91 90000 00001') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode1), isA<Verified>());
    final y = DateTime.now().year;
    await SupabaseBasicsSaver(client)
        .save(Basics(firstName: 'Priya', lastName: 'Shah', gender: Gender.woman, birth: BirthMonth(y - 24, 3)));
    await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false);

    final you = SupabaseYouService(client);
    final d = await you.load();
    expect(d, isNotNull);
    expect(d!.lastName, 'Shah');
    expect(d.since, isNotNull);
    expect(d.careSince, isNotNull);
    expect([d.improve, d.research, d.teenWaiting], [false, false, false]);
    expect(d.notify, isNull, reason: 'no notification choice saved yet');

    // an optional use, on and off
    expect(await you.setUse('improve', true), YouSave.saved);
    expect((await you.load())!.improve, isTrue);
    expect(await you.setUse('improve', false), YouSave.saved);
    expect((await you.load())!.improve, isFalse);

    // a notification choice
    expect(await you.saveNotify(const NotifyChoices(family: false), osAllowed: false), YouSave.saved);
    final after = (await you.load())!;
    expect([after.notify!.family, after.notify!.visits, after.osAllowed], [false, true, false]);

    // download it all: only this person's rows, readable, and the note of what's not in it
    final doc = (await you.export())!;
    final text = utf8.decode(exportBytes(doc));
    final back = jsonDecode(text) as Map<String, dynamic>;
    expect(back['profile']['first_name'], 'Priya');
    expect({for (final c in back['your_rules'] as List) c['purpose']}, {'care', 'improve'});
    expect(back['notification_choices']['family'], false);
    expect((back['not_in_this_file'] as List).single, contains('assistant log'));
    await client.auth.signOut();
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
