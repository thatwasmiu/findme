import 'package:findme/features/auth/data/session_store.dart';

/// What the Account page needs to know about an account's password.
class PasswordInfo {
  const PasswordInfo({
    required this.has,
    this.email = '',
    this.proven = true,
    this.googleId,
    this.social = false,
  });

  /// It signs in with a password too (or only).
  final bool has;

  /// The address that goes with the password; empty = not known here.
  final String email;

  /// The address was confirmed. Without that a password would open nothing.
  final bool proven;

  /// Google's id of the Google login linked to it.
  final String? googleId;

  /// This session came from GitHub, Facebook or Discord. The server gives an account made that way a password nobody
  /// knows, so [has] may be true for someone who never chose one.
  final bool social;

  /// Whether the page offers anything: change the one there is, or set a first one for a proven address.
  bool get offered => has || (email.isNotEmpty && proven);
}

/// Who signs people in: Cognito or Firebase (config `FIREBASE_AUTH_KEY`). An `AuthError` is a "no", a `NetworkError`
/// is "could not ask".
abstract interface class IdpApi {
  Future<Session> login(String email, String password);

  /// `AuthError('NotAuthorizedException')`: this session is over. Any other failure is temporary.
  Future<Session> renew(String refresh);

  Future<void> revoke(String refresh);

  Future<PasswordInfo> passwordInfo(String access);

  /// From [current] to [next]. A session: it takes the old one's place, which the provider has ended. Null: the old
  /// one goes on. `AuthError('current-password')`: [current] is wrong. `AuthError('password-unsure')`: no answer came
  /// back, so it may be done or not.
  Future<Session?> changePassword(
    String access,
    PasswordInfo info,
    String current,
    String next,
  );
}
