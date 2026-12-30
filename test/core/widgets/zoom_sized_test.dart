import 'package:findme/core/widgets/zoom_sized.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/pin_layer.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import '../../helpers/fakes.dart';

void main() {
  test('markerScale: whole up close, `far` far out, even in between', () {
    expect(markerScale(19, 0.6), 1);
    expect(markerScale(15, 0.6), 1);
    expect(markerScale(13, 0.6), closeTo(0.8, 1e-9));
    expect(markerScale(11, 0.6), closeTo(0.6, 1e-9));
    expect(markerScale(3, 0.35), 0.35);
  });

  testWidgets('flags shrink zoomed out, and still open at the edge', (t) async {
    final map = MapController();
    final opened = <String>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(auth: fakeAuth()),
        child: MaterialApp(
          home: FlutterMap(
            mapController: map,
            options: const MapOptions(
              initialCenter: LatLng(21, 105),
              initialZoom: 16,
            ),
            children: [
              ...planLayers(
                const Plan(
                  id: 'p',
                  name: 'x',
                  stops: [PlanStop(id: 's', lat: 21, lon: 105, name: 'Hồ')],
                ),
                onStop: (s) => opened.add(s.id),
              ),
            ],
          ),
        ),
      ),
    );
    final number = find.text('1');
    final near = t.getRect(number);
    final marker = t.getRect(find.byType(PlanFlag));

    map.move(const LatLng(21, 105), 8);
    await t.pump();
    expect(t.getRect(number).height, closeTo(near.height * 0.6, 0.01));
    // The tip's end of the marker has not moved, and the whole marker still takes a tap.
    final far = t.getRect(find.byType(PlanFlag));
    expect(far, marker);
    await t.tapAt(far.topLeft + const Offset(2, 2));
    expect(opened, ['s']);
  });

  testWidgets('photo bubbles shrink further, without their count', (t) async {
    final map = MapController();
    final opened = <Pin>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(auth: fakeAuth()),
        child: MaterialApp(
          home: FlutterMap(
            mapController: map,
            options: const MapOptions(
              initialCenter: LatLng(21, 105),
              initialZoom: 16,
            ),
            children: [
              PinBubbles(
                pins: const [
                  Pin(
                    id: 'a',
                    lat: 21,
                    lon: 105,
                    createdAt: '2026-11-10T05:00:00.000Z',
                    media: [
                      PinMedia(id: 'm1', kind: 'image', status: 'processing'),
                      PinMedia(id: 'm2', kind: 'image', status: 'processing'),
                    ],
                  ),
                ],
                onOpen: opened.add,
                onZoomIn: (_, _) {},
              ),
            ],
          ),
        ),
      ),
    );
    final photo = find.text('⏳');
    final near = t.getRect(photo).height;
    expect(find.text('2'), findsOneWidget);
    map.move(const LatLng(21, 105), 8);
    await t.pump();
    expect(find.text('2'), findsNothing);
    expect(t.getRect(photo).height, closeTo(near * 0.35, 0.01));
    final c = t.getCenter(find.byType(FlutterMap));
    await t.tapAt(c + const Offset(-22, -22));
    expect(opened, hasLength(1));
  });
}
