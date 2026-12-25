import 'dart:async';
import 'dart:ui' show FrameTiming;

import 'package:findme/core/perf/screen_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../helpers/sentry_fake.dart';

/// A frame that ended at [at]; [wait] is a busy UI thread holding it up before it could build.
FrameTiming frame(DateTime at, {int wait = 0, int build = 4, int raster = 4}) {
  const start = 1000000;
  final built = start + (wait + build) * 1000;
  return FrameTiming(
    vsyncStart: start,
    buildStart: start + wait * 1000,
    buildFinish: built,
    rasterStart: built,
    rasterFinish: built + raster * 1000,
    rasterFinishWallTime: at.microsecondsSinceEpoch,
  );
}

void main() {
  late DateTime now;
  late List<ScreenVisit> sent;
  late ScreenWatch watch;

  void pass(Duration d) => now = now.add(d);

  setUp(() {
    now = DateTime(2026, 12, 25, 9);
    sent = [];
    watch = ScreenWatch(send: sent.add, now: () => now);
  });

  final navigator = GlobalKey<NavigatorState>();

  Future<void> app(WidgetTester t) async {
    addTearDown(watch.stop);
    watch
      ..start()
      ..home(Screen.map);
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [watch.observer()],
        home: const SizedBox(),
      ),
    );
    await t.pump(const Duration(seconds: 2));
    sent.clear(); // the frames of the test's own start
  }

  void open(Screen s) => unawaited(
    showModalBottomSheet<void>(
      context: navigator.currentContext!,
      routeSettings: s.route,
      builder: (_) => const Text('sheet'),
    ),
  );

  Iterable<(String, int, int, int)> counts() =>
      sent.map((v) => (v.screen, v.total, v.slow, v.frozen));

  testWidgets('slow and frozen frames count for the screen they were on', (
    t,
  ) async {
    await app(t);
    pass(const Duration(seconds: 1));
    watch.frames([frame(now), frame(now, build: 40)]);
    open(Screen.friends);
    await t.pump();
    pass(const Duration(seconds: 1));
    watch.frames([
      frame(now),
      frame(now, raster: 30),
      frame(now, build: 900),
      frame(now, wait: 800),
    ]);
    // Drawn before the sheet, handed over late: still the map's.
    watch.frames([frame(now.subtract(const Duration(milliseconds: 1200)))]);
    navigator.currentState!.pop();
    await t.pump(const Duration(seconds: 2));
    expect(
      counts(),
      containsAllInOrder([('Map', 3, 1, 0), ('Friends', 4, 1, 2)]),
    );
    expect(sent.last.worst, const Duration(milliseconds: 904));
  });

  testWidgets('a dialog has no name: its frames stay with the screen below', (
    t,
  ) async {
    await app(t);
    open(Screen.trips);
    await t.pump();
    unawaited(
      showDialog<void>(
        context: navigator.currentContext!,
        builder: (_) => const Text('sure?'),
      ),
    );
    await t.pump();
    pass(const Duration(seconds: 1));
    watch.frames([frame(now)]);
    navigator.currentState!.pop();
    await t.pump();
    navigator.currentState!.pop();
    await t.pump(const Duration(seconds: 2));
    expect(counts().where((c) => c.$1 == 'Trips'), [('Trips', 1, 0, 0)]);
  });

  testWidgets(
    'going to the background ends the visit; coming back starts one',
    (t) async {
      await app(t);
      pass(const Duration(seconds: 1));
      watch.frames([frame(now)]);
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ].forEach(t.binding.handleAppLifecycleStateChanged);
      await t.pump(const Duration(seconds: 2));
      expect(counts(), [('Map', 1, 0, 0)]);
      pass(const Duration(hours: 1));
      [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(t.binding.handleAppLifecycleStateChanged);
      watch.frames([frame(now)]);
      watch.stop();
      await t.pump(const Duration(seconds: 2));
      expect(counts(), [('Map', 1, 0, 0), ('Map', 1, 0, 0)]);
      expect(sent.last.start, now);
    },
  );

  testWidgets(
    'a map left open reports every five minutes; no frames, no report',
    (t) async {
      await app(t);
      pass(ScreenWatch.longest);
      watch.frames([frame(now)]);
      await t.pump(const Duration(seconds: 2));
      expect(counts(), [('Map', 1, 0, 0)]);
      watch.home(Screen.signIn);
      await t.pump(const Duration(seconds: 2));
      expect(sent, hasLength(1));
    },
  );

  testWidgets('another language: a new navigator starts with nothing open', (
    t,
  ) async {
    await app(t);
    open(Screen.account);
    await t.pump();
    await t.pumpWidget(
      MaterialApp(
        key: const ValueKey('en'),
        navigatorObservers: [watch.observer()],
        home: const SizedBox(),
      ),
    );
    pass(const Duration(seconds: 1));
    watch
      ..home(Screen.map)
      ..frames([frame(now)])
      ..stop();
    await t.pump(const Duration(seconds: 2));
    expect(counts().last, ('Map', 1, 0, 0));
  });

  test('a visit goes to Sentry with its counts, start and end', () async {
    final sentry = await FakeSentry.start();
    final v = ScreenVisit('Friends', now)
      ..end = now.add(const Duration(seconds: 9))
      ..add(frame(now))
      ..add(frame(now, build: 36, raster: 1));
    sendVisit(v);
    final s = (await sentry.spans()).single;
    expect(s.name, 'Friends');
    expect(s.alone, isTrue);
    expect(s.data, containsPair('sentry.op', 'ui.screen'));
    expect(s.data, containsPair('frames.total', 2));
    expect(s.data, containsPair('frames.slow', 1));
    expect(s.data, containsPair('frames.frozen', 0));
    expect(s.data['frames.delay'], closeTo(0.0193, 0.001));
    expect(s.data, containsPair('findme.worst_frame_ms', 37));
  });

  testWidgets('the SDK times a named sheet, and leaves dialogs alone', (
    t,
  ) async {
    final sentry = (await t.runAsync(FakeSentry.start))!;
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [SentryNavigatorObserver()],
        home: const SizedBox(),
      ),
    );
    open(Screen.friends);
    await t.pump();
    unawaited(
      showDialog<void>(
        context: navigator.currentContext!,
        builder: (_) => const Text('sure?'),
      ),
    );
    await t.pump(const Duration(seconds: 4)); // quiet for 3 s: opened
    // A span is finished half in the test's time, half in real time.
    for (var i = 0; i < 3; i++) {
      await t.runAsync(sentry.spans);
      await t.pump();
    }
    final spans = (await t.runAsync(sentry.spans))!;
    expect(spans.map((s) => (s.name, s.data['sentry.op'])), [
      ('Friends initial display', 'ui.load.initial_display'),
      ('Friends', 'ui.load'),
    ]);
  });
}
