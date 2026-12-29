import 'package:findme/app.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trail/presentation/trail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

/// The signed-in screen with a day of two prints.
Future<void> open(WidgetTester t) async {
  final now = DateTime(2026, 10, 28, 15);
  final sec = now.millisecondsSinceEpoch ~/ 1000;
  final track = MockTrack();
  stubFetch(
    track,
    (_) async => Track(
      points: [
        TrackPoint(105.78, 21.03, sec - 600),
        TrackPoint(105.781, 21.031, sec - 60),
      ],
      last: LastPoint(lon: 105.781, lat: 21.031, ts: isoMs(now)),
    ),
  );
  final friends = MockFriends();
  when(friends.me)
      .thenAnswer((_) async => const Me(name: 'Đạt', friendCode: 'K'));
  when(friends.relations).thenAnswer((_) async => Relations.empty);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...baseOverrides(auth: fakeAuth(), track: track, friends: friends),
        nowProvider.overrideWithValue(() => now),
      ],
      child: const FindMeApp(showTiles: false),
    ),
  );
  await t.pump();
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
}

/// How often the map and the trail sheet were built again while [act] ran.
Future<({int map, int sheet})> rebuilds(Future<void> Function() act) async {
  var map = 0;
  var sheet = 0;
  debugOnRebuildDirtyWidget = (e, _) {
    if (e.widget is MapView) map++;
    if (e.widget is TrailSheet) sheet++;
  };
  try {
    await act();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return (map: map, sheet: sheet);
}

void main() {
  setUpAll(() => registerFallbackValue(const DateRange(from: '', to: '')));

  // The phone's quick settings (its location switch) cover the app without hiding it: inactive, then resumed.
  testWidgets('back from the quick settings: GPS is asked again', (t) async {
    await open(t);
    final tracker = ProviderScope.containerOf(
      t.element(find.byType(MapView)),
    ).read(trackerControllerProvider.notifier) as FakeTracker;
    tracker.calls.clear();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(tracker.calls, isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(tracker.calls, ['recover']);
    // Away and back: once too.
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(t.binding.handleAppLifecycleStateChanged);
    expect(tracker.calls.where((c) => c == 'recover'), hasLength(2));
  });

  testWidgets('dragging the sheet moves the buttons, not the map', (t) async {
    await open(t);
    final camera = find.bySemanticsLabel('Chụp ảnh ở đây');
    final before = t.getCenter(camera).dy;
    final sheet = t.getTopLeft(find.text('Nhật ký ngày')).dy;
    final drag = await t.startGesture(t.getCenter(find.text('Nhật ký ngày')));
    final n = await rebuilds(() async {
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, -15));
        await t.pump(const Duration(milliseconds: 16));
      }
    });
    final up = sheet - t.getTopLeft(find.text('Nhật ký ngày')).dy;
    expect(up, greaterThan(0));
    expect(before - t.getCenter(camera).dy, moreOrLessEquals(up, epsilon: 1));
    expect(n, (map: 0, sheet: 0));
    await drag.up();
    await t.pumpWidget(const SizedBox()); // stop the polling timers
  });

  testWidgets('a replay frame moves the walker, not the whole screen', (
    t,
  ) async {
    await open(t);
    await t.tap(find.text('▶️ Phát lại'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final c = ProviderScope.containerOf(t.element(find.byType(MapView)));
    final pos = c.read(replayControllerProvider)!.pos;
    // By name: the sheet's button says "Dừng" while it replays, so only the walker is called this.
    final walker = find.bySemanticsLabel('Phát lại');
    final from = t.getCenter(walker);
    final n = await rebuilds(() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    });
    expect(c.read(replayControllerProvider)!.pos, greaterThan(pos));
    expect(t.getCenter(walker), isNot(from));
    expect(n, (map: 0, sheet: 0));
    await t.pumpWidget(const SizedBox());
  });
}
