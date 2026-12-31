import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What this phone has for "More accurate location". `allowed`: the physical activity permission.
typedef SenseParts = ({bool allowed, bool steps, bool air});

/// Android only: the sensors behind "More accurate location" (`MotionSense.kt`, channel "findme/sense"):
/// Google's activity detection, the step sensor and the air pressure sensor. Nothing here leaves the phone. Never throws:
/// no answer means "don't know". On iPhone every call is a no-op.
class SenseChannel {
  const SenseChannel();

  static const _ch = MethodChannel('findme/sense');

  /// The permission prompt needs the screen, so `MainActivity` answers this one.
  static const _ask = MethodChannel('findme/sense.ask');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  Future<void> start() => _call('start');

  Future<void> stop() => _call('stop');

  Future<SenseParts> parts() async {
    if (_android) {
      try {
        final m = await _ch.invokeMapMethod<String, bool>('parts');
        if (m != null) {
          return (
            allowed: m['allowed'] ?? false,
            steps: m['steps'] ?? false,
            air: m['air'] ?? false,
          );
        }
      } on Object catch (e, st) {
        reportQuiet('sense: parts failed', e, st);
      }
    }
    return (allowed: false, steps: false, air: false);
  }

  /// Asks for physical activity; true when it is allowed. After two refusals Android answers no without asking.
  Future<bool> ask() async {
    if (!_android) return false;
    try {
      return await _ask.invokeMethod<bool>('ask') ?? false;
    } on Object catch (e, st) {
      reportQuiet('sense: ask failed', e, st);
      return false;
    }
  }

  /// What the sensors say now, with the pressure readings since the last call.
  Future<Sensed> read() async {
    if (!_android) return const Sensed();
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('read');
      if (m == null) return const Sensed();
      final since = _at(m['activitySince']);
      final at = (m['airAt'] as List<Object?>?) ?? const [];
      final air = (m['air'] as List<Object?>?) ?? const [];
      return Sensed(
        activity: since == null
            ? null
            : Activity.values.asNameMap()[m['activity']],
        activitySince: since,
        lastStep: _at(m['lastStep']),
        air: [
          for (var i = 0; i < at.length && i < air.length; i++)
            (_at(at[i])!, (air[i]! as num).toDouble()),
        ],
      );
    } on Object {
      return const Sensed();
    }
  }

  static DateTime? _at(Object? ms) => ms == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(ms as int, isUtc: true);

  Future<void> _call(String method) async {
    if (!_android) return;
    try {
      await _ch.invokeMethod<void>(method);
    } on Object catch (e, st) {
      reportQuiet('sense: $method failed', e, st);
    }
  }
}

/// Overridden with a fake in tests.
final senseChannelProvider = Provider<SenseChannel>(
  (_) => const SenseChannel(),
);
