import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/domain/ports/sync_history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsHistoryStore implements SyncHistoryStore {
  SharedPrefsHistoryStore({
    Future<SharedPreferences>? preferencesFuture,
    this._maxEntries = 50,
  }) : _preferencesFuture =
           preferencesFuture ?? SharedPreferences.getInstance();

  static const String _storageKey = 'sync_history_v1';
  final Future<SharedPreferences> _preferencesFuture;
  final int _maxEntries;

  @override
  Future<List<SyncRunResult>> loadHistory() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <SyncRunResult>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        return const <SyncRunResult>[];
      }

      final results = <SyncRunResult>[];
      for (final item in decoded) {
        if (item is Map<Object?, Object?>) {
          final typed = <String, Object?>{};
          for (final entry in item.entries) {
            if (entry.key is String) {
              typed[entry.key as String] = entry.value;
            }
          }
          final parsed = SyncRunResult.fromJson(typed);
          if (parsed != null) {
            results.add(parsed);
          }
        }
      }
      return results;
    } catch (_) {
      return const <SyncRunResult>[];
    }
  }

  @override
  Future<void> append(SyncRunResult result) async {
    final existing = await loadHistory();
    final updated = <SyncRunResult>[result, ...existing];
    if (updated.length > _maxEntries) {
      updated.removeRange(_maxEntries, updated.length);
    }

    final prefs = await _preferencesFuture;
    final serialized = updated.map((item) => item.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(serialized));
  }

  @override
  Future<void> clear() async {
    final prefs = await _preferencesFuture;
    await prefs.remove(_storageKey);
  }
}
