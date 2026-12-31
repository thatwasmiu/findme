import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/domain/motion_sense.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('findme/sense');
  const ask = MethodChannel('findme/sense.ask');
  final calls = <String>[];

  void answer(Object? Function(String method) f) {
    for (final c in [ch, ask]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(c, (call) async {
        calls.add(call.method);
        return f(call.method);
      });
    }
  }

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  DateTime ms(int n) => DateTime.fromMillisecondsSinceEpoch(n, isUtc: true);

  test('reads what MotionSense.kt sends', () async {
    answer(
      (_) => {
        'activity': 'ride',
        'activitySince': 1000,
        'lastStep': 2000,
        'airAt': [3000, 8000],
        'air': [1009.5, 1008.0],
      },
    );
    final got = await const SenseChannel().read();
    expect(got.activity, Activity.ride);
    expect(got.activitySince, ms(1000));
    expect(got.lastStep, ms(2000));
    expect(got.air, [(ms(3000), 1009.5), (ms(8000), 1008.0)]);
  });

  test('nothing heard yet, or an error: nothing known', () async {
    answer(
      (_) => {
        'activity': null,
        'activitySince': null,
        'lastStep': null,
        'airAt': <int>[],
        'air': <double>[],
      },
    );
    final got = await const SenseChannel().read();
    expect([got.activity, got.lastStep, got.air], [null, null, isEmpty]);
    answer((_) => throw PlatformException(code: 'x'));
    expect((await const SenseChannel().read()).activity, isNull);
    expect(await const SenseChannel().ask(), isFalse);
    expect((await const SenseChannel().parts()).allowed, isFalse);
  });

  test('what the phone has, and the permission', () async {
    answer(
      (m) => m == 'ask' ? true : {'allowed': true, 'steps': true, 'air': false},
    );
    expect(await const SenseChannel().ask(), isTrue);
    expect(await const SenseChannel().parts(), (
      allowed: true,
      steps: true,
      air: false,
    ));
  });

  test('iPhone: never calls', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    answer((_) => true);
    const s = SenseChannel();
    await s.start();
    await s.read();
    await s.stop();
    expect(await s.ask(), isFalse);
    expect((await s.parts()).air, isFalse);
    expect(calls, isEmpty);
  });
}
