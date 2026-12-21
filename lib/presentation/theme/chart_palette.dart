import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class ChartPaletteResolver {
  const ChartPaletteResolver._();

  static final RegExp _hexPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

  static Color resolveSeriesColor({
    required AppTelemetryColors tokens,
    required ChartSemanticColorRole role,
    String? explicitHex,
  }) {
    final override = parseHexColor(explicitHex);
    if (override != null) {
      return override;
    }
    return colorForRole(tokens, role);
  }

  static Color colorForRole(
    AppTelemetryColors tokens,
    ChartSemanticColorRole role,
  ) {
    switch (role) {
      case ChartSemanticColorRole.activity:
        return tokens.activity;
      case ChartSemanticColorRole.heartRate:
        return tokens.heartRate;
      case ChartSemanticColorRole.sleep:
        return tokens.sleep;
      case ChartSemanticColorRole.oxygen:
        return tokens.oxygen;
      case ChartSemanticColorRole.stress:
        return tokens.stress;
      case ChartSemanticColorRole.accent:
        return tokens.accent;
    }
  }

  static Color resolveSliceColor({
    required AppTelemetryColors tokens,
    required int index,
    required ChartSemanticColorRole fallbackRole,
    String? semanticStatusKey,
    String? explicitHex,
  }) {
    final semantic = _colorForSemanticStatus(tokens, semanticStatusKey);
    if (semantic != null) {
      return semantic;
    }

    final override = parseHexColor(explicitHex);
    if (override != null && index == 0) {
      return override;
    }

    final palette = buildHarmonicPalette(tokens, anchorRole: fallbackRole);
    return palette[index % palette.length];
  }

  static Color? _colorForSemanticStatus(
    AppTelemetryColors tokens,
    String? statusKey,
  ) {
    if (statusKey == null) {
      return null;
    }
    switch (statusKey.trim().toUpperCase()) {
      case 'CALMO':
        return tokens.activity;
      case 'NORMAL':
        return tokens.oxygen;
      case 'MODERADO':
        return tokens.stress;
      case 'ELEVADO':
        return const Color(0xFFF97316);
      case 'ALTO':
        return tokens.heartRate;
      case 'PROFUNDO':
        return tokens.sleep;
      case 'REM':
        return tokens.oxygen;
      case 'LEVE':
        return tokens.accent;
      case 'ACORDADO':
        return tokens.stress;
      default:
        return null;
    }
  }

  static List<Color> buildHarmonicPalette(
    AppTelemetryColors tokens, {
    ChartSemanticColorRole anchorRole = ChartSemanticColorRole.accent,
  }) {
    final anchor = colorForRole(tokens, anchorRole);
    final hsl = HSLColor.fromColor(anchor);
    final baseLightness = hsl.lightness.clamp(0.44, 0.62);
    final baseSaturation = hsl.saturation.clamp(0.50, 0.85);

    return <Color>[
      anchor,
      tokens.activity,
      tokens.oxygen,
      tokens.sleep,
      tokens.stress,
      tokens.heartRate,
      HSLColor.fromAHSL(
        1.0,
        (hsl.hue + 35) % 360,
        baseSaturation,
        baseLightness,
      ).toColor(),
      HSLColor.fromAHSL(
        1.0,
        (hsl.hue + 325) % 360,
        baseSaturation,
        baseLightness,
      ).toColor(),
      HSLColor.fromAHSL(
        1.0,
        (hsl.hue + 150) % 360,
        baseSaturation * 0.88,
        baseLightness,
      ).toColor(),
      HSLColor.fromAHSL(
        1.0,
        (hsl.hue + 210) % 360,
        baseSaturation * 0.85,
        (baseLightness + 0.06).clamp(0.40, 0.68),
      ).toColor(),
    ];
  }

  static Color? parseHexColor(String? rawHex) {
    if (rawHex == null) {
      return null;
    }
    final trimmed = rawHex.trim();
    if (!_hexPattern.hasMatch(trimmed)) {
      return null;
    }
    final rgb = int.tryParse(trimmed.substring(1), radix: 16);
    if (rgb == null) {
      return null;
    }
    return Color(0xFF000000 | rgb);
  }

  static List<String> presetHexSwatches() {
    return const <String>[
      '#0F62FE',
      '#12B76A',
      '#F04438',
      '#4F46E5',
      '#0284C7',
      '#D97706',
    ];
  }
}
