import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/friends/presentation/friends_sheet.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final now = DateTime(2026, 10, 28, 15);

void main() {
  late MockFriends repo;
  late MemoryTrackerStore store;

  Future<void> pump(
    WidgetTester t,
    Relations rel, {
    MockTrack? track,
    MockTrips? trips,
  }) async {
    tallView(t);
    repo = MockFriends();
    store = MemoryTrackerStore();
    when(
      repo.me,
    ).thenAnswer((_) async => const Me(name: 'Đạt', friendCode: 'K7QM-3XPA'));
    when(repo.relations).thenAnswer((_) async => rel);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            friends: repo,
            track: track,
            trips: trips,
            trackerStore: store,
          ),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: FriendsSheet()),
        ),
      ),
    );
    ProviderScope.containerOf(t.element(find.byType(FriendsSheet)))
        .read(authControllerProvider);
    await t.pump();
    await t.pump();
    await t.pump();
  }

  tearDown(() async {
    // let the periodic timers die with the widget tree
  });

  testWidgets('code, empty list, send a request', (t) async {
    await pump(t, Relations.empty);
    expect(find.text('K7QM-3XPA'), findsOneWidget);
    expect(
      find.text('Phiên bản dev'),
      findsOneWidget,
    ); // no APP_VERSION in tests
    expect(
      find.text('Chưa có bạn nào. Gửi mã của bạn cho người thân nhé.'),
      findsOneWidget,
    );
    when(() => repo.sendRequest(any()))
        .thenAnswer((_) async => (outgoing: null, friend: null));
    await t.enterText(find.byKey(const Key('code')), 'k7qm 3xpa');
    await t.tap(find.text('Gửi lời mời'));
    await t.pump();
    await t.pump();
    expect(find.text('Đã gửi lời mời.'), findsOneWidget);
    when(() => repo.sendRequest(any())).thenThrow(const FriendError('self'));
    await t.enterText(find.byKey(const Key('code')), 'mine');
    await t.tap(find.text('Gửi lời mời'));
    await t.pump();
    expect(find.text('Đây là mã của bạn mà.'), findsOneWidget);
    when(() => repo.sendRequest(any())).thenThrow(const FriendError('limit'));
    await t.enterText(find.byKey(const Key('code')), 'k7qm 3xpa');
    await t.tap(find.text('Gửi lời mời'));
    await t.pump();
    expect(
      find.text('Bạn đã đủ số bạn tối đa (tính cả lời mời đang chờ).'),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets("▶ replays a friend's shared trip, only its own points", (
    t,
  ) async {
    registerFallbackValue(const DateRange(from: '', to: ''));
    final from = DateTime.utc(2026, 10, 20, 1);
    final track = MockTrack();
    await pump(
      t,
      Relations(
        friends: [
          Friend(
            id: 'd',
            name: 'Dũng',
            since: 'S',
            gives: FriendGives(
              live: false,
              trips: [
                TripView(
                  id: 't',
                  name: 'Huế',
                  from: from,
                  until: from.add(const Duration(hours: 1)),
                  running: false,
                ),
              ],
              pins: false,
              bag: false,
            ),
          ),
        ],
      ),
      track: track,
    );
    final c = ProviderScope.containerOf(t.element(find.byType(FriendsSheet)))
      ..listen(replayControllerProvider, (_, _) {});
    final s0 = from.millisecondsSinceEpoch ~/ 1000;
    var points = <TrackPoint>[];
    when(() => track.fetch(any(), friends: any(named: 'friends'))).thenAnswer(
      (_) async => TrackAnswer(
        Track.empty,
        friends: [FriendPart(id: 'd', points: points)],
      ),
    );
    Future<void> replay() async {
      await t.tap(find.text('Phát lại · 1 chuyến đi'));
      await t.pumpAndSettle();
      await t.tap(find.text('Huế'));
      await t.pumpAndSettle();
    }

    await replay();
    expect(find.text('Chuyến đi này chưa có điểm nào.'), findsOneWidget);
    expect(c.read(replayControllerProvider), isNull);

    points = [
      TrackPoint(107.6, 16.46, s0, 8),
      TrackPoint(107.61, 16.47, s0 + 60, 8),
      TrackPoint(105.8, 21, s0 + 90000, 8), // another trip, the day after
    ];
    await replay();
    final asked = verify(
      () => track.fetch(any(), friends: captureAny(named: 'friends')),
    ).captured.last;
    expect(asked, 'd~2026-10-20T01:00:00.000Z~');
    final r = c.read(replayControllerProvider)!;
    expect(r.friend?.name, 'Dũng');
    expect(r.track.map((p) => p.t), [s0, s0 + 60]);
    expect(find.byType(FriendsSheet), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('incoming, friends (seen / not seen today), outgoing', (t) async {
    await pump(
      t,
      Relations(
        incoming: const [Pending(id: 'i', name: 'Lan', at: 'A')],
        friends: [
          Friend(
            id: 'b',
            name: 'Bình',
            since: 'S',
            lastTs: isoMs(now.subtract(const Duration(hours: 3))),
          ),
          const Friend(id: 'c', name: 'Chi', since: 'S'),
          Friend(
            id: 'd',
            name: 'Dũng',
            since: 'S',
            lastTs: isoMs(now),
            gives: FriendGives(
              live: true,
              trips: [
                TripView(
                  id: 't',
                  name: 'Huế',
                  from: now,
                  until: now,
                  running: false,
                ),
              ],
              pins: true,
              bag: true,
            ),
          ),
        ],
        outgoing: const [Pending(id: 'o', name: 'Minh', at: 'A')],
      ),
    );
    expect(find.text('Lời mời đến'), findsOneWidget);
    expect(find.text('muốn làm bạn với bạn'), findsOneWidget);
    expect(find.text('Bạn bè (3)'), findsOneWidget);
    expect(find.text('Dũng'), findsOneWidget);
    // What Dũng gives, as icons after the name (the trips with a count).
    expect(find.byIcon(Icons.luggage_rounded), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_rounded), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('thấy 3 giờ trước'), findsOneWidget);
    expect(find.text('Túi'), findsOneWidget); // only Dũng gives the bag
    expect(find.text('Đang chờ'), findsOneWidget);
    when(() => repo.answer(any(), accept: any(named: 'accept')))
        .thenAnswer((_) async {});
    await t.tap(find.text('Đồng ý'));
    await t.pump();
    await t.pump();
    expect(find.text('Bạn và Lan đã là bạn bè.'), findsOneWidget);
    when(() => repo.remove(any())).thenAnswer((_) async {});
    await t.tap(find.text('Huỷ'));
    await t.pump();
    await t.pump();
    expect(find.text('Đã huỷ lời mời.'), findsOneWidget);
    await t.tap(find.text('Xoá bạn').first);
    await t.pumpAndSettle();
    expect(
      find.text('Xoá Bình khỏi bạn bè? Hai bạn sẽ không thấy nhau nữa.'),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
  });

  test(
    'fallback for DateRange mocks',
    () => registerFallbackValue(const DateRange(from: '', to: '')),
  );

  testWidgets('Chia sẻ: what one friend sees of you, one switch at a time', (
    t,
  ) async {
    await pump(
      t,
      const Relations(
        friends: [Friend(id: 'b', name: 'Bình', since: 'S')],
      ),
    );
    when(() => repo.setSetup(any(), any()))
        .thenAnswer((_) async => FriendSetup.none);
    await t.tap(find.text('Chia sẻ'));
    await t.pumpAndSettle();
    expect(find.text('Chia sẻ với Bình'), findsOneWidget);
    expect(
      find.byType(Checkbox),
      findsNWidgets(2),
    ); // the card keeps its own two
    await t.tap(find.text('Túi đồ'));
    await t.pumpAndSettle();
    verify(() => repo.setSetup('b', {'bag': true})).called(1);
    // Kept on this phone, where trips start: nothing for the server.
    await t.tap(find.text('Cả chuyến đi mới'));
    await t.pumpAndSettle();
    expect(store.friendIds, ['b']);
    await t.tap(find.text('Cả chuyến đi mới'));
    await t.pumpAndSettle();
    expect(store.friendIds, isEmpty);
    verifyNever(() => repo.setSetup(any(), any()));
  });

  testWidgets('Chia sẻ: only the newest trips until asked for more', (t) async {
    final trips = MockTrips();
    when(trips.list).thenAnswer(
      (_) async => [
        for (var i = 1; i <= 5; i++)
          TripView(
            id: 't$i',
            name: 'Chuyến $i',
            from: DateTime(2026, 12, 20 - i, 9),
            until: DateTime(2026, 12, 20 - i, 10),
            running: false,
          ),
      ],
    );
    await pump(
      t,
      const Relations(
        friends: [
          Friend(
            id: 'b',
            name: 'Bình',
            since: 'S',
            mine: FriendSetup(live: true, trips: ['t5'], pins: true, bag: true),
          ),
        ],
      ),
      trips: trips,
    );
    await t.tap(find.text('Chia sẻ'));
    await t.pumpAndSettle();
    expect(find.text('Chuyến 3'), findsOneWidget);
    expect(find.text('Chuyến 4'), findsNothing);
    // The old one that is still shared is not hidden without a word.
    expect(find.text('Đang chia sẻ 1/5 chuyến đi'), findsOneWidget);
    await t.tap(find.text('Xem thêm'));
    await t.pumpAndSettle();
    expect(find.text('Chuyến 5'), findsOneWidget);
    expect(find.text('Xem thêm'), findsNothing);
  });
}
