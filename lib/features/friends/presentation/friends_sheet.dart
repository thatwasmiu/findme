import 'dart:async';

import 'package:findme/core/config/version.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/bag/presentation/bag_widgets.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/nearby/presentation/nearby_watch.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/together/domain/together.dart';
import 'package:findme/features/together/presentation/together_controller.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/trail/data/track_repository.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String? _why(String code) => switch (code) {
  'code' => s.friendCodeNotFound,
  'self' => s.friendCodeSelf,
  'already' => s.friendAlready,
  'pending' => s.friendPending,
  'limit' => s.friendLimit,
  'friends' => s.friendGone,
  _ => null,
};

/// 👥 Bạn bè (the web's FriendsPanel.tsx): your code, send a request, answer requests, show friends on the map.
class FriendsSheet extends ConsumerStatefulWidget {
  const FriendsSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    routeSettings: Screen.friends.route,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.92, child: FriendsSheet()),
  );

  @override
  ConsumerState<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends ConsumerState<FriendsSheet> {
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Moments and open asks for the cards (guide 27); the friend list itself refreshes on its own.
    unawaited(
      Future.microtask(
        () => ref.read(togetherControllerProvider.notifier).refresh(),
      ),
    );
  }

  /// Together (guide 27): keeps the moment if they asked within 30 minutes, else asks them.
  Future<void> _together(Friend f) => _act(() async {
    final r = await ref.read(togetherControllerProvider.notifier).tap(f.id);
    if (r.moment == null) return s.togetherAsked(f.name);
    if (mounted) unawaited(_cheer(f.name));
    return s.togetherKept(f.name);
  }, s.togetherAsked(f.name));

  Future<void> _cheer(String name) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ClipOval(
            child: FurrPicture(
              width: 96,
              height: 96,
              alignment: Alignment(0, -0.3),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            s.togetherKept(name),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(s.close)),
      ],
    ),
  );

  /// The card's together line: how many times, and when last.
  String _togetherLine(List<Moment> ms) => ms.isEmpty
      ? ''
      : s.togetherCount(
          ms.length,
          dayMonth(ms.first.at.millisecondsSinceEpoch / 1000),
        );

  /// Gone, and with them "Cả chuyến đi mới".
  Future<void> _remove(Friend f) async {
    final store = ref.read(trackerStoreProvider);
    await ref.read(friendsControllerProvider.notifier).remove(f.id);
    await store.setLastFriends([
      for (final id in await store.lastFriends())
        if (id != f.id) id,
    ]);
  }

  /// One tappable switch row (a CheckboxListTile cannot sit inside the friend card's decoration).
  Widget _check(
    String label, {
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _busy ? null : () => onChanged(!value),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(
          value: value,
          onChanged: _busy ? null : (v) => onChanged(v ?? false),
        ),
        Flexible(child: Text(label)),
      ],
    ),
  );

  /// Pick one of the trips [f] shares with you; the sheet closes and they walk it on the map.
  Future<void> _replayTrip(Friend f) async {
    final t = await openSetting<TripView>(
      context,
      icon: Icons.play_arrow_rounded,
      title: '${s.replay} · ${f.name}',
      child: Builder(
        builder: (context) => MenuPanel(
          children: [
            for (final t in f.gives.trips)
              MenuRow(
                title: t.name,
                subtitle: tripWhen(t),
                arrow: false,
                onTap: () => Navigator.pop(context, t),
              ),
          ],
        ),
      ),
    );
    if (t == null || !mounted) return;
    await _act(() async {
      // Asked like a shown friend, from the trip's start: the answer holds all their shared trips since then. Your
      // own part is not needed, so only a second of it.
      final got = await ref
          .read(trackRepositoryProvider)
          .fetch(
            DateRange(
              from: isoMs(t.from),
              to: isoMs(t.from.add(const Duration(seconds: 1))),
            ),
            friends: '${f.id}~${isoMs(t.from)}~',
          );
      int sec(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
      final points = [
        for (final part in got.friends.where((p) => p.id == f.id))
          for (final p in part.points)
            if (p.t >= sec(t.from) && (t.until == null || p.t <= sec(t.until!)))
              p,
      ];
      if (points.length < 2) return s.tripNoPoints;
      if (!mounted) return null;
      ref
          .read(replayControllerProvider.notifier)
          .startFriend(
            MapFriend(
              id: f.id,
              name: f.name,
              color: friendColor(f.id),
              points: points,
              avatar: f.avatar,
            ),
          );
      Navigator.pop(context);
      return null;
    }, '');
  }

  String _err = '';
  String _note = '';

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Runs one change; [fn] may return its own message instead of [done].
  Future<void> _act(Future<Object?> Function() fn, String done) async {
    setState(() {
      _err = '';
      _note = '';
      _busy = true;
    });
    try {
      final said = await fn();
      if (mounted) setState(() => _note = said is String ? said : done);
    } on AuthExpired {
      ref.read(authControllerProvider.notifier).expired();
    } on AccountMissing {
      ref.read(authControllerProvider.notifier).noAccount();
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _err = e is FriendError
              ? (_why(e.code) ?? s.cantDoTryAgain)
              : s.cantConnect,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(s.nevermind),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(s.delete),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(friendsControllerProvider);
    final ctl = ref.read(friendsControllerProvider.notifier);
    final together = ref.watch(togetherControllerProvider);
    final nearby = ref.watch(nearbyWatchProvider);
    final now = ref.watch(nowProvider);
    final rel = st.relations;
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        children: [
          SheetHeader(icon: Icons.people_alt_rounded, title: s.friendsTitle),
          const SizedBox(height: 8),
          if (st.me != null)
            Row(
              children: [
                Notice(s.yourCodeLabel),
                SelectableText(
                  st.me!.friendCode,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Pill(
                  label: s.copy,
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: st.me!.friendCode),
                    );
                    setState(() => _note = s.codeCopied);
                  },
                ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('code'),
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  decoration: InputDecoration(hintText: s.enterTheirCode),
                ),
              ),
              const SizedBox(width: 6),
              Pill(
                label: s.sendRequest,
                style: PillStyle.on,
                onTap: _busy
                    ? null
                    : () {
                        if (_code.text.trim().isEmpty) return;
                        unawaited(
                          _act(() async {
                            final note = await ctl.send(_code.text);
                            _code.clear();
                            return note;
                          }, s.requestSent),
                        );
                      },
              ),
            ],
          ),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Notice(_err, error: true),
            ),
          if (_note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Notice(_note),
            ),
          if (rel.incoming.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(s.incomingRequests, style: bold),
            for (final r in rel.incoming)
              _Row(
                title: r.name,
                subtitle: s.wantsToBeFriends,
                actions: [
                  Pill(
                    label: s.accept,
                    style: PillStyle.on,
                    onTap: _busy
                        ? null
                        : () => _act(
                            () => ctl.answer(r.id, accept: true),
                            s.friendsNow(r.name),
                          ),
                  ),
                  Pill(
                    label: s.decline,
                    style: PillStyle.ghost,
                    onTap: _busy
                        ? null
                        : () => _act(
                            () => ctl.answer(r.id, accept: false),
                            s.declined,
                          ),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 12),
          Text(s.friendsCount(rel.friends.length), style: bold),
          for (final f in rel.friends)
            _Row(
              lead: AvatarCircle(
                media: f.avatar,
                size: 34,
                border: friendColor(f.id),
                fallback: Initial(f.name, friendColor(f.id)),
              ),
              title: f.name,
              // What they give you, as small icons after the name.
              badges: [
                if (f.gives.trips.isNotEmpty)
                  _Gives(
                    Icons.luggage_rounded,
                    s.tripCount(f.gives.trips.length),
                    count: f.gives.trips.length,
                  ),
                if (f.gives.pins)
                  _Gives(Icons.photo_library_rounded, s.photosCheck),
                if (f.gives.bag) _Gives(Icons.backpack_rounded, s.bagCheck),
              ],
              trail: ref.watch(canCallProvider)
                  ? Pill(
                      label: '',
                      icon: Icons.call_rounded,
                      semanticLabel: s.callFriend(f.name),
                      onTap: () =>
                          ref.read(callsControllerProvider.notifier).call(f),
                    )
                  : null,
              subtitle: [
                if (f.lastTs != null) s.seenAgo(ago(f.lastTs!, now: now())),
                _togetherLine(together.withFriend(f.id)),
              ].where((x) => x.isNotEmpty).join('\n'),
              actions: [
                if (together.askFrom(f.id, now()) != null)
                  Notice(s.togetherAskFrom(f.name)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: st.shownIds.contains(f.id),
                      onChanged: (_) => ctl.toggle(f.id),
                    ),
                    Text(s.showOnMap),
                  ],
                ),
                // Nearby buzz: only a friend who shares live with you can be read.
                if (f.gives.live)
                  Tooltip(
                    message: s.nearbyNeedsLive,
                    child: _check(
                      s.nearbyToggle,
                      value: nearby.watching(f.id),
                      onChanged: (v) async {
                        await nearby.set(f.id, f.name, on: v);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                if (f.gives.trips.isNotEmpty)
                  _ActionRow([
                    Pill(
                      label:
                          '${s.replay} · ${s.tripCount(f.gives.trips.length)}',
                      icon: Icons.play_arrow_rounded,
                      onTap: _busy ? null : () => unawaited(_replayTrip(f)),
                    ),
                  ]),
                // One row, icon over word, so nothing wraps on its own line.
                _ActionRow([
                  if (f.gives.bag)
                    Pill(
                      label: s.bagButton,
                      icon: Icons.backpack_rounded,
                      compact: true,
                      semanticLabel: s.openBagOf(f.name),
                      onTap: () => openFriendBag(
                        context,
                        ref,
                        id: f.id,
                        name: f.name,
                        avatar: f.avatar,
                      ),
                    ),
                  Pill(
                    label: s.togetherButton,
                    icon: Icons.pets_rounded,
                    compact: true,
                    style: together.askFrom(f.id, now()) != null
                        ? PillStyle.on
                        : PillStyle.ghost,
                    semanticLabel: s.togetherLabel(f.name),
                    onTap: _busy ? null : () => unawaited(_together(f)),
                  ),
                  Pill(
                    label: s.share,
                    icon: Icons.share_rounded,
                    compact: true,
                    style: PillStyle.lav,
                    onTap: () => unawaited(
                      openSetting<void>(
                        context,
                        icon: Icons.share_rounded,
                        title: s.shareWith(f.name),
                        child: _FriendSetup(f.id),
                      ),
                    ),
                  ),
                  Pill(
                    label: s.removeFriend,
                    icon: Icons.person_remove_rounded,
                    compact: true,
                    style: PillStyle.danger,
                    onTap: _busy
                        ? null
                        : () async {
                            if (await _confirm(s.removeFriendConfirm(f.name))) {
                              await _act(
                                () => _remove(f),
                                s.friendRemoved(f.name),
                              );
                            }
                          },
                  ),
                ]),
              ],
            ),
          if (rel.friends.isEmpty) Notice(s.noFriendsYet),
          if (rel.outgoing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(s.waiting, style: bold),
            for (final r in rel.outgoing)
              _Row(
                title: r.name,
                subtitle: s.notAnswered,
                actions: [
                  Pill(
                    label: s.cancel,
                    style: PillStyle.ghost,
                    onTap: _busy
                        ? null
                        : () =>
                              _act(() => ctl.remove(r.id), s.requestCancelled),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 12),
          Notice(s.version(appVersion)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.actions,
    this.lead,
    this.trail,
    this.badges = const [],
  });

  final Widget? lead;

  /// At the end of the name's row.
  final Widget? trail;
  final List<Widget> badges;
  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: CardBox(
      tab: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (lead != null) ...[lead!, const SizedBox(width: 8)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ...badges,
                      ],
                    ),
                    if (subtitle.isNotEmpty) Notice(subtitle),
                  ],
                ),
              ),
              if (trail != null) ...[const SizedBox(width: 8), trail!],
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ],
      ),
    ),
  );
}

/// One of the things a friend gives you, as a small icon after their name
/// (with a count for trips), read out by its name.
class _Gives extends StatelessWidget {
  const _Gives(this.icon, this.label, {this.count});

  final IconData icon;
  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Palette.muted),
          if (count != null)
            Text(
              '$count',
              style: TextStyle(color: Palette.muted, fontSize: 12),
            ),
        ],
      ),
    ),
  );
}

/// A row of compact actions sharing the width evenly, with a gap between.
class _ActionRow extends StatelessWidget {
  const _ActionRow(this.pills);

  final List<Widget> pills;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        for (final (i, pill) in pills.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: pill),
        ],
      ],
    ),
  );
}

/// "Chia sẻ với {name}" (the web's FriendsPanel): what this friend sees of you, one switch at a time.
class _FriendSetup extends ConsumerStatefulWidget {
  const _FriendSetup(this.id);

  final String id;

  @override
  ConsumerState<_FriendSetup> createState() => _FriendSetupState();
}

class _FriendSetupState extends ConsumerState<_FriendSetup> {
  /// Yours, newest first; null until they are in.
  List<TripView>? _trips;

  /// The list grows with every trip: only the newest [_few] until "Xem thêm", which says how many are shared, so an
  /// older one that is still shared does not go unnoticed.
  static const _few = 3;
  bool _all = false;

  /// The friends who get every new trip, kept on this phone (trips start here).
  List<String> _auto = [];
  bool _busy = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final auto = await ref.read(trackerStoreProvider).lastFriends();
    if (!mounted) return;
    setState(() => _auto = auto);
    try {
      final trips = await ref.read(tripsRepositoryProvider).list();
      if (mounted) setState(() => _trips = trips);
    } on Object {
      // no trips to pick: the other switches still work
    }
  }

  Future<void> _change(Map<String, Object> edit) async {
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      await ref.read(friendsRepositoryProvider).setSetup(widget.id, edit);
      await ref.read(friendsControllerProvider.notifier).refresh();
    } on AuthExpired {
      ref.read(authControllerProvider.notifier).expired();
    } on AccountMissing {
      ref.read(authControllerProvider.notifier).noAccount();
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _err = e is FriendError
              ? (_why(e.code) ?? s.cantDoTryAgain)
              : s.cantConnect,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _newTrips({required bool on}) async {
    final store = ref.read(trackerStoreProvider);
    final ids = [
      for (final id in await store.lastFriends())
        if (id != widget.id) id,
      if (on) widget.id,
    ];
    await store.setLastFriends(ids);
    if (mounted) setState(() => _auto = ids);
  }

  @override
  Widget build(BuildContext context) {
    final f = ref
        .watch(friendsControllerProvider)
        .relations
        .friends
        .where((x) => x.id == widget.id)
        .firstOrNull;
    if (f == null) return Notice(s.friendGone, error: true);
    final mine = f.mine;
    ValueChanged<bool>? edit(String field) =>
        _busy ? null : (on) => unawaited(_change({field: on}));
    final trips = _trips ?? const <TripView>[];
    final all = _all || trips.length <= _few;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_err.isNotEmpty) ...[
          Notice(_err, error: true),
          const SizedBox(height: 12),
        ],
        MenuPanel(
          children: [
            MenuSwitch(
              icon: Icons.share_location_rounded,
              title: s.liveLocation,
              value: mine.live,
              onChanged: edit('live'),
            ),
            MenuSwitch(
              icon: Icons.photo_library_rounded,
              title: s.sharedPhotos,
              value: mine.pins,
              onChanged: edit('pins'),
            ),
            MenuSwitch(
              icon: Icons.backpack_rounded,
              title: s.bagItems,
              value: mine.bag,
              onChanged: edit('bag'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        MenuPanel(
          title: s.tripsTheySee,
          children: [
            MenuSwitch(
              title: s.newTripsToo,
              value: _auto.contains(f.id),
              onChanged: (on) => unawaited(_newTrips(on: on)),
            ),
            for (final t in all ? trips : trips.take(_few))
              MenuSwitch(
                title: t.name,
                subtitle: tripWhen(t),
                value: mine.trips.contains(t.id),
                onChanged: _busy
                    ? null
                    : (on) => unawaited(
                        _change({
                          'trips': [
                            for (final id in mine.trips)
                              if (id != t.id) id,
                            if (on) t.id,
                          ],
                        }),
                      ),
              ),
            if (!all)
              MenuRow(
                title: s.tripMore,
                subtitle: s.tripsShared(
                  trips.where((t) => mine.trips.contains(t.id)).length,
                  trips.length,
                ),
                arrow: false,
                onTap: () => setState(() => _all = true),
              ),
          ],
        ),
        if (_trips?.isEmpty ?? false) ...[
          const SizedBox(height: 12),
          Notice(s.noTripsYet),
        ],
      ],
    );
  }
}
