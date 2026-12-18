import 'package:health/health.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/health_data_source.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_mapper.dart';

class HealthConnectDataSource implements HealthDataSource {
  HealthConnectDataSource({
    required this._health,
    this._mapper = const HealthConnectMapper(),
  });

  final Health _health;
  final HealthConnectMapper _mapper;
  bool _configured = false;

  @override
  HealthDataSourceType get sourceType => HealthDataSourceType.healthConnect;

  Future<void> _ensureConfigured() async {
    if (_configured) {
      return;
    }
    await _health.configure();
    _configured = true;
  }

  @override
  Future<List<HealthRecord>> readRecords({
    required DateTime startTime,
    required DateTime endTime,
    required Set<HealthMetricType> metrics,
  }) async {
    final types = _mapper.mapToHealthTypes(metrics);
    if (types.isEmpty) {
      return const <HealthRecord>[];
    }

    try {
      await _ensureConfigured();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        throw const HealthSourceException(
          'Health Connect indisponível neste dispositivo.',
        );
      }

      final collected = <HealthDataPoint>[];
      var authorizedTypeCount = 0;
      var failedTypeCount = 0;
      Object? lastError;
      final localStartTime = startTime.toLocal();
      final bufferedEndTime = endTime.add(const Duration(minutes: 1)).toLocal();

      for (final type in types) {
        final granted =
            await _health.hasPermissions(
              <HealthDataType>[type],
              permissions: const <HealthDataAccess>[HealthDataAccess.READ],
            ) ??
            false;
        if (!granted) {
          continue;
        }
        authorizedTypeCount++;
        try {
          final points = await _health.getHealthDataFromTypes(
            types: <HealthDataType>[type],
            startTime: localStartTime,
            endTime: bufferedEndTime,
          );
          collected.addAll(points);
        } catch (error) {
          failedTypeCount++;
          lastError = error;
        }
      }

      if (authorizedTypeCount > 0 && failedTypeCount == authorizedTypeCount) {
        throw HealthSourceException(
          'Falha ao ler dados sincronizados no Health Connect.',
          cause: lastError,
        );
      }

      return _mapper.mapPoints(collected);
    } on AppException {
      rethrow;
    } catch (error) {
      throw HealthSourceException(
        'Falha ao ler dados sincronizados no Health Connect.',
        cause: error,
      );
    }
  }
}
