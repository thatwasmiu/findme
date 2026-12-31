import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/tracker/data/sense_channel.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play's "prominent disclosure": shown once, before the first location prompt.
const _disclosureKey = 'findme.trackerDisclosure';

/// Google Play's disclosure, once, before anything asks for location. False: declined.
Future<bool> trackerDisclosed(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_disclosureKey) ?? false) return true;
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(s.backgroundLocation),
      content: Text(s.disclosure),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.no)),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(s.agree),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await prefs.setBool(_disclosureKey, true);
  return true;
}

/// The status line and whether it is a problem, shared by the sheet and the map's track button.
(String, bool) trackerStatus(TrackerState st, DateTime now) =>
    switch (st.problem) {
      TrackerProblem.needLocation => (s.needLocation, true),
      TrackerProblem.needAlways => (s.needAlwaysLocation, true),
      TrackerProblem.locationOff => (s.locationSwitchedOff, true),
      TrackerProblem.gpsFailed => (s.gpsWontStart, true),
      TrackerProblem.badToken => (s.badToken, true),
      TrackerProblem.noToken => (s.noToken, true),
      TrackerProblem.noAccount => (s.accountCantRecord, true),
      // GPS runs but the phone starves it: said before "Đang ghi", which would be a lie.
      TrackerProblem.none when st.on && st.saving => (
        s.batterySaverSkews,
        true,
      ),
      TrackerProblem.none =>
        st.onTrip
            ? (s.onTripLeft(tripLeft(st.tripUntil, now)), false)
            : (
                switch ((st.live, st.record)) {
                  (true, true) => s.sharingAndRecording,
                  (true, false) => s.sharingLocation,
                  (false, true) => s.recording,
                  (false, false) => s.locationOff,
                },
                false,
              ),
    };

/// 📍 Vị trí: the live and record switches, trips, and what the tracker is doing. The ingest token is fetched by the controller.
class TrackerSheet extends ConsumerStatefulWidget {
  const TrackerSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    routeSettings: Screen.tracker.route,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.75, child: TrackerSheet()),
  );

  @override
  ConsumerState<TrackerSheet> createState() => _TrackerSheetState();
}

class _TrackerSheetState extends ConsumerState<TrackerSheet> {
  /// Keeps "còn 42 phút" moving while the sheet is open.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  /// Off at once; on only after the disclosure (shown once).
  Future<void> _switch(
    Future<void> Function({required bool on}) set, {
    required bool on,
  }) async {
    if (!on || await trackerDisclosed(context)) await set(on: on);
  }

  Widget _row(
    String key,
    String label, {
    required bool value,
    required Future<void> Function({required bool on}) set,
  }) => Row(
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      Switch(
        key: Key(key),
        value: value,
        activeThumbColor: Palette.onGold,
        onChanged: (v) => unawaited(_switch(set, on: v)),
      ),
    ],
  );

  Future<void> _start(TripPreset p) async {
    if (await trackerDisclosed(context)) {
      await ref.read(trackerControllerProvider.notifier).startTrip(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(trackerControllerProvider);
    final ctl = ref.read(trackerControllerProvider.notifier);
    final now = ref.watch(nowProvider)();
    String when(DateTime? t) =>
        t == null ? s.notYet : ago(t.toIso8601String(), now: now);
    final gps = ref.read(locationSourceProvider);
    final openSettings = gps.openSettings;
    final (status, bad) = trackerStatus(st, now);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        children: [
          SheetHeader(icon: Icons.my_location_rounded, title: s.locationTitle),
          const SizedBox(height: 8),
          Notice(status, error: bad),
          if (st.on && st.saving) Text(s.batterySaverOn),
          // Any combination: live = friends see you now (MQTT); record = your own trail (/ingest).
          _row('live', s.liveLocation, value: st.live, set: ctl.setLive),
          // Asked again with every rebuild: it may change in the phone's settings.
          if (st.live && !st.problem.gps)
            FutureBuilder(
              future: gps.access(),
              builder: (_, a) => a.data == LocationAccess.whileInUse
                  ? Text(
                      s.liveStopsAtRestart,
                      style: TextStyle(fontSize: 13, color: Palette.muted),
                    )
                  : const SizedBox.shrink(),
            ),
          _row('record', s.recordJourney, value: st.record, set: ctl.setRecord),
          // A trip: a named window that ends by itself; its route is uploaded while it runs, whatever the switches.
          const SizedBox(height: 8),
          if (st.onTrip)
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: s.endTrip,
                style: PillStyle.on,
                onTap: () => unawaited(ctl.endTrip()),
              ),
            )
          else ...[
            Text(
              s.startTrip,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in TripPreset.values)
                  Pill(label: p.label, onTap: () => unawaited(_start(p))),
              ],
            ),
          ],
          if (defaultTargetPlatform == TargetPlatform.android) ...[
            const SizedBox(height: 8),
            _row(
              'precise',
              s.preciseLocation,
              value: st.precise,
              set: ctl.setPrecise,
            ),
            // Asked again with every rebuild, like the location access above.
            FutureBuilder(
              future: ref.read(senseChannelProvider).parts(),
              builder: (_, a) {
                final parts = a.data;
                final refused =
                    st.preciseRefused ||
                    (st.precise && parts != null && !parts.allowed);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        s.preciseHint,
                        if (parts != null && !parts.air) s.preciseNoAir,
                      ].join(' '),
                      style: TextStyle(fontSize: 13, color: Palette.muted),
                    ),
                    if (refused) ...[
                      Notice(s.preciseRefused, error: true),
                      Pill(
                        key: const Key('preciseSettings'),
                        label: s.openSettings,
                        onTap: () => unawaited(openSettings()),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
          if (defaultTargetPlatform == TargetPlatform.iOS)
            Row(
              children: [
                Expanded(child: Text(s.showIndicator)),
                Switch(
                  key: const Key('indicator'),
                  value: st.indicator,
                  activeThumbColor: Palette.onGold,
                  onChanged: (v) => unawaited(ctl.setIndicator(on: v)),
                ),
              ],
            ),
          if (st.problem == TrackerProblem.needAlways ||
              st.problem == TrackerProblem.needLocation)
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: s.openSettings,
                onTap: () => unawaited(openSettings()),
              ),
            )
          else if (st.problem.gps)
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: s.openLocationSettings,
                onTap: () => unawaited(gps.openLocationSettings()),
              ),
            ),
          const SizedBox(height: 8),
          Text(s.pointsWaiting(st.queued)),
          Text(s.lastSent(when(st.lastOk))),
          Text(s.lastPoint(when(st.lastFix))),
          if (st.rejected > 0)
            Notice(s.pointsRefused(st.rejected), error: true),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(
              label: s.sendNow,
              style: PillStyle.on,
              onTap: st.sending ? null : () => unawaited(ctl.sendNow()),
            ),
          ),
          if (defaultTargetPlatform == TargetPlatform.android) ...[
            const SizedBox(height: 16),
            Notice(s.batteryOptimization),
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: s.openSettings,
                onTap: () => unawaited(openSettings()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
