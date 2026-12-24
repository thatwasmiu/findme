import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:flutter/material.dart';

/// Rows of a menu on one panel, a thin line between them.
class MenuPanel extends StatelessWidget {
  const MenuPanel({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CardBox(
    tab: false,
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, row) in children.indexed) ...[
          if (i > 0)
            const Divider(height: 2, color: Palette.glow, thickness: 1),
          row,
        ],
      ],
    ),
  );
}

/// One line of a menu: an icon, what it is, how it is set now, and an arrow. A tap opens a page (›), or, with [child],
/// unfolds its choices right under it (⌄).
class MenuRow extends StatelessWidget {
  const MenuRow({
    required this.icon,
    required this.title,
    required this.onTap,
    super.key,
    this.value = '',
    this.open = false,
    this.child,
  });

  final IconData icon;
  final String title;

  /// How it is set now ("20:00", "Mặc định"), so most visits need no tap.
  final String value;
  final VoidCallback onTap;
  final bool open;

  /// The choices shown while [open]; null = the row leads somewhere else.
  final Widget? child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        button: true,
        expanded: child == null ? null : open,
        label: value.isEmpty ? title : '$title, $value',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: Palette.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Palette.ink,
                      ),
                    ),
                  ),
                  if (value.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: open ? Palette.accent : Palette.muted,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(
                    child == null
                        ? Icons.chevron_right_rounded
                        : open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 24,
                    color: Palette.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (open && child != null)
        Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 14), child: child),
    ],
  );
}
