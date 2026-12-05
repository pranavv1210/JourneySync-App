import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/app_navigation.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/app_error_state.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/journey_screen.dart';
import 'activity_detail_screen.dart';
import 'rider_public_profile_screen.dart';

class ActivityFeedScreen extends StatefulWidget {
  const ActivityFeedScreen({super.key});

  @override
  State<ActivityFeedScreen> createState() => _ActivityFeedScreenState();
}

class _ActivityFeedScreenState extends State<ActivityFeedScreen> {
  final SocialService _service = SocialService();
  late Future<List<Map<String, dynamic>>> _future =
      _service.fetchActivityFeed();

  void _reload() => setState(() => _future = _service.fetchActivityFeed());

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      scrollable: false,
      child: Column(
        children: [
          const JourneyHeader(
            title: 'Activity',
            subtitle: 'Rides shared by the community',
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const RideLoadingIndicator(
                    label: 'Loading shared activities...',
                  );
                }
                if (snapshot.hasError) {
                  return AppErrorState(
                    message:
                        'We could not load shared rides. Check your connection and try again.',
                    onRetry: _reload,
                  );
                }
                final activities =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                if (activities.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.route_outlined,
                    title: 'Nothing here yet',
                    message: 'Your shared activities will appear here.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    itemCount: activities.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final activity = activities[index];
                      final completed = DateTime.tryParse(
                        (activity['completed_at'] ?? '').toString(),
                      );
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        leading: const CircleAvatar(
                          backgroundColor: AppColors.surfaceAlt,
                          foregroundColor: AppColors.primaryLight,
                          child: Icon(Icons.two_wheeler_rounded),
                        ),
                        title: Text(
                          (activity['title'] ?? 'Ride').toString(),
                          style: AppTypography.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          '${activity['rider_name'] ?? 'Rider'}${completed == null ? '' : ' · ${DateFormat.MMMd().format(completed.toLocal())}'}',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onLongPress:
                            () => pushAppRoute(
                              context,
                              RiderPublicProfileScreen(
                                riderId:
                                    (activity['rider_id'] ?? '').toString(),
                                riderName:
                                    (activity['rider_name'] ?? 'Rider')
                                        .toString(),
                              ),
                            ),
                        onTap:
                            () => pushAppRoute(
                              context,
                              ActivityDetailScreen(activity: activity),
                            ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
