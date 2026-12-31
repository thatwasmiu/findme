import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter/material.dart';

/// A tapped store: its name, the website it opens, and Mở.
class StoreCard extends StatelessWidget {
  const StoreCard({
    required this.store,
    required this.onOpen,
    required this.onClose,
    super.key,
  });

  final MapStore store;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => CardBox(
    padding: const EdgeInsets.all(12),
    child: Row(
      spacing: 10,
      children: [
        Text(store.icon, style: const TextStyle(fontSize: 28)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                store.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Notice(store.url.host),
            ],
          ),
        ),
        Pill(label: s.storeOpen, style: PillStyle.on, onTap: onOpen),
        Pill(
          label: '✕',
          style: PillStyle.ghost,
          semanticLabel: s.close,
          onTap: onClose,
        ),
      ],
    ),
  );
}
