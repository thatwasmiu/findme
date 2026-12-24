import 'package:findme/features/auth/data/session_store.dart';

/// Who signs people in: Cognito or Firebase (config `FIREBASE_AUTH_KEY`). An `AuthError` is a "no", a `NetworkError`
/// is "could not ask".
abstract interface class IdpApi {
  Future<Session> login(String email, String password);

  /// `AuthError('NotAuthorizedException')`: this session is over. Any other failure is temporary.
  Future<Session> renew(String refresh);

  Future<void> revoke(String refresh);
}
