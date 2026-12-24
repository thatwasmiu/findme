import 'package:findme/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Google's own account picker. An interface so tests never touch the plugin.
abstract interface class GoogleLogin {
  /// Google's ID token for Firebase; null when the person closed the picker.
  Future<String?> idToken();
  Future<void> signOut();
}

class PluginGoogleLogin implements GoogleLogin {
  PluginGoogleLogin(this._clientId);

  final String _clientId;
  Future<void>? _ready;

  Future<void> _init() =>
      _ready ??= GoogleSignIn.instance.initialize(serverClientId: _clientId);

  @override
  Future<String?> idToken() async {
    await _init();
    try {
      return (await GoogleSignIn.instance.authenticate())
          .authentication
          .idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _init();
    await GoogleSignIn.instance.signOut();
  }
}

/// Null = no Google button: Cognito, no client id, or iOS (it needs its own client id and URL scheme first).
final googleLoginProvider = Provider<GoogleLogin?>((ref) {
  final id = ref.watch(appConfigProvider).googleClientId;
  return id == null || defaultTargetPlatform != TargetPlatform.android
      ? null
      : PluginGoogleLogin(id);
});
