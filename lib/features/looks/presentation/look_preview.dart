import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/print_sheet.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/looks/presentation/looks_setting.dart';
import 'package:findme/features/looks/presentation/map_pictures_setting.dart';
import 'package:findme/features/looks/presentation/spot_picture.dart';
import 'package:findme/features/trail/data/vector_map.dart' show ownMapLand;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// On top of the looks in 👤: who is picked on their own trail, and the way to the templates page.
class LookPreview extends StatelessWidget {
  const LookPreview({required this.onGallery, super.key});

  /// Opens the templates page; null without one (STYLES_URL): no button.
  final VoidCallback? onGallery;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Container(
            height: 112,
            color: ownMapLand,
            child: const Stack(
              fit: StackFit.expand,
              children: [
                TrailPreview(size: 15),
                Center(child: FurrPicture(width: 84, height: 84)),
              ],
            ),
          ),
        ),
        if (onGallery != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Pill(
              label: s.mapStyleGallery,
              icon: Icons.storefront_rounded,
              style: PillStyle.on,
              onTap: onGallery,
            ),
          ),
      ],
    ),
  );
}

/// The picked trail style, or the imported print.
class TrailPreview extends ConsumerWidget {
  const TrailPreview({super.key, this.size = 9});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CustomPaint(
    painter: TrailSample(
      ref.watch(looksProvider.select((l) => l.trail)),
      print: ref.watch(printSheetProvider).value,
      size: size,
    ),
  );
}

/// How a row is set, as a little picture on the map's own land colour.
class LookThumb extends StatelessWidget {
  const LookThumb({required this.child, super.key, this.width = 34});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: width,
      height: 34,
      color: ownMapLand,
      padding: const EdgeInsets.all(2),
      child: child,
    ),
  );
}

class CharacterThumb extends StatelessWidget {
  const CharacterThumb({super.key});

  @override
  Widget build(BuildContext context) => const LookThumb(child: FurrPicture());
}

/// All three markers.
class MarkersThumb extends StatelessWidget {
  const MarkersThumb({super.key});

  @override
  Widget build(BuildContext context) => const LookThumb(
    width: 78,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        SpotPicture(MarkerSpot.stop, size: 22, own: StopDot(size: 20)),
        SpotPicture(MarkerSpot.pin, size: 22, own: _Sign('📍')),
        SpotPicture(MarkerSpot.note, size: 22, own: _Sign('💬')),
      ],
    ),
  );
}

class _Sign extends StatelessWidget {
  const _Sign(this.sign);

  final String sign;

  @override
  Widget build(BuildContext context) => Text(
    sign,
    textScaler: TextScaler.noScaling,
    style: const TextStyle(fontSize: 15),
  );
}

class MapPicturesThumb extends ConsumerWidget {
  const MapPicturesThumb({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pick = ref.watch(mapPicturesProvider).value ?? plainPictures;
    return LookThumb(
      child: switch (pick.file) {
        final file? => ImportedPicturesPreview(file),
        null => Image.asset(pick.set.preview, fit: BoxFit.cover),
      },
    );
  }
}

/// The colours in use: panel, button, words.
class ColoursThumb extends StatelessWidget {
  const ColoursThumb({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final c in [Palette.tile, Palette.gold, Palette.ink])
        Container(
          width: 18,
          height: 18,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: Palette.muted.withAlpha(0x66)),
          ),
        ),
    ],
  );
}
