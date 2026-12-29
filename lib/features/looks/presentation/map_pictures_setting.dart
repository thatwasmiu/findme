import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/looks/data/map_pictures.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/domain/map_pictures.dart';
import 'package:findme/features/looks/presentation/look_tiles.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart'
    show packPickerProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String mapPicturesName(MapPictures p) => switch (p) {
  MapPictures.badges => s.picturesBadges,
  MapPictures.town => s.picturesTown,
  MapPictures.old => s.picturesOld,
  MapPictures.cats => s.picturesCats,
};

/// The picked set's name, for the row in 👤.
final picturesPickNameProvider = Provider<String>((ref) {
  final pick = ref.watch(mapPicturesProvider).value ?? plainPictures;
  final saved = pick.file == null
      ? null
      : ref.watch(savedPictureSetsProvider).value;
  for (final set in saved ?? const <SavedStyle>[]) {
    if (set.id == pick.file) return set.name;
  }
  return mapPicturesName(pick.set);
});

/// In 👤, under the row Hình trên bản đồ: how houses, hospitals and other places are drawn, on this phone: one of the
/// app's sets or an imported one; import a set's file, delete an imported one. The row is hidden when no map address
/// (MAP_URL) is set.
class MapPicturesSetting extends ConsumerStatefulWidget {
  const MapPicturesSetting({super.key});

  @override
  ConsumerState<MapPicturesSetting> createState() => _MapPicturesSettingState();
}

class _MapPicturesSettingState extends ConsumerState<MapPicturesSetting> {
  String? _error;
  bool _busy = false;

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(packPickerProvider)();
      if (bytes != null) {
        await ref.read(mapPicturesProvider.notifier).import(bytes);
      }
    } on PictureSetError catch (e) {
      _error = s.mapStyleError(_reason(e));
    } on StylePackError {
      _error = s.mapStyleError(s.mapStyleTooBig); // the picker's own check
    } on Object {
      _error = s.mapStyleError(s.picturesNotASet);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picked = ref.watch(mapPicturesProvider).value;
    final saved = ref.watch(savedPictureSetsProvider).value ?? const [];
    final choice = ref.read(mapPicturesProvider.notifier);
    // An imported map style can bring its own pictures: say so, or picking a set looks broken.
    final hidden = ref.watch(styleHasPicturesProvider).value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(hidden ? s.picturesHiddenNote : s.picturesNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            for (final p in MapPictures.values)
              LookTile(
                label: mapPicturesName(p),
                selected: picked == (set: p, file: null),
                onTap: () => choice.pick(p),
                child: Image.asset(p.preview, fit: BoxFit.cover),
              ),
            for (final set in saved)
              LookTile(
                label: set.name,
                selected: picked?.file == set.id,
                onTap: () => choice.pickFile(set.id),
                child: ImportedPicturesPreview(set.id),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              label: s.mapStyleImport,
              icon: Icons.file_open_rounded,
              style: PillStyle.lav,
              onTap: _busy ? null : _import,
            ),
            for (final set in saved)
              Pill(
                label: '${s.delete} ${set.name}',
                icon: Icons.delete_outline_rounded,
                style: PillStyle.ghost,
                onTap: () => choice.delete(set.id),
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Notice(_error!, error: true),
          ),
      ],
    );
  }
}

/// Why a set can't be used, as the end of [Strings.mapStyleError].
String _reason(PictureSetError e) => switch (e.problem) {
  PictureSetProblem.notASet => s.picturesNotASet,
  PictureSetProblem.tooBig => s.mapStyleTooBig,
  PictureSetProblem.outsideAddress => s.picturesOutside,
  PictureSetProblem.missing => s.picturesMissing(e.names.take(4).join(', ')),
  PictureSetProblem.badImage => s.picturesBadImage,
};

/// Four of an imported set's pictures, where the app's own previews have theirs.
class ImportedPicturesPreview extends ConsumerWidget {
  const ImportedPicturesPreview(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = ref.watch(pictureSheetProvider(id)).value;
    return sheet == null
        ? const SizedBox.expand()
        : CustomPaint(
            painter: _PreviewPainter(sheet),
            child: const SizedBox.expand(),
          );
  }
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter(this.sheet);

  final PictureSheet sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final road = size.shortestSide * 0.1;
    void roads(double width, Color colour) {
      final p = Paint()
        ..color = colour
        ..strokeWidth = width;
      final Size(width: w, height: h) = size;
      canvas
        ..drawLine(Offset(-9, h * 0.53), Offset(w + 9, h * 0.47), p)
        ..drawLine(Offset(w * 0.5, -9), Offset(w * 0.54, h + 9), p);
    }

    canvas.drawRect(
      Rect.fromLTRB(
        size.width * 0.6,
        size.height * 0.58,
        size.width,
        size.height,
      ),
      Paint()..color = const Color(0xFFA8DD9C), // the map's park
    );
    roads(road + 3, const Color(0xFF3D3F5E));
    roads(road, const Color(0xFFFFFFFF));
    // A set need not have houses or a hospital of its own.
    for (final (names, x, y) in const [
      (['home1', 'shop'], 0.24, 0.23),
      (['hospital', 'health'], 0.76, 0.21),
      (['cafe'], 0.25, 0.76),
      (['park'], 0.78, 0.76),
    ]) {
      final from = sheet.at[names.firstWhere(sheet.at.containsKey)]!;
      final k = size.shortestSide * 0.4 / from.longestSide;
      canvas.drawImageRect(
        sheet.image,
        from,
        Rect.fromCenter(
          center: Offset(size.width * x, size.height * y),
          width: from.width * k,
          height: from.height * k,
        ),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.sheet != sheet;
}
