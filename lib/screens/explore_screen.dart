import 'package:flutter/material.dart';

import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../widgets/journey_screen.dart';
import 'activity_feed_screen.dart';
import 'map_screen.dart';
import 'nearby_essentials_screen.dart';
import 'nearby_rides_screen.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      bottomNavigationBar: const AppMainBottomNav(currentTab: AppMainTab.maps),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const JourneyHeader(
            title: 'Maps',
            subtitle: 'Live roads, nearby rides, and rider essentials',
          ),
          const SizedBox(height: 24),
          _DestinationRow(
            icon: Icons.map_outlined,
            title: 'Open live map',
            subtitle: 'Use your current position and discover active rides.',
            onTap: () => pushAppRoute(context, const MapScreen()),
          ),
          _DestinationRow(
            icon: Icons.groups_outlined,
            title: 'Nearby group rides',
            subtitle: 'Browse real public rides available around you.',
            onTap: () => pushAppRoute(context, const NearbyRidesScreen()),
          ),
          _DestinationRow(
            icon: Icons.local_gas_station_outlined,
            title: 'Nearby essentials',
            subtitle: 'Find fuel and services using your live location.',
            onTap:
                () => pushAppRoute(
                  context,
                  const NearbyEssentialsScreen(type: EssentialType.fuel),
                ),
          ),
          _DestinationRow(
            icon: Icons.dynamic_feed_outlined,
            title: 'Activity feed',
            subtitle: 'See completed rides riders chose to share.',
            onTap: () => pushAppRoute(context, const ActivityFeedScreen()),
          ),
        ],
      ),
    );
  }
}

class _DestinationRow extends StatelessWidget {
  const _DestinationRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: AppColors.primaryLight),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
