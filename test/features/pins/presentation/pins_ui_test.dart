import 'dart:async';

import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/data/upload_store.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/add_pin_sheet.dart';
import 'package:findme/features/pins/presentation/pin_layer.dart';
import 'package:findme/features/pins/presentation/pin_sheet.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' show LocationPermission;
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

const ready = PinMedia(
  id: 'm1',
  kind: 'image',
  status: 'ready',
  thumb: 't.webp',
  display: 'd.webp',
);
const waiting = PinMedia(id: 'm2', kind: 'video', status: 'processing');

Pin pin({String id = 'a', String? sub, List<PinMedia>? media}) => Pin(
  id: id,
  lat: 21.0285, // where the map opens
  lon: 105.8542,
  name: 'Hồ Gươm',
  createdAt: '2026-11-10T05:00:00.000Z',
  sub: sub,
  media: media ?? const [ready],
);

class FakePicker implements PinPicker {
  List<PinFile> next = const [PinFile('p', 'a.jpg')];
  final used = <String>[];
  @override
  Future<List<PinFile>> photo() async {
    used.add('photo');
    return next;
  }

  @override
  Future<PinFile?> image({double? maxSide}) async => next.firstOrNull;
}

class FakeGeo implements GeoApi {
  FakeGeo({
    this.service = true,
    this.permission = LocationPermission.whileInUse,
    this.at,
    this.error = false,
  });

  final bool service;
  final LocationPermission permission;

  /// null and no error: never answers.
  final Spot? at;
  final bool error;
  int asked = 0;

  @override
  Future<bool> serviceOn() async => service;
  @override
  Future<LocationPermission> permissionNow() async => permission;
  @override
  Future<LocationPermission> askPermission() async {
    asked++;
    return permission;
  }

  @override
  Future<Spot> position() {
    if (error) return Future.error(Exception('gps'));
    return at == null ? Completer<Spot>().future : Future.value(at);
  }
}

class FakeSignedIn extends AuthController {
  @override
  AuthPhase build() => AuthPhase.signedIn;
  void leave() => state = AuthPhase.signedOut;
}

const PinInput _input = (lat: 0.0, lon: 0.0, name: null, note: null);

Widget host(
  Widget child,
  MockPins pins, {
  List<Override> more = const [],
  UploadStore? store,
  String? who,
}) {
  final auth = fakeAuth();
  if (who != null) when(auth.account).thenAnswer((_) async => who);
  return ProviderScope(
    overrides: [
      ...baseOverrides(auth: auth, pins: pins, uploads: store),
      ...more,
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_input);
    registerFallbackValue(const <PinFile>[]);
  });

  group('PinsController', () {
    ProviderContainer container(MockPins pins) {
      final c = ProviderContainer(
        overrides: [
          ...baseOverrides(auth: fakeAuth(), pins: pins),
          authControllerProvider.overrideWith(FakeSignedIn.new),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('a failed read keeps the bubbles', () async {
      final pins = quietPins();
      when(pins.openPins).thenAnswer((_) async => [pin()]);
      final c = container(pins);
      c.read(pinsControllerProvider);
      await c.read(pinsControllerProvider.notifier).refresh();
      expect(c.read(pinsControllerProvider), hasLength(1));
      when(pins.openPins).thenAnswer((_) async => null);
      await c.read(pinsControllerProvider.notifier).refresh();
      expect(c.read(pinsControllerProvider), hasLength(1));
    });

    test('signing out empties them, and a late read cannot refill', () async {
      final pins = quietPins();
      final gate = Completer<List<Pin>?>();
      when(pins.openPins).thenAnswer((_) => gate.future);
      final c = container(pins);
      final sub = c.listen(pinsControllerProvider, (_, _) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      (c.read(authControllerProvider.notifier) as FakeSignedIn).leave();
      await Future<void>.delayed(Duration.zero);
      gate.complete([pin()]);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(pinsControllerProvider), isEmpty);
    });
  });

  group('bubbles on the map', () {
    testWidgets('one pin opens; two together show the count', (t) async {
      Pin? opened;
      await t.pumpWidget(
        host(
          MapView(
            points: const [],
            stops: const [],
            showTiles: false,
            pins: [pin()],
            onPin: (p) => opened = p,
          ),
          quietPins(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Xem ảnh'));
      expect(opened?.id, 'a');

      await t.pumpWidget(
        host(
          MapView(
            points: const [],
            stops: const [],
            showTiles: false,
            pins: [
              pin(),
              pin(id: 'b'),
            ],
          ),
          quietPins(),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
    });

    Future<void> draw(WidgetTester t, List<Pin> pins) async {
      await t.pumpWidget(
        host(
          MapView(
            points: const [],
            stops: const [],
            showTiles: false,
            pins: pins,
          ),
          quietPins(),
        ),
      );
      await t.pumpAndSettle();
    }

    Color? ring(WidgetTester t) =>
        ((t
                            .widgetList<DecoratedBox>(
                              find.descendant(
                                of: find.byType(PinBubbles),
                                matching: find.byType(DecoratedBox),
                              ),
                            )
                            .first
                            .decoration
                        as BoxDecoration)
                    .border!
                as Border)
            .top
            .color;

    testWidgets("a friend's bubble has their colour, yours stays white", (
      t,
    ) async {
      await draw(t, [pin(sub: 'f1')]);
      expect(ring(t), friendColor('f1'));
      await draw(t, [pin()]);
      expect(ring(t), Colors.white);
    });

    testWidgets('a photo on its way: a ring that fills up; refused: a mark', (
      t,
    ) async {
      Pin local(LocalState state) => pin(
        media: [
          PinMedia(
            id: 'l',
            kind: 'image',
            status: 'local',
            local: LocalPhoto(path: 'x.jpg', state: state),
          ),
        ],
      );
      await draw(t, [local(LocalState.sending)]);
      double? shown() => t
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value;
      expect(shown(), 0);
      ProviderScope.containerOf(t.element(find.byType(PinBubbles)))
          .read(uploadProgressProvider.notifier)
          .at(0.4);
      await t.pump();
      expect(shown(), 0.4);
      await draw(t, [local(LocalState.refused)]);
      expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    });

    testWidgets('a bubble with a shared photo shows 💗', (t) async {
      const shared = PinMedia(
        id: 's',
        kind: 'image',
        status: 'ready',
        thumb: 't',
        shared: true,
      );
      await draw(t, [pin()]);
      expect(find.text('💗'), findsNothing);
      await draw(t, [
        pin(media: [shared]),
      ]);
      expect(find.text('💗'), findsOneWidget);
    });
  });

  group('AddPinSheet', () {
    late FakePicker picker;
    const stop = Stop(
      name: 'Hồ Gươm',
      lat: 21.03,
      lon: 105.78,
      start: 'S',
      end: 'E',
      seconds: 60,
    );
    const atStop = FixOk(21.03, 105.78);
    const farAway = FixOk(10.77, 106.70);

    late MemoryUploadStore store;
    setUp(() {
      picker = FakePicker();
      store = MemoryUploadStore();
    });

    Widget sheet(
      MockPins pins, {
      required List<Fix> fixes,
      VoidCallback? onAdded,
      void Function(double, double)? onSpot,
    }) => host(
      AddPinSheet(
        stops: const [stop],
        onSpot: onSpot ?? (_, _) {},
        onAdded: onAdded ?? () {},
        onClose: () {},
      ),
      pins,
      store: store,
      who: 'a',
      more: [
        pinPickerProvider.overrideWithValue(picker),
        pinFixProvider.overrideWithValue(() async => fixes.removeAt(0)),
      ],
    );

    String nameText(WidgetTester t) =>
        t.widget<TextField>(find.byKey(const Key('pinName'))).controller!.text;

    testWidgets('denied: says why, no camera, no pin', (t) async {
      tallView(t);
      final pins = quietPins();
      await t.pumpWidget(sheet(pins, fixes: [const FixDenied()]));
      await t.pump();
      expect(find.textContaining('Cần quyền vị trí'), findsOneWidget);
      expect(find.text('Chụp ảnh'), findsNothing);
      expect(store.all, isEmpty);
    });

    testWidgets('failed: retry asks again', (t) async {
      tallView(t);
      final spots = <(double, double)>[];
      await t.pumpWidget(
        sheet(
          quietPins(),
          fixes: [const FixFailed('silent'), atStop],
          onSpot: (lat, lon) => spots.add((lat, lon)),
        ),
      );
      await t.pump();
      expect(
        find.text('Chưa lấy được vị trí, thử lại nhé (silent)'),
        findsOneWidget,
      );
      expect(find.text('Chụp ảnh'), findsNothing);
      await t.tap(find.text('Thử lại'));
      await t.pump();
      expect(spots, [(21.03, 105.78)]);
      expect(find.text('Chụp ảnh'), findsOneWidget);
    });

    testWidgets('near a stop: named from it, no /place-name', (t) async {
      tallView(t);
      final pins = quietPins();
      await t.pumpWidget(sheet(pins, fixes: [atStop]));
      await t.pump();
      expect(nameText(t), 'Hồ Gươm');
      verifyNever(() => pins.placeName(any(), any()));
    });

    testWidgets('no stop near: named from /place-name', (t) async {
      tallView(t);
      final pins = quietPins();
      when(() => pins.placeName(10.77, 106.70))
          .thenAnswer((_) async => 'Chợ Bến Thành');
      await t.pumpWidget(sheet(pins, fixes: [farAway]));
      await t.pump();
      await t.pump();
      expect(nameText(t), 'Chợ Bến Thành');
    });

    testWidgets('a typed name beats a late place name and is sent', (t) async {
      tallView(t);
      final pins = quietPins();
      final late = Completer<String>();
      when(() => pins.placeName(any(), any())).thenAnswer((_) => late.future);
      await t.pumpWidget(sheet(pins, fixes: [farAway]));
      await t.pump();
      await t.enterText(find.byKey(const Key('pinName')), 'Nhà');
      late.complete('Chợ Bến Thành');
      await t.pump();
      expect(nameText(t), 'Nhà');
      await t.tap(find.text('Chụp ảnh'));
      await t.pump();
      final sent = store.all.single;
      expect((sent.placeName, sent.lat, sent.lon), ('Nhà', 10.77, 106.70));
    });

    testWidgets('camera only: no video, no gallery', (t) async {
      tallView(t);
      await t.pumpWidget(sheet(quietPins(), fixes: [atStop]));
      await t.pump();
      expect(find.text('Chụp ảnh ở đây'), findsOneWidget);
      expect(find.text('🎥 Quay video'), findsNothing);
      expect(find.text('🖼️ Chọn từ máy'), findsNothing);
    });

    testWidgets('picking nothing uploads nothing', (t) async {
      tallView(t);
      final pins = quietPins();
      picker.next = const [];
      await t.pumpWidget(sheet(pins, fixes: [atStop]));
      await t.pump();
      await t.tap(find.text('Chụp ảnh'));
      await t.pump();
      expect(store.all, isEmpty);
    });

    testWidgets('closes as soon as the phone has the photo, before it is '
        'sent', (t) async {
      tallView(t);
      final pins = quietPins();
      when(() => pins.createPin(any()))
          .thenAnswer((_) => Completer<Pin>().future);
      var added = 0;
      await t.pumpWidget(sheet(pins, fixes: [atStop], onAdded: () => added++));
      await t.pump();
      await t.tap(find.text('Chụp ảnh'));
      await t.pump();
      await t.pump();
      expect(added, 1);
      expect(store.all, hasLength(1));
    });

    testWidgets('the phone cannot keep it: says so and stays open', (t) async {
      tallView(t);
      store.full = true;
      var added = 0;
      await t.pumpWidget(
        sheet(quietPins(), fixes: [atStop], onAdded: () => added++),
      );
      await t.pump();
      await t.tap(find.text('Chụp ảnh'));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Máy chưa giữ được ảnh'), findsOneWidget);
      expect(added, 0);
      store.full = false;
      await t.tap(find.text('Chụp ảnh')); // and can be tried again
      await t.pump();
      await t.pump();
      expect(added, 1);
    });
  });

  group('where you are', () {
    test('geoMessage says why', () {
      expect(
        geoMessage(const FixDenied()),
        'Cần quyền vị trí để ghim ảnh ở đây. Bật quyền Vị trí cho Find Me trong Cài đặt của máy nhé.',
      );
      expect(
        geoMessage(const FixFailed('off')),
        'Chưa lấy được vị trí, thử lại nhé (off)',
      );
      expect(geoMessage(const FixOk(1, 2)), isNull);
    });

    test('location service off is a failure, not a denial', () async {
      final f = await currentFix(FakeGeo(service: false));
      expect(f, isA<FixFailed>().having((f) => f.reason, 'reason', 'off'));
    });

    test('refused after asking is denied', () async {
      final geo = FakeGeo(permission: LocationPermission.denied);
      expect(await currentFix(geo), isA<FixDenied>());
      expect(geo.asked, 1);
      expect(
        await currentFix(FakeGeo(permission: LocationPermission.deniedForever)),
        isA<FixDenied>(),
      );
    });

    test('a position is ok; an error or silence fails', () async {
      final ok = await currentFix(FakeGeo(at: (lat: 1, lon: 2)));
      expect(ok, isA<FixOk>().having((f) => (f.lat, f.lon), 'at', (1.0, 2.0)));
      expect(
        await currentFix(FakeGeo(error: true)),
        isA<FixFailed>().having((f) => f.reason, 'reason', 'error'),
      );
      expect(
        await currentFix(FakeGeo(), deadline: Duration.zero),
        isA<FixFailed>().having((f) => f.reason, 'reason', 'silent'),
      );
    });
  });

  group('PinSheet', () {
    Widget sheet(
      Pin p,
      MockPins pins, {
      String? by,
      VoidCallback? onClose,
      List<Override> more = const [],
      UploadStore? store,
      String who = 'a',
    }) => host(
      PinSheet(pin: p, by: by, onClose: onClose ?? () {}),
      pins,
      more: more,
      store: store,
      who: who,
    );

    testWidgets('own photo: the switch flips and calls setShared', (t) async {
      tallView(t);
      final pins = quietPins();
      when(() => pins.setShared('m1', shared: true)).thenAnswer((_) async {});
      await t.pumpWidget(sheet(pin(), pins));
      await t.pump();
      expect(
        find.text('Ảnh bật Chia sẻ: bạn bè và link có “Ảnh” đều thấy.'),
        findsOneWidget,
      );
      final sw = find.bySemanticsLabel('Chia sẻ');
      expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
      await t.tap(sw);
      await t.pump();
      verify(() => pins.setShared('m1', shared: true)).called(1);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    testWidgets('a refused flip goes back and says so', (t) async {
      tallView(t);
      final pins = quietPins();
      when(() => pins.setShared(any(), shared: any(named: 'shared')))
          .thenThrow(Exception('x'));
      await t.pumpWidget(sheet(pin(), pins));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Chia sẻ'));
      await t.pump();
      expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text('Chưa làm được, thử lại sau chút nhé.'), findsOneWidget);
    });

    testWidgets('videos get no switch', (t) async {
      tallView(t);
      const video = PinMedia(
        id: 'v',
        kind: 'video',
        status: 'ready',
        thumb: 't',
      );
      await t.pumpWidget(sheet(pin(media: [video]), quietPins()));
      await t.pump();
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets("a friend's pin is look-only", (t) async {
      tallView(t);
      await t.pumpWidget(sheet(pin(sub: 'f1'), quietPins(), by: 'Mai'));
      await t.pump();
      expect(find.textContaining('Ảnh của Mai · '), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.bySemanticsLabel('Chụp thêm ảnh'), findsNothing);
      expect(find.text('Xoá'), findsNothing);
    });

    testWidgets('add more uses the camera', (t) async {
      tallView(t);
      final pins = quietPins();
      final store = MemoryUploadStore();
      final picker = FakePicker();
      await t.pumpWidget(
        sheet(
          pin(),
          pins,
          store: store,
          more: [pinPickerProvider.overrideWithValue(picker)],
        ),
      );
      await t.pump();
      await t.tap(find.bySemanticsLabel('Chụp thêm ảnh'));
      await t.pump();
      expect(picker.used, ['photo']);
      expect((store.all.single.pinId, store.all.single.ownPin), ('a', false));
    });

    group('a photo still on the phone', () {
      Pin withLocal(LocalState state, {String? problem, String id = 'a'}) =>
          pin(
            id: id,
            media: [
              PinMedia(
                id: 'p1',
                kind: 'image',
                status: 'local',
                local: LocalPhoto(
                  path: 'x.jpg',
                  state: state,
                  problem: problem,
                ),
              ),
            ],
          );
      PendingPhoto photo({String? problem}) => PendingPhoto(
        id: 'p1',
        who: 'a',
        path: 'x.jpg',
        name: 'x.jpg',
        takenAt: 'T',
        lat: 1,
        lon: 2,
        problem: problem,
      );

      testWidgets('on its way: says it can be closed; nothing to share or '
          'delete on the server yet', (t) async {
        tallView(t);
        await t.pumpWidget(
          sheet(withLocal(LocalState.sending, id: 'local:p1'), quietPins()),
        );
        await t.pump();
        expect(find.textContaining('Đang gửi ảnh'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(find.text('Xoá'), findsNothing);
        expect(find.bySemanticsLabel('Chụp thêm ảnh'), findsNothing);
        expect(find.text('Thử lại'), findsNothing);
      });

      testWidgets('no connection: says it goes on by itself', (t) async {
        tallView(t);
        await t.pumpWidget(sheet(withLocal(LocalState.waiting), quietPins()));
        await t.pump();
        expect(find.textContaining('chờ mạng'), findsOneWidget);
        expect(find.text('Xoá'), findsOneWidget); // the pin itself is there
      });

      testWidgets('refused: why, and try again', (t) async {
        tallView(t);
        final store = MemoryUploadStore()..all.add(photo(problem: 'quota'));
        final pins = quietPins();
        when(() => pins.createPin(any()))
            .thenAnswer((_) => Completer<Pin>().future);
        await t.pumpWidget(
          sheet(
            withLocal(LocalState.refused, problem: 'quota'),
            pins,
            store: store,
            more: [authControllerProvider.overrideWith(FakeSignedIn.new)],
          ),
        );
        ProviderScope.containerOf(t.element(find.byType(PinSheet)))
            .listen(uploadsControllerProvider, (_, _) {});
        await t.pump();
        await t.pump();
        expect(find.text(uploadMessage(413, 'quota')), findsOneWidget);
        await t.tap(find.text('Thử lại'));
        await t.pump();
        await t.pump();
        expect(store.all.single.problem, isNull);
        verify(() => pins.createPin(any())).called(1);
      });

      testWidgets('discard asks first', (t) async {
        tallView(t);
        final store = MemoryUploadStore()..all.add(photo(problem: 'quota'));
        await t.pumpWidget(
          sheet(
            withLocal(LocalState.refused, problem: 'quota', id: 'local:p1'),
            quietPins(),
            store: store,
            more: [authControllerProvider.overrideWith(FakeSignedIn.new)],
          ),
        );
        ProviderScope.containerOf(t.element(find.byType(PinSheet)))
            .listen(uploadsControllerProvider, (_, _) {});
        await t.pump();
        await t.tap(find.text('Bỏ ảnh này'));
        await t.pumpAndSettle();
        await t.tap(find.text('Thôi'));
        await t.pumpAndSettle();
        expect(store.all, hasLength(1));
        await t.tap(find.text('Bỏ ảnh này'));
        await t.pumpAndSettle();
        await t.tap(find.text('Bỏ ảnh này').last);
        await t.pumpAndSettle();
        expect(store.all, isEmpty);
      });
    });

    testWidgets('shows the name, the date and a tile per file', (t) async {
      await t.pumpWidget(sheet(pin(media: [ready, waiting]), quietPins()));
      await t.pump();
      expect(find.text('Hồ Gươm'), findsOneWidget);
      expect(find.textContaining('2 ảnh/video'), findsOneWidget);
      expect(find.bySemanticsLabel('Xem ảnh'), findsOneWidget);
      expect(find.bySemanticsLabel('Xem video'), findsOneWidget);
      expect(find.bySemanticsLabel('Chụp thêm ảnh'), findsOneWidget);
    });

    testWidgets('delete asks first, then closes', (t) async {
      tallView(t); // the switches make the sheet taller than the test screen
      final pins = quietPins();
      when(() => pins.deletePin('a')).thenAnswer((_) async {});
      var closed = 0;
      await t.pumpWidget(sheet(pin(), pins, onClose: () => closed++));
      await t.pump();
      await t.tap(find.text('Xoá'));
      await t.pumpAndSettle();
      await t.tap(find.text('Thôi'));
      await t.pumpAndSettle();
      verifyNever(() => pins.deletePin(any()));
      await t.tap(find.text('Xoá'));
      await t.pumpAndSettle();
      await t.tap(find.text('Xoá').last); // the dialog's, over the sheet's
      await t.pumpAndSettle();
      verify(() => pins.deletePin('a')).called(1);
      expect(closed, 1);
    });

    testWidgets('closed before the delete ends: the pin still goes', (t) async {
      tallView(t);
      final pins = quietPins();
      final deleted = Completer<void>();
      when(pins.openPins).thenAnswer((_) async => [pin()]);
      when(() => pins.deletePin('a')).thenAnswer((_) => deleted.future);
      await t.pumpWidget(sheet(pin(), pins));
      final c = ProviderScope.containerOf(t.element(find.byType(PinSheet)))
        ..listen(pinsControllerProvider, (_, _) {})
        ..read(authControllerProvider);
      await t.pumpAndSettle();
      expect(c.read(pinsControllerProvider), hasLength(1));
      await t.tap(find.text('Xoá'));
      await t.pumpAndSettle();
      await t.tap(find.text('Xoá').last);
      await t.pumpAndSettle();
      await closeSheet<PinSheet>(t);
      when(pins.openPins).thenAnswer((_) async => []);
      deleted.complete();
      await t.pump();
      expect(c.read(pinsControllerProvider), isEmpty);
    });

    testWidgets('a photo opens full screen and closes', (t) async {
      await t.pumpWidget(sheet(pin(), quietPins()));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Xem ảnh'));
      await t.pumpAndSettle();
      expect(find.text('✕'), findsNWidgets(2));
      await t.tap(find.text('✕').last);
      await t.pumpAndSettle();
      expect(find.text('✕'), findsOneWidget);
    });
  });
}
