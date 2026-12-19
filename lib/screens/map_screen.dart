import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../widgets/openstreetmap_layers.dart';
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
import '../widgets/app_main_bottom_nav.dart';
import '../services/app_navigation.dart';
import 'nearby_essentials_screen.dart';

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
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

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
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always) {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 8),
            ),
          );
          resolvedLocation = LatLng(position.latitude, position.longitude);
        }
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
      if (center != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _initialCenter != null) {
            _mapController.move(center, _initialZoom);
          }
        });
      }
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
      bottomNavigationBar: const AppMainBottomNav(currentTab: AppMainTab.maps),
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
                openStreetMapTiles(),
                MarkerLayer(markers: _buildRideMarkers(AppColors.primary)),
                MarkerLayer(markers: _buildMyLocationMarker(AppColors.forest)),
              ],
            ),
          ),
          Positioned(
            left: 14,
            bottom: selected == null ? 135 : 185,
            child: const OpenStreetMapCredit(),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 14,
            right: 14,
            child: _mapSearchHud(),
          ),
          Positioned(
            right: 12,
            bottom: selected == null ? 142 : 214,
            child: _mapControls(),
          ),
          if (selected != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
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
              bottom: 12,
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

  Widget _mapSearchHud() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          opacity: 0.94,
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _searchRides,
                  style: AppTypography.bodyMedium,
                  decoration: const InputDecoration(
                    hintText: 'Search road, pass, or fuel',
                    border: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Nearby essentials',
                onPressed:
                    () => pushAppRoute(
                      context,
                      const NearbyEssentialsScreen(type: EssentialType.fuel),
                    ),
                icon: const Icon(Icons.local_gas_station_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: .9),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.divider),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: _statusBanner(AppColors.primary, AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  void _searchRides(String value) {
    final query = value.trim().toLowerCase();
    if (query.isEmpty) return;
    NearbyRide? match;
    for (final ride in nearbyRides) {
      if (ride.ride.title.toLowerCase().contains(query) ||
          ride.ride.startLocation.toLowerCase().contains(query) ||
          ride.ride.endLocation.toLowerCase().contains(query)) {
        match = ride;
        break;
      }
    }
    if (match == null) {
      showAppToast(context, 'No live ride matches that search.');
      return;
    }
    setState(() => selectedRide = match);
    _focusRide(match);
  }

  Widget _mapControls() {
    Widget control({
      required String tooltip,
      required IconData icon,
      required VoidCallback onPressed,
      bool active = false,
    }) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        color: active ? AppColors.primary : AppColors.textPrimary,
        icon: Icon(icon),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      opacity: .9,
      borderRadius: AppRadius.pill,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          control(
            tooltip: 'Route overview',
            icon: Icons.route_rounded,
            onPressed: () {
              final center = _initialCenter;
              if (center != null) _mapController.move(center, _initialZoom);
            },
          ),
          control(
            tooltip: 'Zoom in',
            icon: Icons.add_rounded,
            onPressed:
                () => _mapController.move(
                  _mapController.camera.center,
                  (_mapController.camera.zoom + 1).clamp(3, 18).toDouble(),
                ),
          ),
          control(
            tooltip: 'Zoom out',
            icon: Icons.remove_rounded,
            onPressed:
                () => _mapController.move(
                  _mapController.camera.center,
                  (_mapController.camera.zoom - 1).clamp(3, 18).toDouble(),
                ),
          ),
          control(
            tooltip: 'Recenter on GPS',
            icon: Icons.my_location_rounded,
            onPressed: _focusMyLocation,
            active: true,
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
