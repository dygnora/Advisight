import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Monochrome brand emblem and wordmark for Akademiku ("Smarter Academic Guidance.").
class AdvisightBrandMark extends StatelessWidget {
  const AdvisightBrandMark({
    super.key,
    this.iconSize = 36,
    this.showWordmark = true,
    this.showTagline = true,
    this.compact = false,
  });

  final double iconSize;
  final bool showWordmark;
  final bool showTagline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final emblem = Semantics(
      label: 'Logo ${AppConstants.appName}',
      child: Container(
        padding: EdgeInsets.all(compact ? 7 : 15),
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(compact ? 10 : 18),
        ),
        child: Image.asset(
          'assets/images/akademiku_logo.png',
          width: iconSize,
          height: iconSize,
          color: scheme.onPrimary,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Icon(
            Icons.insights_rounded,
            size: iconSize,
            color: scheme.onPrimary,
          ),
        ),
      ),
    );

    if (!showWordmark) return emblem;

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          emblem,
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppConstants.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: scheme.onSurface,
                  ),
                ),
                if (showTagline)
                  Text(
                    AppConstants.appTagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        emblem,
        const SizedBox(height: 14),
        Text(
          AppConstants.appName,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: scheme.onSurface,
          ),
        ),
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            AppConstants.appTagline,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
