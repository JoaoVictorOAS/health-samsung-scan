import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/ai_chart_composer_card.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/chart_builder_sheet.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/dynamic_chart_card.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/gemini_settings_sheet.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:material_ui/material_ui.dart';

enum _TabAction { rename, delete }

class CustomChartsPage extends StatelessWidget {
  const CustomChartsPage({super.key, required this.controller});

  final CustomChartsController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final activeTab = controller.activeDashboard;
        final charts = controller.resolvedCharts;

        return RefreshIndicator(
          onRefresh: controller.initialize,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: <Widget>[
              if (controller.errorMessage != null)
                _InlineBanner(
                  message: controller.errorMessage!,
                  isError: true,
                  onDismiss: controller.clearMessages,
                )
              else if (controller.statusMessage != null)
                _InlineBanner(
                  message: controller.statusMessage!,
                  isError: false,
                  onDismiss: controller.clearMessages,
                ),
              _DashboardTabStrip(
                controller: controller,
                onCreateTab: () => _showTabNameDialog(context),
                onRenameTab: () {
                  if (activeTab != null) {
                    _showTabNameDialog(context, existingName: activeTab.name);
                  }
                },
                onDeleteTab: controller.deleteActiveDashboard,
              ),
              const SizedBox(height: 12),
              AiChartComposerCard(
                isGeminiConfigured: controller.aiSettings.isConfigured,
                isGenerating: controller.isGeneratingAi,
                onOpenGeminiSettings: () => _openGeminiSettings(context),
                onOpenManualBuilder: () => _openChartBuilder(context),
                onGenerate: (prompt) => _handleGenerateAi(context, prompt),
              ),
              if (controller.isLoadingExtendedWindow) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Carregando histórico estendido para os gráficos...',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (controller.isInitializing && charts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (charts.isEmpty)
                TelemetrySurface(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.auto_graph_rounded,
                        size: 36,
                        color: tokens.textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Nenhum gráfico nesta aba ainda',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Descreva o que deseja visualizar acima com Gemini ou crie um gráfico manualmente/via JSON.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isTwoColumn = constraints.maxWidth >= 720;
                    const spacing = 14.0;
                    final halfWidth = (constraints.maxWidth - spacing) / 2;

                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: <Widget>[
                        for (var i = 0; i < charts.length; i++)
                          SizedBox(
                            width:
                                isTwoColumn &&
                                    charts[i].spec.span == ChartLayoutSpan.half
                                ? halfWidth
                                : constraints.maxWidth,
                            child: DynamicChartCard(
                              data: charts[i],
                              registry: controller.registry,
                              chartHeight:
                                  charts[i].spec.span == ChartLayoutSpan.half
                                  ? 190
                                  : 225,
                              canMoveUp: i > 0,
                              canMoveDown: i < charts.length - 1,
                              onChangeTimeRange: (range) {
                                controller.updateWidget(
                                  charts[i].spec.copyWith(timeRange: range),
                                );
                              },
                              onChangeChartType: (type) {
                                controller.updateWidget(
                                  charts[i].spec.copyWith(chartType: type),
                                );
                              },
                              onEditVisual: () => _openChartBuilder(
                                context,
                                initialSpec: charts[i].spec,
                                initialJsonMode: false,
                              ),
                              onEditJson: () => _openChartBuilder(
                                context,
                                initialSpec: charts[i].spec,
                                initialJsonMode: true,
                              ),
                              onToggleSpan: () {
                                final nextSpan =
                                    charts[i].spec.span == ChartLayoutSpan.full
                                    ? ChartLayoutSpan.half
                                    : ChartLayoutSpan.full;
                                controller.updateWidget(
                                  charts[i].spec.copyWith(span: nextSpan),
                                );
                              },
                              onMoveUp: () =>
                                  controller.moveWidget(charts[i].spec.id, -1),
                              onMoveDown: () =>
                                  controller.moveWidget(charts[i].spec.id, 1),
                              onDelete: () =>
                                  controller.deleteWidget(charts[i].spec.id),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openGeminiSettings(BuildContext context) {
    return GeminiSettingsSheet.show(
      context,
      initialSettings: controller.aiSettings,
      onSave: controller.saveAiSettings,
      onClearKey: controller.clearAiApiKey,
    );
  }

  Future<void> _openChartBuilder(
    BuildContext context, {
    ChartWidgetSpec? initialSpec,
    bool initialJsonMode = false,
  }) {
    return ChartBuilderSheet.show(
      context,
      registry: controller.registry,
      codec: controller.codec,
      resolvePreview: controller.resolvePreview,
      initialSpec: initialSpec,
      initialJsonMode: initialJsonMode,
      onSave: (spec) async {
        if (initialSpec == null) {
          await controller.addWidgetsToActiveDashboard(<ChartWidgetSpec>[spec]);
        } else {
          await controller.updateWidget(spec);
        }
      },
    );
  }

  Future<void> _handleGenerateAi(BuildContext context, String prompt) async {
    final result = await controller.generateChartsWithAi(prompt);
    if (result == null || !context.mounted) {
      return;
    }
    await AiChartPreviewSheet.show(
      context,
      result: result,
      resolvePreview: controller.resolvePreview,
      onAddToCurrentTab: controller.addWidgetsToActiveDashboard,
      onCreateNewTab: (name, widgets) =>
          controller.createDashboard(name: name, initialWidgets: widgets),
    );
  }

  Future<void> _showTabNameDialog(
    BuildContext context, {
    String? existingName,
  }) async {
    final isRename = existingName != null;
    final submittedName = await showDialog<String>(
      context: context,
      builder: (context) =>
          _TabNameDialog(existingName: existingName, isRename: isRename),
    );

    if (submittedName == null || submittedName.trim().isEmpty) {
      return;
    }
    if (isRename) {
      await controller.renameActiveDashboard(submittedName.trim());
    } else {
      await controller.createDashboard(name: submittedName.trim());
    }
  }
}

class _TabNameDialog extends StatefulWidget {
  const _TabNameDialog({required this.existingName, required this.isRename});

  final String? existingName;
  final bool isRename;

  @override
  State<_TabNameDialog> createState() => _TabNameDialogState();
}

class _TabNameDialogState extends State<_TabNameDialog> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.existingName ?? '');
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isRename ? 'Renomear aba' : 'Nova aba de gráficos'),
      content: TextField(
        key: const Key('dashboard_tab_name_field'),
        controller: _textController,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Nome da aba',
          hintText: 'Ex: Cardio & Sono',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('dashboard_tab_save_button'),
          onPressed: () => Navigator.of(context).pop(_textController.text),
          child: Text(widget.isRename ? 'Salvar' : 'Criar'),
        ),
      ],
    );
  }
}

class _DashboardTabStrip extends StatelessWidget {
  const _DashboardTabStrip({
    required this.controller,
    required this.onCreateTab,
    required this.onRenameTab,
    required this.onDeleteTab,
  });

  final CustomChartsController controller;
  final VoidCallback onCreateTab;
  final VoidCallback onRenameTab;
  final VoidCallback onDeleteTab;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final tabs = controller.dashboards;

    return Row(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (var i = 0; i < tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tabs[i].name),
                      selected: i == controller.activeDashboardIndex,
                      onSelected: (_) => controller.selectDashboard(i),
                    ),
                  ),
                ActionChip(
                  key: const Key('add_dashboard_tab_chip'),
                  avatar: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Nova aba'),
                  onPressed: onCreateTab,
                ),
              ],
            ),
          ),
        ),
        if (tabs.isNotEmpty)
          PopupMenuButton<_TabAction>(
            tooltip: 'Gerenciar aba',
            icon: Icon(
              Icons.tune_rounded,
              size: 20,
              color: tokens.textSecondary,
            ),
            onSelected: (action) {
              switch (action) {
                case _TabAction.rename:
                  onRenameTab();
                case _TabAction.delete:
                  onDeleteTab();
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<_TabAction>>[
              const PopupMenuItem<_TabAction>(
                value: _TabAction.rename,
                child: Text('Renomear aba'),
              ),
              if (tabs.length > 1)
                PopupMenuItem<_TabAction>(
                  value: _TabAction.delete,
                  child: Text(
                    'Excluir aba',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _InlineBanner extends StatelessWidget {
  const _InlineBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isError
        ? scheme.errorContainer
        : scheme.primaryContainer;
    final foreground = isError
        ? scheme.onErrorContainer
        : scheme.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: foreground,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, size: 18, color: foreground),
                onPressed: onDismiss,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
