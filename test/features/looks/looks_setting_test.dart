import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/looks/presentation/looks_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> pump(
    WidgetTester t,
    Widget child, {
    String? avatar,
    double width = 400,
    double text = 1,
  }) async {
    t.view
      ..physicalSize = Size(width, 2000)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = MockFriends();
    when(repo.me).thenAnswer(
      (_) async => Me(name: 'Đạt', friendCode: 'K7QM-3XPA', avatar: avatar),
    );
    when(repo.relations).thenAnswer((_) async => Relations.empty);
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(auth: fakeAuth(), friends: repo),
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
    final c = ProviderScope.containerOf(t.element(find.byType(Scaffold)));
    await c.read(friendsControllerProvider.notifier).refresh();
    await t.pump();
    await t.pump();
    return c;
  }

  testWidgets('a tapped outfit is worn everywhere Furr is shown', (t) async {
    final c = await pump(
      t,
      const Column(
        children: [
          SizedBox(width: 50, height: 50, child: FurrPicture()),
          OutfitSetting(),
        ],
      ),
    );
    String shown() =>
        (t
                    .widget<Image>(
                      find.descendant(
                        of: find.byType(FurrPicture),
                        matching: find.byType(Image),
                      ),
                    )
                    .image
                as AssetImage)
            .assetName;
    expect(shown(), FurrOutfit.plain.asset);
    await t.tap(find.text(s.outfitRaincoat));
    await t.pump();
    expect(c.read(looksProvider).outfit, FurrOutfit.raincoat);
    expect(shown(), FurrOutfit.raincoat.asset);
    expect(
      t.getSemantics(find.bySemanticsLabel(s.outfitRaincoat)),
      isSemantics(isButton: true, isSelected: true),
    );
  });

  testWidgets('with a profile picture it says where the outfit shows', (
    t,
  ) async {
    await pump(t, const OutfitSetting());
    expect(find.text(s.outfitNote), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await pump(t, const OutfitSetting(), avatar: 'media-1');
    expect(find.text(s.outfitPhotoNote), findsOneWidget);
  });

  testWidgets('a tapped trail style is picked', (t) async {
    final c = await pump(t, const TrailStyleSetting());
    for (final style in TrailStyle.values) {
      expect(find.text(trailStyleName(style)), findsOneWidget);
    }
    await t.tap(find.text(s.trailLine));
    await t.pump();
    expect(c.read(looksProvider).trail, TrailStyle.line);
  });

  testWidgets('fits a narrow phone with large text, three to a row', (t) async {
    await pump(
      t,
      const Column(children: [OutfitSetting(), TrailStyleSetting()]),
      width: 250, // what a 320 px phone leaves inside the panel
      text: 1.5,
    );
    expect(t.takeException(), isNull);
    final first = t.getTopLeft(find.bySemanticsLabel(s.outfitPlain));
    final third = t.getTopLeft(find.bySemanticsLabel(s.outfitRaincoat));
    expect(third.dy, first.dy);
  });
}
