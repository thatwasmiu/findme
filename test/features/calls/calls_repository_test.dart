import 'package:findme/core/network/api_client.dart';
import 'package:findme/features/calls/data/calls_repository.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/fakes.dart';

void main() {
  late FakeAdapter adapter;
  CallsRepository repo() => CallsRepository(
    ApiClient(testConfig, () async => 't', dio: fakeDio(adapter)),
  );

  Future<CallEnd> why(Future<Object?> f) async {
    try {
      await f;
    } on CallProblem catch (e) {
      return e.why;
    }
    fail('no problem');
  }

  test('ringing a friend', () async {
    adapter = FakeAdapter(
      (_) =>
          (status: 201, body: {'id': 'c', 'pass': 'p', 'exp': 1, 'ring': 45}),
    );
    final r = await repo().ringFriend('a/b');
    expect((r.id, r.pass, r.ring.inSeconds), ('c', 'p', 45));
    expect(adapter.requests.single.path, endsWith('/friends/a%2Fb/call'));
  });

  test("the server's answers in the app's words", () async {
    for (final (status, end) in [
      (404, CallEnd.off),
      (409, CallEnd.noPhone),
      (429, CallEnd.slow),
      (500, CallEnd.off),
    ]) {
      adapter = FakeAdapter((_) => (status: status, body: {'error': 'x'}));
      expect(await why(repo().ringFriend('b')), end);
    }
    adapter = FakeAdapter((_) => (status: 404, body: {'error': 'not found'}));
    expect(await why(repo().join('t')), CallEnd.gone);
    adapter = FakeAdapter((_) => (status: 200, body: {'id': 'c'}));
    expect(await why(repo().join('t')), CallEnd.off);
  });

  test('joining: who it is, and what the caller gets', () async {
    Map<String, Object?> answer(Map<String, Object?> from, {bool? relay}) => {
      'id': 'c',
      'from': from,
      'relay': ?relay,
      'exp': 9,
      'pass': 'b',
      'ice': [
        {
          'urls': ['turn:t:3478'],
          'username': 'u',
          'credential': 'c',
        },
      ],
      'peer': {'pass': 'a', 'exp': 9, 'ice': <Object>[]},
    };
    adapter = FakeAdapter(
      (_) => (
        status: 200,
        body: answer({
          'kind': 'friend',
          'id': 'f',
          'name': 'Bình',
          'avatar': 'm',
        }, relay: false),
      ),
    );
    final f = await repo().join('ticket');
    expect(sentBody(adapter.requests.single), {'ticket': 'ticket'});
    expect((f.from.id, f.from.name, f.from.avatar), ('f', 'Bình', 'm'));
    expect((f.relayOnly, f.pass, f.peerPass), (false, 'b', 'a'));
    expect(f.ice.single.urls, ['turn:t:3478']);
    adapter = FakeAdapter(
      (_) => (
        status: 200,
        body: answer({'kind': 'link', 'link': 'L', 'label': 'Bà'}),
      ),
    );
    final l = await repo().join('ticket');
    expect((l.from.link, l.from.byLink, l.from.name), ('L', true, null));
    expect(l.relayOnly, isTrue); // unless the server says otherwise
  });
}
