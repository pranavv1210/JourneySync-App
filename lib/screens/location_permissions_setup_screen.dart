import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/journey_screen.dart';

class LocationPermissionsSetupScreen extends StatefulWidget {
  const LocationPermissionsSetupScreen({super.key, this.onComplete});

  final ValueChanged<BuildContext>? onComplete;

  @override
  State<LocationPermissionsSetupScreen> createState() =>
      _LocationPermissionsSetupScreenState();
}

class _LocationPermissionsSetupScreenState
    extends State<LocationPermissionsSetupScreen> {
  LocationPermission? _location;
  AuthorizationStatus? _notifications;
  bool _busy = false;
  String? _message;

  Future<void> _request({required bool notifications}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (notifications) {
        final result = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (!mounted) return;
        _notifications = result.authorizationStatus;
        _message =
            _notifications == AuthorizationStatus.denied
                ? 'You can allow alerts in your device settings.'
                : null;
      } else {
        var location = await Geolocator.checkPermission();
        if (location == LocationPermission.denied) {
          location = await Geolocator.requestPermission();
        }
        if (!mounted) return;
        _location = location;
        if (_locationAllowed) {
          final complete = widget.onComplete;
          if (complete == null) {
            await Navigator.of(context).maybePop();
          } else {
            complete(context);
          }
        } else if (location == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
        if (mounted) {
          _message =
              _locationAllowed
                  ? null
                  : 'Allow location access to finish setup.';
        }
      }
    } catch (_) {
      if (mounted) {
        _message =
            'Could not open permissions. Try again or use device settings.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
            leading: JourneyBackButton(),
            eyebrow: 'Setup 2 of 2',
            title: 'Location & safety access',
            subtitle:
                'Location supports ride recording, nearby discovery, and location sharing during group rides.',
          ),
          const SizedBox(height: 28),
          _PermissionRow(
            icon: Icons.my_location_rounded,
            title: 'Precise GPS location',
            description:
                'Required to record a real route, find nearby rides, and attach a location to an SOS incident.',
            granted: _locationAllowed,
          ),
          _PermissionRow(
            icon: Icons.notifications_none_rounded,
            title: 'Safety & group alerts',
            description:
                'Used for supported ride changes, join decisions, and safety events.',
            granted: _notifications == AuthorizationStatus.authorized,
            action: TextButton(
              onPressed: _busy ? null : () => _request(notifications: true),
              child: const Text('Allow'),
            ),
          ),
          const SizedBox(height: 24),
          AppButton(
            label: _busy ? 'Requesting…' : 'Enable location & finish',
            onPressed: _busy ? null : () => _request(notifications: false),
            icon: Icons.shield_outlined,
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: AppTypography.bodySmall),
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
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool granted;
  final Widget? action;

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
        if (granted)
          const Icon(Icons.check_circle, color: AppColors.success)
        else if (action != null)
          action!,
      ],
    ),
  );
}
