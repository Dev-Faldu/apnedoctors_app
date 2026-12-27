// Continue with Google (GI-37): off until its client IDs are built in; then Google's own sign-in, and the account
// decides where to go, as after a code. Nothing is faked.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/google_auth.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';

import '../support/get_started_driver.dart';

class _Google implements GoogleAuth {
  _Google(this.result, {this.ready = true});
  final GoogleResult result;
  @override
  final bool ready;
  int calls = 0;
  Completer<void>? hold;

  @override
  Future<GoogleResult> signIn() async {
    calls++;
    await hold?.future;
    return result;
  }
}

SupabaseClient _never() => throw StateError('no network in this test');

void main() {
  group('GI-37 Continue with Google', () {
    test('off without its client IDs, on a phone with them; an iPhone needs its own', () {
      expect(SupabaseGoogleAuth(_never, webClientId: '', iosClientId: '').ready, isFalse);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(SupabaseGoogleAuth(_never, webClientId: 'web.apps.googleusercontent.com').ready, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(SupabaseGoogleAuth(_never, webClientId: 'web', iosClientId: '').ready, isFalse);
      expect(SupabaseGoogleAuth(_never, webClientId: 'web', iosClientId: 'ios').ready, isTrue);
      debugDefaultTargetPlatformOverride = null;
    });

    test('off, signing in says so and asks nothing of Google or the server', () async {
      final r = await SupabaseGoogleAuth(_never, webClientId: '', iosClientId: '').signIn();
      expect(r, isA<GoogleFailed>());
    });

    testWidgets('off: the button says it switches on soon', (tester) async {
      final google = _Google(const GoogleSignedIn(), ready: false);
      await pumpGetStarted(tester, google: google);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      expect(find.text(PzNumberCopy.googleSoon), findsOneWidget);
      expect(google.calls, 0);
    });

    testWidgets('on: one tap, one sign-in, however many taps; then the account decides', (tester) async {
      var landed = 0;
      final google = _Google(const GoogleSignedIn())..hold = Completer<void>();
      await pumpGetStarted(tester, google: google, onGoogle: () => landed++);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      await tester.tap(find.text(PzNumberCopy.google), warnIfMissed: false);
      await tester.pump();
      expect(google.calls, 1);
      google.hold!.complete();
      await tester.pump();
      expect(landed, 1);
      expect(find.byType(SoonCard), findsNothing);
    });

    testWidgets('GI-36 closed: nothing changes and nothing is said', (tester) async {
      var landed = 0;
      await pumpGetStarted(tester, google: _Google(const GoogleCancelled()), onGoogle: () => landed++);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      expect(landed, 0);
      expect(find.text(PzNumberCopy.googleFailed), findsNothing);
    });

    testWidgets('failed: a line says so and offers the phone number; trying again clears it', (tester) async {
      final google = _Google(const GoogleFailed('clientConfigurationError'));
      await pumpGetStarted(tester, google: google);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      expect(find.text(PzNumberCopy.googleFailed), findsOneWidget);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      expect(google.calls, 2);
    });

    testWidgets('Sign in: a Google account and a number are two accounts, said once', (tester) async {
      await pumpGetStarted(tester, door: Door.signIn, google: _Google(const GoogleSignedIn()));
      expect(find.text(PzNumberCopy.googleSeparate), findsOneWidget);
      await pumpGetStarted(tester, google: _Google(const GoogleSignedIn()));
      expect(find.text(PzNumberCopy.googleSeparate), findsNothing);
    });
  });
}
