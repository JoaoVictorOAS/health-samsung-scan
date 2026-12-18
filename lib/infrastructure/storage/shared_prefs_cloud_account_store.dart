import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/cloud_account.dart';
import 'package:health_samsung_scan/domain/ports/cloud_account_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsCloudAccountStore implements CloudAccountStore {
  SharedPrefsCloudAccountStore({Future<SharedPreferences>? preferencesFuture})
    : _preferencesFuture = preferencesFuture ?? SharedPreferences.getInstance();

  static const String _storageKey = 'cloud_account_profile_v1';
  final Future<SharedPreferences> _preferencesFuture;

  @override
  Future<CloudAccount?> load() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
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
        return CloudAccount.fromJson(typedMap, hasDrivePermission: false);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  @override
  Future<void> save(CloudAccount account) async {
    final prefs = await _preferencesFuture;
    await prefs.setString(_storageKey, jsonEncode(account.toJson()));
  }

  @override
  Future<void> clear() async {
    final prefs = await _preferencesFuture;
    await prefs.remove(_storageKey);
  }
}
