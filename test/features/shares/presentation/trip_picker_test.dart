import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/shares/presentation/trip_picker.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TripView trip(String id, int day, {bool running = false}) => TripView(
  id: id,
  name: 'Chuyến $id',
  from: DateTime.utc(2026, 10, day),
  until: running ? null : DateTime.utc(2026, 10, day + 2),
  running: running,
);

void main() {
  test('the running trip first, then the newest', () {
    final out = sortTrips([
      trip('a', 1),
      trip('b', 9),
      trip('c', 3, running: true),
    ]);
    expect([for (final t in out) t.id], ['c', 'b', 'a']);
  });

  test('days read like the trips panel', () {
    expect(tripDays(trip('a', 1, running: true)), 'Đang đi');
    expect(tripDays(trip('a', 1)), '01/10 → 03/10');
  });

  testWidgets('tap to pick, Xong hands the ids back', (t) async {
    List<String>? got;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await TripPicker.open(
              context,
              trips: [trip('a', 1), trip('b', 9)],
              picked: const ['a'],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Xong · 1'), findsOneWidget);
    expect(find.byKey(const Key('trip-search')), findsNothing);
    await t.tap(find.text('Chuyến b'));
    await t.pump();
    await t.tap(find.text('Chuyến a'));
    await t.pump();
    await t.tap(find.text('Xong · 1'));
    await t.pumpAndSettle();
    expect(got, ['b']);
  });

  testWidgets('many trips get a search box; Bỏ chọn hết clears', (t) async {
    List<String>? got;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await TripPicker.open(
              context,
              trips: [for (var d = 1; d <= 8; d++) trip('$d', d)],
              picked: const ['1', '2'],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('trip-search')), 'chuyến 7');
    await t.pump();
    expect(find.text('Chuyến 7'), findsOneWidget);
    expect(find.text('Chuyến 1'), findsNothing);
    await t.enterText(find.byKey(const Key('trip-search')), 'không có');
    await t.pump();
    expect(find.text('Không có chuyến đi nào khớp.'), findsOneWidget);
    await t.tap(find.text('Bỏ chọn hết'));
    await t.pump();
    await t.tap(find.text('Xong'));
    await t.pumpAndSettle();
    expect(got, isEmpty);
  });
}
