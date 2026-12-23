import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/data/cognito_api.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/auth/data/signup_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sign-in with email + password straight against Cognito, quiet renewal, sign-out, and sign-up through the API's own
/// routes (port of the web's `auth.ts`).
class AuthRepository {
  AuthRepository(this._api, this._store, this._signup);

  final CognitoApi _api;
  final SessionStore _store;
  final SignupApi _signup;
  Future<String?>? _renewing;

  String get _cid => _api.clientId;

  Session _fromResult(Map<String, dynamic> a, String refresh) => Session(
    access: a['AccessToken'] as String,
    refresh: (a['RefreshToken'] as String?) ?? refresh,
    expiresAt:
        DateTime.now().millisecondsSinceEpoch +
        (a['ExpiresIn'] as num).toInt() * 1000,
  );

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
    final r = await _api.call('InitiateAuth', {
      'AuthFlow': 'USER_PASSWORD_AUTH',
      'ClientId': _cid,
      'AuthParameters': {'USERNAME': email.trim(), 'PASSWORD': password},
    });
    // A challenge (e.g. NEW_PASSWORD_REQUIRED) is not handled here: the admin sets permanent passwords.
    final result = r['AuthenticationResult'] as Map<String, dynamic>?;
    if (result == null) {
      throw AuthError((r['ChallengeName'] as String?) ?? 'Challenge');
    }
    await _store.save(_fromResult(result, ''));
  }

  /// A valid access token, or null (signed out). Throws [NetworkError] when renewal could not reach Cognito. The access token lives 1 h; when it is (nearly) gone,
  /// trade the refresh token (30 days) for a new one quietly. Concurrent callers share one renewal.
  Future<String?> getAccessToken() async {
    final s = await _store.load();
    if (s == null) return null;
    if (s.expiresAt - DateTime.now().millisecondsSinceEpoch > 60000) {
      return s.access;
    }
    return await (_renewing ??= _renew(s).whenComplete(() => _renewing = null));
  }

  Future<String?> _renew(Session s) async {
    try {
      final r = await _api.call('InitiateAuth', {
        'AuthFlow': 'REFRESH_TOKEN_AUTH',
        'ClientId': _cid,
        'AuthParameters': {'REFRESH_TOKEN': s.refresh},
      });
      final n = _fromResult(
        r['AuthenticationResult'] as Map<String, dynamic>,
        s.refresh,
      );
      await _store.save(n);
      return n.access;
    } on AuthError catch (e) {
      // Only a refused refresh token means "sign in again"; throttling or a Cognito outage is temporary.
      if (e.code != 'NotAuthorizedException') throw const NetworkError();
      await _store.save(null); // refresh token expired or revoked
      return null;
    }
    // NetworkError (offline) goes to the caller: the session is kept for the next try.
  }

  /// Ends the session here and at Cognito (the refresh token stops working). Best effort.
  Future<void> logout() async {
    final s = await _store.load();
    await _store.save(null);
    if (s == null) return;
    try {
      await _api.call('RevokeToken', {'Token': s.refresh, 'ClientId': _cid});
    } on AppError {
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
  _ => null,
};

/// What the sign-in / sign-up form says for a failure (the web's `SignIn.tsx` `why`): our triggers' own words
/// first, then the table, then the raw code.
String signInMessage(Object error) => error is AuthError
    ? (error.detail.isNotEmpty
          ? error.detail
          : _why(error.code) ?? s.authFailed(error.code))
    : s.cantConnect;

final sessionStoreProvider = Provider<SessionStore>(
  (_) => SecureSessionStore(),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final cfg = ref.watch(appConfigProvider);
  return AuthRepository(
    CognitoApi(cfg),
    ref.watch(sessionStoreProvider),
    SignupApi(cfg),
  );
});
