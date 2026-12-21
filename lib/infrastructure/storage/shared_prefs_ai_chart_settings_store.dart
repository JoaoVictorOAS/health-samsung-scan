import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/ports/ai_chart_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsAiChartSettingsStore implements AiChartSettingsStore {
  const SharedPrefsAiChartSettingsStore({
    this.fallbackApiKey = const String.fromEnvironment('GEMINI_API_KEY'),
  });

  static const String storageKey = 'health_samsung_scan.ai_chart_settings.v1';

  final String fallbackApiKey;

  @override
  Future<AiChartSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return AiChartSettings(apiKey: fallbackApiKey.trim());
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return AiChartSettings(apiKey: fallbackApiKey.trim());
      }
      final normalized = <String, Object?>{};
      for (final entry in decoded.entries) {
        if (entry.key is String) {
          normalized[entry.key as String] = entry.value;
        }
      }
      return AiChartSettings.fromJson(
        normalized,
        fallbackApiKey: fallbackApiKey,
      );
    } on FormatException {
      return AiChartSettings(apiKey: fallbackApiKey.trim());
    }
  }

  @override
  Future<void> save(AiChartSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(settings.toJson()));
  }

  @override
  Future<void> clearApiKey() async {
    final current = await load();
    await save(current.copyWith(apiKey: ''));
  }
}
