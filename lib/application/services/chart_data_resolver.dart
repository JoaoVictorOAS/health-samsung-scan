import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';

class ChartDataResolver {
  const ChartDataResolver({this._registry = const HealthChartMetricRegistry()});

  final HealthChartMetricRegistry _registry;

  static const List<String> _monthNames = <String>[
    'Jan',
    'Fev',
    'Mar',
    'Abr',
    'Mai',
    'Jun',
    'Jul',
    'Ago',
    'Set',
    'Out',
    'Nov',
    'Dez',
  ];

  static const List<String> _weekdayNames = <String>[
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
    'Dom',
  ];

  ResolvedChartData resolve({
    required ChartWidgetSpec spec,
    required List<HealthRecord> records,
    DateTime? nowUtc,
  }) {
    final normalizedSpec = _registry.validateAndNormalize(spec);
    final definition = _registry.findByKey(normalizedSpec.metricKey)!;
    final referenceNow = (nowUtc ?? DateTime.now()).toUtc();
    final startWindow = referenceNow.subtract(
      normalizedSpec.timeRange.duration,
    );

    final windowRecords = records
        .where(
          (r) =>
              r.value.isFinite &&
              !r.endTime.isBefore(startWindow) &&
              !r.startTime.isAfter(referenceNow),
        )
        .toList();

    if (definition.isCategorical) {
      return _resolveCategorical(
        spec: normalizedSpec,
        definition: definition,
        windowRecords: windowRecords,
      );
    }

    if (definition.key == 'blood_pressure') {
      return _resolveBloodPressure(
        spec: normalizedSpec,
        definition: definition,
        windowRecords: windowRecords,
      );
    }

    if (definition.key == 'bmi') {
      return _resolveBmi(
        spec: normalizedSpec,
        definition: definition,
        windowRecords: windowRecords,
        allRecords: records,
      );
    }

    return _resolveStandardTimeSeries(
      spec: normalizedSpec,
      definition: definition,
      windowRecords: windowRecords,
    );
  }

  ResolvedChartData _resolveCategorical({
    required ChartWidgetSpec spec,
    required ChartMetricDefinition definition,
    required List<HealthRecord> windowRecords,
  }) {
    final List<ChartCategorySlice> slices;
    final int sampleCount;
    switch (definition.key) {
      case 'hr_zones':
        final filtered = _recordsOfType(
          windowRecords,
          HealthMetricType.heartRate,
        );
        sampleCount = filtered.length;
        slices = _buildHeartRateZones(filtered);
      case 'stress_zones':
        final filtered = _recordsOfType(windowRecords, HealthMetricType.stress);
        sampleCount = filtered.length;
        slices = _buildStressZones(filtered);
      case 'sleep_stages':
        final filtered = _recordsOfType(
          windowRecords,
          HealthMetricType.sleepStage,
        );
        sampleCount = filtered.length;
        slices = _buildSleepStages(filtered);
      case 'exercise_types':
        final filtered = _recordsOfType(
          windowRecords,
          HealthMetricType.exercise,
        );
        sampleCount = filtered.length;
        slices = _buildExerciseTypes(filtered);
      case 'weekday_activity':
        final filtered = _recordsOfType(windowRecords, HealthMetricType.steps);
        sampleCount = filtered.length;
        slices = _buildWeekdayActivity(filtered);
      default:
        sampleCount = 0;
        slices = const <ChartCategorySlice>[];
    }

    final points = slices
        .map(
          (slice) => ChartSeriesPoint(
            label: slice.label,
            value: slice.value,
            semanticStatusKey: slice.semanticStatusKey,
          ),
        )
        .toList();

    final primarySeries = ChartSeries(
      name: definition.name,
      unit: definition.unit,
      points: points,
      colorRole: definition.colorRole,
      explicitColorHex: spec.colorHex,
    );

    if (sampleCount == 0 || slices.isEmpty) {
      return _emptyResult(
        spec: spec,
        definition: definition,
        reason: _emptyMessage(definition.name, spec.timeRange),
      );
    }

    final values = slices.map((s) => s.value).toList();
    final total = values.fold<double>(0, (acc, item) => acc + item);
    return ResolvedChartData(
      spec: spec,
      primarySeries: primarySeries,
      categories: slices,
      headlineValue: total,
      formattedHeadline: formatMetricValue(total, definition.unit),
      unit: definition.unit,
      minValue: _minOf(values),
      avgValue: total / values.length,
      maxValue: _maxOf(values),
      sampleCount: sampleCount,
    );
  }

  ResolvedChartData _resolveBloodPressure({
    required ChartWidgetSpec spec,
    required ChartMetricDefinition definition,
    required List<HealthRecord> windowRecords,
  }) {
    final sysRecords = _recordsOfType(
      windowRecords,
      HealthMetricType.bloodPressureSystolic,
    );
    final diaRecords = _recordsOfType(
      windowRecords,
      HealthMetricType.bloodPressureDiastolic,
    );
    final sampleCount = sysRecords.length + diaRecords.length;
    if (sampleCount == 0) {
      return _emptyResult(
        spec: spec,
        definition: definition,
        reason: _emptyMessage(definition.name, spec.timeRange),
      );
    }

    final granularity = _effectiveGranularity(spec);
    final sysBuckets = _aggregateToBuckets(
      sysRecords,
      granularity: granularity,
      aggregation: spec.aggregation,
    );
    final diaBuckets = _aggregateToBuckets(
      diaRecords,
      granularity: granularity,
      aggregation: spec.aggregation,
    );

    final aligned = _alignTwoBucketMaps(sysBuckets, diaBuckets);
    final sysSeries = ChartSeries(
      name: 'Sistólica',
      unit: definition.unit,
      points: aligned.$1,
      colorRole: ChartSemanticColorRole.heartRate,
      explicitColorHex: spec.colorHex,
    );
    final diaSeries = ChartSeries(
      name: 'Diastólica',
      unit: definition.unit,
      points: aligned.$2,
      colorRole: ChartSemanticColorRole.oxygen,
    );

    final sysValues = aligned.$1
        .map((p) => p.value)
        .where((v) => v > 0)
        .toList();
    final diaValues = aligned.$2
        .map((p) => p.value)
        .where((v) => v > 0)
        .toList();
    final headlineSys = sysValues.isNotEmpty
        ? _computeHeadline(spec.aggregation, sysValues)
        : null;
    final headlineDia = diaValues.isNotEmpty
        ? _computeHeadline(spec.aggregation, diaValues)
        : null;

    final formattedHeadline = headlineSys != null && headlineDia != null
        ? '${headlineSys.round()}/${headlineDia.round()}'
        : headlineSys != null
        ? headlineSys.round().toString()
        : '--';

    return ResolvedChartData(
      spec: spec,
      primarySeries: sysSeries,
      secondarySeries: aligned.$2.any((p) => p.value > 0) ? diaSeries : null,
      headlineValue: headlineSys,
      formattedHeadline: formattedHeadline,
      unit: definition.unit,
      minValue: sysValues.isEmpty ? null : _minOf(sysValues),
      avgValue: sysValues.isEmpty ? null : _avgOf(sysValues),
      maxValue: sysValues.isEmpty ? null : _maxOf(sysValues),
      deltaPercent: _computeDeltaPercent(sysValues),
      sampleCount: sampleCount,
    );
  }

  ResolvedChartData _resolveBmi({
    required ChartWidgetSpec spec,
    required ChartMetricDefinition definition,
    required List<HealthRecord> windowRecords,
    required List<HealthRecord> allRecords,
  }) {
    final weightRecords = _recordsOfType(
      windowRecords,
      HealthMetricType.weight,
    ).where((r) => r.value > 0).toList();
    final heightCandidates = _recordsOfType(
      allRecords,
      HealthMetricType.height,
    ).where((r) => r.value > 0).toList();

    if (weightRecords.isEmpty || heightCandidates.isEmpty) {
      return _emptyResult(
        spec: spec,
        definition: definition,
        reason: weightRecords.isEmpty ? _emptyMessage('Peso', spec.timeRange) : 'Registre ou autorize Altura no Health Connect para calcular o IMC.',
      );
    }

    heightCandidates.sort((a, b) => b.endTime.compareTo(a.endTime));
    final rawHeight = heightCandidates.first.value;
    final heightMeters = rawHeight > 3.0 ? rawHeight / 100.0 : rawHeight;
    if (heightMeters <= 0.4 || heightMeters > 3.0) {
      return _emptyResult(
        spec: spec,
        definition: definition,
        reason: 'Altura registrada inválida para o cálculo do IMC.',
      );
    }

    final bmiRecords = weightRecords
        .map(
          (w) => HealthRecord(
            id: 'bmi_${w.id}',
            metricType: HealthMetricType.weight,
            value: w.value / (heightMeters * heightMeters),
            unit: definition.unit,
            startTime: w.startTime,
            endTime: w.endTime,
            source: w.source,
            deviceName: w.deviceName,
          ),
        )
        .toList();

    final granularity = _effectiveGranularity(spec);
    final buckets = _aggregateToBuckets(
      bmiRecords,
      granularity: granularity,
      aggregation: spec.aggregation,
    );
    final points = _bucketsToSortedPoints(buckets);
    final values = points.map((p) => p.value).toList();
    final headline = _computeHeadline(spec.aggregation, values);

    return ResolvedChartData(
      spec: spec,
      primarySeries: ChartSeries(
        name: definition.name,
        unit: definition.unit,
        points: points,
        colorRole: definition.colorRole,
        explicitColorHex: spec.colorHex,
      ),
      headlineValue: headline,
      formattedHeadline: formatMetricValue(headline, definition.unit),
      unit: definition.unit,
      minValue: _minOf(values),
      avgValue: _avgOf(values),
      maxValue: _maxOf(values),
      deltaPercent: _computeDeltaPercent(values),
      sampleCount: bmiRecords.length,
    );
  }

  ResolvedChartData _resolveStandardTimeSeries({
    required ChartWidgetSpec spec,
    required ChartMetricDefinition definition,
    required List<HealthRecord> windowRecords,
  }) {
    final metricType = definition.requiredHealthMetrics.first;
    final primaryRecords = _recordsOfType(
      windowRecords,
      metricType,
    ).where((r) => r.value >= 0).toList();

    if (primaryRecords.isEmpty) {
      return _emptyResult(
        spec: spec,
        definition: definition,
        reason: _emptyMessage(definition.name, spec.timeRange),
      );
    }

    final granularity = _effectiveGranularity(spec);
    final primaryBuckets = _aggregateToBuckets(
      primaryRecords,
      granularity: granularity,
      aggregation: spec.aggregation,
    );

    ChartSeries? secondarySeries;
    List<ChartSeriesPoint> primaryPoints;
    final secondaryDef = _registry.findByKey(spec.secondaryMetricKey);

    if (secondaryDef != null && secondaryDef.requiredHealthMetrics.isNotEmpty) {
      final secondaryType = secondaryDef.requiredHealthMetrics.first;
      final secondaryRecords = _recordsOfType(
        windowRecords,
        secondaryType,
      ).where((r) => r.value >= 0).toList();
      if (secondaryRecords.isNotEmpty) {
        final secondaryBuckets = _aggregateToBuckets(
          secondaryRecords,
          granularity: granularity,
          aggregation: secondaryDef.defaultAggregation,
        );
        final aligned = _alignTwoBucketMaps(primaryBuckets, secondaryBuckets);
        primaryPoints = aligned.$1;
        secondarySeries = ChartSeries(
          name: secondaryDef.name,
          unit: secondaryDef.unit,
          points: aligned.$2,
          colorRole: secondaryDef.colorRole,
        );
      } else {
        primaryPoints = _bucketsToSortedPoints(primaryBuckets);
      }
    } else {
      primaryPoints = _bucketsToSortedPoints(primaryBuckets);
    }

    final rawValues = primaryPoints.map((p) => p.value).toList();
    final headline = _computeHeadline(spec.aggregation, rawValues);
    final goalValue = spec.goalValue;
    final goalProgress = goalValue != null && goalValue > 0
        ? (headline / goalValue).clamp(0.0, 10.0)
        : null;

    return ResolvedChartData(
      spec: spec,
      primarySeries: ChartSeries(
        name: definition.name,
        unit: definition.unit,
        points: primaryPoints,
        colorRole: definition.colorRole,
        explicitColorHex: spec.colorHex,
      ),
      secondarySeries: secondarySeries,
      headlineValue: headline,
      formattedHeadline: formatMetricValue(headline, definition.unit),
      unit: definition.unit,
      minValue: _minOf(rawValues),
      avgValue: _avgOf(rawValues),
      maxValue: _maxOf(rawValues),
      deltaPercent: _computeDeltaPercent(rawValues),
      goalValue: goalValue,
      goalProgress: goalProgress,
      sampleCount: primaryRecords.length,
    );
  }

  List<ChartCategorySlice> _buildHeartRateZones(List<HealthRecord> hrRecords) {
    final labels = <String, String>{
      'CALMO': 'Repouso (<60)',
      'NORMAL': 'Leve (60-99)',
      'MODERADO': 'Queima (100-129)',
      'ELEVADO': 'Cardio (130-159)',
      'ALTO': 'Pico (160+)',
    };
    final counts = <String, double>{for (final key in labels.keys) key: 0};

    for (final record in hrRecords) {
      if (record.value <= 0) {
        continue;
      }
      if (record.value < 60) {
        counts['CALMO'] = counts['CALMO']! + 1;
      } else if (record.value < 100) {
        counts['NORMAL'] = counts['NORMAL']! + 1;
      } else if (record.value < 130) {
        counts['MODERADO'] = counts['MODERADO']! + 1;
      } else if (record.value < 160) {
        counts['ELEVADO'] = counts['ELEVADO']! + 1;
      } else {
        counts['ALTO'] = counts['ALTO']! + 1;
      }
    }

    return _buildSlicesFromStatusMap(labels: labels, totals: counts);
  }

  List<ChartCategorySlice> _buildStressZones(List<HealthRecord> stressRecords) {
    final labels = <String, String>{
      'CALMO': 'Calmo (0-25)',
      'MODERADO': 'Moderado (26-50)',
      'ELEVADO': 'Elevado (51-75)',
      'ALTO': 'Alto (76+)',
    };
    final counts = <String, double>{for (final key in labels.keys) key: 0};

    for (final record in stressRecords) {
      if (record.value <= 25) {
        counts['CALMO'] = counts['CALMO']! + 1;
      } else if (record.value <= 50) {
        counts['MODERADO'] = counts['MODERADO']! + 1;
      } else if (record.value <= 75) {
        counts['ELEVADO'] = counts['ELEVADO']! + 1;
      } else {
        counts['ALTO'] = counts['ALTO']! + 1;
      }
    }

    return _buildSlicesFromStatusMap(labels: labels, totals: counts);
  }

  List<ChartCategorySlice> _buildSleepStages(List<HealthRecord> sleepRecords) {
    final totals = <String, double>{};
    for (final record in sleepRecords) {
      if (record.value <= 0) {
        continue;
      }
      final rawStage = record.metadata['stage']?.toString().toLowerCase() ?? '';
      final label = _translateSleepStage(rawStage);
      totals[label] = (totals[label] ?? 0) + record.value;
    }

    return _buildSlicesFromTotals(totals, statusMapper: _sleepStageStatusKey);
  }

  String _translateSleepStage(String stage) {
    if (stage.contains('deep')) {
      return 'Profundo';
    }
    if (stage.contains('rem')) {
      return 'REM';
    }
    if (stage.contains('light')) {
      return 'Leve';
    }
    if (stage.contains('awake')) {
      return 'Acordado';
    }
    return 'Sono';
  }

  String? _sleepStageStatusKey(String label) {
    switch (label) {
      case 'Profundo':
        return 'PROFUNDO';
      case 'REM':
        return 'REM';
      case 'Leve':
        return 'LEVE';
      case 'Acordado':
        return 'ACORDADO';
      default:
        return null;
    }
  }

  List<ChartCategorySlice> _buildExerciseTypes(List<HealthRecord> exercises) {
    final totals = <String, double>{};
    for (final record in exercises) {
      if (record.value <= 0) {
        continue;
      }
      final rawType =
          record.metadata['exercise_type'] ??
          record.metadata['activity_type'] ??
          'Treino';
      final label = rawType.toString().trim().isEmpty
          ? 'Treino'
          : rawType.toString().trim();
      totals[label] = (totals[label] ?? 0) + record.value;
    }

    final sortedEntries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final grouped = <String, double>{};
    var others = 0.0;
    for (var i = 0; i < sortedEntries.length; i++) {
      if (i < 6) {
        grouped[sortedEntries[i].key] = sortedEntries[i].value;
      } else {
        others += sortedEntries[i].value;
      }
    }
    if (others > 0) {
      grouped['Outros'] = others;
    }

    return _buildSlicesFromTotals(grouped);
  }

  List<ChartCategorySlice> _buildWeekdayActivity(List<HealthRecord> steps) {
    final totals = List<double>.filled(7, 0);
    for (final record in steps) {
      if (record.value <= 0) {
        continue;
      }
      final weekdayIndex = record.startTime.toLocal().weekday - 1;
      if (weekdayIndex >= 0 && weekdayIndex < 7) {
        totals[weekdayIndex] += record.value;
      }
    }

    final sum = totals.fold<double>(0, (acc, v) => acc + v);
    if (sum <= 0) {
      return const <ChartCategorySlice>[];
    }

    final slices = <ChartCategorySlice>[];
    for (var i = 0; i < 7; i++) {
      slices.add(
        ChartCategorySlice(
          label: _weekdayNames[i],
          value: totals[i],
          percentage: (totals[i] / sum) * 100.0,
        ),
      );
    }
    return slices;
  }

  List<ChartCategorySlice> _buildSlicesFromStatusMap({
    required Map<String, String> labels,
    required Map<String, double> totals,
  }) {
    final totalSum = totals.values.fold<double>(0, (acc, v) => acc + v);
    if (totalSum <= 0) {
      return const <ChartCategorySlice>[];
    }
    final slices = <ChartCategorySlice>[];
    for (final entry in labels.entries) {
      final value = totals[entry.key] ?? 0;
      if (value <= 0) {
        continue;
      }
      slices.add(
        ChartCategorySlice(
          label: entry.value,
          value: value,
          percentage: (value / totalSum) * 100.0,
          semanticStatusKey: entry.key,
        ),
      );
    }
    return slices;
  }

  List<ChartCategorySlice> _buildSlicesFromTotals(
    Map<String, double> totals, {
    String? Function(String label)? statusMapper,
  }) {
    final totalSum = totals.values.fold<double>(0, (acc, v) => acc + v);
    if (totalSum <= 0) {
      return const <ChartCategorySlice>[];
    }
    return totals.entries
        .where((e) => e.value > 0)
        .map(
          (entry) => ChartCategorySlice(
            label: entry.key,
            value: entry.value,
            percentage: (entry.value / totalSum) * 100.0,
            semanticStatusKey: statusMapper?.call(entry.key),
          ),
        )
        .toList();
  }

  ChartGranularity _effectiveGranularity(ChartWidgetSpec spec) {
    if (spec.granularity != ChartGranularity.auto) {
      return spec.granularity;
    }
    switch (spec.timeRange) {
      case ChartTimeRange.last24Hours:
        return ChartGranularity.hourly;
      case ChartTimeRange.last7Days:
      case ChartTimeRange.last14Days:
      case ChartTimeRange.last30Days:
        return ChartGranularity.daily;
      case ChartTimeRange.last90Days:
        return ChartGranularity.weekly;
      case ChartTimeRange.lastYear:
      case ChartTimeRange.allHistory:
        return ChartGranularity.monthly;
    }
  }

  Map<DateTime, ChartSeriesPoint> _aggregateToBuckets(
    List<HealthRecord> records, {
    required ChartGranularity granularity,
    required ChartAggregation aggregation,
  }) {
    final grouped = <DateTime, List<HealthRecord>>{};
    for (final record in records) {
      final bucketTime = _bucketKeyFor(record.startTime.toLocal(), granularity);
      grouped.putIfAbsent(bucketTime, () => <HealthRecord>[]).add(record);
    }

    final result = <DateTime, ChartSeriesPoint>{};
    for (final entry in grouped.entries) {
      final bucketRecords = entry.value
        ..sort((a, b) => a.endTime.compareTo(b.endTime));
      final values = bucketRecords.map((r) => r.value).toList();
      final aggregatedValue = _aggregateValues(aggregation, values);
      result[entry.key] = ChartSeriesPoint(
        label: _formatBucketLabel(entry.key, granularity),
        value: aggregatedValue,
        timestampUtc: entry.key.toUtc(),
      );
    }
    return result;
  }

  DateTime _bucketKeyFor(DateTime localTime, ChartGranularity granularity) {
    switch (granularity) {
      case ChartGranularity.hourly:
        return DateTime(
          localTime.year,
          localTime.month,
          localTime.day,
          localTime.hour,
        );
      case ChartGranularity.weekly:
        final weekStart = localTime.subtract(
          Duration(days: localTime.weekday - 1),
        );
        return DateTime(weekStart.year, weekStart.month, weekStart.day);
      case ChartGranularity.monthly:
        return DateTime(localTime.year, localTime.month);
      case ChartGranularity.daily:
      case ChartGranularity.auto:
      case ChartGranularity.category:
        return DateTime(localTime.year, localTime.month, localTime.day);
    }
  }

  String _formatBucketLabel(
    DateTime localBucket,
    ChartGranularity granularity,
  ) {
    switch (granularity) {
      case ChartGranularity.hourly:
        return '${localBucket.hour.toString().padLeft(2, '0')}h';
      case ChartGranularity.weekly:
        final week = _isoWeekNumber(localBucket);
        return 'Sem $week';
      case ChartGranularity.monthly:
        final month = _monthNames[localBucket.month - 1];
        final year = (localBucket.year % 100).toString().padLeft(2, '0');
        return '$month/$year';
      case ChartGranularity.daily:
      case ChartGranularity.auto:
      case ChartGranularity.category:
        final day = localBucket.day.toString().padLeft(2, '0');
        final month = localBucket.month.toString().padLeft(2, '0');
        return '$day/$month';
    }
  }

  int _isoWeekNumber(DateTime date) {
    final thursday = date.add(Duration(days: 4 - date.weekday));
    final firstJan = DateTime(thursday.year);
    final diffDays = thursday.difference(firstJan).inDays;
    return (diffDays / 7).floor() + 1;
  }

  (List<ChartSeriesPoint>, List<ChartSeriesPoint>) _alignTwoBucketMaps(
    Map<DateTime, ChartSeriesPoint> primary,
    Map<DateTime, ChartSeriesPoint> secondary,
  ) {
    final keys = <DateTime>{...primary.keys, ...secondary.keys}.toList()
      ..sort();
    final primaryPoints = <ChartSeriesPoint>[];
    final secondaryPoints = <ChartSeriesPoint>[];
    for (final key in keys) {
      final p = primary[key];
      final s = secondary[key];
      final fallbackLabel = p?.label ?? s?.label ?? '';
      primaryPoints.add(
        p ??
            ChartSeriesPoint(
              label: fallbackLabel,
              value: 0,
              timestampUtc: key.toUtc(),
            ),
      );
      secondaryPoints.add(
        s ??
            ChartSeriesPoint(
              label: fallbackLabel,
              value: 0,
              timestampUtc: key.toUtc(),
            ),
      );
    }
    return (primaryPoints, secondaryPoints);
  }

  List<ChartSeriesPoint> _bucketsToSortedPoints(
    Map<DateTime, ChartSeriesPoint> buckets,
  ) {
    final keys = buckets.keys.toList()..sort();
    return keys.map((key) => buckets[key]!).toList();
  }

  List<HealthRecord> _recordsOfType(
    List<HealthRecord> source,
    HealthMetricType type,
  ) {
    return source.where((r) => r.metricType == type).toList();
  }

  double _aggregateValues(ChartAggregation aggregation, List<double> values) {
    switch (aggregation) {
      case ChartAggregation.sum:
        return values.fold<double>(0, (acc, v) => acc + v);
      case ChartAggregation.avg:
        return _avgOf(values);
      case ChartAggregation.min:
        return _minOf(values);
      case ChartAggregation.max:
        return _maxOf(values);
      case ChartAggregation.latest:
        return values.last;
      case ChartAggregation.count:
        return values.length.toDouble();
    }
  }

  double _computeHeadline(ChartAggregation aggregation, List<double> values) {
    if (values.isEmpty) {
      return 0;
    }
    return _aggregateValues(aggregation, values);
  }

  double? _computeDeltaPercent(List<double> values) {
    if (values.length < 2) {
      return null;
    }
    final mid = values.length ~/ 2;
    final firstHalf = values.sublist(0, mid);
    final secondHalf = values.sublist(mid);
    final firstAvg = _avgOf(firstHalf);
    if (firstAvg <= 0.001) {
      return null;
    }
    final secondAvg = _avgOf(secondHalf);
    return ((secondAvg - firstAvg) / firstAvg) * 100.0;
  }

  double _minOf(List<double> values) {
    var result = values.first;
    for (final v in values.skip(1)) {
      if (v < result) {
        result = v;
      }
    }
    return result;
  }

  double _maxOf(List<double> values) {
    var result = values.first;
    for (final v in values.skip(1)) {
      if (v > result) {
        result = v;
      }
    }
    return result;
  }

  double _avgOf(List<double> values) {
    final sum = values.fold<double>(0, (acc, v) => acc + v);
    return sum / values.length;
  }

  ResolvedChartData _emptyResult({
    required ChartWidgetSpec spec,
    required ChartMetricDefinition definition,
    required String reason,
  }) {
    return ResolvedChartData(
      spec: spec,
      primarySeries: ChartSeries(
        name: definition.name,
        unit: definition.unit,
        points: const <ChartSeriesPoint>[],
        colorRole: definition.colorRole,
        explicitColorHex: spec.colorHex,
      ),
      formattedHeadline: '--',
      unit: definition.unit,
      goalValue: spec.goalValue,
      emptyReason: reason,
    );
  }

  String _emptyMessage(String metricName, ChartTimeRange range) {
    return 'Sem registros de $metricName em "${range.label}". '
        'Atualize o Health Connect ou importe uma exportação do Samsung Health.';
  }

  static String formatMetricValue(double value, String unit) {
    if (!value.isFinite) {
      return '--';
    }
    if (unit == 'passos' ||
        unit == 'kcal' ||
        unit == 'leituras' ||
        unit == 'm') {
      final rounded = value.round();
      return rounded.toString();
    }
    if (unit == 'min') {
      if (value >= 60) {
        final totalMin = value.round();
        final hours = totalMin ~/ 60;
        final rem = totalMin % 60;
        return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
      }
      return value.round().toString();
    }
    if (unit == 'kg' || unit == 'kg/m²' || unit == '%') {
      return value.toStringAsFixed(1);
    }
    return value.round().toString();
  }
}
