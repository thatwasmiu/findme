import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_stop_sheet.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/plans/presentation/plans_tab.dart';
import 'package:findme/features/trail/presentation/map_screen.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../pins/presentation/pins_ui_test.dart' show FakeSignedIn;
import 'plans_controller_test.dart' show tokenFor;

const plan = Plan(
  id: 'plan-0001',
  name: 'Đà Lạt',
  stops: [
    PlanStop(id: 'stop-0001', lat: 11.94, lon: 108.44, name: 'Hồ Xuân Hương'),
    PlanStop(id: 'stop-0002', lat: 11.95, lon: 108.45, name: 'Chợ Đà Lạt'),
    PlanStop(
      id: 'stop-0003',
      lat: 11.96,
      lon: 108.46,
      name: 'Đồi chè',
      day: 2,
      time: '07:00',
    ),
  ],
);

void main() {
  setUpAll(() => registerFallbackValue(const Plan(id: 'x', name: 'x')));

  late MockPlans repo;
  late MemoryPlanStore store;

  setUp(() {
    repo = quietPlans();
    store = MemoryPlanStore();
    when(() => repo.put(any())).thenAnswer((_) async {});
  });

  Widget host(Widget child) => ProviderScope(
    overrides: [
      ...baseOverrides(
        auth: fakeAuth(token: tokenFor('me')),
        plans: repo,
        planStore: store,
      ),
      authControllerProvider.overrideWith(FakeSignedIn.new),
    ],
    child: MaterialApp(
      theme: buildTheme(),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );

  testWidgets('the shown plan: numbered flags, tapping one opens it', (
    t,
  ) async {
    PlanStop? tapped;
    // Near Hoàn Kiếm, where the map opens: markers off the screen are not built.
    final nearHome = plan.copyWith(
      stops: [
        for (final (i, s) in plan.stops.indexed)
          PlanStop(
            id: s.id,
            lat: home.latitude + i * 0.01,
            lon: home.longitude + i * 0.01,
            name: s.name,
            day: s.day,
          ),
      ],
    );
    await t.pumpWidget(
      host(
        MapView(
          points: const [],
          stops: const [],
          showTiles: false,
          plan: nearHome,
          onPlanStop: (s) => tapped = s,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Điểm 1: Hồ Xuân Hương'), findsOneWidget);
    expect(find.bySemanticsLabel('Điểm 3: Đồi chè'), findsOneWidget);
    await t.tap(find.text('2'));
    expect(tapped?.id, 'stop-0002');
  });

  testWidgets('the overview: every stop in view, clear of the bar and diary', (
    t,
  ) async {
    t.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(const MapView(points: [], stops: [], showTiles: false, plan: plan)),
    );
    await t.pumpAndSettle();
    expect(find.text('1'), findsNothing); // the map opens far from Đà Lạt
    ProviderScope.containerOf(t.element(find.byType(MapView)))
        .read(fitToProvider.notifier)
        .all([for (final x in plan.stops) (x.lon, x.lat)]);
    await t.pumpAndSettle();
    for (final n in ['1', '2', '3']) {
      final at = t.getCenter(find.text(n));
      expect(at.dy, inInclusiveRange(180, 500), reason: n);
      expect(at.dx, inInclusiveRange(20, 290), reason: n);
    }
  });

  testWidgets('⚑ starts a stop mid-map; a tap on the map moves it', (t) async {
    tallView(t);
    await t.pumpWidget(host(const MapScreen(showTiles: false)));
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    final map = find.byType(MapView);
    // Press and hold no longer opens the card.
    await t.longPressAt(t.getCenter(map));
    await settle();
    expect(find.byType(PlanStopSheet), findsNothing);

    await t.tap(find.bySemanticsLabel(s.addToPlan));
    await settle();
    final middle = t.widget<PlanStopSheet>(find.byType(PlanStopSheet)).at!;
    expect(middle.lat, closeTo(home.latitude, 1e-6));
    expect(middle.lon, closeTo(home.longitude, 1e-6));
    await t.enterText(find.byKey(const Key('planStopName')), 'Chỗ của tôi');

    await t.tapAt(t.getCenter(map) + const Offset(-80, -60));
    await settle();
    final moved = t.widget<PlanStopSheet>(find.byType(PlanStopSheet)).at!;
    expect(moved.lat, greaterThan(middle.lat));
    expect(moved.lon, lessThan(middle.lon));
    expect(find.text('Chỗ của tôi'), findsOneWidget); // what you typed stays
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('the add card puts the stop into a new plan', (t) async {
    var closed = false;
    tallView(t);
    // A server that keeps what it is sent.
    final server = <String, Plan>{};
    when(() => repo.put(any())).thenAnswer((i) async {
      final p = i.positionalArguments.first as Plan;
      server[p.id] = p;
    });
    when(repo.list)
        .thenAnswer((_) async => (plans: [...server.values], maxPlans: 5));
    await t.pumpWidget(
      host(
        PlanStopSheet.add(
          at: (lat: 11.94, lon: 108.44),
          onClose: () => closed = true,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('newPlanName')), 'Đà Lạt');
    await t.enterText(find.byKey(const Key('planStopName')), 'Hồ Xuân Hương');
    await t.tap(find.text('+'));
    await t.pump();
    expect(find.text('Ngày 2'), findsOneWidget);
    await t.tap(find.widgetWithText(InkWell, 'Thêm vào kế hoạch').last);
    await t.pumpAndSettle();
    expect(closed, isTrue);
    final c = ProviderScope.containerOf(t.element(find.byType(PlanStopSheet)));
    final st = c.read(plansControllerProvider);
    expect(st.openPlan?.name, 'Đà Lạt');
    expect(st.openPlan?.stops.single.day, 2);
    expect(st.openPlan?.stops.single.name, 'Hồ Xuân Hương');
  });

  /// A server that keeps what it is sent, so a sync brings the same plans back.
  void serverKeeps(List<Plan> plans) {
    final kept = {for (final p in plans) p.id: p};
    when(repo.list)
        .thenAnswer((_) async => (plans: [...kept.values], maxPlans: 5));
    when(() => repo.put(any())).thenAnswer((i) async {
      final p = i.positionalArguments.single as Plan;
      kept[p.id] = p;
    });
    when(() => repo.delete(any()))
        .thenAnswer((i) async => kept.remove(i.positionalArguments.single));
  }

  testWidgets('the plans tab lists stops by day and shows a plan', (t) async {
    serverKeeps([plan]);
    tallView(t);
    await t.pumpWidget(host(const PlansTab()));
    await t.pumpAndSettle();
    expect(find.text('Đà Lạt'), findsOneWidget);
    expect(find.text('3 điểm · 2 ngày'), findsOneWidget);
    await t.tap(find.text('Đà Lạt'));
    await t.pumpAndSettle();
    expect(find.text('3. Đồi chè · 07:00'), findsOneWidget);
    expect(find.text('Ẩn khỏi bản đồ'), findsNothing);
    final c = ProviderScope.containerOf(t.element(find.byType(PlansTab)));
    c.listen(fitToProvider, (_, _) {});
    await t.tap(find.text('Xem tất cả điểm trên bản đồ'));
    await t.pumpAndSettle();
    expect(c.read(plansControllerProvider).open, plan.id);
    expect(c.read(fitToProvider), [
      (108.44, 11.94),
      (108.45, 11.95),
      (108.46, 11.96),
    ]);
    expect(find.text('Đang hiện'), findsOneWidget); // back in the list
    await t.tap(find.text('Đà Lạt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ẩn khỏi bản đồ'));
    await t.pumpAndSettle();
    expect(c.read(plansControllerProvider).open, isNull);
    // Its order can be changed while it is open.
    await t.tap(find.byTooltip(s.planMoveLater).first);
    await t.pumpAndSettle();
    expect(find.text('1. Chợ Đà Lạt'), findsOneWidget);
  });

  testWidgets('a new plan is named in a box; deleting one asks first', (
    t,
  ) async {
    serverKeeps([plan]);
    tallView(t);
    await t.pumpWidget(host(const PlansTab()));
    await t.pumpAndSettle();
    await t.tap(find.text('Tạo kế hoạch'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Huế');
    await t.tap(find.text(s.save));
    await t.pumpAndSettle();
    expect(find.text('Huế'), findsOneWidget);
    await t.tap(find.text('Đà Lạt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Xoá'));
    await t.pumpAndSettle();
    expect(find.text(s.deletePlanConfirm('Đà Lạt')), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'Xoá'));
    await t.pumpAndSettle();
    expect(find.text('Đà Lạt'), findsNothing);
  });
}
