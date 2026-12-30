import 'dart:async';

import 'package:findme/app.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/calls/call_boot.dart';
import 'package:findme/features/calls/data/call_channel.dart';
import 'package:findme/features/calls/data/call_media.dart';
import 'package:findme/features/calls/data/call_wire.dart';
import 'package:findme/features/calls/data/calls_repository.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:findme/features/calls/presentation/call_panel.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/friends/presentation/friends_sheet.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fakes.dart';
import '../../helpers/push_fakes.dart';
import 'call_fakes.dart';

class MockCalls extends Mock implements CallsRepository;

const cfg = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  mqttUrl: 'wss://mqtt.test',
);
const viewer = CallPerson.link('L', 'Bà ngoại', name: 'Lan');

void main() {
  setUpAll(() => registerFallbackValue(const DateRange(from: '', to: '')));

  late MockCalls calls;
  late FakeCallChannel channel;
  late FakePushService push;
  late MockShares shares;
  late List<FakeWire> wires;
  late List<FakeMedia> medias;
  late MockFriends friends;
  var on = true;

  setUp(() {
    on = true;
    calls = MockCalls();
    channel = FakeCallChannel();
    push = FakePushService();
    shares = MockShares();
    friends = MockFriends();
    wires = [];
    medias = [];
    when(() => calls.join(any())).thenAnswer((_) async => joinOf(viewer));
    when(() => calls.ringFriend(any())).thenAnswer(
      (_) async => (id: 'c1', pass: 'p', ring: const Duration(seconds: 45)),
    );
  });

  List<Override> overrides({MockAuth? auth}) {
    when(friends.me).thenAnswer(
      (_) async => Me(name: 'Đạt', friendCode: 'K7QM-3XPA', calls: on),
    );
    when(friends.relations).thenAnswer(
      (_) async => const Relations(
        friends: [Friend(id: 'binh', name: 'Bình', since: 'A')],
      ),
    );
    final pins = quietPins();
    when(pins.pinGrant).thenAnswer((_) async => null);
    final track = MockTrack();
    stubFetch(track, (_) async => Track.empty);
    return [
      ...baseOverrides(
        auth: auth ?? fakeAuth(),
        track: track,
        friends: friends,
        shares: shares,
        config: cfg,
        push: push,
        pins: pins,
      ),
      callsRepositoryProvider.overrideWithValue(calls),
      callChannelProvider.overrideWithValue(channel),
      callWireProvider.overrideWithValue(() {
        final w = FakeWire();
        wires.add(w);
        return w;
      }),
      callMediaProvider.overrideWithValue(() {
        final m = FakeMedia();
        medias.add(m);
        return m;
      }),
    ];
  }

  Future<ProviderContainer> pumpApp(WidgetTester t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: const FindMeApp(showTiles: false),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    return ProviderScope.containerOf(
      t.element(find.byType(MapScreen, skipOffstage: false)),
    );
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('a friend: rings, talks, folds to a tab, hangs up', (t) async {
    tallView(t);
    final c = await pumpApp(t);
    unawaited(FriendsSheet.open(t.element(find.byType(MapScreen))));
    await settle(t);
    await t.tap(find.bySemanticsLabel('Gọi Bình'));
    await settle(t);
    expect(find.byType(CallPanel), findsOneWidget);
    expect(find.text('Đang gọi…'), findsOneWidget);
    verify(() => calls.ringFriend('binh')).called(1);
    wires.single.say(const CallRings());
    await settle(t);
    expect(find.text('Đang đổ chuông…'), findsOneWidget);
    expect(channel.calls.last, isNot('tone false'));
    expect(channel.calls, contains('tone true'));
    wires.single.say(
      const CallAccept(sdp: 'o', ice: [relay], pass: 'long', exp: 1),
    );
    await settle(t);
    medias.single.sound(CallSound.up);
    await settle(t);
    expect(channel.calls, containsAllInOrder(['tone true', 'tone false']));
    expect(channel.calls.last, 'talking Bình');
    expect(find.text('0:00'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Tắt micro'));
    await settle(t);
    expect(find.bySemanticsLabel('Bật micro'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Loa ngoài'));
    await settle(t);
    expect(medias.single.log, containsAll(['mute true', 'speaker true']));

    // It stands beside the app, not over it; folded away, the call goes on.
    expect(t.getSize(find.byType(CallPanel)).width, lessThan(300));
    await t.tap(find.bySemanticsLabel('Thu nhỏ'));
    await settle(t);
    expect(find.byType(CallPanel), findsNothing);
    expect(wires.single.closed, isFalse);
    await t.tap(find.text('Hiện trên bản đồ')); // the sheet still answers
    await settle(t);
    await t.tap(find.bySemanticsLabel('Về cuộc gọi'));
    await settle(t);
    expect(find.byType(CallPanel), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Kết thúc'));
    await settle(t);
    expect(find.text('Cuộc gọi đã kết thúc'), findsOneWidget);
    expect(channel.calls.last, 'ended');
    await t.pump(CallsController.endShown);
    await settle(t);
    expect(find.byType(CallPanel), findsNothing);
    expect(c.read(callsControllerProvider), isNull);
    await end(t);
  });

  testWidgets('no button when the server has no calls', (t) async {
    tallView(t);
    on = false;
    await pumpApp(t);
    unawaited(FriendsSheet.open(t.element(find.byType(MapScreen))));
    await settle(t);
    expect(find.text('Bình'), findsOneWidget);
    expect(find.bySemanticsLabel('Gọi Bình'), findsNothing);
    await end(t);
  });

  testWidgets('someone on a link rings: picked up through the relay only', (
    t,
  ) async {
    await pumpApp(t);
    channel.say(CallAct.ring, aRing(label: 'Bà ngoại'));
    await settle(t);
    expect(find.text('Lan'), findsOneWidget);
    expect(find.text('🔗 Bà ngoại'), findsOneWidget);
    expect(find.text('đang gọi cho bạn'), findsOneWidget);
    // The push plugin hands the same ring over once more: still one call.
    push.shown.add(PushNote(kind: PushKind.call, ring: aRing()));
    await settle(t);
    expect(wires, hasLength(1));
    channel.say(CallAct.answer, aRing(label: 'Bà ngoại'));
    await settle(t);
    expect(medias.single.relayOnly, isTrue);
    expect(channel.calls, contains('over missed:false'));
    expect(wires.single.kinds, ['hi', 'ring', 'accept']);
    channel.say(CallAct.hangUp);
    await settle(t);
    expect(wires.single.kinds.last, 'bye');
    await end(t);
  });

  testWidgets('declining from the panel, and closing the link to calls', (
    t,
  ) async {
    when(() => shares.edit('L', calls: false)).thenAnswer(
      (_) async => const Share(
        id: 'L',
        label: 'Bà ngoại',
        createdAt: 'A',
        expiresAt: 'B',
      ),
    );
    await pumpApp(t);
    channel.say(CallAct.ring, aRing(label: 'Bà ngoại'));
    await settle(t);
    await t.tap(find.text('Tắt cuộc gọi từ link này'));
    await settle(t);
    verify(() => shares.edit('L', calls: false)).called(1);
    expect(wires.single.kinds.last, 'no');
    expect(find.text('Link này không gọi được cho bạn nữa.'), findsOneWidget);
    await end(t);
  });

  testWidgets('a second ring during a call hears busy', (t) async {
    await pumpApp(t);
    channel.say(CallAct.ring, aRing());
    await settle(t);
    channel.say(CallAct.answer, aRing());
    await settle(t);
    channel.say(CallAct.ring, aRing(id: 'u' * 60));
    await settle(t);
    expect(wires, hasLength(2));
    expect(wires.last.sent.last.toJson(), {'k': 'no', 'r': 'busy'});
    expect(wires.first.closed, isFalse);
    expect(medias.last.log, isEmpty);
    await t.pump(const Duration(seconds: 2));
    await end(t);
  });

  testWidgets('answered before the app was open: goes straight on', (t) async {
    channel.waiting = (act: CallAct.answer, ring: aRing());
    await pumpApp(t);
    await settle(t);
    expect(find.byType(CallPanel), findsOneWidget);
    expect(wires.single.kinds, ['hi', 'ring', 'accept']);
    await end(t);
  });

  testWidgets('no microphone: says so, with the way to the settings', (
    t,
  ) async {
    await pumpApp(t);
    channel.say(CallAct.ring, aRing());
    await settle(t);
    medias.single.allowed = false;
    await t.tap(find.bySemanticsLabel('Nghe máy'));
    await settle(t);
    expect(find.text('Mở cài đặt'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Đóng'));
    await settle(t);
    expect(find.byType(CallPanel), findsNothing);
    await end(t);
  });

  group('with the app closed', () {
    Future<ProviderContainer> boot() async {
      final auth = fakeAuth();
      when(auth.account).thenAnswer((_) async => 'me');
      final c = await ringHeadless(overrides(auth: auth));
      addTearDown(c.dispose);
      await Future<void>.delayed(Duration.zero);
      return c;
    }

    test('tells the caller it rings; they give up: a missed call', () async {
      channel.waiting = (act: CallAct.ring, ring: aRing());
      await boot();
      expect(wires.single.kinds, ['hi', 'ring']);
      wires.single.say(const CallBye());
      expect(channel.calls, ['over missed:true']);
      expect(medias.single.log, isEmpty);
    });

    test(
      'Decline: over only when the caller has had time to hear it',
      () async {
        channel.waiting = (act: CallAct.ring, ring: aRing());
        await boot();
        channel.say(CallAct.decline);
        expect(wires.single.kinds.last, 'no');
        expect(channel.calls, isEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 1700));
        expect(channel.calls, ['over missed:false']);
      },
    );

    test('nobody signed in, or nothing rings', () async {
      await boot();
      expect(wires, isEmpty);
      channel.waiting = (act: CallAct.ring, ring: aRing());
      final c = await ringHeadless([
        ...baseOverrides(auth: signedOut(), config: cfg),
        callChannelProvider.overrideWithValue(channel),
      ]);
      addTearDown(c.dispose);
      expect(channel.calls, ['over missed:false']);
    });
  });
}

MockAuth signedOut() {
  final a = fakeAuth(token: null);
  when(a.account).thenAnswer((_) async => null);
  return a;
}
