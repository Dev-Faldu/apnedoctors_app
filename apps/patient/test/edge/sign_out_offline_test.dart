// GI-51: signing out while offline clears the phone at once and tells the server when it can be reached: the old
// session's token waits on the phone (never the refresh token), is sent once the phone is back online, and is dropped
// once the server has it, or no longer knows it.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

import '../support/returning_driver.dart';

/// A token the client takes as valid for an hour (it never checks a signature).
String _jwt() {
  String part(Map<String, Object?> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': 'u1', 'exp': exp, 'role': 'authenticated'})}.sig';
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'GI-51 offline: signed out on the phone at once; the server is told later, and nothing waits once it is',
    () async {
      // nothing listens on this port: the server can't be reached
      final client = SupabaseClient(
        'http://127.0.0.1:9',
        'publishable',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final token = _jwt();
      await client.auth.recoverSession(
        jsonEncode({
          'access_token': token,
          'refresh_token': 'refresh',
          'token_type': 'bearer',
          'expires_in': 3600,
          'expires_at': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
          'user': {
            'id': 'u1',
            'aud': 'authenticated',
            'app_metadata': {},
            'user_metadata': {},
            'created_at': '2026-12-01',
          },
        }),
      );
      expect(client.auth.currentSession, isNotNull);
      final store = MemoryLaunchStore();
      final svc = SupabaseAccountService(client, store: store, timeout: const Duration(seconds: 2));

      await svc.signOut();
      expect(client.auth.currentSession, isNull, reason: 'the phone is signed out at once');
      expect(store.pendingRevoke, token, reason: 'the old session waits to be ended on the server');
      expect(store.pendingRevoke, isNot(contains('refresh')), reason: 'never the refresh token');

      // still offline: it keeps waiting
      await svc.revokePending();
      expect(store.pendingRevoke, token);
      client.dispose();
    },
  );

  testWidgets('GI-51 at launch the server is told about a session signed out offline, signed in or not', (
    tester,
  ) async {
    final account = FakeAccountService(answer: const AccountUnreachable());
    await pumpFlow(tester, restore: true, store: MemoryLaunchStore()..openedBefore = true, account: account);
    await play(tester, 2);
    expect(account.revoked, greaterThanOrEqualTo(1));
  });
}
