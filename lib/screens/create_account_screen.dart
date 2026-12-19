import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_navigation.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast_premium.dart';
import '../widgets/app_main_bottom_nav.dart';
import 'location_permissions_setup_screen.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final AuthService _authService = AuthService();
  final SupabaseService _supabaseService = SupabaseService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final metadata = Supabase.instance.client.auth.currentUser?.userMetadata;
    _nameController.text =
        (metadata?['name'] ?? metadata?['full_name'] ?? '').toString().trim();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 40,
                    maxWidth: 480,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _BackButton(
                              onPressed: () => Navigator.maybePop(context),
                            ),
                            Text(
                              'Step 1 of 2',
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: const LinearProgressIndicator(
                            value: 0.5,
                            minHeight: 6,
                            backgroundColor: AppColors.surfaceAlt,
                            valueColor: AlwaysStoppedAnimation(
                              AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Set up your rider profile',
                          style: AppTypography.headlineLarge.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your name and home region help group hosts identify you in ride lobbies.',
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _StitchField(
                          label: 'Display name',
                          hintText: 'Aarav Menon',
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 16),
                        _StitchField(
                          label: 'Home city (optional)',
                          hintText: 'Bengaluru, Karnataka',
                          controller: _cityController,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _continue(),
                        ),
                        const Spacer(),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: _loading ? null : _continue,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textOnDark,
                              disabledBackgroundColor: AppColors.primaryDark,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              _loading
                                  ? 'Please wait'
                                  : 'Continue to JourneySync',
                              style: AppTypography.labelLarge.copyWith(
                                color: AppColors.textOnDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _continue() async {
    if (_loading) return;
    var name = _nameController.text.trim();
    if (name.isEmpty) {
      showPremiumToast(
        context,
        'Enter your display name.',
        type: PremiumToastType.error,
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final auth = await _authService.authenticateWithGoogle();
      final metadata = Supabase.instance.client.auth.currentUser?.userMetadata;
      if (name.isEmpty) {
        name =
            (metadata?['name'] ??
                    metadata?['full_name'] ??
                    auth.identity.fullName)
                .toString()
                .trim();
      }
      final user = await _authService.resolveUser(
        identity: auth.identity,
        isNewAccount: true,
        enteredName: name,
        enteredBike: 'No bike added',
      );
      await _authService.saveSession(
        user: user,
        accessToken: auth.accessToken,
        jwtToken: auth.idToken,
      );
      await _supabaseService.updateUserHomeCity(
        userId: Supabase.instance.client.auth.currentUser?.id ?? user.id,
        homeCity: _cityController.text,
      );
      if (!mounted) return;
      unawaited(
        pushAppRoute(
          context,
          LocationPermissionsSetupScreen(
            onComplete:
                (setupContext) => replaceAllWithAppRoute(
                  setupContext,
                  const AuthenticatedAppShell(),
                ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showPremiumToast(
        context,
        error is PostgrestException && error.code == '42501'
            ? 'Profile access was denied.'
            : 'Account setup could not be completed.',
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
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.divider),
      ),
      icon: const Icon(Icons.arrow_back, size: 20),
      tooltip: 'Back',
    ),
  );
}

class _StitchField extends StatelessWidget {
  const _StitchField({
    required this.label,
    required this.hintText,
    required this.controller,
    required this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTypography.labelMedium.copyWith(color: AppColors.textPrimary),
      ),
      const SizedBox(height: 4),
      TextField(
        controller: controller,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        style: AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          filled: true,
          fillColor: AppColors.surfaceAlt,
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    ],
  );
}
