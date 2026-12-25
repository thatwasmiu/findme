import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/plans/presentation/plans_tab.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/domain/trip_meter.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/trip_status.dart';
import 'package:findme/features/trail/data/track_repository.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trip_albums/presentation/trip_album_sheet.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String? _why(String code) => switch (code) {
  'running' => s.tripRunning,
  'name' => s.tripBadName,
  'window' => s.tripBadWindow,
  'links' => s.tripLinksGone,
  'friends' => s.friendGone,
  _ => null,
};

/// 🗂️ Các chuyến đi (the web's TripsPanel.tsx): your trips; end, rename, delete; make one from the range on the map.
/// Its second tab is Kế hoạch, your plans (plan pins).
/// The ticked links get every new trip, also the ones started with ▶, the tile or the widget.
class TripsSheet extends ConsumerStatefulWidget {
  const TripsSheet({required this.range, super.key});

  /// The range on the map: "Tạo từ hành trình đang xem" turns it into a trip.
  final DateRange range;

  static Future<void> open(BuildContext context, DateRange range) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        routeSettings: Screen.trips.route,
        useSafeArea: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.92,
          child: TripsSheet(range: range),
        ),
      );

  @override
  ConsumerState<TripsSheet> createState() => _TripsSheetState();
}

class _TripsSheetState extends ConsumerState<TripsSheet> {
  late final _name = TextEditingController(text: autoName(_now()));
  List<TripView> _trips = [];
  List<Share> _links = [];
  List<String> _picked = [];
  List<Friend> _friends = [];
  List<String> _pickedFriends = [];
  String _err = '';
  bool _busy = false;

  /// Your Look Back trip albums; null = unknown (Look Back away or not set up): no 📖, nothing else changes.
  List<TripAlbum>? _albums;

  /// The numbers of the trips whose "Thống kê" was tapped, by trip id; kept while the sheet is open.
  final _stats = <String, TripMeter>{};

  DateTime _now() => ref.read(nowProvider)();
  TripsRepository get _repo => ref.read(tripsRepositoryProvider);
  TrackerStore get _store => ref.read(trackerStoreProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    unawaited(_loadAlbums());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final trips = await _repo.list();
      final links = await ref.read(sharesRepositoryProvider).list();
      final picked = await _store.lastLinks();
      final rel = await ref.read(friendsRepositoryProvider).relations();
      final pickedFriends = await _store.lastFriends();
      if (!mounted) return;
      setState(() {
        _trips = trips;
        _links = links.where((s) => !s.expiredAt(_now())).toList();
        _picked = picked.where((id) => _links.any((s) => s.id == id)).toList();
        _friends = rel.friends;
        _pickedFriends = pickedFriends
            .where((id) => _friends.any((f) => f.id == id))
            .toList();
      });
      // Remembered links and friends that are gone are dropped for good, so ▶, the tile and the widget never send them.
      if (_picked.length != picked.length) await _store.setLastLinks(_picked);
      if (_pickedFriends.length != pickedFriends.length) {
        await _store.setLastFriends(_pickedFriends);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _err = _message(e));
    }
  }

  /// Apart from the trips on purpose: Look Back being slow or away never holds them up or shows an error.
  Future<void> _loadAlbums() async {
    List<TripAlbum>? albums;
    try {
      albums = await ref.read(tripAlbumsRepositoryProvider).list();
    } on Object {
      albums = null;
    }
    if (mounted) setState(() => _albums = albums);
  }

  TripAlbum? _albumOf(TripView t) =>
      _albums?.where((a) => a.tripId == t.id).firstOrNull;

  /// 📖 shows only when Look Back answered and the trip has a ready picture of yours.
  bool _canAlbum(TripView t, List<Pin> pins) =>
      _albums != null && tripPictures(pins, t, _now()).isNotEmpty;

  Future<void> _openAlbum(TripView t) async {
    await TripAlbumSheet.open(context, t, _albumOf(t));
    await _loadAlbums();
  }

  String _message(Object e) =>
      e is TripError ? (_why(e.code) ?? s.cantDoTryAgain) : s.cantConnect;

  Future<void> _act(Future<void> Function() work) async {
    setState(() {
      _err = '';
      _busy = true;
    });
    try {
      await work();
      await _refresh();
    } on Object catch (e) {
      if (mounted) setState(() => _err = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFriend(String id) async {
    final next = _pickedFriends.contains(id)
        ? _pickedFriends.where((x) => x != id).toList()
        : [..._pickedFriends, id];
    setState(() => _pickedFriends = next);
    await _store.setLastFriends(next);
  }

  Future<void> _toggleLink(String id) async {
    final next = _picked.contains(id)
        ? _picked.where((x) => x != id).toList()
        : [..._picked, id];
    setState(() => _picked = next);
    await _store.setLastLinks(next);
  }

  /// The running trip of this phone ends through the tracker (GPS too); another one only on the server.
  Future<void> _end(TripView t) => _act(() async {
    final tracker = ref.read(trackerControllerProvider);
    if (tracker.tripId == t.id) {
      await ref.read(trackerControllerProvider.notifier).endTrip();
    } else {
      await _repo.end(t.id);
    }
  });

  Future<void> _rename(TripView t) async {
    final c = TextEditingController(text: t.name);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s.rename),
        content: TextField(controller: c, maxLength: 60, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
    c.dispose();
    if (name != null && name != t.name) {
      await _act(() => _repo.rename(t.id, name));
    }
  }

  Future<void> _delete(TripView t) async {
    final alsoAlbum = _albumOf(t) == null ? '' : s.alsoDeletesAlbum;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text('${s.deleteTripConfirm(t.name)}$alsoAlbum'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (!(ok ?? false) || !mounted) return;
    final album = _albumOf(t);
    final albums = ref.read(tripAlbumsRepositoryProvider);
    await _act(() async {
      await _repo.delete(t.id);
      // Its album has no way in once the trip is gone. Best effort: Look Back may be away.
      if (album != null) {
        try {
          await albums.delete(album.id);
        } on Object {
          // Look Back away: the album stays, out of sight.
        }
      }
    });
    await _loadAlbums();
  }

  /// "Thống kê": the trip's own part of your trail, read once and counted here; a second tap hides it.
  Future<void> _toggleStats(TripView t) async {
    if (_stats.containsKey(t.id)) {
      setState(() => _stats.remove(t.id));
      return;
    }
    setState(() {
      _err = '';
      _busy = true;
    });
    try {
      final got = await ref
          .read(trackRepositoryProvider)
          .fetch(DateRange(from: isoMs(t.from), to: isoMs(t.until ?? _now())));
      if (!mounted) return;
      final m = TripMeter.ofPoints(got.track.points, t.from);
      setState(() {
        got.track.points.length < 2 ? _err = s.tripNoPoints : _stats[t.id] = m;
      });
    } on Object {
      if (mounted) setState(() => _err = s.cantConnect);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// This phone's running trip shows its numbers by itself, as counted so far.
  TripMeter? _meterOf(TripView t, TrackerState tracker) =>
      t.running && tracker.tripId == t.id ? tracker.meter : _stats[t.id];

  /// The range being viewed, up to now while it reaches today (the web's `historyWindow`). A minute short: the server
  /// refuses an end in its future, and this phone's clock may run ahead.
  Future<void> _fromHistory() => _act(() async {
    final now = _now();
    await _repo.fromHistory(
      _name.text.trim(),
      DateTime.parse(widget.range.from),
      isLive(widget.range, now: now)
          ? now.subtract(const Duration(minutes: 1))
          : DateTime.parse(widget.range.to),
      links: _picked,
      friends: _pickedFriends,
    );
    _name.text = autoName(_now());
  });

  String _when(TripView t) => t.running
      ? (t.until == null ? s.onTrip : s.onTripLeft(tripLeft(t.until, _now())))
      : '${dm(ymd(t.from.toLocal()))} ${hhmm(t.from.toLocal())} → '
            '${t.until == null ? '' : '${dm(ymd(t.until!.toLocal()))} ${hhmm(t.until!.toLocal())}'}';

  @override
  Widget build(BuildContext context) {
    final pins = ref.watch(pinsControllerProvider);
    return _body(context, pins, ref.watch(trackerControllerProvider));
  }

  Widget _body(BuildContext context, List<Pin> pins, TrackerState tracker) =>
      Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        // Two tabs: your trips, and your plans (plan pins).
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                      tabs: [
                        Tab(text: s.tripsTitle),
                        Tab(text: s.plansTitle),
                      ],
                    ),
                  ),
                  Pill(
                    label: '✕',
                    style: PillStyle.ghost,
                    semanticLabel: s.close,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _tripsList(context, pins, tracker),
                    const PlansTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _tripsList(
    BuildContext context,
    List<Pin> pins,
    TrackerState tracker,
  ) => ListView(
    padding: const EdgeInsets.only(top: 8),
    children: [
      for (final t in _trips)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CardBox(
            tab: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(_when(t), style: const TextStyle(color: Palette.muted)),
                if (_meterOf(t, tracker) case final m?) ...[
                  const SizedBox(height: 6),
                  TripNumbers(
                    meter: m,
                    elapsed: m.elapsed(t.running ? _now() : t.until ?? _now()),
                    columns: 4,
                  ),
                ],
                const SizedBox(height: 8),
                // One row, icon over word, so nothing wraps on its own line.
                Row(
                  children: [
                    for (final (i, pill) in [
                      if (t.running)
                        Pill(
                          label: s.endTrip,
                          icon: Icons.stop_rounded,
                          compact: true,
                          style: PillStyle.on,
                          onTap: _busy ? null : () => _end(t),
                        ),
                      if (_canAlbum(t, pins))
                        Pill(
                          label: _albumOf(t) == null ? s.makeAlbum : 'Album',
                          icon: Icons.photo_album_rounded,
                          compact: true,
                          style: PillStyle.lav,
                          onTap: _busy ? null : () => unawaited(_openAlbum(t)),
                        ),
                      if (!t.running || tracker.tripId != t.id)
                        Pill(
                          label: s.tripStats,
                          icon: Icons.speed_rounded,
                          compact: true,
                          selected: _stats.containsKey(t.id),
                          style: PillStyle.lav,
                          onTap: _busy
                              ? null
                              : () => unawaited(_toggleStats(t)),
                        ),
                      Pill(
                        label: s.rename,
                        icon: Icons.edit_rounded,
                        compact: true,
                        style: PillStyle.lav,
                        onTap: _busy ? null : () => _rename(t),
                      ),
                      Pill(
                        label: s.delete,
                        icon: Icons.delete_outline_rounded,
                        compact: true,
                        style: PillStyle.danger,
                        onTap: _busy ? null : () => _delete(t),
                      ),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: pill),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      if (_trips.isEmpty) Notice(s.noTripsYet),
      const SizedBox(height: 12),
      TextField(
        key: const Key('tripName'),
        controller: _name,
        maxLength: 60,
        decoration: InputDecoration(labelText: s.tripName),
      ),
      if (_links.isNotEmpty) ...[
        Text(
          s.linksSeeTrip,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final link in _links)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _picked.contains(link.id),
            onChanged: (_) => unawaited(_toggleLink(link.id)),
            title: _Labelled(Icons.link_rounded, link.label),
          ),
      ],
      if (_friends.isNotEmpty) ...[
        Text(
          s.friendsSeeTrip,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final f in _friends)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _pickedFriends.contains(f.id),
            onChanged: (_) => unawaited(_toggleFriend(f.id)),
            title: _Labelled(Icons.people_alt_rounded, f.name),
          ),
      ],
      const SizedBox(height: 8),
      Pill(
        label: s.makeFromJourney,
        style: PillStyle.on,
        onTap: _busy ? null : _fromHistory,
      ),
      if (_err.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Notice(_err, error: true),
        ),
    ],
  );
}

/// A check box's words with a small icon before them.
class _Labelled extends StatelessWidget {
  const _Labelled(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: Palette.accent),
      const SizedBox(width: 8),
      Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
    ],
  );
}
