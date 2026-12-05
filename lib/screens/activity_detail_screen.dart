import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/journey_screen.dart';

class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key, required this.activity});

  final Map<String, dynamic> activity;

  @override
  Widget build(BuildContext context) {
    final distance = (activity['distance_km'] as num?)?.toDouble();
    final seconds = (activity['duration_seconds'] as num?)?.toInt();
    final routeShared = activity['show_route'] == true;
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JourneyHeader(
            title: (activity['title'] ?? 'Ride').toString(),
            subtitle: (activity['rider_name'] ?? 'Rider').toString(),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'DISTANCE',
                    value:
                        distance == null
                            ? '—'
                            : '${distance.toStringAsFixed(1)} km',
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'DURATION',
                    value: seconds == null ? '—' : _duration(seconds),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              routeShared ? Icons.route_rounded : Icons.visibility_off_outlined,
              color: AppColors.primaryLight,
            ),
            title: Text(routeShared ? 'Route shared' : 'Route kept private'),
            subtitle: Text(
              routeShared
                  ? 'Route geometry will appear when a recorded route is available.'
                  : 'The rider chose not to publish this route.',
            ),
          ),
        ],
      ),
    );
  }

  static String _duration(int seconds) {
    final duration = Duration(seconds: seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        value,
        style: AppTypography.telemetry.copyWith(color: AppColors.textPrimary),
      ),
    ],
  );
}
