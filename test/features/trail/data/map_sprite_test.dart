import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter_test/flutter_test.dart';

/// The image names a layout or paint value can ask for: a plain name, or the outputs of a `match`.
Iterable<String> _names(Object? value) sync* {
  if (value is String) {
    yield value;
  } else if (value is List && value.isNotEmpty && value.first == 'match') {
    for (var i = 3; i < value.length; i += 2) {
      yield* _names(value[i]);
    }
    yield* _names(value.last);
  }
}

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// A PNG's width and height from its header.
(int, int) _pngSize(String path) {
  final b = File(path).readAsBytesSync();
  final d = ByteData.sublistView(b);
  return (d.getUint32(16), d.getUint32(20));
}

void main() {
  final style = _json(mapStyleAsset);
  final wanted = <String>{
    for (final l in (style['layers'] as List).cast<Map<String, dynamic>>()) ...[
      ..._names((l['layout'] as Map?)?['icon-image']),
      ..._names((l['paint'] as Map?)?['fill-pattern']),
    ],
  };

  test('the style asks for its sprite through a placeholder', () {
    expect(style['sprite'], '{{SPRITE_URL}}');
    expect(
      wanted,
      containsAll(['label-box', 'shield', 'trees', 'waves', 'dot', 'cafe']),
    );
  });

  test('every image the style asks for is in the sprite, at 1x and 2x', () {
    for (final (suffix, ratio) in [('', 1), ('@2x', 2)]) {
      final index = _json('$mapSpriteFolder/game$suffix.json');
      final (width, height) = _pngSize('$mapSpriteFolder/game$suffix.png');
      expect(index.keys, containsAll(wanted), reason: 'game$suffix.json');
      for (final entry in index.values.cast<Map<String, dynamic>>()) {
        expect(entry['pixelRatio'], ratio);
        expect(
          (entry['x'] as int) + (entry['width'] as int),
          lessThanOrEqualTo(width),
        );
        expect(
          (entry['y'] as int) + (entry['height'] as int),
          lessThanOrEqualTo(height),
        );
      }
    }
    // The name box stretches only in its flat middle, and text sits inside it.
    final box = _json('$mapSpriteFolder/game.json')['label-box'] as Map;
    expect(box['stretchX'], isNotEmpty);
    expect(box['content'], hasLength(4));
  });

  test(
    'the filled style points at the sprite, or drops it when there is none',
    () {
      final template = File(mapStyleAsset).readAsStringSync();
      const url = 'https://maps.example.com/vietnam-20261221.pmtiles';
      final withSprite = jsonDecode(
        fillMapStyle(template, url, spriteUrl: 'file:///data/map-sprite/game'),
      ) as Map<String, dynamic>;
      expect(withSprite['sprite'], 'file:///data/map-sprite/game');
      final without =
          jsonDecode(fillMapStyle(template, url)) as Map<String, dynamic>;
      expect(without.containsKey('sprite'), isFalse);
      expect(without['layers'], isNotEmpty);
    },
  );

  test('the sprite is copied out of the app once', () async {
    final tmp = Directory.systemTemp.createTempSync('sprite');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final dir = Directory('${tmp.path}/map-sprite');
    var loads = 0;
    Future<ByteData> load(String asset) async {
      loads++;
      return ByteData.sublistView(File(asset).readAsBytesSync());
    }

    final url = await installMapSprite(dir, load);
    expect(url, 'file://${dir.path}/game');
    for (final name in mapSpriteFiles()) {
      expect(
        File('${dir.path}/$name').readAsBytesSync(),
        File('$mapSpriteFolder/$name').readAsBytesSync(),
      );
    }
    final written = File('${dir.path}/game.png').lastModifiedSync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await installMapSprite(dir, load);
    expect(File('${dir.path}/game.png').lastModifiedSync(), written);
    expect(loads, mapSpriteFiles().length * 2);
  });
}
