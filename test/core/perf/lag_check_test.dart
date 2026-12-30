import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/perf/lag_check.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screen_watch_test.dart' show frame;

void main() {
  final at = DateTime(2026, 12, 30, 9);
  late DebugLog log;

  Future<LagEntry?> stutter(
    WidgetTester t, {
    required double speed,
    int late = 5,
    int wait = 0,
    int build = 4,
    int raster = 4,
  }) async {
    log = DebugLog();
    LagCheck(screen: () => 'Map', log: log, speed: () async => speed)
      ..frames([
        for (var i = 0; i < 10; i++) frame(at),
        for (var i = 0; i < late; i++)
          frame(at, wait: wait, build: build, raster: raster),
      ])
      ..frames([frame(at)]);
    await t.pump(LagCheck.burst);
    return log.lag.firstOrNull;
  }

  testWidgets('late on an ordinary phone: the app is slow', (t) async {
    final e = await stutter(t, speed: 1.1, build: 40);
    expect(e?.cause, LagCause.app);
    expect(
      e?.what,
      'Map · 5 of 16 frames late · worst 40 ms · mostly building widgets · phone speed 110%',
    );
  });

  testWidgets('an ordinary phone would have made it: the phone is slow', (
    t,
  ) async {
    final e = await stutter(t, speed: 0.4, raster: 40); // 16 ms at full speed
    expect(e?.cause, LagCause.phone);
    expect(e?.what, contains('mostly drawing · phone speed 40%'));
  });

  testWidgets('a slow phone does not excuse a very slow app', (t) async {
    final e = await stutter(t, speed: 0.4, wait: 200);
    expect(e?.cause, LagCause.app);
    expect(e?.what, contains('mostly other work on the app thread'));
  });

  testWidgets('drawing late on a fast processor: cannot tell', (t) async {
    final e = await stutter(t, speed: 1, raster: 40);
    expect(e?.cause, LagCause.drawing);
  });

  testWidgets('one or two frames a little late: nobody noticed', (t) async {
    expect(await stutter(t, speed: 1, late: 2, build: 30), isNull);
    expect(await stutter(t, speed: 1, late: 1, build: 150), isNotNull);
  });

  test('the phone is measured', () async {
    expect(await phoneSpeed(), greaterThan(0));
  });
}
