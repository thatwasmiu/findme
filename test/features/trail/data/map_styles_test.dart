import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _ownStyle() =>
    jsonDecode(File(mapStyleAsset).readAsStringSync()) as Map<String, dynamic>;

Uint8List _pack({
  Object? style,
  Object? sprite,
  Object? widget,
  String name = 'Đêm',
}) => utf8.encode(
  jsonEncode({
    'findmeStyle': 1,
    'name': name,
    'style':
        style ??
        {
          'version': 8,
          'layers': [
            {
              'id': 'bg',
              'type': 'background',
              'paint': {'background-color': '#1d2236'},
            },
            {
              'id': 'water',
              'type': 'fill',
              'source': 'protomaps',
              'source-layer': 'water',
              'paint': {'fill-color': '#2d4f7a'},
            },
          ],
        },
    'sprite': ?sprite,
    'widget': ?widget,
  }),
);

Map<String, dynamic> _ownSprite() => {
  for (final (key, suffix) in [('1x', ''), ('2x', '@2x')])
    key: {
      'index': jsonDecode(
        File('$mapSpriteFolder/game$suffix.json').readAsStringSync(),
      ),
      'png': base64Encode(
        File('$mapSpriteFolder/game$suffix.png').readAsBytesSync(),
      ),
    },
};

Matcher _refused(StylePackProblem p) =>
    throwsA(isA<StylePackError>().having((e) => e.problem, 'problem', p));

Map<String, dynamic> _withLayer(Map<String, dynamic> layer) => {
  'version': 8,
  'layers': [layer],
};

void main() {
  test('a small pack is read: its layers, name and widget colours', () {
    final pack = parseStylePack(
      _pack(name: '  Đêm  ', widget: {'earth': '#1d2236', 'water': 'blue'}),
    );
    expect(pack.name, 'Đêm');
    expect(pack.layers, hasLength(2));
    expect(pack.sprite, isEmpty);
    expect(pack.widget!.earth, const Color(0xFF1D2236));
    expect(pack.widget!.water, const WidgetMapColours().water); // not a colour
    expect(parseStylePack(_pack()).id, parseStylePack(_pack()).id);
    expect(pack.id, isNot(parseStylePack(_pack()).id)); // other bytes
  });

  test("the app's own style and sprite pass as a pack", () {
    final pack = parseStylePack(
      _pack(style: _ownStyle(), sprite: _ownSprite()),
    );
    expect(pack.layers, hasLength((_ownStyle()['layers'] as List).length));
    expect(
      pack.sprite.keys,
      containsAll(['game.json', 'game.png', 'game@2x.json', 'game@2x.png']),
    );
  });

  test('files that are not packs are refused', () {
    expect(
      () => parseStylePack(utf8.encode('not json')),
      _refused(StylePackProblem.notAPack),
    );
    expect(
      () => parseStylePack(utf8.encode(jsonEncode({'version': 8}))),
      _refused(StylePackProblem.notAPack),
    );
    expect(
      () => parseStylePack(_pack(style: {'version': 8, 'layers': <Object>[]})),
      _refused(StylePackProblem.notAPack),
    );
    expect(
      () => parseStylePack(Uint8List(maxPackBytes + 1)),
      _refused(StylePackProblem.tooBig),
    );
  });

  test('3D, too many layers and other maps are refused', () {
    expect(
      () => parseStylePack(
        _pack(
          style: _withLayer({
            'id': 'b',
            'type': 'fill-extrusion',
            'source': 'protomaps',
          }),
        ),
      ),
      _refused(StylePackProblem.tooHeavy),
    );
    expect(
      () => parseStylePack(
        _pack(
          style: {
            'version': 8,
            'layers': [
              for (var i = 0; i <= maxPackLayers; i++)
                {'id': 'l$i', 'type': 'background'},
            ],
          },
        ),
      ),
      _refused(StylePackProblem.tooHeavy),
    );
    expect(
      () => parseStylePack(
        _pack(
          style: _withLayer({
            'id': 'w',
            'type': 'fill',
            'source': 'openmaptiles',
            'source-layer': 'water',
          }),
        ),
      ),
      _refused(StylePackProblem.notOurMap),
    );
  });

  test('any address in a layer or the sprite index is refused', () {
    for (final value in [
      'https://evil.test/x.png',
      'file:///sdcard/x',
      '//evil.test/x',
    ]) {
      expect(
        () => parseStylePack(
          _pack(
            style: _withLayer({
              'id': 's',
              'type': 'symbol',
              'source': 'protomaps',
              'source-layer': 'pois',
              'layout': {
                'text-field': [
                  'concat',
                  ['get', 'name'],
                  value,
                ],
              },
            }),
          ),
        ),
        _refused(StylePackProblem.outsideAddress),
        reason: value,
      );
    }
    final sprite = _ownSprite();
    (sprite['1x'] as Map)['index'] = {
      'https://evil.test': {'x': 0, 'y': 0, 'width': 1, 'height': 1},
    };
    expect(
      () => parseStylePack(_pack(sprite: sprite)),
      _refused(StylePackProblem.outsideAddress),
    );
  });

  test('broken sprite pictures are refused', () {
    final notPng = _ownSprite();
    (notPng['2x'] as Map)['png'] = base64Encode(utf8.encode('GIF89a'));
    expect(
      () => parseStylePack(_pack(sprite: notPng)),
      _refused(StylePackProblem.badImage),
    );
    final outside = _ownSprite();
    (outside['1x'] as Map)['index'] = {
      'cafe': {'x': 9000, 'y': 0, 'width': 24, 'height': 24},
    };
    expect(
      () => parseStylePack(_pack(sprite: outside)),
      _refused(StylePackProblem.badImage),
    );
    expect(
      () => parseStylePack(_pack(sprite: {'1x': 'x'})),
      _refused(StylePackProblem.badImage),
    );
  });

  test('a pack is saved, listed, read back and deleted', () async {
    final tmp = Directory.systemTemp.createTempSync('styles');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final store = MapStyleStore(() async => tmp);
    final plain = parseStylePack(_pack());
    final full = parseStylePack(
      _pack(name: 'Biển', sprite: _ownSprite(), widget: {'park': '#00ff00'}),
    );
    await store.install(plain);
    await store.install(full);
    await store.install(plain); // the same file again: still one
    expect((await store.list()).map((s) => s.name), ['Biển', 'Đêm']);
    expect(await store.layers(plain.id), hasLength(2));
    expect(await store.spriteUrl(plain.id), isNull); // uses the app's sprite
    expect(
      await store.spriteUrl(full.id),
      'file://${tmp.path}/${full.id}/game',
    );
    expect(await store.widgetColours(plain.id), isNull);
    expect((await store.widgetColours(full.id))!.park, const Color(0xFF00FF00));
    await store.delete(full.id);
    expect((await store.list()).map((s) => s.name), ['Đêm']);
    expect(await store.layers(full.id), isNull);
  });

  test("an imported style keeps Find Me's own source, fonts and sprite", () {
    final template = File(mapStyleAsset).readAsStringSync();
    final pack = parseStylePack(_pack());
    final style = jsonDecode(
      fillMapStyle(
        withLayers(template, pack.layers),
        'https://maps.test/vietnam-20261221.pmtiles',
        spriteUrl: 'file:///data/map-sprite/game',
      ),
    ) as Map<String, dynamic>;
    expect(style['layers'], hasLength(2));
    expect(
      (style['sources'] as Map)['protomaps'],
      containsPair(
        'url',
        'pmtiles://https://maps.test/vietnam-20261221.pmtiles',
      ),
    );
    expect(style['glyphs'], _ownStyle()['glyphs']);
    expect(style['sprite'], 'file:///data/map-sprite/game');
  });

  test('widget colours read back what they wrote', () {
    const c = WidgetMapColours(earth: Color(0xFF123456));
    final back = WidgetMapColours.fromJson(c.toJson());
    expect(back.earth, const Color(0xFF123456));
    expect(back.highway, const WidgetMapColours().highway);
  });
}
