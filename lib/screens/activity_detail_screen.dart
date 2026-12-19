import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/ride_record.dart';
import '../services/social_service.dart';
import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/ride_map_thumbnail.dart';
import '../widgets/journey_screen.dart';
import 'privacy_activity_visibility_screen.dart';

class ActivityDetailScreen extends StatefulWidget {
  const ActivityDetailScreen({
    super.key,
    required this.activity,
    this.openComments = false,
  });

  final Map<String, dynamic> activity;
  final bool openComments;

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  final SocialService _service = SocialService();
  final TextEditingController _commentController = TextEditingController();
  bool _commentsOpened = false;

  Map<String, dynamic> get activity => widget.activity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.openComments && !_commentsOpened) {
      _commentsOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showComments());
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String get _rideId => (activity['ride_id'] ?? '').toString();

  Future<void> _share() => SharePlus.instance.share(
    ShareParams(
      text: '${(activity['title'] ?? 'Ride')}\nShared from JourneySync',
      subject: (activity['title'] ?? 'Ride').toString(),
    ),
  );

  Future<void> _showComments() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder:
          (sheetContext) => _CommentsSheet(
            rideId: _rideId,
            service: _service,
            controller: _commentController,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final distance = (activity['distance_km'] as num?)?.toDouble();
    final seconds = (activity['duration_seconds'] as num?)?.toInt();
    final routeShared = activity['show_route'] == true;
    final rider = (activity['rider_name'] ?? 'Rider').toString();
    final completed =
        DateTime.tryParse(
          (activity['completed_at'] ?? '').toString(),
        )?.toLocal();
    final speed = activity['avg_speed_kmh'] as num?;
    final elevation =
        (activity['elevation_gain_m'] ?? activity['elevation_m']) as num?;
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JourneyHeader(
            title: 'Activity detail',
            leading: const JourneyBackButton(),
            trailing: IconButton(
              tooltip: 'Share activity',
              onPressed: _share,
              icon: const Icon(Icons.ios_share_rounded),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primaryDark,
                child: Text(
                  rider.isEmpty ? 'R' : rider.characters.first.toUpperCase(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (activity['title'] ?? 'Ride').toString(),
                      style: AppTypography.headlineMedium,
                    ),
                    Text(
                      [
                        rider,
                        if (completed != null)
                          DateFormat.yMMMd().format(completed),
                      ].join(' · '),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (routeShared)
            SizedBox(
              width: double.infinity,
              height: 192,
              child: RideMapThumbnail(
                ride: RideRecord(
                  id: _rideId,
                  creatorId: (activity['rider_id'] ?? '').toString(),
                  title: (activity['title'] ?? 'Ride').toString(),
                  startLocation: '',
                  endLocation: (activity['end_location'] ?? '').toString(),
                  createdAt: DateTime.tryParse(
                    (activity['completed_at'] ?? '').toString(),
                  ),
                  status: 'completed',
                ),
                size: 192,
                radius: 16,
              ),
            ),
          const SizedBox(height: 16),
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
                    label: 'Duration',
                    value: seconds == null ? '—' : _duration(seconds),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (speed != null || elevation != null)
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Average speed',
                    value:
                        speed == null
                            ? '—'
                            : '${speed.toStringAsFixed(1)} km/h',
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Elevation gain',
                    value: elevation == null ? '—' : '${elevation.round()} m',
                  ),
                ),
              ],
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
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed:
                  () => pushAppRoute(
                    context,
                    const PrivacyActivityVisibilityScreen(),
                  ),
              child: const Text('Privacy'),
            ),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Comments',
            icon: Icons.chat_bubble_outline_rounded,
            variant: AppButtonVariant.outline,
            onPressed: _showComments,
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

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    required this.rideId,
    required this.service,
    required this.controller,
  });
  final String rideId;
  final SocialService service;
  final TextEditingController controller;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  late Future<List<Map<String, dynamic>>> _future = widget.service
      .fetchActivityComments(widget.rideId);
  bool _sending = false;

  Future<void> _send() async {
    if (_sending || widget.controller.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.service.addActivityComment(
        widget.rideId,
        widget.controller.text,
      );
      widget.controller.clear();
      setState(
        () => _future = widget.service.fetchActivityComments(widget.rideId),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comment could not be synced.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .62,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comments', style: AppTypography.headlineMedium),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final rows = snapshot.data!;
                  if (rows.isEmpty) {
                    return const Center(
                      child: Text('Start the conversation about this ride.'),
                    );
                  }
                  return ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final profile = row['profiles'] as Map<String, dynamic>?;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((profile?['name'] ?? 'Rider').toString()),
                        subtitle: Text((row['body'] ?? '').toString()),
                      );
                    },
                  );
                },
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: widget.controller,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Add a comment',
                      counterText: '',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Post comment',
                  onPressed: _sending ? null : _send,
                  icon:
                      _sending
                          ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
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
