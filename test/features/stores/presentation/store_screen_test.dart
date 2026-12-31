import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/stores/presentation/store_screen.dart';
import 'package:findme/features/trail/presentation/map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import 'stores_ui_test.dart' show marker, shogi, storesHost;

void main() {
  late List<Uri> outside;
  late bool noApp; // nothing on the phone opens the link
  late Uri loaded;
  late ValueChanged<Uri> goTo;
  var backs = 0;

  setUp(() {
    outside = [];
    noApp = false;
  });

  Widget host(Widget child, {MockStores? stores}) => storesHost(
    child,
    stores: stores,
    more: [
      storeWebProvider.overrideWithValue((url, {required onUrl}) {
        loaded = url;
        goTo = onUrl;
        // Holds back like the real page does.
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => didPop ? null : backs++,
          child: const Text('page'),
        );
      }),
      linkOpenerProvider.overrideWithValue((uri) async {
        if (noApp) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
        outside.add(uri);
        return true;
      }),
    ],
  );

  testWidgets("Mở on the card opens the store's own link, nothing added", (
    t,
  ) async {
    final repo = quietStores();
    when(repo.list).thenAnswer((_) async => [shogi]);
    await t.pumpWidget(host(const MapScreen(showTiles: false), stores: repo));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(marker);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(StoreScreen), findsNothing);
    await t.tap(find.text('Mở'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(StoreScreen), findsOneWidget);
    expect(loaded, Uri.parse('https://shogi.example/play?x=1'));
    await t.pumpWidget(const SizedBox()); // stop the polling timers
  });

  testWidgets('the bar says whose page this is, and follows it', (t) async {
    await t.pumpWidget(host(StoreScreen(store: shogi)));
    expect(find.text('Shogi house'), findsOneWidget);
    expect(find.text('shogi.example'), findsOneWidget);
    goTo(Uri.parse('https://pay.example/x'));
    await t.pump();
    expect(find.text('pay.example'), findsOneWidget);
    expect(find.text('shogi.example'), findsNothing);
    // The page itself is not loaded again for it.
    expect(loaded, Uri.parse('https://shogi.example/play?x=1'));

    await t.tap(find.byTooltip('Mở bằng trình duyệt'));
    expect(outside, [Uri.parse('https://pay.example/x')]);
  });

  testWidgets('no app for a link: nothing happens, no error', (t) async {
    noApp = true;
    await t.pumpWidget(host(StoreScreen(store: shogi)));
    await t.tap(find.byTooltip('Mở bằng trình duyệt'));
    await t.pump();
    expect(t.takeException(), isNull);
  });

  testWidgets('← asks the page to go back, it does not leave', (t) async {
    await t.pumpWidget(host(StoreScreen(store: shogi)));
    await t.tap(find.byTooltip('Quay lại'));
    await t.pump();
    expect(backs, 1);
    expect(find.byType(StoreScreen), findsOneWidget);
  });

  testWidgets('✕ closes it', (t) async {
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => StoreScreen.open(context, shogi),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    await t.tap(find.byTooltip('Đóng'));
    await t.pumpAndSettle();
    expect(find.byType(StoreScreen), findsNothing);
  });
}
