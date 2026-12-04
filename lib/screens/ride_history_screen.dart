import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_navigation.dart';
import '../services/ride_service.dart';
import '../theme/app_theme.dart';
import '../models/ride_record.dart';
import 'ride_lobby_screen.dart';
import 'ride_summary_screen.dart';
import 'ride_mode_screen.dart';
import 'package:intl/intl.dart';
import '../widgets/empty_state_card.dart';
import '../widgets/journey_screen.dart';
import '../widgets/app_button.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/ride_map_thumbnail.dart';
import 'create_ride_screen.dart';

class RideHistoryScreen extends StatefulWidget {
  const RideHistoryScreen({super.key});

  @override
  State<RideHistoryScreen> createState() => _RideHistoryScreenState();
}

class _RideHistoryScreenState extends State<RideHistoryScreen> {
  final RideService _rideService = RideService();
  bool loading = true;
  List<RideRecord> allRides = [];
  String loadError = '';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      loading = true;
      loadError = '';
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('userId') ?? '';
      if (userId.isEmpty) return;
      final rides = await _rideService.fetchRecentRides(userId, limit: 100);
      if (!mounted) return;
      setState(() => allRides = rides);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              loadError =
                  'Could not load ride history. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return "Unknown date";
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(dateTime.year, dateTime.month, dateTime.day);

    if (selected == today) {
      return "Today, ${DateFormat('h:mm a').format(dateTime)}";
    } else if (selected == today.add(const Duration(days: 1))) {
      return "Tomorrow, ${DateFormat('h:mm a').format(dateTime)}";
    } else {
      return DateFormat('MMM d, h:mm a').format(dateTime);
    }
  }

  String _rideStatusLabel(RideRecord ride) {
    if (ride.isCompleted) return 'Completed';
    final st = ride.status.trim().toLowerCase();
    if (st == 'active' || st == 'live') return 'Live';
    if (st == 'cancelled') return 'Cancelled';
    return 'Scheduled';
  }

  ({Color bg, Color fg}) _rideStatusColors(String statusLabel) {
    final normalized = statusLabel.trim().toLowerCase();
    if (normalized == 'live') {
      return (
        bg: const Color(0xFF2FA865).withValues(alpha: 0.14),
        fg: const Color(0xFF2FA865),
      );
    }
    if (normalized == 'scheduled') {
      return (
        bg: const Color(0xFFF5A524).withValues(alpha: 0.16),
        fg: const Color(0xFFD88300),
      );
    }
    if (normalized == 'completed') {
      // Matches the home screen's Recent Journeys badge: muted forest, so a
      // finished ride never reads as a live one.
      return (
        bg: AppColors.forest.withValues(alpha: 0.10),
        fg: AppColors.forest,
      );
    }
    return (
      bg: const Color(0xFFF26C0D).withValues(alpha: 0.12),
      fg: const Color(0xFFF26C0D),
    );
  }

  @override
  Widget build(BuildContext context) {
    const forest = AppColors.forest;

    return Scaffold(
      backgroundColor: AppColors.background,
      body:
          loading
              ? const Center(
                child: RideLoadingIndicator(label: 'Loading ride journal'),
              )
              : loadError.isNotEmpty
              ? SafeArea(
                child: JourneyScreen(
                  scrollable: false,
                  child: Column(
                    children: [
                      const JourneyHeader(
                        surface: true,
                        leading: JourneyBackButton(),
                        title: 'Ride History',
                      ),
                      Expanded(
                        child: EmptyStateCard(
                          title: 'History unavailable',
                          message: loadError,
                          icon: Icons.cloud_off_rounded,
                          foreground: forest,
                          action: AppButton(
                            label: 'Try again',
                            expand: false,
                            size: AppButtonSize.small,
                            onPressed: _loadHistory,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
              : allRides.isEmpty
              ? SafeArea(
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: JourneyHeader(
                        surface: true,
                        leading: JourneyBackButton(),
                        title: 'Ride History',
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const EmptyStateCard(
                                title: 'No journeys yet',
                                message:
                                    'Finished and scheduled rides will appear here.',
                                icon: Icons.history_rounded,
                                foreground: forest,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AppButton(
                                label: 'Create first ride',
                                icon: Icons.add_rounded,
                                expand: false,
                                size: AppButtonSize.medium,
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    buildAppRoute(const CreateRideScreen()),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
              : SafeArea(
                child: ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    24 + MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  itemCount: allRides.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: JourneyHeader(
                          surface: true,
                          leading: JourneyBackButton(),
                          title: 'Ride History',
                        ),
                      );
                    }
                    final ride = allRides[index - 1];
                    final title =
                        ride.title.trim().isNotEmpty ? ride.title : "Ride";
                    final destination =
                        ride.endLocation.trim().isNotEmpty
                            ? ride.endLocation
                            : "Destination";
                    final dateLabel = _formatDate(ride.createdAt);
                    final statusLabel = _rideStatusLabel(ride);
                    final statusColors = _rideStatusColors(statusLabel);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: GlassCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                RideMapThumbnail(
                                  ride: ride,
                                  size: 60,
                                  radius: 14,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: forest,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        "$destination • ${ride.participantCount} riders",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      dateLabel,
                                      style: const TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColors.bg,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: statusColors.fg,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: Colors.black12,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // View details
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: forest,
                                    textStyle: const TextStyle(
                                      fontFamily: AppTypography.fontFamily,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  onPressed: () async {
                                    if (statusLabel == 'Live') {
                                      await Navigator.push(
                                        context,
                                        buildAppRoute(
                                          RideModeScreen(rideId: ride.id),
                                        ),
                                      );
                                    } else if (ride.isCompleted) {
                                      await Navigator.push(
                                        context,
                                        buildAppRoute(
                                          RideSummaryScreen(rideId: ride.id),
                                        ),
                                      );
                                    } else {
                                      await Navigator.push(
                                        context,
                                        buildAppRoute(
                                          RideLobbyScreen(rideId: ride.id),
                                        ),
                                      );
                                    }
                                    unawaited(_loadHistory());
                                  },
                                  icon: const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    statusLabel == 'Live'
                                        ? 'Join Live Ride'
                                        : ride.isCompleted
                                        ? 'View Summary'
                                        : 'Open Lobby',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
    );
  }
}
