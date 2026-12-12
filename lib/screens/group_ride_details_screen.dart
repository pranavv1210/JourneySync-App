import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ride_record.dart';
import '../services/app_navigation.dart';
import '../services/ride_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_map_thumbnail.dart';
import 'join_request_status_screen.dart';
import 'ride_lobby_screen.dart';

class GroupRideDetailsScreen extends StatefulWidget {
  const GroupRideDetailsScreen({super.key, required this.ride});
  final RideRecord ride;

  @override
  State<GroupRideDetailsScreen> createState() => _GroupRideDetailsScreenState();
}

class _GroupRideDetailsScreenState extends State<GroupRideDetailsScreen> {
  final RideService _service = RideService();
  bool joining = false;

  Future<void> _requestJoin() async {
    if (joining) return;
    final prefs = await SharedPreferences.getInstance();
    final userId = (prefs.getString('userId') ?? '').trim();
    if (userId.isEmpty) return _message('Sign in again to request this ride.');
    setState(() => joining = true);
    try {
      await _service.requestJoinRide(rideId: widget.ride.id, userId: userId);
      if (mounted) {
        await pushAppRoute(
          context,
          JoinRequestStatusScreen(rideId: widget.ride.id),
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
          trailing: IconButton(
            tooltip: 'Share ride',
            onPressed: _share,
            icon: const Icon(Icons.share_outlined),
          ),
        ),
        const SizedBox(height: 20),
        Text(widget.ride.title, style: AppTypography.headlineMedium),
        const SizedBox(height: 12),
        SizedBox(
          height: 184,
          child: RideMapThumbnail(
            ride: widget.ride,
            size: 184,
            radius: AppRadius.lg,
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
                icon: Icons.trip_origin,
                label: 'Start',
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
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label:
              widget.ride.isActive ? 'Open ride lobby' : 'Request to join ride',
          icon:
              widget.ride.isActive
                  ? Icons.groups_rounded
                  : Icons.group_add_rounded,
          loading: joining,
          onPressed:
              widget.ride.isActive
                  ? () => pushAppRoute(
                    context,
                    RideLobbyScreen(rideId: widget.ride.id),
                  )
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
