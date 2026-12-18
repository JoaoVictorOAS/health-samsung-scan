import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_data_source.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_mapper.dart';

class _FakeHealth extends Fake implements Health {
  _FakeHealth({required this.responses, this.throwOnFullHistory = false});

  final Map<
    HealthDataType,
    List<HealthDataPoint> Function(DateTime start, DateTime end)
  >
  responses;
  final bool throwOnFullHistory;

  @override
  Future<void> configure() async {}

  @override
  Future<bool> isHealthConnectAvailable() async => true;

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async => true;

  @override
  Future<List<HealthDataPoint>> getHealthDataFromTypes({
    required List<HealthDataType> types,
    required DateTime startTime,
    required DateTime endTime,
    List<RecordingMethod> recordingMethodsToFilter = const <RecordingMethod>[],
    Map<HealthDataType, HealthDataUnit>? preferredUnits,
    int? limit,
  }) async {
    final type = types.first;
    final lookbackDays = endTime.difference(startTime).inDays;
    if (throwOnFullHistory && lookbackDays > 365) {
      throw Exception('READ_HEALTH_DATA_HISTORY not granted');
    }
    final handler = responses[type];
    if (handler == null) {
      return const <HealthDataPoint>[];
    }
    return handler(startTime, endTime);
  }
}

void main() {
  const mapper = HealthConnectMapper();

  test(
    'mapToHealthTypes maps supported metrics including height and omits stress',
    () {
      final types = mapper.mapToHealthTypes(const <HealthMetricType>{
        HealthMetricType.steps,
        HealthMetricType.heartRate,
        HealthMetricType.sleepStage,
        HealthMetricType.height,
        HealthMetricType.stress,
      });

      expect(
        types,
        containsAll(<HealthDataType>[
          HealthDataType.STEPS,
          HealthDataType.HEART_RATE,
          HealthDataType.RESTING_HEART_RATE,
          HealthDataType.SLEEP_SESSION,
          HealthDataType.HEIGHT,
        ]),
      );
      expect(types, hasLength(5));
    },
  );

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
    expect(records[0].id, 'hr-uuid_${start.millisecondsSinceEpoch}');
    expect(records[0].value, 78);
    expect(records[0].metadata['heart_rate_kind'], 'measured');
    expect(records[0].deviceName, 'Galaxy Watch6');

    expect(records[1].metricType, HealthMetricType.sleepStage);
    expect(records[1].value, 390);
    expect(records[1].deviceName, 'Samsung Health');

    expect(records[2].metricType, HealthMetricType.exercise);
    expect(records[2].value, 45);
    expect(records[2].metadata['calories_kcal'], 420);
  });

  test('mapPoints assigns unique IDs to series samples, tags resting HR, and drops zero bpm', () {
    final t1 = DateTime.utc(2026, 12, 18, 8, 0);
    final t2 = DateTime.utc(2026, 12, 18, 8, 5);
    final t3 = DateTime.utc(2026, 12, 18, 8, 10);

    final points = <HealthDataPoint>[
      HealthDataPoint(
        uuid: 'series-uuid',
        value: NumericHealthValue(numericValue: 70),
        type: HealthDataType.HEART_RATE,
        unit: HealthDataUnit.BEATS_PER_MINUTE,
        dateFrom: t1,
        dateTo: t1,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'series-uuid',
        value: NumericHealthValue(numericValue: 82),
        type: HealthDataType.HEART_RATE,
        unit: HealthDataUnit.BEATS_PER_MINUTE,
        dateFrom: t2,
        dateTo: t2,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'resting-uuid',
        value: NumericHealthValue(numericValue: 58),
        type: HealthDataType.RESTING_HEART_RATE,
        unit: HealthDataUnit.BEATS_PER_MINUTE,
        dateFrom: t3,
        dateTo: t3,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'invalid-zero',
        value: NumericHealthValue(numericValue: 0),
        type: HealthDataType.HEART_RATE,
        unit: HealthDataUnit.BEATS_PER_MINUTE,
        dateFrom: t3,
        dateTo: t3,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
    ];

    final records = mapper.mapPoints(points);
    expect(records, hasLength(3));
    expect(records[0].id, isNot(equals(records[1].id)));
    expect(records[0].id, 'series-uuid_${t1.millisecondsSinceEpoch}');
    expect(records[1].id, 'series-uuid_${t2.millisecondsSinceEpoch}');
    expect(records[2].metadata['heart_rate_kind'], 'resting');
    expect(records[2].value, 58);
  });

  test('mapPoints normalizes height cm to meters and discards non-positive body metrics', () {
    final t1 = DateTime.utc(2026, 12, 18, 9, 0);
    final points = <HealthDataPoint>[
      HealthDataPoint(
        uuid: 'h-cm',
        value: NumericHealthValue(numericValue: 178),
        type: HealthDataType.HEIGHT,
        unit: HealthDataUnit.METER,
        dateFrom: t1,
        dateTo: t1,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'h-zero',
        value: NumericHealthValue(numericValue: 0),
        type: HealthDataType.HEIGHT,
        unit: HealthDataUnit.METER,
        dateFrom: t1,
        dateTo: t1,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'w-zero',
        value: NumericHealthValue(numericValue: 0),
        type: HealthDataType.WEIGHT,
        unit: HealthDataUnit.KILOGRAM,
        dateFrom: t1,
        dateTo: t1,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
      HealthDataPoint(
        uuid: 'bf-neg',
        value: NumericHealthValue(numericValue: -3),
        type: HealthDataType.BODY_FAT_PERCENTAGE,
        unit: HealthDataUnit.PERCENT,
        dateFrom: t1,
        dateTo: t1,
        sourcePlatform: HealthPlatformType.googleHealthConnect,
        sourceDeviceId: 'dev-1',
        sourceId: 'com.sec.android.app.shealth',
        sourceName: 'Samsung Health',
      ),
    ];

    final records = mapper.mapPoints(points);
    expect(records, hasLength(1));
    expect(records.first.metricType, HealthMetricType.height);
    expect(records.first.value, closeTo(1.78, 0.0001));
    expect(records.first.unit, 'm');
  });

  test(
    'HealthConnectDataSource falls back to latest historical weight and height',
    () async {
      final now = DateTime.utc(2026, 12, 18, 12, 0);
      final oldWeight = DateTime.utc(2026, 6, 1, 8, 0);
      final newerWeight = DateTime.utc(2026, 9, 15, 8, 0);
      final recentHeight = DateTime.utc(2026, 11, 28, 8, 0);

      final fakeHealth = _FakeHealth(
        throwOnFullHistory: false,
        responses:
            <
              HealthDataType,
              List<HealthDataPoint> Function(DateTime, DateTime)
            >{
              HealthDataType.WEIGHT: (start, end) {
                if (end.difference(start).inDays <= 8) {
                  return const <HealthDataPoint>[];
                }
                return <HealthDataPoint>[
                  HealthDataPoint(
                    uuid: 'w-old',
                    value: NumericHealthValue(numericValue: 80),
                    type: HealthDataType.WEIGHT,
                    unit: HealthDataUnit.KILOGRAM,
                    dateFrom: oldWeight,
                    dateTo: oldWeight,
                    sourcePlatform: HealthPlatformType.googleHealthConnect,
                    sourceDeviceId: 'dev-1',
                    sourceId: 'com.sec.android.app.shealth',
                    sourceName: 'Samsung Health',
                  ),
                  HealthDataPoint(
                    uuid: 'w-new',
                    value: NumericHealthValue(numericValue: 74.2),
                    type: HealthDataType.WEIGHT,
                    unit: HealthDataUnit.KILOGRAM,
                    dateFrom: newerWeight,
                    dateTo: newerWeight,
                    sourcePlatform: HealthPlatformType.googleHealthConnect,
                    sourceDeviceId: 'dev-1',
                    sourceId: 'com.sec.android.app.shealth',
                    sourceName: 'Samsung Health',
                  ),
                ];
              },
              HealthDataType.HEIGHT: (start, end) {
                if (end.difference(start).inDays <= 8) {
                  return const <HealthDataPoint>[];
                }
                return <HealthDataPoint>[
                  HealthDataPoint(
                    uuid: 'h-recent',
                    value: NumericHealthValue(numericValue: 1.78),
                    type: HealthDataType.HEIGHT,
                    unit: HealthDataUnit.METER,
                    dateFrom: recentHeight,
                    dateTo: recentHeight,
                    sourcePlatform: HealthPlatformType.googleHealthConnect,
                    sourceDeviceId: 'dev-1',
                    sourceId: 'com.sec.android.app.shealth',
                    sourceName: 'Samsung Health',
                  ),
                ];
              },
            },
      );

      final source = HealthConnectDataSource(health: fakeHealth);
      final records = await source.readRecords(
        startTime: now.subtract(const Duration(days: 7)),
        endTime: now,
        metrics: const <HealthMetricType>{
          HealthMetricType.weight,
          HealthMetricType.height,
        },
      );

      expect(records, hasLength(2));
      final weight = records.firstWhere(
        (r) => r.metricType == HealthMetricType.weight,
      );
      final height = records.firstWhere(
        (r) => r.metricType == HealthMetricType.height,
      );
      expect(weight.value, 74.2);
      expect(height.value, 1.78);
    },
  );

  test('HealthConnectDataSource falls back to 30d window when history permission throws', () async {
    final now = DateTime.utc(2026, 12, 18, 12, 0);
    final recentWeight = DateTime.utc(2026, 12, 1, 8, 0);

    final fakeHealth = _FakeHealth(
      throwOnFullHistory: true,
      responses:
          <HealthDataType, List<HealthDataPoint> Function(DateTime, DateTime)>{
            HealthDataType.WEIGHT: (start, end) {
              if (end.difference(start).inDays <= 8) {
                return const <HealthDataPoint>[];
              }
              return <HealthDataPoint>[
                HealthDataPoint(
                  uuid: 'w-30d',
                  value: NumericHealthValue(numericValue: 73.5),
                  type: HealthDataType.WEIGHT,
                  unit: HealthDataUnit.KILOGRAM,
                  dateFrom: recentWeight,
                  dateTo: recentWeight,
                  sourcePlatform: HealthPlatformType.googleHealthConnect,
                  sourceDeviceId: 'dev-1',
                  sourceId: 'com.sec.android.app.shealth',
                  sourceName: 'Samsung Health',
                ),
              ];
            },
          },
    );

    final source = HealthConnectDataSource(health: fakeHealth);
    final records = await source.readRecords(
      startTime: now.subtract(const Duration(days: 7)),
      endTime: now,
      metrics: const <HealthMetricType>{HealthMetricType.weight},
    );

    expect(records, hasLength(1));
    expect(records.first.value, 73.5);
  });
}
