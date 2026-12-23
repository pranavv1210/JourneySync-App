import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_theme.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/premium/premium_toast.dart';
import '../services/app_navigation.dart';
import '../services/app_session_guard.dart';
import '../services/auth_service.dart';
import '../services/feedback_prompt_service.dart';
import '../services/geocoding_service.dart';
import 'login_screen.dart';
import 'create_ride_screen.dart';
import 'nearby_rides_screen.dart';
import '../services/ride_service.dart';
import '../services/supabase_service.dart';
import '../services/weather_service.dart';
import 'ride_history_screen.dart';
import 'ride_lobby_screen.dart';
import 'ride_summary_screen.dart';
import 'ride_mode_screen.dart';
import '../widgets/feedback_sheet.dart';
import '../widgets/app_dialog.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_main_bottom_nav.dart';
import '../widgets/ride_loading_indicator.dart';
import '../widgets/ride_map_thumbnail.dart';
import '../widgets/weather_loading_tile.dart';
import '../models/ride_record.dart';
import '../coordinators/active_ride_coordinator.dart';
import '../coordinators/notification_coordinator.dart';
import '../services/ride_analytics_engine.dart';
import '../services/bike_mode_service.dart';
import '../widgets/bike_mode_switch.dart';
import 'notification_center_screen.dart';
import 'ride_mode_settings_screen.dart';
import 'ride_now_screen.dart';
import '../widgets/stitch_shell_components.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  final SupabaseService _supabaseService = SupabaseService();
  final RideService _rideService = RideService();
  final WeatherService _weatherService = WeatherService();

  String name = 'Rider';
  String _homeCity = '';
  String bike = 'No bike added';
  String userPhone = '';
  String userId = '';
  String loadError = '';
  String weatherText = 'Weather unavailable';
  String activeBikeImagePath = '';
  WeatherSnapshot? weatherSnapshot;
  Map<String, String>? activeGarageBike;

  bool loading = false;
  bool refreshingHome = false;
  bool refreshingWeather = false;
  String rideActionLoadingId = '';
  List<RideRecord> recentRides = [];
  List<RideRecord> nearbyRides = [];
  bool _feedbackPromptShowing = false;
  Timer? _rideModeTicker;
  DateTime? weatherUpdatedAt;
  List<RideAnalyticsSnapshot>? _activity;
  RealtimeChannel? _homeChannel;
  String? _watchedProfile;
  Timer? _dataRefresh;
  bool _realtimeRefreshPending = false;
  bool _rideRefreshInFlight = false;

  @override
  void initState() {
    super.initState();
    BikeModeService.instance.addListener(_onBikeModeChanged);
    _rideModeTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && BikeModeService.instance.enabled) setState(() {});
    });
    unawaited(FeedbackPromptService.instance.recordHomeSession());
    _hydrateFromCache();
    _loadHomeData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    BikeModeService.instance.removeListener(_onBikeModeChanged);
    _rideModeTicker?.cancel();
    _dataRefresh?.cancel();
    final channel = _homeChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  void _onBikeModeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didPopNext() {
    _loadHomeData();
  }

  Future<void> _loadHomeData({bool showBlockingLoader = false}) async {
    if (!mounted || refreshingHome || loading) return;
    if (Supabase.instance.client.auth.currentSession == null) {
      await AuthService().clearSession();
      if (!mounted) return;
      unawaited(replaceAllWithAppRoute(context, const LoginScreen()));
      return;
    }
    setState(() {
      if (showBlockingLoader) {
        loading = true;
      } else {
        refreshingHome = true;
      }
      loadError = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedUserId = prefs.getString('userId') ?? '';
      final cachedPhone = prefs.getString('userPhone') ?? '';
      final cachedName = prefs.getString('userName') ?? 'Rider';
      final cachedBike = prefs.getString('userBike') ?? 'No bike added';
      var resolvedId = cachedUserId.trim();
      var resolvedPhone = cachedPhone.trim();
      var resolvedName = cachedName.trim();
      var resolvedBike = cachedBike.trim();
      var profileErrorText = '';
      var fetchedRecent = <RideRecord>[];
      Map<String, String>? fetchedActiveBike;

      Map<String, dynamic>? userRow;
      try {
        userRow = await _loadProfileWithRetry(
          cachedUserId: cachedUserId,
          cachedPhone: cachedPhone,
          cachedName: cachedName,
          cachedBike: cachedBike,
        );
        if (userRow == null) {
          profileErrorText =
              'Please sign in again. No active profile session was found.';
        }
      } catch (error, stackTrace) {
        _logProfileLoadError(error, stackTrace);
        profileErrorText = _humanizeLoadError(error);
      }

      resolvedId = (userRow?['id'] ?? resolvedId).toString().trim();
      resolvedPhone = (userRow?['phone'] ?? resolvedPhone).toString().trim();
      resolvedName = (userRow?['name'] ?? resolvedName).toString().trim();
      resolvedBike = (userRow?['bike'] ?? resolvedBike).toString().trim();
      final resolvedAvatarUrl =
          (userRow?['avatar_url'] ?? prefs.getString('userAvatarUrl') ?? '')
              .toString()
              .trim();

      if (resolvedId.isNotEmpty) {
        await prefs.setString('userId', resolvedId);
        unawaited(AppSessionGuard.instance.start(resolvedId));
        unawaited(NotificationCoordinator.instance.start(resolvedId));
        try {
          final remoteGarage = await _supabaseService.fetchGarage(
            userId: resolvedId,
          );
          if (remoteGarage != null && remoteGarage.bikes.isNotEmpty) {
            final upgradedBikes = await _upgradeLocalGaragePhotos(
              remoteGarage.bikes,
              resolvedId,
              remoteGarage.activeBikeId,
            );
            await prefs.setStringList(
              'garageBikes',
              upgradedBikes.map(_encodeGarageBike).toList(),
            );
            if (remoteGarage.activeBikeId.trim().isNotEmpty) {
              await prefs.setString(
                'userActiveBikeId',
                remoteGarage.activeBikeId,
              );
            }
          }
        } catch (_) {}
      }
      if (resolvedPhone.isNotEmpty) {
        await prefs.setString('userPhone', resolvedPhone);
      }
      await prefs.setString(
        'userName',
        resolvedName.isNotEmpty ? resolvedName : 'Rider',
      );
      await prefs.setString(
        'userBike',
        resolvedBike.isNotEmpty ? resolvedBike : 'No bike added',
      );
      if (resolvedAvatarUrl.isNotEmpty) {
        await prefs.setString('userAvatarUrl', resolvedAvatarUrl);
      }

      var ridesLoaded = false;
      if (resolvedId.isNotEmpty) {
        try {
          fetchedRecent = await _rideService.fetchRecentRides(
            resolvedId,
            limit: 50,
          );
          ridesLoaded = true;
        } catch (error) {
          debugPrint('Home ride fetch failed: ${error.runtimeType}');
          profileErrorText = 'Could not refresh rides. Pull down to try again.';
        }
      }
      final updatedBikeImagePath = _resolveActiveBikeImagePath(prefs);
      fetchedActiveBike = _resolveActiveBikeDetails(prefs);

      if (!mounted) return;
      setState(() {
        name = resolvedName.isNotEmpty ? resolvedName : 'Rider';
        _homeCity =
            (userRow?['home_city'] ?? prefs.getString('userHomeCity') ?? '')
                .toString()
                .trim();
        bike = resolvedBike.isNotEmpty ? resolvedBike : 'No bike added';
        activeBikeImagePath = updatedBikeImagePath;
        activeGarageBike = fetchedActiveBike;
        userId = resolvedId;
        userPhone = resolvedPhone;
        if (ridesLoaded) recentRides = fetchedRecent;
        loadError = profileErrorText;
      });
      if (resolvedId.isNotEmpty) {
        _watchHomeRides(resolvedId);
        if (ridesLoaded) await _loadActivityFor(fetchedRecent);
      }
      unawaited(BikeModeService.instance.initialize(profileId: resolvedId));
    } catch (error, stackTrace) {
      _logProfileLoadError(error, stackTrace);
      if (!mounted) return;
      setState(() => loadError = _humanizeLoadError(error));
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          refreshingHome = false;
        });
        if (_realtimeRefreshPending) _scheduleRideRefresh();
        unawaited(_maybeShowFeedbackPrompt());
      }
    }
  }

  void _watchHomeRides(String profileId) {
    if (_watchedProfile == profileId) return;
    final client = Supabase.instance.client;
    final oldChannel = _homeChannel;
    if (oldChannel != null) unawaited(client.removeChannel(oldChannel));
    _watchedProfile = profileId;
    final ownerFilter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'host_id',
      value: profileId,
    );
    final memberFilter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'member_id',
      value: profileId,
    );
    _homeChannel = client
        .channel('home-rides:${identityHashCode(this)}:$profileId')
        .onPostgresChanges(
          schema: 'public',
          table: 'rides',
          event: PostgresChangeEvent.all,
          filter: ownerFilter,
          callback: (_) => _scheduleRideRefresh(),
        )
        .onPostgresChanges(
          schema: 'public',
          table: 'ride_members',
          event: PostgresChangeEvent.all,
          filter: memberFilter,
          callback: (_) => _scheduleRideRefresh(),
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _scheduleRideRefresh();
          }
        });
  }

  void _scheduleRideRefresh() {
    if (!mounted) return;
    _realtimeRefreshPending = true;
    _dataRefresh?.cancel();
    _dataRefresh = Timer(const Duration(milliseconds: 350), () {
      if (mounted && !loading && !refreshingHome && !_rideRefreshInFlight) {
        unawaited(_refreshRideActivity());
      }
    });
  }

  Future<void> _refreshRideActivity() async {
    final profileId = userId;
    if (profileId.isEmpty) return;
    _realtimeRefreshPending = false;
    _rideRefreshInFlight = true;
    try {
      final rides = await _rideService.fetchRecentRides(profileId, limit: 50);
      if (!mounted || userId != profileId) return;
      setState(() => recentRides = rides);
      await _loadActivityFor(rides);
    } catch (error) {
      debugPrint('Home ride refresh failed: ${error.runtimeType}');
    } finally {
      _rideRefreshInFlight = false;
      if (_realtimeRefreshPending) _scheduleRideRefresh();
    }
  }

  Future<void> _loadActivityFor(List<RideRecord> rides) async {
    final ids =
        rides.where((ride) => ride.isCompleted).map((ride) => ride.id).toSet();
    final snapshots = await RideAnalyticsEngine.loadAll();
    if (!mounted || !identical(recentRides, rides)) return;
    setState(() {
      _activity =
          snapshots.where((snapshot) => ids.contains(snapshot.rideId)).toList();
    });
  }

  bool get _weatherUnavailable {
    return weatherText.trim().isEmpty ||
        weatherText.toLowerCase().contains('weather unavailable');
  }

  bool get _showWeatherAnimation {
    return refreshingHome || refreshingWeather || _weatherUnavailable;
  }

  String _weatherAgeLabel() {
    final updated = weatherUpdatedAt;
    if (updated == null) return 'cached';
    final minutes = DateTime.now().difference(updated).inMinutes;
    if (minutes < 1) return 'now';
    if (minutes < 60) return '${minutes}m ago';
    final hours = minutes ~/ 60;
    return hours < 24 ? '${hours}h ago' : 'cached';
  }

  Future<void> _refreshHomeWeather() async {
    if (refreshingWeather) return;
    setState(() {
      refreshingWeather = true;
      if (_weatherUnavailable) {
        weatherSnapshot = null;
      }
    });
    try {
      final weather = await _weatherService.fetchCurrentWeather();
      if (!mounted) return;
      String? weatherToCache;
      DateTime? weatherCacheTime;
      setState(() {
        if (weather != null && weather.displayText.trim().isNotEmpty) {
          weatherSnapshot = weather;
          weatherText = weather.displayText.trim();
          weatherUpdatedAt = DateTime.now();
          weatherToCache = weatherText;
          weatherCacheTime = weatherUpdatedAt;
        } else if (weatherSnapshot == null) {
          weatherText = 'Weather unavailable';
        }
      });
      if (weatherToCache != null && weatherCacheTime != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cachedWeatherText', weatherToCache!);
        await prefs.setString(
          'cachedWeatherUpdatedAt',
          weatherCacheTime!.toIso8601String(),
        );
      }
    } catch (error) {
      debugPrint('Weather refresh failed: $error');
      if (!mounted) return;
      setState(() {
        if (weatherSnapshot == null) {
          weatherText = 'Weather unavailable';
        }
      });
    } finally {
      if (mounted) {
        setState(() => refreshingWeather = false);
      }
    }
  }

  Future<void> _handleWeatherTap() async {
    await _refreshHomeWeather();
    if (!mounted) return;
    unawaited(_showWeatherDetails());
  }

  Future<List<Map<String, String>>> _upgradeLocalGaragePhotos(
    List<Map<String, String>> source,
    String ownerId,
    String activeId,
  ) async {
    var changed = false;
    final upgraded = <Map<String, String>>[];
    for (final bike in source) {
      final copy = Map<String, String>.from(bike);
      final imagePath = (copy['imagePath'] ?? '').trim();
      final bikeId = (copy['id'] ?? '').trim();
      if (ownerId.isNotEmpty &&
          bikeId.isNotEmpty &&
          imagePath.isNotEmpty &&
          !imagePath.startsWith('http') &&
          File(imagePath).existsSync()) {
        try {
          final uploaded = await _supabaseService.uploadBikePhoto(
            userId: ownerId,
            bikeId: bikeId,
            bytes: await File(imagePath).readAsBytes(),
          );
          copy['imagePath'] = uploaded;
          changed = true;
        } catch (error) {
          debugPrint('Garage photo upgrade skipped for $bikeId: $error');
        }
      }
      upgraded.add(copy);
    }
    if (changed) {
      unawaited(
        _supabaseService.saveGarage(
          userId: ownerId,
          bikes: upgraded,
          activeBikeId: activeId,
        ),
      );
    }
    return upgraded;
  }

  Future<void> _hydrateFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      userId = (prefs.getString('userId') ?? '').trim();
      userPhone = (prefs.getString('userPhone') ?? '').trim();
      name = (prefs.getString('userName') ?? 'Rider').trim();
      _homeCity = (prefs.getString('userHomeCity') ?? '').trim();
      bike = (prefs.getString('userBike') ?? 'No bike added').trim();
      activeBikeImagePath = _resolveActiveBikeImagePath(prefs);
      activeGarageBike = _resolveActiveBikeDetails(prefs);
      final cachedWeather = (prefs.getString('cachedWeatherText') ?? '').trim();
      if (cachedWeather.isNotEmpty) weatherText = cachedWeather;
      weatherUpdatedAt = DateTime.tryParse(
        prefs.getString('cachedWeatherUpdatedAt') ?? '',
      );
    });
    unawaited(BikeModeService.instance.initialize(profileId: userId));
  }

  String _resolveActiveBikeImagePath(SharedPreferences prefs) {
    final activeId = (prefs.getString('userActiveBikeId') ?? '').trim();
    final rows = prefs.getStringList('garageBikes') ?? const <String>[];
    Map<String, String>? fallbackBike;
    for (final row in rows) {
      final parts = row.split('|');
      if (parts.length < 7) continue;
      final bike = {'id': parts[0], 'imagePath': parts[6]};
      fallbackBike ??= bike;
      if (bike['id'] == activeId) {
        final path = bike['imagePath'] ?? '';
        return _isRenderableImagePath(path) ? path : '';
      }
    }
    final fallbackPath = fallbackBike?['imagePath'] ?? '';
    return _isRenderableImagePath(fallbackPath) ? fallbackPath : '';
  }

  Map<String, String>? _resolveActiveBikeDetails(SharedPreferences prefs) {
    final activeId = (prefs.getString('userActiveBikeId') ?? '').trim();
    final rows = prefs.getStringList('garageBikes') ?? const <String>[];
    Map<String, String>? fallbackBike;
    for (final row in rows) {
      final parts = row.split('|');
      if (parts.length < 7) continue;
      final bike = {
        'id': parts[0],
        'brand': parts[1],
        'model': parts[2],
        'cc': parts[3],
        'nickname': parts[4],
        'fuelType': parts[5],
        'imagePath': parts[6],
      };
      fallbackBike ??= bike;
      if (bike['id'] == activeId) return bike;
    }
    return fallbackBike;
  }

  String _encodeGarageBike(Map<String, String> bike) {
    String clean(String? value) => (value ?? '').replaceAll('|', ' ');
    return '${clean(bike['id'])}|${clean(bike['brand'])}|${clean(bike['model'])}|${clean(bike['cc'])}|${clean(bike['nickname'])}|${clean(bike['fuelType'])}|${clean(bike['imagePath'])}';
  }

  bool _isRenderableImagePath(String? path) {
    final value = (path ?? '').trim();
    if (value.isEmpty) return false;
    if (value.startsWith('http')) return true;
    return File(value).existsSync();
  }

  Future<Map<String, dynamic>?> _loadProfileWithRetry({
    required String cachedUserId,
    required String cachedPhone,
    required String cachedName,
    required String cachedBike,
  }) async {
    Future<Map<String, dynamic>?> load() {
      return _supabaseService.fetchOrCreateCurrentUserProfile(
        cachedUserId: cachedUserId,
        cachedPhone: cachedPhone,
        cachedName: cachedName,
        cachedBike: cachedBike,
      );
    }

    try {
      return await load().timeout(const Duration(seconds: 15));
    } on TimeoutException catch (error, stackTrace) {
      _logProfileLoadError(error, stackTrace);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return load().timeout(const Duration(seconds: 15));
    }
  }

  void _logProfileLoadError(Object error, StackTrace stackTrace) {
    debugPrint('PROFILE LOAD ERROR: $error');
    debugPrint(stackTrace.toString());
  }

  Future<void> _confirmExitApp() async {
    final shouldExit = await showAppConfirmDialog(
      context,
      title: 'Exit JourneySync?',
      message: 'Your active sync state stays saved. Close the app now?',
      confirmLabel: 'Exit',
      cancelLabel: 'Stay',
      destructive: true,
    );
    if (!mounted || shouldExit != true) return;
    unawaited(SystemNavigator.pop());
  }

  @override
  Widget build(BuildContext context) {
    if (loading && recentRides.isEmpty && nearbyRides.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [const RideLoadingIndicator(label: 'Loading your rides')],
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final tab = AuthenticatedAppShell.selectedTabOf(context);
        if (tab != null && tab != AppMainTab.home) {
          AuthenticatedAppShell.select(context, AppMainTab.home);
          return;
        }
        unawaited(_confirmExitApp());
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: NotificationCoordinator.instance,
                    builder: (context, _) {
                      final unread =
                          NotificationCoordinator.instance.unreadCount;
                      return StitchShellHeader(
                        title: 'JourneySync',
                        brand: Image.asset(
                          'assets/app_icon.png',
                          width: 28,
                          height: 28,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                        actionIcon: Icons.notifications_none_rounded,
                        actionLabel:
                            unread == 0
                                ? 'Notifications'
                                : 'Notifications, $unread unread',
                        preview: true,
                        notificationDot: unread > 0,
                        onAction:
                            () => pushAppRoute(
                              context,
                              const NotificationCenterScreen(),
                            ),
                      );
                    },
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadHomeData,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (loadError.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      color: AppColors.primary,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        loadError,
                                        style: AppTypography.bodySmall.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _buildGreeting(),
                            const SizedBox(height: 12),
                            _buildStitchQuickActions(),
                            const SizedBox(height: 24),
                            _buildWeeklySummary(),
                            const SizedBox(height: 24),
                            _buildUpcomingGroupRide(),
                            _buildResumeRideCard(),
                            const SizedBox(height: 24),
                            _buildRecentJourneys(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AppMainBottomNav(
          currentTab: AppMainTab.home,
        ),
      ),
    );
  }

  String _humanizeLoadError(Object error) {
    if (error is TimeoutException) {
      return 'You’re offline. Pull down to try again.';
    }
    if (error is PostgrestException) {
      final code = (error.code ?? '').trim();
      final message = error.message.toLowerCase();
      if (code == 'PGRST116') {
        return 'Creating your profile...';
      }
      if (code == '42501' || message.contains('row-level security')) {
        return 'Your profile is unavailable. Sign in again to restore access.';
      }
      if (code == '401' ||
          code == '403' ||
          code == 'PGRST301' ||
          message.contains('jwt') ||
          message.contains('unauthorized') ||
          message.contains('forbidden')) {
        return 'Please sign in again.';
      }
      return 'Could not refresh your profile. Pull down to try again.';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socket') || raw.contains('timeout')) {
      return 'You’re offline. Pull down to try again.';
    }
    if (raw.contains('no active profile session') ||
        raw.contains('session expired')) {
      return 'Please sign in again.';
    }
    return 'Could not refresh your profile. Pull down to try again.';
  }

  Widget _buildGreeting() {
    final now = DateTime.now();
    final place = _homeCity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${DateFormat('EEEE, d MMM').format(now)}${place.isEmpty ? '' : ' · $place'}',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          'Good ${now.hour < 12
              ? 'morning'
              : now.hour < 17
              ? 'afternoon'
              : 'evening'}, $name',
          style: AppTypography.headlineLarge,
        ),
      ],
    );
  }

  Widget _buildStitchQuickActions() {
    Widget action(
      String label,
      IconData icon,
      VoidCallback onTap, {
      bool primary = false,
    }) => Expanded(
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: primary ? AppColors.primary : AppColors.surfaceAlt,
          foregroundColor:
              primary ? AppColors.textOnDark : AppColors.textPrimary,
          side:
              primary
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.divider),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
    );
    return Row(
      children: [
        action(
          'Record ride',
          Icons.radio_button_checked_rounded,
          () => Navigator.push(context, buildAppRoute(const RideNowScreen())),
          primary: true,
        ),
        const SizedBox(width: 12),
        action(
          'Group ride',
          Icons.groups_outlined,
          () =>
              Navigator.push(context, buildAppRoute(const CreateRideScreen())),
        ),
      ],
    );
  }

  Widget _buildWeeklySummary() {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    final rides = _activity?.where((item) => item.startedAt.isAfter(cutoff));
    final distance = rides?.fold<double>(
      0,
      (sum, ride) => sum + ride.distanceKm,
    );
    final seconds = rides?.fold<int>(
      0,
      (sum, ride) => sum + ride.durationSeconds,
    );
    final elevation = rides?.fold<double>(
      0,
      (sum, ride) => sum + ride.elevationGainM,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('This week', style: AppTypography.titleMedium),
            TextButton(
              onPressed: () => pushAppRoute(context, const RideHistoryScreen()),
              child: const Text('History'),
            ),
          ],
        ),
        StitchMetricStrip(
          large: true,
          metrics: [
            (
              label: 'Distance',
              value:
                  distance == null ? '—' : '${distance.toStringAsFixed(1)} km',
            ),
            (
              label: 'Duration',
              value:
                  seconds == null
                      ? '—'
                      : RideAnalyticsEngine.durationText(seconds),
            ),
            (
              label: 'Elevation',
              value: elevation == null ? '—' : '+${elevation.round()} m',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUpcomingGroupRide() {
    final scheduled =
        recentRides
            .where(
              (ride) =>
                  ride.isScheduled &&
                  !ride.isCancelled &&
                  ride.rideMode.toLowerCase() == 'group',
            )
            .toList()
          ..sort(
            (a, b) => (a.startTime ?? DateTime(9999)).compareTo(
              b.startTime ?? DateTime(9999),
            ),
          );
    final upcoming = scheduled.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Upcoming group ride', style: AppTypography.titleMedium),
        const SizedBox(height: 8),
        PremiumCard(
          child:
              upcoming == null
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your next adventure starts here',
                        style: AppTypography.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create a group ride and invite your crew.',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed:
                            () =>
                                pushAppRoute(context, const CreateRideScreen()),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text('Create your first ride'),
                      ),
                    ],
                  )
                  : _buildUpcomingRideCard(upcoming),
        ),
      ],
    );
  }

  Widget _buildUpcomingRideCard(RideRecord ride) {
    final count = ride.participantCount;
    final start = ride.startTime?.toLocal();
    final meetingPoint = _shortPlace(ride.startLocation);
    final metadata = [
      if (ride.creatorId == userId) 'Hosting',
      if (count > 0) count == 1 ? '1 rider joined' : '$count riders joined',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_rideDisplayName(ride), style: AppTypography.titleLarge),
                  if (metadata.isNotEmpty)
                    Text(
                      metadata,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.forestDark,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  ride.status.toLowerCase() == 'ready' ? 'Ready' : 'Scheduled',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.forestLight,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (start != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.schedule_outlined,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  DateFormat('EEE, d MMM · h:mm a').format(start),
                  style: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                meetingPoint.isEmpty
                    ? 'Meeting point in lobby'
                    : 'Meet at $meetingPoint',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(40, 40)),
              onPressed:
                  () => pushAppRoute(context, RideLobbyScreen(rideId: ride.id)),
              child: const Text('Open lobby'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _setBikeMode(bool enabled) async {
    final service = BikeModeService.instance;
    if (enabled &&
        Platform.isAndroid &&
        !service.capability.callScreeningGranted) {
      final continueSetup = await showAppConfirmDialog(
        context,
        title: 'Allow call rejection?',
        message:
            'Android calls this the "caller ID & spam" role. It lets JourneySync reject calls only while Ride Mode is active. Your Phone app stays unchanged.',
        confirmLabel: 'Continue',
        cancelLabel: 'Not now',
      );
      if (continueSetup != true || !mounted) return;
    }
    final capability = await service.setEnabled(enabled);
    if (!mounted) return;
    if (!enabled) {
      showPremiumToast(
        context,
        'Ride Mode off. Calls will ring normally.',
        type: PremiumToastType.info,
      );
      if (Platform.isAndroid &&
          service.restoreCallerIdAfterRide &&
          capability.callScreeningGranted) {
        final restore = await showAppConfirmDialog(
          context,
          title: 'Restore your caller ID app?',
          message:
              'Ride Mode is already off. Android requires you to manually choose Phone, Truecaller, or your previous caller ID & spam app on the next screen.',
          confirmLabel: 'Open settings',
          cancelLabel: 'Keep JourneySync',
        );
        if (restore == true) {
          await service.openCallerIdSettings();
        }
      }
    } else if (capability.fullyReady) {
      showPremiumToast(
        context,
        'Ride Mode active. Incoming calls will be declined.',
        type: PremiumToastType.success,
      );
    } else if (!service.enabled) {
      showPremiumToast(
        context,
        capability.callScreeningAvailable
            ? 'Ride Mode was not turned on. Select JourneySync for caller ID & spam access.'
            : 'Ride Mode call rejection is not supported on this phone.',
        type: PremiumToastType.warning,
      );
      if (capability.callScreeningAvailable) {
        await _showRideModeAccessRecovery();
      }
    } else {
      showPremiumToast(
        context,
        !capability.contactsGranted
            ? 'Ride Mode is active. Allow Contacts so saved callers are handled too.'
            : 'Ride Mode is active. Call rejection works, but automatic SMS still needs access.',
        type: PremiumToastType.warning,
      );
    }
  }

  Future<void> _showRideModeAccessRecovery() async {
    final retrySetup = await showAppConfirmDialog(
      context,
      title: 'Select JourneySync',
      message:
          'Android did not grant caller ID & spam access. Continue and choose JourneySync. If your phone skips that prompt, JourneySync will open Default apps so you can select Caller ID & spam, then return automatically.',
      confirmLabel: 'Continue setup',
      cancelLabel: 'Not now',
    );
    if (retrySetup != true || !mounted) return;
    final service = BikeModeService.instance;
    final capability = await service.setEnabled(true);
    if (!mounted) return;
    if (capability.callScreeningGranted && service.enabled) {
      showPremiumToast(
        context,
        'Ride Mode active. Incoming calls will be declined.',
        type: PremiumToastType.success,
      );
    } else {
      showPremiumToast(
        context,
        'JourneySync is still not selected as the caller ID & spam app.',
        type: PremiumToastType.warning,
      );
    }
  }

  // Kept for the dedicated settings flow; the Stitch home no longer embeds it.
  // ignore: unused_element
  Widget _buildRideModeCard() {
    final service = BikeModeService.instance;
    final enabled = service.enabled;
    final busy = service.busy;
    final capability = service.capability;
    final status =
        busy
            ? 'SETTING UP'
            : enabled && capability.callScreeningGranted
            ? 'ACTIVE'
            : 'OFF';
    final detail =
        busy
            ? 'Waiting for Android call-screening access...'
            : enabled && capability.callScreeningGranted
            ? _rideModeActiveDetail(service)
            : Platform.isAndroid &&
                capability.callScreeningAvailable &&
                !capability.callScreeningGranted
            ? 'Turn on to set up call rejection'
            : 'Reject incoming calls while you ride';

    return Semantics(
      container: true,
      label: 'Ride Mode. $status. $detail',
      child: PremiumCard(
        onTap: _showRideModeDetails,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        color:
            enabled
                ? AppColors.primary.withValues(alpha: 0.09)
                : AppColors.surface,
        borderColor:
            enabled
                ? AppColors.primary.withValues(alpha: 0.42)
                : AppColors.divider,
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color:
                    enabled
                        ? AppColors.primary.withValues(alpha: 0.14)
                        : AppColors.background,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.two_wheeler_rounded,
                color: enabled ? AppColors.primary : AppColors.textSecondary,
                size: 25,
              ),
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
                          'Ride Mode',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color:
                              enabled
                                  ? AppColors.primary.withValues(alpha: 0.12)
                                  : AppColors.background,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          status,
                          style: AppTypography.caption.copyWith(
                            color:
                                enabled
                                    ? AppColors.primaryDark
                                    : AppColors.textTertiary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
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
            BikeModeSwitch(value: enabled, busy: busy, onChanged: _setBikeMode),
          ],
        ),
      ),
    );
  }

  String _rideModeActiveDetail(BikeModeService service) {
    final activatedAt = service.activatedAt;
    final elapsed =
        activatedAt == null
            ? Duration.zero
            : DateTime.now().difference(activatedAt);
    final time =
        elapsed.inHours > 0
            ? '${elapsed.inHours}h ${elapsed.inMinutes.remainder(60)}m'
            : '${elapsed.inMinutes.clamp(0, 999)}m';
    final action =
        service.capability.directSmsSupported && service.capability.smsGranted
            ? 'rejecting calls + replying'
            : 'rejecting incoming calls';
    return 'Active for $time - $action';
  }

  Future<void> _showRideModeDetails() async {
    await BikeModeService.instance.refreshCapability();
    if (!mounted) return;
    return showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        final service = BikeModeService.instance;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final capability = service.capability;
            Future<void> openSettings() async {
              Navigator.pop(context);
              await Navigator.push(
                this.context,
                buildAppRoute(const RideModeSettingsScreen()),
              );
            }

            Future<void> testMode() async {
              await service.refreshCapability();
              if (!context.mounted) return;
              final ready =
                  service.enabled && service.capability.callScreeningGranted;
              final result = await showAppConfirmDialog(
                context,
                title: ready ? 'Ride Mode is ready' : 'Finish setup first',
                message:
                    ready
                        ? 'Call this phone from another number. The call should be declined. Emergency, favorite, current ride-member, and repeat callers may ring based on your settings.'
                        : 'Turn on Ride Mode and grant Android caller ID & spam access before making a real test call.',
                confirmLabel: 'Done',
                cancelLabel: ready ? 'Settings' : 'Close',
              );
              if (result == false && ready && context.mounted) {
                await openSettings();
                return;
              }
              setSheetState(() {});
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ride Mode status',
                    style: AppTypography.headlineMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RideModeCheckRow(
                    label: 'Call rejection',
                    ready: capability.callScreeningGranted,
                  ),
                  _RideModeCheckRow(
                    label: 'Saved contacts',
                    ready: capability.contactsGranted,
                  ),
                  _RideModeCheckRow(
                    label: 'Automatic reply',
                    ready:
                        capability.directSmsSupported && capability.smsGranted,
                    unavailable: !capability.directSmsSupported,
                  ),
                  if (service.lastScreenedAt != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _lastCallDecisionColor(
                          service,
                        ).withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _lastCallDecisionIcon(service),
                            size: 20,
                            color: _lastCallDecisionColor(service),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _lastCallDecisionText(service),
                              style: AppTypography.labelLarge.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Selected reply',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    service.selectedMessage,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: testMode,
                      icon: const Icon(Icons.phone_in_talk_rounded),
                      label: const Text(
                        'Test Ride Mode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: openSettings,
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('Ride Mode settings'),
                    ),
                  ),
                  if (service.enabled) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: () async {
                          if (context.mounted) Navigator.pop(context);
                          await _setBikeMode(false);
                        },
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Turn off Ride Mode'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Color _lastCallDecisionColor(BikeModeService service) =>
      service.lastScreenedAction == 'rejected'
          ? AppColors.success
          : service.lastScreenedAction == 'allowed'
          ? AppColors.warning
          : AppColors.textTertiary;

  IconData _lastCallDecisionIcon(BikeModeService service) =>
      service.lastScreenedAction == 'rejected'
          ? Icons.phone_disabled_rounded
          : Icons.phone_in_talk_rounded;

  String _lastCallDecisionText(BikeModeService service) {
    final reason = switch (service.lastScreenedReason) {
      'emergency_contact' => 'an emergency-contact exception',
      'ride_member' => 'a current ride-member exception',
      'favorite_contact' => 'a favorite-contact exception',
      'repeat_caller' => 'the repeat-caller exception',
      'ride_mode_off' => 'Ride Mode was off',
      _ => '',
    };
    if (service.lastScreenedAction == 'rejected') {
      return 'Last incoming call: rejected by JourneySync.';
    }
    if (service.lastScreenedAction == 'allowed' && reason.isNotEmpty) {
      return 'Last incoming call: allowed because of $reason.';
    }
    return 'Last call reached JourneySync but was not rejected.';
  }

  // ignore: unused_element
  Widget _buildQuickStatus() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _handleWeatherTap,
            child: PremiumCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _showWeatherAnimation
                      ? const WeatherLoadingTile(compact: true)
                      : const WeatherLoadingTile(
                        compact: true,
                        animated: false,
                      ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          weatherUpdatedAt == null
                              ? 'Weather'
                              : 'Weather · ${_weatherAgeLabel()}',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                        Text(
                          _showWeatherAnimation ? 'Checking...' : weatherText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: _showBikeDetails,
            child: PremiumCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    clipBehavior: Clip.antiAlias,
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.18),
                      ),
                    ),
                    child:
                        activeBikeImagePath.isNotEmpty
                            ? activeBikeImagePath.startsWith('http')
                                ? Image.network(
                                  activeBikeImagePath,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                )
                                : Image.file(
                                  File(activeBikeImagePath),
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                )
                            : const Icon(
                              Icons.two_wheeler_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Bike',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                        Text(
                          bike,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showWeatherDetails() {
    final weather = weatherSnapshot;
    return showAppBottomSheet<void>(
      context,
      builder: (context) {
        return _DetailSheet(
          title: 'Weather',
          icon: Icons.wb_sunny_rounded,
          rows: [
            _DetailRow('Conditions', weatherText),
            if (weather != null) ...[
              _DetailRow('Temperature', '${weather.temperature.round()}°C'),
              _DetailRow('Rain chance', '${weather.rainChance}%'),
              _DetailRow('Wind', '${weather.windSpeed.round()} km/h'),
              _DetailRow(
                'Visibility',
                '${weather.visibility.toStringAsFixed(1)} km',
              ),
              _DetailRow('Sunrise', weather.sunrise),
              _DetailRow('Sunset', weather.sunset),
              _DetailRow(
                'Ride notes',
                weather.alerts.isEmpty
                    ? 'Good to ride.'
                    : weather.alerts.join(' '),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _showBikeDetails() {
    final garageBike = activeGarageBike;
    final vehicleName = bike.trim().isEmpty ? 'No bike added' : bike.trim();
    return showAppBottomSheet<void>(
      context,
      builder: (context) {
        return _DetailSheet(
          title: 'My Bike',
          icon: Icons.two_wheeler_rounded,
          imagePath: activeBikeImagePath,
          rows: [
            _DetailRow('Vehicle name', vehicleName),
            if (garageBike != null) ...[
              _DetailRow(
                'Model',
                '${garageBike['brand'] ?? ''} ${garageBike['model'] ?? ''}'
                    .trim(),
              ),
              _DetailRow(
                'CC',
                (garageBike['cc'] ?? '').trim().isEmpty
                    ? '-'
                    : '${garageBike['cc']} CC',
              ),
              _DetailRow(
                'Nickname',
                (garageBike['nickname'] ?? '').trim().isEmpty
                    ? '-'
                    : garageBike['nickname']!,
              ),
            ] else
              const _DetailRow(
                'Garage details',
                'Add a vehicle in Garage to show model, CC, and nickname.',
              ),
          ],
        );
      },
    );
  }

  // ignore: unused_element
  Widget _buildPrimaryActions() {
    final nearbySubtitle =
        nearbyRides.isEmpty
            ? 'No nearby rides right now'
            : '${nearbyRides.length} ride(s) found nearby';

    return Column(
      children: [
        // Create Ride Card
        GestureDetector(
          onTap: () async {
            unawaited(_recordFeedbackFeature('create_ride'));
            await Navigator.push(
              context,
              buildAppRoute(const CreateRideScreen()),
            );
            await _loadHomeData();
          },
          child: Container(
            height: 166,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xxl),
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              boxShadow: AppShadows.primary,
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -16,
                  top: 24,
                  bottom: 20,
                  width: 220,
                  child: Opacity(
                    opacity: 0.14,
                    child: CustomPaint(painter: _CreateRideRouteMarkPainter()),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.xxl),
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.82),
                          AppColors.primaryDark.withValues(alpha: 0.88),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Icon(
                          Icons.route_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Create Ride',
                        style: AppTypography.headlineMedium.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Plan a route and invite friends',
                        style: AppTypography.bodyMedium.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Nearby Rides Card
        GestureDetector(
          onTap: () async {
            unawaited(_recordFeedbackFeature('radar'));
            await Navigator.push(
              context,
              buildAppRoute(const NearbyRidesScreen()),
            );
            await _loadHomeData();
          },
          child: Container(
            height: nearbyRides.isEmpty ? 158 : 174,
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.xxl),
              border: Border.all(color: AppColors.primary, width: 2),
              boxShadow: AppShadows.lg,
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -26,
                  bottom: -30,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Positioned(
                  right: 38,
                  bottom: 22,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Icon(
                        Icons.near_me_rounded,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nearby Active Rides',
                      style: AppTypography.headlineSmall.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      nearbySubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (nearbyRides.isNotEmpty)
                  Positioned(
                    top: 4,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.success,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'LIVE',
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResumeRideCard() {
    return AnimatedBuilder(
      animation: ActiveRideCoordinator.instance,
      builder: (context, _) {
        final snapshot = ActiveRideCoordinator.instance.snapshot;
        final completedInRecent = recentRides.any(
          (ride) => ride.id == snapshot.rideId && ride.isCompleted,
        );
        if (!snapshot.hasActiveRide ||
            snapshot.status == ActiveRideStatus.completed ||
            completedInRecent) {
          return const SizedBox.shrink();
        }
        return PremiumCard(
          onTap: () async {
            await Navigator.push(
              context,
              buildAppRoute(RideModeScreen(rideId: snapshot.rideId)),
            );
            await _loadHomeData();
          },
          padding: const EdgeInsets.all(AppSpacing.lg),
          borderColor: AppColors.primary.withValues(alpha: 0.18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  Icons.navigation_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resume Ride',
                      style: AppTypography.titleMedium.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Your live session is still available.',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.textTertiary,
                size: 16,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecentJourneys() {
    final completed =
        recentRides.where((ride) => ride.isCompleted).toList()..sort(
          (a, b) => (b.endedAt ??
                  b.createdAt ??
                  DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(
                a.endedAt ??
                    a.createdAt ??
                    DateTime.fromMillisecondsSinceEpoch(0),
              ),
        );
    final ride = completed.firstOrNull;
    final stats =
        _activity?.where((item) => item.rideId == ride?.id).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Recent activity', style: AppTypography.titleMedium),
        const SizedBox(height: 8),
        if (ride == null)
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Start your journey', style: AppTypography.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Your first recorded ride will appear here.',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => pushAppRoute(context, const RideNowScreen()),
                  child: const Text('Record a ride'),
                ),
              ],
            ),
          )
        else
          PremiumCard(
            onTap:
                () => pushAppRoute(context, RideSummaryScreen(rideId: ride.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _rideDisplayName(ride),
                            style: AppTypography.titleLarge,
                          ),
                          Text(
                            '${_formatDate(ride.endedAt ?? ride.createdAt)} · ${ride.rideMode.toLowerCase() == 'solo' ? 'Solo ride' : 'Group ride'}',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.two_wheeler_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    if (ride.creatorId == userId)
                      PopupMenuButton<String>(
                        tooltip: 'Activity options',
                        enabled: rideActionLoadingId != ride.id,
                        onSelected: (_) => _confirmPermanentDeleteRide(ride),
                        itemBuilder:
                            (context) => const [
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete permanently'),
                              ),
                            ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                RideMapThumbnail(
                  ride: ride,
                  size: 96,
                  width: double.infinity,
                  radius: AppRadius.md,
                ),
                if (stats != null) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _recentMetric(
                        'Distance',
                        '${stats.distanceKm.toStringAsFixed(1)} km',
                      ),
                      _recentMetric(
                        'Duration',
                        RideAnalyticsEngine.durationText(stats.durationSeconds),
                      ),
                      _recentMetric(
                        'Elevation',
                        '+${stats.elevationGainM.round()} m',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _recentMetric(String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: AppTypography.titleMedium.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );

  /// Shortens a stored location to something that fits on a card.
  ///
  /// Start locations come from Nominatim as full display names such as
  /// "Bandra, Mumbai Suburban, Maharashtra, 400050, India", so only the leading
  /// component is worth showing. A bare "lat, lng" string has no useful name, so
  /// it is reported as a pinned point instead.
  String _shortPlace(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    if (parseLatLng(trimmed) != null) return 'Pinned location';
    final first = trimmed.split(',').first.trim();
    return first.isEmpty ? trimmed : first;
  }

  /// The ride's own name, falling back to its route rather than a bare "Ride"
  /// so every card is still identifiable when the host left the name blank.
  String _rideDisplayName(RideRecord ride) {
    final title = ride.title.trim();
    if (title.isNotEmpty) return title;
    final end = _shortPlace(ride.endLocation);
    if (end.isNotEmpty) return 'Ride to $end';
    return 'Untitled ride';
  }

  Future<void> _confirmPermanentDeleteRide(RideRecord ride) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Delete ride?',
      message: 'This permanently deletes this ride for everyone.',
      confirmLabel: 'Delete',
      cancelLabel: 'Cancel',
      destructive: true,
    );
    if (confirmed != true) return;

    await _runRideAction(
      rideId: ride.id,
      action: () async {
        await _rideService.deleteRideAsCreator(
          rideId: ride.id,
          creatorId: userId,
        );
        await RideAnalyticsEngine.deleteSnapshot(ride.id);
      },
      successMessage: 'Ride deleted.',
      failureMessage: 'Could not delete ride.',
    );
  }

  Future<void> _runRideAction({
    required String rideId,
    required Future<void> Function() action,
    required String successMessage,
    required String failureMessage,
  }) async {
    if (rideActionLoadingId.isNotEmpty) return;
    setState(() => rideActionLoadingId = rideId);
    try {
      await action();
      if (!mounted) return;
      showPremiumToast(context, successMessage, type: PremiumToastType.success);
      await _loadHomeData();
    } catch (error) {
      if (!mounted) return;
      showPremiumToast(
        context,
        '$failureMessage ${_rideActionError(error)}',
        type: PremiumToastType.error,
      );
    } finally {
      if (mounted) setState(() => rideActionLoadingId = '');
    }
  }

  String _rideActionError(Object error) {
    if (error is PostgrestException) {
      final code = (error.code ?? '').trim();
      if (code == '42501') return 'RLS policy is blocking this action.';
      if (code == 'PGRST204' || code == '42703') {
        return 'Missing required table column in Supabase schema.';
      }
    }
    final text = error.toString();
    return text.length > 120 ? text.substring(0, 120) : text;
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[(date.month - 1).clamp(0, 11)]} ${date.day}';
  }

  Future<void> _recordFeedbackFeature(String feature) {
    return FeedbackPromptService.instance.recordFeatureUse(feature);
  }

  Future<void> _maybeShowFeedbackPrompt() async {
    if (_feedbackPromptShowing || !mounted) return;
    final hasActiveRide = ActiveRideCoordinator.instance.snapshot.hasActiveRide;
    final shouldShow = await FeedbackPromptService.instance
        .shouldShowAutomaticPrompt(hasActiveRide: hasActiveRide);
    if (!shouldShow || !mounted) return;

    _feedbackPromptShowing = true;
    await FeedbackPromptService.instance.markPromptShown();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _feedbackPromptShowing = false;
        return;
      }
      await showJourneySyncFeedbackSheet(context);
      if (mounted) {
        _feedbackPromptShowing = false;
      }
    });
  }
}

class _RideModeCheckRow extends StatelessWidget {
  const _RideModeCheckRow({
    required this.label,
    required this.ready,
    this.unavailable = false,
  });

  final String label;
  final bool ready;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final color =
        ready
            ? AppColors.success
            : unavailable
            ? AppColors.textTertiary
            : AppColors.warning;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            ready ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Text(
            ready
                ? 'Ready'
                : unavailable
                ? 'Unavailable'
                : 'Needs access',
            style: AppTypography.labelSmall.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _DetailRow {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;
}

class _DetailSheet extends StatelessWidget {
  const _DetailSheet({
    required this.title,
    required this.icon,
    required this.rows,
    this.imagePath = '',
  });

  final String title;
  final IconData icon;
  final List<_DetailRow> rows;
  final String imagePath;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              clipBehavior: Clip.antiAlias,
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child:
                  imagePath.trim().isNotEmpty
                      ? imagePath.startsWith('http')
                          ? Image.network(imagePath, fit: BoxFit.cover)
                          : Image.file(File(imagePath), fit: BoxFit.cover)
                      : Icon(icon, color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: AppTypography.headlineSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...rows.map(
          (row) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 104,
                  child: Text(
                    row.label,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.value,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CreateRideRouteMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final routePaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round;
    final dotPaint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;

    final path =
        Path()
          ..moveTo(size.width * 0.12, size.height * 0.78)
          ..cubicTo(
            size.width * 0.28,
            size.height * 0.48,
            size.width * 0.58,
            size.height * 0.72,
            size.width * 0.66,
            size.height * 0.38,
          )
          ..cubicTo(
            size.width * 0.72,
            size.height * 0.16,
            size.width * 0.86,
            size.height * 0.2,
            size.width * 0.94,
            size.height * 0.06,
          );
    canvas.drawPath(path, routePaint);
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.78),
      13,
      dotPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.06),
      13,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
