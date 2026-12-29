import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trip_albums/presentation/map_capture_screen.dart';
import 'package:findme/features/trip_albums/presentation/trip_album_screen.dart';
import 'package:findme/features/trip_albums/presentation/trip_album_sheet.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

class MockTripAlbums extends Mock implements TripAlbumsRepository;

final now = DateTime.utc(2026, 12, 14, 12);
final trip = TripView(
  id: 't1',
  name: 'Đà Lạt',
  from: DateTime.utc(2026, 12, 12, 1),
  until: DateTime.utc(2026, 12, 14, 9),
  running: false,
);
final empty = TripView(
  id: 't2',
  name: 'Đi chợ',
  from: DateTime.utc(2026, 12, 10, 1),
  until: DateTime.utc(2026, 12, 10, 2),
  running: false,
);
const range = DateRange(
  from: '2026-12-13T17:00:00.000Z',
  to: '2026-12-14T16:59:59.999Z',
);
const photo = PinMedia(id: 'm1', kind: 'image', status: 'ready');
const photo2 = PinMedia(id: 'm2', kind: 'image', status: 'ready');
const tripPin = Pin(
  id: 'p1',
  lat: 11.9,
  lon: 108.4,
  createdAt: '2026-12-13T03:00:00.000Z',
  media: [photo, photo2],
  name: 'Chợ đêm',
);
const saved = TripAlbum(
  id: 'a1',
  tripId: 't1',
  title: 'Đà Lạt',
  pageCount: 4,
  settings: TripAlbumSettings(),
);

void main() {
  late MockTripAlbums albums;
  // What the map screen gives back (null: none taken), and the maps it was asked for.
  Map<String, Uint8List>? taken;
  var shotsAsked = <MapShot>[];
  late MockTrips trips;
  late MockShares shares;

  setUpAll(() {
    registerFallbackValue(range);
    registerFallbackValue(trip);
    registerFallbackValue(const TripAlbumSettings());
    registerFallbackValue(now);
  });

  setUp(() {
    taken = null;
    albums = MockTripAlbums();
    trips = MockTrips();
    when(trips.list).thenAnswer((_) async => [trip, empty]);
    shares = MockShares();
    when(shares.list).thenAnswer((_) async => []);
  });

  Future<TripAlbum> save() => albums.save(
    any(),
    any(),
    any(),
    any(),
    maps: any(named: 'maps'),
    routeMap: any(named: 'routeMap'),
  );

  Future<void> pump(WidgetTester t, Widget home) async {
    final pins = quietPins();
    when(pins.openPins).thenAnswer((_) async => [tripPin]);
    final track = MockTrack();
    when(() => track.fetch(any()))
        .thenAnswer((_) async => const TrackAnswer(Track.empty));
    tallView(t);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            trips: trips,
            shares: shares,
            pins: pins,
            track: track,
          ),
          tripAlbumsRepositoryProvider.overrideWithValue(albums),
          tripAlbumWebProvider.overrideWithValue((uri) => Text('web $uri')),
          mapCaptureProvider.overrideWithValue((_, shots) async {
            shotsAsked = shots;
            return taken;
          }),
          mapFolderProvider.overrideWithValue(
            () => Directory.systemTemp.createTemp('maps'),
          ),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: home),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  /// Opens a trip of the list in its own sheet.
  Future<void> open(WidgetTester t, String name) async {
    await t.tap(find.text(name));
    await t.pumpAndSettle();
  }

  testWidgets('Look Back away: trips as always, no 📖, no error', (t) async {
    when(albums.list).thenAnswer((_) async => null);
    await pump(t, const TripsSheet(range: range));
    expect(find.text('Đà Lạt'), findsOneWidget);
    await open(t, 'Đà Lạt');
    expect(find.text('Đổi tên'), findsOneWidget);
    expect(find.text('Làm album'), findsNothing);
    expect(find.textContaining('Không kết nối'), findsNothing);
  });

  testWidgets('a Look Back that throws changes nothing either', (t) async {
    when(albums.list).thenThrow(StateError('boom'));
    await pump(t, const TripsSheet(range: range));
    await open(t, 'Đà Lạt');
    expect(find.text('Làm album'), findsNothing);
  });

  testWidgets('📖 only on a trip with pictures', (t) async {
    when(albums.list).thenAnswer((_) async => []);
    await pump(t, const TripsSheet(range: range));
    await open(t, 'Đà Lạt');
    expect(find.text('Làm album'), findsOneWidget);
    await t.tap(find.bySemanticsLabel(s.close).last);
    await t.pumpAndSettle();
    await open(t, 'Đi chợ');
    expect(find.text('Đổi tên'), findsOneWidget);
    expect(find.text('Làm album'), findsNothing);
  });

  testWidgets('a trip with an album says so', (t) async {
    when(albums.list).thenAnswer((_) async => [saved]);
    await pump(t, const TripsSheet(range: range));
    expect(find.byIcon(Icons.photo_album_rounded), findsOneWidget);
    await open(t, 'Đà Lạt');
    expect(find.text('Album'), findsOneWidget);
  });

  testWidgets(
    'trips closed before a delete ends: the album goes with its trip',
    (t) async {
      final deleted = Completer<void>();
      when(albums.list).thenAnswer((_) async => [saved]);
      when(() => albums.delete('a1')).thenAnswer((_) async {});
      when(() => trips.delete('t1')).thenAnswer((_) => deleted.future);
      await pump(t, const TripsSheet(range: range));
      await open(t, 'Đà Lạt');
      await t.tap(find.text('Xoá'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Xoá'));
      await t.pumpAndSettle();
      await closeSheet<TripsSheet>(t);
      deleted.complete();
      await t.pump();
      verify(() => albums.delete('a1')).called(1);
    },
  );

  testWidgets('sheet: leave one out, make the album, see it', (t) async {
    when(save).thenAnswer((_) async => saved);
    when(() => albums.viewer('a1'))
        .thenAnswer((_) async => Uri.parse('https://album.test/fm/a1#t=x'));
    await pump(t, TripAlbumSheet(trip: trip));
    expect(find.text('Ảnh (2/2)'), findsOneWidget);
    await t.tap(find.byKey(const Key('pic-m1')));
    await t.pumpAndSettle();
    expect(find.text('Ảnh (1/2)'), findsOneWidget);
    await t.tap(find.text('Tạo album'));
    await t.pumpAndSettle();
    final call = verify(
      () => albums.save(
        any(),
        any(),
        captureAny(),
        any(),
        maps: any(named: 'maps'),
        routeMap: any(named: 'routeMap'),
      ),
    );
    final sent = call.captured.single as TripAlbumSettings;
    expect(sent.exclude, ['m1']);
    expect(find.text('web https://album.test/fm/a1#t=x'), findsOneWidget);
  });

  testWidgets('sheet: Look Back away says so', (t) async {
    when(save).thenThrow(const TripAlbumError('network'));
    await pump(t, TripAlbumSheet(trip: trip));
    await t.tap(find.text('Tạo album'));
    await t.pumpAndSettle();
    expect(find.textContaining('Không kết nối được Look Back'), findsOneWidget);
  });

  testWidgets('sheet: the place map goes up and into the album', (t) async {
    taken = {
      'p1': Uint8List.fromList([1, 2, 3]),
    };
    when(save).thenAnswer((_) async => saved);
    when(() => albums.uploadMap(any())).thenAnswer((_) async => 'mapA');
    when(() => albums.viewer('a1'))
        .thenAnswer((_) async => Uri.parse('https://album.test/fm/a1#t=x'));
    await pump(t, TripAlbumSheet(trip: trip));
    await t.tap(find.text('Tạo album'));
    await pumpUntil(t, find.text('web https://album.test/fm/a1#t=x'));
    expect(shotsAsked.map((s) => s.key), ['p1']); // one place: no route map
    final call = verify(
      () => albums.save(
        any(),
        any(),
        any(),
        any(),
        maps: captureAny(named: 'maps'),
        routeMap: captureAny(named: 'routeMap'),
      ),
    );
    expect(call.captured, [
      {'p1': 'mapA'},
      null,
    ]);
  });

  testWidgets('sheet: maps off, no map screen at all', (t) async {
    when(save).thenAnswer((_) async => saved);
    when(() => albums.viewer('a1')).thenAnswer((_) async => null);
    await pump(t, TripAlbumSheet(trip: trip));
    await t.tap(find.text('Bản đồ từng nơi và cả chuyến đi'));
    await t.pumpAndSettle();
    shotsAsked = const [];
    await t.tap(find.text('Tạo album'));
    await t.pumpAndSettle();
    expect(shotsAsked, isEmpty);
    verifyNever(() => albums.uploadMap(any()));
  });
}
