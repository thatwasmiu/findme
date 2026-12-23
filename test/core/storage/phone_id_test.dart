import 'package:findme/core/storage/phone_id.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Store extends Mock implements FlutterSecureStorage;

void main() {
  late _Store store;
  String? saved;
  setUp(() {
    store = _Store();
    saved = null;
    when(() => store.read(key: 'findme.phone')).thenAnswer((_) async => saved);
    when(
      () => store.write(
        key: 'findme.phone',
        value: any(named: 'value'),
      ),
    ).thenAnswer((i) async => saved = i.namedArguments[#value] as String?);
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  void unreadable() =>
      when(() => store.read(key: 'findme.phone'))
          .thenThrow(PlatformException(code: 'locked'));

  test('made once, random, kept', () async {
    final ids = PhoneId(store);
    final both = await Future.wait([ids.get(), ids.get()]);
    expect(both[0], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(both[1], both[0]); // two first calls at once make one id
    expect(await PhoneId(store).get(), both[0]); // after a restart
    saved = null;
    expect(await PhoneId(store).get(), isNot(both[0]));
  });

  test(
    'a locked iPhone: no id now, nothing overwritten, read again later',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      unreadable();
      final ids = PhoneId(store);
      expect(await ids.get(), isNull);
      verifyNever(
        () => store.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      );
      when(() => store.read(key: 'findme.phone'))
          .thenAnswer((_) async => 'kept');
      expect(await ids.get(), 'kept');
    },
  );

  test(
    'Android, a restored backup that cannot be decrypted: a new phone',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      unreadable();
      expect(await PhoneId(store).get(), saved);
      expect(saved, isNotNull);
    },
  );

  test('an iPhone backup never carries the id to another iPhone', () {
    expect(
      thisPhoneStorage.iOptions.accessibility,
      KeychainAccessibility.first_unlock_this_device,
    );
  });
}
