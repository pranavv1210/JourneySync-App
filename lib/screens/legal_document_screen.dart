import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    this.title = 'Privacy Policy',
    this.lastUpdated = 'Last updated · December 2026',
  });

  final String title;
  final String lastUpdated;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton.filledTonal(
            tooltip: 'Back',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
        ),
        title: Text(title, style: AppTypography.titleLarge),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lastUpdated,
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Location & Activity Data',
                    style: AppTypography.headlineMedium,
                  ),
                  const SizedBox(height: 24),
                  const _LegalSection(
                    title: '1. Activity Recording',
                    body:
                        'JourneySync uses location and motion data while you record a ride to calculate your route, distance, duration, speed, and elevation. Background location is used only during an active ride so recording can continue when the screen is locked.',
                  ),
                  const _LegalSection(
                    title: '2. Group Ride Sharing',
                    body:
                        'When you join a group ride, your live location may be shared with riders in that ride for navigation and coordination. Sharing ends when you leave or finish the ride. Your private solo rides are not shown on public radar.',
                  ),
                  const _LegalSection(
                    title: '3. Emergency SOS',
                    body:
                        'If you use Get Help or SOS, JourneySync may share your current location and ride details with the contacts or emergency services you choose. This information is used only to help coordinate assistance.',
                  ),
                  TextButton.icon(
                    onPressed:
                        () => launchUrl(
                          Uri.parse('https://journeysyncrideapp.in/privacy'),
                          mode: LaunchMode.externalApplication,
                        ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Read the full Privacy Policy'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalSection extends StatelessWidget {
  const _LegalSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.titleMedium),
          const SizedBox(height: 10),
          Text(
            body,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showLegalDocumentDialog({
  required BuildContext context,
  required String title,
  required String content,
  TextStyle? contentStyle,
  TextStyle? titleStyle,
  Color? actionColor,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, __) {
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
            margin: const EdgeInsets.all(AppSpacing.lg),
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.xxxl),
              border: Border.all(color: AppColors.glassBorder),
              boxShadow: AppShadows.glass,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style:
                      titleStyle ??
                      AppTypography.headlineSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      content,
                      style:
                          contentStyle ??
                          AppTypography.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.55,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Close',
                      style: AppTypography.buttonMedium.copyWith(
                        color:
                            actionColor ??
                            Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppCurves.easeInOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}
