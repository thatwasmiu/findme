import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/look_file.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'import_files.dart';
import 'picture_set_file.dart';

final Uint8List _colours = utf8.encode(
  jsonEncode({
    'findmeColours': 1,
    'name': 'Rừng',
    'colours': {'panel': '#1f4d3a', 'gold': '#f2a65a'},
  }),
);

final Uint8List _style = utf8.encode(
  jsonEncode({
    'findmeStyle': 1,
    'name': 'Đêm',
    'style': {
      'version': 8,
      'layers': [
        {'id': 'bg', 'type': 'background'},
      ],
    },
    'widget': {'earth': '#1d2236'},
  }),
);

/// A phone: its own folders and settings.
class _Phone {
  _Phone() {
    final dir = Directory.systemTemp.createTempSync('phone');
    addTearDown(() => dir.deleteSync(recursive: true));
    store = tempStore();
    c = ProviderContainer(
      overrides: [
        trailWidgetProvider.overrideWithValue(NoTrailWidget()),
        importStoreProvider.overrideWithValue(store),
        soundPlayerProvider.overrideWithValue(sounds),
        pictureSetStoreProvider.overrideWithValue(
          PictureSetStore(() async => Directory('${dir.path}/pictures')),
        ),
        mapStyleStoreProvider.overrideWithValue(
          MapStyleStore(() async => Directory('${dir.path}/styles')),
        ),
      ],
    );
    addTearDown(c.dispose);
  }

  final sounds = FakeSounds();
  late final ImportStore store;
  late final ProviderContainer c;

  LookFiles get files => c.read(lookFilesProvider);

  Future<void> dress() async {
    final looks = c.read(looksProvider.notifier);
    final art = await dotPng();
    await looks.pickOwn(
      ImportKind.characters,
      await looks.add(ImportKind.characters, 'Mèo', art),
    );
    await looks.draw(TrailStyle.stars);
    await looks.pickOwn(
      ImportKind.prints,
      await looks.add(ImportKind.prints, 'Lá', art),
    );
    await looks.pickOwn(
      ImportKind.markers,
      await looks.add(ImportKind.markers, 'Nhà', art),
      spot: MarkerSpot.stop,
    );
    final sound = c.read(soundsProvider.notifier);
    await sound.pick(OwnSound.nearby, await sound.add('Chuông', waveFile()));
    await c.read(mapPicturesProvider.notifier).import(pictureSetFile());
    await c.read(mapStyleChoiceProvider.notifier).import(_style);
    await c.read(coloursProvider.notifier).import(_colours);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Another phone, or the app started again with nothing saved.
  Future<void> fresh() async {
    SharedPreferences.setMockInitialValues({});
    await loadColours();
  }

  setUp(fresh);
  tearDown(fresh);

  test('a look goes to another phone whole', () async {
    final mine = _Phone();
    await mine.dress();
    final file = await mine.files.save('Mùa thu');

    await fresh();
    final theirs = _Phone();
    expect(await theirs.files.use(file), 'Mùa thu');
    final looks = theirs.c.read(looksProvider);
    expect(looks.ownCharacter, isNotNull);
    expect(looks.ownPrint, isNotNull);
    expect(looks.trail, TrailStyle.stars);
    expect(looks.markers.keys, [MarkerSpot.stop]);
    expect(File(looks.ownCharacter!.path).existsSync(), isTrue);
    expect(theirs.c.read(soundsProvider).value!.keys, [OwnSound.nearby]);
    expect(
      File(await theirs.store.livePath('sound-nearby')).existsSync(),
      isTrue,
    );
    expect(theirs.c.read(mapPicturesProvider).value!.file, isNotNull);
    expect(theirs.c.read(mapStyleChoiceProvider).value, isNotNull);
    expect(
      Palette.panel,
      AppColours.from({
        'panel': hexColour('#1f4d3a')!,
        'gold': hexColour('#f2a65a')!,
      }).panel,
    );
    expect((await theirs.store.list(ImportKind.characters)).single.name, 'Mèo');
    // And it is all there at the next start.
    expect(await savedLooks(store: theirs.store), looks);
    expect(theirs.c.read(plainLookProvider), isFalse);
  });

  test(
    'reset: everything the app’s own, the imported ones stay listed',
    () async {
      final phone = _Phone();
      await phone.dress();
      await phone.files.reset();
      expect(phone.c.read(plainLookProvider), isTrue);
      expect(phone.c.read(looksProvider), plainLooks);
      expect(Palette.now, AppColours.navy);
      expect(await savedLooks(store: phone.store), plainLooks);
      expect((await savedColours(store: phone.store)).id, isNull);
      expect(
        File(await phone.store.livePath('sound-nearby')).existsSync(),
        isFalse,
      );
      for (final kind in ImportKind.values) {
        expect(await phone.store.list(kind), hasLength(1), reason: kind.name);
      }
      expect(await phone.c.read(pictureSetStoreProvider).list(), hasLength(1));
    },
  );

  test('a plain look, and one that says little', () async {
    final phone = _Phone();
    final plain = await phone.files.save('Mặc định');
    await phone.dress();
    await phone.files.use(plain);
    expect(phone.c.read(plainLookProvider), isTrue);

    await phone.c.read(looksProvider.notifier).draw(TrailStyle.arrows);
    await phone.files.use(
      utf8.encode('{"findmeLook":1,"name":"x","character":"fox"}'),
    );
    final looks = phone.c.read(looksProvider);
    expect(looks.character, Character.fox);
    expect(looks.trail, TrailStyle.arrows); // not in the file: left alone
  });

  test('one bad part: nothing changes', () async {
    final mine = _Phone();
    await mine.dress();
    final good = jsonDecode(utf8.decode(await mine.files.save('x'))) as Map;
    await fresh();

    Future<void> refused(void Function(Map<Object?, Object?>) spoil) async {
      final bad = jsonDecode(jsonEncode(good)) as Map;
      spoil(bad);
      final phone = _Phone();
      await expectLater(
        phone.files.use(utf8.encode(jsonEncode(bad))),
        throwsA(isA<Exception>()),
      );
      expect(phone.c.read(plainLookProvider), isTrue);
      expect(Palette.now, AppColours.navy);
    }

    await refused((x) => x['findmeLook'] = 2);
    await refused((x) => (x['print']! as Map)['file'] = 'bm90IGEgcGljdHVyZQ==');
    await refused((x) => (x['print']! as Map)['file'] = '§');
    await refused(
      (x) => ((x['sounds']! as Map)['nearby']! as Map)['file'] = 'bm8=',
    );
    await refused(
      (x) => ((x['colours']! as Map)['colours']! as Map)['ink'] = '#1f4d3a',
    );
    await refused(
      (x) =>
          (((x['mapStyle']! as Map)['style']! as Map)['layers']! as List).add({
            'id': 'x',
            'type': 'fill',
            'source': 'protomaps',
            'paint': {'fill-pattern': 'https://example.com/a.png'},
          }),
    );
    await refused((x) => (x['mapPictures']! as Map).remove('sprite'));
  });

  test('sounds: what Android cannot play is refused and not kept', () async {
    final phone = _Phone();
    phone.sounds.good = false;
    final sounds = phone.c.read(soundsProvider.notifier);
    await expectLater(sounds.add('x', waveFile()), throwsA(isA<ImportError>()));
    expect(await phone.store.list(ImportKind.sounds), isEmpty);
    phone.sounds.good = true;
    await expectLater(
      sounds.add('x', utf8.encode('#!/bin/sh')),
      throwsA(isA<ImportError>()),
    );
    // Deleting the picked one gives the phone's own sound back.
    final id = await sounds.add('x', waveFile());
    await sounds.pick(OwnSound.call, id);
    final live = File(await phone.store.livePath('sound-call'));
    expect(live.existsSync(), isTrue);
    await sounds.delete(id);
    expect(live.existsSync(), isFalse);
    expect(phone.c.read(soundsProvider).value, isEmpty);
  });

  test('map pictures by name', () async {
    final phone = _Phone();
    await phone.files.use(
      utf8.encode('{"findmeLook":1,"name":"x","mapPictures":"cats"}'),
    );
    expect(phone.c.read(mapPicturesProvider).value!.set, MapPictures.cats);
  });
}
