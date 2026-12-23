import 'package:material_ui/material_ui.dart';

class AppColors {
  static const Color canvas = Color(0xFFF6FAFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFEAF3FF);
  static const Color softSky = Color(0xFFD6E7FF);
  static const Color lightBorder = Color(0xFFD0E3FF);

  static const Color primaryBlue = Color(0xFF1A6BFF);
  static const Color royalBlue = Color(0xFF1557D0);
  static const Color skyBlue = Color(0xFF4C9AFF);
  static const Color brightAzure = Color(0xFF2B7FFF);
  static const Color deepNavy = Color(0xFF0A244D);
  static const Color slateBlue = Color(0xFF4B6791);
  static const Color mutedSlate = Color(0xFF738EB5);

  /// Cohesive white & blue alternating slices for the Spinning Wheel.
  static const List<Color> wheelSlices = [
    Color(0xFFFFFFFF),
    Color(0xFF1A6BFF),
    Color(0xFFE6F0FF),
    Color(0xFF0F44A8),
    Color(0xFFBBD7FF),
    Color(0xFF3A86FF),
    Color(0xFFF3F8FF),
    Color(0xFF1D5CD6),
  ];

  static Color wheelTextColorFor(Color background) {
    return background.computeLuminance() > 0.45 ? deepNavy : Colors.white;
  }
}

class AppTheme {
  static ThemeData build() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primaryBlue,
      onPrimary: Colors.white,
      primaryContainer: AppColors.surfaceTint,
      onPrimaryContainer: AppColors.deepNavy,
      secondary: AppColors.skyBlue,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.softSky,
      onSecondaryContainer: AppColors.deepNavy,
      tertiary: AppColors.royalBlue,
      onTertiary: Colors.white,
      error: AppColors.royalBlue,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.deepNavy,
      onSurfaceVariant: AppColors.slateBlue,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.surfaceTint,
      shadow: Color(0x1A1557D0),
      scrim: Color(0x660A244D),
      inverseSurface: AppColors.deepNavy,
      onInverseSurface: Colors.white,
      inversePrimary: AppColors.softSky,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        headlineSmall: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 15,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          color: AppColors.slateBlue,
          fontSize: 13.5,
          height: 1.45,
        ),
        labelLarge: TextStyle(
          color: AppColors.deepNavy,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.lightBorder, width: 1.2),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.mutedSlate, fontSize: 14),
        labelStyle: const TextStyle(
          color: AppColors.slateBlue,
          fontWeight: FontWeight.w500,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.lightBorder, width: 1.3),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.royalBlue, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.royalBlue, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          backgroundColor: AppColors.surface,
          side: const BorderSide(color: AppColors.lightBorder, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceTint,
        selectedColor: AppColors.primaryBlue,
        labelStyle: const TextStyle(
          color: AppColors.deepNavy,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        side: const BorderSide(color: AppColors.lightBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppColors.slateBlue;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primaryBlue;
          return AppColors.surfaceTint;
        }),
        trackOutlineColor: WidgetStateProperty.all(AppColors.lightBorder),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.deepNavy,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }
}
