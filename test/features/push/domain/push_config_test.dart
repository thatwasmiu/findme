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

  test(
    'a note: its words, the link, the name and the room; junk is dropped',
    () {
      final room = 'r' * 22;
      final n = PushNote.fromData({
        'kind': 'note',
        'text': 'Đến nơi chưa?',
        'label': 'Mẹ',
        'name': 'Lan',
        'room': room,
      }, title: 'Lan · “Mẹ”');
      expect(n!.kind, PushKind.note);
      expect(
        [n.note!.text, n.note!.label, n.note!.name, n.note!.room],
        ['Đến nơi chưa?', 'Mẹ', 'Lan', room],
      );
      final bare = PushNote.fromData({
        'kind': 'note',
        'text': 'hi',
        'label': 'Mẹ',
        'name': '  ',
        'room': 'not a room',
      })!;
      expect([bare.note!.name, bare.note!.room], [null, null]);
      expect(PushNote.fromData({'kind': 'note', 'label': 'Mẹ'}), isNull);
      expect(
        PushNote.fromData({'kind': 'note', 'text': ' ', 'label': 'x'}),
        isNull,
      );
      expect(PushNote.fromData({'kind': 'note', 'text': 'hi'}), isNull);
    },
  );

  test(
    "a note with the viewer's spot: numbers from strings, both halves or none",
    () {
      LinkNote n(Map<String, dynamic> extra) => PushNote.fromData({
        'kind': 'note',
        'text': 'hi',
        'label': 'Mẹ',
        ...extra,
      })!.note!;
      final at = n({'lat': '10.77691', 'lon': '106.70099', 'acc': '13'});
      expect(
        [at.lat, at.lon, at.acc, at.hasSpot],
        [10.77691, 106.70099, 13.0, true],
      );
      expect(n({'lat': '10.7'}).hasSpot, isFalse);
      expect(n({'lat': '91', 'lon': '1'}).hasSpot, isFalse);
      expect(n({'lat': 'x', 'lon': '1'}).hasSpot, isFalse);
      expect(n({'lat': '1', 'lon': '2', 'acc': '-5'}).acc, isNull);
      expect(n(const {}).hasSpot, isFalse);
    },
  );
}
