import 'package:material_ui/material_ui.dart';

@immutable
class AppTelemetryColors extends ThemeExtension<AppTelemetryColors> {
  const AppTelemetryColors({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.activity,
    required this.heartRate,
    required this.sleep,
    required this.oxygen,
    required this.stress,
    required this.accent,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color activity;
  final Color heartRate;
  final Color sleep;
  final Color oxygen;
  final Color stress;
  final Color accent;

  static const AppTelemetryColors light = AppTelemetryColors(
    canvas: Color(0xFFF5F6F8),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF2F4F7),
    hairline: Color(0xFFE4E7EC),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF667085),
    activity: Color(0xFF12B76A),
    heartRate: Color(0xFFF04438),
    sleep: Color(0xFF4F46E5),
    oxygen: Color(0xFF0284C7),
    stress: Color(0xFFD97706),
    accent: Color(0xFF0F62FE),
  );

  static const AppTelemetryColors dark = AppTelemetryColors(
    canvas: Color(0xFF0B0C0F),
    surface: Color(0xFF16181D),
    surfaceSubtle: Color(0xFF1F2229),
    hairline: Color(0xFF2A2E37),
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: Color(0xFF98A2B3),
    activity: Color(0xFF2DD487),
    heartRate: Color(0xFFFF6B6B),
    sleep: Color(0xFF818CF8),
    oxygen: Color(0xFF38BDF8),
    stress: Color(0xFFFBBF24),
    accent: Color(0xFF3B82F6),
  );

  static AppTelemetryColors of(BuildContext context) {
    final extension = Theme.of(context).extension<AppTelemetryColors>();
    if (extension != null) {
      return extension;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light;
  }

  @override
  AppTelemetryColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? hairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? activity,
    Color? heartRate,
    Color? sleep,
    Color? oxygen,
    Color? stress,
    Color? accent,
  }) {
    return AppTelemetryColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      hairline: hairline ?? this.hairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      activity: activity ?? this.activity,
      heartRate: heartRate ?? this.heartRate,
      sleep: sleep ?? this.sleep,
      oxygen: oxygen ?? this.oxygen,
      stress: stress ?? this.stress,
      accent: accent ?? this.accent,
    );
  }

  @override
  AppTelemetryColors lerp(covariant AppTelemetryColors? other, double t) {
    if (other == null) {
      return this;
    }
    return AppTelemetryColors(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      activity: Color.lerp(activity, other.activity, t) ?? activity,
      heartRate: Color.lerp(heartRate, other.heartRate, t) ?? heartRate,
      sleep: Color.lerp(sleep, other.sleep, t) ?? sleep,
      oxygen: Color.lerp(oxygen, other.oxygen, t) ?? oxygen,
      stress: Color.lerp(stress, other.stress, t) ?? stress,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
    );
  }
}

class AppTypography {
  const AppTypography._();

  static TextStyle? tabular(TextStyle? base) {
    if (base == null) {
      return null;
    }
    return base.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    const tokens = AppTelemetryColors.light;
    final scheme = ColorScheme.light(
      primary: tokens.accent,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE8F0FE),
      onPrimaryContainer: const Color(0xFF0B3B96),
      secondary: tokens.activity,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE6F7EF),
      onSecondaryContainer: const Color(0xFF085D3A),
      tertiary: tokens.stress,
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFFEF3C7),
      onTertiaryContainer: const Color(0xFF78350F),
      error: const Color(0xFFD92D20),
      onError: Colors.white,
      errorContainer: const Color(0xFFFEE4E2),
      onErrorContainer: const Color(0xFF7A271A),
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: tokens.surface,
      surfaceContainer: tokens.surfaceSubtle,
      surfaceContainerHigh: const Color(0xFFEAECF0),
      surfaceContainerHighest: const Color(0xFFE4E7EC),
      outline: const Color(0xFFD0D5DD),
      outlineVariant: tokens.hairline,
    );
    return _buildTheme(scheme: scheme, tokens: tokens);
  }

  static ThemeData dark() {
    const tokens = AppTelemetryColors.dark;
    final scheme = ColorScheme.dark(
      primary: tokens.accent,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFF172554),
      onPrimaryContainer: const Color(0xFFDBEAFE),
      secondary: tokens.activity,
      onSecondary: const Color(0xFF042F1E),
      secondaryContainer: const Color(0xFF0B3B28),
      onSecondaryContainer: const Color(0xFFA7F3D0),
      tertiary: tokens.stress,
      onTertiary: const Color(0xFF2B1B04),
      tertiaryContainer: const Color(0xFF422006),
      onTertiaryContainer: const Color(0xFFFDE68A),
      error: const Color(0xFFF97066),
      onError: const Color(0xFF3D0E0A),
      errorContainer: const Color(0xFF55160C),
      onErrorContainer: const Color(0xFFFECDCA),
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      surfaceContainerLowest: tokens.canvas,
      surfaceContainerLow: tokens.surface,
      surfaceContainer: tokens.surfaceSubtle,
      surfaceContainerHigh: const Color(0xFF252932),
      surfaceContainerHighest: const Color(0xFF2E333E),
      outline: const Color(0xFF3B414E),
      outlineVariant: tokens.hairline,
    );
    return _buildTheme(scheme: scheme, tokens: tokens);
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required AppTelemetryColors tokens,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvas,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        height: 68,
        indicatorColor: tokens.accent.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.accent : tokens.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? tokens.accent : tokens.textSecondary,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          side: BorderSide(color: tokens.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.hairline,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceSubtle,
        selectedColor: tokens.accent.withValues(alpha: 0.16),
        side: BorderSide(color: tokens.hairline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
