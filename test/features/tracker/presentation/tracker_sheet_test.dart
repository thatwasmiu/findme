import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/tracker_sheet.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final now = DateTime.utc(2026, 11, 4, 12);

void main() {
  late FakeTracker tracker;
  late FakeLocation gps;
  late MemoryTrackerStore store;
  late FakeSenseChannel sense;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    sense = FakeSenseChannel();
  });

  Future<void> pump(WidgetTester t, TrackerState s) async {
    tallView(t);
    tracker = FakeTracker(s);
    gps = FakeLocation();
    store = MemoryTrackerStore();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            trackerStore: store,
            sense: sense,
            fakeTracker: false,
          ),
          trackerControllerProvider.overrideWith(() => tracker),
          locationSourceProvider.overrideWithValue(gps),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: TrackerSheet()),
        ),
      ),
    );
    await t.pump();
  }

  for (final (state, text) in [
    (
      const TrackerState(on: true, live: true, record: true),
      'Đang chia sẻ vị trí · đang ghi',
    ),
    (const TrackerState(on: true, live: true), 'Đang chia sẻ vị trí'),
    (const TrackerState(on: true, record: true), 'Đang ghi'),
    (const TrackerState(), 'Vị trí: tắt'),
    (
      const TrackerState(on: true, record: true, saving: true),
      'Tiết kiệm pin: vị trí sẽ lệch',
    ),
    // GPS off: nothing to warn.
    (const TrackerState(saving: true), 'Vị trí: tắt'),
    (
      const TrackerState(
        on: true,
        saving: true,
        problem: TrackerProblem.noToken,
      ),
      'Chưa có token', // a real problem first
    ),
    (
      const TrackerState(problem: TrackerProblem.needAlways),
      'Thiếu quyền vị trí "Luôn luôn"',
    ),
    (
      const TrackerState(live: true, problem: TrackerProblem.locationOff),
      'Điện thoại đang tắt vị trí',
    ),
    (
      const TrackerState(live: true, problem: TrackerProblem.gpsFailed),
      'GPS chưa chạy được, đang thử lại',
    ),
    (
      const TrackerState(on: true, problem: TrackerProblem.badToken),
      'Token sai hoặc đã đổi',
    ),
    (
      const TrackerState(on: true, problem: TrackerProblem.noToken),
      'Chưa có token',
    ),
    (
      const TrackerState(on: true, problem: TrackerProblem.noAccount),
      'Tài khoản này không ghi được hành trình',
    ),
  ]) {
    testWidgets('status: $text', (t) async {
      await pump(t, state);
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('live with "While using": says it stops at a restart', (t) async {
    await pump(t, const TrackerState(on: true, live: true));
    await t.pump();
    expect(find.textContaining('khởi động lại'), findsNothing); // "Always"
    gps.granted = LocationAccess.whileInUse;
    await t.pump(const Duration(seconds: 30)); // the sheet's clock
    await t.pump();
    expect(find.textContaining('khởi động lại'), findsOneWidget);
  });

  testWidgets('needAlways offers the settings screen', (t) async {
    await pump(t, const TrackerState(problem: TrackerProblem.needAlways));
    await t.tap(find.text('Mở cài đặt').first);
    expect(gps.settingsOpened, 1);
    expect(find.text('Mở cài đặt vị trí'), findsNothing);
  });

  testWidgets("location off offers the phone's location settings", (t) async {
    await pump(t, const TrackerState(problem: TrackerProblem.locationOff));
    await t.tap(find.text('Mở cài đặt vị trí'));
    expect(gps.locationSettingsOpened, 1);
    expect(gps.settingsOpened, 0);
  });

  testWidgets('the same in English', (t) async {
    s = stringsFor(AppLang.en);
    addTearDown(() => s = stringsFor(AppLang.vi));
    await pump(t, const TrackerState(problem: TrackerProblem.locationOff));
    expect(find.text("The phone's location is off"), findsOneWidget);
    expect(find.text('Open location settings'), findsOneWidget);
  });

  testWidgets('counts and times', (t) async {
    await pump(
      t,
      TrackerState(
        on: true,
        queued: 12,
        lastOk: now.subtract(const Duration(minutes: 5)),
        lastFix: now.subtract(const Duration(minutes: 2)),
      ),
    );
    expect(find.text('Điểm chờ gửi: 12'), findsOneWidget);
    expect(find.text('Gửi lần cuối: 5 phút trước'), findsOneWidget);
    expect(find.text('Điểm cuối: 2 phút trước'), findsOneWidget);
    expect(find.textContaining('Điểm bị từ chối'), findsNothing);
  });

  testWidgets('rejected shown when there are some', (t) async {
    await pump(t, const TrackerState(rejected: 3));
    expect(find.text('Điểm bị từ chối: 3'), findsOneWidget);
    expect(find.text('Gửi lần cuối: chưa'), findsOneWidget);
  });

  testWidgets('Gửi ngay calls sendNow', (t) async {
    await pump(t, const TrackerState(on: true, queued: 3));
    await t.tap(find.text('Gửi ngay'));
    expect(tracker.calls, ['sendNow']);
  });

  testWidgets('first switch-on: Không keeps it off', (t) async {
    await pump(t, const TrackerState());
    await t.tap(find.byKey(const Key('live')));
    await t.pumpAndSettle();
    expect(find.textContaining('kể cả khi bạn đóng ứng dụng'), findsOneWidget);
    await t.tap(find.text('Không'));
    await t.pumpAndSettle();
    expect(tracker.calls, isEmpty);
  });

  testWidgets('the disclosure says exactly what each switch does', (t) async {
    await pump(t, const TrackerState());
    await t.tap(find.byKey(const Key('record')));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Find Me sẽ dùng vị trí của bạn ở chế độ nền, kể cả khi bạn đóng ứng dụng, chỉ cho những gì bạn bật: '
        'Vị trí trực tiếp (bạn bè bạn chọn thấy bạn đang ở đâu), Ghi hành trình (hành trình chỉ bạn xem) và '
        'Chuyến đi (bạn bè và link bạn chọn xem đường đi của chuyến đó). Khi đang dùng luôn có thông báo, và '
        'bạn tắt được bất cứ lúc nào.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Đồng ý turns live on, and is not asked again for record', (
    t,
  ) async {
    await pump(t, const TrackerState());
    await t.tap(find.byKey(const Key('live')));
    await t.pumpAndSettle();
    await t.tap(find.text('Đồng ý'));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setLive:true']);
    await t.tap(find.byKey(const Key('record')));
    await t.pumpAndSettle();
    expect(find.text('Đồng ý'), findsNothing);
    expect(tracker.calls, ['setLive:true', 'setRecord:true']);
  });

  testWidgets('the two switches show and turn off their own thing', (t) async {
    await pump(t, const TrackerState(on: true, live: true, record: true));
    expect(find.text('Vị trí trực tiếp'), findsOneWidget);
    expect(find.text('Ghi hành trình'), findsOneWidget);
    await t.tap(find.byKey(const Key('live')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('record')));
    await t.pumpAndSettle();
    expect(tracker.calls, ['setLive:false', 'setRecord:false']);
  });

  testWidgets('iPhone: indicator switch calls setIndicator', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pump(t, const TrackerState(on: true));
    expect(find.text('Hiện chỉ báo vị trí'), findsOneWidget);
    await t.tap(find.byKey(const Key('indicator')));
    await t.pump();
    expect(tracker.calls, ['setIndicator:true']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iPhone: no "more accurate" switch', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pump(t, const TrackerState(on: true));
    expect(find.byKey(const Key('precise')), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android: "more accurate" is off, and a tap turns it on', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'findme.trackerDisclosure': true});
    await pump(t, const TrackerState(on: true));
    await t.pump();
    final sw = find.byKey(const Key('precise'));
    expect(t.widget<Switch>(sw).value, isFalse);
    expect(find.textContaining('không rời khỏi máy'), findsOneWidget);
    expect(find.textContaining('cảm biến áp suất'), findsNothing);
    expect(find.byKey(const Key('preciseSettings')), findsNothing);
    await t.tap(sw);
    await t.pumpAndSettle();
    expect(tracker.calls, ['setPrecise:true']);
  });

  testWidgets('no air pressure sensor: says floors are out of reach', (
    t,
  ) async {
    sense.has = (allowed: true, steps: true, air: false);
    await pump(t, const TrackerState(precise: true));
    await t.pump();
    expect(find.textContaining('không có cảm biến áp suất'), findsOneWidget);
  });

  testWidgets('permission refused, or taken back later: the way to settings', (
    t,
  ) async {
    await pump(t, const TrackerState(preciseRefused: true));
    await t.pump();
    expect(find.textContaining('Hoạt động thể chất'), findsOneWidget);
    await t.tap(find.byKey(const Key('preciseSettings')));
    expect(gps.settingsOpened, 1);
    sense.has = (allowed: false, steps: true, air: true);
    await pump(t, const TrackerState(precise: true));
    await t.pump();
    expect(find.textContaining('Hoạt động thể chất'), findsOneWidget);
  });

  testWidgets('Android: no indicator switch', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pump(t, const TrackerState(on: true));
    expect(find.text('Hiện chỉ báo vị trí'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('no upload interval choice: batching follows movement', (
    t,
  ) async {
    await pump(t, const TrackerState(on: true));
    expect(find.text('Gửi mỗi'), findsNothing);
    expect(find.text('10 giây'), findsNothing);
  });

  testWidgets(
    'no trip: the two switches and the presets (after the disclosure)',
    (t) async {
      await pump(t, const TrackerState());
      // And "more accurate", a setting.
      expect(find.byType(Switch), findsNWidgets(3));
      expect(find.text('Vị trí: tắt'), findsOneWidget);
      expect(find.text('Bắt đầu chuyến đi'), findsOneWidget);
      expect(find.text('Kết thúc'), findsNothing);
      await t.tap(find.text('1 giờ'));
      await t.pumpAndSettle();
      await t.tap(find.text('Đồng ý'));
      await t.pumpAndSettle();
      expect(tracker.calls, ['startTrip:1h']);
      await t.tap(find.text('đến khi tắt'));
      await t.pumpAndSettle();
      expect(tracker.calls, ['startTrip:1h', 'startTrip:open']);
    },
  );

  testWidgets('on a trip: time left and Kết thúc, no presets (one trip at a '
      'time)', (t) async {
    await pump(
      t,
      TrackerState(
        tripId: 't1',
        on: true,
        tripUntil: now.add(const Duration(minutes: 42)),
      ),
    );
    expect(find.text('Đang đi · còn 42 phút'), findsOneWidget);
    for (final p in TripPreset.values) {
      expect(find.text(p.label), findsNothing);
    }
    await t.tap(find.text('Kết thúc'));
    await t.pump();
    expect(tracker.calls, ['endTrip']);
  });

  testWidgets('an open trip says until switched off', (t) async {
    await pump(t, const TrackerState(tripId: 't1', on: true));
    expect(find.text('Đang đi · đến khi tắt'), findsOneWidget);
  });
}
