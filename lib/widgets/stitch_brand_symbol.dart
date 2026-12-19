import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StitchBrandSymbol extends StatelessWidget {
  const StitchBrandSymbol({
    super.key,
    this.size = 44,
    this.showEndpoints = true,
    this.strokeWidth = 2.5,
  });

  final double size;
  final bool showEndpoints;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _StitchBrandSymbolPainter(
      showEndpoints: showEndpoints,
      strokeWidth: strokeWidth,
    ),
  );
}

class _StitchBrandSymbolPainter extends CustomPainter {
  const _StitchBrandSymbolPainter({
    required this.showEndpoints,
    required this.strokeWidth,
  });

  final bool showEndpoints;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 44;
    canvas.drawCircle(
      Offset(22 * scale, 22 * scale),
      17 * scale,
      Paint()
        ..color = AppColors.divider
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * scale,
    );

    final upper =
        Path()
          ..moveTo(9 * scale, 27 * scale)
          ..cubicTo(
            12.5 * scale,
            18.5 * scale,
            19.5 * scale,
            14 * scale,
            28 * scale,
            14 * scale,
          )
          ..cubicTo(
            31.5 * scale,
            14 * scale,
            34.5 * scale,
            15 * scale,
            36.5 * scale,
            16.5 * scale,
          );
    canvas.drawPath(
      upper,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3 * scale,
    );

    final lower =
        Path()
          ..moveTo(12 * scale, 32 * scale)
          ..cubicTo(
            16.5 * scale,
            26 * scale,
            22.5 * scale,
            23 * scale,
            31 * scale,
            23 * scale,
          );
    canvas.drawPath(
      lower,
      Paint()
        ..color = AppColors.success
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.5 * scale,
    );

    if (!showEndpoints) return;
    canvas.drawCircle(
      Offset(28 * scale, 14 * scale),
      3 * scale,
      Paint()..color = AppColors.primaryLight,
    );
    canvas.drawCircle(
      Offset(12 * scale, 32 * scale),
      2.5 * scale,
      Paint()..color = AppColors.textPrimary,
    );
  }

  @override
  bool shouldRepaint(covariant _StitchBrandSymbolPainter oldDelegate) =>
      oldDelegate.showEndpoints != showEndpoints ||
      oldDelegate.strokeWidth != strokeWidth;
}
