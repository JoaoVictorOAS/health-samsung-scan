import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_mapper.dart';

void main() {
  const mapper = HealthConnectMapper();

  test('mapToHealthTypes maps supported metrics and omits stress', () {
    final types = mapper.mapToHealthTypes(const <HealthMetricType>{
      HealthMetricType.steps,
      HealthMetricType.heartRate,
      HealthMetricType.sleepStage,
      HealthMetricType.stress,
    });

    expect(
      types,
      containsAll(<HealthDataType>[
        HealthDataType.STEPS,
        HealthDataType.HEART_RATE,
        HealthDataType.SLEEP_SESSION,
      ]),
    );
    expect(types, hasLength(3));
  });

  test('mapPoints converts numeric, sleep, and workout points accurately', () {
    final start = DateTime.utc(2026, 12, 18, 7);
    final endSleep = DateTime.utc(2026, 12, 18, 13, 30);
    final endWorkout = DateTime.utc(2026, 12, 18, 7, 45);

    final points = <HealthDataPoint>[
      HealthDataPoint(
        uuid: 'hr-uuid',
        value: NumericHealthValue(numericValue: 78),
        type: HealthDataType.HEART_RATE,
        unit: HealthDataUnit.BEATS_PER_MINUTE,
        dateFrom: start,
        dateTo: start,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
        deviceModel: 'Galaxy Watch6',
      ),
      HealthDataPoint(
        uuid: 'sleep-uuid',
        value: NumericHealthValue(numericValue: 1),
        type: HealthDataType.SLEEP_SESSION,
        unit: HealthDataUnit.MINUTE,
        dateFrom: start,
        dateTo: endSleep,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'wo-uuid',
        value: WorkoutHealthValue(
          workoutActivityType: HealthWorkoutActivityType.RUNNING,
          totalEnergyBurned: 420,
          totalDistance: 6500,
        ),
        type: HealthDataType.WORKOUT,
        unit: HealthDataUnit.NO_UNIT,
        dateFrom: start,
        dateTo: endWorkout,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
    ];

    final records = mapper.mapPoints(points);
    expect(records, hasLength(3));

    expect(records[0].metricType, HealthMetricType.heartRate);
    expect(records[0].value, 78);
    expect(records[0].deviceName, 'Galaxy Watch6');

    expect(records[1].metricType, HealthMetricType.sleepStage);
    expect(records[1].value, 390);
    expect(records[1].deviceName, 'Samsung Health');

    expect(records[2].metricType, HealthMetricType.exercise);
    expect(records[2].value, 45);
    expect(records[2].metadata['calories_kcal'], 420);
  });
}
