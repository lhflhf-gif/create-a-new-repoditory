import 'package:flutter/material.dart';

/// 深色现代工业极客风色板（IoT Forge）
class IndustrialColors {
  static const Color bgCanvas = Color(0xFF0A0E14);
  static const Color bgSurface = Color(0xFF121821);
  static const Color bgSurfaceElevated = Color(0xFF19222E);
  static const Color bgTerminal = Color(0xFF070A0E);

  static const Color borderSubtle = Color(0xFF233040);
  static const Color borderHighlight = Color(0xFF33475E);

  static const Color cyan = Color(0xFF00E5FF);
  static const Color emerald = Color(0xFF00E676);
  static const Color amber = Color(0xFFFFB300);
  static const Color coral = Color(0xFFFF5252);
  static const Color violet = Color(0xFFB388FF);
  static const Color lcdPhosphor = Color(0xFF9BFF6B);

  static const Color textPrimary = Color(0xFFEAF2FA);
  static const Color textSecondary = Color(0xFF90A4B8);
  static const Color textMuted = Color(0xFF56687A);
}

/// 跨 Flutter 3.x 全版本安全透明度工具（避免 withOpacity 弃用或 withValues 版本差异）
Color withOpacityCompat(Color color, double opacity) {
  final alpha = (opacity.clamp(0.0, 1.0) * 255).round();
  return color.withAlpha(alpha);
}

/// 工业极客风暗色主题配置
class IndustrialTheme {
  static const TextStyle monoStyle = TextStyle(
    fontFamily: 'monospace',
    letterSpacing: 0.4,
  );

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.dark(
      primary: IndustrialColors.cyan,
      onPrimary: IndustrialColors.bgCanvas,
      secondary: IndustrialColors.emerald,
      onSecondary: IndustrialColors.bgCanvas,
      tertiary: IndustrialColors.amber,
      surface: IndustrialColors.bgSurface,
      onSurface: IndustrialColors.textPrimary,
      error: IndustrialColors.coral,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: IndustrialColors.bgCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: IndustrialColors.bgCanvas,
        foregroundColor: IndustrialColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dividerColor: IndustrialColors.borderSubtle,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: IndustrialColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: IndustrialColors.bgSurfaceElevated,
        contentTextStyle: const TextStyle(
          color: IndustrialColors.textPrimary,
          fontSize: 13,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: IndustrialColors.borderHighlight),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: IndustrialColors.bgTerminal,
        hintStyle: const TextStyle(
          color: IndustrialColors.textMuted,
          fontSize: 13,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: IndustrialColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: IndustrialColors.cyan, width: 1.4),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: IndustrialColors.amber,
        inactiveTrackColor: IndustrialColors.borderSubtle,
        thumbColor: IndustrialColors.amber,
        overlayColor: withOpacityCompat(IndustrialColors.amber, 0.2),
        valueIndicatorColor: IndustrialColors.bgSurfaceElevated,
        valueIndicatorTextStyle: const TextStyle(
          fontFamily: 'monospace',
          color: IndustrialColors.amber,
          fontWeight: FontWeight.bold,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IndustrialColors.bgCanvas;
          }
          return IndustrialColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IndustrialColors.emerald;
          }
          return IndustrialColors.borderSubtle;
        }),
      ),
    );
  }
}
