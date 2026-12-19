import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  lookBackUrl: 'https://album.test/',
);

typedef Answer = ({int status, Object? data})?;

Response<dynamic>? res(Answer a) => a == null
    ? null
    : Response(
        requestOptions: RequestOptions(),
        statusCode: a.status,
        data: a.data,
      );

final now = DateTime.utc(2026, 12, 14, 12);
final trip = TripView(
  id: 't1',
  name: 'Đà Lạt',
  from: DateTime.utc(2026, 12, 12, 1),
  until: DateTime.utc(2026, 12, 14, 9),
  running: false,
);
const Map<String, Object> album = {
  'id': 'a1',
  'tripId': 't1',
  'title': 'Đà Lạt',
  'pageCount': 5,
  'settings': {'mode': 'scrapbook'},
};

void main() {
  late MockPins pins;

  Future<Response<dynamic>?> look() =>
      pins.lookBack(any<String>(), any<String>(), any<Object?>());

  void answer(Answer a) {
    when(look).thenAnswer((_) async => res(a));
  }

  setUpAll(() {
    registerFallbackValue(const PinFile('', ''));
    registerFallbackValue(<String, String>{});
    registerFallbackValue((double _) {});
  });

  setUp(() => pins = MockPins());

  test('no Look Back address in the build: no albums and no call', () async {
    final repo = TripAlbumsRepository(testConfig, pins);
    expect(repo.enabled, isFalse);
    expect(await repo.list(), isNull);
    expect(await repo.viewer('a1'), isNull);
    verifyNever(look);
  });

  test('list: your albums; null when Look Back is away or too old', () async {
    final repo = TripAlbumsRepository(cfg, pins);
    answer((status: 200, data: [album]));
    expect((await repo.list())!.single.tripId, 't1');
    answer(null);
    expect(await repo.list(), isNull);
    answer((status: 404, data: {'error': 'not found'}));
    expect(await repo.list(), isNull);
  });

  test('list: a Look Back that never answers counts as away', () {
    fakeAsync((async) {
      final repo = TripAlbumsRepository(cfg, pins);
      final never = Completer<Response<dynamic>?>().future;
      when(look).thenAnswer((_) => never);
      List<TripAlbum>? got = [];
      var done = false;
      unawaited(
        repo.list().then((v) {
          got = v;
          done = true;
        }),
      );
      async.elapse(tripAlbumTimeout + const Duration(seconds: 1));
      expect(done, isTrue);
      expect(got, isNull);
    });
  });

  test('save: sends the trip window and the settings', () async {
    final repo = TripAlbumsRepository(cfg, pins);
    answer((status: 200, data: album));
    const s = TripAlbumSettings(
      style: AlbumStyle.manga,
      exclude: ['x'],
      cover: 'c',
      captions: false,
    );
    final a = await repo.save(trip, 'Đà Lạt', s, now);
    expect(a.id, 'a1');
    final call = verify(
      () => pins.lookBack(
        'PUT',
        '/trip-albums/by-trip/t1',
        captureAny<Object?>(),
      ),
    );
    call.called(1);
    expect(call.captured.single, {
      'title': 'Đà Lạt',
      'from': trip.from.millisecondsSinceEpoch,
      'until': trip.until!.millisecondsSinceEpoch,
      'mode': 'manga',
      'dates': tripDates(trip, now),
      'exclude': ['x'],
      'cover': 'c',
      'captions': false,
      'journey': true,
      'maps': <String, String>{},
      'routeMap': null,
    });
  });

  test('save: map pictures by place and for the route', () async {
    final repo = TripAlbumsRepository(cfg, pins);
    answer((status: 200, data: album));
    await repo.save(
      trip,
      'x',
      const TripAlbumSettings(),
      now,
      maps: {'p1': 'm1'},
      routeMap: 'r',
    );
    final call = verify(
      () => pins.lookBack('PUT', '/trip-albums/by-trip/t1', captureAny()),
    );
    final body = call.captured.single as Map<String, Object?>;
    expect(body['maps'], {'p1': 'm1'});
    expect(body['routeMap'], 'r');
  });

  test(
    'uploadMap: into your album as a map; null when it does not go',
    () async {
      final repo = TripAlbumsRepository(cfg, pins);
      answer((status: 200, data: {'album': 'alb'}));
      when(() => pins.uploadTus(any(), any(), any()))
          .thenAnswer((_) async => 'mapId');
      expect(await repo.uploadMap('/tmp/m.png'), 'mapId');
      final call = verify(
        () => pins.uploadTus(captureAny(), captureAny(), any()),
      );
      expect(call.captured[0], {'albumId': 'alb', 'role': 'map'});
      expect((call.captured[1] as PinFile).type, 'image/png');
      when(() => pins.uploadTus(any(), any(), any()))
          .thenThrow(const PinUploadFailed('x', 'quota'));
      expect(await repo.uploadMap('/tmp/m.png'), isNull);
      answer(null);
      expect(await repo.uploadMap('/tmp/m.png'), isNull);
    },
  );

  test("save: Look Back's refusals become codes the sheet explains", () async {
    final repo = TripAlbumsRepository(cfg, pins);
    Future<String> codeOf(Answer a) async {
      answer(a);
      try {
        await repo.save(trip, 'x', const TripAlbumSettings(), now);
        return 'saved';
      } on TripAlbumError catch (e) {
        return e.code;
      }
    }

    expect(await codeOf((status: 422, data: {'error': 'empty'})), 'empty');
    expect(await codeOf((status: 400, data: {'error': 'window'})), 'window');
    expect(await codeOf((status: 500, data: {'error': 'boom'})), 'other');
    expect(await codeOf(null), 'network');
  });

  test('delete: done, already gone is fine, away throws', () async {
    final repo = TripAlbumsRepository(cfg, pins);
    answer((status: 204, data: null));
    await repo.delete('a1');
    answer((status: 404, data: null));
    await repo.delete('a1');
    answer(null);
    await expectLater(repo.delete('a1'), throwsA(isA<TripAlbumError>()));
  });

  test('viewer: its page on Look Back, a fresh ticket in the #', () async {
    final repo = TripAlbumsRepository(cfg, pins);
    when(pins.ticket).thenAnswer((_) async => 'a.b+c');
    final uri = await repo.viewer('a1');
    expect(uri.toString(), 'https://album.test/fm/a1#t=a.b%2Bc&lang=vi');
    when(pins.ticket).thenAnswer((_) async => null);
    expect(await repo.viewer('a1'), isNull);
  });
}
