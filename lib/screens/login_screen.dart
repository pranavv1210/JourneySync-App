import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/stitch_brand_symbol.dart';
import 'legal_document_screen.dart';
import 'sign_in_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) => const WelcomeScreen();
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    minHeight: constraints.maxHeight - 44,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _BrandHeader(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _RouteComposition(),
                            const SizedBox(height: 24),
                            Text(
                              'Track every mile. Ride together safely.',
                              style: AppTypography.displayMedium.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Personal activity telemetry and live motorcycle group-ride coordination in one calm dark interface.',
                              style: AppTypography.bodyLarge.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton.icon(
                              onPressed:
                                  () => pushAppRoute(
                                    context,
                                    const SignInScreen(),
                                  ),
                              icon: const Icon(Icons.login, size: 20),
                              label: const Text('Continue with Google'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.textOnDark,
                                textStyle: AppTypography.labelLarge,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _LegalNotice(
                            prefix: 'By continuing, you agree to our ',
                            termsLabel: 'Terms',
                            connector: ' and ',
                            privacyLabel: 'Privacy Policy',
                            suffix: '.',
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

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const StitchBrandSymbol(size: 28, showEndpoints: false, strokeWidth: 3),
      const SizedBox(width: 8),
      Text(
        'JourneySync',
        style: AppTypography.titleLarge.copyWith(color: AppColors.textPrimary),
      ),
    ],
  );
}

class _RouteComposition extends StatelessWidget {
  const _RouteComposition();

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 360 / 192,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(painter: _RouteCompositionPainter()),
    ),
  );
}

class _RouteCompositionPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 360;
    final sy = size.height / 192;
    final roadPaint =
        Paint()
          ..color = AppColors.surfaceAlt
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    canvas.drawPath(
      Path()
        ..moveTo(0, 140 * sy)
        ..cubicTo(90 * sx, 120 * sy, 150 * sx, 165 * sy, 240 * sx, 135 * sy)
        ..cubicTo(300 * sx, 115 * sy, 330 * sx, 80 * sy, size.width, 90 * sy),
      roadPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 70 * sy)
        ..cubicTo(100 * sx, 50 * sy, 180 * sx, 100 * sy, 280 * sx, 65 * sy)
        ..cubicTo(320 * sx, 50 * sy, 345 * sx, 30 * sy, size.width, 35 * sy),
      roadPaint,
    );
    final route =
        Path()
          ..moveTo(40 * sx, 156 * sy)
          ..cubicTo(92 * sx, 146 * sy, 116 * sx, 86 * sy, 176 * sx, 82 * sy)
          ..cubicTo(236 * sx, 78 * sy, 258 * sx, 112 * sy, 316 * sx, 48 * sy);
    canvas.drawPath(
      route,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4,
    );
    _dot(canvas, Offset(176 * sx, 82 * sy), 6, AppColors.success);
    _dot(canvas, Offset(242 * sx, 96 * sy), 5, AppColors.success);
    _dot(canvas, Offset(316 * sx, 48 * sy), 7, AppColors.primaryLight);
  }

  void _dot(Canvas canvas, Offset offset, double radius, Color color) {
    canvas.drawCircle(
      offset,
      radius + 2,
      Paint()..color = AppColors.background,
    );
    canvas.drawCircle(offset, radius, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LegalNotice extends StatelessWidget {
  const _LegalNotice({
    required this.prefix,
    required this.termsLabel,
    required this.connector,
    required this.privacyLabel,
    required this.suffix,
  });

  final String prefix;
  final String termsLabel;
  final String connector;
  final String privacyLabel;
  final String suffix;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        prefix,
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
      _LegalLink(
        label: termsLabel,
        onTap:
            () => launchUrl(
              Uri.parse('https://journeysyncrideapp.in/terms'),
              mode: LaunchMode.externalApplication,
            ),
      ),
      Text(
        connector,
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
      _LegalLink(
        label: privacyLabel,
        onTap: () => pushAppRoute(context, const LegalDocumentScreen()),
      ),
      Text(
        suffix,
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
