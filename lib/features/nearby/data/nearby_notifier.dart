import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows the "friend nearby" notification (guide 27). Android: NearbyBridge.kt on channel "findme/notify", its own
/// notification channel "nearby", so it can be muted apart from reminders. Other platforms: nothing yet.
abstract interface class NearbyNotifier {
  Future<void> show({
    required String id,
    required String title,
    required String body,
  });
}

class ChannelNearbyNotifier implements NearbyNotifier {
  static const _channel = MethodChannel('findme/notify');

  @override
  Future<void> show({
    required String id,
    required String title,
    required String body,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('nearby', {
        'id': id,
        'title': title,
        'body': body,
      });
    } on Object catch (e, st) {
      // No permission, or an old engine without the bridge: no buzz, nothing else changes.
      reportQuiet('nearby: notify failed', e, st);
    }
  }
}

final nearbyNotifierProvider = Provider<NearbyNotifier>(
  (_) => ChannelNearbyNotifier(),
);
