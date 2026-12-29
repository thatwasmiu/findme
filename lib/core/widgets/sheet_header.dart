import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:flutter/material.dart';

/// A sheet's title row, the same on every sheet: a gold badge with the
/// sheet's icon, tipped a little, the title in bold italic and ✕ to close.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    required this.icon,
    required this.title,
    super.key,
    this.onClose,
  });

  final IconData icon;
  final String title;

  /// Defaults to closing the sheet.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SheetEmblem(icon),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Palette.ink,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            fontSize: 20,
            shadows: [
              Shadow(color: Palette.wordShadow, offset: const Offset(3, 3)),
            ],
          ),
        ),
      ),
      Pill(
        label: '✕',
        semanticLabel: s.close,
        onTap: onClose ?? () => Navigator.maybePop(context),
      ),
    ],
  );
}

/// The sheet's badge: a gold tile with the sheet's icon on it, tipped a little.
class SheetEmblem extends StatelessWidget {
  const SheetEmblem(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -0.14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.gold,
          border: Border.fromBorderSide(
            BorderSide(color: Palette.goldEdge, width: 2),
          ),
          boxShadow: [
            BoxShadow(color: Palette.edge, offset: const Offset(3, 4)),
          ],
        ),
        child: SizedBox.square(
          dimension: 36,
          child: Icon(icon, color: Palette.onGold, size: 22),
        ),
      ),
    ),
  );
}
