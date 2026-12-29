import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/looks/presentation/look_tiles.dart';
import 'package:findme/features/looks/presentation/map_pictures_setting.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';
import 'picture_set_file.dart';

void main() {
  late Directory tmp;
  Uint8List? next;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('sets');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<ProviderContainer> pump(
    WidgetTester t, {
    bool own = false,
    double width = 400,
    double text = 1,
  }) async {
    t.view
      ..physicalSize = Size(width, 1200)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          styleHasPicturesProvider.overrideWith((_) async => own),
          pictureSetStoreProvider.overrideWithValue(
            PictureSetStore(() async => tmp),
          ),
          packPickerProvider.overrideWithValue(() async => next),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: w!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(child: MapPicturesSetting()),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    return ProviderScope.containerOf(t.element(find.byType(Scaffold)));
  }

  testWidgets('a tapped set is picked', (t) async {
    final c = await pump(t);
    expect(find.text(s.picturesNote), findsOneWidget);
    for (final p in MapPictures.values) {
      expect(find.text(mapPicturesName(p)), findsOneWidget);
    }
    expect(
      t.getSemantics(find.bySemanticsLabel(s.picturesBadges)),
      isSemantics(isButton: true, isSelected: true),
    );
    await t.tap(find.text(s.picturesOld));
    await t.pump();
    expect(c.read(mapPicturesProvider).value?.set, MapPictures.old);
    expect(
      t.getSemantics(find.bySemanticsLabel(s.picturesOld)),
      isSemantics(isButton: true, isSelected: true),
    );
  });

  testWidgets('an imported set is listed and picked; delete goes back', (
    t,
  ) async {
    final c = await pump(t);
    next = pictureSetFile();
    await t.tap(find.text(s.mapStyleImport));
    await pumpUntil(
      t,
      find.byWidgetPredicate(
        (w) => w is LookTile && w.label == 'Kẹo ngọt' && w.selected,
      ),
    );
    expect(c.read(picturesPickNameProvider), 'Kẹo ngọt');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(mapPicturesKey), startsWith('file:'));
    // Its own pictures are the preview.
    await pumpUntil(
      t,
      find.descendant(
        of: find.byType(LookTile).last,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter != null,
        ),
      ),
    );
    expect(t.takeException(), isNull);

    await t.tap(find.text('${s.delete} Kẹo ngọt'));
    await pumpUntil(t, find.text('Kẹo ngọt'), findsNothing);
    expect(c.read(mapPicturesProvider).value, plainPictures);
  });

  testWidgets('a refused file says why and changes nothing', (t) async {
    final c = await pump(t);
    next = pictureSetFile(edit: (i) => i.remove('cafe'));
    await t.tap(find.text(s.mapStyleImport));
    await pumpUntil(t, find.text(s.mapStyleError(s.picturesMissing('cafe'))));
    next = utf8.encode('{"findmeStyle": 1}');
    await t.tap(find.text(s.mapStyleImport));
    await pumpUntil(t, find.text(s.mapStyleError(s.picturesNotASet)));
    expect(c.read(mapPicturesProvider).value, plainPictures);
  });

  testWidgets('says why a set does not show on a style with its own pictures', (
    t,
  ) async {
    await pump(t, own: true);
    expect(find.text(s.picturesHiddenNote), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (t) async {
    await pump(t, width: 250, text: 1.5);
    expect(t.takeException(), isNull);
  });
}
