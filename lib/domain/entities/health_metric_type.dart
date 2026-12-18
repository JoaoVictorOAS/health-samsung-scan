enum HealthMetricType {
  steps(key: 'steps', displayLabel: 'Passos', defaultUnit: 'count'),
  heartRate(
    key: 'heart_rate',
    displayLabel: 'Frequência Cardíaca',
    defaultUnit: 'bpm',
  ),
  sleepStage(key: 'sleep_stage', displayLabel: 'Sono', defaultUnit: 'min'),
  exercise(key: 'exercise', displayLabel: 'Exercícios', defaultUnit: 'min'),
  oxygenSaturation(
    key: 'oxygen_saturation',
    displayLabel: 'SpO2',
    defaultUnit: '%',
  ),
  weight(key: 'weight', displayLabel: 'Peso', defaultUnit: 'kg'),
  height(key: 'height', displayLabel: 'Altura', defaultUnit: 'm'),
  bodyFat(key: 'body_fat', displayLabel: 'Gordura Corporal', defaultUnit: '%'),
  calories(key: 'calories', displayLabel: 'Calorias', defaultUnit: 'kcal'),
  bloodPressureSystolic(
    key: 'blood_pressure_systolic',
    displayLabel: 'PA Sistólica',
    defaultUnit: 'mmHg',
  ),
  bloodPressureDiastolic(
    key: 'blood_pressure_diastolic',
    displayLabel: 'PA Diastólica',
    defaultUnit: 'mmHg',
  ),
  stress(key: 'stress', displayLabel: 'Estresse', defaultUnit: 'score'),
  distance(key: 'distance', displayLabel: 'Distância', defaultUnit: 'm');

  const HealthMetricType({
    required this.key,
    required this.displayLabel,
    required this.defaultUnit,
  });

  final String key;
  final String displayLabel;
  final String defaultUnit;

  static HealthMetricType? fromKey(String key) {
    for (final value in HealthMetricType.values) {
      if (value.key == key) {
        return value;
      }
    }
    return null;
  }
}

enum HealthDataSourceType {
  healthConnect(key: 'health_connect', displayLabel: 'Health Connect'),
  samsungExport(
    key: 'samsung_export',
    displayLabel: 'Exportação Samsung Health',
  );

  const HealthDataSourceType({required this.key, required this.displayLabel});

  final String key;
  final String displayLabel;

  static HealthDataSourceType? fromKey(String key) {
    for (final value in HealthDataSourceType.values) {
      if (value.key == key) {
        return value;
      }
    }
    return null;
  }
}
