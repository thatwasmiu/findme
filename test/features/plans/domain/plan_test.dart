import 'package:findme/features/plans/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

PlanStop stop(String id, {int day = 1, String? time}) => PlanStop(
  id: id,
  lat: 10.77,
  lon: 106.7,
  name: 'Nơi $id',
  day: day,
  time: time,
);

void main() {
  final plan = Plan(
    id: 'p1',
    name: 'Đà Lạt',
    stops: [stop('a'), stop('b', day: 2), stop('c'), stop('d', day: 2)],
  );

  test('byDay keeps plan order inside each day, days in order', () {
    expect(plan.byDay.map((d) => (d.$1, d.$2.map((s) => s.id).join())), [
      (1, 'ac'),
      (2, 'bd'),
    ]);
    expect(plan.route.map((s) => s.id).join(), 'acbd');
    expect(plan.days, 2);
    expect(plan.numberOf('b'), 3);
    expect(const Plan(id: 'x', name: 'x').days, 1);
  });

  test('moveStop moves only among the stops of the same day', () {
    expect(plan.moveStop('c', -1).route.map((s) => s.id).join(), 'cabd');
    expect(plan.moveStop('b', 1).route.map((s) => s.id).join(), 'acdb');
    // First of its day: nothing earlier on that day, the plan is unchanged.
    expect(identical(plan.moveStop('a', -1), plan), isTrue);
    expect(identical(plan.moveStop('d', 1), plan), isTrue);
  });

  test('json round trip leaves out an empty time and note', () {
    final j = Plan(
      id: 'p1',
      name: 'A',
      stops: [
        stop('a', time: '08:30'),
        stop('b'),
      ],
    ).toJson();
    expect((j['stops'] as List).first, {
      'id': 'a',
      'lat': 10.77,
      'lon': 106.7,
      'name': 'Nơi a',
      'day': 1,
      'time': '08:30',
    });
    expect((j['stops'] as List).last, isNot(contains('time')));
    final back = Plan.fromJson(j);
    expect(back.stops.first.time, '08:30');
    expect(back.stops.last.time, isNull);
  });

  test('ids the server accepts, never the same twice', () {
    final ids = {for (var i = 0; i < 200; i++) newPlanId()};
    expect(ids, hasLength(200));
    expect(ids.every(RegExp(r'^[A-Za-z0-9_-]{16}$').hasMatch), isTrue);
  });

  test('hhmmOf', () {
    expect(hhmmOf(8, 5), '08:05');
    expect(hhmmOf(24, 0), isNull);
    expect(hhmmOf(null, 0), isNull);
  });
}
