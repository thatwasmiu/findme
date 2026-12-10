import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Is Android's power saving on? With the screen off it switches the GPS chip off for every app, foreground
/// service or not: fixes then come from cell towers (30-70 m, hopping hundreds of metres) or not at all for
/// minutes (seen on a Samsung). No app can override it, so the tracker only says so. iPhone: always false (Low
/// Power Mode leaves location alone).
final powerSavingProvider = Provider<Future<bool> Function()>(
  (_) =>
      () async =>
          defaultTargetPlatform == TargetPlatform.android &&
          await Battery().isInBatterySaveMode,
);

/// true when the phone is plugged in. Only while the app runs (no permission, no background wake).
final chargingProvider = Provider<Stream<bool>>(
  (_) => Battery().onBatteryStateChanged
      .map((s) => s != BatteryState.discharging && s != BatteryState.unknown)
      .distinct(),
);
