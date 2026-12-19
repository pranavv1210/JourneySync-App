import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_navigation.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/stitch_brand_symbol.dart';
import 'admin_dashboard_screen.dart';
import '../widgets/app_main_bottom_nav.dart';
import 'login_screen.dart';
import 'setup_error_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.initializationFuture});

  final Future<void>? initializationFuture;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _decideNavigation();
  }

  Future<void> _decideNavigation() async {
    Object? initError;
    try {
      await Future.wait([
        Future<void>.delayed(const Duration(milliseconds: 1400)),
        widget.initializationFuture ?? Future<void>.value(),
      ]);
    } catch (error) {
      initError = error;
    }

    if (!mounted) return;
    if (initError != null) {
      unawaited(
        replaceWithAppRoute(
          context,
          SetupErrorScreen(errorMessage: initError.toString()),
        ),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final loggedIn = prefs.getBool('isLoggedIn') ?? false;
    final hasAuthSession = Supabase.instance.client.auth.currentSession != null;
    if (loggedIn && hasAuthSession) {
      final authUser = Supabase.instance.client.auth.currentUser;
      final email =
          (authUser?.email ?? prefs.getString('userEmail') ?? '')
              .toString()
              .trim()
              .toLowerCase();
      unawaited(
        replaceWithAppRoute(
          context,
          isJourneySyncAdminIdentity(
                email: email,
                appMetadata: authUser?.appMetadata ?? const <String, dynamic>{},
              )
              ? const AdminDashboardScreen()
              : const AuthenticatedAppShell(),
        ),
      );
      return;
    }
    if (loggedIn) {
      await AuthService().clearSession();
      if (!mounted) return;
    }
    unawaited(replaceWithAppRoute(context, const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
        child: Column(
          children: [
            const SizedBox(height: 24),
            const Spacer(),
            Semantics(
              label: 'JourneySync',
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: const StitchBrandSymbol(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'JourneySync',
                    style: AppTypography.displayMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Activity tracking & group ride coordination',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 200,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: const LinearProgressIndicator(
                      value: 2 / 3,
                      minHeight: 4,
                      backgroundColor: AppColors.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Syncing ride telemetry',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ),
  );
}
