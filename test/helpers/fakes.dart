import 'dart:io';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/storage/prefs.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/phone_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/nearby/data/nearby_store.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/data/upload_channel.dart';
import 'package:findme/features/pins/data/upload_store.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:findme/features/plans/data/plan_store.dart';
import 'package:findme/features/plans/data/plans_repository.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/push/data/push_service.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/stores/data/store_logins.dart';
import 'package:findme/features/stores/data/stores_cache.dart';
import 'package:findme/features/stores/data/stores_repository.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/tracker/data/charging.dart';
import 'package:findme/features/tracker/data/notice_channel.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/data/trip_channel.dart';
import 'package:findme/features/tracker/domain/fix.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/data/track_repository.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/furr_spot.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/update/data/play_updates.dart';
import 'package:findme/features/update/data/update_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'tracker_fakes.dart';

class MockAuth extends Mock implements AuthRepository;

/// The account's phone: this one, unless [other] says where a code would go. [fail] answers every call.
class FakePhone implements PhoneRepository {
  String? other;
  AppError? fail;
  final calls = <String>[];

  Future<T> _do<T>(String call, T value) async {
    calls.add(call);
    if (fail != null) throw fail!;
    return value;
  }

  @override
  Future<String?> claim() => _do('claim', other);
  @override
  Future<void> sendCode() => _do('send', null);
  @override
  Future<void> confirm(String code) => _do('confirm:$code', null);
}

/// Phone notifications, kept instead of shown.
class FakeNotice implements NoticeChannel {
  final shown = <String>[];
  @override
  Future<void> show(String title, String body) async => shown.add(body);
}

class MockTrack extends Mock implements TrackRepository;

class MockShares extends Mock implements SharesRepository;

class MockFriends extends Mock implements FriendsRepository;

class MockPins extends Mock implements PinsRepository;

/// Prefs kept in memory.
class MemoryPrefs implements Prefs {
  (double, double)? start;
  List<String> shown = [];

  @override
  Future<(double, double)?> startPoint() async => start;
  @override
  Future<void> rememberStart(double lon, double lat) async =>
      start = (lon, lat);
  @override
  Future<List<String>> shownFriends() async => shown;
  @override
  Future<void> saveShownFriends(List<String> ids) async => shown = [...ids];
  ({String who, String day, TodayCache cache})? today;
  @override
  Future<TodayCache?> readToday(String who, String day) async =>
      today?.who == who && today?.day == day ? today!.cache : null;
  @override
  Future<void> writeToday(
    String who,
    String day,
    Track mine,
    Map<String, FriendTrail> friends,
  ) async =>
      today = (who: who, day: day, cache: (mine: mine, friends: friends));
  @override
  Future<void> clearToday() async => today = null;
  PhoneMove? move;
  @override
  Future<PhoneMove?> phoneMove() async => move;
  @override
  Future<void> savePhoneMove(PhoneMove? move) async => this.move = move;
  bool left = false;
  @override
  Future<bool> leaving() async => left;
  @override
  Future<void> saveLeaving() async => left = true;

  @override
  Future<void> clear() async {
    start = null;
    shown = [];
    today = null;
    move = null;
    left = false;
  }
}

/// `fetch` answers [answer]'s trail for any range and options (no friends' parts).
void stubFetch(MockTrack t, Future<Track> Function(DateRange r) answer) =>
    when(
      () => t.fetch(
        any(),
        have: any(named: 'have'),
        friends: any(named: 'friends'),
      ),
    ).thenAnswer(
      (i) async =>
          TrackAnswer(await answer(i.positionalArguments.single as DateRange)),
    );

/// Photos waiting to go up, kept in memory; the files stay where they are.
class MemoryUploadStore implements UploadStore {
  final List<PendingPhoto> all = [];
  bool full = false;

  @override
  Future<List<PendingPhoto>> read(String who) async => [
    for (final p in all)
      if (p.who == who) p,
  ];
  @override
  Future<PendingPhoto> add(
    PinFile file,
    PendingPhoto Function(String path) make,
  ) async {
    if (full) throw const FileSystemException('no space');
    final p = make(file.path);
    all.add(p);
    return p;
  }

  @override
  Future<void> update(PendingPhoto photo) async {
    final i = all.indexWhere((p) => p.id == photo.id);
    if (i >= 0) all[i] = photo;
  }

  @override
  Future<void> remove(PendingPhoto photo) async =>
      all.removeWhere((p) => p.id == photo.id);
  @override
  Future<void> forget(String who) async => all.removeWhere((p) => p.who == who);
}

/// Android's upload worker: what Dart told it, and its "go".
class FakeUploadChannel implements UploadChannel {
  final calls = <String>[];
  void Function()? go;

  @override
  Future<void> wanted() async => calls.add('wanted');
  @override
  Future<void> settled({required bool left}) async =>
      calls.add('settled:$left');
  @override
  void onGo(void Function() f) => go = f;
}

/// A Look Back with no pins.
MockPins quietPins() {
  final p = MockPins();
  when(p.openPins).thenAnswer((_) async => const []);
  when(() => p.mediaUrl(any())).thenAnswer(
    (i) => 'https://findme.test/lb/media/${i.positionalArguments.single}',
  );
  when(() => p.mediaHeaders).thenReturn(const {});
  when(() => p.placeName(any(), any())).thenAnswer((_) async => '');
  return p;
}

/// A friends API with no friends and no requests.
class MockTrips extends Mock implements TripsRepository;

class MockPlans extends Mock implements PlansRepository;

/// No plans on the server (and nothing to send).
MockPlans quietPlans() {
  final p = MockPlans();
  when(p.list).thenAnswer((_) async => (plans: <Plan>[], maxPlans: 5));
  return p;
}

class MockStores extends Mock implements StoresRepository;

/// No stores on the map.
MockStores quietStores() {
  final s = MockStores();
  when(s.list).thenAnswer((_) async => []);
  return s;
}

/// The stores kept in memory.
class MemoryStoresCache implements StoresCache {
  List<MapStore> stores = [];
  int clears = 0;

  @override
  Future<List<MapStore>> read() async => stores;

  @override
  Future<void> write(List<MapStore> stores) async => this.stores = stores;

  @override
  Future<void> clear() async {
    clears++;
    stores = [];
  }
}

/// The 👥 nearby switches kept in memory.
class MemoryNearbyStore implements NearbyStore {
  MemoryNearbyStore([Map<String, String>? start]) : saved = {...?start};
  Map<String, String> saved;
  int clears = 0;
  @override
  Future<Map<String, String>> read() async => {...saved};
  @override
  Future<void> write(Map<String, String> friends) async => saved = {...friends};
  @override
  Future<void> clear() async {
    clears++;
    saved = {};
  }
}

/// Plans kept in memory, for one account at a time.
class MemoryPlanStore implements PlanStore {
  String? who;
  PlanCache? cache;

  @override
  Future<PlanCache?> read(String who) async => who == this.who ? cache : null;

  @override
  Future<void> write(String who, PlanCache cache) async {
    this.who = who;
    this.cache = cache;
  }

  @override
  Future<void> clear() async {
    who = null;
    cache = null;
  }
}

/// No trips on the server.
MockTrips quietTrips() {
  final t = MockTrips();
  when(t.list).thenAnswer((_) async => []);
  return t;
}

MockFriends quietFriends() {
  final f = MockFriends();
  when(f.me).thenAnswer((_) async => const Me(name: 'Đạt', friendCode: 'K'));
  when(f.relations).thenAnswer((_) async => Relations.empty);
  return f;
}

const testConfig = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
);

/// A signed-in (or not) auth fake: `getAccessToken` answers [token].
MockAuth fakeAuth({String? token = 't'}) {
  final a = MockAuth();
  when(a.getAccessToken).thenAnswer((_) async => token);
  when(a.account).thenAnswer((_) async => subOf(token ?? ''));
  when(a.logout).thenAnswer((_) async {});
  when(() => a.canReset).thenReturn(false);
  when(a.passwordInfo).thenAnswer((_) async => const PasswordInfo(has: true));
  return a;
}

/// The phone's Keychain / Keystore, in memory: outlives the app.
class MemorySessions implements SessionStore {
  MemorySessions([this.s]);
  Session? s;
  @override
  Future<Session?> load() async => s;
  @override
  Future<void> save(Session? next) async => s = next;
}

List<Override> baseOverrides({
  required AuthRepository auth,
  MockTrack? track,
  MockShares? shares,
  MockFriends? friends,
  MockTrips? trips,
  PinsRepository? pins,
  MockPlans? plans,
  MemoryPlanStore? planStore,
  MockStores? stores,
  MemoryStoresCache? storesCache,
  Future<void> Function()? forgetStoreLogins,
  MemoryPrefs? prefs,
  MemoryTrackerStore? trackerStore,
  FakeTripChannel? trip,
  Stream<bool>? charging,
  bool fakeTracker = true,
  bool Function()? powerSaving,
  bool Function()? gpsMayStart,
  bool Function()? onScreen,
  Future<Fix?> Function()? phoneRead,
  PushService? push,
  FakePhone? phone,
  FakeNotice? notice,
  AppConfig config = testConfig,
  PlayUpdates? playUpdates,
  UploadStore? uploads,
  FakeUploadChannel? uploadChannel,
  FakeSenseChannel? sense,
}) => [
  senseChannelProvider.overrideWithValue(sense ?? FakeSenseChannel()),
  phoneRepositoryProvider.overrideWithValue(phone ?? FakePhone()),
  noticeChannelProvider.overrideWithValue(notice ?? FakeNotice()),
  // Play updates: never the real plugin; no update offered.
  playUpdatesProvider.overrideWithValue(playUpdates ?? FakePlayUpdates()),
  updateStoreProvider.overrideWithValue(MemoryUpdateStore()),
  // Push: never the real Firebase plugin.
  pushServiceProvider.overrideWithValue(push ?? const NoPushService()),
  gpsMayStartProvider.overrideWithValue(() => gpsMayStart?.call() ?? true),
  onScreenProvider.overrideWithValue(() => onScreen?.call() ?? true),
  // The map's own GPS: off unless a test gives one (never the real plugin).
  phoneReadProvider.overrideWithValue(phoneRead ?? () async => null),
  powerSavingProvider.overrideWithValue(
    () async => powerSaving?.call() ?? false,
  ),
  tripChannelProvider.overrideWithValue(trip ?? FakeTripChannel()),
  chargingProvider.overrideWithValue(charging ?? const Stream.empty()),
  appConfigProvider.overrideWithValue(config),
  authRepositoryProvider.overrideWithValue(auth),
  prefsProvider.overrideWithValue(prefs ?? MemoryPrefs()),
  if (track != null) trackRepositoryProvider.overrideWithValue(track),
  if (shares != null) sharesRepositoryProvider.overrideWithValue(shares),
  friendsRepositoryProvider.overrideWithValue(friends ?? quietFriends()),
  tripsRepositoryProvider.overrideWithValue(trips ?? quietTrips()),
  pinsRepositoryProvider.overrideWithValue(pins ?? quietPins()),
  uploadStoreProvider.overrideWith((_) async => uploads ?? MemoryUploadStore()),
  uploadChannelProvider.overrideWithValue(uploadChannel ?? FakeUploadChannel()),
  plansRepositoryProvider.overrideWithValue(plans ?? quietPlans()),
  planStoreProvider.overrideWithValue(planStore ?? MemoryPlanStore()),
  storesRepositoryProvider.overrideWithValue(stores ?? quietStores()),
  storesCacheProvider.overrideWithValue(storesCache ?? MemoryStoresCache()),
  forgetStoreLoginsProvider.overrideWithValue(forgetStoreLogins ?? () async {}),
  nearbyStoreProvider.overrideWithValue(MemoryNearbyStore()),
  trackerStoreProvider.overrideWithValue(trackerStore ?? MemoryTrackerStore()),
  if (fakeTracker) trackerControllerProvider.overrideWith(FakeTracker.new),
];

/// A tall test screen, so long lazy lists build every row.
void tallView(WidgetTester t) {
  t.view
    ..physicalSize = const Size(1080, 6000)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

/// Pumps in real time until [f] matches: for what goes through real files, however long they take.
Future<void> pumpUntil(
  WidgetTester t,
  Finder f, [
  Matcher matcher = findsOneWidget,
]) async {
  final waited = Stopwatch()..start();
  while (!matcher.matches(f, {}) && waited.elapsed.inSeconds < 20) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
  }
  expect(f, matcher);
}

/// Leaves the page showing [T], as Android's back does, whatever it is still busy with.
Future<void> closeSheet<T extends Widget>(WidgetTester t) async {
  Navigator.of(
    t.element(find.byType(T)),
  ).pushReplacement(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
  await t.pumpAndSettle();
  expect(find.byType(T), findsNothing);
}

/// Google Play's in-app updates without the plugin: [update] is what Play offers (null: none), [answer] how its box
/// ends. Counts the calls.
class FakePlayUpdates implements PlayUpdates {
  FakePlayUpdates({this.update, this.answer = UpdateAnswer.done});

  PlayUpdate? update;
  UpdateAnswer answer;
  int checks = 0;
  int flexibles = 0;
  int immediates = 0;
  int installs = 0;

  @override
  Future<PlayUpdate?> check() async {
    checks++;
    return update;
  }

  @override
  Future<UpdateAnswer> startFlexible() async {
    flexibles++;
    return answer;
  }

  @override
  Future<UpdateAnswer> startImmediate() async {
    immediates++;
    return answer;
  }

  @override
  Future<void> install() async => installs++;
}

class MemoryUpdateStore implements UpdateStore {
  ({int versionCode, DateTime at})? value;

  @override
  Future<({int versionCode, DateTime at})?> declined() async => value;

  @override
  Future<void> saveDeclined(int versionCode, DateTime at) async =>
      value = (versionCode: versionCode, at: at);
}
