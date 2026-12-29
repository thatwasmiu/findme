import 'dart:convert';
import 'dart:io';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'picture_set_file.dart';

const _config = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  mapUrl: 'https://maps.test',
);

const Iterable<MapPictures> _sets = [
  MapPictures.town,
  MapPictures.old,
  MapPictures.cats,
];

const PicturesPick _old = (set: MapPictures.old, file: null);

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _layers(Map<String, dynamic> style) =>
    (style['layers'] as List).cast<Map<String, dynamic>>();

/// The image names an `icon-image` or `fill-pattern` can answer: a plain name, or the outputs of a match or a case.
Iterable<String> _names(Object? value) sync* {
  if (value is String) yield value;
  if (value is! List || value.isEmpty) return;
  final first = value.first == 'match' ? 3 : 2;
  if (value.first != 'match' && value.first != 'case') return;
  for (var i = first; i < value.length; i += 2) {
    yield* _names(value[i]);
  }
  yield* _names(value.last);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final own = _json(mapStyleAsset);

  group('withPictures', () {
    test('the badges leave the map exactly as it was', () {
      expect(withPictures(own, MapPictures.badges.names), same(own));
    });

    test('a set changes the places and adds the houses, nothing else', () {
      final before = _layers(own);
      final after = _layers(
        jsonDecode(jsonEncode(withPictures(own, MapPictures.town.names)))
            as Map<String, dynamic>,
      );
      expect(after, hasLength(before.length + 1));
      for (final l in before.where((l) => l['id'] != 'pois')) {
        expect(after, contains(equals(l)), reason: '${l['id']}');
      }
      final places = after.singleWhere((l) => l['id'] == 'pois');
      final icon = (places['layout'] as Map)['icon-image'] as List;
      expect(icon.sublist(0, 4), [
        'match',
        ['get', 'kind'],
        'hospital',
        'hospital',
      ]);
      // The other kinds still go through the badges' own table, and the names are untouched.
      final old = before.singleWhere((l) => l['id'] == 'pois');
      expect(icon.last, (old['layout'] as Map)['icon-image']);
      expect(
        (places['layout'] as Map)['text-field'],
        (old['layout'] as Map)['text-field'],
      );
      expect(own, _json(mapStyleAsset)); // not changed in place
    });

    test('houses sit over the streets and under every name', () {
      // MapLibre places the lowest symbol layer last: a house gives way to a name, never the other way round.
      final ids = [
        for (final l in _layers(withPictures(own, MapPictures.old.names)))
          l['id'],
      ];
      final homes = ids.indexOf(homesLayer);
      final types = [
        for (final l in _layers(withPictures(own, MapPictures.old.names)))
          l['type'],
      ];
      expect(types.sublist(0, homes), isNot(contains('symbol')));
      expect(types.sublist(homes), everyElement('symbol'));
      expect(ids.indexOf('buildings_outline'), lessThan(homes));
    });

    test('a style that draws no buildings gets no houses', () {
      final style = {
        'version': 8,
        'layers': [
          for (final l in _layers(own))
            if (l['source-layer'] != 'buildings') l,
        ],
      };
      expect(
        _layers(withPictures(style, drawnPictures)).map((l) => l['id']),
        isNot(contains(homesLayer)),
      );
    });

    test('a set without houses or a hospital changes only the places', () {
      final after = _layers(withPictures(own, neededPictures));
      expect(after.map((l) => l['id']), isNot(contains(homesLayer)));
      final places = after.singleWhere((l) => l['id'] == 'pois');
      final old = _layers(own).singleWhere((l) => l['id'] == 'pois');
      expect(
        (places['layout'] as Map)['icon-image'],
        (old['layout'] as Map)['icon-image'],
      );
    });

    test('one house stands in for the ones a set lacks', () {
      final homes = _layers(
        withPictures(own, {...neededPictures, 'home1', 'home3'}),
      ).singleWhere((l) => l['id'] == homesLayer);
      expect(_names((homes['layout'] as Map)['icon-image']).toSet(), {
        'home1',
        'home3',
      });
    });

    test('a style whose places have no table of pictures keeps them', () {
      const places = {
        'id': 'p',
        'type': 'symbol',
        'source-layer': 'pois',
        'layout': {'icon-image': '{kind}'},
      };
      final after = withPictures({
        'layers': [places],
      }, drawnPictures);
      expect(after['layers'], [places]);
    });
  });

  test("what a set needs is exactly what the map's own layers ask for", () {
    expect(neededPictures, {
      for (final l in _layers(own)) ...[
        ..._names((l['layout'] as Map?)?['icon-image']),
        ..._names((l['paint'] as Map?)?['fill-pattern']),
      ],
    });
  });

  test('every picture a set needs is in its sprite, sharp at 2x', () {
    for (final set in _sets) {
      final wanted = {
        for (final l in _layers(withPictures(own, set.names))) ...[
          ..._names((l['layout'] as Map?)?['icon-image']),
          ..._names((l['paint'] as Map?)?['fill-pattern']),
        ],
      };
      expect(
        wanted,
        containsAll(['home1', 'home2', 'home3', 'block', 'hospital', 'cafe']),
      );
      for (final suffix in ['', '@2x']) {
        final index = _json('$mapSpriteFolder/${set.sprite}$suffix.json');
        expect(index.keys, containsAll(wanted), reason: '${set.name}$suffix');
        final size = pngSize(
          File('$mapSpriteFolder/${set.sprite}$suffix.png').readAsBytesSync(),
        )!;
        for (final e in index.values.cast<Map<String, dynamic>>()) {
          expect(
            (e['x'] as int) + (e['width'] as int),
            lessThanOrEqualTo(size.$1),
          );
          expect(
            (e['y'] as int) + (e['height'] as int),
            lessThanOrEqualTo(size.$2),
          );
        }
        // Every picture is 32 px on the map whatever the sheet.
        for (final name in ['home1', 'hospital', 'cafe']) {
          final e = index[name] as Map;
          expect((e['width'] as int) / (e['pixelRatio'] as int), 32);
        }
      }
    }
  });

  test('every set has its sprite and its preview in the app', () async {
    for (final set in MapPictures.values) {
      for (final file in mapSpriteFiles(set.sprite)) {
        await rootBundle.load('$mapSpriteFolder/$file');
      }
      expect((await rootBundle.load(set.preview)).lengthInBytes, isPositive);
    }
  });

  group('the pick', () {
    test('is saved and read back at the next start', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(mapPicturesProvider.future), plainPictures);
      await c.read(mapPicturesProvider.notifier).pick(MapPictures.old);
      expect(c.read(mapPicturesProvider).value, _old);
      final next = ProviderContainer();
      addTearDown(next.dispose);
      expect(await next.read(mapPicturesProvider.future), _old);
    });

    test('a name this version does not know is the badges', () async {
      SharedPreferences.setMockInitialValues({mapPicturesKey: 'moon'});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(mapPicturesProvider.future), plainPictures);
    });
  });

  group('the map', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('styles'));
    tearDown(() => tmp.deleteSync(recursive: true));

    ProviderContainer map() {
      final c = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(_config),
          savedMapProvider.overrideWith((_) async => '/maps/vietnam.pmtiles'),
          onlineStreamFileProvider.overrideWith((_) async => null),
          mapSpriteProvider.overrideWith((_, set) async => set.sprite),
          mapStyleStoreProvider.overrideWithValue(
            MapStyleStore(() async => tmp),
          ),
          pictureSetStoreProvider.overrideWithValue(
            PictureSetStore(() async => Directory('${tmp.path}/sets')),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(vectorMapStyleProvider, (_, _) {}); // as the map does
      return c;
    }

    Future<Map<String, dynamic>> style(ProviderContainer c) async =>
        jsonDecode((await c.read(vectorMapStyleProvider.future))!)
            as Map<String, dynamic>;

    bool homes(Map<String, dynamic> style) =>
        _layers(style).any((l) => l['id'] == homesLayer);

    /// Saves an imported style made from the app's own layers and picks it.
    Future<void> import(String name, {bool pictures = false}) async {
      final pack = parseStylePack(
        utf8.encode(
          jsonEncode({
            'findmeStyle': 1,
            'name': name,
            'style': {'version': 8, 'layers': own['layers']},
            if (pictures)
              'sprite': {
                for (final (key, suffix) in [('1x', ''), ('2x', '@2x')])
                  key: {
                    'index': _json('$mapSpriteFolder/game$suffix.json'),
                    'png': base64Encode(
                      File('$mapSpriteFolder/game$suffix.png')
                          .readAsBytesSync(),
                    ),
                  },
              },
          }),
        ),
      );
      await MapStyleStore(() async => tmp).install(pack);
      SharedPreferences.setMockInitialValues({
        mapPicturesKey: 'town',
        mapStyleKey: pack.id,
      });
    }

    test('follows a pick at once, with no network', () async {
      SharedPreferences.setMockInitialValues({});
      final c = map();
      var now = await style(c);
      expect((now['sprite'], homes(now)), ('game', false));
      await c.read(mapPicturesProvider.notifier).pick(MapPictures.cats);
      now = await style(c);
      expect((now['sprite'], homes(now)), ('cats', true));
    });

    test('an imported set is drawn; deleted, the badges are back', () async {
      SharedPreferences.setMockInitialValues({});
      final c = map();
      await style(c);
      await c.read(mapPicturesProvider.notifier).import(pictureSetFile());
      var now = await style(c);
      expect(now['sprite'], startsWith('file://${tmp.path}/sets/'));
      expect(homes(now), isTrue);
      final id = c.read(mapPicturesProvider).value!.file!;
      await c.read(mapPicturesProvider.notifier).delete(id);
      now = await style(c);
      expect((now['sprite'], homes(now)), ('game', false));
    });

    test('an imported set whose files are gone shows the badges', () async {
      SharedPreferences.setMockInitialValues({mapPicturesKey: 'file:abc'});
      final now = await style(map());
      expect((now['sprite'], homes(now)), ('game', false));
    });

    test('an imported style without pictures gets the picked set', () async {
      await import('Đêm');
      final c = map();
      final now = await style(c);
      expect((now['sprite'], homes(now)), ('town', true));
      expect(await c.read(styleHasPicturesProvider.future), isFalse);
    });

    test('an imported style with its own pictures keeps them', () async {
      await import('Đêm có hình', pictures: true);
      final c = map();
      final now = await style(c);
      expect(now['sprite'], startsWith('file://${tmp.path}'));
      expect(homes(now), isFalse);
      expect(await c.read(styleHasPicturesProvider.future), isTrue);
    });
  });
}
