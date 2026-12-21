import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import '../widgets/openstreetmap_layers.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_theme.dart';
import '../services/weather_service.dart';
import '../widgets/app_toast.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';
import 'ride_mode_screen.dart';
import '../services/ride_service.dart';
import '../services/app_navigation.dart';
import '../utils/route_parser.dart';

class RideLobbyScreen extends StatefulWidget {
  const RideLobbyScreen({
    super.key,
    required this.rideId,
    this.initialMaxRiders,
    this.offerInvite = false,
  });

  final String rideId;
  final int? initialMaxRiders;
  final bool offerInvite;

  @override
  State<RideLobbyScreen> createState() => _RideLobbyScreenState();
}

class _RideLobbyScreenState extends State<RideLobbyScreen> {
  final supabase = Supabase.instance.client;
  final _rideService = RideService();
  final _weatherService = WeatherService();

  WeatherSnapshot? _weatherSnapshot;

  bool loading = true;
  Map<String, dynamic>? ride;
  String userName = "Rider";
  String userBike = "No bike added";
  String userPhone = "";
  String userAvatarUrl = "";
  String currentUserId = "";
  int maxRiders = 20;
  int liveCrewCount = 0;
  bool joinRequestFeatureAvailable = true;
  List<_LobbyMember> crew = <_LobbyMember>[];
  List<_LobbyRequest> pendingRequests = <_LobbyRequest>[];
  RealtimeChannel? _memberChannel;
  RealtimeChannel? _locationChannel;
  RealtimeChannel? _rideChannel;
  RealtimeChannel? _profileChannel;
  Timer? _refreshDebounce;

  @override
  void initState() {
    super.initState();
    unawaited(
      _loadData().then((_) {
        if (mounted &&
            widget.offerInvite &&
            ride != null &&
            _isCurrentUserHost()) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ModalRoute.of(context)?.isCurrent == true) {
              unawaited(_showInviteActions());
            }
          });
        }
      }),
    );
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    userName = prefs.getString("userName") ?? "Rider";
    userBike = prefs.getString("userBike") ?? "No bike added";
    userPhone = prefs.getString("userPhone") ?? "";
    userAvatarUrl = prefs.getString("userAvatarUrl") ?? "";
    currentUserId = (prefs.getString("userId") ?? "").trim();

    final data =
        await supabase.from('rides').select().eq('id', widget.rideId).single();
    final resolvedMax =
        int.tryParse((data['max_riders'] ?? '').toString()) ??
        widget.initialMaxRiders ??
        20;
    final safeMax = resolvedMax < 1 ? 20 : resolvedMax;

    final loadedCrew = await _fetchCrew(data);
    final loadedRequests = await _fetchPendingJoinRequests();
    final loadedLiveCount = await _fetchLiveCrewCount();

    setState(() {
      ride = data;
      maxRiders = safeMax;
      liveCrewCount = loadedLiveCount;
      crew = loadedCrew;
      pendingRequests = loadedRequests;
      loading = false;
    });

    _subscribeLobbyRealtime();
    unawaited(_loadWeather());
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    _memberChannel?.unsubscribe();
    _locationChannel?.unsubscribe();
    _rideChannel?.unsubscribe();
    _profileChannel?.unsubscribe();
    super.dispose();
  }

  void _subscribeLobbyRealtime() {
    _memberChannel?.unsubscribe();
    _locationChannel?.unsubscribe();
    _rideChannel?.unsubscribe();
    _profileChannel?.unsubscribe();

    _memberChannel = supabase.channel('lobby:${widget.rideId}:members');
    _memberChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ride_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'ride_id',
            value: widget.rideId,
          ),
          callback: (_) => _scheduleRealtimeRefresh(),
        )
        .subscribe();

    _locationChannel = supabase.channel('lobby:${widget.rideId}:locations');
    _locationChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'live_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'ride_id',
            value: widget.rideId,
          ),
          callback: (_) => _scheduleRealtimeRefresh(),
        )
        .subscribe();

    _rideChannel = supabase.channel('lobby:${widget.rideId}:ride');
    _rideChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'rides',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.rideId,
          ),
          callback: (_) => _scheduleRealtimeRefresh(),
        )
        .subscribe();

    _profileChannel = supabase.channel('lobby:${widget.rideId}:profiles');
    _profileChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) => _scheduleRealtimeRefresh(),
        )
        .subscribe();
  }

  void _scheduleRealtimeRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_refreshRealtimeLobbyData()),
    );
  }

  Future<void> _refreshRealtimeLobbyData() async {
    if (!mounted || ride == null) return;
    try {
      final data =
          await supabase
              .from('rides')
              .select()
              .eq('id', widget.rideId)
              .single();
      final loadedCrew = await _fetchCrew(data);
      final loadedRequests = await _fetchPendingJoinRequests();
      final loadedLiveCount = await _fetchLiveCrewCount();
      if (!mounted) return;
      setState(() {
        ride = data;
        crew = loadedCrew;
        pendingRequests = loadedRequests;
        liveCrewCount = loadedLiveCount;
      });
    } catch (e) {
      debugPrint('Lobby realtime refresh failed: $e');
    }
  }

  Future<void> _loadWeather() async {
    if (!mounted) return;
    try {
      final endCoord = _parseLatLng(_destinationLabel());
      final startCoord = _parseLatLng(_startLocationLabel());
      final coord = endCoord ?? startCoord;
      final weather = await _weatherService.fetchCurrentWeather(
        latitude: coord?.latitude,
        longitude: coord?.longitude,
      );
      if (mounted) {
        setState(() {
          _weatherSnapshot = weather;
        });
      }
    } catch (e) {
      debugPrint("Lobby weather fetch failed: $e");
    }
  }

  void _showWeatherDetailsBottomSheet() {
    if (_weatherSnapshot == null) return;
    final w = _weatherSnapshot!;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "WEATHER INTELLIGENCE",
                              style: AppTypography.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Destination Conditions",
                              style: AppTypography.headlineMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Icon(
                          Icons.wb_sunny_rounded,
                          size: 36,
                          color: Colors.amber[700],
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _weatherTelemetryItem(
                            icon: Icons.thermostat_rounded,
                            value: "${w.temperature.round()}°C",
                            label: "Temperature",
                            color: Colors.redAccent,
                          ),
                          _weatherTelemetryItem(
                            icon: Icons.umbrella_rounded,
                            value: "${w.rainChance}%",
                            label: "Rain Chance",
                            color: Colors.blueAccent,
                          ),
                          _weatherTelemetryItem(
                            icon: Icons.air_rounded,
                            value: "${w.windSpeed.round()} km/h",
                            label: "Wind Speed",
                            color: Colors.teal,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _weatherMiniCard(
                            icon: Icons.wb_twilight_rounded,
                            title: "Sunrise & Sunset",
                            subtitle: "Rise: ${w.sunrise}\nSet: ${w.sunset}",
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _weatherMiniCard(
                            icon: Icons.visibility_rounded,
                            title: "Visibility",
                            subtitle: "${w.visibility.toStringAsFixed(1)} km",
                          ),
                        ),
                      ],
                    ),
                    if (w.alerts.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        "SAFETY ALERTS",
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.error,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...w.alerts.map(
                        (alert) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.error,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  alert,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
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
    );
  }

  Widget _weatherTelemetryItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTypography.headlineSmall.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _weatherMiniCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<List<_LobbyMember>> _fetchCrew(Map<String, dynamic> rideRow) async {
    final ids = <String>{};
    final hostId = _hostIdFromRow(rideRow);
    if (hostId.isNotEmpty) ids.add(hostId);

    try {
      final participantRows = await supabase
          .from('ride_members')
          .select('member_id,user_id,status')
          .eq('ride_id', widget.rideId);
      for (final row in participantRows) {
        final status = (row['status'] ?? 'approved').toString().toLowerCase();
        if (status == 'pending' ||
            status == 'removed' ||
            status == 'rejected' ||
            status == 'cancelled') {
          continue;
        }
        final userId =
            (row['member_id'] ?? row['user_id'] ?? '').toString().trim();
        if (userId.isNotEmpty) ids.add(userId);
      }
    } catch (_) {
      // Keep lobby usable even if participants table is unavailable.
    }

    if (ids.isEmpty && currentUserId.isNotEmpty) {
      ids.add(currentUserId);
    }

    final profiles = await _fetchUserProfiles(ids.toList());
    final liveIds = await _fetchLiveCrewIds();
    final members =
        ids.map((id) {
          final profile = profiles[id];
          return _LobbyMember(
            id: id,
            name:
                (profile?['name'] ?? (id == currentUserId ? userName : 'Rider'))
                    .toString(),
            bike:
                (profile?['bike'] ??
                        (id == currentUserId ? userBike : 'No bike added'))
                    .toString(),
            avatarUrl:
                ((profile?['avatar_url'] ?? '').toString().trim().isNotEmpty
                        ? (profile?['avatar_url'] ?? '').toString()
                        : (id == currentUserId ? userAvatarUrl : ''))
                    .toString(),
            isHost: id == hostId,
            isLive: liveIds.contains(id),
          );
        }).toList();

    members.sort((a, b) {
      if (a.isHost && !b.isHost) return -1;
      if (!a.isHost && b.isHost) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return members;
  }

  Future<int> _fetchLiveCrewCount() async {
    return (await _fetchLiveCrewIds()).length;
  }

  Future<Set<String>> _fetchLiveCrewIds() async {
    try {
      final rows = await supabase
          .from('live_locations')
          .select('profile_id,user_id,updated_at')
          .eq('ride_id', widget.rideId);
      final cutoff = DateTime.now().toUtc().subtract(
        const Duration(minutes: 2),
      );
      final liveIds = <String>{};
      for (final row in rows) {
        final id =
            (row['profile_id'] ?? row['user_id'] ?? '').toString().trim();
        final updatedAt = DateTime.tryParse(
          (row['updated_at'] ?? '').toString(),
        );
        if (id.isNotEmpty && updatedAt != null && updatedAt.isAfter(cutoff)) {
          liveIds.add(id);
        }
      }
      return liveIds;
    } catch (_) {
      return <String>{};
    }
  }

  Future<List<_LobbyRequest>> _fetchPendingJoinRequests() async {
    try {
      final rows = await supabase
          .from('ride_members')
          .select('id,member_id,status,created_at')
          .eq('ride_id', widget.rideId)
          .eq('status', 'pending')
          .order('created_at');

      final userIds =
          rows
              .map((row) => (row['member_id'] ?? '').toString().trim())
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList();
      final profiles = await _fetchUserProfiles(userIds);

      joinRequestFeatureAvailable = true;
      return rows.map((row) {
        final id = (row['id'] ?? '').toString();
        final userId = (row['member_id'] ?? '').toString().trim();
        final profile = profiles[userId];
        return _LobbyRequest(
          id: id,
          userId: userId,
          name: (profile?['name'] ?? 'Rider').toString(),
          bike: (profile?['bike'] ?? 'No bike added').toString(),
          avatarUrl: (profile?['avatar_url'] ?? '').toString(),
        );
      }).toList();
    } on PostgrestException catch (error) {
      if (_isMissingJoinRequestSchema(error)) {
        joinRequestFeatureAvailable = false;
        return <_LobbyRequest>[];
      }
      rethrow;
    }
  }

  Future<Map<String, Map<String, dynamic>>> _fetchUserProfiles(
    List<String> userIds,
  ) async {
    final ids = userIds.map((id) => id.trim()).where((id) => id.isNotEmpty);
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return <String, Map<String, dynamic>>{};

    try {
      final rows = await supabase
          .from('profiles')
          .select('id,name,bike,avatar_url')
          .inFilter('id', unique);
      return {
        for (final row in rows)
          (row['id'] ?? '').toString().trim(): Map<String, dynamic>.from(row),
      };
    } on PostgrestException catch (error) {
      if (_isMissingAvatarColumn(error)) {
        final rows = await supabase
            .from('profiles')
            .select('id,name,bike')
            .inFilter('id', unique);
        return {
          for (final row in rows)
            (row['id'] ?? '').toString().trim(): Map<String, dynamic>.from(row),
        };
      }
      rethrow;
    }
  }

  String _hostIdFromRow(Map<String, dynamic> row) {
    return (row['host_id'] ??
            row['profile_id'] ??
            row['creator_id'] ??
            row['user_id'] ??
            '')
        .toString()
        .trim();
  }

  String _rideCode(String id) {
    final cleaned = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (cleaned.isEmpty) return "JS-0000";
    final tail =
        cleaned.length >= 4 ? cleaned.substring(cleaned.length - 4) : cleaned;
    return "JS-$tail";
  }

  String _rideTitle() {
    final name = (ride?['title'] ?? ride?['name'])?.toString().trim();
    return (name == null || name.isEmpty) ? "New Ride" : name;
  }

  String _destinationLabel() {
    final dest =
        (ride?['end_location'] ?? ride?['destination'])?.toString().trim();
    return (dest == null || dest.isEmpty) ? "Destination not set" : dest;
  }

  String _startLocationLabel() {
    final start =
        (ride?['start_location'] ?? ride?['start'])?.toString().trim();
    return (start == null || start.isEmpty) ? "Start not set" : start;
  }

  String _description() {
    final desc = (ride?['description'] ?? ride?['briefing'])?.toString().trim();
    return (desc == null || desc.isEmpty) ? "No briefing added yet." : desc;
  }

  String _timeLabel() {
    final status = (ride?['status'] ?? '').toString().trim().toLowerCase();
    if (status != 'active' &&
        status != 'live' &&
        status != 'ended' &&
        status != 'completed') {
      return "Pending Start";
    }
    final raw =
        ride?['start_time']?.toString() ??
        ride?['started_at']?.toString() ??
        ride?['created_at']?.toString();
    if (raw == null || raw.isEmpty) return "--:--";
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return "--:--";
    final local = parsed.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final suffix = local.hour >= 12 ? "PM" : "AM";
    return "$hour12:$minute $suffix";
  }

  String _routeStripLabel() {
    return "${_startLocationLabel()} -> ${_destinationLabel()}";
  }

  LatLng? _parseLatLng(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  String _dateLabel() {
    final raw =
        ride?['created_at']?.toString() ??
        ride?['started_at']?.toString() ??
        ride?['start_time']?.toString();
    if (raw == null || raw.isEmpty) return "Date not set";
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return "Date not set";
    final local = parsed.toLocal();
    return "${_month(local.month)} ${local.day}";
  }

  String _month(int m) {
    const months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return months[(m - 1).clamp(0, 11)];
  }

  Future<void> _startRide() async {
    if (!_isCurrentUserHost()) {
      _showInfo('Only the host can start this ride.');
      return;
    }
    try {
      await _rideService.startRide(widget.rideId);
      if (!mounted) return;
      showAppToast(context, "Ride started", type: AppToastType.success);
      unawaited(
        replaceWithAppRoute(context, RideModeScreen(rideId: widget.rideId)),
      );
    } catch (error) {
      if (!mounted) return;
      showAppToast(
        context,
        "Could not start ride: $error",
        type: AppToastType.error,
      );
    }
  }

  Future<void> _approveJoinRequest(_LobbyRequest request) async {
    if (!_isCurrentUserHost()) {
      _showInfo('Only the host can manage join requests.');
      return;
    }
    if (!joinRequestFeatureAvailable) {
      _showInfo("No join requests are available yet.");
      return;
    }
    try {
      await supabase
          .from('ride_members')
          .update({'status': 'approved'})
          .eq('id', request.id);
      await _reloadLobbyData();
    } catch (error) {
      _showInfo("Could not approve this request. Please try again.");
    }
  }

  Future<void> _rejectJoinRequest(_LobbyRequest request) async {
    if (!_isCurrentUserHost()) {
      _showInfo('Only the host can manage join requests.');
      return;
    }
    if (!joinRequestFeatureAvailable) {
      _showInfo("No join requests are available yet.");
      return;
    }
    try {
      await supabase
          .from('ride_members')
          .update({'status': 'rejected'})
          .eq('id', request.id);
      await _reloadLobbyData();
    } catch (error) {
      _showInfo("Could not reject this request. Please try again.");
    }
  }

  Future<void> _reloadLobbyData() async {
    if (!mounted) return;
    setState(() => loading = true);
    await _loadData();
  }

  bool _isCurrentUserHost() {
    final hostId = _hostIdFromRow(ride ?? const <String, dynamic>{});
    return hostId.isNotEmpty && hostId == currentUserId;
  }

  Future<void> _copyAccessCode() async {
    final code = _rideCode(widget.rideId);
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    showAppToast(context, "Code copied", type: AppToastType.success);
  }

  /// Hands the code to the OS share sheet so the host can send it over
  /// WhatsApp/SMS rather than copying and switching apps manually.
  Future<void> _shareAccessCode() async {
    final code = _rideCode(widget.rideId);
    final title = (ride?['title'] ?? '').toString().trim();
    final rideName = title.isNotEmpty ? title : 'my ride';
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Join $rideName on JourneySync. Open Nearby Rides, tap Join with '
            'code, and enter $code.',
        subject: 'JourneySync ride code $code',
      ),
    );
  }

  Future<void> _showInviteActions() async {
    final code = _rideCode(widget.rideId);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    'Invite Riders',
                    style: AppTypography.headlineSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Share this code with your riding group, or just read it out. Riders enter it from Nearby Rides and join straight away.',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Text(
                      code,
                      textAlign: TextAlign.center,
                      style: AppTypography.displaySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await _copyAccessCode();
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          },
                          icon: const Icon(
                            Icons.content_copy_rounded,
                            size: 18,
                          ),
                          label: const Text('Copy'),
                          style: _inviteButtonStyle(
                            foreground: AppColors.forest,
                            background: Colors.white,
                            border: AppColors.divider,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await _shareAccessCode();
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('Share'),
                          style: _inviteButtonStyle(
                            foreground: Colors.white,
                            background: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showGroupChat() async {
    final controller = TextEditingController();
    var messages = <Map<String, dynamic>>[];
    var sending = false;
    var loaded = false;

    Future<void> refresh(StateSetter setSheetState) async {
      try {
        final rows = await supabase
            .from('ride_messages')
            .select('id,user_id,message,created_at')
            .eq('ride_id', widget.rideId)
            .order('created_at');
        setSheetState(() {
          messages = List<Map<String, dynamic>>.from(rows);
          loaded = true;
        });
      } catch (error) {
        if (mounted) {
          showAppToast(
            context,
            'Could not load group messages.',
            type: AppToastType.error,
          );
        }
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            if (!loaded) {
              loaded = true;
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => refresh(setSheetState),
              );
            }
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.viewInsetsOf(context).bottom + 16,
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: MediaQuery.sizeOf(context).height * .68,
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.outline,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text('Group chat', style: AppTypography.titleLarge),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Refresh messages',
                            onPressed: () => refresh(setSheetState),
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child:
                            messages.isEmpty
                                ? Center(
                                  child: Text(
                                    'Start the conversation with your riders.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodyMedium.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                                : ListView.separated(
                                  itemCount: messages.length,
                                  separatorBuilder:
                                      (_, __) => const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final item = messages[index];
                                    final mine =
                                        item['user_id']?.toString() ==
                                        currentUserId;
                                    return Align(
                                      alignment:
                                          mine
                                              ? Alignment.centerRight
                                              : Alignment.centerLeft,
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          maxWidth: 300,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              mine
                                                  ? AppColors.primaryDark
                                                  : AppColors.surfaceAlt,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color:
                                                mine
                                                    ? AppColors.primary
                                                    : AppColors.divider,
                                          ),
                                        ),
                                        child: Text(
                                          item['message']?.toString() ?? '',
                                          style: AppTypography.bodyMedium,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              minLines: 1,
                              maxLines: 3,
                              textInputAction: TextInputAction.send,
                              decoration: const InputDecoration(
                                hintText: 'Message all riders',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Send message',
                            onPressed:
                                sending
                                    ? null
                                    : () async {
                                      final text = controller.text.trim();
                                      if (text.isEmpty) return;
                                      setSheetState(() => sending = true);
                                      try {
                                        await supabase
                                            .from('ride_messages')
                                            .insert({
                                              'ride_id': widget.rideId,
                                              'user_id': currentUserId,
                                              'message': text,
                                            });
                                        controller.clear();
                                        await refresh(setSheetState);
                                      } catch (_) {
                                        if (sheetContext.mounted) {
                                          showAppToast(
                                            sheetContext,
                                            'Message was not sent. Try again.',
                                            type: AppToastType.error,
                                          );
                                        }
                                      } finally {
                                        setSheetState(() => sending = false);
                                      }
                                    },
                            icon:
                                sending
                                    ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    controller.dispose();
  }

  ButtonStyle _inviteButtonStyle({
    required Color foreground,
    required Color background,
    Color? border,
  }) {
    return FilledButton.styleFrom(
      foregroundColor: foreground,
      backgroundColor: background,
      minimumSize: const Size.fromHeight(52),
      textStyle: AppTypography.buttonMedium.copyWith(
        fontWeight: FontWeight.w800,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side:
            border == null
                ? BorderSide.none
                : BorderSide(color: border, width: 1.3),
      ),
      elevation: 0,
    );
  }

  Future<void> _showRouteDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    'Ride Route',
                    style: AppTypography.headlineSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 170,
                      width: double.infinity,
                      child: _lobbyMapPreview(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _routeDetailRow(
                    Icons.play_circle_fill_rounded,
                    'Start',
                    _startLocationLabel(),
                  ),
                  _routeDetailRow(
                    Icons.location_on_rounded,
                    'Destination',
                    _destinationLabel(),
                  ),
                  _routeDetailRow(
                    Icons.schedule_rounded,
                    'Status',
                    _timeLabel(),
                  ),
                  _routeDetailRow(
                    Icons.key_rounded,
                    'Join Code',
                    _rideCode(widget.rideId),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _routeDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editBriefing() async {
    if (!_isCurrentUserHost()) {
      _showInfo('Only host can edit ride briefing.');
      return;
    }
    final initial =
        (ride?['description'] ?? ride?['briefing'] ?? '').toString().trim();
    final controller = TextEditingController(text: initial);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Ride Briefing'),
          content: TextField(
            controller: controller,
            maxLines: 5,
            maxLength: 400,
            decoration: const InputDecoration(
              hintText: 'Add instructions for your group',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (saved != true) {
      controller.dispose();
      return;
    }

    final text = controller.text.trim();
    controller.dispose();
    try {
      try {
        await supabase
            .from('rides')
            .update({'description': text})
            .eq('id', widget.rideId);
      } on PostgrestException catch (error) {
        if (!_isMissingDescriptionColumn(error)) rethrow;
        await supabase
            .from('rides')
            .update({'briefing': text})
            .eq('id', widget.rideId);
      }
      await _reloadLobbyData();
      _showInfo('Ride briefing updated.');
    } catch (error) {
      _showInfo('Could not update briefing: $error');
    }
  }

  Future<void> _editRideDetailsDialog() async {
    if (!_isCurrentUserHost()) {
      _showInfo('Only host can edit ride details.');
      return;
    }
    final titleCtrl = TextEditingController(text: _rideTitle());
    final destCtrl = TextEditingController(text: _destinationLabel());
    final maxRidersCtrl = TextEditingController(
      text: (ride?['max_riders'] ?? '').toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Ride Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Ride Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: destCtrl,
                  decoration: const InputDecoration(labelText: 'Destination'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: maxRidersCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max Riders (leave blank for unlimited)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (saved != true) return;

    final title = titleCtrl.text.trim();
    final dest = destCtrl.text.trim();
    final maxR = int.tryParse(maxRidersCtrl.text.trim());

    try {
      await supabase
          .from('rides')
          .update({'title': title, 'end_location': dest, 'max_riders': maxR})
          .eq('id', widget.rideId);
      await _reloadLobbyData();
      _showInfo('Ride details updated.');
    } catch (error) {
      try {
        await supabase
            .from('rides')
            .update({'name': title, 'destination': dest})
            .eq('id', widget.rideId);
        await _reloadLobbyData();
        _showInfo('Ride details updated.');
      } catch (nested) {
        _showInfo('Could not update details: $error');
      }
    }
  }

  void _showInfo(String message) {
    if (!mounted) return;
    showAppToast(context, message, type: AppToastType.info);
  }

  bool _isMissingAvatarColumn(PostgrestException error) {
    final code = (error.code ?? '').trim();
    return code == '42703' ||
        code == 'PGRST204' ||
        error.message.toLowerCase().contains('avatar_url');
  }

  bool _isMissingJoinRequestSchema(PostgrestException error) {
    final code = (error.code ?? '').trim();
    return code == '42P01' ||
        code == '42703' ||
        code == 'PGRST204' ||
        error.message.toLowerCase().contains('ride_members');
  }

  bool _isMissingDescriptionColumn(PostgrestException error) {
    final code = (error.code ?? '').trim();
    return code == '42703' ||
        code == 'PGRST204' ||
        error.message.toLowerCase().contains('description');
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: RideLoadingIndicator(label: 'Opening lobby')),
      );
    }

    final readyCount = liveCrewCount.clamp(0, crew.length);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                children: [
                  const JourneyBackButton(),
                  Expanded(
                    child: Text(
                      'Ride lobby',
                      textAlign: TextAlign.center,
                      style: AppTypography.titleLarge,
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Group chat',
                    onPressed: _showGroupChat,
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _stitchOverview(readyCount),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Text(
                          'Riders (${crew.length})',
                          style: AppTypography.titleMedium,
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _showInviteActions,
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: const Text('Invite'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (crew.isEmpty)
                      _emptyCrewCard()
                    else
                      ...crew.map(_stitchRiderRow),
                    if (_isCurrentUserHost() && pendingRequests.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _joinRequests(AppColors.primary),
                    ],
                    const SizedBox(height: 24),
                    _briefing(AppColors.textPrimary),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  if (_isCurrentUserHost())
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _startRide,
                        icon: const Icon(Icons.navigation_rounded),
                        label: const Text('Start group ride'),
                      ),
                    )
                  else
                    _waitingForHostCard(AppColors.primary),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _showGroupChat,
                      icon: const Icon(Icons.campaign_outlined),
                      label: const Text('Message all riders'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stitchOverview(int readyCount) {
    return InkWell(
      onTap: _showRouteDetails,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_rideTitle(), style: AppTypography.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Start: ${_startLocationLabel()} · ${_destinationLabel()}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.forestDark,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: AppColors.forest),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 14,
                    color: AppColors.forestLight,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$readyCount/${crew.length} Ready',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.forestLight,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stitchRiderRow(_LobbyMember member) {
    final isCurrent = member.id == currentUserId;
    final ready = member.isLive;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: member.isHost ? AppColors.primary : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          _avatar(
            url: member.avatarUrl,
            name: isCurrent ? 'You' : member.name,
            radius: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isCurrent ? '${member.name} (You)' : member.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium,
                      ),
                    ),
                    if (member.isHost) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryDark,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Host',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  ready ? 'At starting point' : 'En route',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            ready ? Icons.check_circle_rounded : Icons.schedule_rounded,
            size: 20,
            color: ready ? AppColors.success : AppColors.warning,
          ),
        ],
      ),
    );
  }

  Widget _emptyCrewCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          const Icon(Icons.groups_2_outlined, size: 32),
          const SizedBox(height: 8),
          Text('Build your riding crew', style: AppTypography.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Invite your first rider to get this journey moving.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _showInviteActions,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Invite your first rider'),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _topBar(Color primary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: JourneyHeader(
        surface: true,
        leading: const JourneyBackButton(),
        eyebrow: 'Pre-ride briefing',
        title: 'Ride Lobby',
        subtitle: 'Confirm route, riders, access, and briefing before start.',
        trailing: PopupMenuButton<String>(
          tooltip: 'More options',
          icon: const Icon(Icons.more_vert, size: 24),
          onSelected: (value) async {
            switch (value) {
              case 'edit_briefing':
                await _editBriefing();
                break;
              case 'refresh':
                await _reloadLobbyData();
                break;
            }
          },
          itemBuilder:
              (context) => [
                // The access code lives behind Invite only. It used to be
                // reachable from here, from a copy button in the access card,
                // and from Invite - three routes to one string.
                if (_isCurrentUserHost())
                  const PopupMenuItem(
                    value: 'edit_briefing',
                    child: Text('Edit Ride Briefing'),
                  ),
                const PopupMenuItem(value: 'refresh', child: Text('Refresh')),
              ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _rideDetailsCard(Color primary, Color forest, Color sand) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: _lobbyMapPreview(),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.1),
                        Colors.black.withValues(alpha: 0.7),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _badge(Icons.calendar_today, _dateLabel(), primary),
                    if (_weatherSnapshot != null)
                      GestureDetector(
                        onTap: _showWeatherDetailsBottomSheet,
                        child: _badge(
                          Icons.cloud_rounded,
                          _weatherSnapshot!.displayText,
                          Colors.blue.shade700,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _rideTitle(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 16,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _timeLabel(),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          Icons.place,
                          size: 16,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _destinationLabel(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _showRouteDetails,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(20),
              ),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: sand.withValues(alpha: 0.6)),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(Icons.route, color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _routeStripLabel(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: forest,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.grey.shade400),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lobbyMapPreview() {
    final start = _parseLatLng(_startLocationLabel());
    final end = _parseLatLng(_destinationLabel());
    final center = start ?? end;

    if (center == null) {
      return const ColoredBox(
        color: AppColors.surfaceAlt,
        child: Center(child: Text('Route coordinates are not available yet.')),
      );
    }

    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: 12.5,
        minZoom: 3,
        maxZoom: 18,
      ),
      children: [
        openStreetMapTiles(),
        const OpenStreetMapCredit(),
        if (start != null || end != null)
          MarkerLayer(
            markers: [
              if (start != null)
                Marker(
                  point: start,
                  width: 34,
                  height: 34,
                  child: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.green,
                    size: 28,
                  ),
                ),
              if (end != null)
                Marker(
                  point: end,
                  width: 34,
                  height: 34,
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Colors.deepOrange,
                    size: 28,
                  ),
                ),
            ],
          ),
        if (start != null && end != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [start, end],
                strokeWidth: 4,
                color: Colors.deepOrange.withValues(alpha: 0.75),
              ),
            ],
          ),
      ],
    );
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _waitingForHostCard(Color primary) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_top_rounded, color: primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Waiting for the host to start the ride.',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _joinRequests(Color primary) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications_active, color: primary),
                    const SizedBox(width: 8),
                    Text(
                      "Join Requests",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "${pendingRequests.length} Pending",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!joinRequestFeatureAvailable)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Text(
                "No join requests yet.",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (pendingRequests.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Text(
                "No join requests yet.",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            ...pendingRequests.map((request) {
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.grey.shade100)),
                ),
                child: Row(
                  children: [
                    _avatar(
                      url: request.avatarUrl,
                      name: request.name,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            request.bike,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _rejectJoinRequest(request),
                      icon: const Icon(Icons.close, size: 18),
                      color: Colors.red.shade500,
                    ),
                    IconButton(
                      onPressed: () => _approveJoinRequest(request),
                      icon: const Icon(Icons.check, size: 18),
                      color: primary,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _participants(Color primary, Color forest) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "The Crew",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: forest,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "Crew: ${crew.length}/$maxRiders",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  "Live: $liveCrewCount",
                  style: TextStyle(
                    fontSize: 11,
                    color: primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: crew.length + 1,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.64,
          ),
          itemBuilder: (context, index) {
            if (index == crew.length) return _inviteCard(primary);
            return _participantCard(
              member: crew[index],
              primary: primary,
              forest: forest,
            );
          },
        ),
      ],
    );
  }

  Widget _participantCard({
    required _LobbyMember member,
    required Color primary,
    required Color forest,
  }) {
    final isCurrent = member.id.isNotEmpty && member.id == currentUserId;
    final displayName = isCurrent ? "You" : member.name;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: member.isHost ? primary : Colors.transparent,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            children: [
              _avatar(url: member.avatarUrl, name: displayName, radius: 28),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: forest,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            member.bike,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (member.isHost)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                "HOST",
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _avatar({
    required String url,
    required String name,
    required double radius,
  }) {
    final clean = url.trim();
    final initial =
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    if (clean.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFF2F4F7),
        child: ClipOval(
          child: Image.network(
            clean,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder:
                (_, __, ___) => Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: AppColors.forest,
                      fontWeight: FontWeight.w800,
                      fontSize: radius * 0.7,
                    ),
                  ),
                ),
          ),
        ),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFF2F4F7),
      child: Text(
        initial,
        style: TextStyle(
          color: AppColors.forest,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.7,
        ),
      ),
    );
  }

  Widget _inviteCard(Color primary) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _showInviteActions,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.grey.shade300,
              style: BorderStyle.solid,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Icon(Icons.add, color: primary),
              ),
              const SizedBox(height: 8),
              Text(
                "Invite",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _briefing(Color forest) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isCurrentUserHost() ? _editBriefing : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: forest.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: forest.withValues(alpha: 0.1)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info, color: forest),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Ride Briefing",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (_isCurrentUserHost()) ...[
                      const SizedBox(height: 2),
                      Text(
                        "Tap to add or edit briefing",
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _description(),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isCurrentUserHost())
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: Colors.grey.shade600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _rideActionPanel(Color primary, Color primaryDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Sync route and Edit details used to sit above this. Start ride is
          // the only thing a host needs from the lobby; route and detail edits
          // belong to ride creation, and Edit Ride Briefing is still in the
          // overflow menu.
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _startRide,
              icon: const Icon(Icons.two_wheeler_rounded, color: Colors.white),
              label: const Text('Start ride'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 6,
                shadowColor: primary.withValues(alpha: 0.22),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _bottomActions(Color primary, Color primaryDark) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isCurrentUserHost()) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addRouteDialog,
                  icon: const Icon(Icons.add_road),
                  label: const Text(
                    "SYNC ROUTE FROM GOOGLE MAPS",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: primary, width: 2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _startRide,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 6,
                  shadowColor: primary.withValues(alpha: 0.25),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.two_wheeler, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      "START RIDE",
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: _editRideDetailsDialog,
              child: Text(
                "EDIT RIDE DETAILS",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addRouteDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Sync Route'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Paste a Google Maps link to sync the route with all riders.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    hintText: 'https://maps.app.goo.gl/...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Extract Route'),
              ),
            ],
          ),
    );

    if (result != null && result.isNotEmpty) {
      unawaited(_processRouteLink(result));
    }
  }

  Future<void> _processRouteLink(String link) async {
    setState(() => loading = true);
    try {
      // Validate URL format
      if (!RouteParser.isValidGoogleMapsUrl(link)) {
        throw Exception(
          'Invalid Google Maps URL. Please use a valid Google Maps link.',
        );
      }

      // Extract destination coordinates using the parser
      final destination = RouteParser.parseGoogleMapsLink(link);
      if (destination == null) {
        throw Exception(
          'Could not extract coordinates from the link. Make sure the link contains a location.',
        );
      }

      // Save to Supabase using the service method
      final success = await _rideService.saveRouteFromGoogleMapsLink(
        rideId: widget.rideId,
        destinationLat: destination.latitude,
        destinationLng: destination.longitude,
      );

      if (success) {
        _showInfo(
          'Route synced successfully! Riders will see this destination.',
        );
      } else {
        throw Exception('Failed to save route. Please try again.');
      }
    } catch (e) {
      _showInfo('Failed to extract route: $e');
    } finally {
      await _reloadLobbyData();
    }
  }
}

class _LobbyMember {
  const _LobbyMember({
    required this.id,
    required this.name,
    required this.bike,
    required this.avatarUrl,
    required this.isHost,
    required this.isLive,
  });

  final String id;
  final String name;
  final String bike;
  final String avatarUrl;
  final bool isHost;
  final bool isLive;
}

class _LobbyRequest {
  const _LobbyRequest({
    required this.id,
    required this.userId,
    required this.name,
    required this.bike,
    required this.avatarUrl,
  });

  final String id;
  final String userId;
  final String name;
  final String bike;
  final String avatarUrl;
}
