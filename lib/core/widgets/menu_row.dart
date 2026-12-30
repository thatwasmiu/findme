import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart' show boardRadius;
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:flutter/material.dart';

const double _iconSize = 22;
const double _side = 14;
const double _gap = 14;

/// One category of a menu: its rows on one rounded card, a thin line between them, and its name above.
class MenuPanel extends StatelessWidget {
  const MenuPanel({required this.children, super.key, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (title case final title?)
        Padding(
          padding: const EdgeInsets.fromLTRB(_side, 0, _side, 8),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Palette.muted,
              ),
            ),
          ),
        ),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  // From the words on, so the icons read as one column.
                  indent: switch (row) {
                    MenuRow(icon: null) || MenuSwitch(icon: null) => _side,
                    _ => _side + _iconSize + _gap,
                  },
                  color: Palette.glow.withAlpha(0x80),
                ),
              row,
            ],
          ],
        ),
      ),
    ],
  );
}

/// A flat rounded card: navy on the sheet's deeper navy, no outline and no drop.
class SoftCard extends StatelessWidget {
  const SoftCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.panel,
    borderRadius: BorderRadius.circular(boardRadius),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// One line of a menu: an icon, what it is (a second line under it when there is more to say), how it is set now, and ›
/// when it leads somewhere.
class MenuRow extends StatelessWidget {
  const MenuRow({
    required this.title,
    required this.onTap,
    super.key,
    this.icon,
    this.subtitle = '',
    this.danger = false,
    this.value = '',
    this.preview,
    this.arrow = true,
  });

  /// Null in a list of things of one kind (trips, plans), where every icon would be the same.
  final IconData? icon;
  final String title;
  final String subtitle;

  /// Deletes something: in red.
  final bool danger;

  /// How it is set now ("20:00", "Mặc định"), so most visits need no tap.
  final String value;

  /// A picture of how it is set, shown instead of [value], which screen readers still say.
  final Widget? preview;

  /// Null: nothing to do now, the row is dimmed.
  final VoidCallback? onTap;

  /// Off for a row that acts at once.
  final bool arrow;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: [
      title,
      if (subtitle.isNotEmpty) subtitle,
      if (value.isNotEmpty) value,
    ].join(', '),
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(_side, 6, 10, 6),
            child: Row(
              children: [
                if (icon case final icon?) ...[
                  Icon(
                    icon,
                    size: _iconSize,
                    color: danger ? Palette.error : Palette.accent,
                  ),
                  const SizedBox(width: _gap),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: danger ? Palette.error : Palette.ink,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 13, color: Palette.muted),
                        ),
                    ],
                  ),
                ),
                if (preview case final preview?) ...[
                  const SizedBox(width: 8),
                  preview,
                ] else if (value.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: Palette.muted),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                if (arrow)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: Palette.muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens a row's choices in a sheet of their own, as tall as they need, above the keyboard. Answers what the sheet was
/// closed with.
Future<T?> openSetting<T>(
  BuildContext context, {
  required IconData icon,
  required String title,
  required Widget child,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 4),
          child: SheetHeader(icon: icon, title: title),
        ),
        Flexible(
          child: SingleChildScrollView(
            // The 8 is room for a text box's name; at the bottom, the phone's own bar.
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: child,
          ),
        ),
      ],
    ),
  ),
);

/// One line of a menu that is on or off.
class MenuSwitch extends StatelessWidget {
  const MenuSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
    super.key,
    this.icon,
    this.subtitle = '',
  });

  final IconData? icon;
  final String title;
  final String subtitle;
  final bool value;

  /// Null: cannot be changed now.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: const EdgeInsets.only(left: _side, right: 10),
    horizontalTitleGap: _gap,
    visualDensity: VisualDensity.compact,
    activeThumbColor: Palette.onGold,
    secondary: icon == null
        ? null
        : Icon(icon, size: _iconSize, color: Palette.accent),
    title: Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Palette.ink,
      ),
    ),
    subtitle: subtitle.isEmpty
        ? null
        : Text(subtitle, style: TextStyle(fontSize: 13, color: Palette.muted)),
    value: value,
    onChanged: onChanged,
  );
}
