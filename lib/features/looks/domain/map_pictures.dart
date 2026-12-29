/// The set of little pictures on the app's own map: round badges, or drawn buildings (houses, hospitals, cafes, ...).
/// Each set is a whole MapLibre sprite, `assets/map/sprite/<sprite>[@2x].json/.png`, drawn by
/// `tool/map/picture_sets.py` (the badges by `tool/map/game_sprite.py`).
///
/// People can also import a set of their own from a file (looks/data/picture_sets.dart).
///
/// The names are saved on the phone: never rename one, only add.
enum MapPictures {
  badges('game'),
  town('town'),
  old('old'),
  cats('cats');

  MapPictures(this.sprite);

  final String sprite;

  /// What the picker shows.
  String get preview => 'assets/images/map_pictures/$sprite.webp';

  /// The drawn pictures in its sprite; none for the badges, which need no change to the map's layers.
  Set<String> get names => this == badges ? const {} : drawnPictures;
}

/// What is picked: one of the app's sets, or an imported one: `file` is its id, and `set` is then the badges, shown
/// should that file be gone.
typedef PicturesPick = ({MapPictures set, String? file});

const PicturesPick plainPictures = (set: MapPictures.badges, file: null);

/// The images the map's own layers ask for: a set without one of them would leave a hole in the map. The last six are
/// not places: the dot, name box, road shield, one-way arrow and the two patterns.
const neededPictures = <String>{
  ...['cafe', 'restaurant', 'bar', 'shop', 'school', 'health', 'worship'],
  ...['park', 'transit', 'hotel', 'sight', 'show', 'money', 'sport', 'fuel'],
  ...['office', 'dot', 'label-box', 'shield', 'arrow', 'trees', 'waves'],
};

/// What a set may add. Without `hospital`, hospitals look like clinics; without `home1`, houses stay plain shapes;
/// without the other houses or `block`, every house is `home1`.
const extraPictures = <String>{'hospital', 'home1', 'home2', 'home3', 'block'};

const Set<String> drawnPictures = {...neededPictures, ...extraPictures};

/// The layer [withPictures] adds for houses.
const homesLayer = 'findme_homes';

/// MapLibre zooms, one below flutter_map's: the houses come in at the app's zoom 17.
const double homesFrom = 16;

/// [style] (a decoded MapLibre style over Find Me's map) drawn with a set that has [pictures]: the sprite is swapped by
/// the caller, this changes the layers. The badges have none, so the default map stays as it was.
///
/// - Places: a hospital gets its own picture (the badges share one with clinics and pharmacies), and the pictures
///   grow as you zoom in, since a building needs more room than a badge to be read.
/// - Houses: one new layer puts a house on each building, under every name and place: MapLibre places the lowest
///   symbol layer last and drops what doesn't fit, so a house never hides a name, a place or a house number, and a
///   crowded block shows only as many as there is room for.
Map<String, dynamic> withPictures(
  Map<String, dynamic> style,
  Set<String> pictures,
) {
  final layers = style['layers'];
  if (pictures.isEmpty || layers is! List) return style;
  final out = <Object?>[];
  var homesAt = -1; // after the last layer that draws buildings, or before the first names
  var buildings = false;
  for (final layer in layers) {
    if (layer is! Map) {
      out.add(layer);
      continue;
    }
    if (layer['source-layer'] == 'buildings' && layer['type'] == 'fill') {
      buildings = true;
    }
    if (homesAt < 0 && layer['type'] == 'symbol') homesAt = out.length;
    out.add(_isPlaces(layer) ? _places(layer, pictures) : layer);
  }
  if (buildings && pictures.contains('home1')) {
    out.insert(homesAt < 0 ? out.length : homesAt, _homes(pictures));
  }
  return {...style, 'layers': out};
}

bool _isPlaces(Map<Object?, Object?> layer) =>
    layer['type'] == 'symbol' &&
    layer['source-layer'] == 'pois' &&
    (layer['layout'] as Map?)?['icon-image'] is List;

Map<String, Object?> _places(
  Map<Object?, Object?> layer,
  Set<String> pictures,
) {
  final layout = (layer['layout']! as Map).cast<String, Object?>();
  return {
    ...layer.cast<String, Object?>(),
    'layout': {
      ...layout,
      if (pictures.contains('hospital'))
        'icon-image': [
          'match',
          ['get', 'kind'],
          'hospital',
          'hospital',
          layout['icon-image'],
        ],
      'icon-size': [
        'interpolate',
        ['linear'],
        ['zoom'],
        13,
        0.6,
        16,
        0.78,
        18,
        1.05,
      ],
      // Any larger, and pictures push out the names of places next to them. They have a clear edge of their own.
      'icon-padding': 0,
      // The name clears the wider picture.
      if (layout.containsKey('text-offset')) 'text-offset': [1.3, 0],
    },
  };
}

/// Buildings at least this tall (metres, where OpenStreetMap knows) are drawn as a block of flats.
const _tall = 20;

/// The building's own number in the map file; 0 in a file without them, which shows every building as `home1`.
const List<Object> _number = [
  'to-number',
  ['id'],
  0,
];

Map<String, Object?> _homes(Set<String> pictures) => {
  'id': homesLayer,
  'type': 'symbol',
  'source': 'protomaps',
  'source-layer': 'buildings',
  'minzoom': homesFrom,
  'filter': [
    'all',
    [
      '==',
      ['get', 'kind'],
      'building',
    ],
    // One building in three at first: a dense quarter has room for no more, and MapLibre need not try them all.
    [
      'any',
      [
        '>=',
        ['zoom'],
        homesFrom + 1,
      ],
      [
        '==',
        ['%', _number, 3],
        0,
      ],
    ],
  ],
  'layout': {
    'icon-image': [
      'case',
      [
        '>=',
        [
          'to-number',
          ['get', 'height'],
          0,
        ],
        _tall,
      ],
      if (pictures.contains('block')) 'block' else 'home1',
      // Which house: from the building's number, so it is the same house every time.
      [
        'match',
        [
          '%',
          [
            'floor',
            ['/', _number, 3],
          ],
          3,
        ],
        1,
        if (pictures.contains('home2')) 'home2' else 'home1',
        2,
        if (pictures.contains('home3')) 'home3' else 'home1',
        'home1',
      ],
    ],
    'icon-size': [
      'interpolate',
      ['linear'],
      ['zoom'],
      homesFrom,
      0.6,
      18,
      1,
    ],
    'icon-padding': 1,
  },
};
