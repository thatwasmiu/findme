import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart';
import 'package:findme/features/trail/presentation/style_gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        galleryLink(_home, 'https://styles.test/packs/giay-co.json'),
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
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: MapStyleSetting()),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> install(WidgetTester t, String id) async {
      await t.runAsync(() async {
        tapPack!(Uri.parse('https://styles.test/packs/$id.json'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await t.pumpAndSettle();
    }

    testWidgets('Get styles opens the page; Download installs and picks', (
      t,
    ) async {
      await pumpSetting(t);
      await t.tap(find.text(s.mapStyleGallery));
      await t.pumpAndSettle();
      expect(find.text(s.mapStyleGalleryTitle), findsOneWidget);
      expect(find.text('page styles.test'), findsOneWidget);

      fetch = (_) async => _pack('Đêm');
      await install(t, 'dem');
      expect(fetched.single.path, '/packs/dem.json');
      expect(find.text(s.mapStyleInstalled('Đêm')), findsOneWidget);
      expect(container.read(mapStyleChoiceProvider).value, isNotNull);

      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Đêm'), findsOneWidget);
    });

    testWidgets('a refused pack says why and changes nothing', (t) async {
      await pumpSetting(t);
      await t.tap(find.text(s.mapStyleGallery));
      await t.pumpAndSettle();
      fetch = (_) async => _pack('3D', type: 'fill-extrusion');
      await install(t, 'x');
      expect(find.text(s.mapStyleError(s.mapStyleTooHeavy)), findsOneWidget);
      expect(container.read(mapStyleChoiceProvider).value, isNull);
    });

    testWidgets('a failed download says so', (t) async {
      await pumpSetting(t);
      await t.tap(find.text(s.mapStyleGallery));
      await t.pumpAndSettle();
      fetch = (_) async => throw const SocketException('offline');
      await install(t, 'dem');
      expect(find.text(s.mapStyleGalleryFailed), findsOneWidget);
      expect(container.read(mapStyleChoiceProvider).value, isNull);
    });

    testWidgets('no button without a templates address', (t) async {
      container.dispose();
      container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              apiUrl: 'https://api.test',
              authority: 'https://cognito-idp.x.amazonaws.com/p',
              clientId: 'c',
              webOrigin: 'https://findme.test',
              mapUrl: 'https://maps.test',
            ),
          ),
          mapStyleStoreProvider.overrideWithValue(
            MapStyleStore(() async => tmp),
          ),
        ],
      );
      await pumpSetting(t);
      expect(find.text(s.mapStyleImport), findsOneWidget);
      expect(find.text(s.mapStyleGallery), findsNothing);
    });
  });
}
