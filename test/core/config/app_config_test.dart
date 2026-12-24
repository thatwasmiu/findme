import 'package:findme/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

const full = {
  'API_URL': 'https://x.io/',
  'AUTHORITY':
      'https://cognito-idp.ap-southeast-1.amazonaws.com/ap-southeast-1_AbC',
  'CLIENT_ID': 'c',
  'WEB_ORIGIN': 'https://findme.test/',
};

void main() {
  test('reads all four keys; api and web drop trailing slashes', () {
    final c = AppConfig.fromMap(full);
    expect(c.api, 'https://x.io');
    expect(c.web, 'https://findme.test');
    expect(c.clientId, 'c');
    expect(c.cognitoHost, 'cognito-idp.ap-southeast-1.amazonaws.com');
  });

  test('a missing or empty key says how to fix it', () {
    for (final k in full.keys) {
      expect(
        () => AppConfig.fromMap({...full, k: ''}),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('config/example.json'),
          ),
        ),
      );
      expect(
        () => AppConfig.fromMap({...full}..remove(k)),
        throwsA(isA<StateError>()),
      );
    }
  });

  test('MAP_URL: empty = OSM, https = own map, http refused', () {
    expect(AppConfig.fromMap(full).map, isNull);
    expect(AppConfig.fromMap(const {...full, 'MAP_URL': ''}).map, isNull);
    expect(
      AppConfig.fromMap(const {...full, 'MAP_URL': 'https://maps.test/'}).map,
      'https://maps.test',
    );
    expect(
      () => AppConfig.fromMap(const {...full, 'MAP_URL': 'http://maps.test'}),
      throwsA(isA<StateError>()),
    );
  });

  test('STYLES_URL: empty = no templates button, https kept, http refused', () {
    expect(AppConfig.fromMap(full).styles, isNull);
    expect(
      AppConfig.fromMap(const {...full, 'STYLES_URL': 'https://styles.test/'})
          .styles,
      'https://styles.test',
    );
    expect(
      () => AppConfig.fromMap(const {
        ...full,
        'STYLES_URL': 'http://styles.test',
      }),
      throwsA(isA<StateError>()),
    );
  });

  test('a relative API_URL (as in the web config: /api) is refused', () {
    expect(
      () => AppConfig.fromMap(Map.of(full)..['API_URL'] = '/api'),
      throwsA(isA<StateError>()),
    );
  });

  test('MQTT_URL is optional; when set it must be ws(s)://', () {
    expect(AppConfig.fromMap(full).mqttUrl, isNull);
    expect(AppConfig.fromMap(const {...full, 'MQTT_URL': ''}).mqttUrl, isNull);
    expect(
      AppConfig.fromMap(const {...full, 'MQTT_URL': 'wss://mqtt.x.io'}).mqttUrl,
      'wss://mqtt.x.io',
    );
    expect(
      () => AppConfig.fromMap(const {...full, 'MQTT_URL': 'mqtt.x.io'}),
      throwsA(isA<StateError>()),
    );
  });

  test('LOOKBACK_URL is optional; when set it must be https://', () {
    AppConfig cfg(String v) => AppConfig.fromMap({...full, 'LOOKBACK_URL': v});
    expect(AppConfig.fromMap(full).lookBack, isNull);
    expect(cfg('').lookBack, isNull);
    expect(cfg('https://album.x.io/').lookBack, 'https://album.x.io');
    expect(() => cfg('http://album.x.io'), throwsA(isA<StateError>()));
  });

  test('social buttons: known names only, and only with Firebase', () {
    const on = {
      ...full,
      'FIREBASE_AUTH_KEY': 'K',
      'GOOGLE_IOS_CLIENT_ID': 'i',
      'SOCIAL_LOGINS': 'github, discord',
    };
    AppConfig cfg(String key, String value) =>
        AppConfig.fromMap({...on, key: value});
    final c = AppConfig.fromMap(on);
    expect(c.socialLogins, ['github', 'discord']);
    expect(c.googleIosClientId, 'i');
    final off = cfg('FIREBASE_AUTH_KEY', '');
    expect((off.socialLogins.length, off.googleIosClientId), (0, null));
    expect(() => cfg('SOCIAL_LOGINS', 'twitter'), throwsStateError);
  });

  test(
    'Firebase sign-in: on with its key; the Google id only counts with it',
    () {
      expect(AppConfig.fromMap(full).firebaseAuthKey, isNull);
      final c = AppConfig.fromMap(const {
        ...full,
        'FIREBASE_AUTH_KEY': 'K',
        'GOOGLE_CLIENT_ID': 'g',
      });
      expect((c.firebaseAuthKey, c.googleClientId), ('K', 'g'));
      expect(
        AppConfig.fromMap(const {...full, 'GOOGLE_CLIENT_ID': 'g'})
            .googleClientId,
        isNull,
      );
    },
  );
}
