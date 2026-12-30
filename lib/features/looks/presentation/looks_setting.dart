import 'dart:io';
import 'dart:math' as math;

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/print_sheet.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/presentation/look_tiles.dart';
import 'package:findme/features/looks/presentation/own_picker.dart';
import 'package:findme/features/looks/presentation/spot_picture.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String outfitName(FurrOutfit o) => switch (o) {
  FurrOutfit.plain => s.outfitPlain,
  FurrOutfit.nonLa => s.outfitNonLa,
  FurrOutfit.raincoat => s.outfitRaincoat,
  FurrOutfit.rider => s.outfitRider,
  FurrOutfit.king => s.outfitKing,
  FurrOutfit.tet => s.outfitTet,
};

String characterName(Character c) => switch (c) {
  Character.furr => 'Ferr',
  Character.buffalo => s.characterBuffalo,
  Character.duckling => s.characterDuckling,
  Character.fox => s.characterFox,
};

String trailStyleName(TrailStyle t) => switch (t) {
  TrailStyle.paws => s.trailPaws,
  TrailStyle.shoes => s.trailShoes,
  TrailStyle.arrows => s.trailArrows,
  TrailStyle.stars => s.trailStars,
  TrailStyle.flowers => s.trailFlowers,
  TrailStyle.line => s.trailLine,
};

/// In 👤, under the row Nhân vật: who stands on the map, one of the app's or a picture of your own.
class CharacterSetting extends ConsumerWidget {
  const CharacterSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(looksProvider);
    final own = looks.ownCharacter?.id;
    final change = ref.read(looksProvider.notifier);
    const kind = ImportKind.characters;
    final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
    // Your picture stands where the character would on the map: say so, or picking one looks broken.
    final photo = ref.watch(
      friendsControllerProvider.select((s) => s.me?.avatar != null),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(photo ? s.characterPhotoNote : s.characterNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final c in Character.values)
              LookTile(
                label: characterName(c),
                selected: own == null && c == looks.character,
                onTap: () => change.play(c),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image.asset(
                    c == Character.furr ? looks.outfit.asset : c.asset,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            for (final x in saved)
              LookTile(
                label: x.name,
                selected: x.id == own,
                onTap: () => change.pickOwn(kind, x.id),
                child: OwnPicture(kind, x.id),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ImportButton(
          kind: PickKind.picture,
          label: s.importPicture,
          onFile: (f) async {
            final id = await change.add(
              kind,
              importName(f.name, s.characterTitle),
              f.bytes,
            );
            await change.pickOwn(kind, id);
          },
          others: deleteButtons(saved, (id) => change.delete(kind, id)),
        ),
      ],
    );
  }
}

/// An imported picture on its tile.
class OwnPicture extends ConsumerWidget {
  const OwnPicture(this.kind, this.id, {super.key});

  final ImportKind kind;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(importPathProvider((kind, id))).value;
    return path == null
        ? const SizedBox.expand()
        : Padding(
            padding: const EdgeInsets.all(6),
            child: Image.file(
              File(path),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.expand(),
            ),
          );
  }
}

/// In 👤, under the row Trang phục của Ferr: what he wears, on this phone. The row is there while Ferr is picked: the
/// outfits are drawn to fit him.
class OutfitSetting extends ConsumerWidget {
  const OutfitSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(looksProvider.select((l) => l.outfit));
    // Your picture stands where Ferr would on the map: say so, or picking an outfit looks broken.
    final photo = ref.watch(
      friendsControllerProvider.select((s) => s.me?.avatar != null),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(photo ? s.outfitPhotoNote : s.outfitNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final o in FurrOutfit.values)
              LookTile(
                label: outfitName(o),
                selected: o == picked,
                onTap: () => ref.read(looksProvider.notifier).wear(o),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image.asset(o.asset, fit: BoxFit.contain),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// In 👤, under the row Kiểu đường đi: how your own trail is drawn, on this phone: one of the app's styles, or a small
/// picture of your own in place of the prints.
class TrailStyleSetting extends ConsumerWidget {
  const TrailStyleSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final looks = ref.watch(looksProvider);
    final own = looks.ownPrint?.id;
    final change = ref.read(looksProvider.notifier);
    const kind = ImportKind.prints;
    final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(s.trailStyleNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final t in TrailStyle.values)
              LookTile(
                label: trailStyleName(t),
                selected: own == null && t == looks.trail,
                onTap: () => change.draw(t),
                child: CustomPaint(
                  painter: TrailSample(t),
                  child: const SizedBox.expand(),
                ),
              ),
            for (final x in saved)
              LookTile(
                label: x.name,
                selected: x.id == own,
                onTap: () => change.pickOwn(kind, x.id),
                child: _OwnPrintSample(x.id),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Notice(s.trailOwnNote),
        const SizedBox(height: 8),
        ImportButton(
          kind: PickKind.picture,
          label: s.importPicture,
          onFile: (f) async {
            final id = await change.add(
              kind,
              importName(f.name, s.trailStyleTitle),
              f.bytes,
            );
            await change.pickOwn(kind, id);
          },
          others: deleteButtons(saved, (id) => change.delete(kind, id)),
        ),
      ],
    );
  }
}

/// A walk in an imported print, painted by the map's own code.
class _OwnPrintSample extends ConsumerWidget {
  const _OwnPrintSample(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = ref.watch(printSampleProvider(id)).value;
    return sheet == null
        ? const SizedBox.expand()
        : CustomPaint(
            painter: TrailSample(TrailStyle.paws, print: sheet),
            child: const SizedBox.expand(),
          );
  }
}

String markerName(MarkerSpot spot) => switch (spot) {
  MarkerSpot.stop => s.markerStop,
  MarkerSpot.pin => s.markerPin,
  MarkerSpot.note => s.markerNote,
};

/// In 👤, under the row Hình đánh dấu: the markers of the places you stayed, a new pin and a note from your link. Every
/// imported picture can be used for any of them.
class MarkersSetting extends ConsumerStatefulWidget {
  const MarkersSetting({super.key});

  @override
  ConsumerState<MarkersSetting> createState() => _MarkersSettingState();
}

class _MarkersSettingState extends ConsumerState<MarkersSetting> {
  MarkerSpot _spot = MarkerSpot.stop;

  @override
  Widget build(BuildContext context) {
    final own = ref.watch(looksProvider.select((l) => l.markers[_spot]))?.id;
    final change = ref.read(looksProvider.notifier);
    const kind = ImportKind.markers;
    final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(s.markersNote),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 8,
          children: [
            for (final spot in MarkerSpot.values)
              Pill(
                label: markerName(spot),
                selected: spot == _spot,
                onTap: () => setState(() => _spot = spot),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LookTiles(
          children: [
            LookTile(
              label: s.mapStyleDefault,
              selected: own == null,
              onTap: () => change.unmark(_spot),
              child: Center(
                child: switch (_spot) {
                  MarkerSpot.stop => const StopDot(size: 46),
                  MarkerSpot.pin => const Text(
                    '📍',
                    style: TextStyle(fontSize: 38),
                  ),
                  MarkerSpot.note => const Text(
                    '💬',
                    style: TextStyle(fontSize: 38),
                  ),
                },
              ),
            ),
            for (final x in saved)
              LookTile(
                label: x.name,
                selected: x.id == own,
                onTap: () => change.pickOwn(kind, x.id, spot: _spot),
                child: OwnPicture(kind, x.id),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ImportButton(
          kind: PickKind.picture,
          label: s.importPicture,
          onFile: (f) async {
            final spot = _spot;
            final id = await change.add(
              kind,
              importName(f.name, markerName(spot)),
              f.bytes,
            );
            await change.pickOwn(kind, id, spot: spot);
          },
          others: deleteButtons(saved, (id) => change.delete(kind, id)),
        ),
      ],
    );
  }
}

/// Also the preview in 👤. A short walk up the tile, through the four colours of the day, painted by the map's own code.
class TrailSample extends CustomPainter {
  const TrailSample(this.style, {this.print, this.size = 12});

  final TrailStyle style;
  final PrintSheet? print;
  final double size;

  /// Degrees per step of the drawing: centimetres on the ground, so nothing here counts as a hole in the trail.
  static const _unit = 1e-7;

  static final List<TrackPoint> _walk = [
    for (var i = 0; i <= 40; i++)
      TrackPoint(
        // An S, from the bottom left to the top right.
        (50 + 26 * math.sin((i / 40 - 0.5) * 1.5 * math.pi)) * _unit,
        (12 + 76 * i / 40) * _unit,
        DateTime(
              2026,
              1,
              1,
              const [8, 14, 19, 22][i * 4 ~/ 41],
            ).millisecondsSinceEpoch ~/
            1000,
      ),
  ];

  @override
  void paint(Canvas canvas, Size area) => paintTrail(
    canvas,
    _walk,
    project: (p) => Offset(
      p.lon / _unit * area.width / 100,
      area.height * (1 - p.lat / _unit / 100),
    ),
    area: area,
    size: size,
    style: style,
    print: print,
  );

  @override
  bool shouldRepaint(TrailSample old) =>
      old.style != style || old.print != print || old.size != size;
}
