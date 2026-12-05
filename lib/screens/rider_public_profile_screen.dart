import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/journey_screen.dart';

class RiderPublicProfileScreen extends StatelessWidget {
  const RiderPublicProfileScreen({
    super.key,
    required this.riderId,
    required this.riderName,
  });

  final String riderId;
  final String riderName;

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      child: Column(
        children: [
          JourneyHeader(title: riderName, subtitle: 'Rider profile'),
          const SizedBox(height: 24),
          CircleAvatar(
            radius: 42,
            backgroundColor: AppColors.surfaceAlt,
            child: Text(
              riderName.trim().isEmpty
                  ? 'R'
                  : riderName.trim()[0].toUpperCase(),
              style: AppTypography.displaySmall.copyWith(
                color: AppColors.primaryLight,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const AppEmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Only shared activity is visible',
            message:
                'JourneySync does not expose private profile or ride information.',
          ),
        ],
      ),
    );
  }
}
