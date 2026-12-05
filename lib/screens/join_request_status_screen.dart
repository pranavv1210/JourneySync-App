import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/app_error_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';

class JoinRequestStatusScreen extends StatelessWidget {
  const JoinRequestStatusScreen({super.key, required this.rideId});
  final String rideId;

  Future<Map<String, dynamic>?> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Authentication required.');
    final profile =
        await client
            .from('profiles')
            .select('id')
            .eq('auth_user_id', user.id)
            .maybeSingle();
    if (profile == null) return null;
    return client
        .from('ride_members')
        .select('status,created_at,updated_at')
        .eq('ride_id', rideId)
        .eq('member_id', profile['id'])
        .maybeSingle();
  }

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const JourneyHeader(
          title: 'Join request',
          subtitle: 'Backend-confirmed status',
        ),
        const SizedBox(height: 24),
        FutureBuilder<Map<String, dynamic>?>(
          future: _load(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const RideLoadingIndicator(label: 'Checking request...');
            }
            if (snapshot.hasError) {
              return const AppErrorState(
                message: 'The join request could not be checked.',
              );
            }
            final status =
                (snapshot.data?['status'] ?? '').toString().toLowerCase();
            final label = switch (status) {
              'approved' || 'joined' => 'Approved',
              'declined' || 'rejected' => 'Declined',
              'pending' || 'requested' => 'Pending host approval',
              _ => 'No active join request',
            };
            final color = switch (status) {
              'approved' || 'joined' => AppColors.success,
              'declined' || 'rejected' => AppColors.error,
              _ => AppColors.warning,
            };
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.how_to_reg_outlined, color: color),
              title: Text(
                label,
                style: AppTypography.headlineSmall.copyWith(color: color),
              ),
              subtitle: const Text(
                'This value is read from the ride membership record.',
              ),
            );
          },
        ),
      ],
    ),
  );
}
