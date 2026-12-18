import 'package:health/health.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/infrastructure/health_connect/health_connect_mapper.dart';

class HealthConnectPermissionGateway implements HealthPermissionGateway {
  HealthConnectPermissionGateway({
    required this._health,
    this._mapper = const HealthConnectMapper(),
  });

  final Health _health;
  final HealthConnectMapper _mapper;
  bool _configured = false;

  Future<void> _ensureConfigured() async {
    if (_configured) {
      return;
    }
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthConnectAvailability> checkAvailability() async {
    try {
      await _ensureConfigured();
      final status = await _health.getHealthConnectSdkStatus();
      return switch (status) {
        HealthConnectSdkStatus.sdkAvailable =>
          HealthConnectAvailability.available,
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired =>
          HealthConnectAvailability.updateRequired,
        HealthConnectSdkStatus.sdkUnavailable ||
        null => HealthConnectAvailability.unavailable,
      };
    } catch (_) {
      return HealthConnectAvailability.unavailable;
    }
  }

  @override
  Future<Set<HealthMetricType>> getGrantedReadMetrics(
    Set<HealthMetricType> metrics,
  ) async {
    if (metrics.isEmpty) {
      return const <HealthMetricType>{};
    }
    try {
      await _ensureConfigured();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        return const <HealthMetricType>{};
      }
      final granted = <HealthMetricType>{};
      for (final metric in metrics) {
        final types = _mapper.mapToHealthTypes(<HealthMetricType>{metric});
        var metricGranted = false;
        for (final type in types) {
          final hasTypePermission =
              await _health.hasPermissions(
                <HealthDataType>[type],
                permissions: const <HealthDataAccess>[HealthDataAccess.READ],
              ) ??
              false;
          if (hasTypePermission) {
            metricGranted = true;
            break;
          }
        }
        if (metricGranted) {
          granted.add(metric);
        }
      }
      return granted;
    } catch (_) {
      return const <HealthMetricType>{};
    }
  }

  @override
  Future<bool> hasReadPermissions(Set<HealthMetricType> metrics) async {
    final granted = await getGrantedReadMetrics(metrics);
    return granted.isNotEmpty;
  }

  @override
  Future<bool> requestReadPermissions(Set<HealthMetricType> metrics) async {
    final types = _mapper.mapToHealthTypes(metrics);
    if (types.isEmpty) {
      return false;
    }
    try {
      await _ensureConfigured();
      final permissions = List<HealthDataAccess>.filled(
        types.length,
        HealthDataAccess.READ,
      );
      return await _health.requestAuthorization(
        types,
        permissions: permissions,
      );
    } catch (error) {
      throw HealthSourceException(
        'Não foi possível solicitar permissões no Health Connect.',
        cause: error,
      );
    }
  }

  @override
  Future<bool> requestBackgroundAndHistoryPermissions() async {
    try {
      await _ensureConfigured();
      var allGranted = true;
      if (await _health.isHealthDataHistoryAvailable()) {
        final historyGranted = await _health
            .requestHealthDataHistoryAuthorization();
        allGranted = allGranted && historyGranted;
      }
      if (await _health.isHealthDataInBackgroundAvailable()) {
        final bgGranted = await _health
            .requestHealthDataInBackgroundAuthorization();
        allGranted = allGranted && bgGranted;
      }
      return allGranted;
    } catch (error) {
      throw HealthSourceException(
        'Não foi possível habilitar leitura histórica/segundo plano no Health Connect.',
        cause: error,
      );
    }
  }

  @override
  Future<void> openInstallHealthConnect() async {
    try {
      await _ensureConfigured();
      await _health.installHealthConnect();
    } catch (error) {
      throw HealthSourceException(
        'Não foi possível abrir a instalação do Health Connect.',
        cause: error,
      );
    }
  }
}
