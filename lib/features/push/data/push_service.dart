import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's side of push: permission, the FCM token, and the pushes that arrive or are tapped.
abstract class PushService {
  /// Starts Firebase (once) and asks for permission. False = no push on this phone (denied, or no config).
  Future<bool> start();

  /// This phone's FCM token, or null when there is none (yet). Never logged.
  Future<String?> token();

  /// A new token (FCM replaced the old one).
  Stream<String> get tokenRefresh;

  /// A push tapped in the system tray, including the one that opened the app.
  Stream<PushNote> get taps;

  /// A push that arrived while the app was on screen (the system shows nothing then).
  Stream<PushNote> get foreground;

  /// Forgets this phone's token at FCM (sign-out): the old token stops working.
  Future<void> forget();
}

/// The build has no Firebase config: nothing to do.
class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<bool> start() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefresh => const Stream.empty();
  @override
  Stream<PushNote> get taps => const Stream.empty();
  @override
  Stream<PushNote> get foreground => const Stream.empty();
  @override
  Future<void> forget() async {}
}

class FirebasePushService implements PushService {
  FirebasePushService(this._cfg);

  final PushConfig _cfg;
  Future<bool>? _started;
  final _taps = StreamController<PushNote>.broadcast();
  final _foreground = StreamController<PushNote>.broadcast();
  final _refresh = StreamController<String>.broadcast();

  /// Only after [start] made the Firebase app: before that, FirebaseMessaging.instance throws `[core/no-app]`.
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  @override
  Future<bool> start() => _started ??= _start();

  Future<bool> _start() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: _cfg.apiKey,
            appId: _cfg.appId,
            messagingSenderId: _cfg.senderId,
            projectId: _cfg.projectId,
          ),
        );
      }
      // Android 13+ and iOS ask here; older Android allows notifications without asking.
      final s = await _fcm.requestPermission();
      if (s.authorizationStatus == AuthorizationStatus.denied) return false;
      FirebaseMessaging.onMessageOpenedApp.listen(_tapped);
      FirebaseMessaging.onMessage.listen((m) {
        final n = _note(m);
        if (n != null) _foreground.add(n);
      });
      // The token API, as in token() below.
      // ignore: deprecated_member_use
      _fcm.onTokenRefresh.listen(_refresh.add);
      final first = await _fcm.getInitialMessage();
      if (first != null) _tapped(first);
      return true;
    } on Object catch (e, st) {
      reportQuiet('push: off', e, st);
      _started = null; // try again on the next sign-in
      return false;
    }
  }

  PushNote? _note(RemoteMessage m) => PushNote.fromData(
    m.data,
    title: m.notification?.title,
    body: m.notification?.body,
  );

  void _tapped(RemoteMessage m) {
    final n = _note(m);
    if (n != null) _taps.add(n);
  }

  @override
  Future<String?> token() async {
    // not started (or start failed): no token, and no FCM call
    if (Firebase.apps.isEmpty) {
      return null;
    }
    try {
      // register()/onRegistered need FCM registration by FID, which isn't on; the token API still works.
      // ignore: deprecated_member_use
      return await _fcm.getToken();
    } on Object catch (e, st) {
      // iOS without the push capability (a sideloaded build) has no APNs token: no push, nothing else breaks.
      reportQuiet('push: no token', e, st);
      return null;
    }
  }

  // Our own streams: listening is safe before start (the map listens at sign-in, before Firebase exists).
  @override
  Stream<String> get tokenRefresh => _refresh.stream;
  @override
  Stream<PushNote> get taps => _taps.stream;
  @override
  Stream<PushNote> get foreground => _foreground.stream;

  @override
  Future<void> forget() async {
    if (Firebase.apps.isEmpty) return;
    try {
      // The token API, as in token() above.
      // ignore: deprecated_member_use
      await _fcm.deleteToken();
    } on Object catch (e, st) {
      reportQuiet('push: forget failed', e, st);
    }
  }
}

/// Firebase when the build has its config for this platform, else [NoPushService]. Overridden in tests.
final pushServiceProvider = Provider<PushService>((_) {
  final cfg = PushConfig.fromEnvironment(defaultTargetPlatform);
  return cfg == null ? const NoPushService() : FirebasePushService(cfg);
});
