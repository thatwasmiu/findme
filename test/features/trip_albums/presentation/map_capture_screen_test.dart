import 'dart:typed_data';

import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trip_albums/presentation/map_capture_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fakes.dart';

const shots = [
  MapShot('route', [
    (lat: 11.94, lon: 108.44),
    (lat: 11.95, lon: 108.45),
  ], 'Cả chuyến đi'),
  MapShot('p1', [(lat: 11.94, lon: 108.44)], 'Chợ đêm'),
];

void main() {
  late Map<String, Uint8List>? got;
  late bool done;

  Future<void> open(WidgetTester t, Duration settle) async {
    done = false;
    got = null;
    tallView(t);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final route = MaterialPageRoute<Map<String, Uint8List>>(
                builder: (_) => MapCaptureScreen(
                  shots: shots,
                  settle: settle,
                  showTiles: false,
                ),
              );
              got = await Navigator.of(context).push(route);
              done = true;
            },
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('one map at a time, with its place and the OSM credit under it', (
    t,
  ) async {
    await open(t, const Duration(seconds: 2));
    expect(find.text('🗺️ Bản đồ 1/2'), findsOneWidget);
    expect(find.text('Cả chuyến đi'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
    // The credit sits under the map, not inside the picture (Look Back credits the album page instead).
    expect(
      find.descendant(
        of: find.byType(ShotMap),
        matching: find.textContaining('OpenStreetMap'),
      ),
      findsNothing,
    );
    // ponytail: taking the picture (toImage) needs the real engine; checked on a phone, not here.
    await t.tap(find.text('Bỏ qua bản đồ'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 3)); // the waiting loop ends quietly
  });

  testWidgets('Bỏ qua bản đồ goes back with what was taken so far', (t) async {
    await open(t, const Duration(seconds: 30));
    await t.tap(find.text('Bỏ qua bản đồ'));
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(got, isEmpty);
    await t.pump(const Duration(seconds: 31)); // the waiting loop ends quietly
  });
}
