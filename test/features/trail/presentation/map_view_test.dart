import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/furr_tiger.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:findme/features/trail/presentation/paw_layer.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';

/// Reduced motion: Ferr's endless hop would keep pumpAndSettle from ever settling (furr_tiger_test covers it).
Widget host(Widget map, MemoryPrefs prefs) => ProviderScope(
  overrides: baseOverrides(auth: fakeAuth(), prefs: prefs),
  child: MaterialApp(
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(disableAnimations: true),
      child: child!,
    ),
    home: Scaffold(body: map),
  ),
);

void main() {
  const pts = [
    TrackPoint(105.78, 21.03, 1000),
    TrackPoint(105.781, 21.031, 1060),
  ];
  const stop = Stop(
    lon: 105.78,
    lat: 21.03,
    start: '2026-10-27T01:00:00Z',
    end: '2026-10-27T02:00:00Z',
    seconds: 3600,
  );

  testWidgets('draws stops and Ferr on the last point, remembers it', (
    t,
  ) async {
    final prefs = MemoryPrefs();
    await t.pumpWidget(
      host(
        const MapView(
          points: pts,
          stops: [stop],
          last: LastPoint(
            lon: 105.781,
            lat: 21.031,
            ts: '2026-10-27T02:00:00Z',
          ),
          showTiles: false,
        ),
        prefs,
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('🐾'), findsOneWidget);
    expect(find.bySemanticsLabel('Lần cuối thấy ở đây'), findsOneWidget);
    expect(prefs.start, (105.781, 21.031));
  });

  testWidgets('Ferr on where the phone is now says so', (t) async {
    await t.pumpWidget(
      host(
        const MapView(
          points: pts,
          stops: [],
          last: LastPoint(lon: 105.78, lat: 21, ts: '2026-12-16T11:00:00Z'),
          lastIsNow: true,
          showTiles: false,
        ),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Đang ở đây'), findsOneWidget);
    expect(find.bySemanticsLabel('Lần cuối thấy ở đây'), findsNothing);
  });

  testWidgets('tapping a stop tells its name, or "Một nơi xinh xinh"', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        const MapView(points: pts, stops: [stop], showTiles: false),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('🐾'));
    await t.pump();
    expect(find.textContaining('Một nơi xinh xinh'), findsOneWidget);
    expect(find.textContaining('1 giờ'), findsOneWidget);
  });

  testWidgets(
    'a friend pin shows their initial; replay hides "me" and shows the walker',
    (t) async {
      const friend = MapFriend(
        id: 'b',
        name: 'bình',
        color: Colors.teal,
        points: pts,
        last: LastPoint(lon: 105.78, lat: 21.03, ts: 'T'),
      );
      await t.pumpWidget(
        host(
          const MapView(
            points: pts,
            stops: [],
            last: LastPoint(lon: 105.781, lat: 21.031, ts: 'T'),
            friends: [friend],
            showTiles: false,
          ),
          MemoryPrefs(),
        ),
      );
      await t.pumpAndSettle();
      ProviderScope.containerOf(t.element(find.byType(MapView)))
          .read(replayControllerProvider.notifier)
        ..start(pts)
        ..seek(0.5);
      await t.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);
      expect(find.bySemanticsLabel('Lần cuối thấy ở đây'), findsNothing);
      expect(find.bySemanticsLabel('Phát lại'), findsOneWidget);
    },
  );

  testWidgets('cannot zoom past the last tile level (19): no gray map', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        const MapView(points: pts, stops: [stop], showTiles: false),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    final map = t.widget<FlutterMap>(find.byType(FlutterMap)).mapController!
      ..move(const LatLng(21.03, 105.78), 22);
    await t.pump();
    expect(map.camera.zoom, 19);
  });

  testWidgets('asked twice for the same spot, the map goes there twice', (
    t,
  ) async {
    await t.pumpWidget(
      host(
        const MapView(points: pts, stops: [stop], showTiles: false),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    final map = t.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;
    final fly = ProviderScope.containerOf(t.element(find.byType(MapView)))
        .read(flyToProvider.notifier);
    for (var i = 0; i < 2; i++) {
      map.move(const LatLng(16, 107), 3); // zoomed all the way out, elsewhere
      fly.go(105.78, 21.03);
      await t.pumpAndSettle();
      expect(map.camera.zoom, 17, reason: 'tap ${i + 1}');
      expect(map.camera.center.latitude, closeTo(21.03, 1e-6));
    }
  });

  testWidgets("a friend's trip: they walk it, not Ferr", (t) async {
    await t.pumpWidget(
      host(
        const MapView(points: pts, stops: [], showTiles: false),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(MapView)));
    c
        .read(replayControllerProvider.notifier)
        .startFriend(
          const MapFriend(
            id: 'd',
            name: 'Dũng',
            color: Colors.teal,
            points: pts,
          ),
        );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Dũng'), findsOneWidget);
    expect(find.byType(FurrTiger), findsNothing);
    c.read(replayControllerProvider.notifier).stop();
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Dũng'), findsNothing);
  });

  testWidgets('the picked trail style is for your own trail only', (t) async {
    SharedPreferences.setMockInitialValues({
      trailStyleKey: 'stars',
      furrOutfitKey: 'king',
    });
    await t.pumpWidget(
      host(
        const MapView(
          points: pts,
          stops: [],
          last: LastPoint(lon: 105.78, lat: 21, ts: '2026-12-16T11:00:00Z'),
          friends: [
            MapFriend(id: 'f', name: 'B', color: Colors.teal, points: pts),
          ],
          showTiles: false,
        ),
        MemoryPrefs(),
      ),
    );
    await t.pumpAndSettle();
    final layers = t.widgetList<PawLayer>(find.byType(PawLayer)).toList();
    expect(layers.map((l) => l.style), [TrailStyle.stars, TrailStyle.paws]);
    final furr = find.descendant(
      of: find.byKey(const Key('furr-face')),
      matching: find.byType(Image),
    );
    expect(
      (t.widget<Image>(furr).image as AssetImage).assetName,
      FurrOutfit.king.asset,
    );
  });
}
