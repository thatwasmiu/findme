import 'package:findme/core/crash/crash_reports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../helpers/sentry_fake.dart';

void main() {
  test('scrub takes out what identifies a person or a place', () {
    const msg =
        'DioException GET https://findme.example.com/api/public/Ab3dEfGh_jKlMn0pQrS9?t=xyz '
        'at 10.762622,106.660172 for an@example.com code 7KQ2MZ9P Bearer eyJhbGciOi.abc';
    final out = scrub(msg);
    for (final secret in [
      'Ab3dEfGh_jKlMn0pQrS9',
      't=xyz',
      '10.762622',
      '106.660172',
      'an@example.com',
      '7KQ2MZ9P',
      'eyJhbGciOi',
    ]) {
      expect(out, isNot(contains(secret)), reason: secret);
    }
    expect(out, contains('https://findme.example.com/api/public/'));
  });

  test('scrub keeps ordinary error text', () {
    const msg =
        "type 'Null' is not a subtype of type 'String?' in _InheritedProviderScopeElement, line 42";
    expect(scrub(msg), msg);
  });

  test('scrubEvent drops user, request and breadcrumb data', () {
    final e = SentryEvent(
      user: SentryUser(id: 'u1', email: 'an@example.com'),
      request: SentryRequest(url: 'https://x.test/?t=1'),
      message: SentryMessage('at 10.762622,106.660172'),
      exceptions: [SentryException(type: 'X', value: 'code 7KQ2MZ9P')],
      breadcrumbs: [
        Breadcrumb(message: 'an@example.com', data: {'lat': 10.7626}),
      ],
    );
    e.contexts['flutter_error_details'] = {'information': 'pin at 10.762622'};
    final s = scrubEvent(e);
    expect(s.user, isNull);
    expect(s.request, isNull);
    expect(s.message!.formatted, isNot(contains('10.762622')));
    expect(s.exceptions!.single.value, 'code <code>');
    expect(s.breadcrumbs!.single.message, '<email>');
    expect(s.breadcrumbs!.single.data, isNull);
    expect(
      (s.contexts['flutter_error_details'] as Map)['information'],
      'pin at <num>',
    );
  });

  test(
    'a span leaves with its name scrubbed and only known attributes',
    () async {
      final sentry = await FakeSentry.start();
      Sentry.startSpanSync<void>(
        'open Ab3dEfGh_jKlMn0pQrS9',
        (_) {},
        attributes: {
          'url.full': SentryAttribute.string('https://x.test/?t=1'),
          'user.id': SentryAttribute.string('u-1'),
          'device.name': SentryAttribute.string("Lan's phone"),
          'culture.timezone': SentryAttribute.string('Asia/Ho_Chi_Minh'),
          'route.arguments': SentryAttribute.string('7KQ2MZ9P'),
          'findme.note': SentryAttribute.string('at 10.762622,106.660172'),
          'frames.slow': SentryAttribute.int(3),
        },
      );
      final s = (await sentry.spans()).single;
      expect(s.name, 'open <id>');
      expect(s.data['findme.note'], 'at <num>,<num>');
      expect(s.data['frames.slow'], 3);
      expect(s.data['sentry.release'], startsWith('findme@'));
      expect(s.data['sentry.segment.id'], matches(RegExp(r'^[0-9a-f]{16}$')));
      for (final secret in [
        'Ab3dEfGh',
        'x.test',
        'u-1',
        'Lan',
        'Ho_Chi_Minh',
        '7KQ2MZ9P',
        '10.762622',
      ]) {
        expect(sentry.sent, isNot(contains(secret)), reason: secret);
      }
    },
  );

  test('labels go on events and spans', () async {
    final sentry = await FakeSentry.start();
    setLabel('map_style', 'imported');
    Sentry.startSpanSync<void>('Map', (_) {});
    await Sentry.captureMessage('x');
    expect((await sentry.spans()).single.data['findme.map_style'], 'imported');
    final e = (await sentry.events()).single;
    expect(e['tags'], containsPair('map_style', 'imported'));
  });

  test('only the entry with a screen times anything', () {
    final o = SentryFlutterOptions();
    sentryOptions(o, screen: false);
    expect(o.isTracingEnabled(), isFalse);
    sentryOptions(o, screen: true);
    expect(o.isTracingEnabled(), isTrue);
  });
}
