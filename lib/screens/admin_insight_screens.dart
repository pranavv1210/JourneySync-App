import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/app_button.dart';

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
  late Future<Map<String, dynamic>> _future = _load();
  List<Map<String, dynamic>> _reports = const [];

  Future<Map<String, dynamic>> _load() async {
    final metrics = await _service.fetchAdminMetrics();
    if (widget.kind == AdminInsightKind.moderation) {
      _reports = await _service.fetchModerationReports();
    }
    return metrics;
  }

  void _retry() => setState(() => _future = _load());

  Future<void> _moderate(Map<String, dynamic> report, String status) async {
    final id = (report['id'] ?? '').toString();
    if (id.isEmpty) return;
    try {
      await _service.moderateReport(id, status);
      if (!mounted) return;
      setState(() {
        _reports = _reports.where((row) => row['id'] != id).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'unlisted' ? 'Ride unlisted.' : 'Report dismissed.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Moderation action could not be saved.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JourneyHeader(
            title: widget.kind.title,
            subtitle: 'Owner-only · verified live data',
            leading: const JourneyBackButton(),
            trailing: IconButton(
              tooltip: 'Refresh data',
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
            ),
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
              if (widget.kind == AdminInsightKind.moderation) {
                return _buildModeration();
              }
              final rows = _metricsFor(widget.kind, snapshot.data ?? const {});
              if (rows.isEmpty) {
                return AppEmptyState(
                  title:
                      widget.kind == AdminInsightKind.health
                          ? 'Health probe unavailable'
                          : 'No analytics data yet',
                  message:
                      'Refresh after the backend has produced verified records.',
                  icon: widget.kind.icon,
                  actionLabel: 'Refresh',
                  onAction: _retry,
                );
              }
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: textScale > 1.35 ? 1 : 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 112 * textScale,
                ),
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final entry = rows[index];
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(widget.kind.icon, color: AppColors.primaryLight),
                        Text(
                          entry.$2,
                          style: AppTypography.telemetry.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          entry.$1,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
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
    String value(String key) =>
        data[key] is num
            ? NumberFormat.decimalPattern().format(data[key])
            : '—';
    final measuredAt = DateTime.tryParse(
      data['generated_at']?.toString() ?? '',
    );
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
      AdminInsightKind.health => [
        ('Backend API', 'Reachable'),
        ('Database', 'Responding'),
        (
          'Metrics generated',
          measuredAt == null
              ? '—'
              : DateFormat.MMMd().add_Hm().format(measuredAt.toLocal()),
        ),
      ],
      AdminInsightKind.moderation => const [],
    };
  }

  Widget _buildModeration() {
    if (_reports.isEmpty) {
      return AppEmptyState(
        title: 'Moderation queue is clear',
        message:
            'New rider and public-ride reports will appear here within seconds.',
        icon: Icons.verified_user_outlined,
        actionLabel: 'Refresh queue',
        onAction: _retry,
      );
    }
    return Column(
      children:
          _reports.map((report) {
            final rideId = (report['ride_id'] ?? '').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Needs review',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (report['reason'] ?? 'Safety report').toString(),
                    style: AppTypography.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Dismiss',
                          size: AppButtonSize.small,
                          variant: AppButtonVariant.outline,
                          onPressed: () => _moderate(report, 'dismissed'),
                        ),
                      ),
                      if (rideId.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppButton(
                            label: 'Unlist ride',
                            size: AppButtonSize.small,
                            onPressed: () => _moderate(report, 'unlisted'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
    );
  }
}
