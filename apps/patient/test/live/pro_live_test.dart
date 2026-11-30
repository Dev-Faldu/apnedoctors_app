// For doctors and partners, through the app's own service, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/pro_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No file is
// uploaded: the private bucket only lets Storage itself delete files, so a test file would be left behind (erasing
// them is the `erase-accounts` function's job, deployed with account deletion).
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/pro/pro.dart';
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

  test('PR-03 PR-04 PR-05 PR-06 PR-07 PR-11 a doctor\'s application, as the live server keeps it', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final pro = SupabaseProService(client);

    // a new account, straight to the application: none yet
    expect(await pro.mine(ProKind.doctor), isNull);

    // PR-05: the server checks with the same rule the app does (and the app's rule is the server's, tested)
    final bad = await pro.save(ProKind.doctor, {'registration_year': '1932'});
    expect(bad, isA<ProSaveRefused>());
    expect([(bad as ProSaveRefused).word, bad.field], ['field_invalid', 'registration_year']);

    // PR-06: an empty optional field is fine; the draft is saved
    final saved = await pro.save(ProKind.doctor, {
      'full_name': 'Asha Rao',
      'council': 'Gujarat Medical Council',
      'registration_number': 'G-28411',
      'registration_year': '2014',
      'speciality': 'General medicine',
      'hpr_id': null,
    });
    expect(saved, isA<ProSaved>());
    final id = (saved as ProSaved).id;

    // PR-07: it comes back from the server as it was left
    final back = (await pro.mine(ProKind.doctor))!;
    expect([back.id, back.status, back.detailsDone, back.documents], [id, ProStatus.draft, isTrue, isEmpty]);
    expect(back.details['full_name'], 'Asha Rao');
    expect(back.details.containsKey('hpr_id'), isFalse);

    // a document that never reached Storage can't be attached
    final notThere = await pro.upload(id, ProDoc.certificate, PickedDoc(name: 'x.docx', bytes: Uint8List(3)));
    expect(notThere, ProCopy.wrongType, reason: 'refused on the phone, nothing sent');

    // PR-11: sending with documents missing names the first one, and nothing changes
    final r = await pro.submit(id);
    expect(r, isA<ProSubmitRefused>());
    expect([(r as ProSubmitRefused).word, r.what], ['document_missing', 'certificate']);
    expect((await pro.mine(ProKind.doctor))!.status, ProStatus.draft);
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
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
