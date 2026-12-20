import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/checkin/data/checkin_point.dart';
import 'package:findme/features/tracker/data/ingest_client.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final fix = Fix(
  at: DateTime.utc(2026, 12, 19, 3),
  lat: 10.77,
  lon: 106.7,
  acc: 8,
);

void main() {
  setUpAll(() => registerFallbackValue(<Fix>[]));

  late MemoryTrackerStore store;
  late MockIngest ingest;

  ProviderContainer container({String sub = 'u1'}) {
    final c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth(token: jwt(sub))),
        trackerStoreProvider.overrideWithValue(store),
        ingestClientProvider.overrideWithValue(ingest),
        checkinFixProvider.overrideWithValue(() async => fix),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    store = MemoryTrackerStore();
    ingest = MockIngest();
    when(() => ingest.newToken()).thenAnswer((_) async => 'fresh');
    when(() => ingest.send(any(), any(), any()))
        .thenAnswer((_) async => IngestResult.ok);
  });

  test("uses the tracker's token when it is this account's", () async {
    store.saved = (token: 'mine', sub: 'u1');
    await container().read(checkinPointProvider).send();
    verify(() => ingest.send('mine', [fix], any())).called(1);
    verifyNever(() => ingest.newToken());
  });

  test('with no token asks for one and keeps it for the tracker', () async {
    await container().read(checkinPointProvider).send();
    verify(() => ingest.send('fresh', [fix], any())).called(1);
    expect(store.saved, (token: 'fresh', sub: 'u1'));
  });

  test('a turned-off token is replaced once', () async {
    store.saved = (token: 'old', sub: 'u1');
    when(() => ingest.send('old', any(), any()))
        .thenAnswer((_) async => IngestResult.unauthorized);
    await container().read(checkinPointProvider).send();
    verify(() => ingest.send('fresh', [fix], any())).called(1);
  });

  test("never sends under another account's tracking", () async {
    store.saved = (token: 'theirs', sub: 'u2');
    await expectLater(
      container().read(checkinPointProvider).send(),
      throwsA(
        isA<PointFailed>().having(
          (e) => e.problem,
          'problem',
          PointProblem.otherAccount,
        ),
      ),
    );
    verifyNever(() => ingest.send(any(), any(), any()));
  });

  test('offline: the point did not go', () async {
    when(() => ingest.send(any(), any(), any()))
        .thenAnswer((_) async => IngestResult.retry);
    await expectLater(
      container().read(checkinPointProvider).send(),
      throwsA(isA<PointFailed>()),
    );
  });

  test('signed out: AuthExpired', () async {
    final c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth(token: null)),
        trackerStoreProvider.overrideWithValue(store),
        ingestClientProvider.overrideWithValue(ingest),
        checkinFixProvider.overrideWithValue(() async => fix),
      ],
    );
    addTearDown(c.dispose);
    await expectLater(
      c.read(checkinPointProvider).send(),
      throwsA(isA<AuthExpired>()),
    );
  });

  test('bestFix keeps the most accurate read until a good one', () async {
    final reads = [
      Fix(at: fix.at, lat: 1, lon: 1, acc: 120),
      Fix(at: fix.at, lat: 2, lon: 2, acc: 40),
      Fix(at: fix.at, lat: 3, lon: 3, acc: 12),
    ];
    var i = 0;
    final f = await bestFix((_) async => reads[i++]);
    expect(f.lat, 3);
    expect(i, 3);
  });
}
