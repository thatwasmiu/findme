import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Me reads the plan history limit from GET /me; absent or null = no limit',
    () {
      final base = {'name': 'A', 'friendCode': 'AAAA-BBBB'};
      expect(
        Me.fromJson({
          ...base,
          'limits': {'historyDays': 90},
        }).historyDays,
        90,
      );
      expect(
        Me.fromJson({
          ...base,
          'limits': {'historyDays': null},
        }).historyDays,
        isNull,
      );
      expect(Me.fromJson(base).historyDays, isNull);
    },
  );
}
