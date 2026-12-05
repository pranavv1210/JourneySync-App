import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';

class SosIncidentStatusScreen extends StatelessWidget {
  const SosIncidentStatusScreen({super.key, required this.incidentId});
  final String incidentId;

  Future<Map<String, dynamic>?> _load() =>
      Supabase.instance.client
          .from('ride_alerts')
          .select('id,type,created_at,message')
          .eq('id', incidentId)
          .maybeSingle();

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
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sos_rounded, color: AppColors.error),
              title: Text(status.toUpperCase(), style: AppTypography.telemetry),
              subtitle: const Text(
                'JourneySync does not imply emergency services were contacted unless a configured delivery channel confirms it.',
              ),
            );
          },
        ),
      ],
    ),
  );
}
