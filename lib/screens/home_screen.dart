import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../widgets/empty_state_card.dart';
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
import '../widgets/stitch_brand_symbol.dart';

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
    if (!mounted) return;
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
      var fetchedNearby = <RideRecord>[];
      var weatherValue =
          weatherSnapshot?.displayText.trim().isNotEmpty == true
              ? weatherSnapshot!.displayText.trim()
              : weatherText;
      var fetchedProfileFromServer = false;
      Map<String, String>? fetchedActiveBike;

      Map<String, dynamic>? userRow;
      try {
        userRow = await _loadProfileWithRetry(
          cachedUserId: cachedUserId,
          cachedPhone: cachedPhone,
          cachedName: cachedName,
          cachedBike: cachedBike,
        );
        fetchedProfileFromServer = userRow != null;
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

      Future<List<RideRecord>>? recentFuture;
      Future<List<NearbyRide>>? nearbyFuture;
      if (resolvedId.isNotEmpty) {
        recentFuture = _rideService.fetchRecentRides(resolvedId, limit: 3);
        nearbyFuture = _rideService.searchNearbyRides(resolvedId);
      }
      final weatherFuture = _weatherService.fetchCurrentWeather();

      if (recentFuture != null && nearbyFuture != null) {
        try {
          fetchedRecent = await recentFuture;
          final nearby = await nearbyFuture;
          fetchedNearby = nearby.map((item) => item.ride).toList();
        } catch (error) {
          debugPrint('Home ride fetch failed: $error');
        }
      }
      try {
        final weather = await weatherFuture;
        if (weather != null && weather.displayText.trim().isNotEmpty) {
          weatherValue = weather.displayText.trim();
          weatherSnapshot = weather;
          weatherUpdatedAt = DateTime.now();
          await prefs.setString('cachedWeatherText', weatherValue);
          await prefs.setString(
            'cachedWeatherUpdatedAt',
            weatherUpdatedAt!.toIso8601String(),
          );
        } else if (weatherSnapshot == null) {
          weatherValue = 'Weather unavailable';
        }
      } catch (error) {
        debugPrint('Weather fetch failed: $error');
        if (weatherSnapshot == null) {
          weatherValue = 'Weather unavailable';
        }
      }
      final updatedBikeImagePath = _resolveActiveBikeImagePath(prefs);
      fetchedActiveBike = _resolveActiveBikeDetails(prefs);

      if (!mounted) return;
      setState(() {
        name = resolvedName.isNotEmpty ? resolvedName : 'Rider';
        bike = resolvedBike.isNotEmpty ? resolvedBike : 'No bike added';
        activeBikeImagePath = updatedBikeImagePath;
        activeGarageBike = fetchedActiveBike;
        userId = resolvedId;
        userPhone = resolvedPhone;
        recentRides = fetchedRecent;
        nearbyRides = fetchedNearby;
        weatherText = weatherValue;
        loadError =
            !fetchedProfileFromServer && profileErrorText.isNotEmpty
                ? profileErrorText
                : '';
      });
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
        unawaited(_maybeShowFeedbackPrompt());
      }
    }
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
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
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
                          _buildHeader(),
                          const SizedBox(height: 16),
                          _buildStitchQuickActions(),
                          const SizedBox(height: 24),
                          _buildWeeklySummary(),
                          const SizedBox(height: 24),
                          _buildUpcomingGroupRide(),
                          const SizedBox(height: 24),
                          _buildResumeRideCard(),
                          const SizedBox(height: 24),
                          _buildRecentJourneys(),
                        ],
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
      return 'Offline Mode. Using cached profile.';
    }
    if (error is PostgrestException) {
      final code = (error.code ?? '').trim();
      final message = error.message.toLowerCase();
      if (code == 'PGRST116') {
        return 'Creating your profile...';
      }
      if (code == '42501' || message.contains('row-level security')) {
        return 'Supabase RLS is blocking profile reads. Add own-profile SELECT/INSERT/UPDATE policies.';
      }
      if (code == '401' ||
          code == '403' ||
          code == 'PGRST301' ||
          message.contains('jwt') ||
          message.contains('unauthorized') ||
          message.contains('forbidden')) {
        return 'Please sign in again.';
      }
      if (code == '42P01' || message.contains('does not exist')) {
        return 'Profile table is missing in Supabase.';
      }
      return 'Could not load profile from Supabase: ${error.message}';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socket') || raw.contains('timeout')) {
      return 'Offline Mode. Using cached profile.';
    }
    if (raw.contains('no active profile session') ||
        raw.contains('session expired')) {
      return 'Please sign in again.';
    }
    return 'Could not load profile from Supabase.';
  }

  Widget _buildHeader() {
    final now = DateTime.now();
    const months = <String>[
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
    final place =
        recentRides.isNotEmpty ? recentRides.first.startLocation.trim() : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  const StitchBrandSymbol(size: 28),
                  const SizedBox(width: 8),
                  Text(
                    'JourneySync',
                    style: AppTypography.titleLarge.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'PREVIEW',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: NotificationCoordinator.instance,
              builder: (context, _) {
                final unread = NotificationCoordinator.instance.unreadCount;
                return Semantics(
                  button: true,
                  label:
                      unread == 0
                          ? 'Open notifications'
                          : 'Open notifications, $unread unread',
                  child: GestureDetector(
                    onTap:
                        () => Navigator.push(
                          context,
                          buildAppRoute(const NotificationCenterScreen()),
                        ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (unread > 0)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                unread > 9 ? '9+' : unread.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '${months[now.month - 1]} ${now.day}${place.isEmpty ? '' : '  ·  $place'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelMedium.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Good ${now.hour < 12
              ? 'morning'
              : now.hour < 17
              ? 'afternoon'
              : 'evening'}, $name',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headlineLarge.copyWith(
            color: AppColors.textPrimary,
          ),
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
          Icons.group_add_rounded,
          () =>
              Navigator.push(context, buildAppRoute(const CreateRideScreen())),
        ),
      ],
    );
  }

  Widget _buildWeeklySummary() {
    return FutureBuilder<List<RideAnalyticsSnapshot>>(
      future: RideAnalyticsEngine.loadAll(),
      builder: (context, snapshot) {
        final cutoff = DateTime.now().subtract(const Duration(days: 7));
        final rides = (snapshot.data ?? const <RideAnalyticsSnapshot>[]).where(
          (item) => item.startedAt.isAfter(cutoff),
        );
        final distance = rides.fold<double>(
          0,
          (sum, item) => sum + item.distanceKm,
        );
        final seconds = rides.fold<int>(
          0,
          (sum, item) => sum + item.durationSeconds,
        );
        final elevation = rides.fold<double>(
          0,
          (sum, item) => sum + item.elevationGainM,
        );
        Widget metric(String value, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: AppTypography.headlineMedium.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This week',
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            PremiumCard(
              child: Row(
                children: [
                  metric('${distance.toStringAsFixed(1)} km', 'Distance'),
                  metric(RideAnalyticsEngine.durationText(seconds), 'Duration'),
                  metric('${elevation.round()} m', 'Elevation'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildUpcomingGroupRide() {
    final upcoming =
        recentRides
            .where((ride) => ride.isScheduled && !ride.isCancelled)
            .cast<RideRecord?>()
            .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Upcoming group ride',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        PremiumCard(
          child:
              upcoming == null
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your next adventure starts here',
                        style: AppTypography.titleLarge.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Create a group ride and invite your crew.',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed:
                            () => Navigator.push(
                              context,
                              buildAppRoute(const CreateRideScreen()),
                            ),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create your first ride'),
                      ),
                    ],
                  )
                  : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _rideDisplayName(upcoming),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleLarge.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _rideRouteLabel(upcoming),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            buildAppRoute(RideLobbyScreen(rideId: upcoming.id)),
                          );
                          await _loadHomeData();
                        },
                        child: const Text('Open lobby'),
                      ),
                    ],
                  ),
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
                            color: AppColors.forest,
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
                      color: AppColors.forest,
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
                      color: AppColors.forest,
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
                        color: AppColors.forest,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent activity',
              style: AppTypography.headlineSmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  buildAppRoute(const RideHistoryScreen()),
                );
              },
              child: Text(
                'View All',
                style: AppTypography.buttonMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        if (recentRides.isEmpty)
          PremiumCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: EmptyStateCard(
              title: 'Start your journey',
              message:
                  'Record your first ride and your activity will appear here.',
              icon: Icons.route_outlined,
              foreground: AppColors.textPrimary,
            ),
          )
        else
          Column(
            children:
                recentRides.take(3).map((ride) {
                  final title = _rideDisplayName(ride);
                  final routeLabel = _rideRouteLabel(ride);
                  final riderCount = ride.participantCount;
                  final ridersLabel =
                      riderCount == 1 ? '1 rider' : '$riderCount riders';
                  final dateLabel = _formatDate(ride.createdAt);
                  final isBusy = rideActionLoadingId == ride.id;
                  const canDelete = true;
                  final statusLabel = _rideStatusLabel(ride);
                  final statusColors = _rideStatusColors(statusLabel);
                  return InkWell(
                    onTap: () async {
                      if (ride.isActive) {
                        await Navigator.push(
                          context,
                          buildAppRoute(RideModeScreen(rideId: ride.id)),
                        );
                      } else if (ride.isCompleted) {
                        await Navigator.push(
                          context,
                          buildAppRoute(RideSummaryScreen(rideId: ride.id)),
                        );
                      } else {
                        await Navigator.push(
                          context,
                          buildAppRoute(RideLobbyScreen(rideId: ride.id)),
                        );
                      }
                      await _loadHomeData();
                    },
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: PremiumCard(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          RideMapThumbnail(ride: ride),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleMedium.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$routeLabel  ·  $ridersLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColors.bg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: AppTypography.labelSmall.copyWith(
                                      color: statusColors.fg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                dateLabel,
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (isBusy)
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primary,
                                  ),
                                )
                              else if (canDelete)
                                PopupMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    color: AppColors.textTertiary,
                                    size: 18,
                                  ),
                                  onSelected: (value) async {
                                    if (value == 'delete') {
                                      await _confirmPermanentDeleteRide(ride);
                                    }
                                  },
                                  itemBuilder:
                                      (context) => [
                                        if (canDelete)
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Text(
                                              'Delete Permanently',
                                              style: TextStyle(
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                      ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
          ),
      ],
    );
  }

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

  /// "Bandra to Mysuru", or whichever half is known.
  String _rideRouteLabel(RideRecord ride) {
    final start = _shortPlace(ride.startLocation);
    final end = _shortPlace(ride.endLocation);
    if (start.isNotEmpty && end.isNotEmpty) return '$start to $end';
    if (end.isNotEmpty) return end;
    if (start.isNotEmpty) return start;
    return 'Route not set';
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

  String _rideStatusLabel(RideRecord ride) {
    final raw = ride.status.trim().toLowerCase();
    if (ride.isCompleted) return 'Completed';
    if (raw == 'active' || raw == 'live') return 'Live';
    if (raw == 'scheduled' || raw == 'pending') return 'Scheduled';
    if (raw.isEmpty) return 'Scheduled';
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  ({Color bg, Color fg}) _rideStatusColors(String statusLabel) {
    final normalized = statusLabel.trim().toLowerCase();
    if (normalized == 'live') {
      return (
        bg: AppColors.success.withValues(alpha: 0.14),
        fg: AppColors.success,
      );
    }
    if (normalized == 'scheduled') {
      return (
        bg: AppColors.warning.withValues(alpha: 0.16),
        fg: const Color(0xFFD88300),
      );
    }
    if (normalized == 'completed') {
      // Muted forest rather than the old cyan, which sat outside the app's
      // orange/forest palette. Deep enough not to be mistaken for the bright
      // success green on a Live pill, so a finished ride never reads as an
      // ongoing one.
      return (
        bg: AppColors.forest.withValues(alpha: 0.10),
        fg: AppColors.forest,
      );
    }
    return (
      bg: AppColors.primary.withValues(alpha: 0.12),
      fg: AppColors.primary,
    );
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
