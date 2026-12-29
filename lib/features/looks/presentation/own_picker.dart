import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the phone's file picker offers.
enum PickKind { picture, sound, file }

typedef PickedFile = ({String name, Uint8List bytes});

/// Picks a file of at most [max] bytes from the phone; null when nothing was picked. Swapped in tests.
typedef OwnFilePicker = Future<PickedFile?> Function(PickKind kind, int max);

Future<PickedFile?> pickOwnFile(PickKind kind, int max) async {
  final files = await FilePicker.pickFiles(
    type: switch (kind) {
      PickKind.picture => FileType.image,
      PickKind.sound => FileType.audio,
      PickKind.file => FileType.any,
    },
  );
  if (files.isEmpty) return null;
  final file = files.first;
  final length = await file.length();
  if (length != null && length > max) {
    throw const ImportError(ImportProblem.tooBig);
  }
  return (name: file.name, bytes: await file.xFile.readAsBytes());
}

final ownFilePickerProvider = Provider<OwnFilePicker>((_) => pickOwnFile);

/// Runs an import and shows why it was refused. Used by every picker with something to import.
class ImportButton extends ConsumerStatefulWidget {
  const ImportButton({
    required this.kind,
    required this.onFile,
    super.key,
    this.label,
    this.max = maxImportBytes,
    this.others = const [],
  });

  final PickKind kind;
  final int max;
  final String? label;

  /// Saves the file and picks it. What it throws is shown under the button.
  final Future<void> Function(PickedFile file) onFile;

  /// Buttons beside this one.
  final List<Widget> others;

  @override
  ConsumerState<ImportButton> createState() => _ImportButtonState();
}

class _ImportButtonState extends ConsumerState<ImportButton> {
  String? _error;
  bool _busy = false;

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ref.read(ownFilePickerProvider)(
        widget.kind,
        widget.max,
      );
      if (file != null) await widget.onFile(file);
    } on Object catch (e) {
      _error = s.mapStyleError(importReason(e, widget.kind, widget.max));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          Pill(
            label: _busy ? s.importBusy : widget.label ?? s.mapStyleImport,
            icon: Icons.file_open_rounded,
            style: PillStyle.lav,
            onTap: _busy ? null : _import,
          ),
          ...widget.others,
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

/// The buttons that delete what was imported.
List<Widget> deleteButtons(
  List<SavedStyle> saved,
  void Function(String id) onDelete,
) => [
  for (final x in saved)
    Pill(
      label: '${s.delete} ${x.name}',
      icon: Icons.delete_outline_rounded,
      style: PillStyle.ghost,
      onTap: () => onDelete(x.id),
    ),
];

/// Why a file can't be used, as the end of [Strings.mapStyleError].
String importReason(Object e, PickKind kind, int max) => switch (e) {
  ImportError(:final problem, :final detail) => switch (problem) {
    ImportProblem.tooBig => s.importTooBig(max ~/ (1024 * 1024)),
    ImportProblem.notAPicture => s.importNotAPicture,
    ImportProblem.hugePicture => s.importHugePicture,
    ImportProblem.emptyPicture => s.importEmptyPicture,
    ImportProblem.notColours => s.coloursNotColours,
    ImportProblem.hardToRead => s.coloursHardToRead(
      _words(detail),
      detail is Unreadable ? detail.contrast.toStringAsFixed(1) : '?',
    ),
    ImportProblem.notASound => s.soundNotASound,
    ImportProblem.notALook => s.lookNotALook,
  },
  // A map pack inside a look file.
  PictureSetError() || StylePackError() => s.lookBadMap,
  _ => switch (kind) {
    PickKind.picture => s.importNotAPicture,
    PickKind.sound => s.soundNotASound,
    PickKind.file => s.importUnreadable,
  },
};

String _words(Object? detail) =>
    switch (detail is Unreadable ? detail.words : Words.text) {
      Words.text => s.wordsText,
      Words.small => s.wordsSmall,
      Words.picked => s.wordsPicked,
      Words.button => s.wordsButton,
      Words.problem => s.wordsProblem,
    };
