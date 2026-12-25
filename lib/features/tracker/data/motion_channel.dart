import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android only: the accelerometer watch in `android/.../StillDetector.kt` (channel "findme/motion"), which tells
/// whether the phone has lain still. Batched by the sensor hub, so it costs next to no battery. On iPhone every call
/// is a no-op and [stillSince] is null. Never throws: no answer means "don't know".
class MotionChannel {
  const MotionChannel();

  static const _ch = MethodChannel('findme/motion');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  Future<void> start() => _call('start');

  Future<void> stop() => _call('stop');

  /// Since when the phone has not moved; null when it is moving, has no accelerometer, or sent no readings lately.
  Future<DateTime?> stillSince() async {
    if (!_android) return null;
    try {
      final ms = await _ch.invokeMethod<int>('stillSince');
      return ms == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    } on Object {
      return null;
    }
  }

  Future<void> _call(String method) async {
    if (!_android) return;
    try {
      await _ch.invokeMethod<void>(method);
    } on Object catch (e, st) {
      reportQuiet('motion: $method failed', e, st);
    }
  }
}
