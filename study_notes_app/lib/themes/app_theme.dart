
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_notes_app/providers/settings_provider.dart';

class AppTheme {
  static const Map<ColorBlindMode, Map<String, Color>> _colorBlindColors = {
    ColorBlindMode.normal: {
      'primary': Color(0xFF5C7CFA),
      'secondary': Color(0xFF748FFC),
      'accent': Color(0xFFA78BFA),
      'backgroundLight': Color(0xFFF8F9FF),
      'backgroundDark': Color(0xFF121212),
    },
    ColorBlindMode.deuteranopia: {
      'primary': Color(0xFF1B9E77),
      'secondary': Color(0xFFD95F02),
      'accent': Color(0xFF7570B3),
      'backgroundLight': Color(0xFFF8F9FF),
      'backgroundDark': Color(0xFF121212),
    },
    ColorBlindMode.protanopia: {
      'primary': Color(0xFF0173B2),
      'secondary': Color(0xFFDE8F05),
      'accent': Color(0xFFCC78BC),
      'backgroundLight': Color(0xFFF8F9FF),
      'backgroundDark': Color(0xFF121212),
    },
    ColorBlindMode.tritanopia: {
      'primary': Color(0xFFCC78BC),
      'secondary': Color(0xFFCA9161),
      'accent': Color(0xFF2CA02C),
      'backgroundLight': Color(0xFFF8F9FF),
      'backgroundDark': Color(0xFF121212),
    },
  };

  static ThemeData getAppTheme({
    required bool isDarkMode,
    required ColorBlindMode colorBlindMode,
    required bool highContrast,
  }) {
    final colors = _colorBlindColors[colorBlindMode] ?? _colorBlindColors[ColorBlindMode.normal]!;
    final brightness = isDarkMode ? Brightness.dark : Brightness.light;

    final primary = colors['primary']!;
    final secondary = colors['secondary']!;
    final accent = colors['accent']!;
    final background = highContrast
        ? (isDarkMode ? Colors.black : Colors.white)
        : (isDarkMode ? colors['backgroundDark']! : colors['backgroundLight']!);
    final surface = highContrast
        ? (isDarkMode ? Colors.black : Colors.white)
        : (isDarkMode ? const Color(0xFF1E1E1E) : Colors.white);
    final textColor = highContrast
        ? (isDarkMode ? Colors.white : Colors.black)
        : (isDarkMode ? const Color(0xFFE0E0E0) : const Color(0xFF1F2937));
    final borderColor = highContrast
        ? (isDarkMode ? Colors.white : Colors.black)
        : (isDarkMode ? const Color(0xFF444444) : const Color(0xFFE5E7EB));

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: highContrast
          ? (isDarkMode ? Colors.white.withValues(alpha: 0.1) : primary.withValues(alpha: 0.15))
          : (isDarkMode ? Colors.white.withOpacity(0.08) : primary.withOpacity(0.1)),
      onPrimaryContainer: textColor,
      secondary: secondary,
      onSecondary: Colors.white,
      secondaryContainer: highContrast
          ? (isDarkMode ? Colors.white.withValues(alpha: 0.1) : secondary.withValues(alpha: 0.15))
          : (isDarkMode ? Colors.white.withOpacity(0.08) : secondary.withOpacity(0.1)),
      onSecondaryContainer: textColor,
      surface: surface,
      onSurface: textColor,
      surfaceContainerHighest: highContrast
          ? (isDarkMode ? Colors.white.withValues(alpha: 0.1) : Colors.grey[200])
          : (isDarkMode ? const Color(0xFF2D2D2D) : const Color(0xFFF3F4F6)),
      onSurfaceVariant: highContrast
          ? (isDarkMode ? Colors.white : Colors.black)
          : (isDarkMode ? const Color(0xFFB0B0B0) : const Color(0xFF6B7280)),
      error: const Color(0xFFEF4444),
      onError: Colors.white,
      errorContainer: const Color(0xFFEF4444).withValues(alpha: 0.1),
      onErrorContainer: const Color(0xFFEF4444),
    );

    final borderWidth = highContrast ? 2.5 : 1.5;

    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      textTheme: GoogleFonts.poppinsTextTheme(
        brightness == Brightness.dark
            ? Typography.whiteMountainView
            : Typography.blackMountainView,
      ).copyWith(
        headlineLarge: GoogleFonts.poppins(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        headlineMedium: GoogleFonts.poppins(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        headlineSmall: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        bodyLarge: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.normal,
          color: textColor,
          height: 1.5,
        ),
        bodyMedium: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.normal,
          color: textColor,
          height: 1.4,
        ),
        bodySmall: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.normal,
          color: colorScheme.onSurfaceVariant,
        ),
        labelLarge: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        labelMedium: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textColor,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        actionsIconTheme: IconThemeData(color: textColor, size: 28),
      ),
      cardTheme: CardThemeData(
        elevation: highContrast ? 4 : 2,
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: highContrast ? borderColor : colorScheme.outlineVariant,
            width: borderWidth,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: highContrast ? borderColor : Colors.transparent,
              width: borderWidth,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.primary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: highContrast ? borderColor : Colors.transparent,
              width: borderWidth,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          side: BorderSide(
            color: highContrast ? borderColor : colorScheme.outline,
            width: borderWidth,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.outline, width: borderWidth),
          borderRadius: BorderRadius.circular(16),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(
            color: highContrast ? borderColor : colorScheme.outline.withValues(alpha: 0.5),
            width: borderWidth,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(
            color: highContrast ? borderColor : colorScheme.primary,
            width: borderWidth + 0.5,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.error, width: borderWidth),
          borderRadius: BorderRadius.circular(16),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.error, width: borderWidth + 0.5),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.primaryContainer,
        labelStyle: GoogleFonts.poppins(color: colorScheme.primary),
        deleteIconColor: colorScheme.primary,
        side: BorderSide(
          color: highContrast ? borderColor : colorScheme.outlineVariant,
          width: borderWidth,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
      ),
    );
  }

  static List<Color> getPrimaryGradientColors(ColorBlindMode colorBlindMode) {
    final colors = _colorBlindColors[colorBlindMode] ?? _colorBlindColors[ColorBlindMode.normal]!;
    return [colors['primary']!, colors['secondary']!, colors['accent']!];
  }

  static List<Color> get dangerGradient => [const Color(0xFFEF4444), const Color(0xFFF97373)];
}
