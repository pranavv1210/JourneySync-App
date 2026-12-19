import 'package:flutter/material.dart';

import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../widgets/journey_screen.dart';
import 'activity_feed_screen.dart';
import 'map_screen.dart';
import 'nearby_essentials_screen.dart';
import 'nearby_rides_screen.dart';
import 'explore_solo_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destinations = <_ExploreDestination>[
      _ExploreDestination(
        icon: Icons.map_outlined,
        title: 'Live map',
        subtitle: 'See your position and active rides around you.',
        onTap: () => pushAppRoute(context, const MapScreen()),
      ),
      _ExploreDestination(
        icon: Icons.groups_outlined,
        title: 'Nearby group rides',
        subtitle: 'Discover public rides and request to join.',
        onTap: () => pushAppRoute(context, const NearbyRidesScreen()),
      ),
      _ExploreDestination(
        icon: Icons.route_outlined,
        title: 'Explore solo',
        subtitle: 'Plan a route for your next solo ride.',
        onTap: () => pushAppRoute(context, const ExploreSoloScreen()),
      ),
      _ExploreDestination(
        icon: Icons.local_gas_station_outlined,
        title: 'Nearby essentials',
        subtitle: 'Find fuel and useful stops near your location.',
        onTap:
            () => pushAppRoute(
              context,
              const NearbyEssentialsScreen(type: EssentialType.fuel),
            ),
      ),
      _ExploreDestination(
        icon: Icons.dynamic_feed_outlined,
        title: 'Activity feed',
        subtitle: 'Browse rides riders have chosen to share.',
        onTap: () => pushAppRoute(context, const ActivityFeedScreen()),
      ),
    ];
    final filtered = destinations
        .where(
          (item) =>
              item.title.toLowerCase().contains(_query) ||
              item.subtitle.toLowerCase().contains(_query),
        )
        .toList(growable: false);

    return JourneyScreen(
      bottomNavigationBar: const AppMainBottomNav(currentTab: AppMainTab.maps),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Explore',
                  style: AppTypography.titleLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Open live map',
                onPressed: () => pushAppRoute(context, const MapScreen()),
                icon: const Icon(Icons.map_outlined),
                color: AppColors.textPrimary,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.divider),
                  minimumSize: const Size(44, 44),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged:
                (value) => setState(() => _query = value.trim().toLowerCase()),
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Search passes, scenic roads, or stops',
              prefixIcon: const Icon(Icons.search),
              suffixIcon:
                  _query.isEmpty
                      ? null
                      : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.divider),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.divider),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.explore_outlined,
                  label: 'Explore solo',
                  color: AppColors.primary,
                  onTap: () => pushAppRoute(context, const ExploreSoloScreen()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickAction(
                  icon: Icons.local_gas_station_outlined,
                  label: 'Essentials',
                  color: AppColors.success,
                  onTap:
                      () => pushAppRoute(
                        context,
                        const NearbyEssentialsScreen(type: EssentialType.fuel),
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            _query.isEmpty ? 'Popular routes nearby' : 'Search results',
            style: AppTypography.titleMedium.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Try a route, live map, or nearby stop',
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...filtered.map(
              (item) => _DestinationRow(
                icon: item.icon,
                title: item.title,
                subtitle: item.subtitle,
                onTap: item.onTap,
              ),
            ),
        ],
      ),
    );
  }
}

class _ExploreDestination {
  const _ExploreDestination({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.labelLarge.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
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
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primaryLight),
            ),
            const SizedBox(width: 14),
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
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
