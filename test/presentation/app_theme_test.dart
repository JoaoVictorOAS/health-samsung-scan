import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('AppTheme exposes light and dark telemetry color extensions', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    final lightExt = light.extension<AppTelemetryColors>();
    final darkExt = dark.extension<AppTelemetryColors>();

    expect(lightExt, isNotNull);
    expect(darkExt, isNotNull);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);

    final copied = lightExt!.copyWith(accent: const Color(0xFF000000));
    expect(copied.accent, const Color(0xFF000000));

    final lerped = lightExt.lerp(darkExt, 0.5);
    expect(lerped.canvas, isNot(equals(lightExt.canvas)));
  });

  test('AppTypography.tabular applies tabular figures cleanly', () {
    expect(AppTypography.tabular(null), isNull);
    final styled = AppTypography.tabular(const TextStyle(fontSize: 16));
    expect(styled?.fontFeatures, isNotEmpty);
  });
}
