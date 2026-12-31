import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter_test/flutter_test.dart';

const Map<String, Object> shogi = {
  'id': 'store-aaaa',
  'name': 'Shogi house',
  'icon': '♟️',
  'lat': 21.0285,
  'lon': 105.8542,
  'url': 'https://shogi.example/play?x=1',
};

void main() {
  test('reads what the server sends, and writes it back the same', () {
    final s = MapStore.tryParse(shogi)!;
    expect(
      (s.id, s.name, s.icon, s.lat, s.lon),
      ('store-aaaa', 'Shogi house', '♟️', 21.0285, 105.8542),
    );
    expect(s.url, Uri.parse('https://shogi.example/play?x=1'));
    expect(s.toJson(), shogi);
  });

  test('a whole number is a place too', () {
    expect(MapStore.tryParse({...shogi, 'lat': 21, 'lon': 105})?.lat, 21.0);
  });

  for (final (what, bad) in <(String, Object?)>[
    ('nothing', null),
    ('not a store', 'x'),
    ('no name', {...shogi}..remove('name')),
    ('a spot off the map', {...shogi, 'lat': 91}),
    ('a longitude off the map', {...shogi, 'lon': -181}),
    ('http', {...shogi, 'url': 'http://shogi.example'}),
    ('a script', {...shogi, 'url': 'javascript:alert(1)'}),
    ('no host', {...shogi, 'url': 'https://'}),
  ]) {
    test('refuses $what', () => expect(MapStore.tryParse(bad), isNull));
  }

  test('one bad store does not hide the others', () {
    final list = parseStores({
      'stores': [
        {...shogi, 'url': 'http://x'},
        shogi,
      ],
    });
    expect(list.map((s) => s.id), ['store-aaaa']);
  });
}
