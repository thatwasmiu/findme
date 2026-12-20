import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/data/checkin_point.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

class MockCheckinRepo extends Mock implements CheckinRepository;

class FakePoint implements CheckinPoint {
  Exception? fails;
  int sends = 0;

  @override
  Future<void> send() async {
    sends++;
    if (fails != null) throw fails!;
  }
}

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(() => registerFallbackValue(CheckinSource.here));

  late MockCheckinRepo repo;
  late FakePoint point;

  setUp(() {
    repo = MockCheckinRepo();
    point = FakePoint();
    when(() => repo.me()).thenAnswer((_) async => const Streak(streak: 4));
    when(() => repo.checkIn(any())).thenAnswer(
      (_) async =>
          (streak: const Streak(streak: 5, today: true), counted: true),
    );
  });

  ProviderContainer container({bool withService = true}) {
    final c = ProviderContainer(
      overrides: [
        ...baseOverrides(auth: fakeAuth()),
        checkinRepositoryProvider.overrideWithValue(withService ? repo : null),
        checkinPointProvider.overrideWithValue(point),
      ],
    );
    addTearDown(c.dispose);
    c
      ..read(authControllerProvider)
      ..listen(checkinControllerProvider, (_, _) {});
    return c;
  }

  test('signed in: reads the streak', () async {
    final c = container();
    await settle();
    expect(c.read(checkinControllerProvider).streak?.streak, 4);
  });

  test('the button: the point first, then the count', () async {
    final c = container();
    await settle();
    await c.read(checkinControllerProvider.notifier).checkIn();
    expect(point.sends, 1);
    verify(() => repo.checkIn(CheckinSource.here)).called(1);
    final st = c.read(checkinControllerProvider);
    expect([st.streak?.streak, st.justCounted, st.busy], [5, true, false]);
  });

  test('no point, no check-in', () async {
    point.fails = const PointFailed(PointProblem.denied);
    final c = container();
    await settle();
    await c.read(checkinControllerProvider.notifier).checkIn();
    verifyNever(() => repo.checkIn(any()));
    expect(c.read(checkinControllerProvider).problem, isA<PointFailed>());
  });

  test('a pin picture counts and never throws', () async {
    final c = container();
    await settle();
    await c.read(checkinControllerProvider.notifier).pinPicture();
    verify(() => repo.checkIn(CheckinSource.pin)).called(1);
    when(() => repo.checkIn(any())).thenThrow(const HttpError(500));
    await c.read(checkinControllerProvider.notifier).pinPicture();
    expect(c.read(checkinControllerProvider).streak?.streak, 5);
  });

  test('no service in this build: nothing is called', () async {
    final c = container(withService: false);
    await settle();
    await c.read(checkinControllerProvider.notifier).checkIn();
    await c.read(checkinControllerProvider.notifier).pinPicture();
    expect(point.sends, 0);
    verifyNever(() => repo.me());
  });
}
