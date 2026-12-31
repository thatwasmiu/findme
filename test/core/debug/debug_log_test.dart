import 'package:dio/dio.dart';
import 'package:findme/core/debug/debug_console.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fakes.dart';

void main() {
  test('maskUrl keeps route words, hides ids, drops query values', () {
    expect(
      maskUrl(Uri.parse('https://x.vn/api/friends/requests/abc-123/accept')),
      '/api/friends/requests/•/accept',
    );
    expect(
      maskUrl(Uri.parse('https://x.vn/api/track?from=2026&have=T&friends=f~~')),
      '/api/track?from&have&friends',
    );
    expect(
      maskUrl(Uri.parse('https://x.vn/api/shares/Zx9_secret')),
      '/api/shares/•',
    );
  });

  test(
    'showBody: indented JSON, secrets masked at any depth, long bodies cut',
    () {
      expect(showBody(null), isNull);
      expect(showBody(''), isNull);
      final b = showBody({
        'AuthenticationResult': {
          'AccessToken': 'a',
          'RefreshToken': 'r',
          'ExpiresIn': 3600,
        },
        'list': [
          {'password': 'p'},
          {'verifier': 'v', 'code': 'c', 'email': 'e'},
        ],
      })!;
      expect(b, contains('"ExpiresIn": 3600'));
      expect(b, isNot(contains('"a"')));
      expect(b, isNot(contains('"r"')));
      for (final x in ['p', 'v', 'c', 'e']) {
        expect(b, isNot(contains('"$x"')));
      }
      expect(showBody('not json'), 'not json');
      expect(showBody('x' * 50, maxChars: 10), startsWith('xxxxxxxxxx\n… (50'));
    },
  );

  test('every client gives up on a network that stopped answering', () {
    final o = appDio().options;
    expect(o.connectTimeout, const Duration(seconds: 15));
    // No sooner: CloudFront waits that long for Look Back.
    expect(o.receiveTimeout, const Duration(seconds: 60));
  });

  test('mqtt events: own list, newest first, kept to max, cleared', () {
    final log = DebugLog()
      ..mqtt('connecting')
      ..mqtt('refused or unreachable', failed: true);
    expect(log.live.map((e) => e.what), [
      'refused or unreachable',
      'connecting',
    ]);
    expect(log.live.first.failed, isTrue);
    for (var i = 0; i < DebugLog.max + 5; i++) {
      log.mqtt('e$i');
    }
    expect(log.live, hasLength(DebugLog.max));
    log.clear();
    expect(log.live, isEmpty);
  });

  test('gps fixes: accuracy, gap, distance and lateness, never a place', () {
    final t = DateTime.now().toUtc().subtract(const Duration(seconds: 40));
    final log = DebugLog()
      ..fix(t, 12.4)
      ..fix(t.add(const Duration(seconds: 30)), 140, movedM: 41.6, rough: true);
    expect(log.fixes.last.what, matches(r'^acc 12 m  late 4\d s$'));
    expect(
      log.fixes.first.what,
      matches(r'^acc 140 m  \+30 s  42 m  late 1\d s$'),
    );
    expect(log.fixes.first.rough, isTrue);
    log.clear();
    expect(log.fixes, isEmpty);
    log.fix(t, 5);
    expect(log.fixes.single.what, isNot(contains('+'))); // no gap after a clear
  });

  test('gps fixes: the measured speed, and drift kept at the last spot', () {
    final log = DebugLog()
      ..fix(DateTime.now().toUtc(), 9, movedM: 0, speed: 0.14, heldOffM: 85.4);
    expect(
      log.fixes.single.what,
      'acc 9 m  0 m  late 0 s  0.1 m/s  held, 85 m off',
    );
  });

  test('gps fixes: what the sensors said', () {
    final log = DebugLog()
      ..fix(DateTime.now().toUtc(), 9, heldOffM: 85.4, sense: 'up 12 m')
      ..fix(DateTime.now().toUtc(), 9, sense: '');
    expect(log.fixes.map((f) => f.what), [
      endsWith('late 0 s'), // newest first
      contains('held, 85 m off  up 12 m'),
    ]);
  });

  test('gps stopped: a red line between the fixes', () {
    final log = DebugLog()..gps('stopped: X, locationOff', failed: true);
    expect(log.fixes.single.what, 'GPS stopped: X, locationOff');
    expect(log.fixes.single.rough, isTrue);
  });

  test('map tile failures: one entry per burst, not one per tile', () {
    final log = DebugLog();
    for (var i = 0; i < 50; i++) {
      log.tileFailed('Connection reset by peer');
    }
    expect(log.errors.single.type, 'Map tile');
  });

  group('DebugHttpLog', () {
    late DebugLog log;
    late FakeAdapter adapter;
    late Dio dio;
    setUp(() {
      log = DebugLog();
      adapter = FakeAdapter((_) => (status: 200, body: {'ok': true}));
      dio = fakeDio(adapter)..interceptors.add(DebugHttpLog(log));
    });

    test('an API call: method, masked path, status', () async {
      await dio.get<dynamic>('https://x.vn/api/friends/abc?x=1');
      final e = log.http.single;
      expect('${e.method} ${e.what} ${e.status}', 'GET /api/friends/•?x 200');
      expect(e.failed, isFalse);
    });

    test('a streamed download still arrives, its body unread', () async {
      final res = await dio.get<ResponseBody>(
        'https://x.vn/looks/a.json',
        options: Options(responseType: ResponseType.stream),
      );
      final chunks = await res.data!.stream.toList();
      expect(String.fromCharCodes(chunks.expand((c) => c)), '{"ok":true}');
      expect(log.http.single.status, 200);
      expect(log.http.single.response, '"(not JSON)"');
    });

    test(
      "a Cognito error: the action and Cognito's code, never the body",
      () async {
        adapter
          ..contentType = 'application/x-amz-json-1.1'
          ..handler = (_) => (
            status: 400,
            body: {
              '__type': 'com.amazonaws#UserNotFoundException',
              'message': 'x',
            },
          );
        await dio.post<dynamic>(
          'https://cognito-idp.x.amazonaws.com/',
          data: '{"AuthParameters":{"PASSWORD":"secret"}}',
          options: Options(
            headers: {
              'X-Amz-Target': 'AWSCognitoIdentityProviderService.InitiateAuth',
            },
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
          ),
        );
        final e = log.http.single;
        expect(e.what, 'Cognito InitiateAuth');
        expect(e.error, 'UserNotFoundException');
        expect(e.failed, isTrue);
        expect(e.request, contains('"PASSWORD": "•••"'));
        expect(e.request, isNot(contains('secret')));
        expect(e.response, contains('UserNotFoundException'));
      },
    );

    test('Firebase: the action and the code; no key, email or token', () async {
      adapter.handler = (_) => (
        status: 400,
        body: {
          'error': {'code': 400, 'message': 'USER_DISABLED : me@x.vn'},
        },
      );
      await dio.post<dynamic>(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=K123',
        data: {'postBody': 'id_token=G123', 'email': 'me@x.vn'},
        options: Options(validateStatus: (_) => true),
      );
      final e = log.http.single;
      expect(e.what, 'Firebase signInWithIdp');
      expect(e.error, 'USER_DISABLED');
      expect((e.request, e.response), (null, null));
      expect(e.url, isNot(contains('K123')));
    });

    test(
      'no answer: status empty, the reason kept; at most 200 entries',
      () async {
        adapter.handler = (r) => throw offline(r);
        await expectLater(
          dio.get<dynamic>('https://x.vn/api/me'),
          throwsA(isA<DioException>()),
        );
        expect(log.http.single.status, isNull);
        expect(log.http.single.error, 'connectionError');
        for (var i = 0; i < 250; i++) {
          log.add(ErrorEntry('E', '$i'));
        }
        expect(log.errors, hasLength(DebugLog.max));
        expect(log.errors.first.message, '249');
      },
    );
  });

  testWidgets('the 🐞 opens the console with the calls and errors', (t) async {
    addTearDown(DebugLog.instance.clear);
    DebugLog.instance
      ..add(
        HttpEntry(
          method: 'GET',
          what: '/api/track?from',
          status: 200,
          ms: 143,
          url: 'https://x.vn/api/track?from=1',
          response: '{"points": []}',
        ),
      )
      ..add(ErrorEntry('StateError', 'Bad state: boom'))
      ..mqtt('connected')
      ..add(LagEntry('Map · 5 of 16 frames late', LagCause.phone));
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(auth: fakeAuth()),
        child: MaterialApp(
          navigatorKey: nav,
          builder: (_, child) => DebugOverlay(navigator: nav, child: child!),
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    await t.tap(find.text('🐞'));
    await t.pumpAndSettle();
    expect(find.text('HTTP (1)'), findsOneWidget);
    expect(find.text('GET /api/track?from'), findsOneWidget);
    // A tap on a call shows its URL and bodies.
    await t.tap(find.text('GET /api/track?from'));
    await t.pumpAndSettle();
    expect(find.text('https://x.vn/api/track?from=1'), findsOneWidget);
    expect(find.text('{"points": []}'), findsOneWidget);
    await t.tap(find.text('Errors (1)'));
    await t.pumpAndSettle();
    expect(find.text('Bad state: boom'), findsOneWidget);
    await t.tap(find.text('MQTT (1)'));
    await t.pumpAndSettle();
    expect(find.textContaining('connected'), findsOneWidget);
    await t.ensureVisible(find.text('Lag (1)'));
    await t.tap(find.text('Lag (1)'));
    await t.pumpAndSettle();
    expect(find.textContaining('PHONE is slow'), findsOneWidget);
    expect(find.text('Map · 5 of 16 frames late'), findsOneWidget);
    expect(find.textContaining('Phone speed now'), findsOneWidget);
    await t.tap(find.text('Env'));
    await t.pumpAndSettle();
    expect(find.text('https://api.test'), findsOneWidget);
    expect(
      find.text('(off)'),
      findsOneWidget,
    ); // no MQTT_URL in the test config
  });

  testWidgets('the console text is dark under the app theme', (t) async {
    addTearDown(DebugLog.instance.clear);
    DebugLog.instance.add(
      HttpEntry(method: 'GET', what: '/api/friends', status: 200, ms: 90),
    );
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(auth: fakeAuth()),
        child: MaterialApp(
          navigatorKey: nav,
          theme: buildTheme(),
          builder: (_, child) => DebugOverlay(navigator: nav, child: child!),
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    await t.tap(find.text('🐞'));
    await t.pumpAndSettle();
    final line = t.widget<RichText>(
      find
          .descendant(
            of: find.text('GET /api/friends'),
            matching: find.byType(RichText),
          )
          .first,
    );
    // Dark words on the white sheet (they were light on light).
    expect(line.text.style!.color!.computeLuminance(), lessThan(0.2));
  });

  testWidgets(
    'a second tap on the 🐞 closes the console instead of opening another',
    (t) async {
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        ProviderScope(
          overrides: baseOverrides(auth: fakeAuth()),
          child: MaterialApp(
            navigatorKey: nav,
            builder: (_, child) => DebugOverlay(navigator: nav, child: child!),
            home: const Scaffold(body: SizedBox()),
          ),
        ),
      );
      await t.tap(find.text('🐞'));
      await t.pumpAndSettle();
      expect(find.byType(DebugSheet), findsOneWidget);
      await t.tap(find.text('🐞'));
      await t.pumpAndSettle();
      expect(find.byType(DebugSheet), findsNothing);
      await t.tap(find.text('🐞'));
      await t.pumpAndSettle();
      expect(find.byType(DebugSheet), findsOneWidget);
    },
  );

  testWidgets(
    'an entry added during a build does not mark the 🐞 badge dirty mid-build',
    (t) async {
      final log = DebugLog();
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              ListenableBuilder(
                listenable: log,
                builder: (_, _) => Text('${log.errors.length}'),
              ),
              Builder(
                builder: (_) {
                  log.add(ErrorEntry('FlutterError', 'from a build'));
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
      );
      expect(t.takeException(), isNull);
      await t.pump();
      expect(find.text('1'), findsOneWidget);
    },
  );

  test(
    'an error from a listener is kept, not fed back into another notify',
    () async {
      final log = DebugLog();
      var calls = 0;
      log.addListener(() {
        calls++;
        log.add(
          ErrorEntry('FlutterError', 'listener failed'),
        ); // what hookErrors does with a listener's error
      });
      log.add(ErrorEntry('X', 'first'));
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      expect(log.errors, hasLength(2));
    },
  );

  test('showBody masks coordinates and maskUrl keeps /ingest', () {
    final shown = showBody({
      'locations': [
        {
          'geometry': {
            'coordinates': [106.7, 10.77],
          },
        },
      ],
    })!;
    expect(shown, contains('•••'));
    expect(shown, isNot(contains('106.7')));
    expect(maskUrl(Uri.parse('https://x.vn/api/ingest')), '/api/ingest');
  });
}
