import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'import_files.dart';

Uint8List _file(Map<String, String> colours, {String name = 'Rừng'}) => utf8
    .encode(jsonEncode({'findmeColours': 1, 'name': name, 'colours': colours}));

Matcher _refused(ImportProblem p) =>
    throwsA(isA<ImportError>().having((e) => e.problem, 'problem', p));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await loadColours();
  });

  test("the app's own colours pass their own check", () {
    expect(AppColours.navy.unreadable(), isEmpty);
    expect(Palette.now, AppColours.navy);
  });

  test('two colours are enough, and the rest can be read, dark or light', () {
    for (final (panel, gold) in [
      ('#1f4d3a', '#f2a65a'), // forest
      ('#4a1942', '#ff9ecd'), // plum
      ('#101010', '#ffffff'),
      ('#fff4e0', '#d1495b'), // cream
      ('#ffffff', '#1e3a6e'),
      ('#cfe8ff', '#0b5cad'),
    ]) {
      final set = parseColours(_file({'panel': panel, 'gold': gold}));
      expect(set.colours.unreadable(), isEmpty, reason: panel);
    }
  });

  test('every panel and button colour that is taken can be read', () {
    // Whatever two colours a file has: refused, or readable. Never the third.
    const steps = [0x00, 0x33, 0x66, 0x99, 0xCC, 0xFF];
    String hex(int r, int g, int b) =>
        colourHexOf(Color.fromARGB(255, r, g, b));
    var taken = 0;
    var refused = 0;
    for (final r in steps) {
      for (final g in steps) {
        for (final b in steps) {
          for (final gold in ['#f5b83d', '#808080', '#202020']) {
            try {
              final set = parseColours(
                _file({'panel': hex(r, g, b), 'gold': gold}),
              );
              expect(set.colours.unreadable(), isEmpty);
              taken++;
            } on ImportError catch (e) {
              expect(e.problem, ImportProblem.hardToRead);
              refused++;
            }
          }
        }
      }
    }
    expect(taken, greaterThan(refused));
  });

  test('colours that hide the words are refused, and it says which', () {
    try {
      parseColours(
        _file({'panel': '#1e3a6e', 'gold': '#f5b83d', 'ink': '#2a4678'}),
      );
      fail('taken');
    } on ImportError catch (e) {
      expect(e.problem, ImportProblem.hardToRead);
      expect((e.detail! as Unreadable).words, Words.text);
    }
    expect(
      () => parseColours(
        _file({'panel': '#1e3a6e', 'gold': '#f5b83d', 'onGold': '#ffffff'}),
      ),
      _refused(ImportProblem.hardToRead),
    );
  });

  test('files that are no colours are refused', () {
    for (final bytes in <Uint8List>[
      Uint8List(0),
      utf8.encode('[]'),
      utf8.encode('{"findmeColours":2,"name":"x","colours":{}}'),
      _file({'panel': '#1e3a6e'}), // no gold
      _file({'panel': 'navy', 'gold': '#f5b83d'}),
      _file({'panel': '#1e3a6e80', 'gold': '#f5b83d'}), // see-through
      _file({'panel': '#1e3a6e', 'gold': '#f5b83d'}, name: ' '),
      Uint8List(1024 * 1024),
    ]) {
      expect(() => parseColours(bytes), _refused(ImportProblem.notColours));
    }
  });

  test(
    'picked colours are there at the next start, and go when deleted',
    () async {
      final store = tempStore();
      final c = ProviderContainer(
        overrides: [importStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      final choice = c.read(coloursProvider.notifier);
      await choice.import(_file({'panel': '#1f4d3a', 'gold': '#f2a65a'}));
      final id = c.read(coloursProvider)!;
      expect(Palette.panel, const Color(0xFF1F4D3A));
      expect((await savedColours(store: store)).id, id);

      await choice.delete(id);
      expect(c.read(coloursProvider), isNull);
      expect(Palette.now, AppColours.navy);
      expect((await savedColours(store: store)).id, isNull);
    },
  );

  test('a saved file that was damaged, or is gone, is navy and gold', () async {
    final store = tempStore();
    final good = _file({'panel': '#1f4d3a', 'gold': '#f2a65a'});
    final own = await store.install(
      ImportKind.colours,
      'x',
      source: good,
      checked: good,
    );
    SharedPreferences.setMockInitialValues({coloursKey: own.id});
    expect((await savedColours(store: store)).colours.dark, isTrue);
    for (final bad in [
      '{',
      '{"findmeColours":1,"name":"x","colours":{"panel":"#777777","gold":"#777777","ink":"#777777"}}',
    ]) {
      File(own.path).writeAsStringSync(bad);
      expect((await savedColours(store: store)).colours, AppColours.navy);
    }
    File(own.path).deleteSync();
    expect((await savedColours(store: store)).colours, AppColours.navy);
    SharedPreferences.setMockInitialValues({coloursKey: '../../widget'});
    expect((await savedColours(store: store)).colours, AppColours.navy);
  });
}

String colourHexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
