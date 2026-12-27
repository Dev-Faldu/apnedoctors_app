import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/config/env.dart';

/// Continue with Google (G3, GI-37): Google's own sign-in on the phone, then Supabase checks Google's ID token
/// (`signInWithIdToken`) and signs in, making the account the first time. It's off until the client IDs are built in
/// (`Env.googleWebClientId`, and on iPhone `Env.googleIosClientId`); off, the button says it switches on soon. Nothing
/// is faked: no ID, no sign-in.
sealed class GoogleResult {
  const GoogleResult();
}

/// Signed in: the account decides where to go next, as after a code.
final class GoogleSignedIn extends GoogleResult {
  const GoogleSignedIn();
}

/// They closed Google's sheet: nothing changes, nothing is said.
final class GoogleCancelled extends GoogleResult {
  const GoogleCancelled();
}

/// It didn't work: say so, and offer the phone number.
final class GoogleFailed extends GoogleResult {
  const GoogleFailed(this.why);
  final String why;
}

abstract interface class GoogleAuth {
  /// Whether this build can sign in with Google (its client IDs are built in, on a phone).
  bool get ready;

  Future<GoogleResult> signIn();
}

/// Google's sign-in (google_sign_in 7) with the web client ID as the server client, so the ID token is for the
/// project Supabase checks it against.
class SupabaseGoogleAuth implements GoogleAuth {
  SupabaseGoogleAuth(
    this._client, {
    this.webClientId = Env.googleWebClientId,
    this.iosClientId = Env.googleIosClientId,
  });

  final SupabaseClient Function() _client;
  final String webClientId;
  final String iosClientId;
  bool _started = false;

  bool get _iphone => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get ready =>
      !kIsWeb &&
      webClientId.isNotEmpty &&
      (defaultTargetPlatform == TargetPlatform.android || (_iphone && iosClientId.isNotEmpty));

  @override
  Future<GoogleResult> signIn() async {
    if (!ready) return const GoogleFailed('not_ready');
    try {
      final google = GoogleSignIn.instance;
      if (!_started) {
        await google.initialize(clientId: _iphone ? iosClientId : null, serverClientId: webClientId);
        _started = true;
      }
      final account = await google.authenticate(scopeHint: const ['email', 'profile']);
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) return const GoogleFailed('no_id_token');
      // the access token too, when Google gives it without asking again (Supabase checks it against the ID token)
      final access = await account.authorizationClient.authorizationForScopes(const ['email', 'profile']);
      await _client().auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: access?.accessToken,
      );
      return const GoogleSignedIn();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) {
        return const GoogleCancelled();
      }
      return GoogleFailed(e.code.name);
    } on AuthException catch (e) {
      return GoogleFailed(e.code ?? 'auth');
    } catch (_) {
      return const GoogleFailed('failed');
    }
  }
}

final googleAuthProvider = Provider<GoogleAuth>((ref) => SupabaseGoogleAuth(() => ref.read(supabaseProvider)));
