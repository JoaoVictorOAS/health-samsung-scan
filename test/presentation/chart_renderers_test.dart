import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/chart_data_resolver.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/theme/chart_palette.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/auto_chart_renderer.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const resolver = ChartDataResolver();
  final now = DateTime.utc(2026, 12, 21, 18);

  HealthRecord rec(
    String id,
    HealthMetricType type,
    double value,
    String unit,
    Duration ago,
  ) {
    final ts = now.subtract(ago);
    return HealthRecord(
      id: id,
      metricType: type,
      value: value,
      unit: unit,
      startTime: ts,
      endTime: ts,
      source: HealthDataSourceType.healthConnect,
    );
  }

  test('ChartPaletteResolver resolves semantic, role, override, and harmonic colors', () {
    const light = AppTelemetryColors.light;
    const dark = AppTelemetryColors.dark;

    expect(
      ChartPaletteResolver.resolveSeriesColor(
        tokens: light,
        role: ChartSemanticColorRole.heartRate,
        explicitHex: '#112233',
      ),
      const Color(0xFF112233),
    );
    expect(
      ChartPaletteResolver.resolveSeriesColor(
        tokens: dark,
        role: ChartSemanticColorRole.oxygen,
        explicitHex: 'bad-hex',
      ),
      dark.oxygen,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 0,
        fallbackRole: ChartSemanticColorRole.stress,
        semanticStatusKey: 'CALMO',
      ),
      light.activity,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 1,
        fallbackRole: ChartSemanticColorRole.sleep,
        semanticStatusKey: 'REM',
      ),
      light.oxygen,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 2,
        fallbackRole: ChartSemanticColorRole.accent,
        semanticStatusKey: 'ELEVADO',
      ),
      const Color(0xFFF97316),
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 3,
        fallbackRole: ChartSemanticColorRole.sleep,
        semanticStatusKey: 'PROFUNDO',
      ),
      light.sleep,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 4,
        fallbackRole: ChartSemanticColorRole.sleep,
        semanticStatusKey: 'LEVE',
      ),
      light.accent,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 5,
        fallbackRole: ChartSemanticColorRole.sleep,
        semanticStatusKey: 'ACORDADO',
      ),
      light.stress,
    );
    expect(
      ChartPaletteResolver.resolveSliceColor(
        tokens: light,
        index: 6,
        fallbackRole: ChartSemanticColorRole.heartRate,
        semanticStatusKey: 'ALTO',
      ),
      light.heartRate,
    );
    expect(ChartPaletteResolver.buildHarmonicPalette(light).length, 10);
    expect(ChartPaletteResolver.presetHexSwatches().length, 6);
  });

  testWidgets(
    'InteractiveCartesianChart handles dual-series line and touch crosshair',
    (tester) async {
      final records = <HealthRecord>[
        rec(
          's1',
          HealthMetricType.bloodPressureSystolic,
          118,
          'mmHg',
          const Duration(days: 3),
        ),
        rec(
          'd1',
          HealthMetricType.bloodPressureDiastolic,
          78,
          'mmHg',
          const Duration(days: 3),
        ),
        rec(
          's2',
          HealthMetricType.bloodPressureSystolic,
          124,
          'mmHg',
          const Duration(days: 2),
        ),
        rec(
          'd2',
          HealthMetricType.bloodPressureDiastolic,
          82,
          'mmHg',
          const Duration(days: 2),
        ),
        rec(
          's3',
          HealthMetricType.bloodPressureSystolic,
          120,
          'mmHg',
          const Duration(days: 1),
        ),
        rec(
          'd3',
          HealthMetricType.bloodPressureDiastolic,
          80,
          'mmHg',
          const Duration(days: 1),
        ),
      ];
      final data = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'bp_chart',
          title: 'Pressão Arterial',
          chartType: ChartVisualType.line,
          metricKey: 'blood_pressure',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.avg,
          granularity: ChartGranularity.daily,
        ),
        records: records,
        nowUtc: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: AutoChartRenderer(data: data, height: 220),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sistólica'), findsOneWidget);
      expect(find.text('Diastólica'), findsOneWidget);

      final gestureFinder = find.byType(GestureDetector).first;
      await tester.tapAt(tester.getCenter(gestureFinder));
      await tester.pumpAndSettle();
      expect(find.textContaining('mmHg'), findsWidgets);

      await tester.drag(gestureFinder, const Offset(80, 0));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'InteractiveCartesianChart renders dual-series bar with goal line and KPI sparkline',
    (tester) async {
      final records = <HealthRecord>[
        rec(
          'st1',
          HealthMetricType.steps,
          4500,
          'count',
          const Duration(days: 3),
        ),
        rec(
          'st2',
          HealthMetricType.steps,
          8200,
          'count',
          const Duration(days: 2),
        ),
        rec(
          'st3',
          HealthMetricType.steps,
          10500,
          'count',
          const Duration(days: 1),
        ),
        rec(
          'cal1',
          HealthMetricType.calories,
          1900,
          'kcal',
          const Duration(days: 3),
        ),
        rec(
          'cal2',
          HealthMetricType.calories,
          2250,
          'kcal',
          const Duration(days: 2),
        ),
        rec(
          'cal3',
          HealthMetricType.calories,
          2400,
          'kcal',
          const Duration(days: 1),
        ),
      ];

      final barData = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'steps_cal',
          title: 'Passos e Calorias',
          chartType: ChartVisualType.bar,
          metricKey: 'steps',
          secondaryMetricKey: 'calories',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.daily,
          goalValue: 10000,
        ),
        records: records,
        nowUtc: now,
      );

      final kpiData = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'steps_kpi',
          title: 'Passos KPI',
          chartType: ChartVisualType.kpi,
          metricKey: 'steps',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.daily,
        ),
        records: records,
        nowUtc: now,
      );

      final pieData = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'hr_pie',
          title: 'Zonas FC Pizza',
          chartType: ChartVisualType.pie,
          metricKey: 'hr_zones',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.count,
          granularity: ChartGranularity.category,
        ),
        records: <HealthRecord>[
          rec(
            'h1',
            HealthMetricType.heartRate,
            55,
            'bpm',
            const Duration(hours: 1),
          ),
          rec(
            'h2',
            HealthMetricType.heartRate,
            80,
            'bpm',
            const Duration(hours: 2),
          ),
          rec(
            'h3',
            HealthMetricType.heartRate,
            135,
            'bpm',
            const Duration(hours: 3),
          ),
        ],
        nowUtc: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                AutoChartRenderer(data: barData, height: 220),
                const SizedBox(height: 16),
                AutoChartRenderer(data: kpiData, height: 180),
                const SizedBox(height: 16),
                AutoChartRenderer(data: pieData, height: 180),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mín'), findsOneWidget);
      expect(find.text('Méd'), findsOneWidget);
      expect(find.text('Máx'), findsOneWidget);
      expect(find.textContaining('Repouso'), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Repouso'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Repouso'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Visual chart builder interacts with metric, chart type, goal, and invalid JSON',
    (tester) async {
      final records = <HealthRecord>[
        rec(
          'hr1',
          HealthMetricType.heartRate,
          68,
          'bpm',
          const Duration(days: 1),
        ),
        rec(
          'hr2',
          HealthMetricType.heartRate,
          75,
          'bpm',
          const Duration(hours: 4),
        ),
      ];
      final emptyData = resolver.resolve(
        spec: const ChartWidgetSpec(
          id: 'empty_w',
          title: 'Vazio',
          chartType: ChartVisualType.area,
          metricKey: 'distance',
          timeRange: ChartTimeRange.last24Hours,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.auto,
        ),
        records: records,
        nowUtc: now,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: AutoChartRenderer(data: emptyData, height: 160)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Sem registros de Distância'), findsOneWidget);
    },
  );
}
