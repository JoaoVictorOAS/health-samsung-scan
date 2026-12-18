import 'package:health/health.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';

class HealthConnectMapper {
  const HealthConnectMapper();

  static const Map<HealthMetricType, List<HealthDataType>>
  _metricToHealthTypes = <HealthMetricType, List<HealthDataType>>{
    HealthMetricType.steps: <HealthDataType>[HealthDataType.STEPS],
    HealthMetricType.heartRate: <HealthDataType>[
      HealthDataType.HEART_RATE,
      HealthDataType.RESTING_HEART_RATE,
    ],
    HealthMetricType.sleepStage: <HealthDataType>[HealthDataType.SLEEP_SESSION],
    HealthMetricType.exercise: <HealthDataType>[HealthDataType.WORKOUT],
    HealthMetricType.oxygenSaturation: <HealthDataType>[
      HealthDataType.BLOOD_OXYGEN,
    ],
    HealthMetricType.weight: <HealthDataType>[HealthDataType.WEIGHT],
    HealthMetricType.height: <HealthDataType>[HealthDataType.HEIGHT],
    HealthMetricType.bodyFat: <HealthDataType>[
      HealthDataType.BODY_FAT_PERCENTAGE,
    ],
    HealthMetricType.calories: <HealthDataType>[
      HealthDataType.TOTAL_CALORIES_BURNED,
    ],
    HealthMetricType.bloodPressureSystolic: <HealthDataType>[
      HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
    ],
    HealthMetricType.bloodPressureDiastolic: <HealthDataType>[
      HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    ],
    HealthMetricType.distance: <HealthDataType>[HealthDataType.DISTANCE_DELTA],
    HealthMetricType.stress: <HealthDataType>[],
  };

  List<HealthDataType> mapToHealthTypes(Set<HealthMetricType> metrics) {
    final mapped = <HealthDataType>{};
    for (final metric in metrics) {
      final types = _metricToHealthTypes[metric];
      if (types != null) {
        mapped.addAll(types);
      }
    }
    return mapped.toList();
  }

  List<HealthRecord> mapPoints(List<HealthDataPoint> points) {
    final records = <HealthRecord>[];
    for (final point in points) {
      final mapped = mapPoint(point);
      if (mapped != null) {
        records.add(mapped);
      }
    }
    return records;
  }

  HealthRecord? mapPoint(HealthDataPoint point) {
    final metric = _mapHealthDataType(point.type);
    if (metric == null) {
      return null;
    }

    final resolved = _extractValueAndMetadata(point, metric);
    if (resolved == null) {
      return null;
    }

    final device = _resolveDeviceName(point);
    final stableId = point.uuid.isNotEmpty
        ? (metric == HealthMetricType.heartRate
              ? '${point.uuid}_${point.dateFrom.toUtc().millisecondsSinceEpoch}'
              : point.uuid)
        : 'hc_${metric.key}_${point.dateFrom.toUtc().millisecondsSinceEpoch}';

    return HealthRecord(
      id: stableId,
      metricType: metric,
      value: resolved.$1,
      unit: resolved.$2,
      startTime: point.dateFrom,
      endTime: point.dateTo,
      source: HealthDataSourceType.healthConnect,
      deviceName: device,
      metadata: resolved.$3,
    );
  }

  HealthMetricType? _mapHealthDataType(HealthDataType type) {
    return switch (type) {
      HealthDataType.STEPS => HealthMetricType.steps,
      HealthDataType.HEART_RATE ||
      HealthDataType.RESTING_HEART_RATE => HealthMetricType.heartRate,
      HealthDataType.SLEEP_SESSION ||
      HealthDataType.SLEEP_ASLEEP ||
      HealthDataType.SLEEP_LIGHT ||
      HealthDataType.SLEEP_DEEP ||
      HealthDataType.SLEEP_REM => HealthMetricType.sleepStage,
      HealthDataType.WORKOUT => HealthMetricType.exercise,
      HealthDataType.BLOOD_OXYGEN => HealthMetricType.oxygenSaturation,
      HealthDataType.WEIGHT => HealthMetricType.weight,
      HealthDataType.HEIGHT => HealthMetricType.height,
      HealthDataType.BODY_FAT_PERCENTAGE => HealthMetricType.bodyFat,
      HealthDataType.TOTAL_CALORIES_BURNED ||
      HealthDataType.ACTIVE_ENERGY_BURNED => HealthMetricType.calories,
      HealthDataType.BLOOD_PRESSURE_SYSTOLIC =>
        HealthMetricType.bloodPressureSystolic,
      HealthDataType.BLOOD_PRESSURE_DIASTOLIC =>
        HealthMetricType.bloodPressureDiastolic,
      HealthDataType.DISTANCE_DELTA => HealthMetricType.distance,
      _ => null,
    };
  }

  (double, String, Map<String, Object?>)? _extractValueAndMetadata(
    HealthDataPoint point,
    HealthMetricType metric,
  ) {
    final value = point.value;
    if (metric == HealthMetricType.sleepStage) {
      final minutes =
          point.dateTo.difference(point.dateFrom).inSeconds.toDouble() / 60.0;
      if (minutes <= 0) {
        return null;
      }
      return (
        minutes,
        metric.defaultUnit,
        <String, Object?>{
          'source_app': point.sourceName,
          'sleep_type': point.type.name,
        },
      );
    }

    if (value is WorkoutHealthValue) {
      final durationMinutes =
          point.dateTo.difference(point.dateFrom).inSeconds.toDouble() / 60.0;
      return (
        durationMinutes > 0 ? durationMinutes : 0.0,
        metric.defaultUnit,
        <String, Object?>{
          'source_app': point.sourceName,
          'activity_type': value.workoutActivityType.name,
          if (value.totalEnergyBurned != null)
            'calories_kcal': value.totalEnergyBurned,
          if (value.totalDistance != null)
            'distance_meters': value.totalDistance,
          if (value.totalSteps != null) 'steps': value.totalSteps,
        },
      );
    }

    if (value is NumericHealthValue) {
      var numericValue = value.numericValue.toDouble();
      if (!numericValue.isFinite) {
        return null;
      }
      if (metric == HealthMetricType.heartRate ||
          metric == HealthMetricType.weight ||
          metric == HealthMetricType.bodyFat) {
        if (numericValue <= 0) {
          return null;
        }
      }
      if (metric == HealthMetricType.height) {
        if (numericValue <= 0) {
          return null;
        }
        if (numericValue > 3.0) {
          numericValue = numericValue / 100.0;
        }
      }
      return (
        numericValue,
        metric.defaultUnit,
        <String, Object?>{
          'source_app': point.sourceName,
          'recording_method': point.recordingMethod.name,
          if (metric == HealthMetricType.heartRate)
            'heart_rate_kind': point.type == HealthDataType.RESTING_HEART_RATE
                ? 'resting'
                : 'measured',
        },
      );
    }

    return null;
  }

  String? _resolveDeviceName(HealthDataPoint point) {
    final model = point.deviceModel;
    if (model != null && model.trim().isNotEmpty) {
      return model.trim();
    }
    if (point.sourceName.trim().isNotEmpty) {
      return point.sourceName.trim();
    }
    return null;
  }
}
