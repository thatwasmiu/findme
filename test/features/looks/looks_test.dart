import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts how often the home screen widget is asked to draw again.
class CountingWidget extends NoTrailWidget {
  int refreshes = 0;
  @override
  Future<void> refresh() async => refreshes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CountingWidget widget;

  ProviderContainer container() {
    widget = CountingWidget();
    final c = ProviderContainer(
      overrides: [trailWidgetProvider.overrideWithValue(widget)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('nothing saved: plain Furr and paw prints', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await savedLooks(), plainLooks);
    expect(container().read(looksProvider), plainLooks);
  });

  test(
    'a pick is saved, read back at the next start, and goes to the widget',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      await c.read(looksProvider.notifier).wear(FurrOutfit.raincoat);
      await c.read(looksProvider.notifier).draw(TrailStyle.line);
      const both = (outfit: FurrOutfit.raincoat, trail: TrailStyle.line);
      expect(c.read(looksProvider), both);
      expect(widget.refreshes, 2);

      final next = container()..read(looksProvider);
      await pumpEventQueue();
      expect(next.read(looksProvider), both);
      expect(await savedLooks(fresh: true), both);
    },
  );

  test('a pick made before the saved looks are read is kept', () async {
    SharedPreferences.setMockInitialValues({furrOutfitKey: 'king'});
    final c = container();
    await c.read(looksProvider.notifier).wear(FurrOutfit.tet);
    await pumpEventQueue();
    expect(c.read(looksProvider).outfit, FurrOutfit.tet);
  });

  test(
    'a name this version does not know is plain Furr, not a crash',
    () async {
      SharedPreferences.setMockInitialValues({
        furrOutfitKey: 'spacesuit',
        trailStyleKey: 'stars',
      });
      expect(await savedLooks(), (
        outfit: FurrOutfit.plain,
        trail: TrailStyle.stars,
      ));
    },
  );

  test('every outfit has its picture in the app', () async {
    for (final o in FurrOutfit.values) {
      final data = await rootBundle.load(o.asset);
      expect(data.lengthInBytes, greaterThan(1000), reason: o.name);
    }
  });
}
