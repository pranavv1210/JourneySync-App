import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';
import '../screens/ride_lobby_screen.dart';
import '../screens/ride_mode_screen.dart';
import '../screens/ride_summary_screen.dart';
import '../screens/sos_alert_screen.dart';
import 'app_navigation.dart';

/// Resolves notification payloads into authenticated, ride-scoped routes.
class NotificationNavigationService {
  NotificationNavigationService._();

  static bool _opening = false;

  @visibleForTesting
  static bool canOpen({
    required bool hasSession,
    required bool hasNavigator,
    required bool hasDestination,
    bool? opening,
  }) {
    return !(opening ?? _opening) &&
        hasSession &&
        hasNavigator &&
        hasDestination;
  }

  static Widget? destinationFor(Map<String, dynamic> data) {
    final rideId = (data['ride_id'] ?? data['rideId'] ?? '').toString().trim();
    if (rideId.isEmpty) return null;

    final category = notificationCategoryFromString(
      (data['category'] ?? data['type'] ?? 'system').toString(),
    );
    return switch (category) {
      AppNotificationCategory.sos => SosAlertScreen(
        rideId: rideId,
        initialAlert: data,
      ),
      AppNotificationCategory.rideStarted ||
      AppNotificationCategory.routeChanged ||
      AppNotificationCategory.memberJoined ||
      AppNotificationCategory.memberLeft => RideModeScreen(rideId: rideId),
      AppNotificationCategory.rideEnded => RideSummaryScreen(rideId: rideId),
      _ => RideLobbyScreen(rideId: rideId),
    };
  }

  static Future<bool> open(Map<String, dynamic> data) async {
    final navigator = appNavigatorKey.currentState;
    final destination = destinationFor(data);
    if (!canOpen(
      hasSession: Supabase.instance.client.auth.currentSession != null,
      hasNavigator: navigator != null,
      hasDestination: destination != null,
    )) {
      return false;
    }

    _opening = true;
    try {
      await navigator!.push(buildAppRoute(destination!));
      return true;
    } finally {
      _opening = false;
    }
  }
}
