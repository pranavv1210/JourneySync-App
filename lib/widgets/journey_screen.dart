import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class JourneyScreen extends StatelessWidget {
  const JourneyScreen({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 24),
    this.safeArea = true,
    this.scrollable = true,
    this.backgroundColor = AppColors.background,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool safeArea;
  final bool scrollable;
  final Color backgroundColor;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  @override
  Widget build(BuildContext context) {
    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final resolvedPadding =
            padding == const EdgeInsets.fromLTRB(16, 16, 16, 24)
                ? const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                )
                : padding;
        return Padding(
          padding: resolvedPadding,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.formMax,
              ),
              child: child,
            ),
          ),
        );
      },
    );
    if (scrollable) {
      content = SingleChildScrollView(child: content);
    }
    if (safeArea) {
      content = SafeArea(child: content);
    }
    return Scaffold(
      backgroundColor: backgroundColor,
      body: content,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
    );
  }
}

class JourneyHeader extends StatelessWidget {
  const JourneyHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.leading,
    this.trailing,
    this.centerTitle = false,
    this.surface = false,
    this.showEyebrow = true,
    this.showSubtitle = true,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? leading;
  final Widget? trailing;
  final bool centerTitle;
  final bool surface;
  final bool showEyebrow;
  final bool showSubtitle;

  @override
  Widget build(BuildContext context) {
    final text = LayoutBuilder(
      builder: (context, constraints) {
        final compactTitle = constraints.maxWidth < 330;
        final titleStyle =
            compactTitle
                ? AppTypography.headlineMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                )
                : AppTypography.headlineLarge.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                );

        return Column(
          crossAxisAlignment:
              centerTitle
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
          children: [
            if (showEyebrow && eyebrow != null) ...[
              Text(
                eyebrow!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: centerTitle ? TextAlign.center : TextAlign.start,
              style: titleStyle,
            ),
            if (showSubtitle && subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: centerTitle ? TextAlign.center : TextAlign.start,
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        );
      },
    );

    final content =
        leading == null && trailing == null
            ? text
            : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(child: text),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  trailing!,
                ],
              ],
            );

    if (!surface) return content;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: content,
    );
  }
}

class JourneyBackButton extends StatelessWidget {
  const JourneyBackButton({
    super.key,
    this.onPressed,
    this.icon = Icons.arrow_back_rounded,
    this.tooltip = 'Back',
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed ?? () => Navigator.maybePop(context),
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.divider),
      ),
    );
  }
}

class JourneyHeroBand extends StatelessWidget {
  const JourneyHeroBand({
    super.key,
    required this.child,
    this.icon,
    this.color = AppColors.primary,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
  });

  final Widget child;
  final IconData? icon;
  final Color color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xxxl),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -18,
            child: Icon(
              icon ?? Icons.route_rounded,
              size: 112,
              color: color.withValues(alpha: 0.06),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
