import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/track_button.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final now = DateTime.utc(2026, 11, 4, 12);

void main() {
  late FakeTracker tracker;

  // Disclosure already accepted: these tests are about the button, the sheet tests cover the dialog.
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'findme.trackerDisclosure': true,
    }),
  );

  Future<void> pump(
    WidgetTester t,
    TrackerState s, {
    FakeTracker Function(TrackerState) make = FakeTracker.new,
  }) async {
    tallView(t);
    tracker = make(s);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            trackerStore: MemoryTrackerStore(),
            fakeTracker: false,
          ),
          trackerControllerProvider.overrideWith(() => tracker),
          locationSourceProvider.overrideWithValue(FakeLocation()),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: Center(child: TrackButton())),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('off: the chip says so; 📍, ⏺ and 🧳 with their names', (
    t,
  ) async {
    await pump(t, const TrackerState());
    expect(find.text('Vị trí: tắt'), findsOneWidget);
    expect(find.bySemanticsLabel('Bật vị trí trực tiếp'), findsOneWidget);
    expect(find.byIcon(Icons.share_location_rounded), findsOneWidget);
    expect(find.text('Bắt đầu chuyến đi'), findsOneWidget);
    expect(find.byIcon(Icons.luggage_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Ghi hành trình'), findsOneWidget);
    expect(find.text('Ghi lại vị trí'), findsOneWidget);
  });

  testWidgets('off: ⏺ records without live, after the disclosure', (t) async {
    SharedPreferences.setMockInitialValues({});
    await pump(t, const TrackerState());
    await t.tap(find.bySemanticsLabel('Ghi hành trình'));
    await t.pumpAndSettle();
    expect(tracker.calls, isEmpty);
    await t.tap(find.text('Đồng ý'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setRecord:true']);
  });

  testWidgets('off: 📍 turns live on', (t) async {
    await pump(t, const TrackerState());
    await t.tap(find.bySemanticsLabel('Bật vị trí trực tiếp'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setLive:true']);
    expect(find.text('Vị trí'), findsNothing);
  });

  testWidgets('off: 📍 without the permission opens the sheet', (t) async {
    await pump(t, const TrackerState(), make: _NoPermission.new);
    await t.tap(find.bySemanticsLabel('Bật vị trí trực tiếp'));
    await t.pumpAndSettle();
    expect(find.text('Vị trí'), findsOneWidget);
  });

  testWidgets('live on, ⏺ without "Always" opens the sheet', (t) async {
    await pump(
      t,
      const TrackerState(on: true, live: true),
      make: _NoPermission.new,
    );
    await t.tap(find.bySemanticsLabel('Ghi hành trình').last);
    await t.pumpAndSettle();
    expect(find.text('Thiếu quyền vị trí "Luôn luôn"'), findsWidgets);
    expect(find.text('Vị trí'), findsOneWidget);
  });

  testWidgets('live: "Ghi lại vị trí" beside ⏺ for a few seconds', (t) async {
    await pump(t, const TrackerState(on: true, live: true));
    expect(find.text('Ghi lại vị trí'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Ghi lại vị trí'), findsNothing);
    expect(find.bySemanticsLabel('Ghi hành trình'), findsOneWidget);
  });

  /// Leaves the app and comes back.
  Future<void> awayAndBack(WidgetTester t) async {
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(t.binding.handleAppLifecycleStateChanged);
    await t.pump();
  }

  testWidgets('back in the app: the two start names again, for a moment', (
    t,
  ) async {
    await pump(t, const TrackerState());
    final names = [find.text('Ghi lại vị trí'), find.text('Bắt đầu chuyến đi')];
    await t.pump(const Duration(seconds: 5));
    for (final n in names) {
      expect(n, findsNothing);
    }
    await awayAndBack(t);
    for (final n in names) {
      expect(n, findsOneWidget);
    }
    await t.pump(const Duration(seconds: 5));
    for (final n in names) {
      expect(n, findsNothing);
    }
  });

  testWidgets('back while recording on a trip: no names', (t) async {
    await pump(t, const TrackerState(on: true, record: true, tripId: 't1'));
    await t.pump(const Duration(seconds: 5));
    await awayAndBack(t);
    expect(find.text('Ghi lại vị trí'), findsNothing);
    expect(find.text('Dừng ghi hành trình'), findsNothing);
    expect(find.text('Bắt đầu chuyến đi'), findsNothing);
    expect(find.text('Kết thúc chuyến đi'), findsNothing);
  });

  testWidgets('recording: no name beside ⏺', (t) async {
    await pump(t, const TrackerState(on: true, live: true, record: true));
    expect(find.text('Ghi lại vị trí'), findsNothing);
    expect(find.bySemanticsLabel('Dừng ghi hành trình'), findsOneWidget);
  });

  testWidgets('live: the red ⏺ turns recording on', (t) async {
    await pump(t, const TrackerState(on: true, live: true));
    final dot = t.widget<Icon>(find.byIcon(Icons.fiber_manual_record_rounded));
    expect(dot.color, Palette.recDot);
    await t.tap(find.bySemanticsLabel('Ghi hành trình'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setRecord:true']);
  });

  testWidgets('live and recording: 📍 turns live off, ⏺ recording', (t) async {
    await pump(t, const TrackerState(on: true, live: true, record: true));
    expect(find.text('Đang chia sẻ vị trí · đang ghi'), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Dừng ghi hành trình'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setRecord:false']);
    tracker.calls.clear();
    await t.tap(find.bySemanticsLabel('Tắt vị trí trực tiếp'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setLive:false']); // recording goes on
  });

  testWidgets('recording alone: ⏺ stops it', (t) async {
    await pump(t, const TrackerState(on: true, record: true));
    expect(find.text('Đang ghi'), findsOneWidget);
    expect(find.bySemanticsLabel('Dừng ghi hành trình'), findsOneWidget);
  });

  for (final state in [
    const TrackerState(),
    const TrackerState(on: true, live: true, record: true),
  ]) {
    testWidgets('no trip (live ${state.live}): 🧳 asks for a preset', (
      t,
    ) async {
      await pump(t, state);
      await t.tap(find.byIcon(Icons.luggage_rounded));
      await t.pumpAndSettle();
      await t.tap(find.text('1 giờ'));
      await t.pumpAndSettle();
      expect(tracker.calls, ['startTrip:1h']);
    });
  }

  testWidgets('no trip: the name goes after a few seconds, 🧳 stays', (
    t,
  ) async {
    await pump(t, const TrackerState());
    expect(find.text('Bắt đầu chuyến đi'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Bắt đầu chuyến đi'), findsNothing);
    expect(find.bySemanticsLabel('Bắt đầu chuyến đi'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Bắt đầu chuyến đi'));
    await t.pumpAndSettle();
    await t.tap(find.text('1 giờ'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['startTrip:1h']);
  });

  testWidgets('on a trip: time left, 🧳 ends it, live untouched', (t) async {
    await pump(
      t,
      TrackerState(
        tripId: 't1',
        on: true,
        tripUntil: now.add(const Duration(minutes: 42)),
      ),
    );
    expect(find.text('Đang đi · còn 42 phút'), findsOneWidget);
    expect(find.text('Kết thúc chuyến đi'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Kết thúc chuyến đi'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['endTrip']);
  });

  testWidgets('ending a trip that moved says what it came to', (t) async {
    await pump(
      t,
      TrackerState(
        tripId: 't1',
        on: true,
        meter: TripMeter(
          startedAt: DateTime.now().subtract(const Duration(minutes: 80)),
          metres: 12400,
          moving: const Duration(minutes: 30),
        ),
      ),
    );
    await t.tap(find.bySemanticsLabel('Kết thúc chuyến đi'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['endTrip']);
    expect(
      find.text(
        'Xong chuyến đi: 12,4 km trong 1 giờ 20 phút, trung bình 25 km/h',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a problem shows in red; the chip opens the sheet', (t) async {
    await pump(t, const TrackerState(problem: TrackerProblem.needAlways));
    await t.tap(find.text('Thiếu quyền vị trí "Luôn luôn"'));
    await t.pumpAndSettle();
    expect(find.text('Vị trí'), findsOneWidget);
  });
}

/// The phone refuses "Luôn luôn": the controller reports it instead of turning live on.
class _NoPermission extends FakeTracker {
  _NoPermission(super.initial);

  @override
  Future<void> setLive({required bool on}) async =>
      state = state.copyWith(problem: TrackerProblem.needAlways);

  @override
  Future<void> setRecord({required bool on}) => setLive(on: on);
}
