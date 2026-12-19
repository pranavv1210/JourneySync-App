import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ride_record.dart';
import '../services/app_navigation.dart';
import '../services/ride_service.dart';
import '../services/ride_geometry_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_map_thumbnail.dart';
import 'join_request_status_screen.dart';
import 'package:intl/intl.dart';

class GroupRideDetailsScreen extends StatefulWidget {
  const GroupRideDetailsScreen({
    super.key,
    required this.ride,
    this.hostName,
    this.joined = false,
  });
  final RideRecord ride;
  final String? hostName;
  final bool joined;

  @override
  State<GroupRideDetailsScreen> createState() => _GroupRideDetailsScreenState();
}

class _GroupRideDetailsScreenState extends State<GroupRideDetailsScreen> {
  final RideService _service = RideService();
  late final Future<RideGeometry> _geometry = RideGeometryService().resolve(
    widget.ride,
  );
  bool joining = false;

  Future<void> _requestJoin() async {
    if (joining) return;
    setState(() => joining = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = (prefs.getString('userId') ?? '').trim();
      if (userId.isEmpty) {
        return _message('Sign in again to request this ride.');
      }
      if (!mounted) return;
      if (!widget.joined) {
        await _service.requestJoinRide(rideId: widget.ride.id, userId: userId);
      }
      if (mounted) {
        await pushAppRoute(
          context,
          JoinRequestStatusScreen(
            rideId: widget.ride.id,
            rideTitle: widget.ride.title,
            hostName: widget.hostName,
          ),
        );
      }
    } catch (_) {
      _message('The ride request could not be synced. Check your connection.');
    } finally {
      if (mounted) setState(() => joining = false);
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _share() => SharePlus.instance.share(
    ShareParams(
      subject: widget.ride.title,
      text:
          '${widget.ride.title}\n${widget.ride.startLocation} → ${widget.ride.endLocation}\nShared from JourneySync',
    ),
  );

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JourneyHeader(
          title: 'Ride details',
          leading: const JourneyBackButton(),
          trailing: IconButton.outlined(
            tooltip: 'Share ride',
            onPressed: widget.ride.isPublic ? _share : null,
            icon: const Icon(Icons.share_outlined),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 184,
          child: RideMapThumbnail(
            ride: widget.ride,
            size: 184,
            radius: AppRadius.lg,
          ),
        ),
        const SizedBox(height: 16),
        Text(widget.ride.title, style: AppTypography.headlineMedium),
        const SizedBox(height: 6),
        Text(
          [
            if (widget.hostName != null) 'Host: ${widget.hostName}',
            '${widget.ride.participantCount}${widget.ride.maxRiders == null ? '' : '/${widget.ride.maxRiders}'} riders joined',
          ].join(' · '),
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            children: [
              _Detail(
                icon: Icons.schedule_outlined,
                label: 'Departure',
                value:
                    widget.ride.startTime == null
                        ? 'When the host starts'
                        : DateFormat(
                          'EEE · h:mm a',
                        ).format(widget.ride.startTime!.toLocal()),
              ),
              _Detail(
                icon: Icons.trip_origin,
                label: 'Meeting point',
                value: widget.ride.startLocation,
              ),
              _Detail(
                icon: Icons.flag_outlined,
                label: 'Destination',
                value: widget.ride.endLocation,
              ),
              _Detail(
                icon: Icons.group_outlined,
                label: 'Riders',
                value: '${widget.ride.participantCount} joined',
              ),
              _Detail(
                icon: Icons.visibility_outlined,
                label: 'Visibility',
                value: widget.ride.visibility,
              ),
              FutureBuilder<RideGeometry>(
                future: _geometry,
                builder: (context, snapshot) {
                  final route = snapshot.data?.route;
                  if (route == null || !route.isUsable) {
                    return const SizedBox.shrink();
                  }
                  return _Detail(
                    icon: Icons.route_outlined,
                    label:
                        route.isApproximate
                            ? 'Straight-line distance'
                            : 'Planned distance',
                    value: '${route.distanceKm.toStringAsFixed(1)} km',
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: widget.joined ? 'Open ride status' : 'Join ride',
          icon:
              widget.ride.isActive
                  ? Icons.groups_rounded
                  : Icons.group_add_rounded,
          loading: joining,
          onPressed:
              joining ||
                      widget.ride.isCompleted ||
                      widget.ride.isCancelled ||
                      (!widget.ride.isPublic && !widget.joined)
                  ? null
                  : _requestJoin,
        ),
      ],
    ),
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppColors.primaryLight),
    title: Text(
      label,
      style: AppTypography.labelSmall.copyWith(color: AppColors.textSecondary),
    ),
    subtitle: Text(value.trim().isEmpty ? 'Not provided' : value),
  );
}
