import 'dart:convert';

import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';

class HealthChartMetricRegistry {
  const HealthChartMetricRegistry();

  static final RegExp _hexColorPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

  static const List<ChartMetricDefinition>
  _definitions = <ChartMetricDefinition>[
    ChartMetricDefinition(
      key: 'steps',
      name: 'Passos',
      description:
          'Total de passos registrados pela pulseira ou Health Connect.',
      unit: 'passos',
      colorRole: ChartSemanticColorRole.activity,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.steps},
      defaultGoalValue: 10000,
    ),
    ChartMetricDefinition(
      key: 'heart_rate',
      name: 'Frequência Cardíaca',
      description: 'Evolução dos batimentos cardíacos (bpm) ao longo do tempo.',
      unit: 'bpm',
      colorRole: ChartSemanticColorRole.heartRate,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.area,
        ChartVisualType.line,
        ChartVisualType.bar,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.area,
      defaultAggregation: ChartAggregation.avg,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.heartRate},
    ),
    ChartMetricDefinition(
      key: 'hr_zones',
      name: 'Zonas de Frequência Cardíaca',
      description: 'Distribuição das leituras de bpm entre Repouso, Leve, Queima, Cardio e Pico.',
      unit: 'leituras',
      colorRole: ChartSemanticColorRole.heartRate,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.donut,
        ChartVisualType.pie,
        ChartVisualType.bar,
      ],
      defaultChartType: ChartVisualType.donut,
      defaultAggregation: ChartAggregation.count,
      defaultGranularity: ChartGranularity.category,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.heartRate},
      isCategorical: true,
    ),
    ChartMetricDefinition(
      key: 'sleep_stage',
      name: 'Duração do Sono',
      description: 'Total de minutos dormidos agrupados por período.',
      unit: 'min',
      colorRole: ChartSemanticColorRole.sleep,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.area,
        ChartVisualType.line,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.sleepStage},
      defaultGoalValue: 480,
    ),
    ChartMetricDefinition(
      key: 'sleep_stages',
      name: 'Fases do Sono',
      description:
          'Proporção de tempo entre sono Profundo, REM, Leve e Acordado.',
      unit: 'min',
      colorRole: ChartSemanticColorRole.sleep,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.donut,
        ChartVisualType.pie,
        ChartVisualType.bar,
      ],
      defaultChartType: ChartVisualType.donut,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.category,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.sleepStage},
      isCategorical: true,
    ),
    ChartMetricDefinition(
      key: 'stress',
      name: 'Estresse',
      description: 'Pontuação de estresse medida pela pulseira (0 a 100).',
      unit: 'score',
      colorRole: ChartSemanticColorRole.stress,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.bar,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.avg,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.stress},
      defaultGoalValue: 100,
    ),
    ChartMetricDefinition(
      key: 'stress_zones',
      name: 'Faixas de Estresse',
      description: 'Distribuição das medições de estresse em Calmo, Moderado, Elevado e Alto.',
      unit: 'leituras',
      colorRole: ChartSemanticColorRole.stress,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.donut,
        ChartVisualType.pie,
        ChartVisualType.bar,
      ],
      defaultChartType: ChartVisualType.donut,
      defaultAggregation: ChartAggregation.count,
      defaultGranularity: ChartGranularity.category,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.stress},
      isCategorical: true,
    ),
    ChartMetricDefinition(
      key: 'oxygen_saturation',
      name: 'Saturação SpO2',
      description: 'Oxigenação sanguínea percentual registrada no período.',
      unit: '%',
      colorRole: ChartSemanticColorRole.oxygen,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.bar,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.avg,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{
        HealthMetricType.oxygenSaturation,
      },
      defaultGoalValue: 100,
    ),
    ChartMetricDefinition(
      key: 'calories',
      name: 'Calorias',
      description: 'Gasto energético estimado em quilocalorias (kcal).',
      unit: 'kcal',
      colorRole: ChartSemanticColorRole.stress,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.area,
        ChartVisualType.line,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.calories},
      defaultGoalValue: 2200,
    ),
    ChartMetricDefinition(
      key: 'exercise',
      name: 'Tempo de Exercício',
      description: 'Minutos acumulados em treinos e atividades físicas.',
      unit: 'min',
      colorRole: ChartSemanticColorRole.activity,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.area,
        ChartVisualType.line,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.exercise},
      defaultGoalValue: 45,
    ),
    ChartMetricDefinition(
      key: 'exercise_types',
      name: 'Modalidades de Treino',
      description: 'Tempo total acumulado agrupado por tipo de exercício.',
      unit: 'min',
      colorRole: ChartSemanticColorRole.activity,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.donut,
        ChartVisualType.pie,
        ChartVisualType.bar,
      ],
      defaultChartType: ChartVisualType.donut,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.category,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.exercise},
      isCategorical: true,
    ),
    ChartMetricDefinition(
      key: 'distance',
      name: 'Distância',
      description: 'Distância percorrida acumulada em metros.',
      unit: 'm',
      colorRole: ChartSemanticColorRole.oxygen,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.area,
        ChartVisualType.line,
        ChartVisualType.radialGauge,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.distance},
      defaultGoalValue: 6000,
    ),
    ChartMetricDefinition(
      key: 'weight',
      name: 'Peso Corporal',
      description: 'Evolução do peso corporal registrado em quilogramas.',
      unit: 'kg',
      colorRole: ChartSemanticColorRole.accent,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.bar,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.latest,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.weight},
    ),
    ChartMetricDefinition(
      key: 'bmi',
      name: 'IMC Calculado',
      description: 'Índice de Massa Corporal calculado com o peso e a última altura registrada.',
      unit: 'kg/m²',
      colorRole: ChartSemanticColorRole.accent,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.bar,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.latest,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{
        HealthMetricType.weight,
        HealthMetricType.height,
      },
    ),
    ChartMetricDefinition(
      key: 'body_fat',
      name: 'Gordura Corporal',
      description: 'Percentual de gordura corporal registrado no período.',
      unit: '%',
      colorRole: ChartSemanticColorRole.stress,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.area,
        ChartVisualType.bar,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.latest,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.bodyFat},
    ),
    ChartMetricDefinition(
      key: 'blood_pressure',
      name: 'Pressão Arterial',
      description: 'Comparativo entre pressão sistólica e diastólica (mmHg).',
      unit: 'mmHg',
      colorRole: ChartSemanticColorRole.heartRate,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.line,
        ChartVisualType.bar,
        ChartVisualType.area,
        ChartVisualType.kpi,
      ],
      defaultChartType: ChartVisualType.line,
      defaultAggregation: ChartAggregation.avg,
      defaultGranularity: ChartGranularity.daily,
      requiredHealthMetrics: <HealthMetricType>{
        HealthMetricType.bloodPressureSystolic,
        HealthMetricType.bloodPressureDiastolic,
      },
    ),
    ChartMetricDefinition(
      key: 'weekday_activity',
      name: 'Passos por Dia da Semana',
      description: 'Distribuição de passos agrupados de segunda a domingo.',
      unit: 'passos',
      colorRole: ChartSemanticColorRole.activity,
      supportedChartTypes: <ChartVisualType>[
        ChartVisualType.bar,
        ChartVisualType.donut,
        ChartVisualType.pie,
      ],
      defaultChartType: ChartVisualType.bar,
      defaultAggregation: ChartAggregation.sum,
      defaultGranularity: ChartGranularity.category,
      requiredHealthMetrics: <HealthMetricType>{HealthMetricType.steps},
      isCategorical: true,
    ),
  ];

  static final Map<String, ChartMetricDefinition> _byKey =
      <String, ChartMetricDefinition>{
        for (final definition in _definitions) definition.key: definition,
      };

  List<ChartMetricDefinition> get all => _definitions;

  List<String> get allKeys =>
      _definitions.map((definition) => definition.key).toList(growable: false);

  ChartMetricDefinition? findByKey(String? key) {
    if (key == null) {
      return null;
    }
    return _byKey[key.trim().toLowerCase()];
  }

  Set<HealthMetricType> requiredHealthMetricsFor(ChartWidgetSpec spec) {
    final result = <HealthMetricType>{};
    final primary = findByKey(spec.metricKey);
    if (primary != null) {
      result.addAll(primary.requiredHealthMetrics);
    }
    final secondary = findByKey(spec.secondaryMetricKey);
    if (secondary != null) {
      result.addAll(secondary.requiredHealthMetrics);
    }
    return result;
  }

  ChartWidgetSpec validateAndNormalize(ChartWidgetSpec spec) {
    final trimmedTitle = spec.title.trim();
    if (trimmedTitle.isEmpty) {
      throw const ChartSpecValidationException(
        'O título do gráfico não pode ficar vazio.',
      );
    }

    final metricKey = spec.metricKey.trim().toLowerCase();
    final definition = findByKey(metricKey);
    if (definition == null) {
      throw ChartSpecValidationException(
        'Métrica "$metricKey" não existe no catálogo permitido.',
      );
    }

    final normalizedChartType =
        definition.supportedChartTypes.contains(spec.chartType)
        ? spec.chartType
        : definition.defaultChartType;

    final normalizedGranularity = _normalizeGranularity(
      definition: definition,
      requested: spec.granularity,
    );

    final normalizedSecondary = _normalizeSecondaryMetric(
      primaryDefinition: definition,
      secondaryKey: spec.secondaryMetricKey,
      chartType: normalizedChartType,
    );

    final normalizedColor = _normalizeHexColor(spec.colorHex);
    final normalizedGoal = _normalizeGoal(
      definition: definition,
      chartType: normalizedChartType,
      requestedGoal: spec.goalValue,
    );

    return spec.copyWith(
      title: trimmedTitle,
      metricKey: definition.key,
      chartType: normalizedChartType,
      granularity: normalizedGranularity,
      secondaryMetricKey: normalizedSecondary,
      clearSecondaryMetric: normalizedSecondary == null,
      colorHex: normalizedColor,
      clearColorHex: normalizedColor == null,
      goalValue: normalizedGoal,
      clearGoalValue: normalizedGoal == null,
    );
  }

  ChartGranularity _normalizeGranularity({
    required ChartMetricDefinition definition,
    required ChartGranularity requested,
  }) {
    if (definition.isCategorical) {
      return ChartGranularity.category;
    }
    if (requested == ChartGranularity.category) {
      return ChartGranularity.auto;
    }
    return requested;
  }

  String? _normalizeSecondaryMetric({
    required ChartMetricDefinition primaryDefinition,
    required String? secondaryKey,
    required ChartVisualType chartType,
  }) {
    if (secondaryKey == null ||
        primaryDefinition.isCategorical ||
        primaryDefinition.key == 'blood_pressure') {
      return null;
    }
    final isCartesian =
        chartType == ChartVisualType.bar ||
        chartType == ChartVisualType.line ||
        chartType == ChartVisualType.area;
    if (!isCartesian) {
      return null;
    }
    final secondary = findByKey(secondaryKey);
    if (secondary == null ||
        secondary.isCategorical ||
        secondary.key == primaryDefinition.key ||
        secondary.key == 'blood_pressure') {
      return null;
    }
    return secondary.key;
  }

  String? _normalizeHexColor(String? rawHex) {
    if (rawHex == null) {
      return null;
    }
    final trimmed = rawHex.trim();
    if (!_hexColorPattern.hasMatch(trimmed)) {
      return null;
    }
    return trimmed.toUpperCase();
  }

  double? _normalizeGoal({
    required ChartMetricDefinition definition,
    required ChartVisualType chartType,
    required double? requestedGoal,
  }) {
    if (requestedGoal != null && requestedGoal.isFinite && requestedGoal > 0) {
      return requestedGoal;
    }
    if (chartType == ChartVisualType.radialGauge) {
      return definition.defaultGoalValue ?? 100;
    }
    return null;
  }

  Map<String, int> countAvailableRecordsByMetric(List<HealthRecord> records) {
    final countsByType = <HealthMetricType, int>{};
    for (final record in records) {
      if (!record.value.isFinite) {
        continue;
      }
      countsByType[record.metricType] =
          (countsByType[record.metricType] ?? 0) + 1;
    }

    final result = <String, int>{};
    for (final definition in _definitions) {
      var total = 0;
      for (final type in definition.requiredHealthMetrics) {
        total += countsByType[type] ?? 0;
      }
      result[definition.key] = total;
    }
    return result;
  }

  String exportCatalogPromptJson() {
    return jsonEncode(
      _definitions.map((definition) => definition.toCatalogJson()).toList(),
    );
  }
}
