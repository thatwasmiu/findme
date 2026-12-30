import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show FrameTiming;

import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:flutter/widgets.dart';

const _rounds = 2000000;

/// What [_rounds] of [_sum] take on an ordinary phone: 5 clock ticks each (multiply 3, add 1, mask 1) at 2.4 GHz.
// ponytail: worked out, not measured on phones, and it times the processor only, not graphics (see [LagCause.drawing]).
// Change this one number if ordinary phones read far from 100%.
const _ordinaryUs = 4200;

/// Each step needs the one before it, so neither a wide processor nor the compiler can skip ahead.
int _sum(int seed) {
  var x = seed;
  for (var i = 0; i < _rounds; i++) {
    x = (x * 1103515245 + 12345) & 0x7fffffff;
  }
  return x;
}

double _measure() {
  var best = 1 << 30;
  var x = 1;
  // The best of five: the first ones also wake the processor up.
  for (var i = 0; i < 5; i++) {
    final watch = Stopwatch()..start();
    x = _sum(x);
    final us = watch.elapsedMicroseconds;
    if (us < best) best = us;
  }
  return x < 0
      ? 0
      : _ordinaryUs / best; // [x] is used, so the work is not thrown away
}

/// How fast the phone is right now: 1 = an ordinary phone, 0.5 = half of that (a weak, hot or busy phone, or one
/// saving power). Always the same work, away from the app's own thread, so slow app code does not change it.
Future<double> phoneSpeed() => Isolate.run(_measure);

/// Tells, for the 🐞 console, whether a stutter is the app's fault or the phone's (guide 21 §14). When frames come
/// late it takes the [phoneSpeed] at that moment: a frame that an ordinary phone would have drawn in time is the
/// phone's, any other is the app's, unless it was the drawing that took long ([LagCause.drawing]).
class LagCheck {
  LagCheck({required this.screen, DebugLog? log, this.speed = phoneSpeed})
    : _log = log ?? DebugLog.instance;

  final String? Function() screen;
  final Future<double> Function() speed;
  final DebugLog _log;

  /// One stutter: what comes within this long of its first late frame.
  static const burst = Duration(seconds: 2);

  /// Fewer late frames than this, none of them [_felt], go unnoticed.
  static const _few = 3;
  static const _felt = Duration(milliseconds: 100);

  final _late = <FrameTiming>[];
  int _total = 0;
  Timer? _end;

  void start() => WidgetsBinding.instance.addTimingsCallback(frames);

  void stop() {
    WidgetsBinding.instance.removeTimingsCallback(frames);
    _end?.cancel();
    _end = null;
  }

  static Duration _ui(FrameTiming t) => t.vsyncOverhead + t.buildDuration;
  static Duration _longest(FrameTiming t) =>
      _ui(t) > t.rasterDuration ? _ui(t) : t.rasterDuration;

  @visibleForTesting
  void frames(List<FrameTiming> timings) {
    final late = timings.where((t) => _longest(t) > slowFrame);
    if (_end == null) {
      if (late.isEmpty) return;
      _late.clear();
      _total = 0;
      final now = speed(); // while it stutters, not after
      final where = screen();
      _end = Timer(burst, () => unawaited(_report(now, where)));
    }
    _total += timings.length;
    _late.addAll(late);
  }

  Future<void> _report(Future<double> measured, String? where) async {
    final late = [..._late];
    final total = _total;
    _end = null;
    final worst = late.map(_longest).reduce((a, b) => a > b ? a : b);
    if (late.length < _few && worst < _felt) return;
    final speed = await measured;
    final k = speed < 1 ? speed : 1.0;
    final apps = late.where((t) => _longest(t) * k > slowFrame).length;

    Duration sum(Duration Function(FrameTiming) of) =>
        late.map(of).fold(Duration.zero, (a, b) => a + b);
    final parts = {
      'other work on the app thread': sum((t) => t.vsyncOverhead),
      'building widgets': sum((t) => t.buildDuration),
      'drawing': sum((t) => t.rasterDuration),
    };
    final most = parts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    _log.add(
      LagEntry(
        [
          ?where,
          '${late.length} of $total frames late',
          'worst ${worst.inMilliseconds} ms',
          'mostly ${most.key}',
          'phone speed ${(speed * 100).round()}%',
        ].join(' · '),
        apps * 2 < late.length
            ? LagCause.phone
            : most.key == 'drawing'
            ? LagCause.drawing
            : LagCause.app,
      ),
    );
  }
}
