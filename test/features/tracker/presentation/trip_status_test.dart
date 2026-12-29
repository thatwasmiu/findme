import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/l10n/strings_en.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/trip_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final t0 = DateTime.utc(2026, 12, 24, 8);

void main() {
  late DateTime now;

  Future<void> pump(WidgetTester t, TripMeter? meter) => t.pumpWidget(
    ProviderScope(
      overrides: [
        ...baseOverrides(auth: fakeAuth(), fakeTracker: false),
        trackerControllerProvider.overrideWith(
          () => FakeTracker(
            TrackerState(tripId: meter == null ? null : 't1', meter: meter),
          ),
        ),
        trackerClockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          body: Center(child: SizedBox(width: 268, child: TripStatus())),
        ),
      ),
    ),
  );

  setUp(() => now = t0.add(const Duration(hours: 1, minutes: 20, seconds: 7)));

  testWidgets('no trip: nothing', (t) async {
    await pump(t, null);
    expect(find.byType(TripNumbers), findsNothing);
  });

  testWidgets('one line with speed and distance; a tap opens the rest: time, '
      'average and top; still after a while', (t) async {
    await pump(
      t,
      TripMeter(
        startedAt: t0,
        metres: 12400,
        moving: const Duration(minutes: 30),
        topMs: 14.5,
        at: Fix(at: now, lat: 10, lon: 106, acc: 8),
        speedMs: 9,
        seenAt: now,
      ),
    );
    expect(find.text('32 km/h'), findsOneWidget);
    expect(find.text('12,4 km'), findsOneWidget);
    expect(find.byType(TripNumbers), findsNothing);
    expect(t.getSize(find.byType(TripStatus)).height, lessThan(40));
    await t.tap(find.text('12,4 km'));
    await t.pump();
    expect(find.text('32'), findsOneWidget);
    expect(find.text('12,4 km'), findsOneWidget);
    expect(find.text('1:20:07'), findsOneWidget);
    expect(find.text('25 km/h'), findsOneWidget);
    expect(find.text('52 km/h'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Tốc độ: 32 km/h')), findsOneWidget);
    // No fix for a minute: standing still, and the clock goes on.
    now = now.add(const Duration(minutes: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1:21:07'), findsOneWidget);
    await t.tap(find.text('1:21:07'));
    await t.pump();
    expect(find.byType(TripNumbers), findsNothing);
    expect(find.text('0 km/h'), findsOneWidget);
  });

  testWidgets('just started: no speed yet, English words', (t) async {
    final before = s;
    addTearDown(() => s = before);
    s = const StringsEn();
    now = t0.add(const Duration(seconds: 5));
    await pump(t, TripMeter(startedAt: t0));
    await t.tap(find.text('0 km'));
    await t.pump();
    expect(find.text('–'), findsNWidgets(3));
    expect(find.text('0 km'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
    expect(find.text('Distance'), findsOneWidget);
  });

  test('numbers', () {
    expect(kmText(0), '0 km');
    expect(kmText(850), '0,85 km');
    expect(kmText(9996), '10,0 km');
    expect(kmText(312400), '312 km');
    expect(kmhNumber(1.33), '4,8');
    expect(kmhNumber(0), '0');
    expect(kmhNumber(2.77), '10');
    expect(clockText(const Duration(minutes: 4, seconds: 5)), '4:05');
    expect(clockText(const Duration(hours: 30, seconds: 9)), '30:00:09');
  });
}
