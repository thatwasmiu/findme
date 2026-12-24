import 'package:findme/app.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/features/update/data/play_updates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

/// The app asks Play at start; a downloaded update shows "Restart", which installs it.
void main() {
  testWidgets('a downloaded update offers Restart, signed out too', (t) async {
    final play = FakePlayUpdates(
      update: const PlayUpdate(versionCode: 10031, flexible: true),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(
          auth: fakeAuth(token: null),
          playUpdates: play,
        ),
        child: const FindMeApp(showTiles: false),
      ),
    );
    await t.pump();
    await t.pump();
    expect(play.checks, 1);
    expect(play.flexibles, 1);
    expect(find.text(s.updateReady), findsOneWidget);
    await t.pump(const Duration(seconds: 1)); // the bar slides in
    await t.tap(find.text(s.updateRestart));
    await t.pump();
    expect(play.installs, 1);
  });

  testWidgets('no update: no Restart', (t) async {
    final play = FakePlayUpdates();
    await t.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(
          auth: fakeAuth(token: null),
          playUpdates: play,
        ),
        child: const FindMeApp(showTiles: false),
      ),
    );
    await t.pump();
    await t.pump();
    expect(play.checks, 1);
    expect(find.text(s.updateRestart), findsNothing);
  });
}
