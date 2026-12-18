import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';

class HealthSummary {
  HealthSummary({
    required this.totalSteps,
    required this.averageHeartRate,
    required this.minHeartRate,
    required this.maxHeartRate,
    required this.totalSleepMinutes,
    required this.averageOxygenSaturation,
    required this.averageStressScore,
    required this.workoutCount,
    required this.latestWeightKg,
    required this.totalCaloriesKcal,
    required this.totalDistanceMeters,
    required this.totalRecords,
    required Map<HealthMetricType, int> countsByMetric,
    this.latestHeartRate,
    DateTime? latestHeartRateAt,
    this.restingHeartRate,
    this.heartRateSampleCount = 0,
  }) : latestHeartRateAt = latestHeartRateAt?.toUtc(),
       countsByMetric = Map<HealthMetricType, int>.unmodifiable(countsByMetric);

  const HealthSummary.empty()
    : totalSteps = 0,
      averageHeartRate = null,
      minHeartRate = null,
      maxHeartRate = null,
      latestHeartRate = null,
      latestHeartRateAt = null,
      restingHeartRate = null,
      heartRateSampleCount = 0,
      totalSleepMinutes = 0,
      averageOxygenSaturation = null,
      averageStressScore = null,
      workoutCount = 0,
      latestWeightKg = null,
      totalCaloriesKcal = 0,
      totalDistanceMeters = 0,
      totalRecords = 0,
      countsByMetric = const <HealthMetricType, int>{};

  final int totalSteps;
  final double? averageHeartRate;
  final double? minHeartRate;
  final double? maxHeartRate;
  final double? latestHeartRate;
  final DateTime? latestHeartRateAt;
  final double? restingHeartRate;
  final int heartRateSampleCount;
  final double totalSleepMinutes;
  final double? averageOxygenSaturation;
  final double? averageStressScore;
  final int workoutCount;
  final double? latestWeightKg;
  final double totalCaloriesKcal;
  final double totalDistanceMeters;
  final int totalRecords;
  final Map<HealthMetricType, int> countsByMetric;

  Map<String, Object?> toJson() {
    final counts = <String, int>{};
    for (final entry in countsByMetric.entries) {
      counts[entry.key.key] = entry.value;
    }

    return <String, Object?>{
      'total_steps': totalSteps,
      'average_heart_rate_bpm': averageHeartRate,
      'min_heart_rate_bpm': minHeartRate,
      'max_heart_rate_bpm': maxHeartRate,
      'latest_heart_rate_bpm': latestHeartRate,
      if (latestHeartRateAt != null)
        'latest_heart_rate_at_utc': latestHeartRateAt!.toIso8601String(),
      'resting_heart_rate_bpm': restingHeartRate,
      'heart_rate_sample_count': heartRateSampleCount,
      'total_sleep_minutes': totalSleepMinutes,
      'average_spo2_percent': averageOxygenSaturation,
      'average_stress_score': averageStressScore,
      'workout_count': workoutCount,
      'latest_weight_kg': latestWeightKg,
      'total_calories_kcal': totalCaloriesKcal,
      'total_distance_meters': totalDistanceMeters,
      'total_records': totalRecords,
      'counts_by_metric': counts,
    };
  }
}
