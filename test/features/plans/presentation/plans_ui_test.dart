import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_stop_sheet.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/plans/presentation/plans_tab.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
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

  testWidgets('a long-press card puts the stop into a new plan', (t) async {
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

  testWidgets('the plans tab lists stops by day and shows a plan', (t) async {
    when(repo.list).thenAnswer((_) async => (plans: [plan], maxPlans: 5));
    tallView(t);
    await t.pumpWidget(host(const PlansTab()));
    await t.pumpAndSettle();
    expect(find.text('Đà Lạt'), findsOneWidget);
    expect(find.text('3 điểm · 2 ngày'), findsOneWidget);
    expect(find.text('3. Đồi chè · 07:00'), findsOneWidget);
    await t.tap(find.text('Hiện trên bản đồ'));
    await t.pump();
    expect(find.text('✓ Đang hiện'), findsOneWidget);
    final c = ProviderScope.containerOf(t.element(find.byType(PlansTab)));
    expect(c.read(plansControllerProvider).open, plan.id);
  });
}
