import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/update/data/play_updates.dart';
import 'package:findme/features/update/data/update_store.dart';
import 'package:findme/features/update/presentation/update_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';

void main() {
  late DateTime now;
  late FakePlayUpdates play;
  late MemoryUpdateStore store;

  ProviderContainer make() {
    final c = ProviderContainer(
      overrides: [
        nowProvider.overrideWithValue(() => now),
        playUpdatesProvider.overrideWithValue(play),
        updateStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    now = DateTime(2026, 12, 24, 9);
    play = FakePlayUpdates();
    store = MemoryUpdateStore();
  });

  test('no update: nothing opens', () async {
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(play.checks, 1);
    expect(play.flexibles + play.immediates, 0);
    expect(c.read(updateControllerProvider), UpdateState.idle);
  });

  test("an update: Play's small box, then Restart once downloaded", () async {
    play.update = const PlayUpdate(versionCode: 10031, flexible: true);
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 1);
    expect(c.read(updateControllerProvider), UpdateState.ready);
    await c.read(updateControllerProvider.notifier).install();
    expect(play.installs, 1);
  });

  test('only the full-screen page allowed: that one opens', () async {
    play.update = const PlayUpdate(versionCode: 10031, immediate: true);
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(play.immediates, 1);
    expect(play.flexibles, 0);
    expect(c.read(updateControllerProvider), UpdateState.idle);
  });

  test('Play allows neither: nothing opens', () async {
    play.update = const PlayUpdate(versionCode: 10031);
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(play.flexibles + play.immediates, 0);
    expect(c.read(updateControllerProvider), UpdateState.idle);
  });

  test('downloaded earlier: straight to Restart, no box', () async {
    play.update = const PlayUpdate(
      versionCode: 10031,
      flexible: true,
      downloaded: true,
    );
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 0);
    expect(c.read(updateControllerProvider), UpdateState.ready);
  });

  test('"Not now": that build is not asked again for two days', () async {
    play
      ..update = const PlayUpdate(versionCode: 10031, flexible: true)
      ..answer = UpdateAnswer.declined;
    await make().read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 1);
    expect(store.value?.versionCode, 10031);

    // Next start, a day later: quiet.
    now = now.add(const Duration(days: 1));
    await make().read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 1);

    // A newer build asks at once.
    play.update = const PlayUpdate(versionCode: 10041, flexible: true);
    await make().read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 2);
  });

  test('"Not now" ages out after two days', () async {
    play.update = const PlayUpdate(versionCode: 10031, flexible: true);
    store.value = (versionCode: 10031, at: now);
    now = now.add(const Duration(days: 2, minutes: 1));
    await make().read(updateControllerProvider.notifier).check();
    expect(play.flexibles, 1);
  });

  test('coming back to the front asks Play at most every 6 hours', () async {
    final c = make();
    final u = c.read(updateControllerProvider.notifier);
    await u.check();
    now = now.add(const Duration(hours: 1));
    await u.check(resumed: true);
    expect(play.checks, 1);
    now = now.add(const Duration(hours: 6));
    await u.check(resumed: true);
    expect(play.checks, 2);
  });

  test('a failed download leaves nothing on screen', () async {
    play
      ..update = const PlayUpdate(versionCode: 10031, flexible: true)
      ..answer = UpdateAnswer.failed;
    final c = make();
    await c.read(updateControllerProvider.notifier).check();
    expect(c.read(updateControllerProvider), UpdateState.idle);
    expect(store.value, isNull);
  });

  testWidgets(
    'a copy that is not from Play: the real plugin reads as no update',
    (t) async {
      // flutter_test runs as Android; the plugin has no Android side here, like a phone without Play.
      // A real platform call needs real time: runAsync.
      final got = await t.runAsync(() => const InAppPlayUpdates().check());
      expect(got, isNull);
    },
  );

  test(
    'the phone keeps the declined build; a bad value reads as none',
    () async {
      SharedPreferences.setMockInitialValues({});
      final s = SharedUpdateStore();
      expect(await s.declined(), isNull);
      await s.saveDeclined(10031, now);
      expect(await s.declined(), (versionCode: 10031, at: now));
      SharedPreferences.setMockInitialValues({'findme.updateDeclined': 'oops'});
      expect(await SharedUpdateStore().declined(), isNull);
    },
  );
}
