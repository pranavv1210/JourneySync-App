import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'stitch_brand_symbol.dart';

class StitchShellHeader extends StatelessWidget {
  const StitchShellHeader({
    super.key,
    required this.title,
    required this.actionIcon,
    required this.actionLabel,
    required this.onAction,
    this.preview = false,
    this.notificationDot = false,
    this.showBrand = true,
    this.brand,
  });

  final String title;
  final IconData actionIcon;
  final String actionLabel;
  final VoidCallback onAction;
  final bool preview;
  final bool notificationDot;
  final bool showBrand;
  final Widget? brand;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.background,
      border: Border(bottom: BorderSide(color: AppColors.divider)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          if (showBrand) ...[
            brand ?? const StitchBrandSymbol(size: 24),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: AppTypography.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (preview) ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.divider),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'Preview',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Stack(
            children: [
              IconButton(
                tooltip: actionLabel,
                onPressed: onAction,
                icon: Icon(actionIcon, size: 20),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(40),
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.divider),
                ),
              ),
              if (notificationDot)
                const Positioned(
                  right: 9,
                  top: 9,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(dimension: 8),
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

class StitchMetricStrip extends StatelessWidget {
  const StitchMetricStrip({
    super.key,
    required this.metrics,
    this.large = false,
  });

  final List<({String label, String value})> metrics;
  final bool large;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, metric) in metrics.indexed)
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border:
                        index == 0
                            ? null
                            : const Border(
                              left: BorderSide(color: AppColors.divider),
                            ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? 0 : 12,
                      right: 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.label,
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          metric.value,
                          style: (large
                                  ? AppTypography.headlineMedium
                                  : AppTypography.titleLarge)
                              .copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class StitchSegmentedTabs extends StatelessWidget {
  const StitchSegmentedTabs({
    super.key,
    required this.controller,
    required this.labels,
  });

  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.xs),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: TabBar(
      controller: controller,
      labelStyle: AppTypography.labelMedium,
      unselectedLabelStyle: AppTypography.labelMedium,
      labelColor: AppColors.textPrimary,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelPadding: EdgeInsets.zero,
      indicator: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      splashBorderRadius: BorderRadius.circular(AppRadius.sm),
      tabs: [for (final label in labels) Tab(text: label, height: 40)],
    ),
  );
}
