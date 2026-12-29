import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/app.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/look_file.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/looks/presentation/looks_setting.dart';
import 'package:findme/features/looks/presentation/own_picker.dart';
import 'package:findme/features/looks/presentation/spot_picture.dart';
import 'package:findme/features/looks/presentation/whole_look_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';
import 'import_files.dart';

Uint8List _colourFile(String panel, String gold, {String? ink}) => utf8.encode(
  jsonEncode({
    'findmeColours': 1,
    'name': 'Rừng',
    'colours': {'panel': panel, 'gold': gold, 'ink': ?ink},
  }),
);

void main() {
  Future<void> fresh() async {
    SharedPreferences.setMockInitialValues({});
    await loadColours();
  }

  setUp(fresh);
  tearDown(fresh);

  late PickedFile? file;
  late FakeSounds sounds;
  final shared = <(String, Uint8List)>[];

  Future<ProviderContainer> pump(
    WidgetTester t,
    Widget child, {
    double width = 400,
    double text = 1,
  }) async {
    t.view
      ..physicalSize = Size(width, 2400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = MockFriends();
    when(
      repo.me,
    ).thenAnswer((_) async => const Me(name: 'Đạt', friendCode: 'K7QM-3XPA'));
    when(repo.relations).thenAnswer((_) async => Relations.empty);
    sounds = FakeSounds();
    shared.clear();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: fakeAuth(), friends: repo),
          importStoreProvider.overrideWithValue(tempStore()),
          ownFilePickerProvider.overrideWithValue((_, _) async => file),
          soundPlayerProvider.overrideWithValue(sounds),
          fileSharerProvider.overrideWithValue(
            (name, bytes) async => shared.add((name, bytes)),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: w!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    return ProviderScope.containerOf(t.element(find.byType(Scaffold)));
  }

  /// Files and pictures are read for real: let them. An import takes as long as the computer needs (a busy CI runner
  /// is slow), so the turns are counted from when its button is ready again.
  Future<void> settle(WidgetTester t) async {
    final since = Stopwatch()..start();
    for (var i = 0; i < 40; i++) {
      if (find.text(s.importBusy).evaluate().isNotEmpty &&
          since.elapsed < const Duration(seconds: 20)) {
        i = 0;
      }
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await t.pump();
    }
  }

  testWidgets('a character of the app, then one of your own, then gone', (
    t,
  ) async {
    file = (name: 'Mèo Mun.png', bytes: (await t.runAsync<Uint8List>(dotPng))!);
    final c = await pump(
      t,
      const Column(
        children: [
          SizedBox(width: 50, height: 50, child: FurrPicture()),
          CharacterSetting(),
        ],
      ),
    );
    Object shown() => t
        .widget<Image>(
          find
              .descendant(
                of: find.byType(FurrPicture),
                matching: find.byType(Image),
              )
              .first,
        )
        .image;
    await t.tap(find.text(s.characterFox));
    await t.pump();
    expect((shown() as AssetImage).assetName, Character.fox.asset);

    await t.tap(find.text(s.importPicture));
    await settle(t);
    expect(find.text('Mèo Mun'), findsOneWidget);
    expect(c.read(looksProvider).ownCharacter, isNotNull);
    expect(shown(), isA<FileImage>());

    await t.tap(find.text('${s.delete} Mèo Mun'));
    await settle(t);
    expect(find.text('Mèo Mun'), findsNothing);
    expect((shown() as AssetImage).assetName, Character.fox.asset);
  });

  testWidgets('a picked character whose file is damaged is the app’s own', (
    t,
  ) async {
    file = (name: 'x.png', bytes: (await t.runAsync<Uint8List>(dotPng))!);
    final c = await pump(
      t,
      const Column(
        children: [
          CharacterSetting(),
          SizedBox(width: 50, height: 50, child: FurrPicture()),
          SpotPicture(MarkerSpot.stop, size: 40, own: StopDot(size: 40)),
        ],
      ),
    );
    await t.tap(find.text(s.importPicture));
    await settle(t);
    final own = c.read(looksProvider).ownCharacter!;
    File(own.path).writeAsStringSync('no picture any more');
    imageCache.clear();
    await c
        .read(looksProvider.notifier)
        .use(Looks(ownCharacter: own, markers: {MarkerSpot.stop: own}));
    await t.pumpWidget(const SizedBox());
    await pump(t, const SizedBox(width: 50, height: 50, child: FurrPicture()));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(find.byType(FurrPicture), findsOneWidget);
  });

  testWidgets('a file that is no picture says so, and nothing changes', (
    t,
  ) async {
    file = (name: 'x.png', bytes: utf8.encode('hello'));
    final c = await pump(t, const CharacterSetting());
    await t.tap(find.text(s.importPicture));
    await settle(t);
    expect(find.text(s.mapStyleError(s.importNotAPicture)), findsOneWidget);
    expect(c.read(looksProvider), plainLooks);
    expect(find.text(s.importPicture), findsOneWidget); // ready again
  });

  testWidgets('one picture for the stops, the pin stays the app’s', (t) async {
    file = (name: 'Nhà.png', bytes: (await t.runAsync<Uint8List>(dotPng))!);
    final c = await pump(t, const MarkersSetting());
    await t.tap(find.text(s.importPicture));
    await settle(t);
    expect(c.read(looksProvider).markers.keys, [MarkerSpot.stop]);
    await t.tap(find.text(s.markerPin));
    await t.pump();
    expect(find.text('📍'), findsOneWidget);
    await t.tap(find.text('Nhà'));
    await settle(t);
    expect(c.read(looksProvider).markers.keys, [
      MarkerSpot.stop,
      MarkerSpot.pin,
    ]);
    await t.tap(find.text(s.mapStyleDefault));
    await settle(t);
    expect(c.read(looksProvider).markers.keys, [MarkerSpot.stop]);
  });

  testWidgets('a trail print of your own, and a style again', (t) async {
    file = (name: 'Lá.png', bytes: (await t.runAsync<Uint8List>(dotPng))!);
    final c = await pump(t, const TrailStyleSetting());
    await t.tap(find.text(s.importPicture));
    await settle(t);
    expect(c.read(looksProvider).ownPrint, isNotNull);
    await t.tap(find.text(s.trailStars));
    await settle(t);
    expect(c.read(looksProvider).ownPrint, isNull);
    expect(c.read(looksProvider).trail, TrailStyle.stars);
  });

  testWidgets('colours that hide the words are refused, with the reason', (
    t,
  ) async {
    file = (
      name: 'x.json',
      bytes: _colourFile('#1e3a6e', '#f5b83d', ink: '#2a4678'),
    );
    await pump(t, const ColoursSetting());
    await t.tap(find.text(s.mapStyleImport));
    await settle(t);
    expect(find.textContaining(s.wordsText), findsWidgets);
    expect(find.textContaining('4.5'), findsOneWidget);
    expect(Palette.now, AppColours.navy);
  });

  testWidgets(
    'a sound plays when picked; one the phone can’t play is refused',
    (t) async {
      file = (name: 'Chuông.wav', bytes: waveFile());
      final c = await pump(t, const SoundsSetting());
      sounds.good = false;
      await t.tap(find.text(s.importSound));
      await settle(t);
      expect(find.text(s.mapStyleError(s.soundNotASound)), findsOneWidget);
      sounds.good = true;
      await t.tap(find.text(s.importSound));
      await settle(t);
      expect(sounds.played, hasLength(1));
      expect(c.read(soundsProvider).value!.keys, [OwnSound.nearby]);
      await t.tap(find.text(s.soundDefault));
      await settle(t);
      expect(c.read(soundsProvider).value, isEmpty);
    },
  );

  testWidgets('share the look; reset asks first, then everything is plain', (
    t,
  ) async {
    file = null;
    final c = await pump(
      t,
      const Column(children: [WholeLookSetting(), ResetLookRow()]),
    );
    await settle(t);
    MenuRow reset() =>
        t.widget<MenuRow>(find.widgetWithText(MenuRow, s.lookReset));
    expect(reset().onTap, isNull); // nothing to reset
    await t.runAsync(
      () => c.read(looksProvider.notifier).play(Character.duckling),
    );
    await settle(t);
    await t.tap(find.text(s.lookShare));
    await settle(t);
    expect(shared.single.$1, 'find-me-look.json');
    expect(utf8.decode(shared.single.$2), contains('duckling'));

    await t.tap(find.text(s.lookReset));
    await settle(t);
    await t.tap(find.text(s.nevermind));
    await settle(t);
    expect(c.read(looksProvider).character, Character.duckling);
    await t.tap(find.text(s.lookReset));
    await settle(t);
    await t.tap(find.text(s.lookResetYes));
    await settle(t);
    expect(c.read(plainLookProvider), isTrue);
    expect(reset().onTap, isNull);
  });

  testWidgets('every picker fits a narrow phone with large text', (t) async {
    file = null;
    await pump(
      t,
      const Column(
        children: [
          CharacterSetting(),
          MarkersSetting(),
          TrailStyleSetting(),
          ColoursSetting(),
          SoundsSetting(),
          WholeLookSetting(),
          ResetLookRow(),
        ],
      ),
      width: 250, // what a 320 px phone leaves inside the panel
      text: 1.5,
    );
    await settle(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('new colours repaint what is on the screen, and keep it open', (
    t,
  ) async {
    tallView(t);
    final store = tempStore();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: fakeAuth()),
          importStoreProvider.overrideWithValue(store),
        ],
        child: const FindMeApp(showTiles: false),
      ),
    );
    await t.pump();
    await t.pump();
    await t.tap(find.bySemanticsLabel('Chia sẻ vị trí').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    final title = find.text('Chia sẻ vị trí');
    Color? ink() => t.widget<Text>(title).style!.color;
    expect(ink(), AppColours.navy.ink);
    final c = ProviderScope.containerOf(t.element(find.byType(FindMeApp)));
    await t.runAsync(
      () => c
          .read(coloursProvider.notifier)
          .import(_colourFile('#fff4e0', '#d1495b')),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(title, findsOneWidget); // the sheet is still open
    expect(ink(), Palette.ink);
    expect(ink(), isNot(AppColours.navy.ink));
    expect(Theme.of(t.element(title)).colorScheme.brightness, Brightness.light);
    await t.pumpWidget(const SizedBox());
  });
}
