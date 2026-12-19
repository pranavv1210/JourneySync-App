import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../widgets/openstreetmap_layers.dart';
import 'package:latlong2/latlong.dart';

import '../services/app_navigation.dart';
import '../services/ride_flow_service.dart';
import '../theme/app_theme.dart';
import '../widgets/premium/premium_toast.dart';
import 'ride_mode_screen.dart';

class ExploreSoloScreen extends StatefulWidget {
  const ExploreSoloScreen({super.key});
  @override
  State<ExploreSoloScreen> createState() => _ExploreSoloScreenState();
}

class _ExploreSoloScreenState extends State<ExploreSoloScreen> {
  final _rideFlowService = RideFlowService();
  final _destinationController = TextEditingController();
  final _mapController = MapController();
  LatLng? _mapCenter;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _destinationController.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCurrentPosition() async {
    try {
      final position = await _rideFlowService.resolveCurrentLocation();
      if (!mounted) return;
      final latitude = position.latitude;
      final longitude = position.longitude;
      if (latitude == null || longitude == null) {
        throw StateError('Location unavailable');
      }
      final point = LatLng(latitude, longitude);
      final hadMap = _mapCenter != null;
      setState(() => _mapCenter = point);
      if (hadMap) _mapController.move(point, 13.5);
    } catch (_) {
      if (mounted) {
        showPremiumToast(
          context,
          'Enable location to show your position.',
          type: PremiumToastType.info,
        );
      }
    }
  }

  @override
  void dispose() {
    _destinationController
      ..removeListener(_refresh)
      ..dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _startSoloRide() async {
    if (_starting) return;
    final destination = _destinationController.text.trim();
    if (destination.isEmpty) {
      showPremiumToast(
        context,
        'Add a destination for your solo ride.',
        type: PremiumToastType.error,
      );
      return;
    }
    setState(() => _starting = true);
    try {
      final origin = await _rideFlowService.resolveCurrentLocation();
      final ride = await _rideFlowService.createRide(
        title: destination,
        startLocation: origin.coordinateLabel,
        endLocation: destination,
        rideVisibility: 'private',
        rideMode: 'solo',
        status: 'active',
        maxRiders: 1,
      );
      await _rideFlowService.startRide(ride.id);
      await _rideFlowService.saveSimpleRoute(
        ride: ride,
        startLabel: origin.label,
        endLabel: destination,
      );
      if (!mounted) return;
      unawaited(replaceWithAppRoute(context, RideModeScreen(rideId: ride.id)));
    } catch (error) {
      if (mounted) {
        showPremiumToast(
          context,
          'Could not start solo ride: $error',
          type: PremiumToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final destination = _destinationController.text.trim();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_mapCenter == null)
            const Center(
              child: Text(
                'Center on current location to show your GPS position.',
              ),
            )
          else
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _mapCenter!,
                initialZoom: 13.5,
              ),
              children: [
                openStreetMapTiles(),
                MarkerLayer(markers: [_locationMarker()]),
              ],
            ),
          if (_mapCenter != null)
            Positioned(
              left: 16,
              bottom: 246 + bottom,
              child: const OpenStreetMapCredit(),
            ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                _MapButton(
                  tooltip: 'Back',
                  icon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.maybePop(context),
                ),
                const SizedBox(width: 10),
                Expanded(child: _destinationField()),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 238 + bottom,
            child: _MapButton(
              tooltip: 'Center on current location',
              icon: Icons.my_location_rounded,
              onPressed: _loadCurrentPosition,
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + bottom,
            child: _routeCard(destination),
          ),
        ],
      ),
    );
  }

  Marker _locationMarker() => Marker(
    point: _mapCenter!,
    width: 46,
    height: 46,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: AppShadows.lg,
      ),
      child: const Icon(
        Icons.navigation_rounded,
        color: AppColors.textOnDark,
        size: 20,
      ),
    ),
  );

  Widget _destinationField() => Container(
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: .94),
      borderRadius: BorderRadius.circular(AppRadius.pill),
      border: Border.all(color: AppColors.divider),
    ),
    child: TextField(
      controller: _destinationController,
      textInputAction: TextInputAction.done,
      style: AppTypography.bodyMedium,
      decoration: const InputDecoration(
        hintText: 'Where do you want to ride?',
        prefixIcon: Icon(Icons.search_rounded),
        border: InputBorder.none,
        filled: false,
      ),
    ),
  );

  Widget _routeCard(String destination) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: .96),
      borderRadius: BorderRadius.circular(AppRadius.xxl),
      border: Border.all(color: AppColors.divider),
      boxShadow: AppShadows.glass,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          destination.isEmpty ? 'Choose your next solo route' : destination,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.titleLarge,
        ),
        const SizedBox(height: 5),
        Text(
          'From current location · Private ride',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _Metric(
                value: _mapCenter == null ? 'Awaiting fix' : 'Position found',
                label: 'GPS',
              ),
            ),
            const Expanded(
              child: _Metric(value: 'Private', label: 'Visibility'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _starting ? null : _startSoloRide,
            icon:
                _starting
                    ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.navigation_rounded),
            label: Text(
              _starting ? 'Starting navigation...' : 'Start solo navigation',
            ),
          ),
        ),
      ],
    ),
  );
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface.withValues(alpha: .94),
    shape: const CircleBorder(side: BorderSide(color: AppColors.divider)),
    child: IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon)),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppTypography.titleMedium),
      const SizedBox(height: 3),
      Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}
