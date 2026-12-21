import 'package:health_samsung_scan/domain/entities/chart_spec.dart';

abstract interface class AiChartSettingsStore {
  Future<AiChartSettings> load();

  Future<void> save(AiChartSettings settings);

  Future<void> clearApiKey();
}
