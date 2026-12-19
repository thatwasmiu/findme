import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_test/flutter_test.dart';

Pin pin(String id, String at, List<PinMedia> media, {String? sub}) =>
    Pin(id: id, lat: 11.9, lon: 108.4, createdAt: at, media: media, sub: sub);

PinMedia ready(String id, {String kind = 'image'}) =>
    PinMedia(id: id, kind: kind, status: 'ready', thumb: '$id/thumb.webp');

PinMedia busy(String id) =>
    PinMedia(id: id, kind: 'image', status: 'processing');

final now = DateTime.utc(2026, 12, 14, 12);
final trip = TripView(
  id: 't1',
  name: 'Đà Lạt',
  from: DateTime.utc(2026, 12, 12, 1),
  until: DateTime.utc(2026, 12, 14, 9),
  running: false,
);

void main() {
  test('tripPictures: your ready pictures inside the window, oldest first', () {
    final pins = [
      pin('late', '2026-12-13T08:00:00.000Z', [ready('c')]),
      pin('early', '2026-12-12T02:00:00.000Z', [ready('a'), busy('x')]),
      pin('before', '2026-12-11T23:00:00.000Z', [ready('no1')]),
      pin('after', '2026-12-14T10:00:00.000Z', [ready('no2')]),
      pin('friend', '2026-12-13T00:00:00.000Z', [ready('no3')], sub: 'b'),
      pin('video', '2026-12-13T09:00:00.000Z', [ready('v', kind: 'video')]),
    ];
    final got = tripPictures(pins, trip, now);
    expect([for (final p in got) p.media.id], ['a', 'c', 'v']);
    expect(got.first.pin.id, 'early');
  });

  test('tripPictures: a running trip with no end counts up to now', () {
    final open = TripView(
      id: 't2',
      name: 'Đi chợ',
      from: DateTime.utc(2026, 12, 14, 10),
      until: null,
      running: true,
    );
    final pins = [
      pin('in', '2026-12-14T11:00:00.000Z', [ready('a')]),
      pin('future', '2026-12-14T13:00:00.000Z', [ready('b')]),
    ];
    expect([for (final p in tripPictures(pins, open, now)) p.media.id], ['a']);
  });

  test('tripDates: one day, several days, across a new year', () {
    final day = TripView(
      id: 'd',
      name: 'd',
      from: DateTime(2026, 12, 12, 8),
      until: DateTime(2026, 12, 12, 20),
      running: false,
    );
    expect(tripDates(day, now), '12/12/2026');
    final days = TripView(
      id: 'd',
      name: 'd',
      from: DateTime(2026, 12, 12, 8),
      until: DateTime(2026, 12, 14, 20),
      running: false,
    );
    expect(tripDates(days, now), '12/12 – 14/12/2026');
    final year = TripView(
      id: 'd',
      name: 'd',
      from: DateTime(2026, 12, 31, 8),
      until: DateTime(2027, 1, 2, 20),
      running: false,
    );
    expect(tripDates(year, now), '31/12/2026 – 2/1/2027');
  });

  test('settings and album read from Look Back, with defaults', () {
    final a = TripAlbum.fromJson(const {
      'id': 'a1',
      'tripId': 't1',
      'title': 'Đà Lạt',
      'pageCount': 6,
      'coverMediaId': 'c',
      'settings': {
        'mode': 'manga',
        'exclude': ['x'],
        'cover': 'c',
        'captions': false,
        'journey': true,
      },
    });
    expect(a.settings.style, AlbumStyle.manga);
    expect(a.settings.exclude, ['x']);
    expect(a.settings.captions, isFalse);
    final bare = TripAlbumSettings.fromJson(const {'mode': 'nope'});
    expect(bare.style, AlbumStyle.scrapbook);
    expect(bare.captions && bare.journey, isTrue);
    expect(bare.exclude, isEmpty);
  });

  test('copyWith: cover can be cleared', () {
    const s = TripAlbumSettings(cover: 'c');
    expect(s.copyWith(cover: () => null).cover, isNull);
    expect(s.copyWith(captions: false).cover, 'c');
  });

  test('mapShots: the route for two places or more, then each place once', () {
    final got = mapShots(
      tripPictures(
        [
          pin('a', '2026-12-12T02:00:00.000Z', [ready('1'), ready('2')]),
          pin('b', '2026-12-13T02:00:00.000Z', [ready('3')]),
        ],
        trip,
        now,
      ),
    );
    expect([for (final s in got) s.key], ['route', 'a', 'b']);
    expect(got.first.points, hasLength(2));
    expect(got[1].label, '12/12/2026'); // no name: the date
    final one = mapShots(
      tripPictures(
        [
          pin('a', '2026-12-12T02:00:00.000Z', [ready('1')]),
        ],
        trip,
        now,
      ),
    );
    expect([for (final s in one) s.key], ['a']);
  });

  test('mapShots: at most maxPlaceMaps places', () {
    final pins = [
      for (var i = 0; i < maxPlaceMaps + 3; i++)
        pin(
          'p$i',
          '2026-12-12T02:${(i * 2).toString().padLeft(2, '0')}:00.000Z',
          [ready('m$i')],
        ),
    ];
    final got = mapShots(tripPictures(pins, trip, now));
    expect(got.where((s) => s.key != 'route'), hasLength(maxPlaceMaps));
  });
}
