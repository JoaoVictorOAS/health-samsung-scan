import 'package:flutter/foundation.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';

enum ChartVisualType {
  bar(key: 'bar', label: 'Barras'),
  line(key: 'line', label: 'Linha'),
  area(key: 'area', label: 'Área'),
  donut(key: 'donut', label: 'Rosca'),
  pie(key: 'pie', label: 'Pizza'),
  radialGauge(key: 'radial_gauge', label: 'Termômetro'),
  kpi(key: 'kpi', label: 'Indicador KPI');

  const ChartVisualType({required this.key, required this.label});

  final String key;
  final String label;

  static ChartVisualType? fromKey(String? key) {
    if (key == null) {
      return null;
    }
    final normalized = key.trim().toLowerCase();
    for (final value in ChartVisualType.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return null;
  }
}

enum ChartTimeRange {
  last24Hours(
    key: 'last_24h',
    label: 'Últimas 24h',
    duration: Duration(hours: 24),
  ),
  last7Days(
    key: 'last_7d',
    label: 'Últimos 7 dias',
    duration: Duration(days: 7),
  ),
  last14Days(
    key: 'last_14d',
    label: 'Últimos 14 dias',
    duration: Duration(days: 14),
  ),
  last30Days(
    key: 'last_30d',
    label: 'Últimos 30 dias',
    duration: Duration(days: 30),
  ),
  last90Days(
    key: 'last_90d',
    label: 'Últimos 90 dias',
    duration: Duration(days: 90),
  ),
  lastYear(
    key: 'last_365d',
    label: 'Último ano',
    duration: Duration(days: 365),
  ),
  allHistory(
    key: 'all_history',
    label: 'Histórico total',
    duration: Duration(days: 3650),
  );

  const ChartTimeRange({
    required this.key,
    required this.label,
    required this.duration,
  });

  final String key;
  final String label;
  final Duration duration;

  int get lookbackDays {
    final days = (duration.inHours / 24).ceil();
    return days < 1 ? 1 : days;
  }

  static ChartTimeRange? fromKey(String? key) {
    if (key == null) {
      return null;
    }
    final normalized = key.trim().toLowerCase();
    for (final value in ChartTimeRange.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return null;
  }
}

enum ChartAggregation {
  sum(key: 'sum', label: 'Soma'),
  avg(key: 'avg', label: 'Média'),
  min(key: 'min', label: 'Mínimo'),
  max(key: 'max', label: 'Máximo'),
  latest(key: 'latest', label: 'Último'),
  count(key: 'count', label: 'Contagem');

  const ChartAggregation({required this.key, required this.label});

  final String key;
  final String label;

  static ChartAggregation? fromKey(String? key) {
    if (key == null) {
      return null;
    }
    final normalized = key.trim().toLowerCase();
    for (final value in ChartAggregation.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return null;
  }
}

enum ChartGranularity {
  auto(key: 'auto', label: 'Automática'),
  hourly(key: 'hourly', label: 'Por hora'),
  daily(key: 'daily', label: 'Diária'),
  weekly(key: 'weekly', label: 'Semanal'),
  monthly(key: 'monthly', label: 'Mensal'),
  category(key: 'category', label: 'Por categoria');

  const ChartGranularity({required this.key, required this.label});

  final String key;
  final String label;

  static ChartGranularity? fromKey(String? key) {
    if (key == null) {
      return null;
    }
    final normalized = key.trim().toLowerCase();
    for (final value in ChartGranularity.values) {
      if (value.key == normalized) {
        return value;
      }
    }
    return null;
  }
}

enum ChartLayoutSpan {
  half(columns: 1, label: 'Compacto'),
  full(columns: 2, label: 'Largo');

  const ChartLayoutSpan({required this.columns, required this.label});

  final int columns;
  final String label;

  static ChartLayoutSpan fromColumns(Object? raw) {
    if (raw is int && raw >= 2) {
      return ChartLayoutSpan.full;
    }
    if (raw is num && raw >= 2) {
      return ChartLayoutSpan.full;
    }
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      if (normalized == '2' ||
          normalized == 'full' ||
          normalized == 'largo' ||
          normalized == 'wide') {
        return ChartLayoutSpan.full;
      }
    }
    return ChartLayoutSpan.half;
  }
}

enum ChartSemanticColorRole {
  activity,
  heartRate,
  sleep,
  oxygen,
  stress,
  accent,
}

@immutable
class ChartMetricDefinition {
  const ChartMetricDefinition({
    required this.key,
    required this.name,
    required this.description,
    required this.unit,
    required this.colorRole,
    required this.supportedChartTypes,
    required this.defaultChartType,
    required this.defaultAggregation,
    required this.defaultGranularity,
    required this.requiredHealthMetrics,
    this.defaultGoalValue,
    this.isCategorical = false,
  });

  final String key;
  final String name;
  final String description;
  final String unit;
  final ChartSemanticColorRole colorRole;
  final List<ChartVisualType> supportedChartTypes;
  final ChartVisualType defaultChartType;
  final ChartAggregation defaultAggregation;
  final ChartGranularity defaultGranularity;
  final Set<HealthMetricType> requiredHealthMetrics;
  final double? defaultGoalValue;
  final bool isCategorical;

  Map<String, Object?> toCatalogJson() {
    return <String, Object?>{
      'key': key,
      'name': name,
      'description': description,
      'unit': unit,
      'is_categorical': isCategorical,
      'supported_chart_types': supportedChartTypes.map((e) => e.key).toList(),
      'default_chart_type': defaultChartType.key,
      'default_aggregation': defaultAggregation.key,
      'default_granularity': defaultGranularity.key,
      if (defaultGoalValue != null) 'default_goal_value': defaultGoalValue,
    };
  }
}

@immutable
class ChartWidgetSpec {
  const ChartWidgetSpec({
    required this.id,
    required this.title,
    this.subtitle,
    required this.chartType,
    required this.metricKey,
    this.secondaryMetricKey,
    required this.timeRange,
    required this.aggregation,
    required this.granularity,
    this.span = ChartLayoutSpan.full,
    this.goalValue,
    this.colorHex,
    this.order = 0,
    this.createdByAi = false,
    this.aiPrompt,
    this.aiRationale,
  });

  final String id;
  final String title;
  final String? subtitle;
  final ChartVisualType chartType;
  final String metricKey;
  final String? secondaryMetricKey;
  final ChartTimeRange timeRange;
  final ChartAggregation aggregation;
  final ChartGranularity granularity;
  final ChartLayoutSpan span;
  final double? goalValue;
  final String? colorHex;
  final int order;
  final bool createdByAi;
  final String? aiPrompt;
  final String? aiRationale;

  ChartWidgetSpec copyWith({
    String? id,
    String? title,
    String? subtitle,
    bool clearSubtitle = false,
    ChartVisualType? chartType,
    String? metricKey,
    String? secondaryMetricKey,
    bool clearSecondaryMetric = false,
    ChartTimeRange? timeRange,
    ChartAggregation? aggregation,
    ChartGranularity? granularity,
    ChartLayoutSpan? span,
    double? goalValue,
    bool clearGoalValue = false,
    String? colorHex,
    bool clearColorHex = false,
    int? order,
    bool? createdByAi,
    String? aiPrompt,
    bool clearAiPrompt = false,
    String? aiRationale,
    bool clearAiRationale = false,
  }) {
    return ChartWidgetSpec(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: clearSubtitle ? null : (subtitle ?? this.subtitle),
      chartType: chartType ?? this.chartType,
      metricKey: metricKey ?? this.metricKey,
      secondaryMetricKey: clearSecondaryMetric
          ? null
          : (secondaryMetricKey ?? this.secondaryMetricKey),
      timeRange: timeRange ?? this.timeRange,
      aggregation: aggregation ?? this.aggregation,
      granularity: granularity ?? this.granularity,
      span: span ?? this.span,
      goalValue: clearGoalValue ? null : (goalValue ?? this.goalValue),
      colorHex: clearColorHex ? null : (colorHex ?? this.colorHex),
      order: order ?? this.order,
      createdByAi: createdByAi ?? this.createdByAi,
      aiPrompt: clearAiPrompt ? null : (aiPrompt ?? this.aiPrompt),
      aiRationale: clearAiRationale ? null : (aiRationale ?? this.aiRationale),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      if (subtitle != null && subtitle!.isNotEmpty) 'subtitle': subtitle,
      'chart_type': chartType.key,
      'metric_key': metricKey,
      if (secondaryMetricKey != null && secondaryMetricKey!.isNotEmpty)
        'secondary_metric_key': secondaryMetricKey,
      'time_range': timeRange.key,
      'aggregation': aggregation.key,
      'granularity': granularity.key,
      'span': span.columns,
      if (goalValue != null) 'goal_value': goalValue,
      if (colorHex != null && colorHex!.isNotEmpty) 'color_hex': colorHex,
      'order': order,
      'created_by_ai': createdByAi,
      if (aiPrompt != null && aiPrompt!.isNotEmpty) 'ai_prompt': aiPrompt,
      if (aiRationale != null && aiRationale!.isNotEmpty)
        'ai_rationale': aiRationale,
    };
  }

  static ChartWidgetSpec? fromJson(
    Map<String, Object?> json, {
    String? fallbackId,
    bool defaultCreatedByAi = false,
  }) {
    final metricRaw =
        _readString(json, 'metric_key') ?? _readString(json, 'metric');
    final titleRaw = _readString(json, 'title');
    if (metricRaw == null || metricRaw.isEmpty) {
      return null;
    }

    final idRaw = _readString(json, 'id');
    final resolvedId = (idRaw != null && idRaw.isNotEmpty)
        ? idRaw
        : (fallbackId ?? '');
    if (resolvedId.isEmpty) {
      return null;
    }

    final chartType =
        ChartVisualType.fromKey(
          _readString(json, 'chart_type') ?? _readString(json, 'type'),
        ) ??
        ChartVisualType.bar;
    final timeRange =
        ChartTimeRange.fromKey(
          _readString(json, 'time_range') ?? _readString(json, 'period'),
        ) ??
        ChartTimeRange.last7Days;
    final aggregation =
        ChartAggregation.fromKey(_readString(json, 'aggregation')) ??
        ChartAggregation.avg;
    final granularity =
        ChartGranularity.fromKey(_readString(json, 'granularity')) ??
        ChartGranularity.auto;
    final span = ChartLayoutSpan.fromColumns(json['span']);
    final goalRaw = json['goal_value'];
    final goalValue = goalRaw is num && goalRaw.isFinite && goalRaw > 0
        ? goalRaw.toDouble()
        : null;
    final orderRaw = json['order'];
    final order = orderRaw is num ? orderRaw.toInt() : 0;
    final createdByAiRaw = json['created_by_ai'];

    return ChartWidgetSpec(
      id: resolvedId,
      title: (titleRaw != null && titleRaw.isNotEmpty) ? titleRaw : metricRaw,
      subtitle: _readNonEmptyString(json['subtitle']),
      chartType: chartType,
      metricKey: metricRaw,
      secondaryMetricKey: _readNonEmptyString(json['secondary_metric_key']),
      timeRange: timeRange,
      aggregation: aggregation,
      granularity: granularity,
      span: span,
      goalValue: goalValue,
      colorHex: _readNonEmptyString(json['color_hex']),
      order: order,
      createdByAi: createdByAiRaw is bool ? createdByAiRaw : defaultCreatedByAi,
      aiPrompt: _readNonEmptyString(json['ai_prompt']),
      aiRationale:
          _readNonEmptyString(json['ai_rationale']) ??
          _readNonEmptyString(json['rationale']),
    );
  }

  static String? _readString(Map<String, Object?> json, String key) {
    return _readNonEmptyString(json[key]);
  }

  static String? _readNonEmptyString(Object? value) {
    if (value is! String) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ChartWidgetSpec &&
        other.id == id &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.chartType == chartType &&
        other.metricKey == metricKey &&
        other.secondaryMetricKey == secondaryMetricKey &&
        other.timeRange == timeRange &&
        other.aggregation == aggregation &&
        other.granularity == granularity &&
        other.span == span &&
        other.goalValue == goalValue &&
        other.colorHex == colorHex &&
        other.order == order &&
        other.createdByAi == createdByAi &&
        other.aiPrompt == aiPrompt &&
        other.aiRationale == aiRationale;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    subtitle,
    chartType,
    metricKey,
    secondaryMetricKey,
    timeRange,
    aggregation,
    granularity,
    span,
    goalValue,
    colorHex,
    order,
    createdByAi,
    aiPrompt,
    aiRationale,
  );
}

@immutable
class CustomDashboardTab {
  CustomDashboardTab({
    required this.id,
    required this.name,
    this.description,
    this.isDefault = false,
    this.order = 0,
    List<ChartWidgetSpec> widgets = const <ChartWidgetSpec>[],
  }) : widgets = List<ChartWidgetSpec>.unmodifiable(widgets);

  final String id;
  final String name;
  final String? description;
  final bool isDefault;
  final int order;
  final List<ChartWidgetSpec> widgets;

  CustomDashboardTab copyWith({
    String? id,
    String? name,
    String? description,
    bool clearDescription = false,
    bool? isDefault,
    int? order,
    List<ChartWidgetSpec>? widgets,
  }) {
    return CustomDashboardTab(
      id: id ?? this.id,
      name: name ?? this.name,
      description: clearDescription ? null : (description ?? this.description),
      isDefault: isDefault ?? this.isDefault,
      order: order ?? this.order,
      widgets: widgets ?? this.widgets,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      if (description != null && description!.isNotEmpty)
        'description': description,
      'is_default': isDefault,
      'order': order,
      'widgets': widgets.map((w) => w.toJson()).toList(),
    };
  }

  static CustomDashboardTab? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty) {
      return null;
    }

    final rawWidgets = json['widgets'];
    final parsedWidgets = <ChartWidgetSpec>[];
    if (rawWidgets is List<Object?>) {
      for (var i = 0; i < rawWidgets.length; i++) {
        final item = rawWidgets[i];
        if (item is Map<Object?, Object?>) {
          final normalizedMap = <String, Object?>{};
          for (final entry in item.entries) {
            if (entry.key is String) {
              normalizedMap[entry.key as String] = entry.value;
            }
          }
          final spec = ChartWidgetSpec.fromJson(
            normalizedMap,
            fallbackId: '${id.trim()}_w_$i',
          );
          if (spec != null) {
            parsedWidgets.add(spec);
          }
        }
      }
    }

    final description = json['description'];
    final isDefault = json['is_default'];
    final order = json['order'];

    return CustomDashboardTab(
      id: id.trim(),
      name: name.trim(),
      description: description is String && description.trim().isNotEmpty
          ? description.trim()
          : null,
      isDefault: isDefault is bool ? isDefault : false,
      order: order is num ? order.toInt() : 0,
      widgets: parsedWidgets,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CustomDashboardTab &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.isDefault == isDefault &&
        other.order == order &&
        listEquals(other.widgets, widgets);
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    isDefault,
    order,
    Object.hashAll(widgets),
  );
}

@immutable
class ChartSeriesPoint {
  const ChartSeriesPoint({
    required this.label,
    required this.value,
    this.timestampUtc,
    this.semanticStatusKey,
  });

  final String label;
  final double value;
  final DateTime? timestampUtc;
  final String? semanticStatusKey;
}

@immutable
class ChartSeries {
  ChartSeries({
    required this.name,
    required this.unit,
    required List<ChartSeriesPoint> points,
    required this.colorRole,
    this.explicitColorHex,
  }) : points = List<ChartSeriesPoint>.unmodifiable(points);

  final String name;
  final String unit;
  final List<ChartSeriesPoint> points;
  final ChartSemanticColorRole colorRole;
  final String? explicitColorHex;
}

@immutable
class ChartCategorySlice {
  const ChartCategorySlice({
    required this.label,
    required this.value,
    required this.percentage,
    this.semanticStatusKey,
  });

  final String label;
  final double value;
  final double percentage;
  final String? semanticStatusKey;
}

@immutable
class ResolvedChartData {
  ResolvedChartData({
    required this.spec,
    required this.primarySeries,
    this.secondarySeries,
    List<ChartCategorySlice> categories = const <ChartCategorySlice>[],
    this.headlineValue,
    required this.formattedHeadline,
    required this.unit,
    this.minValue,
    this.avgValue,
    this.maxValue,
    this.deltaPercent,
    this.goalValue,
    this.goalProgress,
    this.sampleCount = 0,
    this.emptyReason,
  }) : categories = List<ChartCategorySlice>.unmodifiable(categories);

  final ChartWidgetSpec spec;
  final ChartSeries primarySeries;
  final ChartSeries? secondarySeries;
  final List<ChartCategorySlice> categories;
  final double? headlineValue;
  final String formattedHeadline;
  final String unit;
  final double? minValue;
  final double? avgValue;
  final double? maxValue;
  final double? deltaPercent;
  final double? goalValue;
  final double? goalProgress;
  final int sampleCount;
  final String? emptyReason;

  bool get isEmpty =>
      sampleCount == 0 ||
      (primarySeries.points.isEmpty &&
          categories.isEmpty &&
          headlineValue == null);
}

@immutable
class AiChartSettings {
  const AiChartSettings({this.apiKey = '', this.preferredModel = defaultModel});

  static const String defaultModel = 'gemini-3.8-flash';
  static const List<String> supportedModels = <String>[
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
  ];

  final String apiKey;
  final String preferredModel;

  bool get isConfigured => apiKey.trim().isNotEmpty;

  AiChartSettings copyWith({String? apiKey, String? preferredModel}) {
    return AiChartSettings(
      apiKey: apiKey ?? this.apiKey,
      preferredModel: preferredModel ?? this.preferredModel,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'api_key': apiKey.trim(),
      'preferred_model': preferredModel,
    };
  }

  static AiChartSettings fromJson(
    Map<String, Object?> json, {
    String fallbackApiKey = '',
  }) {
    final rawKey = json['api_key'];
    final storedKey = rawKey is String ? rawKey.trim() : '';
    final resolvedKey = storedKey.isNotEmpty
        ? storedKey
        : fallbackApiKey.trim();
    final rawModel = json['preferred_model'];
    final resolvedModel =
        rawModel is String && supportedModels.contains(rawModel.trim())
        ? rawModel.trim()
        : defaultModel;

    return AiChartSettings(apiKey: resolvedKey, preferredModel: resolvedModel);
  }
}

@immutable
class AiChartGenerationResult {
  AiChartGenerationResult({
    required List<ChartWidgetSpec> widgets,
    this.suggestedDashboardName,
    required this.assistantSummary,
    required this.modelUsed,
    required this.rawJson,
  }) : widgets = List<ChartWidgetSpec>.unmodifiable(widgets);

  final List<ChartWidgetSpec> widgets;
  final String? suggestedDashboardName;
  final String assistantSummary;
  final String modelUsed;
  final String rawJson;
}
