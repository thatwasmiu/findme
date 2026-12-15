import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Each read takes 3 s on a fake clock; [accs] are the accuracies the phone reports, in order.
  ({
    Future<Reading> Function(Duration) read,
    DateTime Function() now,
    List<Duration> limits,
  })
  phone(List<double> accs) {
    var t = DateTime.utc(2026);
    var i = 0;
    final limits = <Duration>[];
    return (
      read: (limit) async {
        limits.add(limit);
        t = t.add(const Duration(seconds: 3));
        if (i >= accs.length) throw StateError('no fix');
        final a = accs[i++];
        return (lat: a, lon: a, acc: a);
      },
      now: () => t,
      limits: limits,
    );
  }

  test('a cold GPS: the rough network fix first, then GPS; stops once one is good enough', () async {
    final p = phone([120, 45, 12, 5]);
    final s = await bestSpot(p.read, now: p.now);
    expect(s, (
      lat: 12.0,
      lon: 12.0,
    )); // 12 m <= 20 m: no need to wait for the 5 m one
    expect(p.limits, hasLength(3));
  });

  test('never good enough: the most accurate within the window', () async {
    final p = phone([120, 60, 80, 90, 70, 65]);
    final s = await bestSpot(
      p.read,
      now: p.now,
      window: const Duration(seconds: 10),
    );
    expect(s, (lat: 60.0, lon: 60.0));
    expect(p.limits.first, const Duration(seconds: 10));
    expect(
      p.limits.last,
      const Duration(seconds: 1),
    ); // each read only gets what is left of the window
  });

  test(
    'a read that fails after a fix keeps the fix; no fix at all is an error',
    () async {
      final p = phone([120]);
      expect(await bestSpot(p.read, now: p.now), (lat: 120.0, lon: 120.0));
      final none = phone([]);
      await expectLater(bestSpot(none.read, now: none.now), throwsStateError);
    },
  );
}
