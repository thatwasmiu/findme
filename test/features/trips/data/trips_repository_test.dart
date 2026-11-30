import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);
final tripJson = <String, Object?>{
  'id': 't1',
  'name': 'Đi chợ',
  'from': '2026-11-30T05:00:00.000Z',
  'until': '2026-11-30T06:00:00.000Z',
  'running': true,
};

void main() {
  late FakeAdapter adapter;
  TripsRepository repo() =>
      TripsRepository(ApiClient(cfg, () async => 't', dio: fakeDio(adapter)));

  test('start posts name, preset and links; reads the trip back', () async {
    adapter = FakeAdapter((_) => (status: 201, body: tripJson));
    final t = await repo().start(TripPreset.h1, name: 'Đi chợ', links: ['l1']);
    expect(
      [t.id, t.running, t.until],
      ['t1', true, DateTime.utc(2026, 11, 30, 6)],
    );
    expect(sentBody(adapter.requests.last), {
      'name': 'Đi chợ',
      'start': '1h',
      'links': ['l1'],
    });
  });

  test('409 running / 400 window -> TripError with the reason', () async {
    adapter = FakeAdapter((_) => (status: 409, body: {'error': 'running'}));
    await expectLater(
      repo().start(TripPreset.h1, name: 'x'),
      throwsA(isA<TripError>().having((e) => e.code, 'code', 'running')),
    );
    adapter = FakeAdapter((_) => (status: 400, body: {'error': 'window'}));
    await expectLater(
      repo().fromHistory('x', DateTime.utc(2026), DateTime.utc(2027)),
      throwsA(isA<TripError>().having((e) => e.code, 'code', 'window')),
    );
  });

  test('list, end (PATCH), delete', () async {
    adapter = FakeAdapter(
      (_) => (
        status: 200,
        body: {
          'trips': [tripJson],
        },
      ),
    );
    expect((await repo().list()).single.name, 'Đi chợ');
    adapter = FakeAdapter(
      (_) => (status: 200, body: {...tripJson, 'running': false}),
    );
    await repo().end('t1');
    expect(adapter.calls.last, 'PATCH https://api.test/trips/t1');
    expect(sentBody(adapter.requests.last), {'end': true});
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().delete('t1');
    expect(adapter.calls.last, 'DELETE https://api.test/trips/t1');
  });

  test('autoName: "Chuyến đi dd/MM HH:mm" (same as the web)', () {
    expect(autoName(DateTime(2026, 11, 30, 14, 5)), 'Chuyến đi 30/11 14:05');
  });
}
