import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';

class ManageCustomDashboardsUseCase {
  const ManageCustomDashboardsUseCase({
    required this._store,
    this._registry = const HealthChartMetricRegistry(),
  });

  final CustomDashboardStore _store;
  final HealthChartMetricRegistry _registry;

  static List<ChartWidgetSpec> defaultWidgets() {
    return const <ChartWidgetSpec>[
      ChartWidgetSpec(
        id: 'default_steps_gauge',
        title: 'Passos vs Meta Diária',
        subtitle: 'Progresso das últimas 24 horas',
        chartType: ChartVisualType.radialGauge,
        metricKey: 'steps',
        timeRange: ChartTimeRange.last24Hours,
        aggregation: ChartAggregation.sum,
        granularity: ChartGranularity.hourly,
        span: ChartLayoutSpan.half,
        goalValue: 10000,
        order: 0,
      ),
      ChartWidgetSpec(
        id: 'default_heart_rate_area',
        title: 'Tendência de Batimentos',
        subtitle: 'Média diária de frequência cardíaca',
        chartType: ChartVisualType.area,
        metricKey: 'heart_rate',
        timeRange: ChartTimeRange.last7Days,
        aggregation: ChartAggregation.avg,
        granularity: ChartGranularity.daily,
        span: ChartLayoutSpan.full,
        order: 1,
      ),
      ChartWidgetSpec(
        id: 'default_sleep_bar',
        title: 'Sono por Dia',
        subtitle: 'Duração total em relação à meta de 8h',
        chartType: ChartVisualType.bar,
        metricKey: 'sleep_stage',
        timeRange: ChartTimeRange.last7Days,
        aggregation: ChartAggregation.sum,
        granularity: ChartGranularity.daily,
        span: ChartLayoutSpan.full,
        goalValue: 480,
        order: 2,
      ),
      ChartWidgetSpec(
        id: 'default_stress_donut',
        title: 'Faixas de Estresse',
        subtitle: 'Distribuição nos últimos 30 dias',
        chartType: ChartVisualType.donut,
        metricKey: 'stress_zones',
        timeRange: ChartTimeRange.last30Days,
        aggregation: ChartAggregation.count,
        granularity: ChartGranularity.category,
        span: ChartLayoutSpan.half,
        order: 3,
      ),
    ];
  }

  Future<List<CustomDashboardTab>> loadOrInitialize() async {
    final stored = await _store.loadDashboards();
    if (stored.isNotEmpty) {
      final sorted = List<CustomDashboardTab>.from(stored)
        ..sort((a, b) => a.order.compareTo(b.order));
      return sorted;
    }

    final initial = <CustomDashboardTab>[
      CustomDashboardTab(
        id: 'default_main',
        name: 'Painel Principal',
        description: 'Visão geral da pulseira Samsung Health',
        isDefault: true,
        order: 0,
        widgets: defaultWidgets(),
      ),
    ];
    await _store.saveDashboards(initial);
    return initial;
  }

  Future<List<CustomDashboardTab>> createDashboard({
    required String name,
    String? description,
    List<ChartWidgetSpec> initialWidgets = const <ChartWidgetSpec>[],
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ChartSpecValidationException(
        'Informe um nome para a nova aba de gráficos.',
      );
    }

    final current = List<CustomDashboardTab>.from(await loadOrInitialize());
    final normalizedWidgets = <ChartWidgetSpec>[];
    for (var i = 0; i < initialWidgets.length; i++) {
      normalizedWidgets.add(
        _registry.validateAndNormalize(initialWidgets[i].copyWith(order: i)),
      );
    }

    final next = CustomDashboardTab(
      id: 'tab_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      description: description?.trim().isEmpty ?? true
          ? null
          : description!.trim(),
      order: current.length,
      widgets: normalizedWidgets,
    );
    current.add(next);
    await _store.saveDashboards(current);
    return current;
  }

  Future<List<CustomDashboardTab>> renameDashboard({
    required String dashboardId,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ChartSpecValidationException(
        'O nome do painel não pode ficar vazio.',
      );
    }

    final current = await loadOrInitialize();
    final updated = current
        .map((tab) => tab.id == dashboardId ? tab.copyWith(name: trimmed) : tab)
        .toList();
    await _store.saveDashboards(updated);
    return updated;
  }

  Future<List<CustomDashboardTab>> deleteDashboard(String dashboardId) async {
    final current = await loadOrInitialize();
    if (current.length <= 1) {
      throw const ChartSpecValidationException(
        'Não é possível excluir a única aba ativa de gráficos.',
      );
    }

    final remaining = current.where((tab) => tab.id != dashboardId).toList();
    final reindexed = <CustomDashboardTab>[];
    for (var i = 0; i < remaining.length; i++) {
      reindexed.add(remaining[i].copyWith(order: i));
    }
    await _store.saveDashboards(reindexed);
    return reindexed;
  }

  Future<List<CustomDashboardTab>> addWidgets({
    required String dashboardId,
    required List<ChartWidgetSpec> widgets,
  }) async {
    if (widgets.isEmpty) {
      return loadOrInitialize();
    }

    final current = await loadOrInitialize();
    final updated = current.map((tab) {
      if (tab.id != dashboardId) {
        return tab;
      }
      final nextWidgets = List<ChartWidgetSpec>.from(tab.widgets);
      for (final widget in widgets) {
        final normalized = _registry.validateAndNormalize(
          widget.copyWith(order: nextWidgets.length),
        );
        nextWidgets.add(normalized);
      }
      return tab.copyWith(widgets: nextWidgets);
    }).toList();

    await _store.saveDashboards(updated);
    return updated;
  }

  Future<List<CustomDashboardTab>> updateWidget({
    required String dashboardId,
    required ChartWidgetSpec widget,
  }) async {
    final normalized = _registry.validateAndNormalize(widget);
    final current = await loadOrInitialize();
    final updated = current.map((tab) {
      if (tab.id != dashboardId) {
        return tab;
      }
      final nextWidgets = tab.widgets
          .map((item) => item.id == normalized.id ? normalized : item)
          .toList();
      return tab.copyWith(widgets: nextWidgets);
    }).toList();

    await _store.saveDashboards(updated);
    return updated;
  }

  Future<List<CustomDashboardTab>> deleteWidget({
    required String dashboardId,
    required String widgetId,
  }) async {
    final current = await loadOrInitialize();
    final updated = current.map((tab) {
      if (tab.id != dashboardId) {
        return tab;
      }
      final remaining = tab.widgets
          .where((item) => item.id != widgetId)
          .toList();
      final reindexed = <ChartWidgetSpec>[];
      for (var i = 0; i < remaining.length; i++) {
        reindexed.add(remaining[i].copyWith(order: i));
      }
      return tab.copyWith(widgets: reindexed);
    }).toList();

    await _store.saveDashboards(updated);
    return updated;
  }

  Future<List<CustomDashboardTab>> reorderWidget({
    required String dashboardId,
    required String widgetId,
    required int delta,
  }) async {
    if (delta == 0) {
      return loadOrInitialize();
    }

    final current = await loadOrInitialize();
    final updated = current.map((tab) {
      if (tab.id != dashboardId) {
        return tab;
      }
      final list = List<ChartWidgetSpec>.from(tab.widgets)
        ..sort((a, b) => a.order.compareTo(b.order));
      final index = list.indexWhere((item) => item.id == widgetId);
      if (index == -1) {
        return tab;
      }
      final targetIndex = (index + delta).clamp(0, list.length - 1);
      if (targetIndex == index) {
        return tab;
      }
      final moved = list.removeAt(index);
      list.insert(targetIndex, moved);
      final reindexed = <ChartWidgetSpec>[];
      for (var i = 0; i < list.length; i++) {
        reindexed.add(list[i].copyWith(order: i));
      }
      return tab.copyWith(widgets: reindexed);
    }).toList();

    await _store.saveDashboards(updated);
    return updated;
  }
}
