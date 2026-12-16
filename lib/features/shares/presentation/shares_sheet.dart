import 'dart:async';
import 'dart:math' as math;

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/shares/data/shares_repository.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/shares/presentation/trip_picker.dart';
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
const _presets = <String, (String, Duration)>{
  '1h': ('1 giờ', _hour),
  '1d': ('1 ngày', Duration(days: 1)),
};
const _invalid = {
  'label': 'Tên cần từ 1 đến 40 ký tự nhé.',
  'expiresAt': 'Hạn dùng phải ở tương lai và tối đa 24 giờ.',
  'limit': 'Bạn đã có đủ số link tối đa. Thu hồi một link cũ để tạo link mới.',
  'trips': 'Có chuyến đi không còn nữa, chọn lại nhé.',
};

/// 🔗 Chia sẻ vị trí (the web's SharePanel.tsx): create, copy, send, renew, pick trips, revoke.
class SharesSheet extends ConsumerStatefulWidget {
  const SharesSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.85, child: SharesSheet()),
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
  bool _bag = false; // opt-in: the bag (phone, QR…) for anyone holding the link
  bool _pins = false; // opt-in: photos switched to "Chia sẻ"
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
      ? (_invalid[e.field] ?? 'Thông tin chưa hợp lệ.')
      : '$fallback: $e';

  Future<void> _refresh() async {
    final list = await _run(_repo.list, (e) => 'Chưa tải được danh sách: $e');
    if (list != null && mounted) setState(() => _shares = list);
    try {
      final trips = await ref.read(tripsRepositoryProvider).list();
      if (mounted) setState(() => _trips = trips);
    } on Object {
      // no trips to pick: the link still works without
    }
  }

  Future<void> _create() async {
    _say();
    if (_label.text.trim().isEmpty) return _say(err: _invalid['label']!);
    final picked = _preset == 'custom'
        ? _custom
        : _now().add(_presets[_preset]!.$2);
    final expires = picked == null ? null : capExpiry(picked, _now());
    if (expires == null) return _say(err: _invalid['expiresAt']!);
    setState(() => _busy = true);
    final s = await _run(
      () => _repo.create(
        label: _label.text.trim(),
        expiresAt: isoMs(expires),
        trips: _picked,
        pins: _pins,
        bag: _bag,
      ),
      (e) => _why(e, 'Chưa tạo được link'),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (s == null) return;
    _label.clear();
    setState(() {
      _picked = [];
      _bag = false;
      _pins = false;
      _shares = [s, ..._shares];
    });
    _say(note: 'Đã tạo link ✨ — bấm Sao chép để gửi.');
  }

  Future<void> _copy(Share s) async {
    await Clipboard.setData(
      ClipboardData(text: shareLink(ref.read(appConfigProvider), s.id)),
    );
    _say(note: 'Đã sao chép link cho "${s.label}" 💖');
  }

  Future<void> _send(Share s) => ref.read(shareLauncherProvider)(
    'Vị trí của mình (${s.label})',
    shareLink(ref.read(appConfigProvider), s.id),
  );

  Future<void> _edit(
    Share s, {
    required String done,
    String? expiresAt,
    List<String>? trips,
    bool? pins,
    bool? bag,
  }) async {
    _say();
    final n = await _run(
      () => _repo.edit(
        s.id,
        expiresAt: expiresAt,
        trips: trips,
        pins: pins,
        bag: bag,
      ),
      (e) => _why(e, 'Chưa sửa được'),
    );
    if (n == null || !mounted) return;
    setState(() {
      _shares = _shares.map((x) => x.id == s.id ? n : x).toList();
    });
    _say(note: done);
  }

  /// A link's "Túi đồ" box (under Sửa): turning it on asks first, off does not.
  Future<void> _bagFor(Share s) async {
    if (s.bag) {
      return await _edit(s, bag: false, done: 'Đã đóng túi với "${s.label}".');
    }
    if (await _bagOk()) {
      await _edit(s, bag: true, done: '"${s.label}" mở được túi đồ 🎒');
    }
  }

  /// A link's "Ảnh chia sẻ" box (under Sửa): turning it on asks first, off does not.
  Future<void> _picsFor(Share s) async {
    if (s.pins) {
      return await _edit(s, pins: false, done: 'Đã tắt ảnh với "${s.label}".');
    }
    if (await _picsOk()) {
      await _edit(
        s,
        pins: true,
        done: '"${s.label}" xem được ảnh đã chia sẻ 🖼️',
      );
    }
  }

  /// Turning the bag on for a link: anyone holding it sees everything in the bag, and links get passed on.
  Future<bool> _bagOk() => _ok(
    'Ai có link này đều thấy số điện thoại, mã QR và mọi thứ trong túi của bạn, và link có thể bị chuyển tiếp cho người khác. Bật nhé?',
  );

  /// Turning "Ảnh" on: anyone holding the link sees every shared photo.
  Future<bool> _picsOk() =>
      _ok('Ai có link này đều thấy mọi ảnh bạn đã bật Chia sẻ. Bật nhé?');

  Future<bool> _ok(String question) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Thôi'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Bật'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _revoke(Share s) async {
    final expired = s.expiredAt(_now());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(
          expired
              ? 'Xoá hẳn link của "${s.label}"? Sẽ không gia hạn lại được nữa.'
              : 'Thu hồi link của "${s.label}"? Người đó sẽ không xem được nữa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Thôi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(expired ? 'Xoá' : 'Thu hồi'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    _say();
    final done = await _run(
      () => _repo.revoke(s.id).then((_) => true),
      (e) => 'Chưa thu hồi được: $e',
    );
    if (done == true && mounted) {
      setState(
        () => _shares = [
          for (final x in _shares)
            if (x.id != s.id) x,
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
      helpText: 'Hết hạn lúc',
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
    final live = _shares.where((s) => !s.expiredAt(_now())).length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        children: [
          Row(
            children: [
              const _Emblem(),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Chia sẻ vị trí',
                  style: TextStyle(
                    color: Palette.ink,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    fontSize: 20,
                    shadows: [
                      Shadow(color: Palette.edge, offset: Offset(3, 3)),
                    ],
                  ),
                ),
              ),
              Pill(
                label: '✕',
                semanticLabel: 'Đóng',
                onTap: () => Navigator.maybePop(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const _Plate('Link mới'),
          const SizedBox(height: 6),
          CardBox(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('label'),
                  controller: _label,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    hintText: 'Gửi cho ai? (vd: Mẹ)',
                    counterText: '',
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      color: Palette.accent,
                    ),
                  ),
                ),
                const _Caption('Hết hạn sau'),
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
                          : 'Chọn ngày',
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
                ..._tripPick(_picked, (ids) => setState(() => _picked = ids)),
                const _Caption('Cho xem thêm'),
                Row(
                  children: [
                    Expanded(
                      child: _Check(
                        value: _bag,
                        title: 'Túi đồ 🎒',
                        onChanged: (v) async {
                          final on = v == true && await _bagOk();
                          if (mounted) setState(() => _bag = on);
                        },
                      ),
                    ),
                    Expanded(
                      child: _Check(
                        value: _pins,
                        title: 'Ảnh chia sẻ 🖼️',
                        onChanged: (v) async {
                          final on = v == true && await _picsOk();
                          if (mounted) setState(() => _pins = on);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Pill(
                  label: 'Tạo link 💖',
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
          _Plate('Link đang chia sẻ', count: live),
          const SizedBox(height: 6),
          for (final s in _shares) _shareRow(s),
          if (_shares.isEmpty) const Notice('Chưa có link nào.'),
        ],
      ),
    );
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  List<String> _names(Share s) => [
    for (final id in s.trips)
      for (final t in _trips.where((t) => t.id == id)) t.name,
  ];

  /// "Chuyến đi được xem": one button that opens the trip gallery (many
  /// trips stay one tap away), with the picked names under it.
  List<Widget> _tripPick(
    List<String> picked,
    void Function(List<String> ids) onPicked,
  ) {
    if (_trips.isEmpty) {
      return const [
        _Caption('Chuyến đi được xem'),
        Notice('Chưa có chuyến đi nào.'),
      ];
    }
    final names = [
      for (final t in sortTrips(_trips))
        if (picked.contains(t.id)) t.name,
    ];
    return [
      const _Caption('Chuyến đi được xem'),
      Align(
        alignment: Alignment.centerLeft,
        child: Pill(
          label: names.isEmpty
              ? 'Chọn chuyến đi'
              : 'Đã chọn ${names.length} chuyến',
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
          child: Text(
            '🧳 ${names.join(', ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Palette.muted, fontSize: 13),
          ),
        ),
    ];
  }

  Widget _shareRow(Share s) {
    final expired = s.expiredAt(_now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: expired ? 0.7 : 1,
        child: CardBox(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Gem(on: !expired),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${s.label}${_names(s).isNotEmpty ? ' · 🧳 ${_names(s).join(', ')}' : ''}${s.bag ? ' · 🎒' : ''}${s.pins ? ' · 🖼️' : ''}',
                      style: const TextStyle(
                        color: Palette.ink,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        fontSize: 16,
                        shadows: [
                          Shadow(color: Palette.edge, offset: Offset(2, 2)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 18, top: 2),
                child: Text(
                  '${remaining(s.expiresAt, now: _now())} · tạo ${dm(ymd(DateTime.parse(s.createdAt)))} ${hhmmIso(s.createdAt)}',
                  style: TextStyle(
                    color: expired ? Palette.muted : Palette.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 8,
                children: [
                  if (!expired)
                    Pill(
                      label: 'Sao chép',
                      icon: Icons.copy_rounded,
                      style: PillStyle.on,
                      onTap: () => _copy(s),
                    ),
                  if (!expired)
                    Pill(
                      label: 'Gửi',
                      icon: Icons.send_rounded,
                      onTap: () => _send(s),
                    ),
                  if (!expired) // an expired link is gone on the server: it can only be removed
                    Pill(
                      label: 'Sửa',
                      icon: Icons.tune_rounded,
                      selected: _extending == s.id,
                      onTap: () => setState(
                        () => _extending = _extending == s.id ? '' : s.id,
                      ),
                    ),
                  Pill(
                    label: expired ? 'Xoá' : 'Thu hồi',
                    style: PillStyle.danger,
                    onTap: () => _revoke(s),
                  ),
                ],
              ),
              if (_extending == s.id && !expired)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  // A Material, not a DecoratedBox: the boxes inside are list
                  // tiles, which paint on the nearest Material.
                  child: Material(
                    color: Palette.field,
                    shape: const QuadBorder(
                      side: softOutline,
                      topLeft: Offset(0, 4),
                      bottomRight: Offset(4, 0),
                      bottomLeft: Offset(3, 3),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Caption('Hết hạn sau'),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final (text, d) in _presets.values)
                                Pill(
                                  label: text,
                                  style: PillStyle.lav,
                                  onTap: () => _edit(
                                    s,
                                    expiresAt: isoMs(
                                      capExpiry(_now().add(d), _now()),
                                    ),
                                    done:
                                        'Đã gia hạn "${s.label}" thêm $text ✨',
                                  ),
                                ),
                            ],
                          ),
                          ..._tripPick(s.trips, (ids) {
                            if (_same(ids, s.trips)) return;
                            unawaited(
                              _edit(
                                s,
                                trips: ids,
                                done: 'Đã đổi chuyến đi của "${s.label}".',
                              ),
                            );
                          }),
                          const _Caption('Cho xem thêm'),
                          Row(
                            children: [
                              Expanded(
                                child: _Check(
                                  value: s.bag,
                                  title: 'Túi đồ 🎒',
                                  onChanged: (_) => _bagFor(s),
                                ),
                              ),
                              Expanded(
                                child: _Check(
                                  value: s.pins,
                                  title: 'Ảnh chia sẻ 🖼️',
                                  onChanged: (_) => _picsFor(s),
                                ),
                              ),
                            ],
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

/// The sheet's badge: a gold tile with a link on it, tipped a little.
class _Emblem extends StatelessWidget {
  const _Emblem();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -0.14,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.gold,
          border: Border.fromBorderSide(
            BorderSide(color: Palette.goldEdge, width: 2),
          ),
          boxShadow: [BoxShadow(color: Palette.edge, offset: Offset(3, 4))],
        ),
        child: SizedBox.square(
          dimension: 36,
          child: Icon(Icons.link_rounded, color: Palette.onGold, size: 22),
        ),
      ),
    ),
  );
}

/// A gold name plate over a part of the sheet, slanted and tipped up, with
/// an optional count.
class _Plate extends StatelessWidget {
  const _Plate(this.text, {this.count});

  final String text;
  final int? count;

  static const _shape = SlantBorder(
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
            decoration: const ShapeDecoration(
              color: Palette.gold,
              shape: _shape,
              shadows: [slantShadow],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              child: Text(
                text.toUpperCase(),
                style: const TextStyle(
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
              decoration: const ShapeDecoration(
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
                    style: const TextStyle(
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

/// A small light-gold heading inside a panel.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        color: Palette.accent,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        fontSize: 12,
        letterSpacing: 0.6,
      ),
    ),
  );
}

/// A compact checkbox row, gold when ticked.
class _Check extends StatelessWidget {
  const _Check({
    required this.value,
    required this.title,
    required this.onChanged,
  });

  final bool value;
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
    title: Text(
      title,
      style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w600),
    ),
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
          border: const Border.fromBorderSide(
            BorderSide(color: Palette.edge, width: 2),
          ),
        ),
        child: const SizedBox.square(dimension: 10),
      ),
    ),
  );
}
