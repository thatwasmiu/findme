import 'dart:async';

import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/tracker_sheet.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The map's location controls (above 📷): the round 📍 turns live location on and off, ⏺ above it (shown while
/// live) records the trail and goes off with live, and the round 🧳 on top starts or ends a trip. The status chip (or a long
/// press on 📍) opens the 📍 sheet.
class TrackButton extends ConsumerStatefulWidget {
  const TrackButton({super.key});

  @override
  ConsumerState<TrackButton> createState() => _TrackButtonState();
}

class _TrackButtonState extends ConsumerState<TrackButton> {
  /// Keeps "còn 42 phút" moving.
  late final Timer _clock;
  bool _busy = false;

  /// "Bắt đầu chuyến đi" is spelled out beside 🧳 for a few seconds.
  bool _hint = true;
  Timer? _hintOff;

  void _showHint() {
    _hintOff?.cancel();
    _hintOff = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _hint = false);
    });
    if (!_hint) setState(() => _hint = true);
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
    _showHint();
  }

  @override
  void dispose() {
    _clock.cancel();
    _hintOff?.cancel();
    super.dispose();
  }

  TrackerController get _ctl => ref.read(trackerControllerProvider.notifier);

  /// 📍: live on (the sheet opens if the phone then lacks "Luôn luôn"), or live off and recording with it.
  Future<void> _live(TrackerState s) async {
    unawaited(HapticFeedback.selectionClick());
    if (s.live) {
      return await _run(() async {
        if (s.record) await _ctl.setRecord(on: false);
        await _ctl.setLive(on: false);
      });
    }
    if (!await trackerDisclosed(context)) return;
    await _run(() => _ctl.setLive(on: true));
    if (mounted &&
        ref.read(trackerControllerProvider).problem ==
            TrackerProblem.needAlways) {
      await TrackerSheet.open(context);
    }
  }

  /// ⏺: an option of live. Turning it on was disclosed when live went on.
  Future<void> _record(TrackerState s) async {
    unawaited(HapticFeedback.selectionClick());
    await _run(() => _ctl.setRecord(on: !s.record));
  }

  Future<void> _trip(TrackerState s) async {
    unawaited(HapticFeedback.selectionClick());
    if (s.onTrip) return await _run(_ctl.endTrip);
    final p = await _pickPreset();
    if (p == null) return;
    if (!mounted || !await trackerDisclosed(context)) return;
    await _run(() => _ctl.startTrip(p));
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
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bắt đầu chuyến đi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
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
    final s = ref.watch(trackerControllerProvider);
    // A trip just ended: say again what the pill does.
    ref.listen(trackerControllerProvider.select((x) => x.onTrip), (_, on) {
      if (!on) _showHint();
    });
    final (status, bad) = trackerStatus(s, ref.watch(nowProvider)());
    void Function()? tap(Future<void> Function(TrackerState) f) =>
        _busy ? null : () => unawaited(f(s));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // A trip is its own thing (named, timed, runs without live): its own round button, named for a moment.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!s.onTrip && _hint) ...[
              _Chip(
                text: 'Bắt đầu chuyến đi',
                live: false,
                bad: false,
                onTap: tap(_trip),
              ),
              const SizedBox(width: 8),
            ],
            _Round(
              label: s.onTrip ? 'Kết thúc chuyến đi' : 'Chuyến đi',
              icon: Icons.luggage_rounded,
              on: s.onTrip,
              size: 56,
              onTap: tap(_trip),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Recording is an option of live; still shown if the sheet left it on alone, so it can be stopped here.
        if (s.live || s.record) ...[
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _Round(
              label: s.record ? 'Dừng ghi hành trình' : 'Ghi hành trình',
              icon: s.record ? Icons.stop_rounded : Icons.play_arrow_rounded,
              on: s.record,
              size: 44,
              onTap: tap(_record),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Chip(
              text: status,
              live: s.on && !bad,
              bad: bad,
              onTap: () => TrackerSheet.open(context),
            ),
            const SizedBox(width: 8),
            _Round(
              label: s.live ? 'Tắt vị trí trực tiếp' : 'Bật vị trí trực tiếp',
              icon: Icons.my_location_rounded,
              on: s.live,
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

/// A round map button: white, pink while its thing is on.
class _Round extends StatelessWidget {
  const _Round({
    required this.label,
    required this.icon,
    required this.on,
    required this.size,
    required this.onTap,
    this.onLongPress,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final bool on;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final fg = on ? Palette.ink : Palette.pinkDeep;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [stickerShadow],
        ),
        child: Material(
          color: on ? Palette.pink : Colors.white,
          shape: const CircleBorder(side: stickerOutline),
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

/// White rounded status label; a pink dot while GPS runs, red text on a problem.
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

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.card,
    shape: const StadiumBorder(side: stickerOutline),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (live) ...[
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.pinkDeep,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(dimension: 8),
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
                  fontWeight: FontWeight.w600,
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
