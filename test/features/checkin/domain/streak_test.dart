import 'package:findme/features/checkin/domain/streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the service answer, reminder off included', () {
    expect(
      Streak.fromJson(const {
        'streak': 3,
        'best': 7,
        'total': 12,
        'today': true,
        'remindHour': 21,
        'lastDay': '2026-12-19',
      }),
      const Streak(streak: 3, best: 7, total: 12, today: true, remindHour: 21),
    );
    expect(Streak.fromJson(const {'remindHour': null}).remindHour, isNull);
    expect(Streak.fromJson(const {}).remindHour, Streak.defaultRemindHour);
  });

  test('the zone is the offset from UTC', () {
    // DateTime.now()'s offset is the test machine's; only the format is checked here.
    expect(zoneOf(DateTime.now()), matches(RegExp(r'^[+-]\d\d:\d\d$')));
  });
}
