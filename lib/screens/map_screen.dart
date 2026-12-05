import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ride_record.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_toast.dart';
import '../services/ride_service.dart';
import '../widgets/empty_state_card.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/ride_loading_indicator.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final RideService _rideService = RideService();
  final MapController _mapController = MapController();

  bool loading = true;
  String errorText = '';
  String currentUserId = '';
  String joiningRideId = '';
  LatLng? currentLocation;
  List<NearbyRide> nearbyRides = <NearbyRide>[];
  NearbyRide? selectedRide;

  @override
  void initState() {
    super.initState();
    _loadRadarData();
  }

  Future<void> _loadRadarData() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      errorText = '';
      joiningRideId = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = (prefs.getString('userId') ?? '').trim();
      if (userId.isEmpty) {
        throw Exception('Missing user session. Please login again.');
      }

      LatLng? resolvedLocation;
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        resolvedLocation = LatLng(position.latitude, position.longitude);
      } catch (_) {}

      final rides = await _rideService.searchNearbyRides(
        userId,
        requestPermissionIfNeeded: true,
        maxDistanceKm: 15,
      );

      if (!mounted) return;
      setState(() {
        currentUserId = userId;
        currentLocation = resolvedLocation;
        nearbyRides = rides;
        selectedRide = _resolveSelectedRide(rides);
        loading = false;
      });

      final center = _initialCenter;
      if (center != null) _mapController.move(center, _initialZoom);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        errorText = _mapFallbackMessage(error);
        loading = false;
      });
    }
  }

  NearbyRide? _resolveSelectedRide(List<NearbyRide> rides) {
    final current = selectedRide;
    if (current == null) return rides.isNotEmpty ? rides.first : null;
    for (final ride in rides) {
      if (ride.ride.id == current.ride.id) return ride;
    }
    return rides.isNotEmpty ? rides.first : null;
  }

  String _mapFallbackMessage(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('permission') || text.contains('location')) {
      return 'Location access is needed to show nearby live rides.';
    }
    if (text.contains('timeout') || text.contains('socket')) {
      return 'Network issue while loading nearby rides.';
    }
    return 'Could not load nearby live rides right now.';
  }

  LatLng? get _initialCenter {
    if (currentLocation != null) return currentLocation!;
    final first =
        nearbyRides.isNotEmpty ? _rideStartPoint(nearbyRides.first) : null;
    return first;
  }

  double get _initialZoom {
    if (currentLocation != null) return 13;
    if (nearbyRides.isNotEmpty) return 11;
    return 5;
  }

  LatLng? _rideStartPoint(NearbyRide ride) {
    final text = ride.ride.startLocation.trim();
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  String _distanceFromMe(NearbyRide ride) {
    final me = currentLocation;
    final start = _rideStartPoint(ride);
    if (me == null || start == null) return 'Distance unavailable';
    final meters = Geolocator.distanceBetween(
      me.latitude,
      me.longitude,
      start.latitude,
      start.longitude,
    );
    if (meters < 1000) return '${meters.round()} m away';
    return '${(meters / 1000).toStringAsFixed(1)} km away';
  }

  Future<void> _joinRide(NearbyRide ride) async {
    if (joiningRideId.isNotEmpty || ride.joined) return;
    setState(() {
      joiningRideId = ride.ride.id;
    });
    try {
      await _rideService.joinRide(rideId: ride.ride.id, userId: currentUserId);
      if (!mounted) return;
      showAppToast(
        context,
        'Ride joined successfully',
        type: AppToastType.success,
      );
      await _loadRadarData();
    } catch (error) {
      if (!mounted) return;
      showAppToast(
        context,
        'Could not join ride: $error',
        type: AppToastType.error,
      );
      setState(() {
        joiningRideId = '';
      });
    }
  }

  void _focusMyLocation() {
    final location = currentLocation;
    if (location == null) return;
    _mapController.move(location, 15);
  }

  void _focusRide(NearbyRide ride) {
    final point = _rideStartPoint(ride);
    if (point == null) return;
    _mapController.move(point, 14.5);
  }

  @override
  Widget build(BuildContext context) {
    final selected = selectedRide;
    final initialCenter = _initialCenter;

    if (!loading && initialCenter == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Maps')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: EmptyStateCard(
              icon: Icons.location_off_outlined,
              title: 'Location unavailable',
              message:
                  'Location access is required for this feature. Enable location permissions to continue.',
              foreground: AppColors.textPrimary,
              action: TextButton(
                onPressed: _loadRadarData,
                child: const Text('Retry'),
              ),
            ),
          ),
        ),
      );
    }

    if (initialCenter == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: RideLoadingIndicator(label: 'Finding your location...'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: _initialZoom,
                minZoom: 3,
                maxZoom: 18,
                onTap: (_, __) {
                  setState(() {
                    selectedRide = null;
                  });
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.journeysync.app',
                ),
                MarkerLayer(markers: _buildRideMarkers(AppColors.primary)),
                MarkerLayer(markers: _buildMyLocationMarker(AppColors.forest)),
              ],
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 14,
            right: 14,
            child: _radarHud(),
          ),
          Positioned(
            right: 12,
            bottom: 260,
            child: GlassCard(
              padding: EdgeInsets.zero,
              opacity: 0.86,
              borderRadius: AppRadius.xxl,
              child: IconButton(
                onPressed: _focusMyLocation,
                tooltip: 'My location',
                color: AppColors.forest,
                icon: const Icon(Icons.my_location_rounded),
              ),
            ),
          ),
          if (selected != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: _rideInfoCard(
                selected,
                AppColors.forest,
                AppColors.primary,
              ),
            )
          else
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: _ridesTray(AppColors.primary, AppColors.forest),
            ),
          if (loading)
            Center(
              child: RideLoadingIndicator(
                label: 'Scanning radar...',
                compact: true,
                color: AppColors.primary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _radarHud() {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      opacity: 0.9,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            color: AppColors.forest,
            tooltip: 'Back',
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _statusBanner(AppColors.primary, AppColors.forest)),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            onPressed: loading ? null : _loadRadarData,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.forest,
          ),
        ],
      ),
    );
  }

  List<Marker> _buildRideMarkers(Color primary) {
    final markers = <Marker>[];
    for (final ride in nearbyRides) {
      final point = _rideStartPoint(ride);
      if (point == null) continue;
      markers.add(
        Marker(
          point: point,
          width: 46,
          height: 46,
          child: GestureDetector(
            onTap: () {
              setState(() {
                selectedRide = ride;
              });
              _focusRide(ride);
            },
            child: Container(
              decoration: BoxDecoration(
                color: ride.joined ? AppColors.success : primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                ride.joined ? Icons.check : Icons.directions_bike,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      );
    }
    return markers;
  }

  List<Marker> _buildMyLocationMarker(Color forest) {
    final location = currentLocation;
    if (location == null) return <Marker>[];
    return <Marker>[
      Marker(
        point: location,
        width: 42,
        height: 42,
        child: Container(
          decoration: BoxDecoration(
            color: forest,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(
            Icons.person_pin_circle,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    ];
  }

  Widget _statusBanner(Color primary, Color forest) {
    final message =
        errorText.isNotEmpty
            ? errorText
            : nearbyRides.isEmpty
            ? 'No live rides near you right now.'
            : '${nearbyRides.length} live ride(s) within radar range';
    return Row(
      children: [
        Icon(
          errorText.isNotEmpty ? Icons.error_outline : Icons.radar_rounded,
          color: errorText.isNotEmpty ? Colors.red : primary,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: AppTypography.bodySmall.copyWith(
              color: forest.withValues(alpha: 0.82),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _rideInfoCard(NearbyRide ride, Color forest, Color primary) {
    final joining = joiningRideId == ride.ride.id;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      opacity: 0.94,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ride.ride.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleMedium.copyWith(
              color: forest,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_distanceFromMe(ride)} • Host: ${ride.hostName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall.copyWith(
              color: forest.withValues(alpha: 0.68),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          AppButton(
            label: ride.joined ? 'Joined Ride' : 'Join Ride',
            icon: ride.joined ? Icons.check_rounded : Icons.add_rounded,
            loading: joining,
            disabled: ride.joined || joining,
            onPressed: (ride.joined || joining) ? null : () => _joinRide(ride),
          ),
        ],
      ),
    );
  }

  Widget _ridesTray(Color primary, Color forest) {
    if (nearbyRides.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.all(8),
        child: EmptyStateCard(
          title: 'No riders nearby',
          message: 'Ask your group to start a ride and come online.',
          icon: Icons.map_outlined,
          foreground: forest,
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tap any ride marker to view details and join',
            style: AppTypography.bodySmall.copyWith(
              color: forest.withValues(alpha: 0.74),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
