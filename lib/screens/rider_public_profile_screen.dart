import 'package:flutter/material.dart';

import '../services/app_navigation.dart';
import '../services/social_service.dart';
import '../services/ride_analytics_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/journey_screen.dart';
import '../widgets/stitch_shell_components.dart';
import 'activity_detail_screen.dart';
import 'plan_together_screen.dart';

class RiderPublicProfileScreen extends StatefulWidget {
  const RiderPublicProfileScreen({
    super.key,
    required this.riderId,
    required this.riderName,
  });
  final String riderId;
  final String riderName;

  @override
  State<RiderPublicProfileScreen> createState() =>
      _RiderPublicProfileScreenState();
}

class _RiderPublicProfileScreenState extends State<RiderPublicProfileScreen> {
  final SocialService _service = SocialService();
  late Future<Map<String, dynamic>?> _profile = _service.fetchPublicRider(
    widget.riderId,
  );
  bool following = false;
  bool followBusy = false;

  @override
  void initState() {
    super.initState();
    _service
        .isFollowing(widget.riderId)
        .then((value) {
          if (mounted) setState(() => following = value);
        })
        .catchError((_) {});
  }

  Future<void> _toggleFollow() async {
    if (followBusy) return;
    setState(() => followBusy = true);
    try {
      final next = await _service.toggleFollow(widget.riderId);
      if (mounted) setState(() => following = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Follow could not be synced.')),
        );
      }
    } finally {
      if (mounted) setState(() => followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final name = (data?['name'] ?? widget.riderName).toString();
        final initials =
            name.trim().isEmpty
                ? 'R'
                : name
                    .trim()
                    .split(RegExp(r'\s+'))
                    .take(2)
                    .map((part) => part.characters.first.toUpperCase())
                    .join();
        final avatar = Uri.tryParse((data?['avatar_url'] ?? '').toString());
        final rides =
            (data?['rides'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JourneyHeader(
              title: 'Rider profile',
              centerTitle: true,
              leading: const JourneyBackButton(),
              trailing: IconButton(
                tooltip: 'More rider options',
                onPressed: _reportRider,
                icon: const Icon(Icons.more_horiz_rounded),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(1),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: CircleAvatar(
                    radius: 31,
                    backgroundColor: AppColors.primaryDark,
                    foregroundImage:
                        avatar?.scheme == 'https' && avatar!.hasAuthority
                            ? NetworkImage(avatar.toString())
                            : null,
                    onForegroundImageError:
                        avatar?.scheme == 'https' && avatar!.hasAuthority
                            ? (_, __) {}
                            : null,
                    child: Text(
                      initials,
                      style: AppTypography.headlineMedium.copyWith(
                        color: AppColors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(name, style: AppTypography.headlineMedium),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: following ? 'Following' : 'Follow',
                    icon:
                        following
                            ? Icons.check_rounded
                            : Icons.person_add_alt_1_rounded,
                    loading: followBusy,
                    onPressed:
                        followBusy || data == null ? null : _toggleFollow,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    label: 'Invite to ride',
                    icon: Icons.group_add_outlined,
                    variant: AppButtonVariant.outline,
                    onPressed:
                        () => pushAppRoute(
                          context,
                          PlanTogetherScreen(inviteeName: name),
                        ),
                  ),
                ),
              ],
            ),
            if (rides.isNotEmpty) ...[
              const SizedBox(height: 16),
              StitchMetricStrip(
                metrics: [
                  (label: 'Shared rides', value: '${rides.length}'),
                  (
                    label: 'Shared distance',
                    value:
                        '${rides.fold<double>(0, (sum, ride) => sum + ((ride['distance_km'] as num?)?.toDouble() ?? 0)).toStringAsFixed(1)} km',
                  ),
                ],
              ),
            ],
            const SizedBox(height: 28),
            Text('Recent public rides', style: AppTypography.titleLarge),
            const SizedBox(height: 12),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (snapshot.hasError)
              OutlinedButton(
                onPressed:
                    () => setState(
                      () =>
                          _profile = _service.fetchPublicRider(widget.riderId),
                    ),
                child: const Text('Retry loading profile'),
              )
            else if (rides.isEmpty)
              const AppEmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'No public rides yet',
                message:
                    'Private profile details and private rides are never shown here.',
              )
            else
              ...rides
                  .take(5)
                  .map(
                    (ride) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text((ride['title'] ?? 'Ride').toString()),
                        subtitle: Text(
                          [
                            if (ride['distance_km'] case final num distance)
                              '${distance.toStringAsFixed(1)} km',
                            if (ride['duration_seconds']
                                case final num duration)
                              RideAnalyticsEngine.durationText(
                                duration.toInt(),
                              ),
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap:
                            () => pushAppRoute(
                              context,
                              ActivityDetailScreen(activity: ride),
                            ),
                      ),
                    ),
                  ),
          ],
        );
      },
    ),
  );

  Future<void> _reportRider() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Report a safety concern'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'What happened?',
                hintText: 'Describe the safety or community concern.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(dialogContext, controller.text.trim()),
                child: const Text('Send report'),
              ),
            ],
          ),
    );
    controller.dispose();
    if (reason == null || reason.length < 3) return;
    try {
      await _service.reportRider(widget.riderId, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report sent for owner review.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report could not be sent.')),
        );
      }
    }
  }
}
