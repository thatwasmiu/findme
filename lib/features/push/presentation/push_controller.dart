import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/push/data/push_repository.dart';
import 'package:findme/features/push/data/push_service.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// While signed in (the map watches this): starts push, registers this phone with the server and again when FCM
/// replaces its token or the app's language changes (the server words pushes in the last language it got). The
/// state is a tapped push waiting for the map to open its sheet ([take]).
class PushController extends Notifier<PushNote?> {
  @override
  PushNote? build() {
    if (!ref.watch(signedInProvider)) return null;
    final push = ref.watch(pushServiceProvider);
    final List<StreamSubscription<Object?>> subs;
    try {
      subs = [
        push.taps.listen((n) => state = n),
        push.tokenRefresh.listen((t) => unawaited(_register(t))),
      ];
    } on Object catch (e, st) {
      // Push must never stop the map from opening: no push this session.
      reportQuiet('push: off', e, st);
      return null;
    }
    ref.onDispose(() {
      for (final s in subs) {
        unawaited(s.cancel());
      }
    });
    ref.listen(
      languageProvider.select((c) => c.lang),
      (_, _) => unawaited(_start(push)),
    );
    unawaited(_start(push));
    return null;
  }

  Future<void> _start(PushService push) async {
    if (!await push.start() || !ref.mounted) return;
    final token = await push.token();
    if (token != null && ref.mounted) await _register(token);
  }

  Future<void> _register(String token) async {
    try {
      await ref
          .read(pushRepositoryProvider)
          .register(
            token,
            defaultTargetPlatform,
            calls: ref.read(appConfigProvider).mqttUrl != null,
          );
    } on Object catch (e, st) {
      // Offline or the server said no: the next start registers again. The token is never logged.
      reportQuiet('push: register failed', e, st);
    }
    // The check-in service on Google Cloud sends the evening streak reminder to the same phone.
    final checkin = ref.mounted ? ref.read(checkinRepositoryProvider) : null;
    if (checkin == null) return;
    try {
      await checkin.settings(token: token, platform: defaultTargetPlatform);
    } on Object catch (e, st) {
      reportQuiet('push: check-in register failed', e, st);
    }
  }

  /// The tapped push, once: the map opens its sheet.
  PushNote? take() {
    final n = state;
    state = null;
    return n;
  }
}

final pushControllerProvider = NotifierProvider<PushController, PushNote?>(
  PushController.new,
);

/// Sign-out: this phone leaves the account on the server (while the session still works), then FCM drops its
/// token. Never throws, never waits more than a few seconds: sign-out must not hang offline.
final pushSignOutProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    final push = ref.read(pushServiceProvider);
    final checkin = ref.read(checkinRepositoryProvider);
    try {
      final token = await push.token().timeout(const Duration(seconds: 3));
      if (token != null) {
        await Future.wait([
          ref
              .read(pushRepositoryProvider)
              .unregister(token)
              .timeout(const Duration(seconds: 5)),
          // No more streak reminders on this phone either; a failure here only means one stray reminder.
          if (checkin != null)
            checkin
                .dropDevice(token)
                .timeout(const Duration(seconds: 5))
                .catchError((Object _) {}),
        ]);
      }
    } on Object catch (e, st) {
      // Offline, or the account is already gone (deleted): the server forgets the phone with the account, or when
      // FCM reports the dropped token.
      reportQuiet('push: unregister failed', e, st);
    }
    await push.forget().timeout(const Duration(seconds: 5), onTimeout: () {});
  },
);
