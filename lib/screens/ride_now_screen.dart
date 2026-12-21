import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/app_navigation.dart';
import '../services/ride_flow_service.dart';
import '../theme/app_theme.dart';
import '../widgets/premium/premium_toast.dart';
import 'plan_together_screen.dart';
import 'ride_mode_screen.dart';

class RideNowScreen extends StatefulWidget {
  const RideNowScreen({super.key});

  @override
  State<RideNowScreen> createState() => _RideNowScreenState();
}

class _RideNowScreenState extends State<RideNowScreen> {
  final RideFlowService _rideFlowService = RideFlowService();
  bool _publicRide = true;
  bool _groupRide = false;
  bool _starting = false;
  bool _locationEnabled = false;
  bool _backgroundGranted = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkReadiness());
  }

  Future<void> _checkReadiness() async {
    final (bool enabled, LocationPermission permission) =
        await (() async {
          try {
            return (
              await Geolocator.isLocationServiceEnabled(),
              await Geolocator.checkPermission(),
            );
          } catch (_) {
            return (false, LocationPermission.denied);
          }
        })();
    if (!mounted) return;
    setState(() {
      _locationEnabled =
          enabled &&
          (permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse);
      _backgroundGranted = permission == LocationPermission.always;
    });
  }

  Future<void> _startRide() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final session = await _rideFlowService.resolveSession();
      final origin = await _rideFlowService.resolveCurrentLocation();
      final title =
          _groupRide ? '${session.userName} is riding now' : 'Private ride';
      final ride = await _rideFlowService.createRide(
        title: title,
        startLocation: origin.coordinateLabel,
        endLocation: 'Open ride',
        rideVisibility: _groupRide && _publicRide ? 'public' : 'private',
        rideMode: _groupRide ? 'group' : 'solo',
        status: 'active',
        maxRiders: _groupRide ? 8 : 1,
      );
      await _rideFlowService.startRide(ride.id);
      await _rideFlowService.saveSimpleRoute(
        ride: ride,
        startLabel: origin.label,
        endLabel: 'Open ride',
      );
      if (!mounted) return;
      unawaited(replaceWithAppRoute(context, RideModeScreen(rideId: ride.id)));
    } catch (error) {
      if (!mounted) return;
      showPremiumToast(
        context,
        'Could not start ride: $error',
        type: PremiumToastType.error,
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: 'Close',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      'Ride now',
                      textAlign: TextAlign.center,
                      style: AppTypography.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select ride type',
                        style: AppTypography.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _rideTypeCard(
                                label: 'Solo ride',
                                icon: Icons.person_rounded,
                                selected: !_groupRide,
                                onTap: () => setState(() => _groupRide = false),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _rideTypeCard(
                                label: 'Group ride',
                                icon: Icons.groups_rounded,
                                selected: _groupRide,
                                onTap:
                                    () => setState(() {
                                      _groupRide = true;
                                      _publicRide = true;
                                    }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                              child: Text(
                                'Readiness',
                                style: AppTypography.titleMedium,
                              ),
                            ),
                            _readinessRow(
                              Icons.gps_fixed_rounded,
                              'GPS signal',
                              _locationEnabled
                                  ? 'Location available'
                                  : 'Enable location to record',
                              _locationEnabled ? 'Ready' : 'Required',
                              _locationEnabled,
                            ),
                            const Divider(height: 1),
                            _readinessRow(
                              Icons.verified_user_rounded,
                              'Background location',
                              _backgroundGranted
                                  ? 'Always allow enabled'
                                  : 'Required for locked-screen recording',
                              _backgroundGranted ? 'Granted' : 'Review',
                              _backgroundGranted,
                            ),
                          ],
                        ),
                      ),
                      if (_groupRide) ...[
                        const SizedBox(height: 16),
                        _visibilityToggle(),
                        TextButton(
                          onPressed:
                              _starting
                                  ? null
                                  : () => pushAppRoute(
                                    context,
                                    const PlanTogetherScreen(),
                                  ),
                          child: const Text('Plan together'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: _starting ? null : _startRide,
                  icon:
                      _starting
                          ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.radio_button_checked_rounded),
                  label: Text(
                    _starting ? 'Starting recording...' : 'Start recording',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rideTypeCard({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color:
                      selected ? AppColors.textOnDark : AppColors.textSecondary,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.labelMedium.copyWith(
                      color:
                          selected
                              ? AppColors.textOnDark
                              : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _readinessRow(
    IconData icon,
    String title,
    String subtitle,
    String status,
    bool ready,
  ) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Icon(
          icon,
          color: ready ? AppColors.success : AppColors.primary,
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.bodyMedium),
              Text(
                subtitle,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Text(
          status,
          style: AppTypography.labelSmall.copyWith(
            color: ready ? AppColors.success : AppColors.primary,
          ),
        ),
      ],
    ),
  );

  Widget _visibilityToggle() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: _publicRide,
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primary
                  : AppColors.textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primary.withValues(alpha: 0.32)
                  : AppColors.divider,
        ),
        onChanged: (value) => setState(() => _publicRide = value),
        title: Text(
          _publicRide ? 'Public radar ride' : 'Private instant ride',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          _publicRide
              ? 'Nearby riders can discover this ride and request to join.'
              : 'Only you can see this ride.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
