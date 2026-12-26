import 'dart:io';

import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/data/upload_store.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory camera;
  late Directory dir;

  setUp(() {
    camera = Directory.systemTemp.createTempSync('camera');
    dir = Directory.systemTemp.createTempSync('uploads');
  });
  tearDown(() {
    camera.deleteSync(recursive: true);
    dir.deleteSync(recursive: true);
  });

  Future<PendingPhoto> add(UploadStore s, String id, {String who = 'a'}) {
    final shot = File('${camera.path}/$id.JPG')..writeAsStringSync('photo $id');
    return s.add(
      PinFile(shot.path, '$id.JPG'),
      (path) => PendingPhoto(
        id: id,
        who: who,
        path: path,
        name: '$id.JPG',
        takenAt: '2026-12-26T09:00:00.000Z',
        lat: 10.5,
        lon: 106.25,
        placeName: 'Hồ Gươm',
        note: 'n',
      ),
    );
  }

  List<String> files() =>
      [for (final f in dir.listSync()) f.path.split('/').last]..sort();

  test("takes the photo out of the camera's cache, and a restart finds it with "
      'all it needs', () async {
    final kept = await add(UploadStore(dir), 'p1');
    expect(camera.listSync(), isEmpty);
    expect(File(kept.path).readAsStringSync(), 'photo p1');

    final again = (await UploadStore(dir).read('a')).single;
    expect(again.toJson(), kept.toJson());
    expect(again.path, kept.path);
    expect((again.lat, again.lon), (10.5, 106.25));
    expect((again.placeName, again.note, again.ownPin), ('Hồ Gươm', 'n', true));
  });

  test('how far a photo got is kept', () async {
    final s = UploadStore(dir);
    final p = await add(s, 'p1');
    await s.update(p.copyWith(pinId: () => 'pin', address: () => '/up/u1'));
    final got = (await UploadStore(dir).read('a')).single;
    expect((got.pinId, got.address, got.mediaId), ('pin', '/up/u1', null));
  });

  test('the app moved to another folder (an iPhone update): still found', () {
    return Future(() async {
      await add(UploadStore(dir), 'p1');
      final moved = dir.renameSync('${dir.path}-moved');
      final got = (await UploadStore(moved).read('a')).single;
      expect(File(got.path).existsSync(), isTrue);
      dir = moved;
    });
  });

  test(
    "one account never sees another's; forgetting one leaves the other's",
    () async {
      final s = UploadStore(dir);
      await add(s, 'mine');
      await add(s, 'theirs', who: 'b');
      expect([for (final p in await s.read('a')) p.id], ['mine']);
      await s.forget('a');
      expect(await s.read('a'), isEmpty);
      expect([for (final p in await s.read('b')) p.id], ['theirs']);
      expect(files(), ['queue.json', 'theirs.jpg']);
    },
  );

  test(
    'removed: the photo goes, and a late update cannot bring it back',
    () async {
      final s = UploadStore(dir);
      final p = await add(s, 'p1');
      await s.remove(p);
      await s.update(p.copyWith(mediaId: 'u1'));
      expect(await s.read('a'), isEmpty);
      expect(files(), ['queue.json']);
    },
  );

  test('writes at once do not lose each other', () async {
    final s = UploadStore(dir);
    await Future.wait([for (var i = 0; i < 8; i++) add(s, 'p$i')]);
    expect(await UploadStore(dir).read('a'), hasLength(8));
  });

  test('a list that cannot be read: no photos, no crash', () async {
    File('${dir.path}/queue.json').writeAsStringSync('[{"id"');
    expect(await UploadStore(dir).read('a'), isEmpty);
  });
}
