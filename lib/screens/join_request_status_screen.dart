import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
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

  Future<void> _withdraw(BuildContext context) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final profile =
        await client
            .from('profiles')
            .select('id')
            .eq('auth_user_id', user.id)
            .maybeSingle();
    final profileId = (profile?['id'] ?? '').toString();
    if (profileId.isEmpty) return;
    try {
      await client
          .from('ride_members')
          .delete()
          .eq('ride_id', rideId)
          .eq('member_id', profileId);
      if (context.mounted) Navigator.pop(context, true);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request could not be withdrawn.')),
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
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.how_to_reg_outlined, color: color),
                    title: Text(
                      label,
                      style: AppTypography.headlineSmall.copyWith(color: color),
                    ),
                    subtitle: const Text(
                      'This status updates from the live ride membership record.',
                    ),
                  ),
                ),
                if (status == 'pending' || status == 'requested') ...[
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Withdraw request',
                    icon: Icons.close_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: () => _withdraw(context),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}
