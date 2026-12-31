import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/presentation/store_card.dart';
import 'package:findme/features/stores/presentation/stores_controller.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/map_screen.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../pins/presentation/pins_ui_test.dart' show FakeSignedIn;

final shogi = MapStore(
  id: 'store-aaaa',
  name: 'Shogi house',
  icon: '♟️',
  lat: home.latitude,
  lon: home.longitude,
  url: Uri.parse('https://shogi.example/play?x=1'),
);

final Finder marker = find.bySemanticsLabel('Cửa hàng: Shogi house');

Widget storesHost(
  Widget child, {
  MockStores? stores,
  List<Override> more = const [],
}) => ProviderScope(
  overrides: [
    ...baseOverrides(auth: fakeAuth(), stores: stores),
    authControllerProvider.overrideWith(FakeSignedIn.new),
    ...more,
  ],
  child: MaterialApp(
    theme: buildTheme(),
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(disableAnimations: true),
      child: child!,
    ),
    home: child,
  ),
);

void main() {
  Future<ProviderContainer> openMap(WidgetTester t) async {
    final repo = quietStores();
    when(repo.list).thenAnswer((_) async => [shogi]);
    await t.pumpWidget(
      storesHost(const MapScreen(showTiles: false), stores: repo),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    return ProviderScope.containerOf(t.element(find.byType(MapScreen)));
  }

  Future<void> tapMarker(WidgetTester t) async {
    await t.tap(marker);
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a store on the map, and a tap tells which', (t) async {
    MapStore? tapped;
    await t.pumpWidget(
      storesHost(
        MapView(
          points: const [],
          stops: const [],
          showTiles: false,
          stores: [shogi],
          onStore: (s) => tapped = s,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(marker, findsOneWidget);
    await tapMarker(t);
    expect(tapped?.id, 'store-aaaa');
  });

  testWidgets('a photo on the same spot takes the tap', (t) async {
    MapStore? store;
    Pin? pin;
    await t.pumpWidget(
      storesHost(
        MapView(
          points: const [],
          stops: const [],
          showTiles: false,
          stores: [shogi],
          onStore: (s) => store = s,
          pins: [
            Pin(
              id: 'a',
              lat: home.latitude,
              lon: home.longitude,
              createdAt: '2026-12-31T05:00:00.000Z',
              media: const [],
            ),
          ],
          onPin: (p) => pin = p,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(marker));
    await t.pump(const Duration(milliseconds: 400));
    expect(pin?.id, 'a');
    expect(store, isNull);
  });

  testWidgets('its card: the name and the website, closed by ✕ or back', (
    t,
  ) async {
    await openMap(t);
    await tapMarker(t);
    expect(find.text('Shogi house'), findsOneWidget);
    expect(find.text('shogi.example'), findsOneWidget);
    expect(find.text('Mở'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Đóng'));
    await t.pump();
    expect(find.byType(StoreCard), findsNothing);

    await tapMarker(t);
    expect(find.byType(StoreCard), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.byType(StoreCard), findsNothing);
    expect(find.byType(MapScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox()); // stop the polling timers
  });

  testWidgets('taken off the map while its card is open: it closes', (t) async {
    final c = await openMap(t);
    await tapMarker(t);
    expect(find.byType(StoreCard), findsOneWidget);
    c.read(storesControllerProvider.notifier).state = const [];
    await t.pump();
    expect(find.byType(StoreCard), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no stores during a replay', (t) async {
    final c = await openMap(t);
    expect(marker, findsOneWidget);
    c.read(replayControllerProvider.notifier).start(const [
      TrackPoint(105.8542, 21.0285, 1798700000),
      TrackPoint(105.8552, 21.0295, 1798700600),
    ]);
    await t.pump();
    expect(c.read(replayControllerProvider), isNotNull);
    expect(marker, findsNothing);
    c.read(replayControllerProvider.notifier).stop();
    await t.pump();
    expect(marker, findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
