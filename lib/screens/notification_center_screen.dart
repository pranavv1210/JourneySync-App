import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../coordinators/notification_coordinator.dart';
import '../models/app_notification.dart';
import '../services/notification_navigation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/app_toast.dart';

/// Notification center for persistent in-app ride alerts.
///
/// Features:
/// - Unread badge counter
/// - Notification cards with icons, timestamps, categories
/// - Read/unread state
/// - Clear all / Mark all read
/// - Category-based visual styling
class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final NotificationCoordinator _coordinator = NotificationCoordinator.instance;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final profileId = (prefs.getString('userId') ?? '').trim();
    if (profileId.isNotEmpty) {
      await _coordinator.start(profileId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _coordinator,
          builder: (context, _) {
            if (_coordinator.loading && _coordinator.notifications.isEmpty) {
              return const Center(
                child: RideLoadingIndicator(label: 'Syncing alerts'),
              );
            }
            if (_coordinator.notifications.isEmpty) {
              return _buildEmptyState();
            }
            return RefreshIndicator(
              onRefresh: _coordinator.refresh,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                itemCount: _coordinator.notifications.length + 2,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return JourneyHeader(
                      surface: true,
                      leading: const JourneyBackButton(),
                      eyebrow: 'Ride updates',
                      title: 'Notifications',
                      subtitle:
                          'Ride invites, Get Help alerts, route changes, and weather updates.',
                      trailing: _NotificationMenu(coordinator: _coordinator),
                    );
                  }
                  if (index == 1) {
                    return _NotificationSummary(
                      unreadCount: _coordinator.unreadCount,
                      totalCount: _coordinator.notifications.length,
                    );
                  }
                  final item = _coordinator.notifications[index - 2];
                  return _NotificationCard(notification: item);
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: JourneyHeader(
            surface: true,
            leading: JourneyBackButton(),
            eyebrow: 'Ride updates',
            title: 'Notifications',
            subtitle:
                'Get Help alerts, ride changes, invites, and route updates.',
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.6),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      size: 48,
                      color: AppColors.forest.withValues(alpha: 0.4),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'All clear',
                    style: AppTypography.headlineSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.forest,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your ride signal feed is quiet. Get Help alerts, crew joins, route changes, and weekend ride nudges will land here.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Refresh',
                    expand: false,
                    size: AppButtonSize.small,
                    onPressed: _coordinator.refresh,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationMenu extends StatelessWidget {
  const _NotificationMenu({required this.coordinator});

  final NotificationCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    if (coordinator.notifications.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_horiz_rounded, color: AppColors.forest),
      onSelected: (value) {
        if (value == 'read') coordinator.markAllRead();
        if (value == 'clear') coordinator.clearAll();
      },
      itemBuilder:
          (context) => const [
            PopupMenuItem(value: 'read', child: Text('Mark all read')),
            PopupMenuItem(value: 'clear', child: Text('Clear all')),
          ],
    );
  }
}

class _NotificationSummary extends StatelessWidget {
  const _NotificationSummary({
    required this.unreadCount,
    required this.totalCount,
  });

  final int unreadCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.forest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ride signal center',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.forest,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$unreadCount unread of $totalCount total',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          AppButton(
            label: 'Read',
            size: AppButtonSize.small,
            expand: false,
            variant: AppButtonVariant.glass,
            onPressed: NotificationCoordinator.instance.markAllRead,
          ),
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final spec = _NotificationSpec.fromCategory(notification.category);
    final isUnread = !notification.read;

    return GestureDetector(
      onTap: () async {
        if (isUnread) {
          await NotificationCoordinator.instance.markRead(notification.id);
        }
        final rideId = notification.rideId;
        if (rideId == null) return;
        await NotificationNavigationService.open({
          ...notification.data,
          'ride_id': rideId,
          'category': notificationCategoryToString(notification.category),
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color:
              isUnread
                  ? AppColors.surface
                  : AppColors.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color:
                isUnread
                    ? spec.color.withValues(alpha: 0.15)
                    : AppColors.divider,
            width: 1.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: spec.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: spec.color.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Icon(spec.icon, color: spec.color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.forest,
                          ),
                        ),
                      ),
                      if (isUnread)
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: spec.color,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: spec.color.withValues(alpha: 0.4),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    notification.body,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (notification.category ==
                          AppNotificationCategory.invitation &&
                      notification.rideId != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _respondToInvite(context, false),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _respondToInvite(context, true),
                            child: const Text('Accept'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Text(
                        _relativeTime(notification.createdAt),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      // Category label
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: spec.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _categoryLabel(notification.category),
                          style: TextStyle(
                            color: spec.color,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _respondToInvite(BuildContext context, bool accept) async {
    final rideId = notification.rideId;
    if (rideId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final profileId = (prefs.getString('userId') ?? '').trim();
      if (profileId.isEmpty) throw StateError('Profile unavailable');
      final client = Supabase.instance.client;
      final existing =
          await client
              .from('ride_members')
              .select('id')
              .eq('ride_id', rideId)
              .eq('member_id', profileId)
              .maybeSingle();
      if (accept) {
        if (existing == null) {
          await client.from('ride_members').insert({
            'ride_id': rideId,
            'member_id': profileId,
            'status': 'approved',
          });
        } else {
          await client
              .from('ride_members')
              .update({'status': 'approved'})
              .eq('id', existing['id']);
        }
      } else if (existing != null) {
        await client.from('ride_members').delete().eq('id', existing['id']);
      }
      await NotificationCoordinator.instance.markRead(notification.id);
      if (!context.mounted) return;
      showAppToast(
        context,
        accept ? 'Ride invitation accepted.' : 'Ride invitation declined.',
        type: accept ? AppToastType.success : AppToastType.info,
      );
      if (accept) {
        await NotificationNavigationService.open({
          ...notification.data,
          'ride_id': rideId,
          'category': 'invitation',
        });
      }
    } catch (_) {
      if (!context.mounted) return;
      showAppToast(
        context,
        'Could not update this invitation.',
        type: AppToastType.error,
      );
    }
  }

  String _relativeTime(DateTime value) {
    final difference = DateTime.now().difference(value);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }

  String _categoryLabel(AppNotificationCategory category) {
    return switch (category) {
      AppNotificationCategory.sos => 'Get Help',
      AppNotificationCategory.rideStarted => 'Started',
      AppNotificationCategory.rideEnded => 'Ended',
      AppNotificationCategory.routeChanged => 'Route',
      AppNotificationCategory.memberJoined => 'Joined',
      AppNotificationCategory.memberLeft => 'Left',
      AppNotificationCategory.invitation => 'Invite',
      AppNotificationCategory.nearbyRide => 'Nearby',
      AppNotificationCategory.weather => 'Weather',
      AppNotificationCategory.system => 'System',
    };
  }
}

class _NotificationSpec {
  const _NotificationSpec({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  factory _NotificationSpec.fromCategory(AppNotificationCategory category) {
    return switch (category) {
      AppNotificationCategory.sos => const _NotificationSpec(
        icon: Icons.warning_amber_rounded,
        color: Color(0xFFE11D48),
      ),
      AppNotificationCategory.rideStarted => const _NotificationSpec(
        icon: Icons.play_circle_rounded,
        color: Color(0xFF16A34A),
      ),
      AppNotificationCategory.rideEnded => const _NotificationSpec(
        icon: Icons.flag_rounded,
        color: Color(0xFF6B7280),
      ),
      AppNotificationCategory.routeChanged => const _NotificationSpec(
        icon: Icons.route_rounded,
        color: Color(0xFF2563EB),
      ),
      AppNotificationCategory.memberJoined ||
      AppNotificationCategory.memberLeft => const _NotificationSpec(
        icon: Icons.groups_rounded,
        color: Color(0xFF16A34A),
      ),
      AppNotificationCategory.invitation => const _NotificationSpec(
        icon: Icons.mail_rounded,
        color: Color(0xFF8B5CF6),
      ),
      AppNotificationCategory.nearbyRide => const _NotificationSpec(
        icon: Icons.radar_rounded,
        color: Color(0xFFFF6A00),
      ),
      AppNotificationCategory.weather => const _NotificationSpec(
        icon: Icons.thunderstorm_rounded,
        color: Color(0xFF0EA5E9),
      ),
      AppNotificationCategory.system => const _NotificationSpec(
        icon: Icons.settings_rounded,
        color: Color(0xFF111111),
      ),
    };
  }
}
