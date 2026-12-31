import 'dart:async';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:findme/core/crash/crash_reports.dart';
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// The screens Sentry tells apart: the ones under everything (start, sign in, map), and every sheet or page over them. A pin or
/// plan card is part of the map.
/// Fixed names: a route's name goes out as it is.
enum Screen {
  start('Start'),
  signIn('Sign in'),
  map('Map'),
  account('Account'),
  avatarCrop('Avatar crop'),
  bag('Bag'),
  bagEditor('Bag editor'),
  bagItem('Bag item'),
  friends('Friends'),
  mapCapture('Map capture'),
  notes('Notes'),
  shares('Shares'),
  store('Store'),
  styleGallery('Style gallery'),
  tracker('Tracker'),
  tripAlbum('Trip album'),
  tripAlbumSetup('Trip album setup'),
  tripPicker('Trip picker'),
  tripStart('Trip start'),
  trips('Trips');

  Screen(this.label);

  final String label;

  /// What a sheet or page is opened with, so that it is timed under its own name. Without one (dialogs) its time and
  /// frames count for the screen below.
  RouteSettings get route => RouteSettings(name: label);
}

/// One frame at 60 Hz. The same line on every phone, so a fast phone's numbers compare with a slow one's (and with the
/// Play Console's); Sentry's own counts, on the openings, use the phone's real refresh rate.
const slowFrame = Duration(microseconds: 16667);

/// The app stood still this long for one frame.
const frozenFrame = Duration(milliseconds: 700);

/// The frames drawn while one screen was on top.
class ScreenVisit {
  ScreenVisit(this.screen, this.start);

  final String screen;
  final DateTime start;
  DateTime? end;
  int total = 0;
  int slow = 0;
  int frozen = 0;

  /// The time the slow frames took beyond their 60th of a second, together.
  Duration late = Duration.zero;
  Duration worst = Duration.zero;

  void add(FrameTiming t) {
    // Waiting for a busy UI thread counts as building: work outside the widgets stalls a frame just as well.
    final build = t.vsyncOverhead + t.buildDuration;
    final longest = build > t.rasterDuration ? build : t.rasterDuration;
    total++;
    if (t.totalSpan > worst) worst = t.totalSpan;
    if (t.totalSpan > frozenFrame) {
      frozen++;
    } else if (longest > slowFrame) {
      slow++;
    }
    if (longest > slowFrame) late += longest - slowFrame;
  }
}

/// Counts slow and frozen frames per screen (guide 21 §13), for as long as each is used: Sentry's own counting stops
/// about three seconds after a screen opened, before anyone scrolls a list or drags the map.
///
/// One report when a screen is left, when the app goes to the background, and every [longest] on a screen that stays
/// open. Nothing runs between frames or in the background.
class ScreenWatch {
  ScreenWatch({void Function(ScreenVisit)? send, DateTime Function()? now})
    : _send = send ?? sendVisit,
      _now = now ?? DateTime.now;

  final void Function(ScreenVisit) _send;
  final DateTime Function() _now;

  static const longest = Duration(minutes: 5);

  /// The engine hands frames over in batches, up to a second late.
  static const _settle = Duration(milliseconds: 1500);

  AppLifecycleListener? _life;
  final _routes = <Route<dynamic>>[];
  final _closed = <ScreenVisit>[];
  ScreenVisit? _open;
  Screen _home = Screen.start;
  bool _hidden = false;

  /// The screen on top now; null in the background.
  String? get current => _open?.screen;

  void start() {
    if (_life != null) return;
    _life = AppLifecycleListener(
      onHide: () => _hide(on: true),
      onShow: () => _hide(on: false),
    );
    WidgetsBinding.instance.addTimingsCallback(frames);
    _turn();
  }

  void stop() {
    if (_life == null) return;
    WidgetsBinding.instance.removeTimingsCallback(frames);
    _life!.dispose();
    _life = null;
    _hide(on: true);
  }

  /// [s] is the screen under every sheet and page now.
  void home(Screen s) {
    _home = s;
    _turn();
  }

  /// For one navigator: a new navigator (another language) needs a new one, and starts with nothing open.
  NavigatorObserver observer() {
    _routes.clear();
    return _Routes(this);
  }

  void _hide({required bool on}) {
    _hidden = on;
    _turn();
  }

  /// Another screen may be on top now.
  void _turn({bool cut = false}) {
    final top = _hidden || _life == null
        ? null
        : _routes.lastOrNull?.settings.name ?? _home.label;
    final open = _open;
    if (open?.screen == top && !cut) return;
    final now = _now();
    if (open != null) {
      open.end = now;
      _closed.add(open);
      Timer(_settle, () {
        _closed.remove(open);
        if (open.total > 0) _send(open);
      });
    }
    _open = top == null ? null : ScreenVisit(top, now);
  }

  @visibleForTesting
  void frames(List<FrameTiming> timings) {
    for (final t in timings) {
      final at = DateTime.fromMicrosecondsSinceEpoch(
        t.timestampInMicroseconds(FramePhase.rasterFinishWallTime),
      );
      // The visit it was drawn in, newest first.
      for (final v in [?_open, ..._closed.reversed]) {
        if (v.start.isAfter(at)) continue;
        v.add(t);
        break;
      }
    }
    final open = _open;
    if (open != null && _now().difference(open.start) >= longest) {
      _turn(cut: true);
    }
  }
}

class _Routes extends NavigatorObserver {
  _Routes(this._watch);

  final ScreenWatch _watch;

  static final Set<String> _names = {for (final s in Screen.values) s.label};

  void _change({Route<dynamic>? gone, Route<dynamic>? come}) {
    _watch._routes.remove(gone);
    if (come != null && _names.contains(come.settings.name)) {
      _watch._routes.add(come);
    }
    _watch._turn();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(come: route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(gone: route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(gone: route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _change(gone: oldRoute, come: newRoute);
}

/// A finished visit as one span: `sentry.op` `ui.screen`, with Sentry's own names for the frame counts.
void sendVisit(ScreenVisit v) {
  Sentry.startSpanSync<void>(
    v.screen,
    (span) => span.end(endTimestamp: v.end),
    parentSpan: null,
    startTimestamp: v.start,
    attributes: {
      'sentry.op': SentryAttribute.string('ui.screen'),
      'frames.total': SentryAttribute.int(v.total),
      'frames.slow': SentryAttribute.int(v.slow),
      'frames.frozen': SentryAttribute.int(v.frozen),
      'frames.delay': SentryAttribute.double(
        v.late.inMicroseconds / Duration.microsecondsPerSecond,
      ),
      '${labelPrefix}worst_frame_ms': SentryAttribute.int(
        v.worst.inMilliseconds,
      ),
    },
  );
}
