import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../theme/advisight_colors.dart';

/// Brand emblem and wordmark for Advisight ("Smarter Insights, Better Guidance.").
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
    final colors = context.advisightColors;

    final emblem = Semantics(
      label: 'Logo ${AppConstants.appName}',
      child: Container(
        padding: EdgeInsets.all(compact ? 8 : 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1E3A5F), Color(0xFF0D9488)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(compact ? 12 : 20),
          boxShadow: compact
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF1E3A5F).withValues(alpha: 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Icon(
          Icons.insights_rounded,
          size: iconSize,
          color: const Color(0xFFFDE68A),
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
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(text: 'Advi'),
                      TextSpan(
                        text: 'sight',
                        style: TextStyle(color: Color(0xFF5EEAD4)),
                      ),
                    ],
                  ),
                ),
                if (showTagline)
                  const Text(
                    AppConstants.appTagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white70,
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
        RichText(
          text: TextSpan(
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: theme.colorScheme.onSurface,
            ),
            children: [
              const TextSpan(text: 'Advi'),
              TextSpan(
                text: 'sight',
                style: TextStyle(color: colors.brandSecondary),
              ),
            ],
          ),
        ),
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            AppConstants.appTagline,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
