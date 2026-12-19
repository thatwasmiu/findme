import 'dart:async';

import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trip_albums/presentation/trip_album_screen.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _titleMax = 30; // what the album's cover shows
const _why = {
  'empty': 'Chưa còn ảnh nào để làm album, chọn lại ảnh nhé.',
  'window': 'Chuyến đi này dài quá hoặc chưa bắt đầu, chưa làm album được.',
  'network': 'Không kết nối được Look Back, thử lại sau chút nhé ✨',
};

/// 📖 Album Look Back for one trip: title, style, which pictures, captions, the journey page. Look Back builds the
/// album; "Xem album" opens it in the app.
class TripAlbumSheet extends ConsumerStatefulWidget {
  const TripAlbumSheet({required this.trip, this.album, super.key});

  final TripView trip;

  /// The trip's album if it has one already.
  final TripAlbum? album;

  static Future<void> open(
    BuildContext context,
    TripView trip,
    TripAlbum? album,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.9,
      child: TripAlbumSheet(trip: trip, album: album),
    ),
  );

  @override
  ConsumerState<TripAlbumSheet> createState() => _TripAlbumSheetState();
}

class _TripAlbumSheetState extends ConsumerState<TripAlbumSheet> {
  late final _title = TextEditingController(text: _firstTitle());
  late TripAlbumSettings _s =
      widget.album?.settings ?? const TripAlbumSettings();
  late TripAlbum? _album = widget.album;
  String _err = '';
  bool _busy = false;

  TripAlbumsRepository get _repo => ref.read(tripAlbumsRepositoryProvider);
  DateTime _now() => ref.read(nowProvider)();

  String _firstTitle() {
    final t = widget.album?.title ?? widget.trip.name;
    return t.characters.take(_titleMax).toString();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _toggle(String id) => setState(() {
    final out = _s.exclude.contains(id);
    _s = _s.copyWith(
      exclude: out
          ? _s.exclude.where((x) => x != id).toList()
          : [..._s.exclude, id],
      cover: !out && _s.cover == id ? () => null : null,
    );
  });

  void _cover(String id) => setState(() {
    _s = _s.copyWith(
      cover: () => id,
      exclude: _s.exclude.where((x) => x != id).toList(),
    );
  });

  Future<void> _act(Future<void> Function() work) async {
    setState(() {
      _err = '';
      _busy = true;
    });
    try {
      await work();
    } on TripAlbumError catch (e) {
      if (mounted) setState(() => _err = _why[e.code] ?? _fail);
    } on Object {
      if (mounted) setState(() => _err = _fail);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _fail = 'Không làm được, thử lại nhé.';

  Future<void> _save() => _act(() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _err = 'Đặt tên cho album nhé.');
      return;
    }
    final album = await _repo.save(widget.trip, title, _s, _now());
    if (!mounted) return;
    setState(() => _album = album);
    await TripAlbumScreen.open(context, album);
  });

  Future<void> _delete() async {
    final album = _album;
    if (album == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: const Text(
          'Xoá album này? Ảnh và ghim của bạn vẫn còn nguyên.',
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
    if (!(ok ?? false)) return;
    await _act(() async {
      await _repo.delete(album.id);
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pictures = tripPictures(
      ref.watch(pinsControllerProvider),
      widget.trip,
      _now(),
    );
    final kept = pictures.where((p) => !_s.exclude.contains(p.media.id));
    final album = _album;
    return Padding(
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
                  '📖 Album Look Back',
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
          Text('${widget.trip.name} · ${tripDates(widget.trip, _now())}'),
          const SizedBox(height: 8),
          TextField(
            key: const Key('albumTitle'),
            controller: _title,
            maxLength: _titleMax,
            decoration: const InputDecoration(labelText: 'Tên album'),
          ),
          const Text('Kiểu', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in AlbumStyle.values)
                Pill(
                  label: st.label,
                  style: PillStyle.lav,
                  selected: _s.style == st,
                  onTap: () => setState(() => _s = _s.copyWith(style: st)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Ảnh (${kept.length}/${pictures.length})',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const Text('Chạm để bỏ ảnh, giữ để chọn ảnh bìa ⭐'),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (final p in pictures)
                _Tile(
                  key: Key('pic-${p.media.id}'),
                  picture: p,
                  out: _s.exclude.contains(p.media.id),
                  cover: _s.cover == p.media.id,
                  onTap: () => _toggle(p.media.id),
                  onLongPress: p.media.isVideo
                      ? null
                      : () => _cover(p.media.id),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Chú thích (tên và ghi chú của ghim)'),
            value: _s.captions,
            onChanged: (v) => setState(() => _s = _s.copyWith(captions: v)),
          ),
          if (_s.style == AlbumStyle.scrapbook)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Trang hành trình (các nơi đã đến)'),
              value: _s.journey,
              onChanged: (v) => setState(() => _s = _s.copyWith(journey: v)),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill(
                label: album == null ? 'Tạo album' : 'Cập nhật album',
                style: PillStyle.on,
                onTap: _busy || kept.isEmpty ? null : () => unawaited(_save()),
              ),
              if (album != null) ...[
                Pill(
                  label: 'Xem album',
                  style: PillStyle.lav,
                  onTap: _busy
                      ? null
                      : () => unawaited(TripAlbumScreen.open(context, album)),
                ),
                Pill(
                  label: 'Xoá album',
                  style: PillStyle.ghost,
                  onTap: _busy ? null : () => unawaited(_delete()),
                ),
              ],
            ],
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
}

/// One picture: dimmed when left out, ⭐ on the cover, ▶ on a video.
class _Tile extends ConsumerWidget {
  const _Tile({
    required this.picture,
    required this.out,
    required this.cover,
    required this.onTap,
    this.onLongPress,
    super.key,
  });

  final TripPicture picture;
  final bool out;
  final bool cover;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(pinsRepositoryProvider);
    final thumb = picture.media.thumb;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Semantics(
        label: out ? 'Ảnh đã bỏ' : 'Ảnh trong album',
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: out ? 0.3 : 1,
              child: thumb == null
                  ? const ColoredBox(color: Colors.black12)
                  : Image.network(
                      repo.mediaUrl(thumb),
                      headers: repo.mediaHeaders,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(child: Text('⏳')),
                    ),
            ),
            if (picture.media.isVideo)
              const Center(child: Text('▶', style: TextStyle(fontSize: 22))),
            if (cover) const Positioned(top: 2, left: 2, child: Text('⭐')),
            if (out) const Center(child: Text('✕')),
          ],
        ),
      ),
    );
  }
}
