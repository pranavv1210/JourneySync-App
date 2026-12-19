import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride_record.dart';
import '../services/app_navigation.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/app_error_state.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/ride_map_thumbnail.dart';
import 'activity_detail_screen.dart';
import 'create_ride_screen.dart';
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
  final List<RealtimeChannel> _channels = <RealtimeChannel>[];
  Timer? _reloadDebounce;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    for (final table in const [
      'rides',
      'ride_summaries',
      'activity_reactions',
      'activity_comments',
    ]) {
      final channel = Supabase.instance.client.channel('activity-feed:$table');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) => _scheduleReload(),
          )
          .subscribe();
      _channels.add(channel);
    }
  }

  void _scheduleReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) unawaited(_reload());
    });
  }

  @override
  void dispose() {
    _reloadDebounce?.cancel();
    for (final channel in _channels) {
      unawaited(channel.unsubscribe());
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final next = _service.fetchActivityFeed();
    setState(() {
      _future = next;
      _revision++;
    });
    await next;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    bottomNavigationBar: const AppMainBottomNav(currentTab: AppMainTab.home),
    body: SafeArea(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Activity feed', style: AppTypography.titleLarge),
                ),
                const _StatusPill(label: 'Preview'),
              ],
            ),
          ),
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
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: AppErrorState(
                      message:
                          'Shared rides could not be refreshed. Your saved ride data remains available.',
                      onRetry: _reload,
                    ),
                  );
                }
                final activities = snapshot.data ?? const [];
                if (activities.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: AppEmptyState(
                      icon: Icons.route_outlined,
                      title: 'Share your first journey',
                      message:
                          'Record a ride and publish it when you are ready. Private rides stay private.',
                      actionLabel: 'Start your first ride',
                      onAction:
                          () => pushAppRoute(context, const CreateRideScreen()),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
                    itemCount: activities.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder:
                        (context, index) => _ActivityCard(
                          key: ValueKey(
                            '${activities[index]['ride_id']}:$_revision',
                          ),
                          activity: activities[index],
                          service: _service,
                        ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _ActivityCard extends StatefulWidget {
  const _ActivityCard({
    super.key,
    required this.activity,
    required this.service,
  });
  final Map<String, dynamic> activity;
  final SocialService service;

  @override
  State<_ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends State<_ActivityCard> {
  int reactions = 0;
  int comments = 0;
  bool reacted = false;
  bool busy = false;

  String get rideId => (widget.activity['ride_id'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _loadSocial();
  }

  Future<void> _loadSocial() async {
    try {
      final social = await widget.service.fetchActivitySocial(rideId);
      if (!mounted) return;
      setState(() {
        reactions = social.reactions;
        comments = social.comments;
        reacted = social.reacted;
      });
    } catch (_) {}
  }

  Future<void> _toggleReaction() async {
    if (busy) return;
    final old = reacted;
    setState(() {
      busy = true;
      reacted = !old;
      reactions += old ? -1 : 1;
    });
    try {
      final next = await widget.service.toggleActivityReaction(rideId);
      if (mounted) setState(() => reacted = next);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        reacted = old;
        reactions += old ? 1 : -1;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reaction could not be synced. Check your connection.'),
        ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  RideRecord get ride => RideRecord(
    id: rideId,
    creatorId: (widget.activity['rider_id'] ?? '').toString(),
    title: (widget.activity['title'] ?? 'Ride').toString(),
    startLocation: '',
    endLocation: (widget.activity['end_location'] ?? '').toString(),
    createdAt: DateTime.tryParse(
      (widget.activity['completed_at'] ?? '').toString(),
    ),
    status: 'completed',
  );

  Future<void> _share() async {
    final distance = (widget.activity['distance_km'] as num?)?.toDouble();
    await SharePlus.instance.share(
      ShareParams(
        text:
            '${ride.title}${distance == null ? '' : ' · ${distance.toStringAsFixed(1)} km'}\nShared from JourneySync',
        subject: ride.title,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final completed = ride.createdAt;
    final riderName = (widget.activity['rider_name'] ?? 'Rider').toString();
    final distance = (widget.activity['distance_km'] as num?)?.toDouble();
    final seconds = (widget.activity['duration_seconds'] as num?)?.toInt();
    final elevation = (widget.activity['elevation_m'] as num?)?.round();
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap:
            () => pushAppRoute(
              context,
              ActivityDetailScreen(activity: widget.activity),
            ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.divider),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap:
                        () => pushAppRoute(
                          context,
                          RiderPublicProfileScreen(
                            riderId: ride.creatorId,
                            riderName: riderName,
                          ),
                        ),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.primaryDark,
                      child: Text(
                        riderName.trim().isEmpty
                            ? 'R'
                            : riderName.trim()[0].toUpperCase(),
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(riderName, style: AppTypography.titleMedium),
                        Text(
                          completed == null
                              ? 'Completed ride'
                              : DateFormat(
                                'd MMM · h:mm a',
                              ).format(completed.toLocal()),
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.two_wheeler_rounded,
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(ride.title, style: AppTypography.titleLarge),
              const SizedBox(height: 12),
              if (widget.activity['show_route'] == true)
                SizedBox(
                  width: double.infinity,
                  height: 132,
                  child: RideMapThumbnail(ride: ride, size: 132, radius: 12),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Metric(
                    label: 'Distance',
                    value:
                        distance == null
                            ? '—'
                            : '${distance.toStringAsFixed(1)} km',
                  ),
                  _Metric(label: 'Duration', value: _duration(seconds)),
                  _Metric(
                    label: 'Elevation',
                    value: elevation == null ? '—' : '+$elevation m',
                  ),
                ],
              ),
              const Divider(height: 25),
              Row(
                children: [
                  _Action(
                    icon: reacted ? Icons.thumb_up : Icons.thumb_up_outlined,
                    label: '$reactions',
                    active: reacted,
                    onTap: _toggleReaction,
                  ),
                  const SizedBox(width: 16),
                  _Action(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: '$comments',
                    onTap: () async {
                      await pushAppRoute(
                        context,
                        ActivityDetailScreen(
                          activity: widget.activity,
                          openComments: true,
                        ),
                      );
                      await _loadSocial();
                    },
                  ),
                  const Spacer(),
                  _Action(
                    icon: Icons.share_outlined,
                    label: 'Share',
                    onTap: _share,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _duration(int? seconds) {
    if (seconds == null) return '—';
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
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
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

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 19,
            color: active ? AppColors.primaryLight : AppColors.textSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.labelMedium.copyWith(
              color: active ? AppColors.primaryLight : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      border: Border.all(color: AppColors.divider),
    ),
    child: Text(
      label,
      style: AppTypography.labelSmall.copyWith(color: AppColors.textSecondary),
    ),
  );
}
