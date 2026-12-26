import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/picture.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/domain/pending_photo.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/local_photo.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

String get _oops => s.notDoneTryAgain;

/// One pin (PinSheet.tsx): its photos and videos, a "Chia sẻ" switch on each photo, more from the camera, delete.
/// A friend's shared pin ([Pin.sub] set) is look-only; [by] says whose.
class PinSheet extends ConsumerStatefulWidget {
  const PinSheet({
    required this.pin,
    required this.onClose,
    this.by,
    super.key,
  });

  final Pin pin;
  final VoidCallback onClose;
  final String? by;

  @override
  ConsumerState<PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends ConsumerState<PinSheet> {
  String _err = '';

  /// The switch answers at once; a refused change goes back and says so.
  final _shared = <String, bool>{};

  PinsRepository get _repo => ref.read(pinsRepositoryProvider);
  Pin get _pin => widget.pin;
  bool get _mine => _pin.sub == null;

  /// Not on Look Back yet: there is only this phone's photo, nothing to share, add to or delete there.
  bool get _onlyHere => _pin.id.startsWith(localPrefix);
  bool _isShared(PinMedia m) => _shared[m.id] ?? m.shared;

  Future<void> _flip(PinMedia m) async {
    final on = !_isShared(m);
    setState(() {
      _err = '';
      _shared[m.id] = on;
    });
    final pins = ref.read(pinsControllerProvider.notifier);
    try {
      await _repo.setShared(m.id, shared: on);
      unawaited(pins.refresh());
    } on Object {
      if (mounted) {
        setState(() {
          _shared[m.id] = !on;
          _err = _oops;
        });
      }
    }
  }

  Future<void> _act(Future<void> Function() fn) async {
    setState(() => _err = '');
    final pins = ref.read(pinsControllerProvider.notifier);
    try {
      await fn();
      unawaited(pins.refresh());
    } on Object {
      if (mounted) setState(() => _err = _oops);
    }
  }

  Future<void> _more() async {
    final List<PinFile> files;
    try {
      files = await ref.read(pinPickerProvider).photo();
    } on Object {
      if (mounted) setState(() => _err = _oops);
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() => _err = '');
    final uploads = ref.read(uploadsControllerProvider.notifier);
    try {
      for (final file in files) {
        await uploads.add(file, pin: _pin);
      }
    } on Object catch (e, st) {
      reportQuiet('uploads: the photo was not kept', e, st);
      if (mounted) setState(() => _err = s.photoNotKept);
    }
  }

  Future<void> _discard(PinMedia m) async {
    final uploads = ref.read(uploadsControllerProvider.notifier);
    if (!await _sure(s.dropPhotoConfirm, s.dropPhoto)) return;
    await uploads.discard(m.id);
  }

  Future<bool> _sure(String question, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.nevermind),
          ),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _remove() async {
    final uploads = ref.read(uploadsControllerProvider.notifier);
    if (!await _sure(s.deletePinConfirm, s.delete) || !mounted) return;
    await _act(() async {
      await uploads.deletePin(_pin.id);
      if (mounted) widget.onClose();
    });
  }

  Future<void> _view(PinMedia m) => showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: const Color(0xE6000000),
    builder: (_) => _Viewer(m),
  );

  /// Where a photo still on this phone stands, and what can be done about it.
  List<Widget> _onItsWay(PinMedia m, LocalPhoto photo) => [
    switch (photo.state) {
      LocalState.sending => Notice(s.photoSending),
      LocalState.waiting => Notice(s.photoWaiting),
      LocalState.refused => Notice(_refusal(photo.problem), error: true),
    },
    if (photo.state == LocalState.refused)
      Pill(
        label: s.tryAgain,
        style: PillStyle.on,
        onTap: () => ref.read(uploadsControllerProvider.notifier).retry(m.id),
      ),
    Pill(
      label: s.dropPhoto,
      icon: Icons.delete_outline_rounded,
      style: PillStyle.ghost,
      onTap: () => _discard(m),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: CardBox(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _pin.name ?? pinDate(_pin.createdAt),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Pill(
                    label: '✕',
                    style: PillStyle.ghost,
                    semanticLabel: s.close,
                    onTap: widget.onClose,
                  ),
                ],
              ),
              Notice(
                '${widget.by == null ? '' : '${s.photosBy(widget.by!)} · '}'
                '${pinDate(_pin.createdAt)} · ${s.mediaCount(_pin.media.length)}',
              ),
              GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 5,
                crossAxisSpacing: 5,
                childAspectRatio: _mine ? 0.72 : 1, // room for the switch
                padding: EdgeInsets.zero, // or it adds the status bar's height
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final m in _pin.media)
                    _Cell(
                      share: _mine && !m.isVideo && m.local == null
                          ? _ShareSwitch(
                              on: _isShared(m),
                              onFlip: () => _flip(m),
                            )
                          : null,
                      grow: _mine,
                      tile: _Tile(
                        label: m.isVideo ? s.viewVideo : s.viewPhoto,
                        onTap: m.isReady ? () => _view(m) : null,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (m.local != null)
                              LocalPicture(m.local!, decodeWidth: 120)
                            else if (m.thumb == null)
                              const Center(child: Text('⏳'))
                            else
                              _Media(m.thumb!, fit: BoxFit.cover),
                            if (m.isVideo && m.thumb != null)
                              const Center(
                                child: Text(
                                  '▶',
                                  style: TextStyle(
                                    color: Colors.white,
                                    shadows: [Shadow(blurRadius: 4)],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_mine && !_onlyHere)
                    _Cell(
                      grow: true,
                      tile: _Tile(
                        label: s.takeMorePhotos,
                        onTap: _more,
                        child: const Center(
                          child: Text(
                            '＋',
                            style: TextStyle(
                              color: Palette.accent,
                              fontSize: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              for (final m in _pin.media)
                if (m.local != null) ..._onItsWay(m, m.local!),
              if (_pin.note != null) Text(_pin.note!),
              if (_mine && !_onlyHere) ...[
                Notice(s.sharedPhotoNote),
                Pill(
                  label: s.deleteButton,
                  icon: Icons.delete_outline_rounded,
                  style: PillStyle.danger,
                  onTap: _remove,
                ),
              ],
              if (_err.isNotEmpty) Notice(_err, error: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the person should know about a photo that did not go up.
String _refusal(String? problem) =>
    problem == 'pin' ? s.photoPinGone : uploadMessage(400, problem);

/// A tile, with the "Chia sẻ" switch under it on your own photos (empty space under videos and ＋).
class _Cell extends StatelessWidget {
  const _Cell({required this.tile, required this.grow, this.share});

  final Widget tile;
  final bool grow;
  final Widget? share;

  @override
  Widget build(BuildContext context) => grow
      ? Column(
          children: [
            AspectRatio(aspectRatio: 1, child: tile),
            Expanded(child: share ?? const SizedBox()),
          ],
        )
      : tile;
}

class _ShareSwitch extends StatelessWidget {
  const _ShareSwitch({required this.on, required this.onFlip});

  final bool on;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    toggled: on,
    label: s.share,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onFlip,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 24,
            child: FittedBox(
              child: Switch(
                value: on,
                activeTrackColor: Palette.gold,
                onChanged: (_) => onFlip(),
              ),
            ),
          ),
          Flexible(
            child: Text(
              s.share,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.child, this.onTap});

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(color: Palette.tile, child: child),
      ),
    ),
  );
}

/// A picture from Look Back, with the cookie that opens it.
class _Media extends ConsumerWidget {
  const _Media(this.mediaKey, {required this.fit});

  final String mediaKey;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(pinsRepositoryProvider);
    return Picture(
      repo.mediaUrl(mediaKey),
      headers: repo.mediaHeaders,
      fit: fit,
      error: const Center(child: Text('⏳')),
    );
  }
}

class _Viewer extends StatelessWidget {
  const _Viewer(this.media);

  final PinMedia media;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(onTap: () => Navigator.maybePop(context)),
      ),
      Center(
        child: media.isVideo
            ? _PinVideo(media)
            : media.display == null
            ? const SizedBox()
            : _Media(media.display!, fit: BoxFit.contain),
      ),
      SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Pill(
              label: '✕',
              semanticLabel: s.close,
              onTap: () => Navigator.maybePop(context),
            ),
          ),
        ),
      ),
    ],
  );
}

/// HLS through the phone's own player; the cookie goes with the playlist and every segment.
class _PinVideo extends ConsumerStatefulWidget {
  const _PinVideo(this.media);

  final PinMedia media;

  @override
  ConsumerState<_PinVideo> createState() => _PinVideoState();
}

class _PinVideoState extends ConsumerState<_PinVideo> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final hls = widget.media.hls;
    if (hls == null) {
      _failed = true;
      return;
    }
    final repo = ref.read(pinsRepositoryProvider);
    final c = _c = VideoPlayerController.networkUrl(
      Uri.parse(repo.mediaUrl(hls)),
      httpHeaders: repo.mediaHeaders,
      formatHint: VideoFormat.hls,
    );
    unawaited(
      c.initialize().then(
        (_) {
          if (!mounted) return;
          setState(() {});
          unawaited(c.play());
        },
        onError: (Object _) {
          if (mounted) setState(() => _failed = true);
        },
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_c?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Notice(s.cantOpenTryAgain, error: true);
    }
    final c = _c!;
    if (!c.value.isInitialized) {
      return Stack(
        alignment: Alignment.center,
        children: [
          if (widget.media.thumb != null)
            _Media(widget.media.thumb!, fit: BoxFit.contain),
          const CircularProgressIndicator(color: Palette.accent),
        ],
      );
    }
    return AspectRatio(
      aspectRatio: c.value.aspectRatio,
      child: GestureDetector(
        onTap: () => setState(() {
          unawaited(c.value.isPlaying ? c.pause() : c.play());
        }),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            VideoPlayer(c),
            VideoProgressIndicator(
              c,
              allowScrubbing: true,
              colors: const VideoProgressColors(playedColor: Palette.gold),
            ),
          ],
        ),
      ),
    );
  }
}
