import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In 👤, under the row Bản đồ ngoại tuyến (the row has the title): download, pause, update or delete the Vietnam map saved on this phone. Hidden when no
/// map address (MAP_URL) is set.
class OfflineMapSetting extends ConsumerWidget {
  const OfflineMapSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(appConfigProvider).map == null) {
      return const SizedBox.shrink();
    }
    final st = ref.watch(offlineMapProvider).value;
    final ctl = ref.read(offlineMapProvider.notifier);
    final saved = st?.saved;
    final latest = st?.latest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (saved != null)
          Text(s.offlineMapSaved(mapDate(saved.file), megabytes(saved.bytes)))
        else
          Notice(s.offlineMapNote),
        const SizedBox(height: 6),
        if (st != null && st.downloading) ...[
          LinearProgressIndicator(value: st.progress),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  s.offlineMapDownloading(((st.progress ?? 0) * 100).floor()),
                ),
              ),
              Pill(
                label: s.offlineMapStop,
                icon: Icons.pause_rounded,
                onTap: ctl.stop,
              ),
            ],
          ),
        ] else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (saved == null)
                Pill(
                  label: s.offlineMapDownload(
                    latest == null ? '…' : megabytes(latest.bytes),
                  ),
                  icon: Icons.download_rounded,
                  style: PillStyle.lav,
                  onTap: st == null ? null : ctl.download,
                )
              else if (st != null && st.updatable)
                Pill(
                  label: s.offlineMapUpdate(megabytes(latest!.bytes)),
                  icon: Icons.refresh_rounded,
                  style: PillStyle.lav,
                  onTap: ctl.download,
                ),
              if (saved != null) Pill(label: s.delete, onTap: ctl.delete),
            ],
          ),
        if (st != null && st.failed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Notice(s.offlineMapFailed, error: true),
          ),
      ],
    );
  }
}

/// `vietnam-20261221.pmtiles` → `21/12/2026`.
String mapDate(String file) {
  final d = mapFileName.firstMatch(file)?.group(1);
  if (d == null) return file;
  return '${d.substring(6)}/${d.substring(4, 6)}/${d.substring(0, 4)}';
}

/// 285578526 → `286 MB`; 0 (size unknown) → `…`.
String megabytes(int bytes) =>
    bytes <= 0 ? '…' : '${(bytes / 1000000).round()} MB';
