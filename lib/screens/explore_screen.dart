import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../services/ride_analytics_engine.dart';
import '../services/social_service.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/stitch_shell_components.dart';
import 'activity_detail_screen.dart';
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
  final SocialService _socialService = SocialService();
  String _query = '';
  String _city = '';
  List<Map<String, dynamic>> _routes = const [];
  bool _loading = true;
  bool _failed = false;
  bool _reloadPending = false;
  bool _requestInFlight = false;
  Timer? _refreshTimer;
  RealtimeChannel? _realtime;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    final client = Supabase.instance.client;
    if (client.auth.currentUser != null) {
      _realtime =
          client
              .channel('explore-routes:${identityHashCode(this)}')
              .onPostgresChanges(
                schema: 'public',
                table: 'rides',
                event: PostgresChangeEvent.all,
                callback: (_) {
                  _refreshTimer?.cancel();
                  _refreshTimer = Timer(const Duration(milliseconds: 350), () {
                    if (mounted) unawaited(_refresh());
                  });
                },
              )
              .subscribe();
    }
  }

  Future<void> _refresh() async {
    if (_requestInFlight) {
      _reloadPending = true;
      return;
    }
    _requestInFlight = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final data = await _socialService.fetchActivityFeed(limit: 50);
      if (!mounted) return;
      setState(() {
        _city =
            (preferences.getString('userHomeCity') ?? '')
                .split(',')
                .first
                .trim();
        _routes = data.where((ride) => ride['show_route'] == true).toList();
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _requestInFlight = false;
      if (mounted) {
        setState(() => _loading = false);
        if (_reloadPending) {
          _reloadPending = false;
          unawaited(_refresh());
        }
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _refreshTimer?.cancel();
    final channel = _realtime;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matching = _routes.where((ride) {
      return ['title', 'end_location'].any(
        (field) =>
            (ride[field] ?? '').toString().toLowerCase().contains(_query),
      );
    });
    final nearby =
        matching
            .where(
              (ride) =>
                  _city.isNotEmpty &&
                  (ride['end_location'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(_city.toLowerCase()),
            )
            .toList();
    final routes =
        (_query.isEmpty && nearby.isNotEmpty ? nearby : matching)
            .take(10)
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: const AppMainBottomNav(currentTab: AppMainTab.maps),
      body: SafeArea(
        child: Column(
          children: [
            StitchShellHeader(
              title: 'Explore',
              showBrand: false,
              actionIcon: Icons.map_outlined,
              actionLabel: 'Open full map',
              onAction: () => pushAppRoute(context, const MapScreen()),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onChanged:
                          (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                      decoration: InputDecoration(
                        hintText: 'Search passes, scenic roads, or stops',
                        prefixIcon: const Icon(Icons.search_rounded),
                        fillColor: AppColors.surfaceAlt,
                        suffixIcon:
                            _query.isEmpty
                                ? null
                                : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.explore_outlined,
                            label: 'Explore solo',
                            color: AppColors.primary,
                            onTap:
                                () => pushAppRoute(
                                  context,
                                  const ExploreSoloScreen(),
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.local_gas_station_outlined,
                            label: 'Essentials',
                            color: AppColors.success,
                            onTap:
                                () => pushAppRoute(
                                  context,
                                  const NearbyEssentialsScreen(
                                    type: EssentialType.fuel,
                                  ),
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _query.isNotEmpty
                          ? 'Search results'
                          : nearby.isNotEmpty
                          ? 'Popular routes nearby'
                          : 'Shared routes',
                      style: AppTypography.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: RideLoadingIndicator(
                          label: 'Finding shared routes',
                        ),
                      )
                    else if (_failed)
                      PremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Could not refresh shared routes',
                              style: AppTypography.titleMedium,
                            ),
                            TextButton(
                              onPressed: _refresh,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      )
                    else if (routes.isEmpty)
                      PremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _query.isEmpty
                                  ? 'Find your next route'
                                  : 'Try a different place',
                              style: AppTypography.titleMedium,
                            ),
                            TextButton(
                              onPressed:
                                  () => pushAppRoute(
                                    context,
                                    ExploreSoloScreen(
                                      initialDestination:
                                          _searchController.text.trim(),
                                    ),
                                  ),
                              child: const Text('Plan a solo route'),
                            ),
                          ],
                        ),
                      ),
                    for (final route in routes) ...[
                      _SharedRouteCard(activity: route),
                      const SizedBox(height: 12),
                    ],
                    _DestinationRow(
                      icon: Icons.groups_outlined,
                      title: 'Nearby group rides',
                      subtitle: 'Find a group ride and request to join.',
                      onTap:
                          () =>
                              pushAppRoute(context, const NearbyRidesScreen()),
                    ),
                    _DestinationRow(
                      icon: Icons.dynamic_feed_outlined,
                      title: 'Activity feed',
                      subtitle: 'View activities shared by riders.',
                      onTap:
                          () =>
                              pushAppRoute(context, const ActivityFeedScreen()),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharedRouteCard extends StatelessWidget {
  const _SharedRouteCard({required this.activity});

  final Map<String, dynamic> activity;

  @override
  Widget build(BuildContext context) {
    final destination = (activity['end_location'] ?? '').toString().trim();
    final distance = (activity['distance_km'] as num?)?.toDouble();
    final seconds = (activity['duration_seconds'] as num?)?.toInt();
    final rider = (activity['rider_name'] ?? '').toString();
    return PremiumCard(
      onTap:
          () => pushAppRoute(context, ActivityDetailScreen(activity: activity)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (activity['title'] ?? 'Ride').toString(),
                  style: AppTypography.titleLarge,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
          if (destination.isNotEmpty || rider.isNotEmpty)
            Text(
              [destination, rider].where((part) => part.isNotEmpty).join(' · '),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          if (distance != null || seconds != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                if (distance != null)
                  _metric('Distance', '${distance.toStringAsFixed(1)} km'),
                if (seconds != null)
                  _metric(
                    'Ride time',
                    RideAnalyticsEngine.durationText(seconds),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(String name, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTypography.titleMedium.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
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
