import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Map styles the owner or a friend made for Find Me, imported from a file on the phone (👤 Kiểu bản đồ).
///
/// A style pack is one JSON file:
///
/// ```json
/// {
///   "findmeStyle": 1,
///   "name": "Đêm",
///   "style": { "version": 8, "layers": [ … ] },
///   "sprite": { "1x": { "index": { … }, "png": "<base64>" }, "2x": { … } },
///   "widget": { "earth": "#1d2236", "water": "#2d4f7a", … }
/// }
/// ```
///
/// Only `style.layers` is kept from the style: its sources, glyphs and sprite are always Find Me's own, so a pack can
/// never make the phone call another server (that would tell it where the person looks on the map). Every layer must
/// read Find Me's map (`source: protomaps`, Protomaps' layer names), and no string in a layer may hold an address.
/// `sprite` is optional (without it the pack uses the app's own badges, boxes and patterns by name); so is `widget`
/// (the home screen widget's colours; missing ones keep the app's).
// ponytail: a pack that passes these checks but still draws badly (a style made for other data) shows a mostly empty
// map until the person picks another style; MapLibre's style errors aren't reported back to the app yet.

/// The largest pack file the app reads.
const int maxPackBytes = 3 * 1024 * 1024;

/// The most layers a pack may have (Find Me's own style has about 80).
const maxPackLayers = 300;

/// The layer types a pack may use: no 3D buildings, terrain, heat maps or pictures, which cost phones the most.
const packLayerTypes = <String>{
  'background',
  'fill',
  'line',
  'symbol',
  'circle',
};

/// Why a pack file was refused.
enum StylePackProblem {
  notAPack,
  tooBig,
  outsideAddress,
  notOurMap,
  tooHeavy,
  badImage,
}

class StylePackError implements Exception {
  const StylePackError(this.problem);
  final StylePackProblem problem;

  @override
  String toString() => 'StylePackError(${problem.name})';
}

/// The home screen widget's colours for a style (the widget paints the map itself, without MapLibre).
class WidgetMapColours {
  const WidgetMapColours({
    this.earth = const Color(0xFFFFF1D6),
    this.park = const Color(0xFFA8DD9C),
    this.water = const Color(0xFF9FDBE6),
    this.building = const Color(0xFFFFD9B8),
    this.shadow = const Color(0xFFE3C9A3),
    this.ink = const Color(0xFF3D3F5E),
    this.road = const Color(0xFFFFFFFF),
    this.highway = const Color(0xFFFF8A73),
  });

  /// The colours named in [json] (`#rrggbb`); anything missing or not a colour keeps the app's own.
  factory WidgetMapColours.fromJson(Object? json) {
    const d = WidgetMapColours();
    if (json is! Map) return d;
    Color pick(String key, Color fallback) => hexColour(json[key]) ?? fallback;
    return WidgetMapColours(
      earth: pick('earth', d.earth),
      park: pick('park', d.park),
      water: pick('water', d.water),
      building: pick('building', d.building),
      shadow: pick('shadow', d.shadow),
      ink: pick('ink', d.ink),
      road: pick('road', d.road),
      highway: pick('highway', d.highway),
    );
  }

  final Color earth;
  final Color park;
  final Color water;
  final Color building;
  final Color shadow;
  final Color ink;
  final Color road;
  final Color highway;

  Map<String, String> toJson() => {
    'earth': colourHex(earth),
    'park': colourHex(park),
    'water': colourHex(water),
    'building': colourHex(building),
    'shadow': colourHex(shadow),
    'ink': colourHex(ink),
    'road': colourHex(road),
    'highway': colourHex(highway),
  };
}

final _hexColour = RegExp(r'^#([0-9a-fA-F]{6})$');

/// `#rrggbb`, or null.
Color? hexColour(Object? v) {
  final m = v is String ? _hexColour.firstMatch(v) : null;
  return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
}

/// `#rrggbb`.
String colourHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A pack that passed the checks, ready to be saved.
class StylePack {
  const StylePack({
    required this.id,
    required this.name,
    required this.layers,
    required this.sprite,
    required this.widget,
  });

  /// From the file's bytes, so importing the same file twice keeps one copy.
  final String id;
  final String name;
  final List<Object?> layers;

  /// Sprite files by name (`game.json`, `game.png`, `game@2x.json`, `game@2x.png`); empty = the app's own sprite.
  final Map<String, Uint8List> sprite;
  final WidgetMapColours? widget;
}

/// Reads and checks a pack file. Throws [StylePackError] with the first reason it can't be used.
StylePack parseStylePack(Uint8List bytes) {
  if (bytes.length > maxPackBytes) {
    throw const StylePackError(StylePackProblem.tooBig);
  }
  final Object? data;
  try {
    data = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const StylePackError(StylePackProblem.notAPack);
  }
  if (data is! Map || data['findmeStyle'] != 1) {
    throw const StylePackError(StylePackProblem.notAPack);
  }
  final name = data['name'];
  final style = data['style'];
  if (name is! String ||
      name.trim().isEmpty ||
      style is! Map ||
      style['version'] != 8 ||
      style['layers'] is! List) {
    throw const StylePackError(StylePackProblem.notAPack);
  }
  final layers = style['layers'] as List;
  if (layers.isEmpty) throw const StylePackError(StylePackProblem.notAPack);
  if (layers.length > maxPackLayers) {
    throw const StylePackError(StylePackProblem.tooHeavy);
  }
  for (final layer in layers) {
    if (layer is! Map || layer['type'] is! String) {
      throw const StylePackError(StylePackProblem.notAPack);
    }
    if (!packLayerTypes.contains(layer['type'])) {
      throw const StylePackError(StylePackProblem.tooHeavy);
    }
    if (layer['type'] != 'background' && layer['source'] != 'protomaps') {
      throw const StylePackError(StylePackProblem.notOurMap);
    }
  }
  if (hasAddress(layers)) {
    throw const StylePackError(StylePackProblem.outsideAddress);
  }
  return StylePack(
    id: packId(bytes),
    name: packName(name),
    layers: layers,
    sprite: readSprite(data['sprite']),
    widget: data['widget'] == null
        ? null
        : WidgetMapColours.fromJson(data['widget']),
  );
}

/// A pack's name as the picker shows it.
String packName(String name) {
  final n = name.trim();
  return n.length > 40 ? n.substring(0, 40) : n;
}

/// Any string in [value] that looks like an address (`https://…`, `file://…`, `//host`, …).
bool hasAddress(Object? value) => switch (value) {
  final String s => s.contains('://') || s.startsWith('//'),
  final List<Object?> l => l.any(hasAddress),
  final Map<Object?, Object?> m =>
    m.keys.any(hasAddress) || m.values.any(hasAddress),
  _ => false,
};

/// The sprite's four files, or empty when the pack has none. Each picture must be a PNG of at most 2048 px a side
/// and every image in the index must sit inside it.
Map<String, Uint8List> readSprite(Object? sprite) {
  if (sprite == null) return const {};
  if (sprite is! Map) throw const StylePackError(StylePackProblem.badImage);
  final out = <String, Uint8List>{};
  for (final (key, suffix) in [('1x', ''), ('2x', '@2x')]) {
    final part = sprite[key];
    if (part is! Map || part['index'] is! Map || part['png'] is! String) {
      throw const StylePackError(StylePackProblem.badImage);
    }
    final Uint8List png;
    try {
      png = base64Decode(part['png'] as String);
    } on FormatException {
      throw const StylePackError(StylePackProblem.badImage);
    }
    final size = pngSize(png);
    if (size == null || size.$1 > 2048 || size.$2 > 2048) {
      throw const StylePackError(StylePackProblem.badImage);
    }
    final index = part['index'] as Map;
    for (final e in index.values) {
      if (e is! Map) throw const StylePackError(StylePackProblem.badImage);
      final x = e['x'];
      final y = e['y'];
      final w = e['width'];
      final h = e['height'];
      if (x is! int || y is! int || w is! int || h is! int) {
        throw const StylePackError(StylePackProblem.badImage);
      }
      if (x < 0 || y < 0 || x + w > size.$1 || y + h > size.$2) {
        throw const StylePackError(StylePackProblem.badImage);
      }
    }
    if (hasAddress(index)) {
      throw const StylePackError(StylePackProblem.outsideAddress);
    }
    out['game$suffix.json'] = utf8.encode(jsonEncode(index));
    out['game$suffix.png'] = png;
  }
  return out;
}

/// The four files [readSprite] made, in [dir], as a pack's `sprite` again.
Future<Map<String, Object?>> spriteFile(Directory dir) async => {
  for (final (key, suffix) in [('1x', ''), ('2x', '@2x')])
    key: {
      'index': jsonDecode(
        await File('${dir.path}/game$suffix.json').readAsString(),
      ),
      'png': base64Encode(
        await File('${dir.path}/game$suffix.png').readAsBytes(),
      ),
    },
};

/// A PNG's width and height from its header, or null when it isn't a PNG.
(int, int)? pngSize(Uint8List b) {
  const sig = [137, 80, 78, 71, 13, 10, 26, 10];
  if (b.length < 24) return null;
  for (var i = 0; i < 8; i++) {
    if (b[i] != sig[i]) return null;
  }
  final d = ByteData.sublistView(b);
  return (d.getUint32(16), d.getUint32(20));
}

/// Hex digits from the bytes (two 32-bit FNV-1a hashes): a folder name, not a security measure.
String packId(Uint8List bytes) {
  var a = 0x811c9dc5;
  var b = 0x01000193 ^ bytes.length;
  for (final x in bytes) {
    a = ((a ^ x) * 0x01000193) & 0xFFFFFFFF;
    b = ((b ^ x ^ 0x5c) * 0x01000193) & 0xFFFFFFFF;
  }
  return a.toRadixString(16).padLeft(8, '0') +
      b.toRadixString(16).padLeft(8, '0');
}

/// An imported style as the picker lists it.
typedef SavedStyle = ({String id, String name});

/// Imported packs on the phone: `<root>/<id>/` holds `pack.json` (name and layers), the sprite files when the pack
/// has its own, and `widget.json` when it has widget colours.
class MapStyleStore {
  MapStyleStore(this._root);

  final Future<Directory> Function() _root;

  Future<Directory> _dir(String id) async =>
      Directory('${(await _root()).path}/$id');

  /// Saves [pack] (again, if the same file was imported before).
  Future<void> install(StylePack pack) async {
    final dir = await _dir(pack.id);
    if (dir.existsSync()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    await File('${dir.path}/pack.json').writeAsString(
      jsonEncode({'name': pack.name, 'layers': pack.layers}),
      flush: true,
    );
    for (final e in pack.sprite.entries) {
      await File('${dir.path}/${e.key}').writeAsBytes(e.value, flush: true);
    }
    if (pack.widget != null) {
      await File('${dir.path}/widget.json')
          .writeAsString(jsonEncode(pack.widget!.toJson()), flush: true);
    }
  }

  /// The saved packs, by name.
  Future<List<SavedStyle>> list() async {
    final root = await _root();
    if (!root.existsSync()) return const [];
    final out = <SavedStyle>[];
    for (final d in root.listSync().whereType<Directory>()) {
      try {
        final meta = jsonDecode(File('${d.path}/pack.json').readAsStringSync());
        out.add((
          id: d.uri.pathSegments.lastWhere((s) => s.isNotEmpty),
          name: (meta as Map)['name'] as String,
        ));
      } on Object {
        // a half-written or broken folder: not offered
      }
    }
    return out..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> delete(String id) async {
    final dir = await _dir(id);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  /// The pack's layers, or null when it's gone.
  Future<List<Object?>?> layers(String id) async {
    try {
      final meta = jsonDecode(
        await File('${(await _dir(id)).path}/pack.json').readAsString(),
      );
      return (meta as Map)['layers'] as List<Object?>;
    } on Object {
      return null;
    }
  }

  /// The pack as a file again, for a look file; null when it's gone.
  Future<Map<String, Object?>?> file(String id) async {
    try {
      final dir = await _dir(id);
      final pack =
          jsonDecode(await File('${dir.path}/pack.json').readAsString()) as Map;
      return {
        'findmeStyle': 1,
        'name': pack['name'],
        'style': {'version': 8, 'layers': pack['layers']},
        if (File('${dir.path}/game.json').existsSync())
          'sprite': await spriteFile(dir),
        if (await widgetColours(id) case final colours?)
          'widget': colours.toJson(),
      };
    } on Object {
      return null;
    }
  }

  /// The pack's own sprite address, or null when it uses the app's.
  Future<String?> spriteUrl(String id) async {
    final dir = await _dir(id);
    return File('${dir.path}/game.json').existsSync()
        ? 'file://${dir.path}/game'
        : null;
  }

  /// The pack's widget colours, or null when it has none.
  Future<WidgetMapColours?> widgetColours(String id) async {
    final f = File('${(await _dir(id)).path}/widget.json');
    if (!f.existsSync()) return null;
    try {
      return WidgetMapColours.fromJson(jsonDecode(await f.readAsString()));
    } on Object {
      return null;
    }
  }
}

/// [template] (assets/map/style.json) with its layers swapped for an imported pack's.
String withLayers(String template, List<Object?> layers) {
  final style = jsonDecode(template) as Map<String, dynamic>;
  style['layers'] = layers;
  return jsonEncode(style);
}

/// SharedPreferences key of the picked style's id; missing = the app's own style.
const mapStyleKey = 'findme.mapStyle';

/// Where the home screen widget finds the picked style's colours (the widget runs without the app's providers).
String widgetColoursPath(String supportDir) =>
    '$supportDir/map-styles/widget-colours.json';

final mapStyleStoreProvider = Provider<MapStyleStore>(
  (ref) => MapStyleStore(
    () async => Directory(
      '${(await getApplicationSupportDirectory()).path}/map-styles/packs',
    ),
  ),
);

final savedStylesProvider = FutureProvider<List<SavedStyle>>(
  (ref) => ref.watch(mapStyleStoreProvider).list(),
);

/// The picked style's id, or null for the app's own.
class MapStyleChoice extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async =>
      (await SharedPreferences.getInstance()).getString(mapStyleKey);

  Future<void> pick(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(mapStyleKey);
    } else {
      await prefs.setString(mapStyleKey, id);
    }
    await _tellWidget(id);
    state = AsyncData(id);
  }

  /// Reads, checks and saves a pack file, then picks it; answers the style's name. Throws [StylePackError].
  Future<String> import(Uint8List bytes) async {
    final pack = parseStylePack(bytes);
    await ref.read(mapStyleStoreProvider).install(pack);
    ref.invalidate(savedStylesProvider);
    await pick(pack.id);
    return pack.name;
  }

  Future<void> delete(String id) async {
    if (state.value == id) await pick(null);
    await ref.read(mapStyleStoreProvider).delete(id);
    ref.invalidate(savedStylesProvider);
  }

  /// The widget paints with the picked style's colours: they go where it looks, and its painted tiles are dropped so
  /// it paints them again.
  Future<void> _tellWidget(String? id) async {
    try {
      final support = (await getApplicationSupportDirectory()).path;
      final colours = File(widgetColoursPath(support));
      final picked = id == null
          ? null
          : await ref.read(mapStyleStoreProvider).widgetColours(id);
      if (picked == null) {
        if (colours.existsSync()) await colours.delete();
      } else {
        await colours.parent.create(recursive: true);
        await colours.writeAsString(jsonEncode(picked.toJson()), flush: true);
      }
      final tiles = Directory('$support/widget/map_tiles');
      if (tiles.existsSync()) await tiles.delete(recursive: true);
    } on Object {
      // the widget keeps its old colours until the next pick
    }
  }
}

final mapStyleChoiceProvider = AsyncNotifierProvider<MapStyleChoice, String?>(
  MapStyleChoice.new,
);

/// The picked style brings its own pictures, so a set picked in 👤 Hình trên bản đồ doesn't show on it.
final styleHasPicturesProvider = FutureProvider<bool>((ref) async {
  final picked = await ref.watch(mapStyleChoiceProvider.future);
  return picked != null &&
      await ref.watch(mapStyleStoreProvider).spriteUrl(picked) != null;
});
