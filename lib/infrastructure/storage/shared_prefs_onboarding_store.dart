import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/domain/ports/onboarding_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsOnboardingStore implements OnboardingStore {
  static const String storageKey = 'health_samsung_scan.onboarding_state.v1';

  @override
  Future<OnboardingState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const OnboardingState.initial();
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return const OnboardingState.initial();
      }
      final normalized = <String, Object?>{};
      for (final entry in decoded.entries) {
        if (entry.key is String) {
          normalized[entry.key as String] = entry.value;
        }
      }
      return OnboardingState.fromJson(normalized);
    } on FormatException {
      return const OnboardingState.initial();
    }
  }

  @override
  Future<void> save(OnboardingState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(state.toJson()));
  }
}
