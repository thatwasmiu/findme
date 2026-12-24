import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SecureTrackerStore s;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    s = SecureTrackerStore();
  });

  test('review: a phone mid-trip from before the switches (the trip started recording): both off', () async {
    SharedPreferences.setMockInitialValues({
      'findme.tracking': true,
      'findme.tripStartedTracking': true,
    });
    expect(await s.live(), isFalse);
    expect(await s.record(), isFalse);
    await s.forget();
    final p = await SharedPreferences.getInstance();
    expect(p.containsKey('findme.tripStartedTracking'), isFalse);
  });

  test('saveToken trims spaces and newlines', () async {
    await s.saveToken('  ab12\n', 'sub-1');
    expect((await s.token())!.token, 'ab12');
  });

  test('empty token refused', () async {
    expect(() => s.saveToken(' \n ', 'sub-1'), throwsArgumentError);
    expect(await s.token(), isNull);
  });

  test('token round-trip with sub', () async {
    await s.saveToken('ab12', 'sub-1');
    expect(await s.token(), (token: 'ab12', sub: 'sub-1'));
  });

  test('enabled defaults false and is a plain prefs bool', () async {
    expect(await s.enabled(), isFalse);
    await s.setEnabled(on: true);
    expect(await s.enabled(), isTrue);
    // Android's boot receiver reads this key natively.
    expect(
      (await SharedPreferences.getInstance()).getBool('findme.tracking'),
      isTrue,
    );
  });

  test('forget clears token and flag', () async {
    await s.saveToken('ab12', 'sub-1');
    await s.setEnabled(on: true);
    await s.forget();
    expect(await s.token(), isNull);
    expect(await s.enabled(), isFalse);
  });

  test(
    "owner: the token's account, else the one that switched it on",
    () async {
      expect(await s.owner(), isNull);
      await s.setOwner('sub-9');
      expect(await s.owner(), 'sub-9');
      await s.saveToken('t', 'sub-1');
      expect(await s.owner(), 'sub-1');
      await s.forget();
      expect(await s.owner(), isNull);
    },
  );

  test(
    'indicator: off by default, kept across forget (a phone setting)',
    () async {
      expect(await s.indicator(), isFalse);
      await s.setIndicator(on: true);
      await s.forget();
      expect(await s.indicator(), isTrue);
    },
  );

  test('a token that cannot be read is not "no token"', () async {
    final locked = _LockedStorage();
    expect(
      () => SecureTrackerStore(locked).token(),
      throwsA(isA<StorageUnreadable>()),
    );
  });

  test(
    'trip fields round-trip under native keys; forget keeps the preset',
    () async {
      expect(await s.tripId(), isNull);
      expect(await s.live(), isNull);
      expect(await s.record(), isNull);
      expect(await s.lastLinks(), isEmpty);
      expect(await s.tripUntil(), isNull);
      expect(await s.lastPreset(), TripPreset.h1);
      expect(await s.tripPending(), isNull);
      final at = DateTime.utc(2026, 11, 13, 11);
      await s.setTripId('t1');
      await s.setLive(on: true);
      await s.setRecord(on: false);
      await s.setLastLinks(['l1']);
      await s.setTripUntil(at);
      await s.setLastPreset(TripPreset.m15);
      await s.setTripPending('end');
      await s.setTripMeter('{}');
      expect(await s.tripId(), 't1');
      expect(await s.live(), isTrue);
      expect(await s.record(), isFalse);
      expect(await s.tripUntil(), at);
      expect(await s.tripPending(), 'end');
      expect(await s.tripMeter(), '{}');
      final p = await SharedPreferences.getInstance();
      expect(p.getInt('findme.tripUntil'), at.millisecondsSinceEpoch);
      expect(p.getString('findme.tripId'), 't1');
      await s.forget();
      expect(await s.tripId(), isNull);
      expect(await s.live(), isNull); // forget clears the switches
      expect(await s.lastLinks(), ['l1']); // a phone setting, like the preset
      expect(await s.tripUntil(), isNull);
      expect(await s.tripPending(), isNull);
      expect(await s.tripMeter(), isNull);
      expect(await s.lastPreset(), TripPreset.m15);
    },
  );
}

/// The Keychain while the iPhone is locked: every read fails.
class _LockedStorage extends Mock implements FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(code: '-25308', message: 'locked');
}
