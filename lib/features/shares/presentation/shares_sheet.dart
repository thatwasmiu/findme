import 'dart:async';
import 'dart:math' as math;

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:findme/features/notes/presentation/notes_controller.dart';
import 'package:findme/features/notes/presentation/notes_sheet.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/shares/presentation/trip_picker.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

/// The link the recipient opens: the web share page.
String shareLink(AppConfig cfg, String id) => '${cfg.web}/s/$id';

/// What is copied or sent: the link, then its PIN on the next line (the page asks for it; travel-heatmap chapter 12 §9).
String linkWithPin(AppConfig cfg, Share link) {
  final url = shareLink(cfg, link.id);
  return link.pin.isEmpty ? url : '$url\n${s.linkPin(link.pin)}';
}

/// Opens the system share sheet; replaceable in tests.
final shareLauncherProvider =
    Provider<Future<void> Function(String text, String url)>(
      (_) => (text, url) async {
        await SharePlus.instance.share(
          ShareParams(title: 'Find Me', text: '$text\n$url'),
        );
      },
    );

const _hour = Duration(hours: 1);
Map<String, (String, Duration)> get _presets => {
  '1h': (s.preset1h, _hour),
  '1d': (s.oneDay, const Duration(days: 1)),
};
String? _invalid(String field) => switch (field) {
  'label' => s.linkBadLabel,
  'expiresAt' => s.linkBadExpiry,
  'limit' => s.linkLimit,
  'trips' => s.tripLinksGone,
  _ => null,
};

/// 🔗 Chia sẻ vị trí (the web's SharePanel.tsx): create, copy, send, renew, pick trips, revoke.
class SharesSheet extends ConsumerStatefulWidget {
  const SharesSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    routeSettings: Screen.shares.route,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.92, child: SharesSheet()),
  );

  @override
  ConsumerState<SharesSheet> createState() => _SharesSheetState();
}

class _SharesSheetState extends ConsumerState<SharesSheet> {
  final _label = TextEditingController();
  List<Share> _shares = [];
  String _preset = '1d';
  DateTime? _custom;
  List<TripView> _trips = [];
  List<String> _picked = []; // the trips a new link shows
  bool _newTrips = false; // opt-in: every trip started from now on, too
  List<String> _autoLinks = []; // the links that get every new trip, kept on this phone (trips start here)
  bool _bag = false; // opt-in: the bag (phone, QR…) for anyone holding the link
  bool _pins = false; // opt-in: photos switched to "Chia sẻ"
  bool _notes =
      true; // viewers may send notes (never stored): on for a new link
  bool _calls = false; // opt-in: anyone holding the link can ring this phone
  String _extending = ''; // id of the link whose "Gia hạn" choices are open
  String _err = '';
  String _note = '';
  bool _busy = false;

  DateTime _now() => ref.read(nowProvider)();
  SharesRepository get _repo => ref.read(sharesRepositoryProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _say({String err = '', String note = ''}) => setState(() {
    _err = err;
    _note = note;
  });

  /// Runs one call; an expired session signs out, other errors go through [onError].
  Future<T?> _run<T>(
    Future<T> Function() fn,
    String Function(Object e) onError,
  ) async {
    try {
      return await fn();
    } on AuthExpired {
      if (mounted) {
        ref
            .read(authControllerProvider.notifier)
            .expired(); // closed meanwhile: the next call will tell
      }
    } on AccountMissing {
      if (mounted) ref.read(authControllerProvider.notifier).noAccount();
    } on Object catch (e) {
      if (mounted) _say(err: onError(e));
    }
    return null;
  }

  String _why(Object e, String fallback) => e is ShareInvalid
      ? (_invalid(e.field) ?? s.invalidInfo)
      : '$fallback: $e';

  Future<void> _refresh() async {
    final list = await _run(_repo.list, s.listNotLoaded);
    if (list != null && mounted) {
      setState(() => _shares = list);
      final auto = await ref.read(trackerStoreProvider).lastLinks();
      final open = [
        for (final id in auto)
          if (list.any((x) => x.id == id && !x.expiredAt(_now()))) id,
      ];
      if (!mounted) return;
      setState(() => _autoLinks = open);
      if (open.length != auto.length) await _saveAuto(open);
      if (!mounted) return;
    }
    try {
      final trips = await ref.read(tripsRepositoryProvider).list();
      if (mounted) setState(() => _trips = trips);
    } on Object {
      // no trips to pick: the link still works without
    }
  }

  Future<void> _saveAuto(List<String> ids) {
    if (mounted) setState(() => _autoLinks = ids);
    return ref.read(trackerStoreProvider).setLastLinks(ids);
  }

  /// A link's "Cả chuyến đi mới" box (under Sửa).
  Future<void> _newTripsFor(Share link, {required bool on}) async {
    await _saveAuto([
      for (final id in _autoLinks)
        if (id != link.id) id,
      if (on) link.id,
    ]);
    if (mounted) {
      _say(
        note: on ? s.newTripsOnFor(link.label) : s.newTripsOffFor(link.label),
      );
    }
  }

  Widget _newTripsCheck({
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => _Check(
    value: value,
    icon: Icons.autorenew_rounded,
    title: s.newTripsToo,
    onChanged: (v) => onChanged(v ?? false),
  );

  Future<void> _create() async {
    _say();
    if (_label.text.trim().isEmpty) return _say(err: _invalid('label')!);
    final picked = _preset == 'custom'
        ? _custom
        : _now().add(_presets[_preset]!.$2);
    final expires = picked == null ? null : capExpiry(picked, _now());
    if (expires == null) return _say(err: _invalid('expiresAt')!);
    setState(() => _busy = true);
    final link = await _run(
      () => _repo.create(
        label: _label.text.trim(),
        expiresAt: isoMs(expires),
        trips: _picked,
        pins: _pins,
        bag: _bag,
        notes: _notes,
        calls: _calls,
      ),
      (e) => _why(e, s.linkNotCreated),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (link == null) return;
    if (_newTrips) await _saveAuto([..._autoLinks, link.id]);
    if (!mounted) return;
    _label.clear();
    setState(() {
      _picked = [];
      _newTrips = false;
      _bag = false;
      _pins = false;
      _notes = true;
      _calls = false;
      _shares = [link, ..._shares];
    });
    _say(note: s.linkCreated);
  }

  Future<void> _copy(Share link) async {
    await Clipboard.setData(
      ClipboardData(text: linkWithPin(ref.read(appConfigProvider), link)),
    );
    _say(note: s.linkCopied(link.label));
  }

  Future<void> _send(Share link) => ref.read(shareLauncherProvider)(
    s.myLocation(link.label),
    linkWithPin(ref.read(appConfigProvider), link),
  );

  /// A renewal: now + [d], but never past 24 h after the link was made. null = it would add no time.
  DateTime? _renewTo(Share link, Duration d) {
    final now = _now();
    final cap = capExpiry(now.add(d), now);
    final to = cap.isAfter(link.lastEnd) ? link.lastEnd : cap;
    return to.isAfter(
          DateTime.parse(link.expiresAt).add(const Duration(minutes: 1)),
        )
        ? to
        : null;
  }

  Future<void> _edit(
    Share link, {
    required String done,
    String? expiresAt,
    List<String>? trips,
    bool? pins,
    bool? bag,
    bool? notes,
    bool? calls,
  }) async {
    _say();
    final n = await _run(
      () => _repo.edit(
        link.id,
        expiresAt: expiresAt,
        trips: trips,
        pins: pins,
        bag: bag,
        notes: notes,
        calls: calls,
      ),
      (e) => _why(e, s.notChanged),
    );
    if (n == null || !mounted) return;
    setState(() {
      _shares = _shares.map((x) => x.id == link.id ? n : x).toList();
    });
    _say(note: done);
  }

  /// A link's "Túi đồ" box (under Sửa): turning it on asks first, off does not.
  Future<void> _bagFor(Share link) async {
    if (link.bag) {
      return await _edit(link, bag: false, done: s.bagClosedFor(link.label));
    }
    if (await _bagOk()) {
      await _edit(link, bag: true, done: s.bagOpenFor(link.label));
    }
  }

  /// A link's "Ảnh chia sẻ" box (under Sửa): turning it on asks first, off does not.
  Future<void> _picsFor(Share link) async {
    if (link.pins) {
      return await _edit(link, pins: false, done: s.photosOffFor(link.label));
    }
    if (await _picsOk()) {
      await _edit(link, pins: true, done: s.photosOnFor(link.label));
    }
  }

  /// Turning the bag on for a link: anyone holding it sees everything in the bag, and links get passed on.
  Future<bool> _bagOk() => _ok(s.bagLinkConfirm);

  /// Turning "Ảnh" on: anyone holding the link sees every shared photo.
  Future<bool> _picsOk() => _ok(s.photosLinkConfirm);

  Future<bool> _ok(String question) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(s.nevermind),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(s.turnOn),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _revoke(Share link) async {
    final expired = link.expiredAt(_now());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(
          expired
              ? s.deleteLinkConfirm(link.label)
              : s.revokeLinkConfirm(link.label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(expired ? s.delete : s.revoke),
          ),
        ],
      ),
    );
    if (ok != true) return;
    _say();
    final done = await _run(
      () => _repo.revoke(link.id).then((_) => true),
      s.notRevoked,
    );
    if (done == true && _autoLinks.contains(link.id)) {
      await _saveAuto(_autoLinks.where((id) => id != link.id).toList());
    }
    if (done == true && mounted) {
      setState(
        () => _shares = [
          for (final x in _shares)
            if (x.id != link.id) x,
        ],
      );
    }
  }

  Future<void> _pickExpiry() async {
    final d = await showDatePicker(
      context: context,
      firstDate: _now(),
      lastDate: _now().add(
        const Duration(days: 1),
      ), // links live at most 24 h; the server checks the hour
      helpText: s.expiresAt,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_now()),
    );
    if (t == null) return;
    setState(
      () => _custom = DateTime(d.year, d.month, d.day, t.hour, t.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = _shares.where((link) => !link.expiredAt(_now())).length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      // The title stays put while the form scrolls under it, so the sheet
      // always says what it is and the plates never slide under the map's bar.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(icon: Icons.link_rounded, title: s.shareLocation),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              // Room above the first plate, which is tipped up a little.
              padding: const EdgeInsets.only(top: 10),
              children: [
                // Notes from viewers of your links while the app runs (never stored): one tap to read and reply.
                if (ref.watch(notesControllerProvider).isNotEmpty) ...[
                  Pill(
                    label: s.notesTitle,
                    icon: Icons.chat_bubble_rounded,
                    badge: ref.watch(
                      notesControllerProvider.select(
                        (c) => c.fold<int>(0, (n, x) => n + x.unread),
                      ),
                    ),
                    onTap: () => unawaited(NotesSheet.open(context)),
                  ),
                  const SizedBox(height: 10),
                ],
                _Plate(s.newLink),
                const SizedBox(height: 6),
                CardBox(
                  tab: false,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('label'),
                        controller: _label,
                        maxLength: 40,
                        decoration: InputDecoration(
                          hintText: s.linkLabelHint,
                          counterText: '',
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            color: Palette.accent,
                          ),
                        ),
                      ),
                      _Caption(s.expiresIn),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final e in _presets.entries)
                            Pill(
                              label: e.value.$1,
                              style: PillStyle.lav,
                              selected: _preset == e.key,
                              onTap: () => setState(() => _preset = e.key),
                            ),
                          Pill(
                            label: _preset == 'custom' && _custom != null
                                ? '${dm(ymd(_custom!))} ${hhmm(_custom!)}'
                                : s.pickDate,
                            icon: Icons.event_rounded,
                            style: PillStyle.lav,
                            selected: _preset == 'custom',
                            onTap: () async {
                              setState(() => _preset = 'custom');
                              await _pickExpiry();
                            },
                          ),
                        ],
                      ),
                      ..._tripPick(
                        _picked,
                        (ids) => setState(() => _picked = ids),
                      ),
                      _newTripsCheck(
                        value: _newTrips,
                        onChanged: (v) => setState(() => _newTrips = v),
                      ),
                      _Caption(s.alsoShow),
                      Row(
                        children: [
                          Expanded(
                            child: _Check(
                              value: _bag,
                              icon: Icons.backpack_rounded,
                              title: s.bagCheck,
                              onChanged: (v) async {
                                final on = v == true && await _bagOk();
                                if (mounted) setState(() => _bag = on);
                              },
                            ),
                          ),
                          Expanded(
                            child: _Check(
                              value: _pins,
                              icon: Icons.photo_library_rounded,
                              title: s.photosCheck,
                              onChanged: (v) async {
                                final on = v == true && await _picsOk();
                                if (mounted) setState(() => _pins = on);
                              },
                            ),
                          ),
                        ],
                      ),
                      _Check(
                        value: _notes,
                        icon: Icons.chat_bubble_rounded,
                        title: s.notesCheck,
                        onChanged: (v) => setState(() => _notes = v == true),
                      ),
                      if (ref.watch(canCallProvider))
                        _Check(
                          value: _calls,
                          icon: Icons.call_rounded,
                          title: s.callsCheck,
                          onChanged: (v) => setState(() => _calls = v == true),
                        ),
                      const SizedBox(height: 10),
                      Pill(
                        label: s.createLink,
                        icon: Icons.add_link_rounded,
                        style: PillStyle.on,
                        onTap: _busy ? null : _create,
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
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _Plate(s.sharedLinks, count: live),
                const SizedBox(height: 6),
                for (final link in _shares) _shareRow(link),
                if (_shares.isEmpty) Notice(s.noLinksYet),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  List<String> _names(Share link) => [
    for (final id in link.trips)
      for (final t in _trips.where((t) => t.id == id)) t.name,
  ];

  /// "Chuyến đi được xem": one button that opens the trip gallery (many
  /// trips stay one tap away), with the picked names under it.
  List<Widget> _tripPick(
    List<String> picked,
    void Function(List<String> ids) onPicked,
  ) {
    if (_trips.isEmpty) {
      return [_Caption(s.tripsTheySee), Notice(s.noTripsYet)];
    }
    final names = [
      for (final t in sortTrips(_trips))
        if (picked.contains(t.id)) t.name,
    ];
    return [
      _Caption(s.tripsTheySee),
      Align(
        alignment: Alignment.centerLeft,
        child: Pill(
          label: names.isEmpty ? s.pickTrips : s.tripsPicked(names.length),
          icon: Icons.luggage_rounded,
          style: PillStyle.lav,
          selected: names.isNotEmpty,
          onTap: () async {
            final ids = await TripPicker.open(
              context,
              trips: _trips,
              picked: picked,
            );
            if (ids != null && mounted) onPicked(ids);
          },
        ),
      ),
      if (names.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 6),
                child: Icon(
                  Icons.luggage_rounded,
                  size: 15,
                  color: Palette.muted,
                ),
              ),
              Expanded(
                child: Text(
                  names.join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Palette.muted, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _shareRow(Share link) {
    // A locked link (too many wrong PINs) can only be revoked, like an expired one.
    final expired = link.expiredAt(_now()) || link.locked;
    final renewals = [
      for (final (text, d) in _presets.values)
        if (_renewTo(link, d) case final to?) (text, to),
    ];
    final editing = _extending == link.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: expired ? 0.7 : 1,
        child: CardBox(
          tab: false,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Gem(on: !expired),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      link.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Palette.ink,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        fontSize: 16,
                        shadows: [
                          Shadow(
                            color: Palette.wordShadow,
                            offset: const Offset(2, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // What else the link shows, as small icons after the name.
                  if (link.bag) _Shows(Icons.backpack_rounded, s.bagCheck),
                  if (link.pins)
                    _Shows(Icons.photo_library_rounded, s.photosCheck),
                  if (link.notes)
                    _Shows(Icons.chat_bubble_rounded, s.notesCheck),
                  if (link.calls) _Shows(Icons.call_rounded, s.callsCheck),
                ],
              ),
              if (_names(link).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 18, top: 2),
                  child: Row(
                    children: [
                      Icon(
                        Icons.luggage_rounded,
                        size: 14,
                        color: Palette.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _names(link).join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Palette.muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 18, top: 2),
                child: Text(
                  s.linkTimes(
                    remaining(link.expiresAt, now: _now()),
                    '${dm(ymd(DateTime.parse(link.createdAt)))} '
                    '${hhmmIso(link.createdAt)}',
                  ),
                  style: TextStyle(
                    color: Palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (link.locked)
                Padding(
                  padding: const EdgeInsets.only(left: 18, top: 2),
                  child: Text(
                    s.linkLocked,
                    style: TextStyle(
                      color: Palette.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else if (link.pin.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 18, top: 2),
                  child: Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 14, color: Palette.muted),
                      const SizedBox(width: 4),
                      Text(
                        s.linkPin(link.pin),
                        style: TextStyle(
                          color: Palette.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              // One row of four, icon over word, so Revoke doesn't drop to a
              // line of its own on a narrow phone.
              Row(
                children: [
                  for (final (i, pill) in [
                    if (!expired)
                      Pill(
                        label: s.copy,
                        icon: Icons.copy_rounded,
                        compact: true,
                        onTap: () => _copy(link),
                      ),
                    if (!expired)
                      Pill(
                        label: s.send,
                        icon: Icons.send_rounded,
                        compact: true,
                        onTap: () => _send(link),
                      ),
                    if (!expired) // an expired link is gone on the server: it can only be removed
                      Pill(
                        label: s.edit,
                        icon: Icons.tune_rounded,
                        compact: true,
                        style: PillStyle.lav,
                        selected: editing,
                        onTap: () =>
                            setState(() => _extending = editing ? '' : link.id),
                      ),
                    Pill(
                      label: expired ? s.delete : s.revoke,
                      icon: expired
                          ? Icons.delete_outline_rounded
                          : Icons.link_off_rounded,
                      compact: true,
                      style: PillStyle.danger,
                      onTap: () => _revoke(link),
                    ),
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: pill),
                  ],
                ],
              ),
              if (editing && !expired)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  // A Material, not a DecoratedBox: the boxes inside are list
                  // tiles, which paint on the nearest Material.
                  child: Material(
                    color: Palette.field,
                    shape: panelShape,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Caption(s.expiresIn),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final (text, to) in renewals)
                                Pill(
                                  label: text,
                                  style: PillStyle.lav,
                                  onTap: () => _edit(
                                    link,
                                    expiresAt: isoMs(to),
                                    done: s.linkRenewed(link.label, text),
                                  ),
                                ),
                              if (renewals.isEmpty)
                                Text(
                                  s.linkFullDay,
                                  style: TextStyle(
                                    color: Palette.muted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                          ..._tripPick(link.trips, (ids) {
                            if (_same(ids, link.trips)) return;
                            unawaited(
                              _edit(
                                link,
                                trips: ids,
                                done: s.linkTripsChanged(link.label),
                              ),
                            );
                          }),
                          _newTripsCheck(
                            value: _autoLinks.contains(link.id),
                            onChanged: (v) =>
                                unawaited(_newTripsFor(link, on: v)),
                          ),
                          _Caption(s.alsoShow),
                          Row(
                            children: [
                              Expanded(
                                child: _Check(
                                  value: link.bag,
                                  icon: Icons.backpack_rounded,
                                  title: s.bagCheck,
                                  onChanged: (_) => _bagFor(link),
                                ),
                              ),
                              Expanded(
                                child: _Check(
                                  value: link.pins,
                                  icon: Icons.photo_library_rounded,
                                  title: s.photosCheck,
                                  onChanged: (_) => _picsFor(link),
                                ),
                              ),
                            ],
                          ),
                          _Check(
                            value: link.notes,
                            icon: Icons.chat_bubble_rounded,
                            title: s.notesCheck,
                            onChanged: (v) => _edit(
                              link,
                              notes: v == true,
                              done: v == true
                                  ? s.notesOnFor(link.label)
                                  : s.notesOffFor(link.label),
                            ),
                          ),
                          // Also when calls are off on the server: an open link can always be closed to them.
                          if (link.calls || ref.watch(canCallProvider))
                            _Check(
                              value: link.calls,
                              icon: Icons.call_rounded,
                              title: s.callsCheck,
                              onChanged: (v) => _edit(
                                link,
                                calls: v == true,
                                done: v == true
                                    ? s.callsOnFor(link.label)
                                    : s.callsOffFor(link.label),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A gold name plate over a part of the sheet, slanted and tipped up, with
/// an optional count.
class _Plate extends StatelessWidget {
  const _Plate(this.text, {this.count});

  final String text;
  final int? count;

  static SlantBorder get _shape => SlantBorder(
    side: BorderSide(color: Palette.goldEdge, width: 2),
    slant: 8,
  );

  @override
  Widget build(BuildContext context) {
    final n = count ?? 0;
    return Transform.rotate(
      angle: -0.04,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: Palette.gold,
              shape: _shape,
              shadows: [slantShadow],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              child: Text(
                text.toUpperCase(),
                style: TextStyle(
                  color: Palette.onGold,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          if (n > 0) ...[
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: ShapeDecoration(
                color: Palette.tile,
                shape: SlantBorder(side: softOutline),
                shadows: [slantShadow],
              ),
              child: SizedBox(
                width: 28,
                height: 22,
                child: Center(
                  child: Text(
                    '$n',
                    style: TextStyle(
                      color: Palette.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small heading inside a panel, in the soft blue (gold stays for the
/// plates and the one button that acts).
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        color: Palette.muted,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        fontSize: 12,
        letterSpacing: 0.6,
      ),
    ),
  );
}

/// A compact checkbox row with the theme's icon, gold when ticked. The words
/// stay on one line (shrinking if they must), so the two boxes side by side
/// line up.
class _Check extends StatelessWidget {
  const _Check({
    required this.value,
    required this.icon,
    required this.title,
    required this.onChanged,
  });

  final bool value;
  final IconData icon;
  final String title;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    visualDensity: VisualDensity.compact,
    controlAffinity: ListTileControlAffinity.leading,
    value: value,
    onChanged: onChanged,
    horizontalTitleGap: 4,
    title: Row(
      children: [
        Icon(icon, size: 18, color: Palette.accent),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              maxLines: 1,
              style: TextStyle(color: Palette.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A small icon after a link's name for what else it shows (the bag, the
/// shared photos), read out by its name.
class _Shows extends StatelessWidget {
  const _Shows(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Icon(icon, size: 16, color: Palette.muted, semanticLabel: label),
  );
}

/// A link's state: a green diamond while it works, grey once it has run out.
class _Gem extends StatelessWidget {
  const _Gem({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: math.pi / 4,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: on ? Palette.live : Palette.muted,
          border: Border.fromBorderSide(
            BorderSide(color: Palette.edge, width: 2),
          ),
        ),
        child: const SizedBox.square(dimension: 10),
      ),
    ),
  );
}
