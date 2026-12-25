import 'package:dio/dio.dart';
import 'package:findme/core/perf/api_timing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../helpers/sentry_fake.dart';

void main() {
  late FakeSentry sentry;
  late DateTime now;
  late bool front;
  late Dio dio;

  /// What the server does with the next call: its status (null: no answer), after [takes].
  int? status = 200;
  var takes = Duration.zero;

  setUp(() async {
    sentry = await FakeSentry.start();
    now = DateTime.now();
    front = true;
    status = 200;
    takes = const Duration(milliseconds: 120);
    dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..interceptors.addAll([
        ApiTiming(now: () => now, inFront: () => front),
        InterceptorsWrapper(
          onRequest: (o, h) {
            now = now.add(takes);
            final code = status;
            if (code == null) {
              h.reject(
                DioException.connectionError(requestOptions: o, reason: 'x'),
                true,
              );
            } else {
              h.resolve(Response(requestOptions: o, statusCode: code), true);
            }
          },
        ),
      ]);
  });

  Future<void> call([String path = '/friends/Ab3dEfGh_jKlMn0pQrS9']) async {
    try {
      await dio.get<void>(
        'https://findme.example.com/api$path',
        queryParameters: {'from': '2026-12-25', 'near': '10.762622'},
        options: Options(headers: {'Authorization': 'Bearer secret-token'}),
      );
    } on DioException {
      // no answer
    }
  }

  test('a quick good call between screens is not sent', () async {
    await call();
    expect(await sentry.spans(), isEmpty);
  });

  test(
    'a slow call is sent: method, masked path, status, nothing else',
    () async {
      takes = const Duration(milliseconds: 1500);
      await call();
      final s = (await sentry.spans()).single;
      expect(s.name, 'GET /api/friends/•');
      expect(s.status, 'ok');
      expect(s.data['sentry.op'], 'http.client');
      expect(s.data['http.response.status_code'], 200);
      expect(s.data['findme.slow_call'], true);
      for (final secret in [
        'Ab3dEfGh_jKlMn0pQrS9',
        '10.762622',
        '2026-12-25',
        'secret-token',
        'findme.example.com',
      ]) {
        expect(sentry.sent, isNot(contains(secret)), reason: secret);
      }
    },
  );

  test('failed calls are sent, no answer too', () async {
    status = 503;
    await call('/trips');
    status = null;
    await call('/trips');
    final all = await sentry.spans();
    expect(all.map((s) => s.name), ['GET /api/trips', 'GET /api/trips']);
    expect(all.map((s) => s.status), ['error', 'error']);
    expect(all.map((s) => s.data['error.type']), ['503', 'connectionError']);
  });

  test('in the background only the server going wrong is sent', () async {
    front = false;
    takes = const Duration(seconds: 3);
    await call();
    status = null;
    await call();
    status = 401;
    await call();
    expect(await sentry.spans(), isEmpty);
    status = 500;
    await call('/ingest');
    expect((await sentry.spans()).single.name, 'GET /api/ingest');
  });

  test('a call that was asked for in front and answered after the phone slept is not slow', () async {
    dio.interceptors.insert(
      1,
      InterceptorsWrapper(
        onRequest: (o, h) {
          front = false;
          h.next(o);
        },
      ),
    );
    takes = const Duration(hours: 1);
    await call();
    expect(await sentry.spans(), isEmpty);
  });

  test('every call while a screen opens is a part of that opening', () async {
    // What SentryNavigatorObserver starts for a named route.
    // ignore: invalid_use_of_internal_member
    final opening = Sentry.currentHub.startIdleSpan('Friends');
    await call('/friends');
    opening.end();
    final all = await sentry.spans();
    expect(all.map((s) => s.name), ['GET /api/friends', 'Friends']);
    expect(all.first.alone, isFalse);
  });

  test('a cancelled call is no failure', () async {
    final stop = CancelToken();
    dio.interceptors.insert(
      1,
      InterceptorsWrapper(
        onRequest: (o, h) {
          stop.cancel();
          h.reject(
            DioException.requestCancelled(requestOptions: o, reason: 'x'),
            true,
          );
        },
      ),
    );
    await call();
    expect(await sentry.spans(), isEmpty);
  });
}
