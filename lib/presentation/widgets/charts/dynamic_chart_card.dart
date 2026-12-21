import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/auto_chart_renderer.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:material_ui/material_ui.dart';

enum _CardMenuAction {
  editVisual,
  editJson,
  toggleSpan,
  moveUp,
  moveDown,
  delete,
}

class DynamicChartCard extends StatelessWidget {
  const DynamicChartCard({
    super.key,
    required this.data,
    required this.registry,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onChangeTimeRange,
    required this.onChangeChartType,
    required this.onEditVisual,
    required this.onEditJson,
    required this.onToggleSpan,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
    this.chartHeight = 190,
  });

  final ResolvedChartData data;
  final HealthChartMetricRegistry registry;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<ChartTimeRange> onChangeTimeRange;
  final ValueChanged<ChartVisualType> onChangeChartType;
  final VoidCallback onEditVisual;
  final VoidCallback onEditJson;
  final VoidCallback onToggleSpan;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final spec = data.spec;
    final definition = registry.findByKey(spec.metricKey);
    final supportedTypes =
        definition?.supportedChartTypes ?? const <ChartVisualType>[];
    final subtitleText = spec.subtitle ?? spec.aiRationale;

    return TelemetrySurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            spec.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (spec.createdByAi) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'IA',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: tokens.accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (subtitleText != null &&
                        subtitleText.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitleText.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<_CardMenuAction>(
                tooltip: 'Opções do gráfico',
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
                onSelected: (action) {
                  switch (action) {
                    case _CardMenuAction.editVisual:
                      onEditVisual();
                    case _CardMenuAction.editJson:
                      onEditJson();
                    case _CardMenuAction.toggleSpan:
                      onToggleSpan();
                    case _CardMenuAction.moveUp:
                      onMoveUp();
                    case _CardMenuAction.moveDown:
                      onMoveDown();
                    case _CardMenuAction.delete:
                      onDelete();
                  }
                },
                itemBuilder: (context) => <PopupMenuEntry<_CardMenuAction>>[
                  const PopupMenuItem<_CardMenuAction>(
                    value: _CardMenuAction.editVisual,
                    child: Text('Editar visualmente'),
                  ),
                  const PopupMenuItem<_CardMenuAction>(
                    value: _CardMenuAction.editJson,
                    child: Text('Ver / Editar JSON'),
                  ),
                  PopupMenuItem<_CardMenuAction>(
                    value: _CardMenuAction.toggleSpan,
                    child: Text(
                      spec.span == ChartLayoutSpan.full
                          ? 'Tamanho compacto'
                          : 'Largura total',
                    ),
                  ),
                  if (canMoveUp)
                    const PopupMenuItem<_CardMenuAction>(
                      value: _CardMenuAction.moveUp,
                      child: Text('Mover acima'),
                    ),
                  if (canMoveDown)
                    const PopupMenuItem<_CardMenuAction>(
                      value: _CardMenuAction.moveDown,
                      child: Text('Mover abaixo'),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem<_CardMenuAction>(
                    value: _CardMenuAction.delete,
                    child: Text(
                      'Excluir',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              PopupMenuButton<ChartTimeRange>(
                tooltip: 'Alterar período',
                initialValue: spec.timeRange,
                onSelected: onChangeTimeRange,
                itemBuilder: (context) => ChartTimeRange.values
                    .map(
                      (range) => PopupMenuItem<ChartTimeRange>(
                        value: range,
                        child: Text(range.label),
                      ),
                    )
                    .toList(),
                child: _QuickSelectorChip(
                  icon: Icons.calendar_today_outlined,
                  label: spec.timeRange.label,
                  tokens: tokens,
                ),
              ),
              if (supportedTypes.length > 1)
                PopupMenuButton<ChartVisualType>(
                  tooltip: 'Alterar tipo de gráfico',
                  initialValue: spec.chartType,
                  onSelected: onChangeChartType,
                  itemBuilder: (context) => supportedTypes
                      .map(
                        (type) => PopupMenuItem<ChartVisualType>(
                          value: type,
                          child: Text(type.label),
                        ),
                      )
                      .toList(),
                  child: _QuickSelectorChip(
                    icon: Icons.auto_graph_rounded,
                    label: spec.chartType.label,
                    tokens: tokens,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AutoChartRenderer(data: data, height: chartHeight),
        ],
      ),
    );
  }
}

class _QuickSelectorChip extends StatelessWidget {
  const _QuickSelectorChip({
    required this.icon,
    required this.label,
    required this.tokens,
  });

  final IconData icon;
  final String label;
  final AppTelemetryColors tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12.5, color: tokens.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 14,
            color: tokens.textSecondary,
          ),
        ],
      ),
    );
  }
}
