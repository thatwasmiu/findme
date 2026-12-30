import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/tracker_sheet.dart';
import 'package:findme/features/tracker/presentation/trip_status.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The map's location controls (above 📷): the round 📍 shares your location live and stops it, the red ⏺ above it
/// (named for a moment while off) records the trail and stops it, live or not, and the round 🧳 on top
/// starts or ends a trip, named beside it for a few seconds when the map opens and when a trip starts or ends. The
/// status chip (or a long press on 📍) opens the 📍 sheet.
class TrackButton extends ConsumerStatefulWidget {
  const TrackButton({super.key});

  @override
  ConsumerState<TrackButton> createState() => _TrackButtonState();
}

class _TrackButtonState extends ConsumerState<TrackButton> {
  /// Keeps "còn 42 phút" moving.
  late final Timer _clock;
  bool _busy = false;

  /// "Bắt đầu chuyến đi" (or "Kết thúc chuyến đi") is spelled out beside 🧳 for a few seconds.
  bool _named = true;
  Timer? _nameOff;

  void _showName() {
    _nameOff?.cancel();
    _nameOff = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _named = false);
    });
    if (!_named) setState(() => _named = true);
  }

  /// "Ghi lại vị trí" is spelled out beside the red ⏺ for a few seconds while it is off.
  bool _recNamed = true;
  Timer? _recNameOff;

  /// Back from the background: what ⏺ and 🧳 start is said again. Not onResume: a permission box or the phone's quick
  /// settings over the app is not leaving it.
  late final AppLifecycleListener _life;

  void _showRecName() {
    _recNameOff?.cancel();
    _recNameOff = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _recNamed = false);
    });
    if (!_recNamed) setState(() => _recNamed = true);
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
    _showName();
    _showRecName();
    _life = AppLifecycleListener(
      onShow: () {
        _showRecName(); // drawn only while not recording
        if (!ref.read(trackerControllerProvider).onTrip) _showName();
      },
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    _nameOff?.cancel();
    _recNameOff?.cancel();
    _life.dispose();
    super.dispose();
  }

  TrackerController get _ctl => ref.read(trackerControllerProvider.notifier);

  /// 📍: live on (the sheet opens if GPS then cannot run), or off. Recording is ⏺'s.
  Future<void> _live(TrackerState st) async {
    unawaited(HapticFeedback.selectionClick());
    if (st.live) {
      return await _run(() => _ctl.setLive(on: false));
    }
    if (!await trackerDisclosed(context)) return;
    await _run(() => _ctl.setLive(on: true));
    await _sheetIfRefused();
  }

  /// The sheet says what is missing and leads to the settings.
  Future<void> _sheetIfRefused() async {
    if (mounted && ref.read(trackerControllerProvider).problem.gps) {
      await TrackerSheet.open(context);
    }
  }

  /// ⏺: the trail goes to `/ingest`, nothing to MQTT; that is live's.
  Future<void> _record(TrackerState st) async {
    unawaited(HapticFeedback.selectionClick());
    if (!st.record && !await trackerDisclosed(context)) return;
    await _run(() => _ctl.setRecord(on: !st.record));
    if (!st.record) await _sheetIfRefused();
  }

  Future<void> _trip(TrackerState st) async {
    unawaited(HapticFeedback.selectionClick());
    if (st.onTrip) {
      final m = st.meter;
      final took = m?.elapsed(ref.read(trackerClockProvider)());
      await _run(_ctl.endTrip);
      // What the trip came to, for a moment. Nothing for one that never moved.
      if (!mounted || m == null || took == null || m.metres == 0) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            s.tripDone(
              kmText(m.metres),
              duration(took.inSeconds),
              kmh(m.averageMs),
            ),
          ),
        ),
      );
      return;
    }
    final p = await _pickPreset();
    if (p == null) return;
    if (!mounted || !await trackerDisclosed(context)) return;
    await _run(() => _ctl.startTrip(p));
    await _sheetIfRefused();
  }

  /// Spinner only while the controller works (GPS prompt, server), not while a sheet or dialog is open.
  Future<void> _run(Future<void> Function() work) async {
    setState(() => _busy = true);
    try {
      await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<TripPreset?> _pickPreset() => showModalBottomSheet<TripPreset>(
    context: context,
    routeSettings: Screen.tripStart.route,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.startTrip,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in TripPreset.values)
                  Pill(
                    label: p.label,
                    style: PillStyle.lav,
                    onTap: () => Navigator.pop(c, p),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(trackerControllerProvider);
    // A trip started or ended: say again what the button does now.
    ref.listen(trackerControllerProvider.select((x) => x.onTrip), (_, _) {
      _showName();
    });
    // Recording stopped: say again what ⏺ does.
    ref.listen(trackerControllerProvider.select((x) => x.record), (_, on) {
      if (!on) _showRecName();
    });
    final (status, bad) = trackerStatus(st, ref.watch(nowProvider)());
    void Function()? tap(Future<void> Function(TrackerState) f) =>
        _busy ? null : () => unawaited(f(st));
    final trip = st.onTrip ? s.endTripLong : s.startTrip;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // A trip is its own thing (named, timed, runs without live): its own round button, named for a moment, since
        // a suitcase alone does not say "start a trip". The round button always carries the name for screen readers.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_named) ...[
              ExcludeSemantics(
                child: _Chip(
                  text: trip,
                  live: false,
                  bad: false,
                  onTap: tap(_trip),
                ),
              ),
              const SizedBox(width: 8),
            ],
            _Round(
              label: trip,
              icon: Icons.luggage_rounded,
              on: st.onTrip,
              size: 56,
              onTap: tap(_trip),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Recording is a thing of its own, live or not.
        // A recorder's red dot, and a white stop square on red while it records (not ▶, which reads as playback).
        // Named for a moment while off, like 🧳; the round button keeps its name for screen readers.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!st.record && _recNamed) ...[
              ExcludeSemantics(
                child: _Chip(
                  text: s.recordLocation,
                  live: false,
                  bad: false,
                  onTap: tap(_record),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _Round(
                label: st.record ? s.stopRecording : s.recordJourney,
                icon: st.record
                    ? Icons.stop_rounded
                    : Icons.fiber_manual_record_rounded,
                on: st.record,
                accent: Palette.rec,
                size: 44,
                onTap: tap(_record),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Chip(
              text: status,
              live: st.on && !bad,
              bad: bad,
              onTap: () => TrackerSheet.open(context),
            ),
            const SizedBox(width: 8),
            _Round(
              label: st.live ? s.liveOff : s.liveOn,
              // Sharing your place, not "go to where I am" (that crosshair is the usual recentre button).
              icon: Icons.share_location_rounded,
              on: st.live,
              size: 56,
              busy: _busy,
              onTap: tap(_live),
              onLongPress: () => TrackerSheet.open(context),
            ),
          ],
        ),
      ],
    );
  }
}

/// A round map button: a raised navy tile, filled with [accent] (gold unless
/// given) while its thing is on.
class _Round extends StatelessWidget {
  const _Round({
    required this.label,
    required this.icon,
    required this.on,
    required this.size,
    required this.onTap,
    this.accent,
    this.onLongPress,
    this.busy = false,
  });

  /// The fill while on (with white on it), and the icon's colour while off.
  final Color? accent;

  final String label;
  final IconData icon;
  final bool on;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final gold = accent == null;
    var fg = gold ? Colors.white : Palette.recDot;
    if (on) fg = gold ? Palette.onGold : Colors.white;
    final rim = on && gold ? Palette.goldEdge : Palette.edge;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: rim, offset: const Offset(0, 3))],
        ),
        child: Material(
          color: on ? accent ?? Palette.gold : Palette.tile,
          shape: CircleBorder(side: BorderSide(color: rim, width: 2)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            onLongPress: onLongPress,
            child: SizedBox.square(
              dimension: size,
              child: busy
                  ? Padding(
                      padding: EdgeInsets.all(size * 0.32),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: fg,
                      ),
                    )
                  : Icon(icon, size: size * 0.55, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small navy panel label; a green dot while GPS runs, red text on a problem.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.text,
    required this.live,
    required this.bad,
    required this.onTap,
  });

  final String text;
  final bool live;
  final bool bad;
  final VoidCallback? onTap;

  static SlantBorder get _shape => SlantBorder(side: softOutline, slant: 7);

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.panel,
    shape: _shape,
    child: InkWell(
      customBorder: _shape,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (live) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.live,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 8),
              ),
              const SizedBox(width: 6),
            ],
            if (bad) ...[
              const Text('⚠️', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 4),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontStyle: FontStyle.italic,
                  color: bad
                      ? Palette.error
                      : live
                      ? Palette.ink
                      : Palette.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
