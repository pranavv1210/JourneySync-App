import 'package:flutter/material.dart';

import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';

enum AdminInsightKind {
  users('User analytics', Icons.groups_outlined),
  rides('Ride analytics', Icons.route_outlined),
  operations('Live operations', Icons.radar_outlined),
  engagement('Engagement analytics', Icons.insights_outlined),
  moderation('Reports & moderation', Icons.gavel_outlined),
  health('System health', Icons.monitor_heart_outlined);

  const AdminInsightKind(this.title, this.icon);
  final String title;
  final IconData icon;
}

class UserAnalyticsScreen extends AdminInsightScreen {
  const UserAnalyticsScreen({super.key}) : super(kind: AdminInsightKind.users);
}

class RideAnalyticsScreen extends AdminInsightScreen {
  const RideAnalyticsScreen({super.key}) : super(kind: AdminInsightKind.rides);
}

class LiveOperationsScreen extends AdminInsightScreen {
  const LiveOperationsScreen({super.key})
    : super(kind: AdminInsightKind.operations);
}

class EngagementAnalyticsScreen extends AdminInsightScreen {
  const EngagementAnalyticsScreen({super.key})
    : super(kind: AdminInsightKind.engagement);
}

class ReportsModerationScreen extends AdminInsightScreen {
  const ReportsModerationScreen({super.key})
    : super(kind: AdminInsightKind.moderation);
}

class SystemHealthScreen extends AdminInsightScreen {
  const SystemHealthScreen({super.key}) : super(kind: AdminInsightKind.health);
}

class AdminInsightScreen extends StatefulWidget {
  const AdminInsightScreen({super.key, required this.kind});
  final AdminInsightKind kind;

  @override
  State<AdminInsightScreen> createState() => _AdminInsightScreenState();
}

class _AdminInsightScreenState extends State<AdminInsightScreen> {
  final SocialService _service = SocialService();
  late Future<Map<String, dynamic>> _future = _service.fetchAdminMetrics();

  void _retry() => setState(() => _future = _service.fetchAdminMetrics());

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JourneyHeader(
            title: widget.kind.title,
            subtitle: 'Owner-only live data',
          ),
          const SizedBox(height: 24),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const RideLoadingIndicator(
                  label: 'Loading verified metrics...',
                );
              }
              if (snapshot.hasError) {
                return AppErrorState(
                  message:
                      'Owner authorization or analytics data is unavailable.',
                  onRetry: _retry,
                );
              }
              final rows = _metricsFor(widget.kind, snapshot.data ?? const {});
              if (rows.isEmpty) {
                return const AppEmptyState(
                  title: 'No analytics data available yet',
                  message:
                      'This view will populate from verified backend records.',
                  icon: Icons.query_stats_outlined,
                );
              }
              return Column(
                children:
                    rows
                        .map(
                          (entry) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(entry.$1),
                            trailing: Text(
                              entry.$2,
                              style: AppTypography.telemetry.copyWith(
                                color: AppColors.primaryLight,
                              ),
                            ),
                          ),
                        )
                        .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  List<(String, String)> _metricsFor(
    AdminInsightKind kind,
    Map<String, dynamic> data,
  ) {
    String value(String key) => (data[key] ?? 0).toString();
    return switch (kind) {
      AdminInsightKind.users => [
        ('Total registered riders', value('total_users')),
        ('New registrations · 7 days', value('new_users_7d')),
      ],
      AdminInsightKind.rides => [
        ('All rides', value('total_rides')),
        ('Completed rides', value('completed_rides')),
      ],
      AdminInsightKind.operations => [
        ('Active group rides', value('active_group_rides')),
        ('SOS incidents · 7 days', value('sos_incidents_7d')),
      ],
      AdminInsightKind.engagement => [
        ('Notifications · 7 days', value('notifications_7d')),
        ('Completed rides', value('completed_rides')),
      ],
      AdminInsightKind.moderation || AdminInsightKind.health => const [],
    };
  }
}
