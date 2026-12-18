import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';

class SyncConfiguration {
  SyncConfiguration({
    required this.autoSyncEnabled,
    required this.intervalHours,
    required this.lookbackDays,
    required this.driveFolderName,
    required this.exportJson,
    required this.exportCsv,
    required this.wifiOnly,
    required Set<HealthMetricType> enabledMetrics,
    DateTime? lastSyncAt,
  }) : enabledMetrics = Set<HealthMetricType>.unmodifiable(enabledMetrics),
       lastSyncAt = lastSyncAt?.toUtc();

  static const String defaultDriveFolderName = 'Samsung Health Scans';
  static const int currentSchemaVersion = 2;

  factory SyncConfiguration.defaults() {
    return SyncConfiguration(
      autoSyncEnabled: false,
      intervalHours: 24,
      lookbackDays: 7,
      driveFolderName: defaultDriveFolderName,
      exportJson: true,
      exportCsv: true,
      wifiOnly: true,
      enabledMetrics: HealthMetricType.values.toSet(),
    );
  }

  final bool autoSyncEnabled;
  final int intervalHours;
  final int lookbackDays;
  final String driveFolderName;
  final bool exportJson;
  final bool exportCsv;
  final bool wifiOnly;
  final Set<HealthMetricType> enabledMetrics;
  final DateTime? lastSyncAt;

  bool get hasAnyExportFormat => exportJson || exportCsv;

  SyncConfiguration copyWith({
    bool? autoSyncEnabled,
    int? intervalHours,
    int? lookbackDays,
    String? driveFolderName,
    bool? exportJson,
    bool? exportCsv,
    bool? wifiOnly,
    Set<HealthMetricType>? enabledMetrics,
    DateTime? lastSyncAt,
    bool clearLastSyncAt = false,
  }) {
    return SyncConfiguration(
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      intervalHours: intervalHours ?? this.intervalHours,
      lookbackDays: lookbackDays ?? this.lookbackDays,
      driveFolderName: driveFolderName ?? this.driveFolderName,
      exportJson: exportJson ?? this.exportJson,
      exportCsv: exportCsv ?? this.exportCsv,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      enabledMetrics: enabledMetrics ?? this.enabledMetrics,
      lastSyncAt: clearLastSyncAt ? null : (lastSyncAt ?? this.lastSyncAt),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schema_version': currentSchemaVersion,
      'auto_sync_enabled': autoSyncEnabled,
      'interval_hours': intervalHours,
      'lookback_days': lookbackDays,
      'drive_folder_name': driveFolderName,
      'export_json': exportJson,
      'export_csv': exportCsv,
      'wifi_only': wifiOnly,
      'enabled_metrics': enabledMetrics.map((m) => m.key).toList(),
      if (lastSyncAt != null) 'last_sync_at_utc': lastSyncAt!.toIso8601String(),
    };
  }

  static SyncConfiguration fromJson(Map<String, Object?> json) {
    final defaults = SyncConfiguration.defaults();

    final schemaVersionRaw = json['schema_version'];
    final schemaVersion = schemaVersionRaw is int ? schemaVersionRaw : 1;
    final autoSync = json['auto_sync_enabled'];
    final interval = json['interval_hours'];
    final lookback = json['lookback_days'];
    final folder = json['drive_folder_name'];
    final exportJsonValue = json['export_json'];
    final exportCsvValue = json['export_csv'];
    final wifiOnlyValue = json['wifi_only'];
    final metricsRaw = json['enabled_metrics'];
    final lastSyncRaw = json['last_sync_at_utc'];

    final parsedMetrics = <HealthMetricType>{};
    if (metricsRaw is List<Object?>) {
      for (final item in metricsRaw) {
        if (item is String) {
          final parsed = HealthMetricType.fromKey(item);
          if (parsed != null) {
            parsedMetrics.add(parsed);
          }
        }
      }
    }
    if (schemaVersion < currentSchemaVersion && parsedMetrics.isNotEmpty) {
      parsedMetrics.add(HealthMetricType.height);
    }

    final resolvedFolder = folder is String && folder.trim().isNotEmpty
        ? folder.trim()
        : defaults.driveFolderName;

    final resolvedLastSync = lastSyncRaw is String
        ? DateTime.tryParse(lastSyncRaw)?.toUtc()
        : null;

    return SyncConfiguration(
      autoSyncEnabled: autoSync is bool ? autoSync : defaults.autoSyncEnabled,
      intervalHours: interval is int && interval > 0
          ? interval
          : defaults.intervalHours,
      lookbackDays: lookback is int && lookback > 0
          ? lookback
          : defaults.lookbackDays,
      driveFolderName: resolvedFolder,
      exportJson: exportJsonValue is bool
          ? exportJsonValue
          : defaults.exportJson,
      exportCsv: exportCsvValue is bool ? exportCsvValue : defaults.exportCsv,
      wifiOnly: wifiOnlyValue is bool ? wifiOnlyValue : defaults.wifiOnly,
      enabledMetrics: parsedMetrics.isEmpty
          ? defaults.enabledMetrics
          : parsedMetrics,
      lastSyncAt: resolvedLastSync,
    );
  }
}
