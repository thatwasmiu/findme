import 'dart:async';
import 'dart:convert';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../pins/presentation/pins_ui_test.dart' show FakeSignedIn;

/// An access token whose `sub` is [sub] (only the payload is read).
String tokenFor(String sub) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'sub': sub}))).replaceAll('=', '')}.s';

const stopA = PlanStop(
  id: 'stop-aaaa1',
  lat: 11.94,
  lon: 108.44,
  name: 'Hồ Xuân Hương',
);

void main() {
  setUpAll(() => registerFallbackValue(const Plan(id: 'x', name: 'x')));

  late MockPlans repo;
  late MemoryPlanStore store;

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(
          auth: fakeAuth(token: tokenFor('me')),
          plans: repo,
          planStore: store,
        ),
        authControllerProvider.overrideWith(FakeSignedIn.new),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// Starts the controller and waits for its first load and sync.
  Future<ProviderContainer> started() async {
    final c = container();
    final sub = c.listen(plansControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await pumpEventQueue();
    return c;
  }

  setUp(() {
    repo = quietPlans();
    store = MemoryPlanStore();
    when(() => repo.put(any())).thenAnswer((_) async {});
    when(() => repo.delete(any())).thenAnswer((_) async {});
  });

  test('shows what the phone kept, then the server list', () async {
    store
      ..who = 'me'
      ..cache = (
        plans: [const Plan(id: 'kept-0001', name: 'Kept')],
        dirty: <String>{},
        deleted: <String>{},
        open: 'kept-0001',
      );
    when(repo.list).thenAnswer(
      (_) async => (
        plans: [const Plan(id: 'kept-0001', name: 'From server')],
        maxPlans: 20,
      ),
    );
    final c = await started();
    final st = c.read(plansControllerProvider);
    expect(st.plans.single.name, 'From server');
    expect(st.open, 'kept-0001');
    expect(st.maxPlans, 20);
  });

  test("another account's kept plans are never shown", () async {
    store
      ..who = 'someone-else'
      ..cache = (
        plans: [const Plan(id: 'theirs-01', name: 'Theirs')],
        dirty: <String>{},
        deleted: <String>{},
        open: null,
      );
    final c = await started();
    expect(c.read(plansControllerProvider).plans, isEmpty);
  });

  test('a new plan with a stop is shown on the map and sent', () async {
    final c = await started();
    final ctrl = c.read(plansControllerProvider.notifier);
    final p = ctrl.create('Đà Lạt')!;
    expect(ctrl.addStop(p.id, stopA), isTrue);
    when(repo.list)
        .thenAnswer((_) async => (plans: [p.withStop(stopA)], maxPlans: 5));
    await pumpEventQueue();
    final st = c.read(plansControllerProvider);
    expect(st.openPlan?.stops.single.name, 'Hồ Xuân Hương');
    expect(st.dirty, isEmpty);
    final sent = verify(() => repo.put(captureAny())).captured.last as Plan;
    expect(sent.stops.single.id, stopA.id);
  });

  test(
    'offline: the change waits on the phone and goes on the next sync',
    () async {
      final c = await started();
      when(() => repo.put(any())).thenThrow(const NetworkError());
      final ctrl = c.read(plansControllerProvider.notifier);
      final p = ctrl.create('Huế')!;
      await pumpEventQueue();
      expect(c.read(plansControllerProvider).waiting(p.id), isTrue);
      expect(store.cache!.dirty, {p.id});
      when(() => repo.put(any())).thenAnswer((_) async {});
      when(repo.list).thenAnswer((_) async => (plans: [p], maxPlans: 5));
      await ctrl.sync();
      expect(c.read(plansControllerProvider).waiting(p.id), isFalse);
      expect(c.read(plansControllerProvider).plans.single.id, p.id);
    },
  );

  test('an edit made while the plan is being sent is sent too', () async {
    final c = await started();
    final server = <String, Plan>{};
    final gate = Completer<void>();
    var calls = 0;
    when(() => repo.put(any())).thenAnswer((i) async {
      if (calls++ == 0) await gate.future; // the first send is slow
      final p = i.positionalArguments.first as Plan;
      server[p.id] = p;
    });
    when(repo.list)
        .thenAnswer((_) async => (plans: [...server.values], maxPlans: 5));
    final ctrl = c.read(plansControllerProvider.notifier);
    final p = ctrl.create('Sa Pa')!;
    await pumpEventQueue();
    ctrl.addStop(p.id, stopA); // while the empty plan is on its way
    gate.complete();
    await pumpEventQueue();
    expect(server[p.id]!.stops.single.id, stopA.id);
    expect(c.read(plansControllerProvider).dirty, isEmpty);
  });

  test('at the limit no plan is made and the reason is kept', () async {
    when(repo.list).thenAnswer(
      (_) async => (
        plans: [
          for (var i = 0; i < 5; i++) Plan(id: 'plan-000$i', name: 'P$i'),
        ],
        maxPlans: 5,
      ),
    );
    final c = await started();
    expect(c.read(plansControllerProvider.notifier).create('Sixth'), isNull);
    expect(c.read(plansControllerProvider).error, 'limit');
    verifyNever(() => repo.put(any()));
  });

  test('a refused plan is not sent again and is dropped if the server never had it', () async {
    final c = await started();
    when(() => repo.put(any())).thenThrow(const PlanError('limit'));
    c.read(plansControllerProvider.notifier).create('Too many');
    await pumpEventQueue();
    final st = c.read(plansControllerProvider);
    expect(st.plans, isEmpty);
    expect(st.dirty, isEmpty);
    expect(st.error, 'limit');
  });

  test(
    'delete removes it here, tells the server, hides it from the map',
    () async {
      when(repo.list).thenAnswer(
        (_) async =>
            (plans: [const Plan(id: 'plan-0001', name: 'A')], maxPlans: 5),
      );
      final c = await started();
      final ctrl = c.read(plansControllerProvider.notifier);
      ctrl.show('plan-0001');
      when(repo.list).thenAnswer((_) async => (plans: <Plan>[], maxPlans: 5));
      ctrl.delete('plan-0001');
      await pumpEventQueue();
      final st = c.read(plansControllerProvider);
      expect(st.plans, isEmpty);
      expect(st.open, isNull);
      verify(() => repo.delete('plan-0001')).called(1);
    },
  );

  test('a stop goes last on its own day; a new day moves it there', () async {
    const plan = Plan(
      id: 'plan-0001',
      name: 'A',
      stops: [
        PlanStop(id: 'd1-a', lat: 0, lon: 0, name: 'a'),
        PlanStop(id: 'd2-a', lat: 0, lon: 0, name: 'b', day: 2),
      ],
    );
    when(repo.list).thenAnswer((_) async => (plans: [plan], maxPlans: 5));
    final c = await started();
    final ctrl = c.read(plansControllerProvider.notifier);
    ctrl.addStop(
      plan.id,
      const PlanStop(id: 'd1-b', lat: 0, lon: 0, name: 'c'),
    );
    expect(
      c.read(plansControllerProvider).byId(plan.id)!.stops.map((s) => s.id),
      ['d1-a', 'd1-b', 'd2-a'],
    );
    ctrl.updateStop(
      plan.id,
      const PlanStop(id: 'd1-a', lat: 0, lon: 0, name: 'a', day: 2),
    );
    expect(
      c.read(plansControllerProvider).byId(plan.id)!.route.map((s) => s.id),
      ['d1-b', 'd2-a', 'd1-a'],
    );
  });
}
