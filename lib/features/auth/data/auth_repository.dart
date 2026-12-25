import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/cognito_api.dart';
import 'package:findme/features/auth/data/firebase_api.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sign-in with email + password straight against the sign-in provider (Cognito or Firebase), quiet renewal, sign-out, and sign-up through the API's own
/// routes (port of the web's `auth.ts`).
class AuthRepository {
  AuthRepository(this._api, this._store, this._signup);

  final IdpApi _api;
  final SessionStore _store;
  final SignupApi _signup;
  Future<String?>? _renewing;

  /// A password change under way: it may have ended the refresh token already, so no renewal starts before the new
  /// session is kept. Never fails.
  Future<void>? _changing;

  /// Counts sign-ins and sign-outs, so a renewal still on its way when one happens does not undo it.
  int _changes = 0;

  Future<void> _set(Session? s) {
    _changes++;
    return _store.save(s);
  }

  /// Self sign-up, step 1 (`POST /signup`): the server keeps the name and email for 15 minutes and emails a 6-digit
  /// code. The password stays in the form (memory only) until [confirmSignUp]. Again with the same email is
  /// "Gửi lại mã": a new code replaces the old (4 emails a day per address). `lang`: the language of the code mail.
  Future<void> signUp(String email, String name) => _signup.post('/signup', {
    'name': name.trim(),
    'email': email.trim(),
    'lang': currentLang.name,
  });

  /// Step 2 (`POST /signup/verify`): the code and the password together; the server creates the account. Sign in with
  /// [login] after.
  Future<void> confirmSignUp(String email, String code, String password) =>
      _signup.post('/signup/verify', {
        'email': email.trim(),
        'code': code.trim(),
        'password': password,
      });

  Future<void> login(String email, String password) async {
    await _set(await _api.login(email.trim(), password));
  }

  FirebaseApi? get _firebase => switch (_api) {
    final FirebaseApi f => f,
    _ => null,
  };

  /// Only Firebase emails a link to set a new password.
  bool get canReset => _firebase != null;

  Future<void> resetPassword(String email) =>
      _firebase!.sendReset(email.trim());

  /// Null: signed out.
  Future<PasswordInfo?> passwordInfo() async {
    final access = await getAccessToken();
    return access == null ? null : await _api.passwordInfo(access);
  }

  /// From [current] to [next]; this phone stays signed in. Throws [AuthExpired] when it no longer was.
  Future<void> changePassword(PasswordInfo info, String current, String next) =>
      _swap((access) => _api.changePassword(access, info, current, next));

  /// The first password of an account that has only Google (Firebase). `AuthError('too-old')`: the sign-in is not from
  /// just now; then again with Google's ID token from a new one.
  Future<void> setPassword(
    PasswordInfo info,
    String next, {
    String? googleToken,
  }) => _swap((access) async {
    var proof = access;
    if (googleToken != null) {
      // Looked at before Firebase sees it: another Google account would make a new user there.
      if (subOf(googleToken) != info.googleId) {
        throw const AuthError('other-google');
      }
      proof = (await _firebase!.google(googleToken)).access;
      if (subOf(proof) != subOf(access)) {
        throw const AuthError('other-google');
      }
    }
    return await _firebase!.setPassword(proof, info.email, next);
  });

  Future<void> _swap(Future<Session?> Function(String access) change) async {
    final access = await getAccessToken();
    if (access == null) throw const AuthExpired();
    final before = _changes;
    final done = Completer<void>();
    _changing = done.future;
    try {
      final next = await change(access);
      // Signed out meanwhile: stay so.
      if (next != null && before == _changes) await _set(next);
    } finally {
      _changing = null;
      done.complete();
    }
  }

  /// With Google's ID token. The API makes the account if this is the first time (`POST /me`), and nothing is kept
  /// unless it agreed.
  Future<void> googleSignIn(String idToken) async {
    final session = await _firebase!.google(idToken);
    try {
      await _signup.post('/me', const {}, token: session.access);
    } on AuthError catch (e) {
      // Sign-up is off, so no account is made; a person who has one goes on.
      if (e.code != 'HTTP 404') rethrow;
    }
    await _set(session);
  }

  /// GitHub, Facebook or Discord (`POST /auth/social`). A login the server knows: signed in, null. A new one: what to
  /// ask the person; then again with their `email` (a code goes there) and at last with the `code`.
  Future<SocialProof?> socialSignIn(
    SocialProof p, {
    String email = '',
    String code = '',
  }) async {
    final r = await _signup.post('/auth/social', {
      'ticket': p.ticket,
      'verifier': p.verifier,
      if (email.isNotEmpty) ...{
        'email': email.trim(),
        'lang': currentLang.name,
      },
      if (code.isNotEmpty) 'code': code.trim(),
    });
    if (r['token'] case final String token) {
      await _set(await _firebase!.custom(token));
      return null;
    }
    return SocialProof(
      ticket: p.ticket,
      verifier: p.verifier,
      email: r['email'] as String? ?? '',
      sent: r['sent'] == true,
    );
  }

  /// A valid access token, or null (signed out). Throws [NetworkError] when renewal could not reach the provider. The access token lives 1 h; when it is (nearly) gone,
  /// trade the refresh token (30 days) for a new one quietly. Concurrent callers share one renewal.
  Future<String?> getAccessToken() async {
    final s = await _store.load();
    if (s == null) return null;
    if (s.expiresAt - DateTime.now().millisecondsSinceEpoch > 60000) {
      return s.access;
    }
    if (_changing case final change?) {
      await change;
      return await getAccessToken();
    }
    return await (_renewing ??= _renew(s).whenComplete(() => _renewing = null));
  }

  /// The signed-in account's id, also offline with an access token that has run out; null = signed out.
  Future<String?> account() async => subOf((await _store.load())?.access ?? '');

  Future<String?> _renew(Session s) async {
    final before = _changes;
    try {
      final n = await _api.renew(s.refresh);
      if (before == _changes) await _store.save(n);
      return n.access;
    } on AuthError catch (e, st) {
      // Only a refused refresh token means "sign in again"; throttling or an outage is temporary.
      if (e.code != 'NotAuthorizedException') {
        reportQuiet('sign-in: renewal failed', e, st);
        throw const NetworkError();
      }
      // Another session took its place meanwhile (a new password, saved here or by the app's other half).
      final now = await _store.load();
      if (now != null && now.refresh != s.refresh) {
        return await getAccessToken();
      }
      // refresh token expired or revoked
      if (before == _changes) await _store.save(null);
      return null;
    }
    // NetworkError (offline) goes to the caller: the session is kept for the next try.
  }

  /// Ends the session here and, where it can, at the provider (the refresh token stops working). Best effort.
  Future<void> logout() async {
    final s = await _store.load();
    await _set(null);
    if (s == null) return;
    try {
      await _api.revoke(s.refresh).timeout(const Duration(seconds: 5));
    } on Object {
      // signed out here anyway
    }
  }
}

String? _why(String code) => switch (code) {
  'NotAuthorizedException' || 'UserNotFoundException' => s.authWrongLogin,
  'UserNotConfirmedException' => s.authNotConfirmed,
  'PasswordResetRequiredException' => s.authResetNeeded,
  'NEW_PASSWORD_REQUIRED' => s.authNewPassword,
  'TooManyRequestsException' || 'LimitExceededException' => s.authTooMany,
  'InvalidPasswordException' => s.authBadPassword,
  // The API's own sign-up routes (/signup, /signup/verify):
  'name' => s.authBadName,
  'bad-email' => s.authBadEmail,
  'email' => s.authEmailTaken,
  'too-many' => s.authTooManyEmails,
  'mail' => s.authMailFailed,
  'code' => s.authBadCode,
  'retry' => s.phoneSwitchRetry, // POST /me/phone
  // Google (POST /me) and Firebase:
  'again' => s.authAgain,
  'disabled' || 'account' => s.authDisabled,
  'prove-email' || 'signup' => s.authProveEmail,
  // Setting or changing the password:
  'current-password' => s.wrongCurrentPassword,
  'other-google' => s.otherGoogle,
  'too-old' => s.passwordTooOld,
  'password-unsure' => s.passwordUnsure,
  _ => null,
};

/// What the sign-in / sign-up form says for a failure (the web's `SignIn.tsx` `why`): our triggers' own words
/// first, then the table, then the raw code.
String signInMessage(Object error) => error is AuthError
    ? (error.detail.isNotEmpty
          ? error.detail
          : _why(error.code) ?? s.authFailed(error.code))
    : s.cantConnect;

/// Tells Sentry about a sign-in or sign-up failure nobody has words for yet: the form shows a raw code, or "could not
/// connect" for what was no network trouble. A wrong password and the like are the person's to fix, and stay here.
void reportSignIn(Object error, StackTrace stack) {
  if (signInExplained(error)) return;
  reportQuiet('sign-in: failed', error, stack);
}

@visibleForTesting
bool signInExplained(Object error) =>
    error is AuthError &&
    error.code != 'mail' && // the server could not send its code mail
    (error.detail.isNotEmpty || _why(error.code) != null);

final sessionStoreProvider = Provider<SessionStore>(
  (_) => SecureSessionStore(),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  return AuthRepository(
    cfg.firebaseAuthKey == null ? CognitoApi(cfg) : FirebaseApi(cfg),
    ref.watch(sessionStoreProvider),
    SignupApi(cfg),
  );
});
