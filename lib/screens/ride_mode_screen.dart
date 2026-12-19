import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import '../widgets/openstreetmap_layers.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/rider_location.dart';
import '../models/assistance_category.dart';
import '../coordinators/active_ride_coordinator.dart';
import '../coordinators/realtime_coordinator.dart' hide unawaited;
import '../services/live_tracking_service.dart' hide unawaited;
import '../services/group_ride_intelligence.dart';
import '../services/notification_service.dart';
import '../services/ride_analytics_engine.dart';
import '../services/ride_engine_core.dart';
import '../services/ride_geometry_service.dart';
import '../services/ride_service.dart';
import '../services/app_navigation.dart';
import '../services/supabase_service.dart';
import '../services/weather_service.dart';
import '../services/bike_mode_service.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_dialog.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/realtime_ride_hud.dart';
import '../widgets/connection_status_bar.dart';
import '../widgets/rider_marker.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/smooth_marker.dart';
import '../theme/app_theme.dart';
import '../widgets/premium/glass_card.dart';
import '../models/presence_info.dart';
import '../models/ride_route.dart';
import 'ride_summary_screen.dart';
import 'active_ride_settings_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// RideModeScreen — Production-Grade Live Rider Tracking
// ─────────────────────────────────────────────────────────────────────────────

class RideModeScreen extends StatefulWidget {
  const RideModeScreen({super.key, required this.rideId});
  final String rideId;

  @override
  State<RideModeScreen> createState() => _RideModeScreenState();
}

class _RideModeScreenState extends State<RideModeScreen>
    with TickerProviderStateMixin {
  // ── Services ───────────────────────────────────────────────────────────────
  final RideService _rideService = RideService();
  final SupabaseService _supabaseService = SupabaseService();
  final LiveTrackingService _trackingService =
      ActiveRideCoordinator.instance.trackingService;
  final RealtimeCoordinator _realtimeCoordinator = RealtimeCoordinator.instance;
  final MapController _mapController = MapController();
  final Battery _battery = Battery();
  late final RideAnalyticsEngine _analyticsEngine;
  final WeatherService _weatherService = WeatherService();
  final RideGeometryService _geometryService = RideGeometryService();

  // ── User / Ride state ──────────────────────────────────────────────────────
  bool _loading = true;
  String _currentUserId = '';
  String _currentUserName = 'Rider';
  String _currentBikeName = 'No bike added';
  String _currentUserAvatarUrl = '';
  String? _leaderId;
  Map<String, dynamic>? _rideData;

  // ── Live locations ─────────────────────────────────────────────────────────
  List<RiderLocation> _riderLocations = [];
  Set<String> _syncedRideMemberIds = const {};
  StreamSubscription<List<RiderLocation>>? _locationStreamSub;
  RealtimeChannel? _rideStatusChannel;
  bool _handlingRemoteRideCompletion = false;

  // ── GPS / position ─────────────────────────────────────────────────────────
  Position? _currentPosition;
  StreamSubscription<Position>? _gpsStreamSub;

  // ── Connectivity ───────────────────────────────────────────────────────────
  bool _isOffline = false;

  // ── Follow leader mode ─────────────────────────────────────────────────────
  bool _followingLeader = false;
  bool _followMe = true;
  bool _fitGroupMode = false;
  bool _smartAutoMode = true;
  bool _programmaticCameraMove = false;
  DateTime? _lastFollowLeaderDistanceToastAt;
  DateTime _autoFollowResumeAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastGpsCameraDriveAt = DateTime.fromMillisecondsSinceEpoch(0);

  // ── Telemetry V2 (Garmin-Level metrics) ────────────────────────────────────
  double _distanceTravelled = 0.0;
  double _currentSpeed = 0.0;
  double _avgSpeed = 0.0;
  double _maxSpeed = 0.0;
  double _altitude = 0.0;
  String _gpsQuality = 'Weak';
  bool _isFallingBehind = false;
  Position? _prevPosition;

  // ── SOS ───────────────────────────────────────────────────────────────────
  Map<String, dynamic>? _activeAlert;
  String _lastAlertKey = '';
  Timer? _alertDismissTimer;
  late AnimationController _sosPulseController;
  List<Map<String, String>> _emergencyContacts = const <Map<String, String>>[];

  /// True between sending my own SOS and standing it down.
  ///
  /// The SOS button used to fire on a single tap and confirm with a two-second
  /// toast, so on a solo ride there was nothing left on screen a moment later
  /// and the button looked broken. This flag keeps the button visibly latched
  /// until the rider says they are safe.
  bool _sosActive = false;
  bool _sosBusy = false;
  bool _hostAcknowledgedActiveSos = false;
  bool _groupAlertedActiveSos = false;

  /// When my own SOS overlay was raised locally.
  ///
  /// The insert comes back to this device through the same realtime channel as
  /// everyone else's, so without this the echo would re-open an overlay the
  /// sender had already acknowledged.
  DateTime? _ownSosShownAt;

  // ── Ride timer ─────────────────────────────────────────────────────────────
  int _secondsElapsed = 0;
  bool _recordingPaused = false;
  bool _autoPause = false;
  bool _backgroundLocationGranted = false;
  bool _endingRide = false;
  bool _showRecordedTrail = true;

  void _showRouteOverview() {
    _autoFollowResumeAt = DateTime.now().add(const Duration(seconds: 20));
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: _routePoints,
        padding: const EdgeInsets.fromLTRB(36, 96, 70, 170),
        maxZoom: 16,
      ),
    );
  }

  void _toggleRecording() {
    setState(() {
      _recordingPaused = !_recordingPaused;
      _analyticsEngine.setRecordingPaused(_recordingPaused);
      _prevPosition = null;
    });
  }

  Timer? _rideTimer;

  // ── Route sync ─────────────────────────────────────────────────────────────
  List<LatLng> _routePoints = [];

  /// True when [_routePoints] holds real road geometry rather than the handful
  /// of pit-stop coordinates a host picked.
  bool _hasRoadRoute = false;
  double? _destinationLat;
  double? _destinationLng;
  RideRoute? _rideRoute;
  WeatherSnapshot? _weatherSnapshot;
  DateTime? _lastWeatherAlertAt;
  bool _breakReminderShown = false;

  // ── Own breadcrumb trail ───────────────────────────────────────────────────
  /// Every place this rider has actually been on this ride, in order.
  ///
  /// This is deliberately separate from the per-rider trails in
  /// [GroupRideIntelligence], which are capped at 300 m and are keyed by
  /// presence rows - so a solo rider, or anyone whose group had gone quiet, saw
  /// no trail of their own at all. It is also separate from [_routePoints],
  /// which is the *planned* road route rather than the road actually taken.
  ///
  /// The 5 m gate and the 250 m sanity ceiling mirror
  /// [RideAnalyticsEngine.recordPosition] on purpose, so the orange line drawn
  /// live is the same geometry that ends up on the shared summary image.
  final List<LatLng> _ownTrail = <LatLng>[];

  void _recordOwnTrailPoint(Position pos) {
    final point = LatLng(pos.latitude, pos.longitude);
    if (_ownTrail.isEmpty) {
      _ownTrail.add(point);
      return;
    }
    final meters = const Distance().as(LengthUnit.Meter, _ownTrail.last, point);
    // A jump beyond 250 m between fixes is a GPS glitch, not riding. Drawing it
    // would put a straight line across the map.
    if (meters > 5 && meters < 250) {
      _ownTrail.add(point);
    }
  }

  // ── Tracking active badge animation ───────────────────────────────────────
  late AnimationController _trackingPulse;

  // ── Interpolated positions cache (for smooth markers) ──────────────────────
  /// Maps userId → current smoothly-interpolated LatLng.
  /// Updated by SmoothMarker builders and used to track the animated position.
  final Map<String, LatLng> _interpolatedPositions = {};
  final RiderDistanceCache _distanceCache = RiderDistanceCache();
  final GroupRideIntelligence _groupIntelligence = GroupRideIntelligence();
  GroupRideSnapshot _groupSnapshot = const GroupRideSnapshot(
    riders: <GroupRiderSnapshot>[],
    leaderId: null,
    totalRiders: 0,
    trackingRiders: 0,
    averageSpeedKmh: 0,
    groupSpreadMeters: 0,
    healthRating: GroupHealthRating.needsAttention,
    healthScore: 0,
  );
  late AnimationController _markerFrameController;
  late AnimationController _cameraController;
  VoidCallback? _cameraTickListener;

  // ─────────────────────────────────────────────────────────────────────────
  // LIFECYCLE
  // ─────────────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    unawaited(
      const MethodChannel(
        'com.example.journeysync/foreground_service',
      ).invokeMethod<void>('setKeepScreenOn', {'enabled': true}),
    );
    _analyticsEngine = RideAnalyticsEngine(rideId: widget.rideId);

    _trackingPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _markerFrameController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();

    _cameraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _sosPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    ActiveRideCoordinator.instance.addListener(_onActiveRideSnapshotChanged);
    _realtimeCoordinator.addListener(_onRealtimeChanged);
    _initRideMode();
  }

  Future<void> _initRideMode() async {
    try {
      // ── Load user prefs ──────────────────────────────────────────────────
      final prefs = await SharedPreferences.getInstance();
      _autoPause = prefs.getBool('rideAutoPause') ?? false;
      _currentUserId = (prefs.getString('userId') ?? '').trim();
      _currentUserName = (prefs.getString('userName') ?? 'Rider').trim();
      _currentUserAvatarUrl = (prefs.getString('userAvatarUrl') ?? '').trim();
      _currentBikeName =
          (prefs.getString('userBike') ?? 'No bike added').trim();
      _emergencyContacts = _decodeEmergencyContacts(
        prefs.getStringList('emergencyContacts') ?? const <String>[],
      );

      // The cached session predates avatar caching on some installs, so pull
      // the profile straight from Supabase rather than showing this rider their
      // own initial on the map for the whole ride.
      if (_currentUserAvatarUrl.isEmpty && _currentUserId.isNotEmpty) {
        try {
          final profile = await _rideService.fetchProfileSummary(
            _currentUserId,
          );
          final resolved = profile?.avatarUrl.trim() ?? '';
          if (resolved.isNotEmpty) {
            _currentUserAvatarUrl = resolved;
            await prefs.setString('userAvatarUrl', resolved);
          }
        } catch (e) {
          debugPrint('[RideMode] Could not resolve own avatar: $e');
        }
      }

      // ── Fetch ride data ──────────────────────────────────────────────────
      final ride = await _supabaseService.fetchRideById(widget.rideId);
      if (ride == null) throw Exception('Ride not found');

      _leaderId =
          (ride['host_id'] ??
                  ride['profile_id'] ??
                  ride['creator_id'] ??
                  ride['user_id'] ??
                  '')
              .toString()
              .trim();
      _rideData = ride;
      _subscribeRideStatus();

      // ── Start timer ──────────────────────────────────────────────────────
      _startRideTimer();

      // ── Start GPS position stream (local, for UI position dot) ───────────
      await _startLocalGpsStream();
      await _primeRideWeather();
      await _analyticsEngine.start(weather: _weatherSnapshot);

      // ── Start enriched sync via LiveTrackingService ──────────────────────
      _trackingService.batteryLevelProvider = _getBatteryLevel;
      await _trackingService.startSyncing(
        rideId: widget.rideId,
        userId: _currentUserId,
        userName: _currentUserName,
        bikeName: _currentBikeName,
        isLeader: _leaderId == _currentUserId,
      );
      await ActiveRideCoordinator.instance.attachRide(
        rideId: widget.rideId,
        profileId: _currentUserId,
        profileName: _currentUserName,
        bikeName: _currentBikeName,
        startTracking: false,
      );

      // ── Subscribe to incoming rider positions ────────────────────────────
      _locationStreamSub = _trackingService
          .watchRideLocations(widget.rideId)
          .listen(_onRiderLocationsUpdate);

      // ── Fetch initial route ───────────────────────────────────────────────
      try {
        final routeData = await _rideService.fetchRideRouteMap(widget.rideId);
        if (routeData != null) _onRouteUpdate(routeData);
      } catch (_) {}

      // Resolving the road route needs geocoding and a routing call, so it runs
      // in the background - the map opens immediately and the line drops in when
      // it is ready.
      unawaited(_resolveRoadRoute());

      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        'Error starting ride: $e',
        type: AppToastType.error,
      );
      Navigator.pop(context);
    }
  }

  // ── GPS stream (local display only — tracking service handles upload) ──────
  Future<void> _startLocalGpsStream() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) return;
    _backgroundLocationGranted = permission == LocationPermission.always;

    _gpsStreamSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
      ),
    ).listen((pos) {
      _currentPosition = pos;
      final speedKmh = pos.speed >= 0 ? pos.speed * 3.6 : 0.0;

      if (!_recordingPaused && _prevPosition != null) {
        final distMeters = Geolocator.distanceBetween(
          _prevPosition!.latitude,
          _prevPosition!.longitude,
          pos.latitude,
          pos.longitude,
        );
        if (distMeters > 1 && distMeters < 250) {
          _distanceTravelled += distMeters / 1000.0;
        }
      }

      _currentSpeed = speedKmh;
      if (speedKmh > _maxSpeed) {
        _maxSpeed = speedKmh;
      }

      _avgSpeed =
          _secondsElapsed > 0
              ? (_distanceTravelled / (_secondsElapsed / 3600.0))
              : 0.0;
      _altitude = pos.altitude;

      if (pos.accuracy <= 10) {
        _gpsQuality = 'Strong';
      } else if (pos.accuracy <= 30) {
        _gpsQuality = 'Medium';
      } else {
        _gpsQuality = 'Weak';
      }

      if (!_recordingPaused) {
        _analyticsEngine.recordPosition(pos);
        _recordOwnTrailPoint(pos);
      }
      _maybeShowRideIntelligencePrompts(pos);
      _prevPosition = pos;
      _refreshLocalRiderSnapshot();
      if (!mounted) return;
      setState(() {});

      // Keeps the map under the rider as they move. The camera used to advance
      // only when somebody else's position arrived over realtime, so a solo
      // rider - or anyone whose group had gone quiet - watched their own dot
      // walk off the edge of the screen. _driveCamera still respects the 20s
      // pause after a manual pan and every follow-mode toggle.
      //
      // Throttled because the camera ease runs for 850ms while fixes arrive
      // every 3 metres; restarting the ease on each one only burns frames.
      final now = DateTime.now();
      if (now.difference(_lastGpsCameraDriveAt) >
          const Duration(milliseconds: 450)) {
        _lastGpsCameraDriveAt = now;
        _driveCamera(_riderLocations);
      }
    });
  }

  Future<void> _primeRideWeather() async {
    try {
      _weatherSnapshot = await _weatherService.fetchCurrentWeather(
        latitude: _currentPosition?.latitude,
        longitude: _currentPosition?.longitude,
      );
      final weather = _weatherSnapshot;
      if (weather != null && weather.alerts.isNotEmpty && mounted) {
        _lastWeatherAlertAt = DateTime.now();
        showAppToast(context, weather.alerts.first, type: AppToastType.info);
      }
    } catch (_) {}
  }

  void _maybeShowRideIntelligencePrompts(Position position) {
    final weather = _weatherSnapshot;
    if (weather != null &&
        weather.alerts.isNotEmpty &&
        (_lastWeatherAlertAt == null ||
            DateTime.now().difference(_lastWeatherAlertAt!) >
                const Duration(minutes: 45))) {
      _lastWeatherAlertAt = DateTime.now();
      showAppToast(context, weather.alerts.first, type: AppToastType.info);
    }

    if (!_breakReminderShown &&
        (_secondsElapsed >= 7200 || _distanceTravelled >= 150)) {
      _breakReminderShown = true;
      showAppToast(
        context,
        'Consider taking a short break.',
        type: AppToastType.info,
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CALLBACKS
  // ─────────────────────────────────────────────────────────────────────────

  RiderLocation? _currentRiderLocationFromGps() {
    final pos = _currentPosition;
    if (pos == null || _currentUserId.isEmpty) return null;
    return RiderLocation(
      userId: _currentUserId,
      rideId: widget.rideId,
      latitude: pos.latitude,
      longitude: pos.longitude,
      updatedAt: DateTime.now(),
      userName: _currentUserName,
      bikeName: _currentBikeName,
      isLeader: _leaderId == _currentUserId,
      heading: pos.heading >= 0 ? pos.heading : null,
      speed: pos.speed >= 0 ? pos.speed : null,
      accuracy: pos.accuracy >= 0 ? pos.accuracy : null,
      avatarUrl: _currentUserAvatarUrl,
    );
  }

  List<RiderLocation> _withCurrentRiderLocation(List<RiderLocation> locations) {
    final mine = _currentRiderLocationFromGps();
    if (mine == null) return locations;
    final merged = <RiderLocation>[];
    var inserted = false;
    for (final location in locations) {
      if (location.userId == _currentUserId) {
        merged.add(mine);
        inserted = true;
      } else {
        merged.add(location);
      }
    }
    if (!inserted) merged.add(mine);
    return merged;
  }

  void _refreshLocalRiderSnapshot() {
    if (!mounted || _currentPosition == null) return;
    final effective = _withCurrentRiderLocation(_riderLocations);
    final snapshot = _groupIntelligence.update(
      locations: effective,
      leaderId: _leaderId,
      currentUserId: _currentUserId,
      destination: _getDestinationCoords(),
      sosRiderId: _activeSosRiderId(),
    );
    _riderLocations = effective;
    _groupSnapshot = snapshot;
  }

  void _onRiderLocationsUpdate(List<RiderLocation> locations) {
    if (!mounted) return;
    final effective = _withCurrentRiderLocation(locations);

    // Check our own offline status from the service.
    final nowOffline =
        !_trackingService.isChannelActive && _trackingService.isOffline;

    final snapshot = _groupIntelligence.update(
      locations: effective,
      leaderId: _leaderId,
      currentUserId: _currentUserId,
      destination: _getDestinationCoords(),
      sosRiderId: _activeSosRiderId(),
    );
    final leaderDistances =
        _leaderId == null
            ? const <String, double>{}
            : _distanceCache.update(locations: effective, leaderId: _leaderId!);

    // Calculate falling behind status (>2 km from leader)
    bool isFallingBehind = false;
    if (_leaderId != null && _leaderId != _currentUserId) {
      final cachedDistance = leaderDistances[_currentUserId];
      isFallingBehind = cachedDistance != null && cachedDistance > 2000;
    }

    setState(() {
      _riderLocations = effective;
      _isOffline = nowOffline;
      _isFallingBehind = isFallingBehind;
      _groupSnapshot = snapshot;
    });

    _analyticsEngine.recordGroupSnapshot(snapshot);
    _handleGroupAlerts(snapshot);
    _maybeWarnFollowerDistance(leaderDistances);
    _driveCamera(effective);
    unawaited(_syncRideMemberCallExceptions(effective));
  }

  Future<void> _syncRideMemberCallExceptions(
    List<RiderLocation> locations,
  ) async {
    final ids =
        locations
            .map((location) => location.userId.trim())
            .where((id) => id.isNotEmpty && id != _currentUserId)
            .toSet();
    if (ids.length == _syncedRideMemberIds.length &&
        ids.containsAll(_syncedRideMemberIds)) {
      return;
    }
    _syncedRideMemberIds = ids;
    if (ids.isEmpty) {
      await BikeModeService.instance.updateRideMemberNumbers(const []);
      return;
    }
    try {
      final profiles = await _supabaseService.fetchUsersByIds(ids.toList());
      await BikeModeService.instance.updateRideMemberNumbers(
        profiles.values.map((row) => (row['phone'] ?? '').toString()),
      );
    } catch (error) {
      debugPrint('[RideMode] Could not sync call exceptions: $error');
    }
  }

  void _maybeWarnFollowerDistance(Map<String, double> leaderDistances) {
    if (!_followingLeader || _currentUserId == _leaderId) return;
    final distance = leaderDistances[_currentUserId];
    if (distance == null || distance < 1200) return;
    final now = DateTime.now();
    if (_lastFollowLeaderDistanceToastAt != null &&
        now.difference(_lastFollowLeaderDistanceToastAt!) <
            const Duration(seconds: 60)) {
      return;
    }
    _lastFollowLeaderDistanceToastAt = now;
    if (!mounted) return;
    showAppToast(
      context,
      'Move closer to the host to stay connected.',
      type: AppToastType.info,
    );
  }

  void _onRealtimeChanged() {
    if (!mounted) return;
    final state = _realtimeCoordinator.connectionState;
    final liveTrackingConnected =
        _trackingService.isChannelActive && !_trackingService.isOffline;
    setState(() {
      _isOffline =
          !liveTrackingConnected &&
          (state == RealtimeConnectionState.offline ||
              state == RealtimeConnectionState.reconnecting);
    });
  }

  void _onActiveRideSnapshotChanged() {
    if (!mounted) return;
    final snapshot = ActiveRideCoordinator.instance.snapshot;
    if (snapshot.locations.isNotEmpty) {
      _onRiderLocationsUpdate(snapshot.locations);
    }

    final alert = snapshot.lastAlert;
    if (alert != null) {
      final key = '${alert['id'] ?? ''}:${alert['created_at'] ?? ''}';
      if (key != _lastAlertKey) {
        _lastAlertKey = key;
        _onSosAlert(alert);
      }
    }

    final route = snapshot.route;
    if (route != null) {
      if (_rideRoute != null && route.stops.length > _rideRoute!.stops.length) {
        final newStop = route.stops.last;
        String stopName = newStop.label;
        if (newStop.label.contains(':')) {
          stopName = newStop.label.split(':').sublist(1).join(':').trim();
        }
        showAppToast(
          context,
          "New Pit Stop: $stopName",
          type: AppToastType.success,
        );
      }
      _rideRoute = route;

      final stopsWithCoords =
          route.stops
              .where((stop) => stop.latitude != null && stop.longitude != null)
              .toList();
      final destination =
          stopsWithCoords.isNotEmpty ? stopsWithCoords.last : null;
      _onRouteUpdate({
        'destination_lat': destination?.latitude,
        'destination_lng': destination?.longitude,
        'route_points':
            stopsWithCoords
                .map((stop) => {'lat': stop.latitude, 'lng': stop.longitude})
                .toList(),
      });
    }
  }

  void _driveCamera(List<RiderLocation> locations) {
    if (DateTime.now().isBefore(_autoFollowResumeAt)) return;
    if (_smartAutoMode) {
      if (_groupSnapshot.groupSpreadMeters > 1200 && locations.length > 1) {
        _fitRiders(locations);
        return;
      }
      final leader = _groupSnapshot.leader;
      if (leader != null && leader.speedKmh > 20) {
        _animateCamera(
          center: LatLng(leader.location.latitude, leader.location.longitude),
          zoom: math.max(_mapController.camera.zoom, 15),
          bearing: leader.location.heading,
        );
        return;
      }
    }
    if (_fitGroupMode && locations.length > 1) {
      _fitRiders(locations);
      return;
    }
    if (_followingLeader && _leaderId != null) {
      final leader = locations.where((l) => l.userId == _leaderId).firstOrNull;
      if (leader != null) {
        _animateCamera(
          center: LatLng(leader.latitude, leader.longitude),
          zoom: math.max(_mapController.camera.zoom, 15),
          bearing: leader.heading,
        );
      }
      return;
    }
    if (_followMe && _currentPosition != null) {
      _animateCamera(
        center: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        zoom: math.max(_mapController.camera.zoom, 15),
        bearing:
            _currentPosition!.heading >= 0 ? _currentPosition!.heading : null,
      );
    }
  }

  void _handleGroupAlerts(GroupRideSnapshot snapshot) {
    if (_leaderId != _currentUserId) return;
    final alerts = _groupIntelligence.detectAlerts(snapshot);
    for (final alert in alerts.take(2)) {
      showAppToast(
        context,
        alert.message,
        type:
            alert.type == GroupAlertType.reconnected ||
                    alert.type == GroupAlertType.resumed
                ? AppToastType.success
                : AppToastType.info,
      );
    }
  }

  void _fitRiders(List<RiderLocation> locations) {
    final points = locations
        .map((loc) => LatLng(loc.latitude, loc.longitude))
        .toList(growable: false);
    if (points.length < 2) return;

    final fitted = CameraFit.coordinates(
      coordinates: points,
      padding: const EdgeInsets.fromLTRB(64, 120, 64, 260),
      maxZoom: 15.5,
      minZoom: 5,
    ).fit(_mapController.camera);
    _animateCamera(center: fitted.center, zoom: fitted.zoom);
  }

  void _animateCamera({
    required LatLng center,
    required double zoom,
    double? bearing,
  }) {
    final camera = _mapController.camera;
    final startCenter = camera.center;
    final startZoom = camera.zoom;
    final startBearing = camera.rotation;
    final targetBearing =
        bearing == null
            ? startBearing
            : startBearing + RideEngineCore.headingDelta(startBearing, bearing);
    final distance = const Distance().as(LengthUnit.Meter, startCenter, center);
    if (distance < 2 &&
        (startZoom - zoom).abs() < 0.02 &&
        (startBearing - targetBearing).abs() < 0.5) {
      return;
    }

    final oldListener = _cameraTickListener;
    if (oldListener != null) {
      _cameraController.removeListener(oldListener);
      _cameraTickListener = null;
    }
    _cameraController.stop();
    _cameraController.reset();
    void tick() {
      final t = Curves.easeOutCubic.transform(_cameraController.value);
      final nextCenter = LatLng(
        ui.lerpDouble(startCenter.latitude, center.latitude, t)!,
        ui.lerpDouble(startCenter.longitude, center.longitude, t)!,
      );
      final nextZoom = ui.lerpDouble(startZoom, zoom, t)!;
      final nextBearing = ui.lerpDouble(startBearing, targetBearing, t)!;
      _programmaticCameraMove = true;
      _mapController.moveAndRotate(
        nextCenter,
        nextZoom.clamp(4.0, 18.0),
        nextBearing % 360,
      );
      _programmaticCameraMove = false;
    }

    _cameraTickListener = tick;
    _cameraController
      ..addListener(tick)
      ..forward().whenCompleteOrCancel(() {
        _cameraController.removeListener(tick);
        if (_cameraTickListener == tick) {
          _cameraTickListener = null;
        }
      });
  }

  void _onSosAlert(Map<String, dynamic> alert) {
    if (!mounted) return;

    final fromId =
        (alert['profile_id'] ?? alert['user_id'] ?? '').toString().trim();
    final isMine = fromId.isNotEmpty && fromId == _currentUserId;
    final type = RealtimeCoordinator.alertType(alert);

    // A stand-down row travels the same channel as the SOS it cancels, so it
    // arrives here too. It must clear the overlay, not raise a new one.
    if (RealtimeCoordinator.isSafeAlert(alert)) {
      final activeFrom = _activeSosRiderId();
      if (isMine || activeFrom.isEmpty || activeFrom == fromId) {
        _alertDismissTimer?.cancel();
        setState(() {
          _activeAlert = null;
          if (isMine) _sosActive = false;
          _hostAcknowledgedActiveSos = false;
          _groupAlertedActiveSos = false;
        });
      }
      return;
    }

    if (type == RealtimeCoordinator.alertTypeSosAcknowledged) {
      if (_activeSosRiderId() == fromId || isMine) {
        setState(() => _hostAcknowledgedActiveSos = true);
      }
      return;
    }

    if (type == RealtimeCoordinator.alertTypeGroupAcknowledged) {
      return;
    }

    if (!RealtimeCoordinator.isSosAlert(alert)) return;
    if (type == RealtimeCoordinator.alertTypeSos &&
        !isMine &&
        !_isCurrentUserHost) {
      return;
    }

    // My own alert is already on screen - it is raised the instant the insert
    // returns rather than waiting for this echo. Re-raising it here would undo
    // an acknowledgement I may have already tapped.
    if (isMine &&
        _ownSosShownAt != null &&
        DateTime.now().difference(_ownSosShownAt!) <
            const Duration(seconds: 30)) {
      return;
    }

    HapticFeedback.vibrate();
    Future.delayed(
      const Duration(milliseconds: 300),
      () => HapticFeedback.vibrate(),
    );
    Future.delayed(
      const Duration(milliseconds: 600),
      () => HapticFeedback.vibrate(),
    );
    setState(() {
      _activeAlert = alert;
      if (isMine) _sosActive = true;
      _hostAcknowledgedActiveSos = false;
      _groupAlertedActiveSos = type == RealtimeCoordinator.alertTypeGroupSos;
    });
    _alertDismissTimer?.cancel();
  }

  void _onRouteUpdate(Map<String, dynamic> data) {
    try {
      final destLat = (data['destination_lat'] as num?)?.toDouble();
      final destLng = (data['destination_lng'] as num?)?.toDouble();

      if (destLat != null && destLng != null) {
        _destinationLat = destLat;
        _destinationLng = destLng;
      }

      final List<dynamic>? pointsRaw = data['route_points'];
      if (pointsRaw != null && pointsRaw.isNotEmpty) {
        final incoming =
            pointsRaw
                .map(
                  (p) => LatLng(
                    (p['lat'] as num).toDouble(),
                    (p['lng'] as num).toDouble(),
                  ),
                )
                .toList();
        final isRoadRoute =
            incoming.length >= RideGeometryService.minRoadRoutePoints;

        // A handful of points is a pit-stop list, not a road route. Once real
        // road geometry is on screen, keep it rather than dropping back to a
        // line that cuts straight across the countryside; the destination
        // marker above still moves to wherever the host changed it to.
        if (isRoadRoute || !_hasRoadRoute) {
          _routePoints = incoming;
          _hasRoadRoute = isRoadRoute;
        }
      }
      _analyticsEngine.recordRouteStops(
        _rideRoute?.stops ?? const <RouteStop>[],
      );

      final hasRoute =
          _routePoints.isNotEmpty || (destLat != null && destLng != null);
      setState(() {});

      if (hasRoute && mounted) {
        showAppToast(context, 'Route synchronized!', type: AppToastType.info);
      }
    } catch (e) {
      debugPrint('[RideMode] Route parse error: $e');
    }
  }

  /// Draws the actual road route to the destination.
  ///
  /// `ride_routes.route_points` historically held only the pit-stop coordinates
  /// a host tapped, so the map could offer nothing better than a line straight
  /// across whatever lay in between. This resolves real road geometry and swaps
  /// it in when it lands. The result is written back to the same shared row, so
  /// the first rider to open the ride does the lookup for the whole group.
  ///
  /// Never throws: a ride whose endpoints cannot be resolved simply keeps the
  /// map it already had.
  Future<void> _resolveRoadRoute() async {
    final ride = _rideData;
    if (ride == null) return;

    final geometry = await _geometryService.resolveFor(
      rideId: widget.rideId,
      startLabel: (ride['start_location'] ?? ride['start'] ?? '').toString(),
      endLabel: (ride['end_location'] ?? ride['destination'] ?? '').toString(),
    );
    if (!mounted) return;

    final points = geometry.points;
    // Shorter than what is already drawn means this is the straight-line
    // fallback and the stored pit stops describe the ride better.
    final adoptRoute = points.length > 1 && points.length > _routePoints.length;
    // Only fill a gap here. A destination the host actually pinned outranks a
    // geocoded guess, and overwriting it would put a second pin a few metres
    // from the final pit stop instead of on top of it.
    final destination =
        (_destinationLat == null || _destinationLng == null)
            ? geometry.destination
            : null;
    if (!adoptRoute && destination == null) return;

    setState(() {
      if (adoptRoute) {
        _routePoints = points;
        _hasRoadRoute = points.length >= RideGeometryService.minRoadRoutePoints;
      }
      if (destination != null) {
        _destinationLat = destination.latitude;
        _destinationLng = destination.longitude;
      }
    });
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ACTIONS
  // ─────────────────────────────────────────────────────────────────────────

  void _startRideTimer() {
    _rideTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          !_recordingPaused &&
          !(_autoPause && _currentPosition != null && _currentSpeed < 2)) {
        setState(() => _secondsElapsed++);
      }
    });
  }

  Future<int?> _getBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return null;
    }
  }

  /// Number of other riders currently live on this ride.
  ///
  /// [_riderLocations] may or may not contain my own row depending on which
  /// sync landed last, so exclude it explicitly rather than subtracting one.
  int get _otherRiderCount =>
      _riderLocations.where((r) => r.userId != _currentUserId).length;

  /// The SOS button's single entry point: raise an alert, or stand down one that
  /// is already live.
  Future<void> _onSosPressed() async {
    if (_sosBusy) return;
    if (_sosActive) {
      await _standDownSOS();
      return;
    }

    final category = await _chooseAssistanceCategory();
    if (category == null || !mounted) return;
    final others = _otherRiderCount;
    final position = _currentPosition;
    final confirmed = await pushAppRoute<bool>(
      context,
      Builder(
        builder:
            (pageContext) => Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                title: const Text('Emergency assistance'),
                centerTitle: true,
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: .15),
                        border: Border.all(color: AppColors.error),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const CircleAvatar(
                              radius: 32,
                              backgroundColor: AppColors.error,
                              child: Icon(
                                Icons.sos_rounded,
                                size: 32,
                                color: AppColors.textOnDark,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Emergency SOS',
                              style: AppTypography.headlineLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              others > 0
                                  ? 'Share your location with riders on this ride.'
                                  : 'No other rider is currently live on this ride.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    PremiumCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current location',
                            style: AppTypography.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            position == null
                                ? 'Waiting for a GPS fix'
                                : '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}',
                          ),
                          const Divider(),
                          Text(
                            '${_rideData?['title'] ?? 'Current ride'} · ${category.label}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(pageContext, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: AppColors.textOnDark,
                        minimumSize: const Size(0, 56),
                      ),
                      icon: const Icon(Icons.campaign_outlined),
                      label: const Text('Send SOS alert to group'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _callNumber('112'),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Call emergency services'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(pageContext, false),
                      child: const Text('Cancel and return to ride'),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
    if (confirmed != true || !mounted || _sosBusy || _sosActive) return;
    await _triggerSOS(category);
  }

  Future<AssistanceCategory?> _chooseAssistanceCategory() {
    return showAppBottomSheet<AssistanceCategory>(
      context,
      builder:
          (sheetContext) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Get Help',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose what you need. Your selection and latest location are '
                  'shared with riders in this ride.',
                ),
                const SizedBox(height: 16),
                for (final category in AssistanceCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      leading: Icon(
                        _assistanceIcon(category),
                        color: Colors.red,
                      ),
                      title: Text(
                        category.label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(sheetContext, category),
                    ),
                  ),
                const Divider(height: 24),
                OutlinedButton.icon(
                  onPressed:
                      () => launchUrl(
                        Uri(scheme: 'tel', path: '112'),
                        mode: LaunchMode.externalApplication,
                      ),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Call emergency services'),
                ),
                const SizedBox(height: 8),
                const Text(
                  '112 is India\'s pan-India emergency response number. A '
                  'JourneySync help alert is not the same as calling 112.',
                  style: TextStyle(fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
    );
  }

  IconData _assistanceIcon(AssistanceCategory category) => switch (category) {
    AssistanceCategory.medical => Icons.medical_services_rounded,
    AssistanceCategory.breakdown => Icons.build_rounded,
    AssistanceCategory.separated => Icons.person_search_rounded,
    AssistanceCategory.general => Icons.support_rounded,
  };

  Future<void> _triggerSOS(AssistanceCategory category) async {
    unawaited(HapticFeedback.heavyImpact());
    setState(() => _sosBusy = true);
    try {
      _trackingService.setEmergencySync(true);
      _analyticsEngine.recordSos();
      final alert = await _realtimeCoordinator.triggerSOS(
        rideId: widget.rideId,
        profileId: _currentUserId,
        profileName: _currentUserName,
        avatarUrl: _currentUserAvatarUrl,
        latitude: _currentPosition?.latitude,
        longitude: _currentPosition?.longitude,
        broadcastToGroup: _leaderId == _currentUserId,
        category: category,
      );
      await _realtimeCoordinator.updateMyPresence(
        profileId: _currentUserId,
        status: RiderPresenceStatus.sos,
        currentRideId: widget.rideId,
      );
      if (!mounted) return;
      setState(() {
        _sosBusy = false;
        _sosActive = true;
        _groupAlertedActiveSos =
            RealtimeCoordinator.alertType(alert) ==
            RealtimeCoordinator.alertTypeGroupSos;
      });
      // Raise my own alert card straight away. Waiting for the realtime echo
      // meant that a rider alone on a ride - or on a weak connection - saw a
      // toast vanish and nothing else, which is why this button read as dead.
      // The card carries the emergency call buttons, so it is the useful part.
      _ownSosShownAt = DateTime.now();
      _alertDismissTimer?.cancel();
      setState(() => _activeAlert = alert);
    } catch (e) {
      // Emergency sync was switched on before the insert was attempted. Leaving
      // it on after a failure would keep uploading at the fast emergency
      // interval - draining the battery of someone who may actually need it -
      // while the UI shows no active alert and so offers no way to stand down.
      _trackingService.setEmergencySync(false);
      if (!mounted) return;
      setState(() => _sosBusy = false);
      showAppToast(
        context,
        'Could not send the help alert. Please try again.',
        type: AppToastType.error,
      );
    }
  }

  /// Cancels my own live SOS and tells the rest of the ride I am safe.
  Future<void> _standDownSOS() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Mark yourself safe?',
      message:
          'This clears your Get Help alert for everyone on the ride. Only do this if you '
          'no longer need help.',
      confirmLabel: "I'm safe",
      cancelLabel: 'Keep alert on',
    );
    if (confirmed != true) return;

    setState(() => _sosBusy = true);
    try {
      await _realtimeCoordinator.clearSOS(
        rideId: widget.rideId,
        profileId: _currentUserId,
        profileName: _currentUserName,
        avatarUrl: _currentUserAvatarUrl,
        latitude: _currentPosition?.latitude,
        longitude: _currentPosition?.longitude,
      );
      // Emergency sync burns battery on a much faster upload interval, so it
      // has to come back down with the alert.
      _trackingService.setEmergencySync(false);
      await _realtimeCoordinator.updateMyPresence(
        profileId: _currentUserId,
        status: RiderPresenceStatus.tracking,
        currentRideId: widget.rideId,
      );
      if (!mounted) return;
      _alertDismissTimer?.cancel();
      _ownSosShownAt = null;
      setState(() {
        _sosBusy = false;
        _sosActive = false;
        _activeAlert = null;
        _hostAcknowledgedActiveSos = false;
        _groupAlertedActiveSos = false;
      });
      showAppToast(
        context,
        'Help alert cleared. Riders have been told you are safe.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sosBusy = false);
      showAppToast(
        context,
        'Could not clear the help alert. Your alert is still live.',
        type: AppToastType.error,
      );
    }
  }

  void _showRidersSheet() {
    final riders = [..._riderLocations];
    if (!riders.any((rider) => rider.userId == _currentUserId) &&
        _currentPosition != null) {
      riders.insert(
        0,
        RiderLocation(
          userId: _currentUserId,
          rideId: widget.rideId,
          latitude: _currentPosition!.latitude,
          longitude: _currentPosition!.longitude,
          updatedAt: DateTime.now(),
          userName: _currentUserName,
          bikeName: _currentBikeName,
          isLeader: _leaderId == _currentUserId,
          heading:
              _currentPosition!.heading >= 0 ? _currentPosition!.heading : null,
          speed: _currentSpeed / 3.6,
          accuracy:
              _currentPosition!.accuracy >= 0
                  ? _currentPosition!.accuracy
                  : null,
          avatarUrl: _currentUserAvatarUrl,
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(26),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Text(
                      'Live Riders',
                      style: AppTypography.headlineSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (riders.isEmpty)
                      Text(
                        'No riders are broadcasting yet.',
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      ...riders.map((rider) {
                        final isYou = rider.userId == _currentUserId;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundImage:
                                rider.avatarUrl?.trim().isNotEmpty == true
                                    ? NetworkImage(rider.avatarUrl!.trim())
                                    : null,
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.12,
                            ),
                            child:
                                rider.avatarUrl?.trim().isNotEmpty == true
                                    ? null
                                    : Text(
                                      (isYou
                                              ? 'Y'
                                              : rider.userName.trim().isEmpty
                                              ? 'R'
                                              : rider.userName.trim()[0])
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                          ),
                          title: Text(
                            isYou ? 'You' : rider.userName,
                            style: AppTypography.titleMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            rider.bikeName,
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.my_location_rounded),
                            color: AppColors.primary,
                            onPressed: () {
                              Navigator.pop(context);
                              _animateCamera(
                                center: LatLng(rider.latitude, rider.longitude),
                                zoom: 16,
                                bearing: rider.heading,
                              );
                            },
                          ),
                        );
                      }),
                    if (riders.length > 1) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _autoFollowResumeAt =
                                DateTime.fromMillisecondsSinceEpoch(0);
                            setState(() {
                              _fitGroupMode = true;
                              _followMe = false;
                              _followingLeader = false;
                              _smartAutoMode = false;
                            });
                            _fitRiders(riders);
                          },
                          icon: const Icon(Icons.groups_rounded),
                          label: const Text('Fit all riders on map'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  LatLng? _getDestinationCoords() {
    if (_destinationLat != null && _destinationLng != null) {
      return LatLng(_destinationLat!, _destinationLng!);
    }
    final ride = _rideData;
    if (ride == null) return null;
    final dest = ride['end_location'] ?? ride['destination'];
    if (dest is String) {
      final parts = dest.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0].trim());
        final lng = double.tryParse(parts[1].trim());
        if (lat != null && lng != null) return LatLng(lat, lng);
      }
    }
    if (_routePoints.isNotEmpty) return _routePoints.last;
    return null;
  }

  Future<void> _addPitStop(
    String type,
    String name,
    double lat,
    double lng,
  ) async {
    if (_rideData == null) return;
    if (_leaderId != _currentUserId) {
      if (!mounted) return;
      showAppToast(
        context,
        'Only the host can add pit stops.',
        type: AppToastType.info,
      );
      return;
    }

    final currentStops = _rideRoute?.stops ?? <RouteStop>[];

    final newStop = RouteStop(
      label: "$type: $name",
      latitude: lat,
      longitude: lng,
      order: currentStops.length + 1,
    );

    final updatedStops = [...currentStops, newStop];

    try {
      final startLabel = _rideData?['start_location']?.toString() ?? "Start";
      final endLabel = _rideData?['end_location']?.toString() ?? "Destination";

      await _supabaseService.saveRideRoute(
        rideId: widget.rideId,
        hostId: _leaderId ?? _currentUserId,
        startLabel: startLabel,
        endLabel: endLabel,
        stops: updatedStops,
      );

      // Trigger local state update
      await ActiveRideCoordinator.instance.refreshRoute();

      if (mounted) {
        showAppToast(
          context,
          "Pit stop added: $name",
          type: AppToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          "Failed to add pit stop: $e",
          type: AppToastType.error,
        );
      }
    }
  }

  Future<void> _endRide() async {
    if (_endingRide) return;
    if (_currentSpeed > 5) {
      showAppToast(
        context,
        'Stop safely before ending the ride.',
        type: AppToastType.info,
      );
      return;
    }
    if (_leaderId != _currentUserId) {
      showAppToast(
        context,
        'Only the host can end the ride session.',
        type: AppToastType.info,
      );
      return;
    }

    _endingRide = true;
    try {
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'End Ride?',
        message: 'This will stop tracking and complete your journey.',
        confirmLabel: 'End Ride',
        cancelLabel: 'Cancel',
        destructive: true,
      );

      if (confirmed != true || !mounted) return;

      final destination =
          (_rideData?['end_location'] ?? _rideData?['destination'] ?? '')
              .toString();
      final analytics = await _analyticsEngine.complete(
        destination: destination,
      );
      await _trackingService.stopSyncing();
      await _rideService.finishRide(widget.rideId);
      await _trackingService.clearLiveLocation(
        rideId: widget.rideId,
        userId: _currentUserId,
      );
      await ActiveRideCoordinator.instance.markCompleted();
      NotificationService.instance
          .showLocal(
            title: 'Ride summary ready',
            body:
                'Ride Score: ${analytics.rideScore} ${RideAnalyticsEngine.scoreLabelText(analytics.scoreLabel)}',
          )
          .ignore();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        buildAppRoute(RideSummaryScreen(rideId: widget.rideId)),
      );
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, 'Error ending ride: $e', type: AppToastType.error);
    } finally {
      _endingRide = false;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // DISPOSE
  // ─────────────────────────────────────────────────────────────────────────

  @override
  void dispose() {
    unawaited(BikeModeService.instance.updateRideMemberNumbers(const []));
    unawaited(
      const MethodChannel(
        'com.example.journeysync/foreground_service',
      ).invokeMethod<void>('setKeepScreenOn', {'enabled': false}),
    );
    _rideTimer?.cancel();
    _alertDismissTimer?.cancel();
    _trackingPulse.dispose();
    _markerFrameController.dispose();
    _cameraController.dispose();
    _sosPulseController.dispose();
    _locationStreamSub?.cancel();
    _gpsStreamSub?.cancel();
    _rideStatusChannel?.unsubscribe();
    ActiveRideCoordinator.instance.removeListener(_onActiveRideSnapshotChanged);
    _realtimeCoordinator.removeListener(_onRealtimeChanged);
    _distanceCache.clear();
    _groupIntelligence.clear();
    // Note: _trackingService.dispose() is NOT called here because the user
    // might minimize the app and come back. Call stopSyncing() + clearLiveLocation()
    // only on intentional ride end. The service auto-reconnects.
    super.dispose();
  }

  void _subscribeRideStatus() {
    _rideStatusChannel?.unsubscribe();
    _rideStatusChannel = Supabase.instance.client.channel(
      'ride:${widget.rideId}:status',
    );
    _rideStatusChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'rides',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.rideId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final status = (row['status'] ?? '').toString().toLowerCase();
            if (status == 'completed' || status == 'ended') {
              unawaited(_handleRemoteRideCompleted());
            }
          },
        )
        .subscribe();
  }

  Future<void> _handleRemoteRideCompleted() async {
    if (_handlingRemoteRideCompletion) return;
    _handlingRemoteRideCompletion = true;
    try {
      final destination =
          (_rideData?['end_location'] ?? _rideData?['destination'] ?? '')
              .toString();
      try {
        await _analyticsEngine.complete(destination: destination);
      } catch (_) {}
      await _trackingService.stopSyncing();
      if (_currentUserId.isNotEmpty) {
        await _trackingService.clearLiveLocation(
          rideId: widget.rideId,
          userId: _currentUserId,
        );
      }
      await ActiveRideCoordinator.instance.markCompleted();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        buildAppRoute(RideSummaryScreen(rideId: widget.rideId)),
      );
    } finally {
      _handlingRemoteRideCompletion = false;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: RideLoadingIndicator(
            label: 'Starting live ride...',
            color: AppColors.primary,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // ── MAP LAYER ────────────────────────────────────────────────────
          _buildMap(),
          if (_currentPosition != null ||
              _routePoints.isNotEmpty ||
              _getDestinationCoords() != null)
            Positioned(
              left: 16,
              bottom: 192 + MediaQuery.paddingOf(context).bottom,
              child: const OpenStreetMapCredit(),
            ),

          // ── SOS OVERLAY ──────────────────────────────────────────────────

          // ── TOP HUD ──────────────────────────────────────────────────────
          SafeArea(child: _buildTopHUD()),

          // ── FALLING BEHIND WARNING ────────────────────────────────────────
          if (_isFallingBehind)
            Positioned(
              top: 110,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.orangeAccent.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Group gap detected',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Do not speed up to close the gap. Regroup at a safe stop.',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── FLOATING MAP CONTROLS ─────────────────────────────────────────
          Positioned(
            right: 20,
            bottom: 192 + MediaQuery.paddingOf(context).bottom,
            child: Flex(
              direction:
                  MediaQuery.sizeOf(context).height < 560
                      ? Axis.horizontal
                      : Axis.vertical,
              spacing: 8,
              mainAxisSize: MainAxisSize.min,
              children: [
                _CircleButton(
                  icon: Icons.layers_outlined,
                  tooltip:
                      _showRecordedTrail
                          ? 'Hide recorded trail'
                          : 'Show recorded trail',
                  color: AppColors.textPrimary,
                  onTap:
                      () => setState(
                        () => _showRecordedTrail = !_showRecordedTrail,
                      ),
                ),
                _CircleButton(
                  icon: Icons.route_outlined,
                  tooltip: 'Route overview',
                  color: AppColors.textPrimary,
                  onTap: _routePoints.length > 1 ? _showRouteOverview : null,
                ),
                _CircleButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Recenter map',
                  color: AppColors.primary,
                  // Greyed out until there is a fix to centre on, rather than
                  // looking live and then doing nothing.
                  onTap:
                      _currentPosition == null
                          ? null
                          : () {
                            // Tapping recenter is an explicit ask to be
                            // followed again, so it ends the pause a manual pan
                            // started - otherwise the camera would snap here
                            // once and then sit still for the remainder of
                            // those 20 seconds.
                            _autoFollowResumeAt =
                                DateTime.fromMillisecondsSinceEpoch(0);
                            _animateCamera(
                              center: LatLng(
                                _currentPosition!.latitude,
                                _currentPosition!.longitude,
                              ),
                              zoom: 15,
                              bearing:
                                  _currentPosition!.heading >= 0
                                      ? _currentPosition!.heading
                                      : null,
                            );
                            setState(() {
                              _followMe = true;
                              _followingLeader = false;
                              _fitGroupMode = false;
                              _smartAutoMode = false;
                            });
                          },
                ),
                // Riders. The badge carries the live count so the button says
                // something before it is even tapped.
                _CircleButton(
                  icon: Icons.groups_rounded,
                  tooltip: 'View group riders',
                  color: AppColors.primary,
                  badgeCount: _otherRiderCount,
                  onTap: _showRidersSheet,
                ),
              ],
            ),
          ),

          // ── REALTIME HUD ──────────────────────────────────────────────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: RealtimeRideHUD(
              riderLocations: _riderLocations,
              groupSnapshot: _groupSnapshot,
              currentUserId: _currentUserId,
              leaderId: _leaderId,
              secondsElapsed: _secondsElapsed,
              distanceTravelled: _distanceTravelled,
              currentSpeed: _currentSpeed,
              avgSpeed: _avgSpeed,
              maxSpeed: _maxSpeed,
              altitude: _altitude,
              gpsQuality: _gpsQuality,
              isOffline: _isOffline,
              followingLeader: _followingLeader,
              onFollowLeaderToggled: (val) {
                // Choosing a follow mode overrides the pause a manual pan left
                // behind, the same way the recenter button does.
                _autoFollowResumeAt = DateTime.fromMillisecondsSinceEpoch(0);
                setState(() {
                  _followingLeader = val;
                  _followMe = !val;
                  _fitGroupMode = false;
                  _smartAutoMode = false;
                });
              },
              onEndRide: _endRide,
              onTogglePause: _toggleRecording,
              onSos: _onSosPressed,
              isPaused: _recordingPaused,
              sosActive: _sosActive,
              gpsAccuracy: _currentPosition?.accuracy,
              canEndRide: _leaderId == _currentUserId,
              currentLatitude: _currentPosition?.latitude,
              currentLongitude: _currentPosition?.longitude,
              pitStops: _rideRoute?.stops ?? <RouteStop>[],
              onAddPitStop: _addPitStop,
            ),
          ),
          if (_activeAlert != null) _buildSOSOverlay(),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // MAP
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildMap() {
    final initialCenter =
        _currentPosition != null
            ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
            : (_routePoints.firstOrNull ?? _getDestinationCoords());
    if (initialCenter == null) {
      return const Center(child: Text('Waiting for a GPS fix or ride route.'));
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: initialCenter,
        initialZoom: 15.0,
        onPositionChanged: (_, hasGesture) {
          if (!hasGesture || _programmaticCameraMove) return;
          _autoFollowResumeAt = DateTime.now().add(const Duration(seconds: 20));
          if (_followMe ||
              _followingLeader ||
              _fitGroupMode ||
              _smartAutoMode) {
            setState(() {
              _followMe = false;
              _followingLeader = false;
              _fitGroupMode = false;
              _smartAutoMode = false;
            });
          }
        },
      ),
      children: [
        // Tile layer
        openStreetMapTiles(),
        // Route polyline
        PolylineLayer(polylines: _buildPolylines()),
        if (_showRecordedTrail)
          PolylineLayer(polylines: _buildTrailPolylines()),
        // Markers
        AnimatedBuilder(
          animation: _markerFrameController,
          builder: (context, _) => _buildMarkerLayer(),
        ),
      ],
    );
  }

  List<Polyline> _buildPolylines() {
    final polylines = <Polyline>[];

    if (_routePoints.isNotEmpty) {
      final splitIndex = _nearestRoutePointIndex();
      final completed =
          splitIndex > 0 ? _routePoints.take(splitIndex + 1).toList() : null;
      final upcoming = _routePoints.skip(math.max(0, splitIndex)).toList();

      if (completed != null && completed.length > 1) {
        polylines.add(
          Polyline(
            points: completed,
            strokeWidth: 4.0,
            color: const Color(0xFF64748B).withValues(alpha: 0.36),
          ),
        );
      }
      if (upcoming.length > 1) {
        // Google Maps' navigation blue, with a white casing so the line stays
        // legible over dark tiles, parks and water.
        polylines.add(
          Polyline(
            points: upcoming,
            strokeWidth: 5.0,
            color: AppColors.routeBlue,
            borderColor: Colors.white.withValues(alpha: 0.85),
            borderStrokeWidth: 2,
          ),
        );
      }
    } else if (_destinationLat != null &&
        _destinationLng != null &&
        _currentPosition != null) {
      // Nothing resolved yet, so point at the destination. Deliberately faint:
      // it shows the direction, not a route anyone should follow.
      polylines.add(
        Polyline(
          points: [
            LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
            LatLng(_destinationLat!, _destinationLng!),
          ],
          strokeWidth: 4.0,
          color: AppColors.routeBlue.withValues(alpha: 0.45),
        ),
      );
    }

    return polylines;
  }

  List<Polyline> _buildTrailPolylines() {
    final polylines = <Polyline>[];
    for (final rider in _groupSnapshot.riders) {
      final trail = rider.trail;
      if (trail.length < 2) continue;
      // Other riders' recent tails, kept faint and cool-toned so the rider's
      // own orange breadcrumb below is unmistakably theirs. The leader used to
      // be drawn in orange too, which now reads as "this is you".
      polylines.add(
        Polyline(
          points: trail,
          strokeWidth:
              rider.location.userId == _leaderId || rider.location.isLeader
                  ? 4
                  : 3,
          color: AppColors.routeBlue.withValues(alpha: 0.28),
        ),
      );
    }

    // Drawn last so it sits above every other trail: the road actually ridden,
    // in brand orange, distinct from the blue planned route.
    if (_ownTrail.length > 1) {
      polylines.add(
        Polyline(
          points: _ownTrail,
          strokeWidth: 5,
          color: AppColors.primary,
          borderColor: Colors.white.withValues(alpha: 0.75),
          borderStrokeWidth: 1.5,
        ),
      );
    }

    return polylines;
  }

  int _nearestRoutePointIndex() {
    if (_routePoints.isEmpty || _currentPosition == null) return 0;
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    final current = LatLng(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
    );
    for (var i = 0; i < _routePoints.length; i++) {
      final distance = const Distance().as(
        LengthUnit.Meter,
        current,
        _routePoints[i],
      );
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestIndex = i;
      }
    }
    return nearestIndex;
  }

  Widget _buildMarkerLayer() {
    final markers = <Marker>[];

    // ── Destination marker ───────────────────────────────────────────────
    if (_destinationLat != null && _destinationLng != null) {
      markers.add(
        Marker(
          key: const ValueKey('destination'),
          point: LatLng(_destinationLat!, _destinationLng!),
          width: 60,
          height: 80,
          child: DestinationMarker(
            label: (_rideData?['title'] ?? 'Destination').toString(),
          ),
        ),
      );
    }

    // ── Pit stop markers ──────────────────────────────────────────────────
    if (_rideRoute != null) {
      for (final stop in _rideRoute!.stops) {
        if (stop.latitude != null && stop.longitude != null) {
          final isDest =
              _destinationLat != null &&
              _destinationLng != null &&
              (stop.latitude! - _destinationLat!).abs() < 0.0001 &&
              (stop.longitude! - _destinationLng!).abs() < 0.0001;
          if (isDest) continue;

          String type = 'tea';
          String name = stop.label;
          if (stop.label.contains(':')) {
            final parts = stop.label.split(':');
            type = parts[0].trim().toLowerCase();
            name = parts.sublist(1).join(':').trim();
          }

          IconData icon = Icons.local_cafe_rounded;
          Color color = Colors.brown;
          if (type == 'tea') {
            icon = Icons.local_cafe_rounded;
            color = Colors.brown;
          } else if (type == 'fuel') {
            icon = Icons.local_gas_station_rounded;
            color = Colors.amber.shade700;
          } else if (type == 'food') {
            icon = Icons.restaurant_rounded;
            color = Colors.red;
          } else if (type == 'rest') {
            icon = Icons.airline_seat_flat_rounded;
            color = Colors.blue;
          }

          markers.add(
            Marker(
              key: ValueKey('pitstop_${stop.order}_${stop.latitude}'),
              point: LatLng(stop.latitude!, stop.longitude!),
              width: 50,
              height: 50,
              child: GestureDetector(
                onTap: () {
                  showAppToast(
                    context,
                    "${type.toUpperCase()} Stop: $name",
                    type: AppToastType.info,
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                    boxShadow: AppShadows.sm,
                  ),
                  child: Center(child: Icon(icon, color: color, size: 20)),
                ),
              ),
            ),
          );
        }
      }
    }

    // ── Current user marker (always show, from GPS stream) ────────────────
    if (_currentPosition != null) {
      // Only show separate current-user dot if they're NOT in the live list yet
      final inLiveList = _riderLocations.any((l) => l.userId == _currentUserId);
      if (!inLiveList) {
        markers.add(
          Marker(
            key: ValueKey('current_user_dot_$_currentUserId'),
            point: LatLng(
              _currentPosition!.latitude,
              _currentPosition!.longitude,
            ),
            width: 86,
            height: 104,
            child: RiderMarker(
              location: RiderLocation(
                userId: _currentUserId,
                rideId: widget.rideId,
                latitude: _currentPosition!.latitude,
                longitude: _currentPosition!.longitude,
                updatedAt: DateTime.now(),
                userName: _currentUserName,
                bikeName: _currentBikeName,
                isLeader: _leaderId == _currentUserId,
                heading:
                    _currentPosition!.heading >= 0
                        ? _currentPosition!.heading
                        : null,
                speed: _currentSpeed / 3.6,
                accuracy:
                    _currentPosition!.accuracy >= 0
                        ? _currentPosition!.accuracy
                        : null,
                avatarUrl: _currentUserAvatarUrl,
              ),
              isCurrentUser: true,
              status:
                  _isOffline
                      ? RiderLiveStatus.offline
                      : _currentSpeed > 1
                      ? RiderLiveStatus.moving
                      : RiderLiveStatus.stopped,
              detailLabel: 'You',
            ),
          ),
        );
      }
    }

    // ── Live rider markers ─────────────────────────────────────────────────
    for (final loc in _riderLocations) {
      final isCurrentUser = loc.userId == _currentUserId;
      final isLeader = loc.userId == _leaderId || loc.isLeader;
      final status = RideEngineCore.statusFor(
        loc,
        isLeader: isLeader,
        hasSos: _isSosRider(loc.userId),
      );

      // My own synced row can arrive before the tracking service has finished
      // its avatar backfill, and I already know my own photo. Without this my
      // marker would drop to an initial for the first few seconds of every ride.
      final display =
          isCurrentUser &&
                  (loc.avatarUrl ?? '').trim().isEmpty &&
                  _currentUserAvatarUrl.isNotEmpty
              ? loc.copyWith(avatarUrl: _currentUserAvatarUrl)
              : loc;

      markers.add(
        _buildAnimatedRiderMarker(
          location: display,
          isCurrentUser: isCurrentUser,
          isLeader: isLeader,
          status: status,
        ),
      );
    }

    return MarkerLayer(markers: markers);
  }

  /// Builds a single rider marker that uses SmoothMarker for interpolation.
  ///
  /// Because flutter_map requires [Marker.point] to be set at construction
  /// time, we use a StatefulWidget approach: the SmoothMarker's builder
  /// callback receives the interpolated LatLng and we update our cache.
  /// The outer Marker.point is set to the *current interpolated* position
  /// stored in [_interpolatedPositions] so the marker renders at the right
  /// place without rebuilding the entire map.
  Marker _buildAnimatedRiderMarker({
    required RiderLocation location,
    required bool isCurrentUser,
    required bool isLeader,
    required RiderLiveStatus status,
  }) {
    // Use the latest known interpolated position for the marker's point,
    // falling back to the raw GPS position for new riders.
    final displayPos =
        _interpolatedPositions[location.userId] ??
        LatLng(location.latitude, location.longitude);

    return Marker(
      key: ValueKey('rider_${location.userId}'),
      point: displayPos,
      width: isLeader ? 100 : 80,
      height: isLeader ? 120 : 100,
      child: _AnimatedRiderMarkerWidget(
        location: location,
        isCurrentUser: isCurrentUser,
        isLeader: isLeader,
        status: status,
        detailLabel: _markerLabelFor(location.userId),
        onPositionUpdate: (interpolated) {
          // Store the interpolated position so future [Marker.point] is correct.
          _interpolatedPositions[location.userId] = interpolated;
        },
      ),
    );
  }

  bool _isSosRider(String userId) {
    final alertProfileId = _activeSosRiderId();
    return alertProfileId.isNotEmpty && alertProfileId == userId;
  }

  String _activeSosRiderId() {
    return (_activeAlert?['profile_id'] ?? _activeAlert?['user_id'] ?? '')
        .toString()
        .trim();
  }

  String? _markerLabelFor(String userId) {
    final rider = _groupSnapshot.riderFor(userId);
    if (rider == null) return null;
    final name =
        userId == _currentUserId ? 'You' : rider.location.userName.trim();
    if (rider.location.userId == _leaderId || rider.location.isLeader) {
      return '$name • Leader';
    }
    final distance = GroupRideIntelligence.formatDistance(
      rider.distanceFromLeaderMeters,
    );
    final relation =
        rider.leaderRelation == 'with group'
            ? 'with group'
            : '${rider.leaderRelation} $distance';
    return '$name • $relation';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HUD WIDGETS
  // ─────────────────────────────────────────────────────────────────────────

  /// Riders currently broadcasting a position, counting the local rider.
  ///
  /// The stream only carries rows that have reached `live_locations`, so the
  /// local rider is absent from it until the first upsert round-trips - and
  /// stays absent if that upsert never lands, whether the phone is offline or
  /// RLS rejected it. Counting self from the GPS fix instead is what stops this
  /// reading "0 LIVE" to somebody who is plainly out riding.
  int get _liveRiderCount {
    final others =
        _riderLocations.where((l) => l.userId != _currentUserId).length;
    final selfIsLive =
        _currentPosition != null ||
        _riderLocations.any((l) => l.userId == _currentUserId);
    return others + (selfIsLive ? 1 : 0);
  }

  Widget _buildTopHUD() {
    final liveCount = _liveRiderCount;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // The connection state is the only status chip up here now. The old
          // "LIVE RIDE" pill said nothing the screen did not already make
          // obvious, and stacking it above this bar left three chips competing
          // to announce the same thing.
          //
          // Both chips scale down rather than overflow, so a large system text
          // size cannot push a yellow-and-black stripe across the map.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedBuilder(
                animation: _realtimeCoordinator,
                builder:
                    (context, _) => ConnectionStatusBar(
                      compact: true,
                      state:
                          _isOffline
                              ? RealtimeConnectionState.reconnecting
                              : _realtimeCoordinator.connectionState,
                    ),
              ),
            ),
          ),

          // Live riders count + tracking dot
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.filledTonal(
                tooltip: 'Ride settings',
                onPressed: () async {
                  final result = await Navigator.push<String>(
                    context,
                    buildAppRoute(
                      ActiveRideSettingsScreen(
                        rideId: widget.rideId,
                        paused: _recordingPaused,
                        backgroundTracking: _backgroundLocationGranted,
                        onTogglePause: _toggleRecording,
                        onFinish: _leaderId == _currentUserId ? _endRide : null,
                        onAutoPauseChanged: (value) => _autoPause = value,
                      ),
                    ),
                  );
                  if (result == 'ended' && mounted) {
                    await _handleRemoteRideCompleted();
                  }
                },
                icon: const Icon(Icons.tune_rounded),
              ),
              const SizedBox(width: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _HUDPill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _trackingPulse,
                        builder:
                            (context, _) => Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color.lerp(
                                  const Color(0xFF4CAF50),
                                  const Color(0xFF81C784),
                                  _trackingPulse.value,
                                ),
                              ),
                            ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$liveCount LIVE',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildOfflineBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, color: Colors.orange, size: 16),
          const SizedBox(width: 8),
          const Text(
            'Reconnecting… GPS cached locally',
            style: TextStyle(
              color: Colors.orange,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String isoString) {
    try {
      final dt = DateTime.parse(isoString).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return 'Just now';
    }
  }

  List<Map<String, String>> _decodeEmergencyContacts(List<String> rows) {
    return rows
        .map((row) {
          final parts = row.split('|');
          return {
            'name': parts.isNotEmpty ? parts[0] : '',
            'phone': parts.length > 1 ? parts[1] : '',
            'relation': parts.length > 2 ? parts[2] : 'Emergency',
          };
        })
        .where((contact) => (contact['phone'] ?? '').trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<void> _callNumber(String phone) async {
    final normalized = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (normalized.isEmpty) return;
    final url = Uri(scheme: 'tel', path: normalized);
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else if (mounted) {
      showAppToast(
        context,
        'Cannot launch phone dialer.',
        type: AppToastType.error,
      );
    }
  }

  bool get _isCurrentUserHost => _leaderId == _currentUserId;

  String _activeSosAvatarUrl() {
    final fromId = _activeSosRiderId();
    final payloadAvatar = (_activeAlert?['avatar_url'] ?? '').toString().trim();
    if (payloadAvatar.isNotEmpty) return payloadAvatar;
    if (fromId == _currentUserId && _currentUserAvatarUrl.isNotEmpty) {
      return _currentUserAvatarUrl;
    }
    for (final rider in _riderLocations) {
      if (rider.userId == fromId && (rider.avatarUrl ?? '').trim().isNotEmpty) {
        return rider.avatarUrl!.trim();
      }
    }
    final members = ActiveRideCoordinator.instance.snapshot.members;
    for (final member in members) {
      if (member.userId == fromId && member.avatarUrl.trim().isNotEmpty) {
        return member.avatarUrl.trim();
      }
    }
    return '';
  }

  String _initialsFor(String name) {
    final parts =
        name
            .trim()
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .toList();
    if (parts.isEmpty) return 'HELP';
    final initials = parts.take(2).map((part) => part[0]).join();
    return initials.toUpperCase();
  }

  Future<void> _acknowledgeSosAsHost() async {
    final alert = _activeAlert;
    if (alert == null || _sosBusy) return;
    setState(() => _sosBusy = true);
    try {
      await _realtimeCoordinator.acknowledgeSOS(
        rideId: widget.rideId,
        sosProfileId: _activeSosRiderId(),
        sosProfileName: (alert['user_name'] ?? 'Rider').toString(),
        sosAvatarUrl: _activeSosAvatarUrl(),
        hostProfileId: _currentUserId,
        originalAlertId: (alert['id'] ?? '').toString(),
        latitude: (alert['latitude'] as num?)?.toDouble(),
        longitude: (alert['longitude'] as num?)?.toDouble(),
      );
      if (!mounted) return;
      setState(() {
        _sosBusy = false;
        _hostAcknowledgedActiveSos = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _sosBusy = false);
      showAppToast(
        context,
        'Could not acknowledge the help alert. Please try again.',
        type: AppToastType.error,
      );
    }
  }

  Future<void> _alertGroupForActiveSos() async {
    final alert = _activeAlert;
    if (alert == null || _sosBusy) return;
    setState(() => _sosBusy = true);
    try {
      final groupAlert = await _realtimeCoordinator.alertGroupSOS(
        rideId: widget.rideId,
        sosProfileId: _activeSosRiderId(),
        sosProfileName: (alert['user_name'] ?? 'Rider').toString(),
        sosAvatarUrl: _activeSosAvatarUrl(),
        category: AssistanceCategory.fromAlert(alert),
        hostProfileId: _currentUserId,
        originalAlertId: (alert['id'] ?? '').toString(),
        latitude: (alert['latitude'] as num?)?.toDouble(),
        longitude: (alert['longitude'] as num?)?.toDouble(),
      );
      if (!mounted) return;
      setState(() {
        _sosBusy = false;
        _activeAlert = groupAlert;
        _groupAlertedActiveSos = true;
      });
      showAppToast(context, 'Emergency alert sent to the ride group.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _sosBusy = false);
      showAppToast(
        context,
        'Could not alert the group. Please try again.',
        type: AppToastType.error,
      );
    }
  }

  Future<void> _acknowledgeGroupSos() async {
    final alert = _activeAlert;
    if (alert == null || _sosBusy) return;
    setState(() => _sosBusy = true);
    try {
      await _realtimeCoordinator.acknowledgeGroupSOS(
        rideId: widget.rideId,
        sosProfileId: _activeSosRiderId(),
        sosProfileName: (alert['user_name'] ?? 'Rider').toString(),
        sosAvatarUrl: _activeSosAvatarUrl(),
        acknowledgedByProfileId: _currentUserId,
        originalAlertId: (alert['id'] ?? '').toString(),
        latitude: (alert['latitude'] as num?)?.toDouble(),
        longitude: (alert['longitude'] as num?)?.toDouble(),
      );
      if (!mounted) return;
      _alertDismissTimer?.cancel();
      setState(() {
        _sosBusy = false;
        _activeAlert = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _sosBusy = false);
      showAppToast(
        context,
        'Could not acknowledge the group help alert.',
        type: AppToastType.error,
      );
    }
  }

  Widget _buildSOSOverlay() {
    final riderName = (_activeAlert!['user_name'] ?? 'Rider').toString().trim();
    final lat = (_activeAlert!['latitude'] as num?)?.toDouble();
    final lng = (_activeAlert!['longitude'] as num?)?.toDouble();
    final timeStr = (_activeAlert!['created_at'] ?? '').toString();
    final time = _formatTime(timeStr);
    final type = RealtimeCoordinator.alertType(_activeAlert!);
    final isGroupAlert = type == RealtimeCoordinator.alertTypeGroupSos;
    // My own alert reads differently: the useful actions are calling for help
    // and standing the alert down, not navigating to myself. Both sides must be
    // non-empty, or an alert row with no profile_id would claim to be mine.
    final alertFrom = _activeSosRiderId();
    final isMine =
        alertFrom.isNotEmpty &&
        _currentUserId.isNotEmpty &&
        alertFrom == _currentUserId;
    final showHostControls =
        _isCurrentUserHost && !isMine && !isGroupAlert && alertFrom.isNotEmpty;
    final showGroupAck = !isMine && isGroupAlert && !_isCurrentUserHost;
    final avatarUrl = _activeSosAvatarUrl();

    double? distance;
    if (lat != null && lng != null && _currentPosition != null) {
      distance =
          Geolocator.distanceBetween(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            lat,
            lng,
          ) /
          1000.0;
    }

    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _sosPulseController,
        builder: (context, _) {
          final pulseVal = _sosPulseController.value;
          return BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              color: Color.lerp(
                Colors.black.withValues(alpha: 0.75),
                Colors.red.withValues(alpha: 0.4),
                pulseVal,
              ),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(24),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color:
                          Color.lerp(
                            Colors.red.shade700,
                            Colors.red.shade400,
                            pulseVal,
                          )!,
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withValues(alpha: 0.3 * pulseVal),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'GET HELP',
                        style: TextStyle(
                          color: Color.lerp(
                            Colors.white,
                            Colors.red.shade100,
                            pulseVal,
                          ),
                          fontFamily: AppTypography.fontFamily,
                          fontWeight: FontWeight.w900,
                          fontSize: 46,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: Colors.red.withValues(alpha: 0.22),
                        backgroundImage:
                            avatarUrl.isNotEmpty
                                ? NetworkImage(avatarUrl)
                                : null,
                        child:
                            avatarUrl.isEmpty
                                ? Text(
                                  _initialsFor(riderName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: AppTypography.fontFamily,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                  ),
                                )
                                : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isMine
                            ? 'YOUR HELP ALERT IS LIVE'
                            : isGroupAlert
                            ? 'GROUP HELP ALERT'
                            : 'RIDER NEEDS HELP',
                        style: const TextStyle(
                          color: Colors.red,
                          fontFamily: AppTypography.fontFamily,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isMine
                            ? _otherRiderCount > 0
                                ? 'Sent to $_otherRiderCount '
                                    '${_otherRiderCount == 1 ? 'rider' : 'riders'} '
                                    'with your live location.'
                                : 'Recorded with your live location. Riders who '
                                    'come online will see it.'
                            : isGroupAlert
                            ? '$riderName needs emergency assistance. Acknowledge this alert.'
                            : '$riderName needs emergency assistance. Acknowledge, then alert the group.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: AppTypography.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildSOSDetailRow(
                              'Rider',
                              riderName.isEmpty ? 'Rider' : riderName,
                            ),
                            _buildSOSDetailRow(
                              'Assistance',
                              AssistanceCategory.fromAlert(_activeAlert).label,
                            ),
                            _buildSOSDetailRow(
                              'Location',
                              lat != null && lng != null
                                  ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
                                  : 'Unknown',
                            ),
                            if (!isMine && distance != null)
                              _buildSOSDetailRow(
                                'Distance Away',
                                '${distance.toStringAsFixed(2)} km',
                              ),
                            _buildSOSDetailRow('Time Triggered', time),
                            if (_hostAcknowledgedActiveSos)
                              _buildSOSDetailRow('Host Status', 'Acknowledged'),
                            if (_groupAlertedActiveSos || isGroupAlert)
                              _buildSOSDetailRow('Group Status', 'Alerted'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_emergencyContacts.isNotEmpty) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Emergency contacts',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.86),
                              fontFamily: AppTypography.fontFamily,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ..._emergencyContacts.take(2).map((contact) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        contact['name'] ?? 'Emergency contact',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontFamily: AppTypography.fontFamily,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${contact['relation'] ?? 'Emergency'}  ${contact['phone'] ?? ''}',
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.62,
                                          ),
                                          fontFamily: AppTypography.fontFamily,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed:
                                      () => _callNumber(contact['phone'] ?? ''),
                                  icon: const Icon(Icons.call_rounded),
                                  color: Colors.greenAccent,
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: _SOSActionButton(
                              label: 'Emergency',
                              icon: Icons.phone_rounded,
                              color: Colors.blue,
                              onTap: () => _callNumber('112'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SOSActionButton(
                              label: 'Google Maps',
                              icon: Icons.map_rounded,
                              color: Colors.green,
                              onTap: () async {
                                if (lat != null && lng != null) {
                                  final url = Uri.parse(
                                    'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
                                  );
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url);
                                  } else {
                                    if (!context.mounted) return;
                                    showAppToast(
                                      context,
                                      'Cannot launch Google Maps.',
                                      type: AppToastType.error,
                                    );
                                  }
                                } else {
                                  if (!context.mounted) return;
                                  showAppToast(
                                    context,
                                    'Location data unavailable.',
                                    type: AppToastType.error,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (showHostControls && !_hostAcknowledgedActiveSos)
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _sosBusy ? null : _acknowledgeSosAsHost,
                            icon: const Icon(Icons.check_circle_rounded),
                            label: const Text('Acknowledge'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      if (showHostControls && _hostAcknowledgedActiveSos) ...[
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed:
                                _sosBusy || _groupAlertedActiveSos
                                    ? null
                                    : _alertGroupForActiveSos,
                            icon: const Icon(Icons.campaign_rounded),
                            label: Text(
                              _groupAlertedActiveSos
                                  ? 'Group Alerted'
                                  : 'Alert Group',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      if (showGroupAck)
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _sosBusy ? null : _acknowledgeGroupSos,
                            icon: const Icon(Icons.check_circle_rounded),
                            label: const Text('Acknowledge'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      if (showHostControls || showGroupAck)
                        const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          // Dismissing my own alert only hides the card - the
                          // alert stays live and the SOS button stays latched,
                          // so the way out is to say I am safe.
                          onPressed:
                              isMine
                                  ? (_sosBusy ? null : _standDownSOS)
                                  : () {
                                    _alertDismissTimer?.cancel();
                                    setState(() => _activeAlert = null);
                                  },
                          child: Text(
                            isMine ? "I'm safe - clear my alert" : 'Hide',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontFamily: AppTypography.fontFamily,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      if (isMine) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => setState(() => _activeAlert = null),
                          child: Text(
                            'Hide (alert stays live)',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontFamily: AppTypography.fontFamily,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSOSDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 13,
                fontFamily: AppTypography.fontFamily,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontFamily: AppTypography.fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  // ignore: unused_element
  String _formatDuration(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${sec.toString().padLeft(2, '0')}';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ANIMATED RIDER MARKER WIDGET
// Internal stateful widget that wraps SmoothMarker + premium marker widgets
// ─────────────────────────────────────────────────────────────────────────────

class _AnimatedRiderMarkerWidget extends StatefulWidget {
  const _AnimatedRiderMarkerWidget({
    required this.location,
    required this.isCurrentUser,
    required this.isLeader,
    required this.status,
    required this.detailLabel,
    required this.onPositionUpdate,
  });

  final RiderLocation location;
  final bool isCurrentUser;
  final bool isLeader;
  final RiderLiveStatus status;
  final String? detailLabel;
  final void Function(LatLng interpolated) onPositionUpdate;

  @override
  State<_AnimatedRiderMarkerWidget> createState() =>
      _AnimatedRiderMarkerWidgetState();
}

class _AnimatedRiderMarkerWidgetState
    extends State<_AnimatedRiderMarkerWidget> {
  @override
  Widget build(BuildContext context) {
    final targetPos = LatLng(
      widget.location.latitude,
      widget.location.longitude,
    );

    return SmoothMarker(
      position: targetPos,
      heading: widget.location.heading,
      speed: widget.location.speed,
      updatedAt: widget.location.updatedAt,
      builder: (context, interpolated) {
        // Notify parent of new animated position so Marker.point stays in sync.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onPositionUpdate(interpolated);
        });

        // The current user deliberately gets the same photo marker as everyone
        // else. It used to fall through to CurrentUserMarker - a bare heading
        // dot with no photo and no name - which meant your own pin silently
        // changed from a labelled photo to an anonymous dot the moment your
        // first location sync landed. Same rider, same marker, throughout.
        return widget.isLeader
            ? LeaderMarker(
              location: widget.location,
              isCurrentUser: widget.isCurrentUser,
              status: widget.status,
              detailLabel: widget.detailLabel,
            )
            : RiderMarker(
              location: widget.location,
              isCurrentUser: widget.isCurrentUser,
              status: widget.status,
              detailLabel: widget.detailLabel,
            );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HUD PILL WIDGET
// ─────────────────────────────────────────────────────────────────────────────

class _HUDPill extends StatelessWidget {
  const _HUDPill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF1EEE9).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CIRCLE BUTTON
// ─────────────────────────────────────────────────────────────────────────────

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    this.onTap,
    this.badgeCount,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(48),
        foregroundColor: color,
        backgroundColor: AppColors.surfaceAlt,
        side: const BorderSide(color: AppColors.divider),
      ),
      icon: Badge.count(
        count: badgeCount ?? 0,
        isLabelVisible: (badgeCount ?? 0) > 0,
        child: Icon(icon),
      ),
    );
  }
}

class _SOSActionButton extends StatelessWidget {
  const _SOSActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
