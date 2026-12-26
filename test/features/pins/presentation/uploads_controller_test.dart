import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/data/upload_store.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:findme/features/pins/upload_boot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

/// Look Back, as far as uploads go: pins, half-sent uploads, and photos that arrived. Outlives the app.
class LookBack extends Mock implements PinsRepository {
  final pins = <String, List<String>>{};
  final sizes = <String, int>{}; // address -> bytes it has
  final log = <String>[];
  int _n = 0;

  /// What the next calls meet: null = fine.
  Exception? trouble;

  /// The connection drops after this many bytes of the next photo.
  int? cut;

  /// The photo arrives, its answer does not.
  bool loseLastAnswer = false;

  /// Holds each photo back until completed.
  Completer<void>? gate;

  void _maybe() {
    if (trouble case final t?) throw t;
  }

  @override
  Future<Pin> createPin(PinInput p) async {
    _maybe();
    final id = 'pin${++_n}';
    pins[id] = [];
    log.add('create ${p.name}');
    return Pin(id: id, lat: p.lat, lon: p.lon, createdAt: 'T', media: const []);
  }

  @override
  Future<void> deletePin(String id) async {
    _maybe();
    log.add('delete $id');
    pins.remove(id);
  }

  @override
  Future<List<Pin>?> openPins() async => trouble != null
      ? null
      : [
          for (final e in pins.entries)
            if (e.value.isNotEmpty)
              Pin(
                id: e.key,
                lat: 1,
                lon: 2,
                createdAt: 'T',
                media: [
                  for (final m in e.value)
                    PinMedia(id: m, kind: 'image', status: 'ready'),
                ],
              ),
        ];

  @override
  Future<String> uploadFile(
    String pinId,
    PinFile file,
    void Function(double fraction) onProgress, {
    String? from,
    Future<void> Function(String address)? onAddress,
    CancelToken? stop,
  }) async {
    final size = File(file.path).lengthSync();
    _maybe();
    var address = from;
    if (address == null) {
      if (!pins.containsKey(pinId)) throw const PinUploadFailed('', 'pin', 403);
      address = '/up/m${++_n}';
      sizes[address] = 0;
      log.add('new $address');
      await onAddress?.call(address);
    } else if (!sizes.containsKey(address)) {
      throw const UploadGone();
    }
    log.add('send $address from ${sizes[address]}');
    if (gate != null) {
      await Future.any([gate!.future, stop!.whenCancel]);
      if (stop.isCancelled) throw const PinUploadFailed('');
    }
    if (cut case final at?) {
      sizes[address] = at;
      onProgress(at / size);
      cut = null;
      throw const PinUploadFailed('');
    }
    onProgress(1);
    sizes.remove(address);
    final id = address.split('/').last;
    (pins[pinId] ??= []).add(id);
    if (loseLastAnswer) {
      loseLastAnswer = false;
      throw const PinUploadFailed('');
    }
    return id;
  }
}

class _Checkins extends CheckinController {
  static int counted = 0;
  static Duration takes = Duration.zero;
  @override
  CheckinState build() => const CheckinState();
  @override
  Future<void> pinPicture() async {
    await Future<void>.delayed(takes);
    counted++;
  }
}

class _Session extends AuthController {
  @override
  AuthPhase build() => AuthPhase.signedIn;
  AuthPhase get phase => state;
  set phase(AuthPhase p) => state = p;
}

void main() {
  late Directory dir;
  late Directory camera;
  late LookBack server;
  late FakeUploadChannel android;
  late String who;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('uploads');
    camera = Directory.systemTemp.createTempSync('camera');
    server = LookBack();
    android = FakeUploadChannel();
    who = 'a';
    _Checkins.counted = 0;
    _Checkins.takes = Duration.zero;
  });
  tearDown(() {
    dir.deleteSync(recursive: true);
    camera.deleteSync(recursive: true);
  });

  /// One run of the app; the phone's disk ([dir]) and Look Back outlive it.
  ProviderContainer app() {
    final auth = fakeAuth();
    when(auth.account).thenAnswer((_) async => who);
    final c =
        ProviderContainer(
            overrides: [
              ...baseOverrides(
                auth: auth,
                pins: server,
                uploads: UploadStore(dir),
                uploadChannel: android,
              ),
              authControllerProvider.overrideWith(_Session.new),
              checkinControllerProvider.overrideWith(_Checkins.new),
            ],
          )
          ..listen(pinsControllerProvider, (_, _) {})
          ..listen(uploadsControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    return c;
  }

  UploadsController of(ProviderContainer c) =>
      c.read(uploadsControllerProvider.notifier);
  Uploads now(ProviderContainer c) => c.read(uploadsControllerProvider);

  Future<void> until(bool Function() ok, [String? what]) async {
    final waited = Stopwatch()..start();
    while (!ok()) {
      if (waited.elapsed.inSeconds > 5) fail('never: ${what ?? ''}');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  PinFile shot([String name = 'a.jpg']) {
    final f = File('${camera.path}/$name')..writeAsStringSync('0123456789');
    return PinFile(f.path, name);
  }

  const here = (lat: 1.0, lon: 2.0, name: 'Hồ Gươm', note: null);
  int photosThere() => server.pins.values.expand((m) => m).length;

  /// Nothing waits on the phone, not even the file.
  Future<void> cleared() => until(
    () => dir.listSync().every((f) => f.path.endsWith('queue.json')),
    'the phone copy is gone',
  );

  Future<void> allSent(ProviderContainer c) async {
    await until(() => now(c).photos.isEmpty, 'all sent');
    await cleared();
  }

  test('add returns before the photo is sent; the map shows it at once, then '
      'as the real pin', () async {
    server.gate = Completer();
    final c = app();
    await of(c).add(shot(), at: here);
    final local = now(c).onto(const []).single;
    expect((local.lat, local.lon, local.name), (1.0, 2.0, 'Hồ Gươm'));
    expect(File(local.media.single.local!.path).existsSync(), isTrue);
    await until(() => server.log.any((l) => l.startsWith('send')));
    expect(
      now(c).onto(const []).single.media.single.local!.state,
      LocalState.sending,
    );
    expect(android.calls, contains('wanted'));

    server.gate!.complete();
    await allSent(c);
    expect(c.read(pinsControllerProvider).single.id, 'pin1');
    expect(now(c).landed, {local.id: 'pin1'}); // an open card finds it
    expect(_Checkins.counted, 1);
    await cleared();
    await until(() => android.calls.last == 'settled:false');
  });

  test('a lost connection: it waits, then goes on from where it stopped, '
      'on the same pin', () async {
    server.cut = 4;
    final c = app();
    await of(c).add(shot(), at: here);
    await until(() => android.calls.last == 'settled:true');
    expect(
      now(c).onto(const []).single.media.single.local!.state,
      LocalState.waiting,
    );
    expect(_Checkins.counted, 0);

    android.go!(); // Android: there is a connection
    await allSent(c);
    expect(server.log, [
      'create Hồ Gươm',
      'new /up/m2',
      'send /up/m2 from 0',
      'send /up/m2 from 4',
    ]);
    expect(photosThere(), 1);
    expect(_Checkins.counted, 1);
  });

  test('taken with no connection at all: nothing is lost', () async {
    server.trouble = const NetworkError();
    final c = app();
    await of(c).add(shot(), at: here);
    await until(() => android.calls.last == 'settled:true');
    server.trouble = null;
    of(c).resumed();
    await allSent(c);
    expect(photosThere(), 1);
  });

  test('the app is closed in the middle: the next start goes on from there, '
      'without a second pin or photo', () async {
    server.gate = Completer();
    final c = app();
    await of(c).add(shot(), at: here);
    await until(() => server.log.contains('send /up/m2 from 0'));
    server.sizes['/up/m2'] = 6;
    c.dispose();
    server.gate = null;

    final c2 = app();
    await until(() => photosThere() == 1);
    await allSent(c2);
    expect(server.log.where((l) => l.startsWith('create')), hasLength(1));
    expect(server.log.last, 'send /up/m2 from 6');
    expect(server.pins['pin1'], ['m2']);
    await cleared();
  });

  test('it arrived but the answer was lost: found in the pins list, not sent '
      'twice', () async {
    server.loseLastAnswer = true;
    final c = app();
    await of(c).add(shot(), at: here);
    await until(() => android.calls.last == 'settled:true');
    android.go!();
    await allSent(c);
    expect(photosThere(), 1);
    expect(server.log.where((l) => l.startsWith('new')), hasLength(1));
  });

  test('Look Back dropped the half after 24 hours: it starts over', () async {
    server.cut = 4;
    final c = app();
    await of(c).add(shot(), at: here);
    await until(() => android.calls.last == 'settled:true');
    server.sizes.clear();
    android.go!();
    await allSent(c);
    expect(photosThere(), 1);
    expect(server.log.where((l) => l.startsWith('create')), hasLength(1));
  });

  test(
    'several photos go one after the other; more for a pin join it',
    () async {
      final c = app();
      await of(c).add(shot(), at: here);
      await allSent(c);
      final pin = c.read(pinsControllerProvider).single;
      server.gate = Completer();
      await of(c).add(shot('b.jpg'), pin: pin);
      await of(c).add(shot('c.jpg'), pin: pin);
      final shown = now(c).onto(c.read(pinsControllerProvider)).single;
      expect(shown.media, hasLength(3));
      server.gate!.complete();
      await allSent(c);
      expect(server.pins[pin.id], hasLength(3));
      expect(server.pins, hasLength(1));
    },
  );

  group('refused', () {
    Future<ProviderContainer> refused(PinUploadFailed why) async {
      final c = app();
      await c.read(uploadStoreProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      server.trouble = null;
      final real = server.pins;
      expect(real, isEmpty);
      await server.createPin(here);
      const pin = Pin(id: 'pin1', lat: 1, lon: 2, createdAt: 'T', media: []);
      server.trouble = why;
      await of(c).add(shot(), pin: pin);
      await until(() => now(c).photos.single.problem != null);
      server.trouble = null;
      return c;
    }

    test('stays with the reason, also after a restart, and is not sent again '
        'by itself', () async {
      final c = await refused(const PinUploadFailed('', 'quota', 413));
      expect(now(c).photos.single.problem, 'quota');
      await until(() => android.calls.last == 'settled:false');
      c.dispose();
      final c2 = app();
      await until(() => now(c2).photos.isNotEmpty);
      of(c2).resumed();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(now(c2).photos.single.problem, 'quota');
      expect(photosThere(), 0);

      await of(c2).retry(now(c2).photos.single.id);
      await allSent(c2);
      expect(photosThere(), 1);
    });

    test('its pin was deleted: shown where it was taken; again makes a new '
        'pin', () async {
      final c = await refused(const PinUploadFailed('', 'pin', 403));
      server.pins.clear();
      final p = now(c).photos.single;
      expect((p.problem, p.pinId), ('pin', null));
      expect(now(c).onto(const []).single.id, p.localPinId);
      await of(c).retry(p.id);
      await allSent(c);
      expect(server.pins, hasLength(1));
      expect(photosThere(), 1);
    });
  });

  test(
    'thrown away while on its way: it stops, and its pin goes too',
    () async {
      server.gate = Completer();
      final c = app();
      await of(c).add(shot(), at: here);
      await until(() => server.log.contains('send /up/m2 from 0'));
      await of(c).discard(now(c).photos.single.id);
      expect(now(c).photos, isEmpty);
      expect(server.log.last, 'delete pin1');
      await cleared();
      await until(() => android.calls.last == 'settled:false');
      expect(photosThere(), 0);
      expect(_Checkins.counted, 0);
    },
  );

  test('its pin is deleted in the app: the photos on their way to it are not '
      'sent', () async {
    server.gate = Completer();
    server.pins['old'] = ['m0'];
    final c = app();
    await until(() => c.read(pinsControllerProvider).isNotEmpty);
    await of(c).add(shot(), pin: c.read(pinsControllerProvider).single);
    await until(() => server.log.isNotEmpty);
    await of(c).deletePin('old');
    await cleared();
    expect(now(c).photos, isEmpty);
    expect(server.pins, isEmpty);
  });

  test('deleting the pin did not work: its photos still wait', () async {
    server.pins['old'] = ['m0'];
    final c = app();
    await until(() => c.read(pinsControllerProvider).isNotEmpty);
    server.trouble = const NetworkError();
    await of(c).add(shot(), pin: c.read(pinsControllerProvider).single);
    await expectLater(of(c).deletePin('old'), throwsA(isA<NetworkError>()));
    expect(now(c).photos, hasLength(1));
    server.trouble = null;
    of(c).resumed();
    await allSent(c);
    expect(server.pins['old'], hasLength(2));
  });

  group('accounts', () {
    test('signed out in the middle: it stops, the next person sees nothing, '
        'and it goes on when its owner is back', () async {
      server.gate = Completer();
      final c = app();
      await of(c).add(shot(), at: here);
      await until(() => server.log.contains('send /up/m2 from 0'));
      final session = c.read(authControllerProvider.notifier) as _Session
        ..phase = AuthPhase.signedOut;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      server.gate = null;
      expect(now(c).photos, isEmpty);
      expect(android.calls.last, 'settled:false');

      who = 'b';
      session.phase = AuthPhase.signedIn;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(now(c).photos, isEmpty);
      expect(photosThere(), 0);

      session.phase = AuthPhase.signedOut;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      who = 'a';
      session.phase = AuthPhase.signedIn;
      await until(() => photosThere() == 1);
      await cleared();
    });

    test('the account is deleted: its photos go from the phone', () async {
      server.trouble = const NetworkError();
      final c = app();
      await of(c).add(shot(), at: here);
      await until(() => android.calls.last == 'settled:true');
      await of(c).forget();
      expect(now(c).photos, isEmpty);
      await cleared();
    });
  });

  group("without a screen (Android's worker)", () {
    Future<ProviderContainer> worker({String? account, bool leaving = false}) {
      final AuthRepository auth = fakeAuth();
      when(auth.account).thenAnswer((_) async => account);
      return sendPhotosHeadless([
        ...baseOverrides(
          auth: auth,
          prefs: MemoryPrefs()..left = leaving,
          pins: server,
          uploads: UploadStore(dir),
          uploadChannel: android,
        ),
        checkinControllerProvider.overrideWith(_Checkins.new),
      ]);
    }

    /// Taken without a connection, then the app was swiped away.
    Future<void> left() async {
      server.trouble = const NetworkError();
      final c = app();
      await of(c).add(shot(), at: here);
      await until(() => android.calls.last == 'settled:true');
      c.dispose();
      android.calls.clear();
      server.trouble = null;
    }

    test('sends what waits, counts the check-in, says it is done, and does not '
        'ask for another worker', () async {
      await left();
      _Checkins.takes = const Duration(milliseconds: 60); // still before "done"
      final c = await worker(account: 'a');
      addTearDown(c.dispose);
      await until(() => android.calls.isNotEmpty);
      expect(android.calls, ['settled:false']);
      expect(photosThere(), 1);
      expect(_Checkins.counted, 1);
      await cleared();
    });

    test('still no connection: asks to be run again later', () async {
      await left();
      server.trouble = const NetworkError();
      final c = await worker(account: 'a');
      addTearDown(c.dispose);
      await until(() => android.calls.isNotEmpty);
      expect(android.calls, ['settled:true']);
    });

    test('signed out, or in the middle of it: sends nothing', () async {
      await left();
      for (final (account, leaving) in [(null, false), ('a', true)]) {
        android.calls.clear();
        final c = await worker(account: account, leaving: leaving);
        addTearDown(c.dispose);
        expect(android.calls, ['settled:false']);
      }
      expect(photosThere(), 0);
    });
  });
}
