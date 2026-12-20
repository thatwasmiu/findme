import 'package:findme/features/push/domain/push_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const full = <String, String?>{
  'FIREBASE_PROJECT_ID': 'findme-push',
  'FIREBASE_SENDER_ID': '123',
  'FIREBASE_ANDROID_APP_ID': '1:123:android:a',
  'FIREBASE_ANDROID_API_KEY': 'ka',
  'FIREBASE_IOS_APP_ID': '1:123:ios:b',
  'FIREBASE_IOS_API_KEY': 'ki',
};

void main() {
  test('each platform reads its own app id and key', () {
    final a = PushConfig.fromMap(full, TargetPlatform.android)!;
    expect(
      [a.projectId, a.senderId, a.appId, a.apiKey],
      ['findme-push', '123', '1:123:android:a', 'ka'],
    );
    final i = PushConfig.fromMap(full, TargetPlatform.iOS)!;
    expect([i.appId, i.apiKey], ['1:123:ios:b', 'ki']);
  });

  test('a missing or empty key, or another platform -> push off', () {
    expect(
      PushConfig.fromMap({
        ...full,
        'FIREBASE_SENDER_ID': '',
      }, TargetPlatform.android),
      isNull,
    );
    expect(
      PushConfig.fromMap(
        {...full}..remove('FIREBASE_IOS_API_KEY'),
        TargetPlatform.iOS,
      ),
      isNull,
    );
    expect(PushConfig.fromMap(full, TargetPlatform.linux), isNull);
    expect(PushConfig.fromMap(const {}, TargetPlatform.android), isNull);
  });

  test('a test build has no config', () {
    expect(PushConfig.fromEnvironment(TargetPlatform.android), isNull);
  });

  test('PushNote knows trip and link, nothing else', () {
    final n = PushNote.fromData({
      'kind': 'trip',
      'trip': 't1',
    }, title: 'Hết giờ');
    expect([n!.kind, n.title], [PushKind.trip, 'Hết giờ']);
    expect(PushNote.fromData({'kind': 'link'})!.kind, PushKind.link);
    expect(PushNote.fromData({'kind': 'checkin'})!.kind, PushKind.checkin);
    expect(PushNote.fromData({'kind': 'promo'}), isNull);
    expect(PushNote.fromData(const {}), isNull);
  });
}
