import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/style_gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';

final Uri _home = Uri.parse('https://styles.test');

const _config = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  mapUrl: 'https://maps.test',
  stylesUrl: 'https://styles.test/',
);

Uint8List _pack(String name, {String type = 'fill'}) => utf8.encode(
  jsonEncode({
    'findmeStyle': 1,
    'name': name,
    'style': {
      'version': 8,
      'layers': [
        {
          'id': 'water',
          'type': type,
          'source': 'protomaps',
          'source-layer': 'water',
        },
      ],
    },
  }),
);

void main() {
  group('galleryLink', () {
    test('a pack file on the templates site installs', () {
      expect(
        galleryLink(_home, 'https://styles.test/packs/dem.json'),
        GalleryLink.install,
      );
      expect(
        galleryLink(_home, 'https://styles.test/looks/mua-thu.json'),
        GalleryLink.install,
      );
    });

    test('other pages of the site stay in the app', () {
      expect(galleryLink(_home, 'https://styles.test/'), GalleryLink.stay);
      expect(
        galleryLink(_home, 'https://styles.test/previews/dem.jpg'),
        GalleryLink.stay,
      );
      expect(
        galleryLink(_home, 'https://styles.test/packs/../x.json'),
        GalleryLink.stay,
      );
    });

    test('another site goes to the browser; a pack there is not installed', () {
      expect(
        galleryLink(_home, 'https://evil.test/packs/dem.json'),
        GalleryLink.outside,
      );
      expect(
        galleryLink(_home, 'https://styles.test:8443/packs/dem.json'),
        GalleryLink.outside,
      );
      expect(
        galleryLink(_home, 'https://openstreetmap.org/copyright'),
        GalleryLink.outside,
      );
    });

    test('http and other schemes are blocked', () {
      expect(
        galleryLink(_home, 'http://styles.test/packs/dem.json'),
        GalleryLink.block,
      );
      expect(galleryLink(_home, 'intent://x'), GalleryLink.block);
      expect(galleryLink(_home, 'javascript:alert(1)'), GalleryLink.block);
    });
  });

  group('screen', () {
    late Directory tmp;
    late ProviderContainer container;
    late Future<Uint8List> Function(Uri) fetch;
    void Function(Uri)? tapPack;
    final fetched = <Uri>[];

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('gallery');
      fetched.clear();
      container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(_config),
          mapStyleStoreProvider.overrideWithValue(
            MapStyleStore(() async => tmp),
          ),
          packFetcherProvider.overrideWithValue((u) {
            fetched.add(u);
            return fetch(u);
          }),
          styleGalleryWebProvider.overrideWithValue((home, onPack) {
            tapPack = onPack;
            return Text('page ${home.host}');
          }),
        ],
      );
    });
    tearDown(() {
      container.dispose();
      tmp.deleteSync(recursive: true);
    });

    Future<void> pumpSetting(WidgetTester t) async {
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: _Opener()),
        ),
      );
      await t.pumpAndSettle();
    }

    /// Taps a pack's Download, until the page says [says].
    Future<void> install(WidgetTester t, String id, String says) {
      tapPack!(Uri.parse('https://styles.test/packs/$id.json'));
      return pumpUntil(t, find.text(says));
    }

    testWidgets('Get styles opens the page; Download installs and picks', (
      t,
    ) async {
      await pumpSetting(t);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text(s.mapStyleGalleryTitle), findsOneWidget);
      expect(find.text('page styles.test'), findsOneWidget);

      fetch = (_) async => _pack('Đêm');
      await install(t, 'dem', s.mapStyleInstalled('Đêm'));
      expect(fetched.single.path, '/packs/dem.json');
      expect(container.read(mapStyleChoiceProvider).value, isNotNull);
    });

    testWidgets('a refused pack says why and changes nothing', (t) async {
      await pumpSetting(t);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      fetch = (_) async => _pack('3D', type: 'fill-extrusion');
      await install(t, 'x', s.mapStyleError(s.mapStyleTooHeavy));
      expect(container.read(mapStyleChoiceProvider).value, isNull);
    });

    testWidgets('a failed download says so', (t) async {
      await pumpSetting(t);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      fetch = (_) async => throw const SocketException('offline');
      await install(t, 'dem', s.mapStyleGalleryFailed);
      expect(container.read(mapStyleChoiceProvider).value, isNull);
    });

    testWidgets('a look file installs only the part it has', (t) async {
      await pumpSetting(t);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      fetch = (_) async => utf8.encode(
        jsonEncode({'findmeLook': 1, 'name': 'Sao', 'trail': 'stars'}),
      );
      tapPack!(Uri.parse('https://styles.test/looks/sao.json'));
      await pumpUntil(t, find.text(s.mapStyleInstalled('Sao')));
      expect(container.read(looksProvider).trail, TrailStyle.stars);
      expect(container.read(looksProvider).character, Character.furr);
      expect(container.read(mapStyleChoiceProvider).value, isNull);
    });

    testWidgets('a look file that is not one says why', (t) async {
      await pumpSetting(t);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      fetch = (_) async => _pack('Đêm');
      tapPack!(Uri.parse('https://styles.test/looks/x.json'));
      await pumpUntil(t, find.text(s.mapStyleError(s.lookNotALook)));
    });
  });
}

class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => StyleGalleryScreen.open(context, _home),
      child: const Text('open'),
    ),
  );
}
