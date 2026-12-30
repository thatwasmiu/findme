import 'dart:async';

import 'package:findme/core/crash/crash_reports.dart';
import 'package:findme/core/debug/debug_console.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/lag_check.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/map_backdrop.dart';
import 'package:findme/crash_labels.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/welcome_screen.dart';
import 'package:findme/features/calls/presentation/call_layer.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/presentation/map_screen.dart';
import 'package:findme/features/update/presentation/update_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Signed in: the map. Otherwise: the welcome card (starting up, sign-in, or "this login has no map").
class FindMeApp extends ConsumerStatefulWidget {
  const FindMeApp({super.key, this.showTiles = true});

  final bool showTiles;

  @override
  ConsumerState<FindMeApp> createState() => _FindMeAppState();
}

class _FindMeAppState extends ConsumerState<FindMeApp> {
  var _navigator = GlobalKey<NavigatorState>();
  var _messenger = GlobalKey<ScaffoldMessengerState>();
  AppLang? _lang;
  late final AppLifecycleListener _life;

  /// Null in a build without Sentry or the 🐞 console. Without Sentry nothing is sent: the console only asks which
  /// screen is on top.
  final ScreenWatch? _screens = crashReportsOn
      ? ScreenWatch()
      : debugConsoleEnabled
      ? ScreenWatch(send: (_) {})
      : null;

  /// 🐞 Lag: was it the app or the phone?
  late final LagCheck? _lag = debugConsoleEnabled
      ? LagCheck(screen: () => _screens?.current)
      : null;
  late List<NavigatorObserver> _observers = _watchRoutes();

  /// A navigator takes its own observers: a new one (another language) gets new ones.
  List<NavigatorObserver> _watchRoutes() => [
    if (_screens case final screens?) ...[
      if (crashReportsOn) SentryNavigatorObserver(), // times how long each named route takes to open
      screens.observer(),
    ],
  ];

  @override
  void initState() {
    super.initState();
    _screens?.start();
    _lag?.start();
    watchLabels(ProviderScope.containerOf(context, listen: false));
    // Also runs when iOS relaunches the app in the background: tracking that was on carries on.
    unawaited(ref.read(trackerControllerProvider.notifier).resume());
    // A newer build on Google Play: Play's own update box, signed in or not (guide 28). After the first frame, so
    // Play's box opens over the app and not over the splash.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(updateControllerProvider.notifier).check());
    });
    _life = AppLifecycleListener(
      onShow: () {
        if (ref.read(updateControllerProvider) == UpdateState.ready) {
          _offerRestart(); // downloaded while away, or "Restart" was left alone
        } else {
          unawaited(
            ref.read(updateControllerProvider.notifier).check(resumed: true),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    _lag?.stop();
    _screens?.stop();
    super.dispose();
  }

  /// The update is downloaded: a restart installs it.
  void _offerRestart() {
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.updateReady),
          duration: const Duration(seconds: 20),
          action: SnackBarAction(
            label: s.updateRestart,
            onPressed: () => unawaited(
              ref.read(updateControllerProvider.notifier).install(),
            ),
          ),
        ),
      );
  }

  /// Other colours: every widget and every drawing on the screen again, once. Nothing listens to [Palette], and unlike a
  /// new language this keeps what is open, so colours can be tried one after another.
  void _paintAgain() {
    void visit(Element e) {
      e
        ..markNeedsBuild()
        ..visitChildren(visit);
      if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
    }

    visit(context as Element);
  }

  @override
  Widget build(BuildContext context) {
    // Leaving the signed-in phase also closes open sheets and dialogs: they hold that account's data
    // (e.g. secret share links) and would otherwise stay on top of the welcome screen.
    ref.listen(signedInProvider, (_, signedIn) {
      if (!signedIn) _navigator.currentState?.popUntil((r) => r.isFirst);
    });
    ref.listen(coloursProvider, (_, _) => _paintAgain());
    ref.listen(updateControllerProvider, (_, now) {
      if (now == UpdateState.ready) _offerRestart();
    });
    final lang = ref.watch(languageProvider.select((c) => c.lang));
    if (lang != _lang) {
      // ponytail: a language change rebuilds everything from here (the texts read the global `s`, nothing listens
      // to it). The new key and a new navigator start a fresh tree, so open sheets and dialogs close; its ceiling:
      // switching languages loses whatever was open (only done from the account sheet, which closes anyway).
      _lang = lang;
      _navigator = GlobalKey<NavigatorState>();
      _messenger = GlobalKey<ScaffoldMessengerState>();
      _observers = _watchRoutes();
    }
    _screens?.home(switch (ref.watch(authControllerProvider)) {
      AuthPhase.loading => Screen.start,
      AuthPhase.signedIn => Screen.map,
      _ => Screen.signIn,
    });
    return MaterialApp(
      key: ValueKey(lang),
      navigatorKey: _navigator,
      navigatorObservers: _observers,
      scaffoldMessengerKey: _messenger,
      // Material's own widgets have no Vietnamese without flutter_localizations, so they stay English either way.
      locale: Locale(lang.name),
      title: 'Find Me',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (_, child) {
        final app = CallLayer(child: child!);
        return debugConsoleEnabled
            ? DebugOverlay(navigator: _navigator, child: app)
            : app;
      },
      home: ref.watch(signedInProvider)
          ? MapScreen(showTiles: widget.showTiles)
          : const MapBackdrop(child: WelcomeScreen()),
    );
  }
}

/// Shown instead of the app when the build has no config (see docs/guide/02-running-the-app.md).
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: CardBox(
            padding: const EdgeInsets.all(24),
            child: Notice(message, error: true),
          ),
        ),
      ),
    ),
  );
}
