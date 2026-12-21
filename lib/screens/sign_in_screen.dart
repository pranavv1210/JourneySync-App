import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'legal_document_screen.dart';

import '../services/app_navigation.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast_premium.dart';
import 'admin_dashboard_screen.dart';
import 'create_account_screen.dart';
import '../widgets/app_main_bottom_nav.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.autoStart = false});

  final bool autoStart;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final AuthService _authService = AuthService();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _signIn());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    minHeight: constraints.maxHeight - 40,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _BackButton(
                          onPressed: () => Navigator.maybePop(context),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sign in to JourneySync',
                              style: AppTypography.headlineLarge.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Use your Google account to sync rides, routes, and group invitations.',
                              style: AppTypography.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.divider),
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: FilledButton.icon(
                                      onPressed: _loading ? null : _signIn,
                                      icon:
                                          _loading
                                              ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color:
                                                          AppColors.textOnDark,
                                                    ),
                                              )
                                              : const Icon(
                                                Icons.account_circle_outlined,
                                                size: 20,
                                              ),
                                      label: Text(
                                        _loading
                                            ? 'Signing in...'
                                            : 'Sign in with Google',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: AppColors.textOnDark,
                                        disabledBackgroundColor:
                                            AppColors.primaryDark,
                                        disabledForegroundColor:
                                            AppColors.textPrimary,
                                        textStyle: AppTypography.labelLarge,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceAlt,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.divider,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.verified_user_outlined,
                                          size: 18,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'No password required · Protected by Google Auth',
                                            style: AppTypography.bodySmall
                                                .copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _SignInLegalFooter(),
                    ],
                  ),
                ),
              ),
            ),
      ),
    ),
  );

  Future<void> _signIn() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final result = await _authService.authenticateWithGoogle();
      final email =
          (Supabase.instance.client.auth.currentUser?.email ?? '')
              .toString()
              .trim()
              .toLowerCase();
      final authUser = Supabase.instance.client.auth.currentUser;
      if (isJourneySyncAdminEmail(email) &&
          !isJourneySyncAdminIdentity(
            email: email,
            appMetadata: authUser?.appMetadata ?? const <String, dynamic>{},
          )) {
        throw Exception('Owner account is missing its server-side admin role.');
      }
      if (isJourneySyncAdminIdentity(
        email: email,
        appMetadata: authUser?.appMetadata ?? const <String, dynamic>{},
      )) {
        final session = Supabase.instance.client.auth.currentSession;
        if (session == null) throw Exception('Owner session is missing.');
        await _authService.saveAdminSession(session: session);
        if (!mounted) return;
        unawaited(
          replaceAllWithAppRoute(context, const AdminDashboardScreen()),
        );
        return;
      }
      final user = await _authService.resolveUser(
        identity: result.identity,
        isNewAccount: false,
        enteredName: '',
        enteredBike: '',
      );
      await _authService.saveSession(
        user: user,
        accessToken: result.accessToken,
        jwtToken: result.idToken,
      );
      if (!mounted) return;
      unawaited(replaceAllWithAppRoute(context, const AuthenticatedAppShell()));
    } catch (error) {
      if (!mounted) return;
      final message = error.toString();
      if (message.contains('No account found')) {
        showPremiumToast(
          context,
          'No JourneySync profile found. Set up your rider profile.',
          type: PremiumToastType.info,
        );
        unawaited(
          replaceWithAppRoute<void, void>(context, const CreateAccountScreen()),
        );
        return;
      }
      final rlsBlocked =
          error is PostgrestException && (error.code ?? '') == '42501';
      showPremiumToast(
        context,
        rlsBlocked
            ? 'Supabase policies blocked sign in.'
            : 'Google sign-in failed. Please try again.',
        type: PremiumToastType.error,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    height: 40,
    child: IconButton(
      onPressed: onPressed,
      tooltip: 'Back',
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.divider),
      ),
      icon: const Icon(Icons.arrow_back, size: 20),
    ),
  );
}

class _SignInLegalFooter extends StatelessWidget {
  const _SignInLegalFooter();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        'Review our ',
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
      _LegalLink(
        label: 'Terms of Service',
        onTap:
            () => launchUrl(
              Uri.parse('https://journeysyncrideapp.in/terms'),
              mode: LaunchMode.externalApplication,
            ),
      ),
      Text(
        ' and ',
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
      _LegalLink(
        label: 'Privacy Policy',
        onTap: () => pushAppRoute(context, const LegalDocumentScreen()),
      ),
      Text(
        '.',
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
    ],
  );
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Text(
      label,
      style: AppTypography.bodySmall.copyWith(
        color: AppColors.textPrimary,
        decoration: TextDecoration.underline,
        decorationColor: AppColors.textPrimary,
      ),
    ),
  );
}
