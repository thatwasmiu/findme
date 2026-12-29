import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'picture_set_file.dart';

Matcher _refused(PictureSetProblem p, [Object names = isEmpty]) => throwsA(
  isA<PictureSetError>()
      .having((e) => e.problem, 'problem', p)
      .having((e) => e.names, 'names', names),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a set is read; the round badges pass as one too', () async {
    final set = await parsePictureSet(pictureSetFile(name: '  Kẹo ngọt '));
    expect(set.name, 'Kẹo ngọt');
    expect(set.sprite.keys, mapSpriteFiles());
    expect((await parsePictureSet(pictureSetFile())).id, isNot(set.id));
    await parsePictureSet(pictureSetFile(sprite: 'game'));
  });

  test('files that are not sets are refused, a map style included', () async {
    for (final data in <Object?>[
      null,
      <Object?>[],
      {'findmePictures': 2, 'name': 'x', 'sprite': <String, Object?>{}},
      {'findmePictures': 1, 'name': ' ', 'sprite': <String, Object?>{}},
      {'findmePictures': 1, 'name': 'x'},
      {'findmeStyle': 1, 'name': 'x', 'style': <String, Object?>{}},
    ]) {
      await expectLater(
        parsePictureSet(utf8.encode(jsonEncode(data))),
        _refused(PictureSetProblem.notASet),
      );
    }
    await expectLater(
      parsePictureSet(Uint8List.fromList([0xff, 0xd8, 0xff])),
      _refused(PictureSetProblem.notASet),
    );
    await expectLater(
      parsePictureSet(Uint8List(maxPackBytes + 1)),
      _refused(PictureSetProblem.tooBig),
    );
    // And a set is no map style.
    expect(
      () => parseStylePack(pictureSetFile()),
      throwsA(isA<StylePackError>()),
    );
  });

  test('a set that would leave holes in the map says what it lacks', () async {
    await expectLater(
      parsePictureSet(
        pictureSetFile(
          edit: (i) => i
            ..remove('cafe')
            ..remove('label-box'),
        ),
      ),
      _refused(
        PictureSetProblem.missing,
        unorderedEquals(['cafe', 'label-box']),
      ),
    );
    // Houses and the hospital may be missing.
    await parsePictureSet(
      pictureSetFile(edit: (i) => extraPictures.forEach(i.remove)),
    );
  });

  test('addresses, broken sheets and giant pictures are refused', () async {
    Map<String, dynamic> cafe(Map<String, dynamic> i) =>
        i['cafe'] as Map<String, dynamic>;
    await expectLater(
      parsePictureSet(
        pictureSetFile(edit: (i) => cafe(i)['from'] = 'https://x.test'),
      ),
      _refused(PictureSetProblem.outsideAddress),
    );
    for (final edit in <void Function(Map<String, dynamic>)>[
      (i) => cafe(i)['x'] = 5000,
      (i) => cafe(i)['width'] = 0,
      (i) => cafe(i).remove('pixelRatio'),
      (i) => cafe(i)['pixelRatio'] = 0.1, // hundreds of px on the map
    ]) {
      await expectLater(
        parsePictureSet(pictureSetFile(edit: edit)),
        _refused(PictureSetProblem.badImage),
      );
    }
    // The right header, then nothing: it would open as an empty sheet.
    final cut = File('$mapSpriteFolder/town@2x.png').readAsBytesSync();
    await expectLater(
      parsePictureSet(pictureSetFile(png: cut.sublist(0, 60))),
      _refused(PictureSetProblem.badImage),
    );
  });

  test('a set is saved, listed, read back and deleted', () async {
    final tmp = Directory.systemTemp.createTempSync('sets');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final store = PictureSetStore(() async => tmp);
    expect(await store.list(), isEmpty);
    final set = await parsePictureSet(pictureSetFile());
    await store.install(set);
    await store.install(set);
    expect(await store.list(), [(id: set.id, name: 'Kẹo ngọt')]);
    final saved = (await store.load(set.id))!;
    expect(saved.spriteUrl, 'file://${tmp.path}/${set.id}/game');
    expect(saved.names, containsAll(drawnPictures));
    final sheet = (await store.sheet(set.id))!;
    expect(sheet.at['cafe']!.width, 96);
    sheet.image.dispose();
    // Half-written: not offered, not drawn.
    File('${tmp.path}/${set.id}/set.json').deleteSync();
    expect(await store.list(), isEmpty);
    expect(await store.load(set.id), isNull);
    await store.delete(set.id);
    expect(tmp.listSync(), isEmpty);
    expect(await store.sheet(set.id), isNull);
  });
}
