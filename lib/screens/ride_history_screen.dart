import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_navigation.dart';
import '../services/ride_service.dart';
import '../services/ride_analytics_engine.dart';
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
  Map<String, RideAnalyticsSnapshot> _analytics = {};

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
      final analytics = await RideAnalyticsEngine.loadAll();
      if (!mounted) return;
      setState(() {
        allRides = rides;
        _analytics = {for (final entry in analytics) entry.rideId: entry};
      });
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

  String _month(DateTime? date) =>
      date == null
          ? 'Undated rides'
          : DateFormat.yMMMM().format(date.toLocal());

  Widget _rideRow(RideRecord ride) {
    final data = _analytics[ride.id];
    final date = ride.endedAt ?? ride.createdAt;
    final kind =
        ride.rideMode == 'solo'
            ? 'Solo ride'
            : 'Group ride · ${ride.participantCount} riders';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        onTap: () async {
          await pushAppRoute(
            context,
            ride.isCompleted
                ? RideSummaryScreen(rideId: ride.id)
                : ride.isActive
                ? RideModeScreen(rideId: ride.id)
                : RideLobbyScreen(rideId: ride.id),
          );
          if (mounted) unawaited(_loadHistory());
        },
        child: Column(
          children: [
            Row(
              children: [
                RideMapThumbnail(ride: ride, size: 48, radius: 10),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ride.title, style: AppTypography.titleMedium),
                      Text(
                        '${date == null ? '' : '${DateFormat.MMMd().format(date.toLocal())} · '}$kind',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            if (data != null) ...[
              const Divider(height: 24),
              Row(
                children: [
                  _stat('Distance', '${data.distanceKm.toStringAsFixed(1)} km'),
                  _stat(
                    'Duration',
                    RideAnalyticsEngine.durationText(data.durationSeconds),
                  ),
                  _stat('Elevation', '${data.elevationGainM.round()} m'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(value, style: AppTypography.bodyMedium),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final rides = [...allRides]..sort(
      (a, b) => (b.endedAt ?? b.createdAt ?? DateTime(1970)).compareTo(
        a.endedAt ?? a.createdAt ?? DateTime(1970),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Ride history'),
        centerTitle: true,
        leading: const JourneyBackButton(),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _loadHistory,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (loading && rides.isEmpty)
                const RideLoadingIndicator(label: 'Loading ride history'),
              if (!loading && rides.isEmpty)
                EmptyStateCard(
                  title:
                      loadError.isEmpty
                          ? 'Start your ride story'
                          : 'Ride history unavailable',
                  message:
                      loadError.isEmpty
                          ? 'Your journeys will collect here.'
                          : loadError,
                  icon: Icons.route_outlined,
                  foreground: AppColors.textPrimary,
                  action: AppButton(
                    label:
                        loadError.isEmpty
                            ? 'Create your first ride'
                            : 'Try again',
                    expand: false,
                    onPressed:
                        loadError.isEmpty
                            ? () =>
                                pushAppRoute(context, const CreateRideScreen())
                            : _loadHistory,
                  ),
                ),
              for (var i = 0; i < rides.length; i++) ...[
                if (i == 0 ||
                    _month(rides[i].endedAt ?? rides[i].createdAt) !=
                        _month(rides[i - 1].endedAt ?? rides[i - 1].createdAt))
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 12),
                    child: Text(
                      _month(rides[i].endedAt ?? rides[i].createdAt),
                      style: AppTypography.titleMedium,
                    ),
                  ),
                _rideRow(rides[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
