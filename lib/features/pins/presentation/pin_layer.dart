import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/picture.dart';
import 'package:findme/features/pins/data/pins_repository.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/local_photo.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// Photo bubbles on the map, re-merged whenever the zoom changes (the web's PinLayer.ts).
class PinBubbles extends ConsumerWidget {
  const PinBubbles({
    required this.pins,
    required this.onOpen,
    required this.onZoomIn,
    super.key,
  });

  final List<Pin> pins;
  final void Function(Pin) onOpen;
  final void Function(LatLng at, double zoom) onZoomIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zoom = MapCamera.of(context).zoom.round();
    return MarkerLayer(
      markers: [
        for (final b in mergePins(pins, zoom))
          Marker(
            point: LatLng(b.lat, b.lon),
            width: 48,
            height: 48,
            child: GestureDetector(
              onTap: () => b.pins.length == 1
                  ? onOpen(b.pins.single)
                  : onZoomIn(
                      LatLng(b.lat, b.lon),
                      (zoom + 2).clamp(0, pinMaxZoom).toDouble(),
                    ),
              child: _bubble(b, ref.read(pinsRepositoryProvider)),
            ),
          ),
      ],
    );
  }

  Widget _bubble(Bubble b, PinsRepository repo) {
    final only = b.pins.length == 1 && b.pins.single.media.length == 1
        ? b.pins.single.media.single
        : null;
    final shared = b.pins.any((p) => p.media.any((m) => m.shared));
    // A friend's pin: a ring in their colour (only when the whole bubble is theirs).
    final sub = b.pins.first.sub;
    final ring = sub != null && b.pins.every((p) => p.sub == sub)
        ? friendColor(sub)
        : Colors.white;
    return Semantics(
      button: true,
      label: s.viewPhoto,
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.tile,
              border: Border.all(color: ring, width: 3),
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [softShadow],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: b.local != null
                  ? LocalPicture(b.local!, decodeWidth: 48)
                  : b.thumb == null
                  ? const _Waiting()
                  : Picture(
                      repo.mediaUrl(b.thumb!),
                      headers: repo.mediaHeaders,
                      decodeWidth: 64,
                      placeholder: const _Waiting(),
                    ),
            ),
          ),
          if (only?.isVideo ?? false)
            const Center(
              child: Text(
                '▶',
                style: TextStyle(
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 4)],
                ),
              ),
            ),
          if (shared)
            const Positioned(
              bottom: -8,
              right: -8,
              child: Text('💗', style: TextStyle(fontSize: 14)),
            ),
          if (b.count > 1)
            Positioned(
              top: -9,
              right: -9,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Palette.panel,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${b.count}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 20 / 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('⏳', style: TextStyle(fontSize: 18)));
}
