import 'package:findme/core/crash/crash_reports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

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
}
