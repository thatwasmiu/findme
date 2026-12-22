import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  group('currentMapFile', () {
    const base = 'https://maps.test';

    test('first start waits for latest.json and remembers its file', () async {
      SharedPreferences.setMockInitialValues({});
      var newer = 0;
      final file = await currentMapFile(
        base,
        () => newer++,
        fetch: (_) async => 'vietnam-20261221.pmtiles',
      );
      expect(file, 'vietnam-20261221.pmtiles');
      expect(
        (await SharedPreferences.getInstance()).getString(mapFileKey),
        'vietnam-20261221.pmtiles',
      );
      expect(newer, 0);
    });

    test('later starts use the remembered file at once', () async {
      SharedPreferences.setMockInitialValues({
        mapFileKey: 'vietnam-20261221.pmtiles',
      });
      final answer = Completer<String?>();
      var newer = 0;
      final file = await currentMapFile(
        base,
        () => newer++,
        fetch: (_) => answer.future,
      );
      expect(file, 'vietnam-20261221.pmtiles'); // before latest.json answered
      answer.complete('vietnam-20270121-z15.pmtiles');
      await pumpEventQueue();
      expect(newer, 1);
      expect(
        (await SharedPreferences.getInstance()).getString(mapFileKey),
        'vietnam-20270121-z15.pmtiles',
      );
    });

    test('no answer and nothing remembered: no file', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await currentMapFile(base, () {}, fetch: (_) async => null),
        isNull,
      );
    });
  });

  test(
    'latest.json: the zoom 15 stream file when named, else the offline file',
    () {
      const both = {
        'file': 'vietnam-20261222.pmtiles',
        'bytes': 285000000,
        'stream': {'file': 'vietnam-20261222-z15.pmtiles', 'maxzoom': 15},
      };
      expect(streamFileFromLatest(both), 'vietnam-20261222-z15.pmtiles');
      expect(
        streamFileFromLatest(jsonEncode(both)),
        'vietnam-20261222-z15.pmtiles',
      );
      expect(mapFileFromLatest(both), 'vietnam-20261222.pmtiles');
      expect(
        streamFileFromLatest(const {'file': 'vietnam-20261222.pmtiles'}),
        'vietnam-20261222.pmtiles',
      );
      expect(
        streamFileFromLatest(const {
          'file': 'vietnam-20261222.pmtiles',
          'stream': {'file': '../evil.pmtiles'},
        }),
        'vietnam-20261222.pmtiles',
      );
      expect(streamFileFromLatest('<html>'), isNull);
    },
  );
}
