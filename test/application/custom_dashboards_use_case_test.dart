import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/use_cases/generate_chart_with_ai_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/manage_custom_dashboards_use_case.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/chart_spec_generator.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';

class _InMemoryDashboardStore implements CustomDashboardStore {
  List<CustomDashboardTab> data = <CustomDashboardTab>[];

  @override
  Future<List<CustomDashboardTab>> loadDashboards() async =>
      List<CustomDashboardTab>.from(data);

  @override
  Future<void> saveDashboards(List<CustomDashboardTab> dashboards) async {
    data = List<CustomDashboardTab>.from(dashboards);
  }
}

class _FakeGenerator implements ChartSpecGenerator {
  @override
  Future<AiChartGenerationResult> generate({
    required String prompt,
    required List<ChartMetricDefinition> catalog,
    required Map<String, int> availableRecordCountsByMetric,
    required AiChartSettings settings,
  }) async {
    return AiChartGenerationResult(
      widgets: const <ChartWidgetSpec>[
        ChartWidgetSpec(
          id: 'ai_1',
          title: 'Sono Semanal',
          chartType: ChartVisualType.bar,
          metricKey: 'sleep_stage',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.daily,
          createdByAi: true,
        ),
      ],
      assistantSummary: 'Gráfico criado',
      modelUsed: 'gemini-3.8-flash',
      rawJson: '{}',
    );
  }
}

void main() {
  test(
    'ManageCustomDashboardsUseCase initializes defaults and supports CRUD',
    () async {
      final store = _InMemoryDashboardStore();
      final useCase = ManageCustomDashboardsUseCase(store: store);

      final initialized = await useCase.loadOrInitialize();
      expect(initialized.length, 1);
      expect(initialized.first.name, 'Painel Principal');
      expect(initialized.first.widgets.length, 4);

      // Cannot delete sole remaining dashboard
      expect(
        () => useCase.deleteDashboard(initialized.first.id),
        throwsA(isA<ChartSpecValidationException>()),
      );

      final withTab = await useCase.createDashboard(name: 'Cardio');
      expect(withTab.length, 2);
      final cardioId = withTab.last.id;

      final renamed = await useCase.renameDashboard(
        dashboardId: cardioId,
        name: 'Cardio & Sono',
      );
      expect(renamed.last.name, 'Cardio & Sono');

      final added = await useCase.addWidgets(
        dashboardId: cardioId,
        widgets: const <ChartWidgetSpec>[
          ChartWidgetSpec(
            id: 'w_a',
            title: 'FC',
            chartType: ChartVisualType.line,
            metricKey: 'heart_rate',
            timeRange: ChartTimeRange.last7Days,
            aggregation: ChartAggregation.avg,
            granularity: ChartGranularity.daily,
          ),
          ChartWidgetSpec(
            id: 'w_b',
            title: 'SpO2',
            chartType: ChartVisualType.line,
            metricKey: 'oxygen_saturation',
            timeRange: ChartTimeRange.last7Days,
            aggregation: ChartAggregation.avg,
            granularity: ChartGranularity.daily,
          ),
        ],
      );
      expect(added.last.widgets.length, 2);

      final reordered = await useCase.reorderWidget(
        dashboardId: cardioId,
        widgetId: 'w_b',
        delta: -1,
      );
      expect(reordered.last.widgets.first.id, 'w_b');

      final updatedWidget = await useCase.updateWidget(
        dashboardId: cardioId,
        widget: reordered.last.widgets.first.copyWith(title: 'SpO2 Atualizada'),
      );
      expect(updatedWidget.last.widgets.first.title, 'SpO2 Atualizada');

      final removedWidget = await useCase.deleteWidget(
        dashboardId: cardioId,
        widgetId: 'w_a',
      );
      expect(removedWidget.last.widgets.length, 1);

      final deletedTab = await useCase.deleteDashboard(cardioId);
      expect(deletedTab.length, 1);
    },
  );

  test(
    'GenerateChartWithAiUseCase validates prompt and key before delegating',
    () async {
      final useCase = GenerateChartWithAiUseCase(generator: _FakeGenerator());

      expect(
        () => useCase.execute(
          prompt: '   ',
          availableRecords: const <HealthRecord>[],
          settings: const AiChartSettings(apiKey: 'demo-key'),
        ),
        throwsA(isA<AiGenerationException>()),
      );

      expect(
        () => useCase.execute(
          prompt: 'Quero sono',
          availableRecords: const <HealthRecord>[],
          settings: const AiChartSettings(),
        ),
        throwsA(isA<AiGenerationException>()),
      );

      final result = await useCase.execute(
        prompt: 'Quero sono',
        availableRecords: const <HealthRecord>[],
        settings: const AiChartSettings(apiKey: 'demo-key'),
      );
      expect(result.widgets.single.metricKey, 'sleep_stage');
    },
  );
}
