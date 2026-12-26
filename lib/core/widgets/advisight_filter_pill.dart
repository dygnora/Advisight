import 'package:flutter/material.dart';

/// High-contrast, Material 3-safe filter pill button for Advisight.
///
/// Renders background via [Material.color] and foreground directly on [Text]
/// and [Icon], avoiding Material 3 `ChipThemeData` / `Ink` contrast overrides.
class AdvisightFilterPill extends StatelessWidget {
  const AdvisightFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showCheckmark = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool showCheckmark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unselectedSurface = theme.cardTheme.color ?? scheme.surface;

    final backgroundColor = selected ? scheme.primary : unselectedSurface;
    final foregroundColor = selected ? scheme.onPrimary : scheme.onSurface;
    final borderColor = selected ? scheme.primary : scheme.outline;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: foregroundColor),
                  const SizedBox(width: 6),
                ] else if (selected && showCheckmark) ...[
                  Icon(Icons.check_rounded, size: 16, color: foregroundColor),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foregroundColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
