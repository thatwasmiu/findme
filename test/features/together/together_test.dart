import 'package:findme/features/push/domain/push_config.dart';
import 'package:findme/features/together/domain/together.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GET /friends/together: moments and asks; bad rows are skipped', () {
    final st = TogetherState.fromJson(const {
      'moments': [
        {'friend': 'b', 'at': '2026-12-20T00:00:00.000Z', 'lat': 1, 'lon': 2},
        {'friend': 'b', 'at': '2026-12-01T00:00:00.000Z'},
        {'friend': 'c', 'at': '2026-12-10T00:00:00.000Z'},
        {'at': 'nope'},
      ],
      'asks': [
        {
          'from': 'c',
          'at': '2026-12-23T10:00:00.000Z',
          'until': '2026-12-23T10:30:00.000Z',
        },
        {'from': 'x'},
      ],
    });
    expect(st.withFriend('b').map((m) => m.at.day), [20, 1]);
    expect(st.withFriend('b').first.lat, 1);
    expect(st.withFriend('b').last.lat, isNull);
    expect(st.askFrom('c', DateTime.utc(2026, 12, 23, 10, 10)), isNotNull);
    expect(st.askFrom('c', DateTime.utc(2026, 12, 23, 10, 31)), isNull);
    final kept = st.kept(
      Moment(friend: 'c', at: DateTime.utc(2026, 12, 23, 10, 5)),
    );
    expect(kept.withFriend('c'), hasLength(2));
    expect(kept.asks, isEmpty);
  });

  test('a together push opens 👥', () {
    final n = PushNote.fromData(
      {'kind': 'together', 'step': 'ask', 'friend': 'b'},
      title: 'T',
      body: 'B',
    );
    expect(n?.kind, PushKind.together);
  });
}
