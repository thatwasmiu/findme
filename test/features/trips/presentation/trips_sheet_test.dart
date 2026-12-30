import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final now = DateTime.utc(2026, 11, 30, 5);
final running = TripView(
  id: 't1',
  name: 'Đi chợ',
  from: now,
  until: null,
  running: true,
);
final done = TripView(
  id: 't0',
  name: 'Huế',
  from: DateTime.utc(2026, 11, 20, 1),
  until: DateTime.utc(2026, 11, 20, 9),
  running: false,
);
final link = Share(
  id: 'l' * 22,
  label: 'Mẹ',
  createdAt: isoMs(now),
  expiresAt: isoMs(now.add(const Duration(hours: 5))),
);
const range = DateRange(
  from: '2026-11-29T17:00:00.000Z',
  to: '2026-11-30T16:59:59.999Z',
);

void main() {
  late MockTrips trips;
  late MockShares shares;
  late MemoryTrackerStore store;
  late FakeTracker tracker;
  late MockFriends friends;
  late MockTrack track;

  setUpAll(() {
    registerFallbackValue(DateTime.utc(2026));
    registerFallbackValue(range);
  });

  Future<void> pump(
    WidgetTester t,
    List<TripView> list, {
    String? tripId,
    TripMeter? meter,
    List<String> remembered = const [],
    List<String> links = const [],
    DateRange shown = range,
  }) async {
    trips = MockTrips();
    shares = MockShares();
    store = MemoryTrackerStore()
      ..friendIds = remembered
      ..links = links;
    tracker = FakeTracker(TrackerState(tripId: tripId, meter: meter));
    when(trips.list).thenAnswer((_) async => list);
    when(shares.list).thenAnswer((_) async => [link]);
    friends = MockFriends();
    track = MockTrack();
    when(friends.relations).thenAnswer(
      (_) async => const Relations(
        friends: [Friend(id: 'b', name: 'Bơ', since: 'S')],
      ),
    );
    tallView(t);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            trips: trips,
            track: track,
            shares: shares,
            friends: friends,
            trackerStore: store,
            fakeTracker: false,
          ),
          trackerControllerProvider.overrideWith(() => tracker),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: TripsSheet(range: shown)),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('empty: says so', (t) async {
    await pump(t, []);
    expect(find.text('Chưa có chuyến đi nào.'), findsOneWidget);
  });

  testWidgets(
    'the list: a finished trip is a row, the running one has Kết thúc',
    (t) async {
      await pump(t, [running, done], tripId: 't1'); // this phone's trip
      expect(find.text('Đi chợ'), findsOneWidget);
      expect(find.text('Đang đi'), findsOneWidget);
      expect(find.text('Đã đi'), findsOneWidget);
      final a = done.from.toLocal();
      final b = done.until!.toLocal();
      // The name says no day, so the row does.
      expect(
        find.text('${dm(ymd(a))} ${hhmm(a)} → ${hhmm(b)} · 8 giờ'),
        findsOneWidget,
      );
      expect(find.text('Kết thúc'), findsOneWidget);
      expect(find.text('Đổi tên'), findsNothing);
      await t.tap(find.text('Kết thúc'));
      await t.pumpAndSettle();
      expect(tracker.calls, ['endTrip']);
    },
  );

  testWidgets("this phone's running trip shows its numbers by itself", (
    t,
  ) async {
    await pump(
      t,
      [running],
      tripId: 't1',
      meter: TripMeter(
        startedAt: now.subtract(const Duration(minutes: 10)),
        metres: 3210,
        moving: const Duration(minutes: 6),
      ),
    );
    expect(find.text('3,21 km'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    verifyNever(() => track.fetch(any()));
  });

  testWidgets('a finished trip opens with its numbers, read once', (t) async {
    await pump(t, [done]);
    final s0 = done.from.millisecondsSinceEpoch ~/ 1000;
    when(() => track.fetch(any())).thenAnswer(
      (_) async => TrackAnswer(
        Track(
          points: [
            // 10 m/s for 1000 s
            for (var i = 0; i <= 200; i++)
              TrackPoint(107.6, 16.46 + i * 50 / 111195, s0 + i * 5, 8),
          ],
        ),
      ),
    );
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    expect(find.text('10,0 km'), findsOneWidget);
    expect(find.text('8:00:00'), findsOneWidget);
    expect(find.text('36 km/h'), findsNWidgets(2)); // average and top
    final asked = verify(() => track.fetch(captureAny())).captured.single;
    expect((asked as DateRange).from, isoMs(done.from));
    expect(asked.to, isoMs(done.until!));
    await t.tap(find.bySemanticsLabel(s.close).last);
    await t.pumpAndSettle();
    expect(find.text('10,0 km'), findsNothing);
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    expect(find.text('10,0 km'), findsOneWidget);
    verifyNever(() => track.fetch(any()));
  });

  testWidgets('▶ replays the trip: its time on the map, the sheet closed', (
    t,
  ) async {
    await pump(t, [done]);
    final c = ProviderScope.containerOf(t.element(find.byType(TripsSheet)))
      ..listen(trailControllerProvider, (_, _) {})
      ..listen(replayControllerProvider, (_, _) {});
    final s0 = done.from.millisecondsSinceEpoch ~/ 1000;
    final points = [
      TrackPoint(107.6, 16.46, s0, 8),
      TrackPoint(107.61, 16.47, s0 + 60, 8),
    ];
    when(() => track.fetch(any()))
        .thenAnswer((_) async => TrackAnswer(Track(points: points)));
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    await t.tap(find.text('Phát lại'));
    await t.pumpAndSettle();
    expect(c.read(replayControllerProvider)?.track, points);
    final shown = c.read(trailControllerProvider).range;
    expect(shown.from, isoMs(done.from));
    expect(shown.to, isoMs(done.until!));
    expect(find.byType(TripsSheet), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a trip with no points, or no connection, says so', (t) async {
    await pump(t, [done]);
    when(() => track.fetch(any()))
        .thenAnswer((_) async => const TrackAnswer(Track.empty));
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    expect(find.text('Chuyến đi này chưa có điểm nào.'), findsOneWidget);
    await t.tap(find.bySemanticsLabel(s.close).last);
    await t.pumpAndSettle();
    when(() => track.fetch(any())).thenThrow(Exception('offline'));
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    expect(find.text(s.cantConnect), findsOneWidget);
  });

  testWidgets("a trip's last row stays above the phone's own bar", (t) async {
    t.view.padding = const FakeViewPadding(bottom: 200);
    addTearDown(t.view.reset);
    await pump(t, [done]);
    when(() => track.fetch(any()))
        .thenAnswer((_) async => const TrackAnswer(Track.empty));
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    final free = (t.view.physicalSize.height - 200) / t.view.devicePixelRatio;
    expect(t.getBottomLeft(find.text('Xoá')).dy, lessThan(free));
  });

  testWidgets('Xoá asks with the trip name first', (t) async {
    await pump(t, [done]);
    when(() => track.fetch(any()))
        .thenAnswer((_) async => const TrackAnswer(Track.empty));
    when(() => trips.delete('t0')).thenAnswer((_) async {});
    await t.tap(find.text('Huế'));
    await t.pumpAndSettle();
    await t.tap(find.text('Xoá'));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Xoá chuyến đi "Huế"? Đường đi vẫn còn trong hành trình của bạn.',
      ),
      findsOneWidget,
    );
    await t.tap(find.widgetWithText(TextButton, 'Xoá'));
    await t.pumpAndSettle();
    verify(() => trips.delete('t0')).called(1);
  });

  testWidgets(
    'Tạo từ hành trình đang xem: the range on the map, the typed name, and the '
    'links and friends that get every new trip',
    (t) async {
      await pump(t, [], remembered: ['b'], links: [link.id]);
      when(
        () => trips.fromHistory(
          any(),
          any(),
          any(),
          links: any(named: 'links'),
          friends: any(named: 'friends'),
        ),
      ).thenAnswer((_) async => done);
      await t.tap(find.text('Tạo từ hành trình đang xem'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('tripName')), 'Chợ sáng');
      expect(find.byType(Checkbox), findsNothing);
      expect(find.textContaining('Sẽ xem được: Mẹ, Bơ.'), findsOneWidget);
      await t.tap(find.widgetWithText(Pill, 'Tạo chuyến đi'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tripName')), findsNothing); // made: closed
      verify(
        () => trips.fromHistory(
          'Chợ sáng',
          DateTime.parse(range.from),
          // The range reaches past now: cut there, a minute short (this phone's clock may run ahead of the server's).
          now.subtract(const Duration(minutes: 1)),
          links: [link.id],
          friends: ['b'],
        ),
      ).called(1);
    },
  );

  for (final (what, shown, until) in [
    (
      '"Hôm nay", opened 3 hours ago: up to now',
      presetRange(Preset.today, now.subtract(const Duration(hours: 3))),
      now.subtract(const Duration(minutes: 1)),
    ),
    (
      '"Hôm qua": its own end',
      presetRange(Preset.yesterday, now),
      DateTime.parse(presetRange(Preset.yesterday, now).to),
    ),
  ]) {
    testWidgets('Tạo từ hành trình đang xem, $what', (t) async {
      await pump(t, [], shown: shown);
      final sent = <DateTime>[];
      when(
        () => trips.fromHistory(
          any(),
          any(),
          any(),
          links: any(named: 'links'),
          friends: any(named: 'friends'),
        ),
      ).thenAnswer((i) async {
        sent.addAll(i.positionalArguments.skip(1).cast());
        return done;
      });
      await t.tap(find.text('Tạo từ hành trình đang xem'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(Pill, 'Tạo chuyến đi'));
      await t.pumpAndSettle();
      expect(sent, [DateTime.parse(shown.from), until]);
    });
  }

  testWidgets(
    'a trip that could not be made: said in its sheet, the name kept',
    (t) async {
      await pump(t, []);
      when(
        () => trips.fromHistory(
          any(),
          any(),
          any(),
          links: any(named: 'links'),
          friends: any(named: 'friends'),
        ),
      ).thenThrow(Exception('offline'));
      await t.tap(find.text('Tạo từ hành trình đang xem'));
      await t.pumpAndSettle();
      expect(find.textContaining('Chỉ bạn xem được'), findsOneWidget);
      await t.enterText(find.byKey(const Key('tripName')), 'Chợ sáng');
      await t.tap(find.widgetWithText(Pill, 'Tạo chuyến đi'));
      await t.pumpAndSettle();
      expect(find.text(s.cantConnect), findsOneWidget);
      expect(find.text('Chợ sáng'), findsOneWidget);
    },
  );

  testWidgets(
    'remembered friends who are no longer friends are dropped from the stored list',
    (t) async {
      await pump(t, [], remembered: ['b', 'gone']);
      expect(store.friendIds, ['b']);
    },
  );
}
