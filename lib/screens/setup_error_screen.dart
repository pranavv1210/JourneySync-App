import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import 'splash_screen.dart';

class SetupErrorScreen extends StatelessWidget {
  const SetupErrorScreen({super.key, required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 384,
                    minHeight: constraints.maxHeight - 64,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(height: 24),
                      Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: const Color(0xFF690005),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.error),
                            ),
                            child: const Icon(
                              Icons.cloud_off_outlined,
                              size: 32,
                              color: Color(0xFFFFDAD6),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Unable to initialize',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineMedium.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "We couldn't complete startup checks right now. Check your network connection and try again.",
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Semantics(
                            label: 'Diagnostic details: $errorMessage',
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.divider),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Diagnostic reference',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelSmall.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'INIT-CONN-01',
                                    style: AppTypography.mono.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          _FullWidthButton(
                            label: 'Retry initialization',
                            icon: Icons.refresh,
                            onPressed:
                                () => Navigator.of(context).pushReplacement(
                                  buildAppRoute(const SplashScreen()),
                                ),
                          ),
                          const SizedBox(height: 12),
                          _FullWidthButton(
                            label: 'Contact support',
                            secondary: true,
                            onPressed:
                                () => launchUrl(
                                  Uri.parse(
                                    'mailto:journeysync.app@gmail.com?subject=JourneySync%20setup%20error&body=Reference%3A%20INIT-CONN-01',
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ),
    ),
  );
}

class _FullWidthButton extends StatelessWidget {
  const _FullWidthButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool secondary;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: secondary ? 48 : 52,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 20),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? AppColors.surfaceAlt : AppColors.primary,
        foregroundColor:
            secondary ? AppColors.textPrimary : AppColors.textOnDark,
        side: secondary ? const BorderSide(color: AppColors.divider) : null,
        textStyle: AppTypography.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
