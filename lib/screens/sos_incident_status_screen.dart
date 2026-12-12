import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../coordinators/realtime_coordinator.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';

class SosIncidentStatusScreen extends StatelessWidget {
  const SosIncidentStatusScreen({super.key, required this.incidentId});
  final String incidentId;

  Future<Map<String, dynamic>?> _load() =>
      Supabase.instance.client
          .from('ride_alerts')
          .select(
            'id,ride_id,profile_id,user_name,avatar_url,type,created_at,message,latitude,longitude',
          )
          .eq('id', incidentId)
          .maybeSingle();

  Future<void> _callEmergency(BuildContext context) async {
    final opened = await launchUrl(
      Uri(scheme: 'tel', path: '112'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the phone dialer. Call 112 manually.'),
        ),
      );
    }
  }

  Future<void> _resolve(
    BuildContext context,
    Map<String, dynamic> incident,
  ) async {
    try {
      await RealtimeCoordinator.instance.clearSOS(
        rideId: (incident['ride_id'] ?? '').toString(),
        profileId: (incident['profile_id'] ?? '').toString(),
        profileName: (incident['user_name'] ?? 'Rider').toString(),
        avatarUrl: (incident['avatar_url'] ?? '').toString(),
        latitude: (incident['latitude'] as num?)?.toDouble(),
        longitude: (incident['longitude'] as num?)?.toDouble(),
      );
      if (context.mounted) Navigator.pop(context, true);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incident could not be marked resolved.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const JourneyHeader(
          title: 'SOS incident',
          subtitle: 'Delivery and acknowledgement status',
        ),
        const SizedBox(height: 24),
        FutureBuilder<Map<String, dynamic>?>(
          future: _load(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const RideLoadingIndicator(label: 'Checking incident...');
            }
            if (snapshot.hasError) {
              return const AppErrorState(
                message: 'Incident status could not be loaded.',
              );
            }
            final incident = snapshot.data;
            if (incident == null) {
              return const AppErrorState(
                message: 'No authorized incident was found.',
              );
            }
            final eventType =
                (incident['type'] ?? 'sos').toString().toLowerCase();
            final status =
                eventType.contains('acknowledged') ? 'Acknowledged' : 'Created';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: .35),
                    ),
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.sos_rounded,
                      color: AppColors.error,
                    ),
                    title: Text(
                      status.toUpperCase(),
                      style: AppTypography.telemetry,
                    ),
                    subtitle: const Text(
                      'The alert is live with authorized ride members. Emergency services are contacted only when a rider calls them.',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'Call emergency services',
                  icon: Icons.call_rounded,
                  variant: AppButtonVariant.danger,
                  onPressed: () => _callEmergency(context),
                ),
                const SizedBox(height: 8),
                AppButton(
                  label: 'Mark incident resolved',
                  icon: Icons.check_circle_outline_rounded,
                  variant: AppButtonVariant.outline,
                  onPressed: () => _resolve(context, incident),
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
