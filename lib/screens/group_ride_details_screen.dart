import 'package:flutter/material.dart';

import '../models/ride_record.dart';
import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';
import 'ride_lobby_screen.dart';

class GroupRideDetailsScreen extends StatelessWidget {
  const GroupRideDetailsScreen({super.key, required this.ride});

  final RideRecord ride;

  @override
  Widget build(BuildContext context) => JourneyScreen(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JourneyHeader(title: ride.title, subtitle: 'Group ride details'),
        const SizedBox(height: 24),
        _Detail(
          icon: Icons.trip_origin,
          label: 'START',
          value: ride.startLocation,
        ),
        _Detail(
          icon: Icons.flag_outlined,
          label: 'DESTINATION',
          value: ride.endLocation,
        ),
        _Detail(
          icon: Icons.group_outlined,
          label: 'RIDERS',
          value: ride.participantCount.toString(),
        ),
        _Detail(
          icon: Icons.visibility_outlined,
          label: 'VISIBILITY',
          value: ride.visibility,
        ),
        const SizedBox(height: 24),
        AppButton(
          label: 'Open ride lobby',
          icon: Icons.groups_rounded,
          onPressed:
              () => pushAppRoute(context, RideLobbyScreen(rideId: ride.id)),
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
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: AppColors.primaryLight),
    title: Text(label, style: AppTypography.labelSmall),
    subtitle: Text(value.trim().isEmpty ? 'Not provided' : value),
  );
}
