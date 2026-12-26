import 'dart:async';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/furr_spot.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

final start = DateTime.utc(2026, 12, 16, 11);

/// Your last saved point, at Mai Dịch.
const saved = Track(
  last: LastPoint(lon: 105.77, lat: 21.04, ts: '2026-12-15T12:00:00Z'),
);

/// A good reading (10 m) at Mễ Trì.
Fix here(DateTime at, {double acc = 10}) =>
    Fix(at: at, lat: 21, lon: 105.78, acc: acc);

void main() {
  late ProviderContainer c;
  late DateTime clock;
  late int reads;

  setUpAll(() => registerFallbackValue(const DateRange(from: '', to: '')));

  /// Signed in; each phone read takes the next of [answers] (the last one
  /// repeats). /track answers [saved].
  void begin(
    FakeAsync f,
    List<FutureOr<Fix?> Function()> answers, {
    Fix? held,
  }) {
    clock = start;
    reads = 0;
    final track = MockTrack();
    stubFetch(track, (_) async => saved);
    Future<Fix?> read() =>
        Future.sync(answers[min(reads++, answers.length - 1)]);
    c = ProviderContainer(
      overrides: [
        ...baseOverrides(auth: fakeAuth(), track: track, phoneRead: read),
        nowProvider.overrideWithValue(() => clock),
        heldSpotProvider.overrideWithValue(held),
      ],
    );
    c
      ..listen(furrSpotProvider, (_, _) {})
      ..read(authControllerProvider);
    f.elapse(Duration.zero);
  }

  /// [seconds] pass on the app's clock and the timers alike.
  void wait(FakeAsync f, int seconds) {
    clock = clock.add(Duration(seconds: seconds));
    f.elapse(Duration(seconds: seconds));
  }

  FurrSpot? spot() => c.read(furrSpotProvider);

  test('the phone first, else the last saved point', () {
    fakeAsync((f) {
      begin(f, [() => here(start), () => null]);
      expect(spot()?.now, isTrue);
      expect((spot()!.point.lon, spot()!.point.lat), (105.78, 21.0));
      wait(f, 20); // location switched off
      expect(spot()?.now, isFalse);
      expect((spot()!.point.lon, spot()!.point.lat), (105.77, 21.04));
      c.dispose();
    });
  });

  test('the GPS drifts: the tracker says where, the phone says when', () {
    fakeAsync((f) {
      final held = Fix(at: start, lat: 21.02, lon: 105.79, acc: 6);
      begin(f, [() => here(start.add(const Duration(seconds: 3)))], held: held);
      expect(spot()?.now, isTrue);
      expect((spot()!.point.lon, spot()!.point.lat), (105.79, 21.02));
      expect(spot()!.point.ts, contains('11:00:03'));
      c.dispose();
    });
  });

  test('a failed or rough read keeps a recent reading only', () {
    fakeAsync((f) {
      begin(f, [
        () => here(start),
        () => throw StateError('no fix'),
        () => here(start, acc: 900), // a cold cell fix
      ]);
      expect(spot()?.now, isTrue);
      wait(f, 20);
      expect(spot()?.now, isTrue, reason: 'one failed read');
      wait(f, 20);
      expect(spot()?.now, isTrue, reason: 'rough, but the reading is recent');
      wait(f, 100); // over two minutes since the last good reading
      expect(spot()?.now, isFalse);
      c.dispose();
    });
  });

  test('no reads in the background; back, an old one goes', () {
    fakeAsync((f) {
      begin(f, [() => here(start), () => Completer<Fix?>().future]);
      expect(reads, 1);
      c.read(phoneSpotProvider.notifier).paused();
      wait(f, 600);
      expect(reads, 1);
      expect(spot()?.now, isTrue, reason: 'nothing reads it while away');
      c.read(phoneSpotProvider.notifier).resumed();
      expect(spot()?.now, isFalse, reason: 'ten minutes old');
      f.elapse(Duration.zero);
      expect(reads, 2);
      c.dispose();
    });
  });
}
