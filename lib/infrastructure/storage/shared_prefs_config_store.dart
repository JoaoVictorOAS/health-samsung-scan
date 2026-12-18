import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/domain/ports/sync_config_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsConfigStore implements SyncConfigStore {
  SharedPrefsConfigStore({Future<SharedPreferences>? preferencesFuture})
    : _preferencesFuture = preferencesFuture ?? SharedPreferences.getInstance();

  static const String _storageKey = 'sync_configuration_v1';
  final Future<SharedPreferences> _preferencesFuture;

  @override
  Future<SyncConfiguration> load() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return SyncConfiguration.defaults();
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        final typedMap = <String, Object?>{};
        for (final entry in decoded.entries) {
          if (entry.key is String) {
            typedMap[entry.key as String] = entry.value;
          }
        }
        return SyncConfiguration.fromJson(typedMap);
      }
    } catch (_) {
      return SyncConfiguration.defaults();
    }

    return SyncConfiguration.defaults();
  }

  @override
  Future<void> save(SyncConfiguration config) async {
    final prefs = await _preferencesFuture;
    await prefs.setString(_storageKey, jsonEncode(config.toJson()));
  }
}
