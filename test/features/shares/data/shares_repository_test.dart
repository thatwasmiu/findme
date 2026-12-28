import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_adapter.dart';

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);
final shareJson = <String, Object?>{
  'id': 'a' * 22,
  'label': 'Mẹ',
  'createdAt': '2026-10-27T00:00:00.000Z',
  'expiresAt': '2026-10-28T00:00:00.000Z',
  'trips': <String>[],
};

void main() {
  late FakeAdapter adapter;
  SharesRepository repo() =>
      SharesRepository(ApiClient(cfg, () async => 't', dio: fakeDio(adapter)));

  test('create posts JSON and returns the share', () async {
    adapter = FakeAdapter((_) => (status: 201, body: shareJson));
    final s = await repo().create(
      label: 'Mẹ',
      expiresAt: '2026-10-28T00:00:00.000Z',
    );
    expect(s, Share.fromJson(shareJson));
    expect(adapter.calls, ['POST https://api.test/shares']);
    expect(sentBody(adapter.requests.single), {
      'label': 'Mẹ',
      'expiresAt': '2026-10-28T00:00:00.000Z',
    });
  });

  test('create with trips sends them', () async {
    adapter = FakeAdapter((_) => (status: 201, body: shareJson));
    await repo().create(label: 'a', expiresAt: 'x', trips: ['t1']);
    expect(sentBody(adapter.requests.single), {
      'label': 'a',
      'expiresAt': 'x',
      'trips': ['t1'],
    });
  });

  test('400 -> ShareInvalid(field); 401 -> AuthExpired', () async {
    adapter = FakeAdapter((_) => (status: 400, body: {'error': 'label'}));
    await expectLater(
      repo().create(label: '', expiresAt: 'x'),
      throwsA(isA<ShareInvalid>().having((e) => e.field, 'field', 'label')),
    );
    adapter = FakeAdapter((_) => (status: 400, body: null));
    await expectLater(
      repo().edit('a', expiresAt: 'x'),
      throwsA(isA<ShareInvalid>().having((e) => e.field, 'field', 'body')),
    );
    adapter = FakeAdapter((_) => (status: 401, body: null));
    await expectLater(repo().list(), throwsA(isA<AuthExpired>()));
  });

  test('409 limit (plan link limit) -> ShareInvalid(limit)', () async {
    adapter = FakeAdapter((_) => (status: 409, body: {'error': 'limit'}));
    await expectLater(
      repo().create(label: 'a', expiresAt: 'x'),
      throwsA(isA<ShareInvalid>().having((e) => e.field, 'field', 'limit')),
    );
  });

  test('list returns the shares', () async {
    adapter = FakeAdapter(
      (_) => (
        status: 200,
        body: {
          'shares': [shareJson],
        },
      ),
    );
    expect(await repo().list(), [Share.fromJson(shareJson)]);
    expect(adapter.calls, ['GET https://api.test/shares']);
  });

  test('edit PATCHes only what changes, id URL-encoded', () async {
    adapter = FakeAdapter((_) => (status: 200, body: shareJson));
    await repo().edit('a b', pins: true);
    expect(adapter.calls, ['PATCH https://api.test/shares/a%20b']);
    expect(sentBody(adapter.requests.single), {'pins': true});
  });

  test(
    'the PIN and locked are read back; a link without them has none',
    () async {
      adapter = FakeAdapter(
        (_) => (
          status: 200,
          body: {...shareJson, 'pin': '042917', 'locked': true},
        ),
      );
      final s = await repo().create(label: 'Mẹ', expiresAt: 'x');
      expect((s.pin, s.locked), ('042917', true));
      expect(
        (sentBody(adapter.requests.single)! as Map).containsKey('pin'),
        isFalse,
      ); // the server makes it
      adapter = FakeAdapter((_) => (status: 200, body: shareJson));
      final none = await repo().create(label: 'Mẹ', expiresAt: 'x');
      expect((none.pin, none.locked), ('', false));
      expect(none.lastEnd, DateTime.utc(2026, 10, 28));
    },
  );

  test('the bag: sent only when on, read back from the link', () async {
    adapter = FakeAdapter(
      (_) => (status: 200, body: {...shareJson, 'bag': true}),
    );
    final s = await repo().create(label: 'Mẹ', expiresAt: 'x', bag: true);
    expect(s.bag, isTrue);
    expect((sentBody(adapter.requests.single)! as Map)['bag'], true);
    adapter = FakeAdapter((_) => (status: 200, body: shareJson));
    expect((await repo().create(label: 'Mẹ', expiresAt: 'x')).bag, isFalse);
    expect(
      (sentBody(adapter.requests.single)! as Map).containsKey('bag'),
      isFalse,
    );
    await repo().edit('a', bag: false);
    expect(sentBody(adapter.requests.last), {'bag': false});
  });

  test('"Gọi được cho tôi" (calls): off unless asked for, editable', () async {
    adapter = FakeAdapter(
      (_) => (status: 200, body: {...shareJson, 'calls': true}),
    );
    final s = await repo().create(label: 'Mẹ', expiresAt: 'x', calls: true);
    expect(s.calls, isTrue);
    expect((sentBody(adapter.requests.single)! as Map)['calls'], true);
    await repo().edit('a', calls: false);
    expect(sentBody(adapter.requests.last), {'calls': false});
    adapter = FakeAdapter((_) => (status: 200, body: shareJson));
    expect((await repo().create(label: 'Mẹ', expiresAt: 'x')).calls, isFalse);
    expect(
      (sentBody(adapter.requests.single)! as Map).containsKey('calls'),
      isFalse,
    );
  });

  test(
    '"Nhận lời nhắn" (notes): sent only when on, read back, editable',
    () async {
      adapter = FakeAdapter(
        (_) => (status: 200, body: {...shareJson, 'notes': true}),
      );
      final s = await repo().create(label: 'Mẹ', expiresAt: 'x', notes: true);
      expect(s.notes, isTrue);
      expect((sentBody(adapter.requests.single)! as Map)['notes'], true);
      adapter = FakeAdapter((_) => (status: 200, body: shareJson));
      expect((await repo().create(label: 'Mẹ', expiresAt: 'x')).notes, isFalse);
      expect(
        (sentBody(adapter.requests.single)! as Map).containsKey('notes'),
        isFalse,
      );
      await repo().edit('a', notes: false);
      expect(sentBody(adapter.requests.last), {'notes': false});
    },
  );

  test(
    '"Ảnh chia sẻ" (pins): sent only when on, read back from the link',
    () async {
      adapter = FakeAdapter(
        (_) => (status: 200, body: {...shareJson, 'pins': true}),
      );
      final s = await repo().create(label: 'Mẹ', expiresAt: 'x', pins: true);
      expect(s.pins, isTrue);
      expect((sentBody(adapter.requests.single)! as Map)['pins'], true);
      adapter = FakeAdapter((_) => (status: 200, body: shareJson));
      expect((await repo().create(label: 'Mẹ', expiresAt: 'x')).pins, isFalse);
      expect(
        (sentBody(adapter.requests.single)! as Map).containsKey('pins'),
        isFalse,
      );
      await repo().edit('a', pins: false);
      expect(sentBody(adapter.requests.last), {'pins': false});
    },
  );

  test('revoke sends DELETE', () async {
    adapter = FakeAdapter((_) => (status: 204, body: null));
    await repo().revoke('abc_-');
    expect(adapter.calls, ['DELETE https://api.test/shares/abc_-']);
  });
}
