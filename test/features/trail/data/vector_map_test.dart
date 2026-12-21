import 'dart:convert';
import 'dart:io';

import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('latest.json: the file it names, as a map or as text', () {
    const json = {'file': 'vietnam-20261221.pmtiles', 'bytes': 285578526};
    expect(mapFileFromLatest(json), 'vietnam-20261221.pmtiles');
    expect(mapFileFromLatest(jsonEncode(json)), 'vietnam-20261221.pmtiles');
  });

  test('latest.json: anything else names no file', () {
    expect(mapFileFromLatest(null), isNull);
    expect(mapFileFromLatest('<html>'), isNull);
    expect(mapFileFromLatest(const {'file': '../other.pmtiles'}), isNull);
    expect(mapFileFromLatest(const {'file': 'vietnam-latest.pmtiles'}), isNull);
    expect(mapFileFromLatest(const {'file': 42}), isNull);
  });

  test('the style asset gets the file address as its pmtiles source', () {
    const url = 'https://maps.example.com/vietnam-20261221.pmtiles';
    final template = File(mapStyleAsset).readAsStringSync();
    expect(template, contains('{{PMTILES_URL}}'));
    final style =
        jsonDecode(fillMapStyle(template, url)) as Map<String, dynamic>;
    final sources = style['sources'] as Map<String, dynamic>;
    final source = sources['protomaps'] as Map<String, dynamic>;
    expect(source['url'], 'pmtiles://$url');
    expect(style['layers'], isNotEmpty);
  });
}
