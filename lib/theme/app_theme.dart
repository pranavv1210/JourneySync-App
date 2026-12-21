import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFFD97706);
  static const Color primaryLight = Color(0xFFFA9129);
  static const Color primaryDark = Color(0xFF4D2600);
  static const Color onPrimaryContainer = Color(0xFFFFDCC3);

  static const Color forest = Color(0xFF1B5E20);
  static const Color forestLight = Color(0xFFC8FFBF);
  static const Color forestDark = Color(0xFF0C5216);

  static const Color background = Color(0xFF10110F);
  static const Color surfaceLow = Color(0xFF141613);
  static const Color surface = Color(0xFF191B18);
  static const Color surfaceAlt = Color(0xFF222521);
  static const Color surfaceHighest = Color(0xFF2C302B);

  static const Color textPrimary = Color(0xFFF4EFEA);
  static const Color textSecondary = Color(0xFFACABA8);
  static const Color textTertiary = Color(0xFF7B7C78);
  static const Color textOnDark = Color(0xFF10110F);

  static const Color glassBg = Color(0xE6171A18);
  static const Color glassBorder = Color(0x332E3731);
  static const Color glassShadow = Color(0x66000000);

  static const Color success = Color(0xFF5DA059);
  static const Color warning = Color(0xFFFA9129);
  static const Color error = Color(0xFFDE3730);
  static const Color info = Color(0xFF2563EB);

  static const Color divider = Color(0xFF30312E);
  static const Color outline = Color(0xFF5E5E5C);
  static const Color shimmer = Color(0xFF2A2F2B);
  static const Color scrim = Color(0x8A0F1F19);
  static const Color emergency = Color(0xFFB91C1C);
  static const Color routeBlue = Color(0xFF2563EB);
  static const Color sky = Color(0xFF0EA5E9);
  static const Color amber = Color(0xFFD88300);
}

class AppTypography {
  AppTypography._();

  static const String displayFontFamily = 'Archivo';
  static const String bodyFontFamily = 'Commissioner';
  static const String monoFontFamily = 'Spline Sans Mono';
  static const String fontFamily = displayFontFamily;

  static TextStyle style({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w400,
    double height = 1.3,
    double letterSpacing = 0,
    bool branded = false,
    bool mono = false,
    List<FontFeature>? fontFeatures,
  }) {
    return TextStyle(
      fontFamily:
          mono
              ? monoFontFamily
              : branded
              ? displayFontFamily
              : bodyFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: fontFeatures,
    );
  }

  // Stitch display headings use Archivo.
  static TextStyle get displayHero => style(
    fontSize: 40,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.75,
    branded: true,
  );
  static TextStyle get displayLarge => style(
    fontSize: 40,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.75,
    branded: true,
  );
  static TextStyle get displayMedium => style(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.125,
    letterSpacing: -0.5,
    branded: true,
  );
  static TextStyle get displaySmall => style(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 34 / 28,
    letterSpacing: -0.3,
    branded: true,
  );

  // Stitch headline scale uses Archivo.
  static TextStyle get headlineLarge => style(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 34 / 28,
    letterSpacing: -0.3,
    branded: true,
  );
  static TextStyle get headlineMedium => style(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 28 / 22,
    letterSpacing: -0.2,
    branded: true,
  );
  static TextStyle get headlineSmall => style(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24 / 18,
    letterSpacing: -0.1,
    branded: true,
  );

  // Large titles use Archivo. Compact titles use Commissioner.
  static TextStyle get titleLarge => style(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24 / 18,
    letterSpacing: -0.1,
    branded: true,
  );
  static TextStyle get titleMedium =>
      style(fontSize: 16, fontWeight: FontWeight.w600, height: 22 / 16);
  static TextStyle get titleSmall =>
      style(fontSize: 14, fontWeight: FontWeight.w600, height: 20 / 14);

  // Body and labels use Commissioner.
  static TextStyle get bodyLarge =>
      style(fontSize: 16, fontWeight: FontWeight.w400, height: 1.5);
  static TextStyle get bodyMedium =>
      style(fontSize: 14, fontWeight: FontWeight.w400, height: 20 / 14);
  static TextStyle get bodySmall => style(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
    letterSpacing: 0.1,
  );

  static TextStyle get labelLarge => style(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    letterSpacing: 0.1,
  );
  static TextStyle get labelMedium => style(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 16 / 12,
    letterSpacing: 0.25,
  );
  static TextStyle get labelSmall => style(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 14 / 11,
    letterSpacing: 0.3,
  );

  static TextStyle get buttonLarge =>
      style(fontSize: 16, fontWeight: FontWeight.w600, height: 1.2);
  static TextStyle get buttonMedium =>
      style(fontSize: 14, fontWeight: FontWeight.w600, height: 1.2);

  static TextStyle get inputText =>
      style(fontSize: 13, fontWeight: FontWeight.w600, height: 1.4);
  static TextStyle get caption =>
      style(fontSize: 11, fontWeight: FontWeight.w600, height: 1.4);
  static TextStyle get overline =>
      style(fontSize: 10, fontWeight: FontWeight.w600, height: 1.3);

  static TextStyle get heroSupport =>
      style(fontSize: 20, fontWeight: FontWeight.w600, height: 1.4);

  // Tabular figures keep changing telemetry aligned.
  static TextStyle get numeric => style(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.0,
    mono: true,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  static TextStyle get telemetry => style(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.05,
    mono: true,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextStyle get mono => style(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 18 / 13,
    mono: true,
  );
}

class AppBreakpoints {
  AppBreakpoints._();

  static const double compact = 360;
  static const double expanded = 600;
  static const double contentMax = 720;
  static const double formMax = 560;
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
  static const double massive = 48;
  static const double giant = 64;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 24;
  static const double xxxl = 24;
  static const double pill = 999;
}

class AppSurfaces {
  AppSurfaces._();

  static const Color page = AppColors.background;
  static const Color card = AppColors.surface;
  static const Color muted = AppColors.surfaceAlt;
  static Color selected = AppColors.primary.withValues(alpha: 0.1);
  static Color success = AppColors.success.withValues(alpha: 0.12);
  static Color warning = AppColors.warning.withValues(alpha: 0.14);
  static Color danger = AppColors.error.withValues(alpha: 0.1);
  static Color glass = AppColors.surface.withValues(alpha: 0.82);
  static Color glassStrong = AppColors.surface.withValues(alpha: 0.9);
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> get sm => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get md => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.06),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get lg => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.08),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get glass => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.08),
      blurRadius: 28,
      offset: const Offset(0, 14),
    ),
  ];

  static List<BoxShadow> get primary => [
    BoxShadow(
      color: AppColors.primary.withValues(alpha: 0.25),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}

class AppDurations {
  AppDurations._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 360);
  static const Duration pageTransition = Duration(milliseconds: 240);
  static const Duration pageExit = Duration(milliseconds: 160);
}

class AppCurves {
  AppCurves._();

  static const Curve easeInOutCubic = Curves.easeInOutCubic;
  static const Curve easeOutCubic = Curves.easeOutCubic;
  static const Curve easeInCubic = Curves.easeInCubic;
  static const Curve easeOutBack = Curves.easeOutBack;
  static const Curve easeInOutBack = Curves.easeInOutBack;
  static const Curve spring = Curves.fastOutSlowIn;
  static const Curve surfaceEnter = Cubic(0.2, 0, 0, 1);
  static const Curve surfaceExit = Cubic(0.3, 0, 1, 1);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: false);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.forest,
        primaryContainer: AppColors.primaryDark,
        onPrimaryContainer: AppColors.onPrimaryContainer,
        secondaryContainer: AppColors.forestDark,
        onSecondaryContainer: AppColors.forestLight,
        surface: AppColors.surface,
        error: AppColors.error,
        onError: Color(0xFF070707),
        errorContainer: Color(0xFF690005),
        onErrorContainer: Color(0xFFFFDAD6),
        onPrimary: AppColors.textOnDark,
        onSecondary: AppColors.textPrimary,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        outline: AppColors.outline,
        outlineVariant: AppColors.divider,
      ),
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      textTheme: _textTheme,
      primaryTextTheme: _textTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.22),
        selectionHandleColor: AppColors.primary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.textOnDark;
          }
          return AppColors.textTertiary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.divider;
        }),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: AppTypography.headlineSmall.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.forest,
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStatePropertyAll(AppTypography.labelSmall),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.primary : AppColors.textTertiary,
          );
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        elevation: 0,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textTertiary,
        selectedLabelStyle: AppTypography.labelSmall,
        unselectedLabelStyle: AppTypography.labelSmall,
        type: BottomNavigationBarType.fixed,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.divider),
        ),
        textStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        labelTextStyle: WidgetStatePropertyAll(
          AppTypography.bodyMedium.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnDark,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: AppTypography.buttonMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnDark,
          minimumSize: const Size(44, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          textStyle: AppTypography.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: AppTypography.buttonMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
          side: const BorderSide(color: AppColors.divider, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: AppTypography.buttonMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        floatingLabelStyle: AppTypography.labelMedium.copyWith(
          color: AppColors.primary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        labelStyle: AppTypography.labelMedium.copyWith(
          color: AppColors.textSecondary,
        ),
        hintStyle: AppTypography.bodyMedium.copyWith(
          color: AppColors.textTertiary,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceAlt,
        labelStyle: AppTypography.labelSmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        side: BorderSide.none,
      ),
    );
  }

  static TextTheme get _textTheme => TextTheme(
    displayLarge: AppTypography.displayLarge,
    displayMedium: AppTypography.displayMedium,
    displaySmall: AppTypography.displaySmall,
    headlineLarge: AppTypography.headlineLarge,
    headlineMedium: AppTypography.headlineMedium,
    headlineSmall: AppTypography.headlineSmall,
    titleLarge: AppTypography.titleLarge,
    titleMedium: AppTypography.titleMedium,
    titleSmall: AppTypography.titleSmall,
    bodyLarge: AppTypography.bodyLarge,
    bodyMedium: AppTypography.bodyMedium,
    bodySmall: AppTypography.bodySmall,
    labelLarge: AppTypography.labelLarge,
    labelMedium: AppTypography.labelMedium,
    labelSmall: AppTypography.labelSmall,
  );
}
