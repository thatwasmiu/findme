import 'dart:async';
import 'dart:io';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/picture.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:findme/features/trip_albums/presentation/map_capture_screen.dart';
import 'package:findme/features/trip_albums/presentation/trip_album_screen.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

const _titleMax = 30; // what the album's cover shows

/// Where map pictures wait before their upload. A provider so tests need no plugin.
final mapFolderProvider = Provider<Future<Directory> Function()>(
  (_) => getTemporaryDirectory,
);
String? _why(String code) => switch (code) {
  'empty' => s.albumNoPhotos,
  'window' => s.albumBadWindow,
  'network' => s.albumNoLookBack,
  _ => null,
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
    routeSettings: Screen.tripAlbumSetup.route,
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
  String _doing = '';
  bool _busy = false;
  bool _maps = true; // a map of each place and of the whole trip, taken from the map on screen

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
      if (mounted) setState(() => _err = _why(e.code) ?? _fail);
    } on Object {
      if (mounted) setState(() => _err = _fail);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _doing = '';
        });
      }
    }
  }

  static String get _fail => s.cantDoTryAgain;

  Future<void> _save() => _act(() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _err = s.albumNeedsTitle);
      return;
    }
    final maps = _maps ? await _takeMaps() : const <String, String>{};
    if (!mounted) return;
    setState(() => _doing = s.makingAlbum);
    final album = await _repo.save(
      widget.trip,
      title,
      _s,
      _now(),
      maps: {
        for (final e in maps.entries)
          if (e.key != 'route') e.key: e.value,
      },
      routeMap: maps['route'],
    );
    if (!mounted) return;
    setState(() {
      _album = album;
      _doing = '';
    });
    await TripAlbumScreen.open(context, album);
  });

  /// Shows the maps one by one, keeps their pictures and uploads them. By [MapShot.key]; a map that did not come
  /// out or go up is simply left out.
  Future<Map<String, String>> _takeMaps() async {
    final kept = tripPictures(
      ref.read(pinsControllerProvider),
      widget.trip,
      _now(),
    ).where((p) => !_s.exclude.contains(p.media.id));
    final shots = mapShots(kept);
    if (shots.isEmpty) return const {};
    final png = await ref.read(mapCaptureProvider)(context, shots);
    if (png == null || png.isEmpty || !mounted) return const {};
    setState(() => _doing = s.uploadingMaps);
    final dir = await ref.read(mapFolderProvider)();
    final ids = <String, String>{};
    var n = 0;
    for (final e in png.entries) {
      final file = File('${dir.path}/map-${n++}.png');
      await file.writeAsBytes(e.value, flush: true);
      final id = await _repo.uploadMap(file.path);
      if (id != null) ids[e.key] = id;
    }
    return ids;
  }

  Future<void> _delete() async {
    final album = _album;
    if (album == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(s.deleteAlbumConfirm),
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
      // Slivers, so a long trip's photos are built (and downloaded) only as they scroll into view.
      child: CustomScrollView(
        slivers: [
          SliverList.list(
            children: [
              SheetHeader(
                icon: Icons.photo_album_rounded,
                title: 'Album Look Back',
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 6),
              Text('${widget.trip.name} · ${tripDates(widget.trip, _now())}'),
              const SizedBox(height: 8),
              TextField(
                key: const Key('albumTitle'),
                controller: _title,
                maxLength: _titleMax,
                decoration: InputDecoration(labelText: s.albumTitle),
              ),
              Text(
                s.albumStyle,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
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
                s.albumPhotos(kept.length, pictures.length),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(s.albumPhotosHelp),
              const SizedBox(height: 6),
            ],
          ),
          SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: pictures.length,
            itemBuilder: (_, i) {
              final p = pictures[i];
              return _Tile(
                key: Key('pic-${p.media.id}'),
                picture: p,
                out: _s.exclude.contains(p.media.id),
                cover: _s.cover == p.media.id,
                onTap: () => _toggle(p.media.id),
                onLongPress: p.media.isVideo ? null : () => _cover(p.media.id),
              );
            },
          ),
          SliverList.list(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.albumCaptions),
                value: _s.captions,
                onChanged: (v) => setState(() => _s = _s.copyWith(captions: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.albumMaps),
                subtitle: Text(s.albumMapsSub),
                value: _maps,
                onChanged: (v) => setState(() => _maps = v),
              ),
              if (_s.style == AlbumStyle.scrapbook)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.albumJourney),
                  value: _s.journey,
                  onChanged: (v) =>
                      setState(() => _s = _s.copyWith(journey: v)),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(
                    label: album == null ? s.createAlbum : s.updateAlbum,
                    style: PillStyle.on,
                    onTap: _busy || kept.isEmpty
                        ? null
                        : () => unawaited(_save()),
                  ),
                  if (album != null) ...[
                    Pill(
                      label: s.viewAlbum,
                      style: PillStyle.lav,
                      onTap: _busy
                          ? null
                          : () =>
                                unawaited(TripAlbumScreen.open(context, album)),
                    ),
                    Pill(
                      label: s.deleteAlbum,
                      style: PillStyle.ghost,
                      onTap: _busy ? null : () => unawaited(_delete()),
                    ),
                  ],
                ],
              ),
              if (_doing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_doing),
                ),
              if (_err.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Notice(_err, error: true),
                ),
            ],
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
        label: out ? s.photoLeftOut : s.photoInAlbum,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: out ? 0.3 : 1,
              child: thumb == null
                  ? const ColoredBox(color: Colors.black12)
                  : Picture(
                      repo.mediaUrl(thumb),
                      headers: repo.mediaHeaders,
                      decodeWidth: 100,
                      placeholder: const ColoredBox(color: Colors.black12),
                      error: const Center(child: Text('⏳')),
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
