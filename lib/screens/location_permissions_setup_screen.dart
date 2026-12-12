import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';

class LocationPermissionsSetupScreen extends StatefulWidget {
  const LocationPermissionsSetupScreen({super.key, this.onComplete});

  final VoidCallback? onComplete;

  @override
  State<LocationPermissionsSetupScreen> createState() =>
      _LocationPermissionsSetupScreenState();
}

class _LocationPermissionsSetupScreenState
    extends State<LocationPermissionsSetupScreen> {
  LocationPermission? _location;
  AuthorizationStatus? _notifications;
  bool _busy = false;

  Future<void> _request() async {
    setState(() => _busy = true);
    var location = await Geolocator.checkPermission();
    if (location == LocationPermission.denied) {
      location = await Geolocator.requestPermission();
    }
    final notification = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (!mounted) return;
    setState(() {
      _location = location;
      _notifications = notification.authorizationStatus;
      _busy = false;
    });
  }

  bool get _locationAllowed =>
      _location == LocationPermission.whileInUse ||
      _location == LocationPermission.always;

  @override
  Widget build(BuildContext context) {
    return JourneyScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const JourneyHeader(
            eyebrow: 'Setup 2 of 2',
            title: 'Ready for the road',
            subtitle:
                'JourneySync asks only when these capabilities become useful.',
          ),
          const SizedBox(height: 28),
          _PermissionRow(
            icon: Icons.my_location_rounded,
            title: 'Precise location',
            description:
                'Required to record a real route, find nearby rides, and attach a location to an SOS incident.',
            granted: _locationAllowed,
          ),
          _PermissionRow(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            description:
                'Used for supported ride changes, join decisions, and safety events.',
            granted: _notifications == AuthorizationStatus.authorized,
          ),
          const SizedBox(height: 24),
          AppButton(
            label: _busy ? 'Requesting...' : 'Allow',
            onPressed: _busy ? null : _request,
            icon: Icons.shield_outlined,
          ),
          if (_location != null) ...[
            const SizedBox(height: 12),
            AppButton(
              label: 'Enable location & finish',
              variant: AppButtonVariant.outline,
              onPressed:
                  widget.onComplete ?? () => Navigator.of(context).maybePop(),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Background location is requested later, in context, only when a ride-recording flow needs it. Denied permissions can be changed in Android settings.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.granted,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: granted ? AppColors.success : AppColors.primaryLight),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.titleMedium),
              const SizedBox(height: 4),
              Text(description, style: AppTypography.bodySmall),
            ],
          ),
        ),
        if (granted) const Icon(Icons.check_circle, color: AppColors.success),
      ],
    ),
  );
}
