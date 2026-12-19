import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../coordinators/active_ride_coordinator.dart';
import '../models/ride_record.dart';
import '../services/app_navigation.dart';
import '../services/ride_analytics_engine.dart';
import '../services/ride_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../widgets/app_button.dart';
import '../widgets/empty_state_card.dart';
import '../widgets/journey_screen.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';
import 'ride_lobby_screen.dart';
import 'ride_mode_screen.dart';
import 'ride_summary_screen.dart';
import 'create_ride_screen.dart';

class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  final RideService _rideService = RideService();
  bool _loading = true;
  List<RideRecord> _rides = const <RideRecord>[];
  double _totalDistanceKm = 0;
  String _loadError = '';
  String _currentUserId = '';
  int _selectedTab = 0;
  final List<RealtimeChannel> _channels = <RealtimeChannel>[];
  Timer? _reloadDebounce;

  @override
  void initState() {
    super.initState();
    _loadRides();
    for (final table in const ['rides', 'ride_members']) {
      final channel = Supabase.instance.client.channel('my-rides:$table');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) {
              _reloadDebounce?.cancel();
              _reloadDebounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) unawaited(_loadRides(showLoading: false));
              });
            },
          )
          .subscribe();
      _channels.add(channel);
    }
  }

  @override
  void dispose() {
    _reloadDebounce?.cancel();
    for (final channel in _channels) {
      unawaited(channel.unsubscribe());
    }
    super.dispose();
  }

  Future<void> _loadRides({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _loadError = '';
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = (prefs.getString('userId') ?? '').trim();
      if (userId.isEmpty) return;
      _currentUserId = userId;
      final rides = await _rideService.fetchRecentRides(userId, limit: 80);
      final historyIds =
          rides
              .where((ride) => ride.isCompleted)
              .map((ride) => ride.id)
              .toSet();
      final stats =
          historyIds.isEmpty
              ? null
              : await RideAnalyticsEngine.aggregateProfileStatsForRideIds(
                historyIds,
              );
      final activeSnapshot = ActiveRideCoordinator.instance.snapshot;
      if (activeSnapshot.hasActiveRide &&
          !rides.any((ride) => ride.id == activeSnapshot.rideId)) {
        await ActiveRideCoordinator.instance.clear();
      }
      if (!mounted) return;
      setState(() {
        _rides = rides;
        _totalDistanceKm = stats?.totalDistanceKm ?? 0;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _loadError =
                  'Could not load rides. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted && showLoading) setState(() => _loading = false);
    }
  }

  List<RideRecord> get _activeRides =>
      _rides.where((ride) => ride.isActive).toList(growable: false);

  List<RideRecord> get _upcomingRides => _rides
      .where(
        (ride) =>
            !ride.isActive &&
            !ride.isCompleted &&
            ride.status.trim().toLowerCase() != 'cancelled',
      )
      .toList(growable: false);

  List<RideRecord> get _history =>
      _rides.where((ride) => ride.isCompleted).toList(growable: false);

  double get _totalDistance => _totalDistanceKm;

  List<RideRecord> get _visibleRides => switch (_selectedTab) {
    1 => _rides
        .where((ride) => ride.creatorId == _currentUserId && !ride.isCompleted)
        .toList(growable: false),
    2 => _history,
    _ => [..._activeRides, ..._upcomingRides],
  };

  Future<void> _openRide(RideRecord ride) async {
    if (ride.isActive) {
      await Navigator.push(
        context,
        buildAppRoute(RideModeScreen(rideId: ride.id)),
      );
    } else if (ride.isCompleted) {
      await Navigator.push(
        context,
        buildAppRoute(RideSummaryScreen(rideId: ride.id)),
      );
    } else {
      await Navigator.push(
        context,
        buildAppRoute(RideLobbyScreen(rideId: ride.id)),
      );
    }
  }

  Future<void> _repeatRide(RideRecord ride) async {
    await Navigator.push(context, buildAppRoute(CreateRideScreen.repeat(ride)));
    await _loadRides();
  }

  Future<void> _openActiveRide(String rideId) async {
    if (rideId.isEmpty) return;
    if (!_rides.any((ride) => ride.id == rideId)) {
      await ActiveRideCoordinator.instance.clear();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This ride is no longer available.')),
      );
      return;
    }
    await Navigator.push(
      context,
      buildAppRoute(RideModeScreen(rideId: rideId)),
    );
    await _loadRides();
  }

  @override
  Widget build(BuildContext context) {
    final activeSnapshot = ActiveRideCoordinator.instance.snapshot;
    return Scaffold(
      backgroundColor: AppColors.background,
      body:
          _loading
              ? const Center(
                child: RideLoadingIndicator(label: 'Loading rides'),
              )
              : _loadError.isNotEmpty
              ? SafeArea(
                child: JourneyScreen(
                  scrollable: false,
                  child: Column(
                    children: [
                      const JourneyHeader(
                        surface: true,
                        leading: JourneyBackButton(),
                        title: 'My rides',
                      ),
                      Expanded(
                        child: EmptyStateCard(
                          title: 'Rides unavailable',
                          message: _loadError,
                          icon: Icons.cloud_off_rounded,
                          foreground: AppColors.forest,
                          action: AppButton(
                            label: 'Try again',
                            expand: false,
                            size: AppButtonSize.small,
                            onPressed: _loadRides,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
              : SafeArea(
                child: RefreshIndicator(
                  onRefresh: _loadRides,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      120 + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    children: [
                      JourneyHeader(
                        surface: true,
                        leading: const JourneyBackButton(),
                        title: 'My rides',
                        trailing: IconButton.outlined(
                          tooltip: 'Create new ride',
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              buildAppRoute(const CreateRideScreen()),
                            );
                            await _loadRides();
                          },
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _rideTab(0, 'Upcoming'),
                          const SizedBox(width: 8),
                          _rideTab(1, 'Hosted'),
                          const SizedBox(width: 8),
                          _rideTab(2, 'Completed'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (_selectedTab == 0 && activeSnapshot.hasActiveRide)
                        _resumeCard(
                          'Active ride',
                          activeSnapshot.status.name.toUpperCase(),
                          activeSnapshot.rideId,
                        ),
                      if (_visibleRides.isEmpty)
                        EmptyStateCard(
                          title:
                              _selectedTab == 2
                                  ? 'Start your ride story'
                                  : 'Plan your first journey',
                          message:
                              _selectedTab == 2
                                  ? 'Your finished rides and route summaries will collect here.'
                                  : 'Create a ride and invite your crew when you are ready.',
                          icon: Icons.route_rounded,
                          foreground: AppColors.primary,
                          action: AppButton(
                            label: 'Create your first ride',
                            expand: false,
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                buildAppRoute(const CreateRideScreen()),
                              );
                              await _loadRides();
                            },
                          ),
                        )
                      else
                        ..._visibleRides.map(_rideCard),
                    ],
                  ),
                ),
              ),
      bottomNavigationBar: const AppMainBottomNav(
        currentTab: AppMainTab.groups,
      ),
    );
  }

  Widget _rideTab(int index, String label) {
    final selected = _selectedTab == index;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => setState(() => _selectedTab = index),
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.surfaceAlt : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppColors.outline : AppColors.divider,
              ),
            ),
            child: Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color:
                    selected ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _statsCard() {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      elevated: true,
      child: Row(
        children: [
          Expanded(
            child: _statTile(
              'Total',
              _rides.length.toString(),
              Icons.two_wheeler_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              'Completed',
              _history.length.toString(),
              Icons.flag_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              'Distance',
              '${_totalDistance.toStringAsFixed(0)} km',
              Icons.route_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, IconData icon) {
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _section(
    String title,
    List<Widget> children, {
    required String emptyTitle,
    required String emptyMessage,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.headlineSmall.copyWith(
              color: AppColors.forest,
            ),
          ),
          const SizedBox(height: 8),
          if (children.isEmpty)
            EmptyStateCard(
              title: emptyTitle,
              message: emptyMessage,
              icon: icon,
              foreground: AppColors.forest,
            )
          else
            ...children,
        ],
      ),
    );
  }

  Widget _resumeCard(String title, String subtitle, String rideId) {
    return GlassCard(
      onTap: rideId.isEmpty ? null : () => _openActiveRide(rideId),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const Icon(Icons.play_circle_fill_rounded, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textTertiary,
          ),
        ],
      ),
    );
  }

  Widget _rideCard(RideRecord ride) {
    final title = ride.title.trim().isEmpty ? 'Ride' : ride.title.trim();
    final hosting = ride.creatorId == _currentUserId;
    final start = ride.startTime?.toLocal();
    final destination =
        ride.endLocation.trim().isEmpty
            ? 'Destination pending'
            : ride.endLocation;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        onTap: () => _openRide(ride),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    ride.isCompleted
                        ? Icons.flag_rounded
                        : ride.isActive
                        ? Icons.navigation_rounded
                        : Icons.event_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hosting
                            ? 'Hosted by you · ${ride.participantCount} riders'
                            : 'Joined · $destination',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (ride.isCompleted)
                  Semantics(
                    button: true,
                    label: 'Repeat ${title.trim()}',
                    child: IconButton(
                      tooltip: 'Repeat ride',
                      onPressed: () => _repeatRide(ride),
                      icon: const Icon(Icons.replay_rounded),
                      color: AppColors.primary,
                    ),
                  )
                else
                  Chip(
                    label: Text(
                      ride.isActive
                          ? 'Live'
                          : hosting
                          ? 'Hosting'
                          : 'Joined',
                    ),
                  ),
              ],
            ),
            if (!ride.isCompleted) ...[
              const SizedBox(height: 12),
              if (start != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    DateFormat('MMM d · h:mm a').format(start),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child:
                    ride.creatorId == _currentUserId
                        ? FilledButton(
                          onPressed: () => _openRide(ride),
                          child: Text('Manage ride'),
                        )
                        : OutlinedButton(
                          onPressed: () => _openRide(ride),
                          child: const Text('Open lobby'),
                        ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
