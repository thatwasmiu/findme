import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/widget/data/mvt.dart';
import 'package:findme/features/widget/data/pmtiles.dart';
import 'package:findme/features/widget/data/vector_tiles.dart';
import 'package:findme/features/widget/domain/tile_math.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'render_test.dart' show decode, pixel;

/// test/fixtures/vietnam-tiny.pmtiles: two zoom-14 tiles at x 13009/13010, y 7213, made by make_tiny_pmtiles.py
/// with Protomaps' layer names: a lake top left, a river, a park with a hole bottom right, one building, a major
/// road across the middle, a minor road down it, a tunnel path and a railway.
final fixture = File('test/fixtures/vietnam-tiny.pmtiles');
const parent = TileKey(14, 13009, 7213);

TileKey quarter(int qx, int qy) =>
    TileKey(16, parent.x * 4 + qx, parent.y * 4 + qy);

void main() {
  test('tile ids follow the PMTiles Hilbert order', () {
    // Values from the pmtiles Python library.
    expect(zxyToTileId(0, 0, 0), 0);
    expect(zxyToTileId(1, 0, 0), 1);
    expect(zxyToTileId(1, 0, 1), 2);
    expect(zxyToTileId(1, 1, 1), 3);
    expect(zxyToTileId(1, 1, 0), 4);
    expect(zxyToTileId(2, 3, 3), 15);
    expect(zxyToTileId(3, 5, 2), 76);
    expect(zxyToTileId(14, 13000, 7300), 306939439);
  });

  test('reads a tile from the archive and decodes its layers', () async {
    final archive = PmTiles(FileSource(fixture));
    final mvt = await archive.tile(14, 13009, 7213);
    expect(mvt, isNotNull);
    final layers = decodeMvt(mvt!);
    expect(
      layers.keys,
      containsAll(['earth', 'water', 'landuse', 'buildings', 'roads']),
    );
    final roads = layers['roads']!;
    expect(roads.extent, 4096);
    final major = roads.features.firstWhere(
      (f) => f.tags['kind'] == 'major_road',
    );
    expect(major.type, 2);
    expect(major.tags['name'], 'Đường Láng');
    expect(major.rings.single, [0, 2048, 4096, 2048]);
    final park = layers['landuse']!.features.single;
    expect(park.type, 3);
    expect(park.rings, hasLength(2)); // outer ring and hole
    expect(layers['buildings']!.features.single.tags['height'], 12.5);
    expect(roads.features.any((f) => f.tags['is_tunnel'] == true), isTrue);
  });

  test('no tile where the archive has none, or outside its zooms', () async {
    final archive = PmTiles(FileSource(fixture));
    expect(await archive.tile(14, 1, 1), isNull);
    expect(await archive.tile(15, 26018, 14426), isNull);
    expect(await archive.tile(3, 6, 3), isNull);
  });

  test('not a PMTiles file', () async {
    final tmp = Directory.systemTemp.createTempSync('pm');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final bad = File('${tmp.path}/x.pmtiles')..writeAsBytesSync(Uint8List(200));
    await expectLater(
      PmTiles(FileSource(bad)).tile(14, 0, 0),
      throwsFormatException,
    );
  });

  testWidgets('a zoom-16 tile is painted in the map style colours', (t) async {
    await t.runAsync(() async {
      final layers = decodeMvt(
        (await PmTiles(FileSource(fixture)).tile(14, 13009, 7213))!,
      );
      // Top-left quarter: all lake.
      final lake = await decode(await paintTile(layers, quarter(0, 0), parent));
      expect(lake.width, 256);
      expect(await pixel(lake, 10, 10), 0xFF9FDBE6);
      // Second quarter on the diagonal: the building at units 1800..2200.
      final town = await decode(await paintTile(layers, quarter(1, 1), parent));
      expect(await pixel(town, 219, 219), 0xFFFFD9B8);
      // Bottom-right quarter: park, and earth in the park's hole.
      final park = await decode(await paintTile(layers, quarter(3, 3), parent));
      expect(await pixel(park, 132, 32), 0xFFA8DD9C);
      expect(await pixel(park, 32, 32), 0xFFFFF1D6);
      // The major road (white) along y = 2048 sits on the top edge of quarter (0, 2).
      final road = await decode(await paintTile(layers, quarter(0, 2), parent));
      expect(await pixel(road, 100, 1), 0xFFFFFFFF);
    });
  });

  testWidgets('an imported style paints the widget in its colours', (t) async {
    await t.runAsync(() async {
      final layers = decodeMvt(
        (await PmTiles(FileSource(fixture)).tile(14, 13009, 7213))!,
      );
      const night = WidgetMapColours(
        water: Color(0xFF2D4F7A),
        earth: Color(0xFF1D2236),
      );
      final lake = await decode(
        await paintTile(layers, quarter(0, 0), parent, colours: night),
      );
      expect(await pixel(lake, 10, 10), 0xFF2D4F7A);
      final park = await decode(
        await paintTile(layers, quarter(3, 3), parent, colours: night),
      );
      expect(await pixel(park, 32, 32), 0xFF1D2236);
    });
  });

  test('the widget tiles come from a saved map file', () async {
    final tmp = Directory.systemTemp.createTempSync('maps');
    addTearDown(() => tmp.deleteSync(recursive: true));
    fixture.copySync('${tmp.path}/vietnam-20261221.pmtiles');
    final tiles = VectorWidgetTiles('https://maps.invalid', tmp);
    // PNG bytes, without the network (the URL can't answer).
    final png = await tiles.png(quarter(0, 0));
    expect(png, isNotNull);
    expect(png!.sublist(1, 4), 'PNG'.codeUnits);
  });
}
