import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/style_gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Picks a pack file from the phone; null when nothing was picked. Swapped in tests.
typedef PackPicker = Future<Uint8List?> Function();

Future<Uint8List?> pickPackFile() async {
  final files = await FilePicker.pickFiles();
  if (files.isEmpty) return null;
  final file = files.first;
  final length = await file.length();
  if (length != null && length > maxPackBytes) {
    throw const StylePackError(StylePackProblem.tooBig);
  }
  return await file.xFile.readAsBytes();
}

final packPickerProvider = Provider<PackPicker>((_) => pickPackFile);

/// In 👤: Kiểu bản đồ. The app's own style or an imported one; import a pack file, delete an imported one. Hidden
/// when no map address (MAP_URL) is set.
class MapStyleSetting extends ConsumerStatefulWidget {
  const MapStyleSetting({super.key});

  @override
  ConsumerState<MapStyleSetting> createState() => _MapStyleSettingState();
}

class _MapStyleSettingState extends ConsumerState<MapStyleSetting> {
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
        await ref.read(mapStyleChoiceProvider.notifier).import(bytes);
      }
    } on StylePackError catch (e) {
      _error = s.mapStyleError(stylePackReason(e.problem));
    } on Object {
      _error = s.mapStyleError(s.mapStyleNotAPack);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    if (config.map == null) return const SizedBox.shrink();
    final styles = config.styles;
    final picked = ref.watch(mapStyleChoiceProvider).value;
    final saved = ref.watch(savedStylesProvider).value ?? const [];
    final choice = ref.read(mapStyleChoiceProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.mapStyleTitle,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Notice(s.mapStyleNote),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              label: s.mapStyleDefault,
              selected: picked == null,
              style: picked == null ? PillStyle.on : PillStyle.plain,
              onTap: () => choice.pick(null),
            ),
            for (final style in saved) ...[
              Pill(
                label: style.name,
                selected: picked == style.id,
                style: picked == style.id ? PillStyle.on : PillStyle.plain,
                onTap: () => choice.pick(style.id),
              ),
              Pill(
                label: '✕',
                semanticLabel: '${s.delete} ${style.name}',
                style: PillStyle.ghost,
                onTap: () => choice.delete(style.id),
              ),
            ],
            if (styles != null)
              Pill(
                label: s.mapStyleGallery,
                style: PillStyle.lav,
                onTap: () =>
                    StyleGalleryScreen.open(context, Uri.parse(styles)),
              ),
            Pill(
              label: s.mapStyleImport,
              style: PillStyle.lav,
              onTap: _busy ? null : _import,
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

/// Why a pack can't be used, as the end of [Strings.mapStyleError].
String stylePackReason(StylePackProblem p) => switch (p) {
  StylePackProblem.notAPack => s.mapStyleNotAPack,
  StylePackProblem.tooBig => s.mapStyleTooBig,
  StylePackProblem.outsideAddress => s.mapStyleOutside,
  StylePackProblem.notOurMap => s.mapStyleNotOurMap,
  StylePackProblem.tooHeavy => s.mapStyleTooHeavy,
  StylePackProblem.badImage => s.mapStyleBadImage,
};
