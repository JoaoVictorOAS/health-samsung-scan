import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_summary.dart';

class HealthSummaryCalculator {
  const HealthSummaryCalculator();

  HealthSummary calculate(List<HealthRecord> records) {
    if (records.isEmpty) {
      return const HealthSummary.empty();
    }

    var totalSteps = 0;
    var totalSleepMinutes = 0.0;
    var workoutCount = 0;
    var totalCaloriesKcal = 0.0;
    var totalDistanceMeters = 0.0;
    final heartRates = <double>[];
    final spo2Values = <double>[];
    final stressValues = <double>[];
    final counts = <HealthMetricType, int>{};
    HealthRecord? latestWeight;

    for (final record in records) {
      counts[record.metricType] = (counts[record.metricType] ?? 0) + 1;
      switch (record.metricType) {
        case HealthMetricType.steps:
          totalSteps += record.value.round();
        case HealthMetricType.heartRate:
          heartRates.add(record.value);
        case HealthMetricType.sleepStage:
          totalSleepMinutes += record.value;
        case HealthMetricType.oxygenSaturation:
          spo2Values.add(record.value);
        case HealthMetricType.stress:
          stressValues.add(record.value);
        case HealthMetricType.exercise:
          workoutCount++;
        case HealthMetricType.calories:
          totalCaloriesKcal += record.value;
        case HealthMetricType.distance:
          totalDistanceMeters += record.value;
        case HealthMetricType.weight:
          if (latestWeight == null ||
              record.startTime.isAfter(latestWeight.startTime)) {
            latestWeight = record;
          }
        case HealthMetricType.bodyFat:
        case HealthMetricType.bloodPressureSystolic:
        case HealthMetricType.bloodPressureDiastolic:
          break;
      }
    }

    return HealthSummary(
      totalSteps: totalSteps,
      averageHeartRate: _averageOrNull(heartRates),
      minHeartRate: _minOrNull(heartRates),
      maxHeartRate: _maxOrNull(heartRates),
      totalSleepMinutes: totalSleepMinutes,
      averageOxygenSaturation: _averageOrNull(spo2Values),
      averageStressScore: _averageOrNull(stressValues),
      workoutCount: workoutCount,
      latestWeightKg: latestWeight?.value,
      totalCaloriesKcal: totalCaloriesKcal,
      totalDistanceMeters: totalDistanceMeters,
      totalRecords: records.length,
      countsByMetric: counts,
    );
  }

  double? _averageOrNull(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    var sum = 0.0;
    for (final value in values) {
      sum += value;
    }
    return sum / values.length;
  }

  double? _minOrNull(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    var minVal = values.first;
    for (final value in values.skip(1)) {
      if (value < minVal) {
        minVal = value;
      }
    }
    return minVal;
  }

  double? _maxOrNull(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    var maxVal = values.first;
    for (final value in values.skip(1)) {
      if (value > maxVal) {
        maxVal = value;
      }
    }
    return maxVal;
  }
}
