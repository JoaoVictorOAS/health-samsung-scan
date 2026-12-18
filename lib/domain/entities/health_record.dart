import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';

class HealthRecord {
  HealthRecord({
    required this.id,
    required this.metricType,
    required this.value,
    required this.unit,
    required DateTime startTime,
    required DateTime endTime,
    required this.source,
    this.deviceName,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) : startTime = startTime.toUtc(),
       endTime = endTime.toUtc(),
       metadata = Map<String, Object?>.unmodifiable(metadata);

  final String id;
  final HealthMetricType metricType;
  final double value;
  final String unit;
  final DateTime startTime;
  final DateTime endTime;
  final HealthDataSourceType source;
  final String? deviceName;
  final Map<String, Object?> metadata;

  String get deduplicationKey {
    final normalizedValue = value.toStringAsFixed(3);
    return '${metricType.key}|${startTime.millisecondsSinceEpoch}|${endTime.millisecondsSinceEpoch}|$normalizedValue';
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'metric': metricType.key,
      'value': value,
      'unit': unit,
      'start_time_utc': startTime.toIso8601String(),
      'end_time_utc': endTime.toIso8601String(),
      'source': source.key,
      if (deviceName != null && deviceName!.isNotEmpty) 'device': deviceName,
      if (metadata.isNotEmpty) 'metadata': metadata,
    };
  }

  static HealthRecord? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final metricRaw = json['metric'];
    final valueRaw = json['value'];
    final unit = json['unit'];
    final startRaw = json['start_time_utc'];
    final endRaw = json['end_time_utc'];
    final sourceRaw = json['source'];

    if (id is! String ||
        metricRaw is! String ||
        valueRaw is! num ||
        unit is! String ||
        startRaw is! String ||
        endRaw is! String ||
        sourceRaw is! String) {
      return null;
    }

    final metric = HealthMetricType.fromKey(metricRaw);
    final source = HealthDataSourceType.fromKey(sourceRaw);
    final start = DateTime.tryParse(startRaw);
    final end = DateTime.tryParse(endRaw);
    if (metric == null || source == null || start == null || end == null) {
      return null;
    }

    final rawMetadata = json['metadata'];
    final metadata = <String, Object?>{};
    if (rawMetadata is Map<Object?, Object?>) {
      for (final entry in rawMetadata.entries) {
        if (entry.key is String) {
          metadata[entry.key as String] = entry.value;
        }
      }
    }

    final device = json['device'];
    return HealthRecord(
      id: id,
      metricType: metric,
      value: valueRaw.toDouble(),
      unit: unit,
      startTime: start.toUtc(),
      endTime: end.toUtc(),
      source: source,
      deviceName: device is String ? device : null,
      metadata: metadata,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is HealthRecord &&
        other.id == id &&
        other.metricType == metricType &&
        other.value == value &&
        other.unit == unit &&
        other.startTime == startTime &&
        other.endTime == endTime &&
        other.source == source &&
        other.deviceName == deviceName;
  }

  @override
  int get hashCode => Object.hash(
    id,
    metricType,
    value,
    unit,
    startTime,
    endTime,
    source,
    deviceName,
  );
}
