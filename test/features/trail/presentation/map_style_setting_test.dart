import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _config = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  mapUrl: 'https://maps.test',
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
  late Directory tmp;
  late ProviderContainer container;
  Uint8List? next;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('styles');
    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(_config),
        mapStyleStoreProvider.overrideWithValue(MapStyleStore(() async => tmp)),
        packPickerProvider.overrideWithValue(() async => next),
      ],
    );
  });
  tearDown(() {
    container.dispose();
    tmp.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester t) => t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MapStyleSetting())),
      ),
    ),
  );

  Future<void> tapImport(WidgetTester t) async {
    await t.runAsync(() async {
      await t.tap(find.text(s.mapStyleImport));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
  }

  testWidgets('an imported style is listed and picked; delete goes back', (
    t,
  ) async {
    await pump(t);
    await t.pumpAndSettle();
    expect(find.text(s.mapStyleDefault), findsOneWidget);
    next = _pack('Đêm');
    await tapImport(t);
    expect(find.text('Đêm'), findsOneWidget);
    expect(container.read(mapStyleChoiceProvider).value, isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(mapStyleKey), isNotNull);

    await t.runAsync(() async {
      await t.tap(find.text('✕'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
    expect(find.text('Đêm'), findsNothing);
    expect(container.read(mapStyleChoiceProvider).value, isNull);
  });

  testWidgets('a refused file says why and changes nothing', (t) async {
    await pump(t);
    await t.pumpAndSettle();
    next = _pack('3D', type: 'fill-extrusion');
    await tapImport(t);
    expect(find.text(s.mapStyleError(s.mapStyleTooHeavy)), findsOneWidget);
    expect(container.read(mapStyleChoiceProvider).value, isNull);
  });

  testWidgets('hidden without a map address', (t) async {
    container.dispose();
    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            apiUrl: 'https://api.test',
            authority: 'https://cognito-idp.x.amazonaws.com/p',
            clientId: 'c',
            webOrigin: 'https://findme.test',
          ),
        ),
      ],
    );
    await pump(t);
    expect(find.text(s.mapStyleTitle), findsNothing);
  });
}
