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
    final measuredHeartRates = <double>[];
    final restingHeartRates = <double>[];
    HealthRecord? latestHeartRateRecord;
    HealthRecord? latestRestingRecord;
    final spo2Values = <double>[];
    final stressValues = <double>[];
    HealthRecord? latestStressRecord;
    final counts = <HealthMetricType, int>{};
    HealthRecord? latestWeight;
    HealthRecord? latestHeight;

    for (final record in records) {
      counts[record.metricType] = (counts[record.metricType] ?? 0) + 1;
      switch (record.metricType) {
        case HealthMetricType.steps:
          totalSteps += record.value.round();
        case HealthMetricType.heartRate:
          if (!record.value.isFinite || record.value <= 0) {
            continue;
          }
          if (_isMoreRecent(record, latestHeartRateRecord)) {
            latestHeartRateRecord = record;
          }
          if (record.metadata['heart_rate_kind'] == 'resting') {
            restingHeartRates.add(record.value);
            if (_isMoreRecent(record, latestRestingRecord)) {
              latestRestingRecord = record;
            }
          } else {
            measuredHeartRates.add(record.value);
          }
        case HealthMetricType.sleepStage:
          totalSleepMinutes += record.value;
        case HealthMetricType.oxygenSaturation:
          spo2Values.add(record.value);
        case HealthMetricType.stress:
          if (!record.value.isFinite ||
              record.value <= 0 ||
              record.value > 100) {
            continue;
          }
          stressValues.add(record.value);
          if (_isMoreRecent(record, latestStressRecord)) {
            latestStressRecord = record;
          }
        case HealthMetricType.exercise:
          workoutCount++;
        case HealthMetricType.calories:
          totalCaloriesKcal += record.value;
        case HealthMetricType.distance:
          totalDistanceMeters += record.value;
        case HealthMetricType.weight:
          if (!record.value.isFinite || record.value <= 0) {
            continue;
          }
          if (_isMoreRecent(record, latestWeight)) {
            latestWeight = record;
          }
        case HealthMetricType.height:
          if (!record.value.isFinite || record.value <= 0) {
            continue;
          }
          if (_isMoreRecent(record, latestHeight)) {
            latestHeight = record;
          }
        case HealthMetricType.bodyFat:
        case HealthMetricType.bloodPressureSystolic:
        case HealthMetricType.bloodPressureDiastolic:
          break;
      }
    }

    final primaryHeartRates = measuredHeartRates.isNotEmpty
        ? measuredHeartRates
        : restingHeartRates;
    final totalHrSamples = measuredHeartRates.length + restingHeartRates.length;

    return HealthSummary(
      totalSteps: totalSteps,
      averageHeartRate: _averageOrNull(primaryHeartRates),
      minHeartRate: _minOrNull(primaryHeartRates),
      maxHeartRate: _maxOrNull(primaryHeartRates),
      latestHeartRate: latestHeartRateRecord?.value,
      latestHeartRateAt: latestHeartRateRecord?.endTime,
      restingHeartRate:
          latestRestingRecord?.value ?? _averageOrNull(restingHeartRates),
      heartRateSampleCount: totalHrSamples,
      totalSleepMinutes: totalSleepMinutes,
      averageOxygenSaturation: _averageOrNull(spo2Values),
      averageStressScore: _averageOrNull(stressValues),
      latestStressScore: latestStressRecord?.value,
      minStressScore: _minOrNull(stressValues),
      maxStressScore: _maxOrNull(stressValues),
      stressSampleCount: stressValues.length,
      workoutCount: workoutCount,
      latestWeightKg: latestWeight?.value,
      latestWeightAt: latestWeight?.endTime,
      latestHeightMeters: latestHeight?.value,
      latestHeightAt: latestHeight?.endTime,
      totalCaloriesKcal: totalCaloriesKcal,
      totalDistanceMeters: totalDistanceMeters,
      totalRecords: records.length,
      countsByMetric: counts,
    );
  }

  bool _isMoreRecent(HealthRecord candidate, HealthRecord? current) {
    if (current == null) {
      return true;
    }
    final endCmp = candidate.endTime.compareTo(current.endTime);
    if (endCmp != 0) {
      return endCmp > 0;
    }
    return candidate.startTime.isAfter(current.startTime);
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
