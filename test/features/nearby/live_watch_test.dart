import 'package:fake_async/fake_async.dart';
import 'package:findme/features/tracker/data/live_sender.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/tracker_fakes.dart';

/// The broker that also takes subscriptions.
class FakeWatchLink extends FakeLink implements WatchLink {
  final subs = <String>{};
  final log = <String>[];
  @override
  void Function(String topic, String payload)? onMessage;
  @override
  void subscribe(String topic) {
    if (!up) throw StateError('not connected');
    subs.add(topic);
    log.add('+$topic');
  }

  @override
  void unsubscribe(String topic) {
    subs.remove(topic);
    log.add('-$topic');
  }

  @override
  void disconnect() {
    subs.clear();
    super.disconnect();
  }

  @override
  void drop() {
    subs.clear();
    super.drop();
  }
}

class FakeWatch implements FriendWatch {
  FakeWatch(this.ids);
  @override
  Set<String> ids;
  void Function()? changed;
  final fixes = <Fix>[];
  final messages = <(String, String)>[];
  @override
  void listen(void Function()? f) => changed = f;
  @override
  void ownFix(Fix f) => fixes.add(f);
  @override
  void friendMessage(String id, String payload) => messages.add((id, payload));
}

void main() {
  late FakeWatchLink link;
  late FakeWatch watch;
  late LiveSender live;
  const token = (token: 'tok', sub: 'me');

  void make(FakeAsync a) {
    final start = DateTime.utc(2026, 12, 23, 8);
    live = LiveSender(
      link,
      () async => token,
      (_) async => 'pass',
      now: () => start.add(a.elapsed),
      watch: watch,
    );
  }

  setUp(() {
    link = FakeWatchLink();
    watch = FakeWatch({'b', 'c', 'me'});
  });

  test(
    'after connecting, reads the watched friends (never your own topic)',
    () {
      fakeAsync((a) {
        make(a);
        live.start();
        a.flushMicrotasks();
        expect(link.subs, {'live/b', 'live/c'});
      });
    },
  );

  test(
    'a change while connected subscribes and unsubscribes only the difference',
    () {
      fakeAsync((a) {
        make(a);
        live.start();
        a.flushMicrotasks();
        link.log.clear();
        watch.ids = {'c', 'd'};
        watch.changed!();
        expect(link.log..sort(), ['+live/d', '-live/b']);
      });
    },
  );

  test('a reconnect subscribes again; messages reach the watch only for watched topics', () {
    fakeAsync((a) {
      make(a);
      live.start();
      a.flushMicrotasks();
      link.drop();
      a.elapse(const Duration(seconds: 3));
      expect(link.subs, {'live/b', 'live/c'});
      link.onMessage!('live/b', '{"lat":1}');
      link.onMessage!('live/x', '{"lat":1}');
      link.onMessage!('live/me', '{"lat":1}');
      expect(watch.messages, [('b', '{"lat":1}')]);
    });
  });

  test(
    'every fix of yours reaches the watch while live runs, not after stop',
    () {
      fakeAsync((a) {
        make(a);
        live.start();
        a.flushMicrotasks();
        final f = Fix(
          at: DateTime.utc(2026, 12, 23, 8),
          lat: 10.77,
          lon: 106.7,
          acc: 5,
        );
        live
          ..onFix(f)
          ..onFix(f); // the same spot again: not published, still your position
        expect(watch.fixes, hasLength(2));
        unawaitedStop(live);
        a.flushMicrotasks();
        live.onFix(f);
        expect(watch.fixes, hasLength(2));
      });
    },
  );

  test('no watch: works as before, nothing subscribed', () {
    fakeAsync((a) {
      live = LiveSender(link, () async => token, (_) async => 'pass');
      live.start();
      a.flushMicrotasks();
      expect(link.subs, isEmpty);
    });
  });
}

void unawaitedStop(LiveSender l) => l.stop().ignore();
