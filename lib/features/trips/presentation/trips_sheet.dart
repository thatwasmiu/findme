import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/data/trips_repository.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _why = {
  'running': 'Đang có một chuyến đi rồi.',
  'name': 'Tên chuyến đi cần từ 1 đến 60 ký tự.',
  'window': 'Khoảng thời gian chưa hợp lệ (không ở tương lai, tối đa 31 ngày).',
  'links': 'Có chuyến đi không còn nữa, chọn lại nhé.',
  'friends': 'Có người không còn là bạn bè, chọn lại nhé.',
};

/// 🗂️ Các chuyến đi (the web's TripsPanel.tsx): your trips; end, rename, delete; make one from the range on the map.
/// The ticked links get every new trip, also the ones started with ▶, the tile or the widget.
class TripsSheet extends ConsumerStatefulWidget {
  const TripsSheet({required this.range, super.key});

  /// The range on the map: "Tạo từ hành trình đang xem" turns it into a trip.
  final DateRange range;

  static Future<void> open(BuildContext context, DateRange range) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.85,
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

  DateTime _now() => ref.read(nowProvider)();
  TripsRepository get _repo => ref.read(tripsRepositoryProvider);
  TrackerStore get _store => ref.read(trackerStoreProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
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

  String _message(Object e) => e is TripError
      ? (_why[e.code] ?? 'Không làm được, thử lại nhé.')
      : 'Không kết nối được, thử lại sau chút nhé ✨';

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
        title: const Text('Đổi tên'),
        content: TextField(controller: c, maxLength: 60, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Thôi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('Lưu'),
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(
          'Xoá chuyến đi "${t.name}"? Đường đi vẫn còn trong hành trình của bạn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Thôi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok ?? false) await _act(() => _repo.delete(t.id));
  }

  /// The range being viewed, its end cut at now (the web's `historyWindow`).
  Future<void> _fromHistory() => _act(() async {
    final to = DateTime.parse(widget.range.to);
    final now = _now();
    await _repo.fromHistory(
      _name.text.trim(),
      DateTime.parse(widget.range.from),
      to.isAfter(now) ? now : to,
      links: _picked,
      friends: _pickedFriends,
    );
    _name.text = autoName(_now());
  });

  String _when(TripView t) => t.running
      ? (t.until == null ? 'Đang đi' : 'Đang đi · ${tripLeft(t.until, _now())}')
      : '${dm(ymd(t.from.toLocal()))} ${hhmm(t.from.toLocal())} → '
            '${t.until == null ? '' : '${dm(ymd(t.until!.toLocal()))} ${hhmm(t.until!.toLocal())}'}';

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      12,
      16,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: ListView(
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '🗂️ Các chuyến đi',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
            Pill(
              label: '✕',
              style: PillStyle.ghost,
              semanticLabel: 'Đóng',
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final t in _trips)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(_when(t)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (t.running)
                        Pill(
                          label: 'Kết thúc',
                          style: PillStyle.on,
                          onTap: _busy ? null : () => _end(t),
                        ),
                      Pill(
                        label: 'Đổi tên',
                        style: PillStyle.lav,
                        onTap: _busy ? null : () => _rename(t),
                      ),
                      Pill(
                        label: 'Xoá',
                        style: PillStyle.ghost,
                        onTap: _busy ? null : () => _delete(t),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_trips.isEmpty) const Notice('Chưa có chuyến đi nào.'),
        const SizedBox(height: 12),
        TextField(
          key: const Key('tripName'),
          controller: _name,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Tên chuyến đi'),
        ),
        if (_links.isNotEmpty) ...[
          const Text(
            'Link được xem chuyến đi này',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final s in _links)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _picked.contains(s.id),
              onChanged: (_) => unawaited(_toggleLink(s.id)),
              title: Text('🔗 ${s.label}'),
            ),
        ],
        if (_friends.isNotEmpty) ...[
          const Text(
            'Bạn được xem chuyến đi này',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final f in _friends)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _pickedFriends.contains(f.id),
              onChanged: (_) => unawaited(_toggleFriend(f.id)),
              title: Text('👥 ${f.name}'),
            ),
        ],
        const SizedBox(height: 8),
        Pill(
          label: 'Tạo từ hành trình đang xem',
          style: PillStyle.on,
          onTap: _busy ? null : _fromHistory,
        ),
        if (_err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Notice(_err, error: true),
          ),
      ],
    ),
  );
}
