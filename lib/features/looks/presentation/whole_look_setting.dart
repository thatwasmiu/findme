import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/colours.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/look_file.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:findme/features/looks/presentation/look_tiles.dart';
import 'package:findme/features/looks/presentation/own_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus, XFile;

/// The name of what is picked, for a row in 👤: an imported one's, else [otherwise].
String pickedName(
  WidgetRef ref,
  ImportKind kind,
  String? id,
  String otherwise,
) {
  if (id == null) return otherwise;
  final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
  return saved.where((x) => x.id == id).firstOrNull?.name ?? otherwise;
}

/// In 👤, under the row Màu ứng dụng: navy and gold, or colours from a file.
class ColoursSetting extends ConsumerWidget {
  const ColoursSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(coloursProvider);
    final choice = ref.read(coloursProvider.notifier);
    const kind = ImportKind.colours;
    final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(s.coloursNote),
        const SizedBox(height: 10),
        LookTiles(
          children: [
            LookTile(
              label: s.mapStyleDefault,
              selected: picked == null,
              onTap: () => choice.pick(null),
              child: const _ColourSample(AppColours.navy),
            ),
            for (final x in saved)
              LookTile(
                label: x.name,
                selected: x.id == picked,
                onTap: () => choice.pick(x.id),
                child: switch (ref.watch(colourSetProvider(x.id)).value) {
                  final colours? => _ColourSample(colours),
                  null => const SizedBox.expand(),
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        ImportButton(
          kind: PickKind.file,
          max: 1024 * 1024,
          onFile: (f) => choice.import(f.bytes),
          others: deleteButtons(saved, choice.delete),
        ),
      ],
    );
  }
}

/// A little panel of the app in [c]: words, small words and a button.
class _ColourSample extends StatelessWidget {
  const _ColourSample(this.c);

  final AppColours c;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.cover,
    child: Container(
      width: 108,
      height: 100,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.panel, c.panelDeep],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Find Me',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: c.ink,
              fontSize: 15,
              height: 1.2,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
            ),
          ),
          Text(
            '12:30',
            textScaler: TextScaler.noScaling,
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.2),
          ),
          Row(
            children: [
              for (final (bg, fg, rim) in [
                (c.gold, c.onGold, c.goldEdge),
                (c.tile, c.accent, c.edge),
              ])
                Container(
                  width: 34,
                  height: 24,
                  margin: const EdgeInsets.only(right: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    border: Border.all(color: rim, width: 2),
                  ),
                  child: Text(
                    'Aa',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

String soundName(OwnSound which) => switch (which) {
  OwnSound.nearby => s.soundNearby,
  OwnSound.call => s.soundCall,
};

/// In 👤, under the row Âm thanh (Android): the sound for a friend nearby and for a call. A tap picks one and plays its
/// start.
class SoundsSetting extends ConsumerStatefulWidget {
  const SoundsSetting({super.key});

  @override
  ConsumerState<SoundsSetting> createState() => _SoundsSettingState();
}

class _SoundsSettingState extends ConsumerState<SoundsSetting> {
  OwnSound _which = OwnSound.nearby;
  late final SoundPlayer _player;

  @override
  void initState() {
    super.initState();
    _player = ref.read(soundPlayerProvider); // not `ref` in [dispose]
  }

  @override
  void dispose() {
    unawaited(_player.stop());
    super.dispose();
  }

  Future<void> _pick(String? id) async {
    final which = _which;
    await ref.read(soundsProvider.notifier).pick(which, id);
    final path = ref.read(soundsProvider).value?[which]?.path;
    if (!mounted) return;
    await (path == null ? _player.stop() : _player.play(path));
  }

  @override
  Widget build(BuildContext context) {
    final own = ref.watch(soundsProvider).value?[_which]?.id;
    final sounds = ref.read(soundsProvider.notifier);
    const kind = ImportKind.sounds;
    final saved = ref.watch(savedImportsProvider(kind)).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Notice(s.soundsNote),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 8,
          children: [
            for (final which in OwnSound.values)
              Pill(
                label: soundName(which),
                selected: which == _which,
                onTap: () => setState(() => _which = which),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LookTiles(
          children: [
            LookTile(
              label: s.soundDefault,
              selected: own == null,
              onTap: () => _pick(null),
              child: const _SoundIcon(Icons.phone_android_rounded),
            ),
            for (final x in saved)
              LookTile(
                label: x.name,
                selected: x.id == own,
                onTap: () => _pick(x.id),
                child: const _SoundIcon(Icons.music_note_rounded),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ImportButton(
          kind: PickKind.sound,
          max: maxSoundBytes,
          label: s.importSound,
          onFile: (f) async => await _pick(
            await sounds.add(importName(f.name, s.soundsTitle), f.bytes),
          ),
          others: deleteButtons(saved, sounds.delete),
        ),
      ],
    );
  }
}

class _SoundIcon extends StatelessWidget {
  const _SoundIcon(this.icon);

  final IconData icon;

  // On the map's land colour, whatever the app's colours are.
  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: 40, color: AppColours.navy.panel);
}

/// Sends a file on with the phone's share sheet. Swapped in tests.
typedef FileSharer = Future<void> Function(String fileName, Uint8List bytes);

Future<void> shareFile(String fileName, Uint8List bytes) async {
  final file = File('${(await getTemporaryDirectory()).path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'application/json')]),
  );
}

final fileSharerProvider = Provider<FileSharer>((_) => shareFile);

/// In 👤, under the row Toàn bộ giao diện: everything picked above as one file to give away, or someone else's.
class WholeLookSetting extends ConsumerStatefulWidget {
  const WholeLookSetting({super.key});

  @override
  ConsumerState<WholeLookSetting> createState() => _WholeLookSettingState();
}

class _WholeLookSettingState extends ConsumerState<WholeLookSetting> {
  String? _note;
  bool _failed = false;

  Future<void> _share() async {
    String? failed;
    try {
      final bytes = await ref.read(lookFilesProvider).save(s.lookMine);
      await ref.read(fileSharerProvider)('find-me-look.json', bytes);
    } on Object {
      failed = s.lookShareFailed;
    }
    if (mounted) {
      setState(() {
        _note = failed;
        _failed = failed != null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Notice(s.lookNote),
      const SizedBox(height: 10),
      ImportButton(
        kind: PickKind.file,
        max: maxLookBytes,
        label: s.lookImport,
        onFile: (f) async {
          final name = await ref.read(lookFilesProvider).use(f.bytes);
          if (mounted) {
            setState(() {
              _note = s.lookUsed(name);
              _failed = false;
            });
          }
        },
        others: [
          Pill(
            label: s.lookShare,
            icon: Icons.ios_share_rounded,
            onTap: _share,
          ),
        ],
      ),
      if (_note != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Notice(_note!, error: _failed),
        ),
    ],
  );
}

/// The last row of the looks in 👤: everything back to the app's own, after one question. What was imported stays in the
/// lists.
class ResetLookRow extends ConsumerWidget {
  const ResetLookRow({super.key});

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final files = ref.read(lookFilesProvider);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(s.lookResetAsk),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.lookResetYes),
          ),
        ],
      ),
    );
    if (yes ?? false) await files.reset();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => MenuRow(
    title: s.lookReset,
    icon: Icons.restart_alt_rounded,
    arrow: false,
    onTap: ref.watch(plainLookProvider) ? null : () => _ask(context, ref),
  );
}
