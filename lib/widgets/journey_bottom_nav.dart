import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class JourneyBottomNavDestination {
  const JourneyBottomNavDestination({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
}

class JourneyBottomNav extends StatelessWidget {
  const JourneyBottomNav({
    super.key,
    required this.destinations,
    required this.onCreate,
  });

  final List<JourneyBottomNavDestination> destinations;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: RepaintBoundary(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 358),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: AppColors.textPrimary.withValues(alpha: 0.15),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _NavItem(destination: destinations[0]),
                  _NavItem(destination: destinations[1]),
                  Expanded(child: _CreateRideButton(onPressed: onCreate)),
                  _NavItem(destination: destinations[2]),
                  _NavItem(destination: destinations[3]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.destination});

  final JourneyBottomNavDestination destination;

  @override
  Widget build(BuildContext context) {
    final active = destination.active;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        onTap: destination.onTap,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          curve: AppCurves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          decoration: BoxDecoration(
            color:
                active
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                destination.icon,
                size: 22,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(height: 3),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSmall.copyWith(
                  color: active ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateRideButton extends StatefulWidget {
  const _CreateRideButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_CreateRideButton> createState() => _CreateRideButtonState();
}

class _CreateRideButtonState extends State<_CreateRideButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: AppDurations.fast,
        curve: AppCurves.easeOutCubic,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                ),
                child: const Icon(
                  Icons.radio_button_checked_rounded,
                  color: AppColors.textOnDark,
                  size: 22,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Record',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
