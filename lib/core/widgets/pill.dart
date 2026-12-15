import 'package:findme/core/theme/palette.dart';
import 'package:flutter/material.dart';

/// The web's `.pill` variants: plain (white), `on` (slate blue), `lav` (the
/// soft one, stone grey now) and `ghost` (transparent, no edge).
enum PillStyle { plain, on, lav, ghost }

/// The rounded button used everywhere (`.pill` in the web's CSS): a thin edge
/// around plain and soft ones, none on `on` and `ghost`.
class Pill extends StatelessWidget {
  const Pill({
    required this.label,
    super.key,
    this.onTap,
    this.style = PillStyle.plain,
    this.selected = false,
    this.semanticLabel,
    this.badge,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final PillStyle style;

  /// Selected beats the soft grey, like `.pill.lav.on`.
  final bool selected;
  final String? semanticLabel;

  /// A small count bubble (incoming friend requests).
  final int? badge;

  /// A Material icon before the label, in the label's colour; with an empty
  /// label the pill is the icon alone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final on = style == PillStyle.on || selected;
    final bg = on
        ? Palette.blue
        : switch (style) {
            PillStyle.lav => Palette.sand,
            PillStyle.ghost => Colors.transparent,
            _ => Colors.white,
          };
    final fg = on ? Colors.white : Palette.ink;
    final words = Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: fg,
        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
      ),
    );
    final glyph = icon == null
        ? null
        : Icon(icon, size: 18, color: on ? fg : Palette.blueDeep);
    final text = glyph == null
        ? words
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              if (label.isNotEmpty) ...[const SizedBox(width: 6), words],
            ],
          );
    final shape = on || style == PillStyle.ghost
        ? const StadiumBorder()
        : const StadiumBorder(side: BorderSide(color: Palette.line));
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Material(
          color: bg,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 40,
                minWidth: 40,
              ), // comfortable tap target
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                // No badge: the bare text, so a long label wraps instead of overflowing a Row.
                child: badge == null || badge! <= 0
                    ? Center(widthFactor: 1, heightFactor: 1, child: text)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          text,
                          if (badge != null && badge! > 0) ...[
                            const SizedBox(width: 4),
                            CircleAvatar(
                              radius: 9,
                              backgroundColor: Palette.blueDeep,
                              child: Text(
                                '$badge',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
