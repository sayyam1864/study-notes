import 'package:google_fonts/google_fonts.dart';

import '../state/settings_provider.dart';
import '../ui.dart';

/// Design tokens for the "aurora glass" look, exposed as a [ThemeExtension]
/// so every widget can read them with `context.aurora`.
@immutable
class Aurora extends ThemeExtension<Aurora> {
  const Aurora({
    required this.isDark,
    required this.highContrast,
    required this.background,
    required this.backgroundAlt,
    required this.blobs,
    required this.glass,
    required this.glassStrong,
    required this.glassBorder,
    required this.glassHighlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accent2,
    required this.danger,
    required this.success,
    required this.warning,
    required this.blur,
  });

  final bool isDark;
  final bool highContrast;
  final Color background;
  final Color backgroundAlt;
  final List<Color> blobs;
  final Color glass;
  final Color glassStrong;
  final Color glassBorder;
  final Color glassHighlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accent2;
  final Color danger;
  final Color success;
  final Color warning;
  final double blur;

  LinearGradient get accentGradient => LinearGradient(
        colors: [accent, accent2],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Text/icon colour on top of [accentGradient]. High-contrast dark mode
  /// lightens the accents, so white would wash out there.
  Color get onAccent => highContrast && isDark ? Colors.black : Colors.white;

  static Aurora of(BuildContext context) => Theme.of(context).extension<Aurora>()!;

  @override
  Aurora copyWith() => this;

  @override
  Aurora lerp(ThemeExtension<Aurora>? other, double t) {
    if (other is! Aurora) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Aurora(
      isDark: t < 0.5 ? isDark : other.isDark,
      highContrast: t < 0.5 ? highContrast : other.highContrast,
      background: l(background, other.background),
      backgroundAlt: l(backgroundAlt, other.backgroundAlt),
      blobs: [for (var i = 0; i < blobs.length; i++) l(blobs[i], other.blobs[i % other.blobs.length])],
      glass: l(glass, other.glass),
      glassStrong: l(glassStrong, other.glassStrong),
      glassBorder: l(glassBorder, other.glassBorder),
      glassHighlight: l(glassHighlight, other.glassHighlight),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      accent2: l(accent2, other.accent2),
      danger: l(danger, other.danger),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      blur: blur + (other.blur - blur) * t,
    );
  }
}

extension AuroraContext on BuildContext {
  Aurora get aurora => Aurora.of(this);
}

class AppTheme {
  /// Accent pairs chosen to stay distinguishable for each colour-vision type.
  static (Color, Color) accents(ColorBlindMode mode) => switch (mode) {
        ColorBlindMode.normal => (const Color(0xFF8B5CF6), const Color(0xFF22D3EE)),
        ColorBlindMode.deuteranopia => (const Color(0xFF3B82F6), const Color(0xFFF59E0B)),
        ColorBlindMode.protanopia => (const Color(0xFF2563EB), const Color(0xFFFBBF24)),
        ColorBlindMode.tritanopia => (const Color(0xFFE11D48), const Color(0xFF14B8A6)),
      };

  static Aurora tokens({
    required bool dark,
    required bool highContrast,
    required ColorBlindMode mode,
  }) {
    final (accent, accent2) = accents(mode);
    final danger = mode == ColorBlindMode.normal || mode == ColorBlindMode.tritanopia
        ? const Color(0xFFF43F5E)
        : const Color(0xFFEA580C); // orange reads better than red for red-green deficiency

    if (highContrast) {
      return Aurora(
        isDark: dark,
        highContrast: true,
        background: dark ? Colors.black : Colors.white,
        backgroundAlt: dark ? Colors.black : Colors.white,
        blobs: const [Colors.transparent, Colors.transparent, Colors.transparent],
        glass: dark ? Colors.black : Colors.white,
        glassStrong: dark ? const Color(0xFF111111) : const Color(0xFFF2F2F2),
        glassBorder: dark ? Colors.white : Colors.black,
        glassHighlight: dark ? Colors.white : Colors.black,
        textPrimary: dark ? Colors.white : Colors.black,
        textSecondary: dark ? Colors.white : Colors.black,
        textMuted: dark ? const Color(0xFFE5E5E5) : const Color(0xFF1A1A1A),
        accent: dark ? Color.lerp(accent, Colors.white, 0.25)! : Color.lerp(accent, Colors.black, 0.25)!,
        accent2: dark ? Color.lerp(accent2, Colors.white, 0.25)! : Color.lerp(accent2, Colors.black, 0.35)!,
        danger: dark ? const Color(0xFFFF6B81) : const Color(0xFFB00020),
        success: dark ? const Color(0xFF4ADE80) : const Color(0xFF006B2E),
        warning: dark ? const Color(0xFFFFD166) : const Color(0xFF8A5A00),
        blur: 0,
      );
    }

    if (dark) {
      return Aurora(
        isDark: true,
        highContrast: false,
        background: const Color(0xFF060914),
        backgroundAlt: const Color(0xFF0D1230),
        blobs: [accent, accent2, Color.lerp(accent, const Color(0xFFEC4899), 0.6)!],
        glass: Colors.white.withValues(alpha: 0.055),
        glassStrong: const Color(0xFF151A33).withValues(alpha: 0.78),
        glassBorder: Colors.white.withValues(alpha: 0.11),
        glassHighlight: Colors.white.withValues(alpha: 0.22),
        textPrimary: const Color(0xFFF8FAFC),
        textSecondary: const Color(0xFFCBD5E1),
        textMuted: const Color(0xFF94A3B8),
        accent: accent,
        accent2: accent2,
        danger: danger,
        success: const Color(0xFF34D399),
        warning: const Color(0xFFFBBF24),
        blur: 24,
      );
    }

    return Aurora(
      isDark: false,
      highContrast: false,
      background: const Color(0xFFF4F2FF),
      backgroundAlt: const Color(0xFFE9F6FF),
      blobs: [
        Color.lerp(accent, Colors.white, 0.45)!,
        Color.lerp(accent2, Colors.white, 0.45)!,
        Color.lerp(const Color(0xFFF9A8D4), Colors.white, 0.2)!,
      ],
      glass: Colors.white.withValues(alpha: 0.55),
      glassStrong: Colors.white.withValues(alpha: 0.82),
      glassBorder: Colors.white.withValues(alpha: 0.85),
      glassHighlight: Colors.white,
      textPrimary: const Color(0xFF0F172A),
      textSecondary: const Color(0xFF334155),
      textMuted: const Color(0xFF64748B),
      accent: Color.lerp(accent, Colors.black, 0.12)!,
      accent2: Color.lerp(accent2, Colors.black, 0.25)!,
      danger: Color.lerp(danger, Colors.black, 0.1)!,
      success: const Color(0xFF059669),
      warning: const Color(0xFFB45309),
      blur: 22,
    );
  }

  static ThemeData build(SettingsProvider s) {
    final a = tokens(dark: s.darkMode, highContrast: s.highContrast, mode: s.colorBlindMode);
    final brightness = a.isDark ? Brightness.dark : Brightness.light;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: a.accent,
      onPrimary: Colors.white,
      secondary: a.accent2,
      onSecondary: a.isDark ? Colors.black : Colors.white,
      tertiary: a.blobs.last,
      onTertiary: Colors.white,
      error: a.danger,
      onError: Colors.white,
      surface: a.isDark ? const Color(0xFF121633) : Colors.white,
      onSurface: a.textPrimary,
      onSurfaceVariant: a.textSecondary,
      outline: a.glassBorder,
      outlineVariant: a.glassBorder,
      surfaceContainerHighest: a.glassStrong,
    );

    final body = GoogleFonts.interTextTheme(
      (a.isDark ? Typography.whiteMountainView : Typography.blackMountainView),
    ).apply(bodyColor: a.textPrimary, displayColor: a.textPrimary);

    TextStyle heading(double size, [FontWeight w = FontWeight.w700]) =>
        GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: w, color: a.textPrimary, height: 1.2, letterSpacing: -0.3);

    final textTheme = body.copyWith(
      displaySmall: heading(34, FontWeight.w800),
      headlineLarge: heading(30, FontWeight.w800),
      headlineMedium: heading(26),
      headlineSmall: heading(22),
      titleLarge: heading(19),
      titleMedium: heading(16, FontWeight.w600),
      titleSmall: heading(14, FontWeight.w600),
      bodyLarge: body.bodyLarge?.copyWith(fontSize: 16, height: 1.6, color: a.textPrimary),
      bodyMedium: body.bodyMedium?.copyWith(fontSize: 14, height: 1.5, color: a.textSecondary),
      bodySmall: body.bodySmall?.copyWith(fontSize: 12.5, color: a.textMuted),
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
    );

    final border = a.highContrast ? 2.0 : 1.0;
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: scheme.surface,
      extensions: [a],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      iconTheme: IconThemeData(color: a.textSecondary, size: 22),
      dividerTheme: DividerThemeData(color: a.glassBorder, thickness: border, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: a.textPrimary,
        titleTextStyle: heading(18),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: a.isDark ? Colors.white.withValues(alpha: a.highContrast ? 0 : 0.04) : Colors.white.withValues(alpha: 0.6),
        hintStyle: TextStyle(color: a.textMuted),
        labelStyle: TextStyle(color: a.textSecondary),
        floatingLabelStyle: TextStyle(color: a.accent, fontWeight: FontWeight.w600),
        prefixIconColor: a.textMuted,
        suffixIconColor: a.textMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: field(a.glassBorder, border),
        enabledBorder: field(a.glassBorder, border),
        focusedBorder: field(a.accent, border + 1),
        errorBorder: field(a.danger, border),
        focusedErrorBorder: field(a.danger, border + 1),
        errorStyle: TextStyle(color: a.danger),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: a.isDark ? const Color(0xFF111530) : const Color(0xFFFBFAFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: a.glassBorder, width: border),
        ),
        titleTextStyle: heading(19),
        contentTextStyle: textTheme.bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: a.isDark ? const Color(0xFF151A38) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: a.glassBorder, width: border),
        ),
        textStyle: TextStyle(color: a.textPrimary, fontSize: 14),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(a.isDark ? const Color(0xFF151A38) : Colors.white),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: a.glassBorder, width: border),
          )),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: a.isDark ? const Color(0xFF111530) : const Color(0xFFFBFAFF),
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: a.textMuted,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: a.isDark ? const Color(0xFF1E2448) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12.5),
        waitDuration: const Duration(milliseconds: 400),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 24),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : a.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? a.accent : a.glassBorder,
        ),
        trackOutlineColor: WidgetStatePropertyAll(a.highContrast ? a.glassBorder : Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: a.accent,
        inactiveTrackColor: a.glassBorder,
        thumbColor: Colors.white,
        overlayColor: a.accent.withValues(alpha: 0.2),
        showValueIndicator: ShowValueIndicator.never,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? a.accent.withValues(alpha: 0.22) : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? a.textPrimary : a.textSecondary,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: a.glassBorder, width: border)),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: a.accent),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: a.accent,
        selectionColor: a.accent.withValues(alpha: 0.35),
        selectionHandleColor: a.accent,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: a.accent,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: a.glass,
        side: BorderSide(color: a.glassBorder, width: border),
        labelStyle: TextStyle(color: a.textSecondary, fontWeight: FontWeight.w500),
        shape: const StadiumBorder(),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(a.textMuted.withValues(alpha: 0.4)),
        radius: const Radius.circular(8),
      ),
    );
  }
}

/// Colours offered when creating a subject.
const subjectColors = <String>[
  '#8B5CF6',
  '#6366F1',
  '#3B82F6',
  '#06B6D4',
  '#14B8A6',
  '#22C55E',
  '#EAB308',
  '#F97316',
  '#EF4444',
  '#EC4899',
];

/// Icons offered for subjects (keys must match the backend's allow-list).
const subjectIcons = <String, IconData>{
  'book': Icons.menu_book_rounded,
  'code': Icons.code_rounded,
  'science': Icons.science_rounded,
  'math': Icons.calculate_rounded,
  'language': Icons.translate_rounded,
  'history': Icons.history_edu_rounded,
  'art': Icons.palette_rounded,
  'music': Icons.music_note_rounded,
  'business': Icons.business_center_rounded,
  'health': Icons.favorite_rounded,
  'design': Icons.design_services_rounded,
  'globe': Icons.public_rounded,
  'brain': Icons.psychology_rounded,
  'star': Icons.star_rounded,
};

Color hexColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0x8B5CF6;
  return Color(0xFF000000 | value);
}

IconData subjectIcon(String key) => subjectIcons[key] ?? Icons.menu_book_rounded;
