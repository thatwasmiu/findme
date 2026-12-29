import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/menu_row.dart';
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

/// 🗂️ Các chuyến đi (the web's TripsPanel.tsx): your trips, a row each; a tap opens one with its numbers, album, rename
/// and delete. The yellow button makes one from the range on the map.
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
  List<TripView> _trips = [];
  List<Share> _links = [];
  List<String> _picked = [];
  List<Friend> _friends = [];
  List<String> _pickedFriends = [];
  String _err = '';
  bool _busy = false;

  /// The first answer is in, or failed: until then nothing says "no trips", and no trip is made without its links.
  bool _loaded = false;

  /// Your Look Back trip albums; null = unknown (Look Back away or not set up): no 📖, nothing else changes.
  List<TripAlbum>? _albums;

  /// The numbers of the finished trips opened so far, by trip id; kept while the sheet is open.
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
    } finally {
      if (mounted) setState(() => _loaded = true);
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
    var typed = t.name;
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s.rename),
        content: TextFormField(
          initialValue: typed,
          onChanged: (v) => typed = v,
          maxLength: 60,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, typed.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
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

  /// The trip's own part of your trail, read once and counted here; null: no points in it.
  Future<TripMeter?> _statsOf(TripView t) async {
    if (_stats[t.id] case final known?) return known;
    final got = await ref
        .read(trackRepositoryProvider)
        .fetch(DateRange(from: isoMs(t.from), to: isoMs(t.until ?? _now())));
    if (got.track.points.length < 2) return null;
    final m = TripMeter.ofPoints(got.track.points, t.from);
    if (!t.running) _stats[t.id] = m;
    return m;
  }

  Duration _elapsed(TripView t, TripMeter m) =>
      m.elapsed(t.running ? _now() : t.until ?? _now());

  /// This phone's running trip shows its numbers on its card, as counted so far.
  TripMeter? _liveMeter(TripView t, TrackerState tracker) =>
      t.running && tracker.tripId == t.id ? tracker.meter : null;

  /// One trip in a sheet of its own: its numbers, then what can be done with it. The sheet closes with the thing to do.
  Future<void> _open(TripView t, List<Pin> pins, TrackerState tracker) async {
    // `ignore`: it may fail before the sheet listens; the sheet still says so.
    final stats = _liveMeter(t, tracker) == null
        ? (_statsOf(t)..ignore())
        : null;
    final then = await openSetting<Future<void> Function()>(
      context,
      icon: Icons.route_rounded,
      title: t.name,
      child: Builder(
        builder: (context) {
          MenuRow row(
            IconData icon,
            String title,
            Future<void> Function() then, {
            bool danger = false,
          }) => MenuRow(
            icon: icon,
            title: title,
            danger: danger,
            arrow: false,
            onTap: () => Navigator.pop(context, then),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_when(t), style: TextStyle(color: Palette.muted)),
              const SizedBox(height: 12),
              if (stats != null) ...[
                _TripStats(stats, elapsed: (m) => _elapsed(t, m)),
                const SizedBox(height: 16),
              ],
              MenuPanel(
                children: [
                  if (_canAlbum(t, pins))
                    row(
                      Icons.photo_album_rounded,
                      _albumOf(t) == null ? s.makeAlbum : 'Album',
                      () => _openAlbum(t),
                    ),
                  row(Icons.edit_rounded, s.rename, () => _rename(t)),
                  row(
                    Icons.delete_outline_rounded,
                    s.delete,
                    () => _delete(t),
                    danger: true,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    if (mounted) await then?.call();
  }

  Future<void> _newTrip() async {
    final made = await openSetting<bool>(
      context,
      icon: Icons.add_rounded,
      title: s.makeTrip,
      child: _NewTrip(
        name: autoName(_now()),
        links: _links,
        friends: _friends,
        picked: _picked,
        pickedFriends: _pickedFriends,
        onLinks: (ids) {
          _picked = ids;
          return _store.setLastLinks(ids);
        },
        onFriends: (ids) {
          _pickedFriends = ids;
          return _store.setLastFriends(ids);
        },
        create: _fromHistory,
        message: _message,
      ),
    );
    if ((made ?? false) && mounted) await _act(() async {});
  }

  /// The range being viewed, up to now while it reaches today (the web's `historyWindow`). A minute short: the server
  /// refuses an end in its future, and this phone's clock may run ahead.
  Future<void> _fromHistory(String name) {
    final now = _now();
    return _repo.fromHistory(
      name,
      DateTime.parse(widget.range.from),
      isLive(widget.range, now: now)
          ? now.subtract(const Duration(minutes: 1))
          : DateTime.parse(widget.range.to),
      links: _picked,
      friends: _pickedFriends,
    );
  }

  /// "07:56 → 08:56 · 1 giờ"; with the day when the name doesn't say it, and with both when it ended on another day.
  String _when(TripView t) {
    final day = dm(ymd(t.from.toLocal()));
    final until = t.until;
    if (t.running || until == null) return '$day ${hhmm(t.from)}';
    final lastDay = dm(ymd(until.toLocal()));
    // From the minutes shown, so it always adds up with the two times.
    int minute(DateTime d) => d.millisecondsSinceEpoch ~/ 60000;
    final long = duration((minute(until) - minute(t.from)) * 60);
    if (lastDay != day) {
      return '$day ${hhmm(t.from)} → $lastDay ${hhmm(until)} · $long';
    }
    final shown = t.name.contains(day) ? '' : '$day ';
    return '$shown${hhmm(t.from)} → ${hhmm(until)} · $long';
  }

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
          MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom,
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
  ) {
    final running = _trips.where((t) => t.running).toList();
    final past = _trips.where((t) => !t.running).toList();
    return ListView(
      padding: const EdgeInsets.only(top: 14),
      children: [
        Pill(
          label: s.makeFromJourney,
          icon: Icons.add_rounded,
          style: PillStyle.on,
          onTap: _busy || !_loaded ? null : () => unawaited(_newTrip()),
        ),
        if (_err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Notice(_err, error: true),
          ),
        const SizedBox(height: 20),
        if (running.isNotEmpty) ...[
          MenuPanel(
            title: s.onTrip,
            children: [for (final t in running) _runningTrip(t, pins, tracker)],
          ),
          const SizedBox(height: 20),
        ],
        if (past.isNotEmpty)
          MenuPanel(
            title: s.pastTrips,
            children: [
              for (final t in past)
                MenuRow(
                  title: t.name,
                  subtitle: _when(t),
                  value: _albumOf(t) == null ? '' : 'Album',
                  preview: _albumOf(t) == null
                      ? null
                      : Icon(
                          Icons.photo_album_rounded,
                          size: 20,
                          color: Palette.accent,
                        ),
                  onTap: _busy
                      ? null
                      : () => unawaited(_open(t, pins, tracker)),
                ),
            ],
          ),
        if (_trips.isEmpty && _loaded && _err.isEmpty) Notice(s.noTripsYet),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _runningTrip(TripView t, List<Pin> pins, TrackerState tracker) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tripLeft(t.until, _now()),
                  style: TextStyle(fontSize: 14, color: Palette.muted),
                ),
              ],
            ),
            if (_liveMeter(t, tracker) case final m?) ...[
              const SizedBox(height: 10),
              TripNumbers(meter: m, elapsed: _elapsed(t, m), columns: 4),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Pill(
                    label: s.endTrip,
                    icon: Icons.stop_rounded,
                    style: PillStyle.on,
                    onTap: _busy ? null : () => _end(t),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: s.tripMore,
                  icon: Icon(Icons.more_vert_rounded, color: Palette.ink),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_open(t, pins, tracker)),
                ),
              ],
            ),
          ],
        ),
      );
}

/// A trip's numbers once they are in: 2 to a row, or why there are none.
class _TripStats extends StatelessWidget {
  const _TripStats(this.stats, {required this.elapsed});

  final Future<TripMeter?> stats;
  final Duration Function(TripMeter) elapsed;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: stats,
    builder: (context, got) {
      if (got.hasError) return Notice(s.cantConnect, error: true);
      if (got.connectionState != ConnectionState.done) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: CircularProgressIndicator(),
          ),
        );
      }
      final m = got.data;
      if (m == null) return Notice(s.tripNoPoints);
      return SoftCard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: TripNumbers(meter: m, elapsed: elapsed(m), columns: 2),
        ),
      );
    },
  );
}

/// A new trip's name and who may see it. Closes with true once the trip is made; what went wrong is said here.
class _NewTrip extends StatefulWidget {
  const _NewTrip({
    required this.name,
    required this.links,
    required this.friends,
    required this.picked,
    required this.pickedFriends,
    required this.onLinks,
    required this.onFriends,
    required this.create,
    required this.message,
  });

  final String name;
  final List<Share> links;
  final List<Friend> friends;
  final List<String> picked;
  final List<String> pickedFriends;
  final Future<void> Function(List<String>) onLinks;
  final Future<void> Function(List<String>) onFriends;
  final Future<void> Function(String name) create;
  final String Function(Object) message;

  @override
  State<_NewTrip> createState() => _NewTripState();
}

class _NewTripState extends State<_NewTrip> {
  late final _name = TextEditingController(text: widget.name);
  late List<String> _picked = widget.picked;
  late List<String> _pickedFriends = widget.pickedFriends;
  String _err = '';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static List<String> _toggled(List<String> ids, String id) =>
      ids.contains(id) ? ids.where((x) => x != id).toList() : [...ids, id];

  Future<void> _create() async {
    setState(() {
      _err = '';
      _busy = true;
    });
    try {
      await widget.create(_name.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _err = widget.message(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('tripName'),
        controller: _name,
        maxLength: 60,
        decoration: InputDecoration(labelText: s.tripName),
      ),
      const SizedBox(height: 12),
      if (widget.links.isNotEmpty) ...[
        MenuPanel(
          title: s.linksSeeTrip,
          children: [
            for (final link in widget.links)
              CheckboxListTile(
                value: _picked.contains(link.id),
                onChanged: (_) {
                  setState(() => _picked = _toggled(_picked, link.id));
                  unawaited(widget.onLinks(_picked));
                },
                title: _Labelled(Icons.link_rounded, link.label),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      if (widget.friends.isNotEmpty) ...[
        MenuPanel(
          title: s.friendsSeeTrip,
          children: [
            for (final f in widget.friends)
              CheckboxListTile(
                value: _pickedFriends.contains(f.id),
                onChanged: (_) {
                  setState(
                    () => _pickedFriends = _toggled(_pickedFriends, f.id),
                  );
                  unawaited(widget.onFriends(_pickedFriends));
                },
                title: _Labelled(Icons.people_alt_rounded, f.name),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      if (widget.links.isNotEmpty || widget.friends.isNotEmpty) ...[
        Text(
          s.tripPicksKept,
          style: TextStyle(fontSize: 13, color: Palette.muted),
        ),
        const SizedBox(height: 16),
      ],
      if (_err.isNotEmpty) ...[
        Notice(_err, error: true),
        const SizedBox(height: 12),
      ],
      Pill(
        label: s.makeTrip,
        style: PillStyle.on,
        onTap: _busy ? null : _create,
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
