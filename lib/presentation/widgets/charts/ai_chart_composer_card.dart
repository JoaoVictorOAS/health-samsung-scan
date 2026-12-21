import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/auto_chart_renderer.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:material_ui/material_ui.dart';

class AiChartComposerCard extends StatefulWidget {
  const AiChartComposerCard({
    super.key,
    required this.isGeminiConfigured,
    required this.isGenerating,
    required this.onOpenGeminiSettings,
    required this.onOpenManualBuilder,
    required this.onGenerate,
  });

  final bool isGeminiConfigured;
  final bool isGenerating;
  final VoidCallback onOpenGeminiSettings;
  final VoidCallback onOpenManualBuilder;
  final Future<void> Function(String prompt) onGenerate;

  @override
  State<AiChartComposerCard> createState() => _AiChartComposerCardState();
}

class _AiChartComposerCardState extends State<AiChartComposerCard> {
  static const List<String> _suggestions = <String>[
    'Batimentos em área 7d',
    'Zonas de estresse (rosca)',
    'Passos vs meta 10k',
    'Painel sono + SpO2',
  ];

  final TextEditingController _promptController = TextEditingController();

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: tokens.accent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Criar gráfico com IA (Gemini)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusDotPill(
                label: widget.isGeminiConfigured
                    ? 'Gemini ativo'
                    : 'Configurar Gemini',
                isActive: widget.isGeminiConfigured,
                activeColor: tokens.accent,
                onTap: widget.onOpenGeminiSettings,
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ai_chart_prompt_field'),
            controller: _promptController,
            minLines: 2,
            maxLines: 3,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _triggerGenerate(),
            decoration: const InputDecoration(
              hintText: 'Ex: "Crie um gráfico de área dos meus batimentos dos últimos 14 dias"',
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _suggestions
                  .map(
                    (suggestion) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(
                          suggestion,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () {
                          _promptController.text = suggestion;
                          _promptController.selection = TextSelection.collapsed(
                            offset: suggestion.length,
                          );
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  key: const Key('generate_ai_chart_button'),
                  onPressed: widget.isGenerating ? null : _triggerGenerate,
                  icon: widget.isGenerating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    widget.isGenerating ? 'Gerando...' : 'Gerar com Gemini',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  key: const Key('open_manual_chart_builder_button'),
                  onPressed: widget.onOpenManualBuilder,
                  child: const Text('+ Manual / JSON'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _triggerGenerate() async {
    final text = _promptController.text.trim();
    if (!widget.isGeminiConfigured) {
      widget.onOpenGeminiSettings();
      return;
    }
    if (text.isEmpty) {
      return;
    }
    await widget.onGenerate(text);
  }
}

class AiChartPreviewSheet extends StatelessWidget {
  const AiChartPreviewSheet({
    super.key,
    required this.result,
    required this.resolvePreview,
    required this.onAddToCurrentTab,
    required this.onCreateNewTab,
  });

  final AiChartGenerationResult result;
  final ResolvedChartData Function(ChartWidgetSpec spec) resolvePreview;
  final Future<void> Function(List<ChartWidgetSpec> widgets) onAddToCurrentTab;
  final Future<void> Function(String name, List<ChartWidgetSpec> widgets)
  onCreateNewTab;

  static Future<void> show(
    BuildContext context, {
    required AiChartGenerationResult result,
    required ResolvedChartData Function(ChartWidgetSpec spec) resolvePreview,
    required Future<void> Function(List<ChartWidgetSpec> widgets)
    onAddToCurrentTab,
    required Future<void> Function(String name, List<ChartWidgetSpec> widgets)
    onCreateNewTab,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => AiChartPreviewSheet(
        result: result,
        resolvePreview: resolvePreview,
        onAddToCurrentTab: onAddToCurrentTab,
        onCreateNewTab: onCreateNewTab,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final showCreateTab =
        result.suggestedDashboardName != null || result.widgets.length > 1;
    final suggestedName = result.suggestedDashboardName ?? 'Painel IA';

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: tokens.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Prévia gerada pela IA',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Text(
                    result.modelUsed,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              result.assistantSummary,
              style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final spec in result.widgets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TelemetrySurface(
                        padding: const EdgeInsets.all(14),
                        borderRadius: 18,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              spec.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            if (spec.aiRationale != null) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                spec.aiRationale!,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            AutoChartRenderer(
                              data: resolvePreview(spec),
                              height: 155,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      'Ver JSON gerado',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                    children: <Widget>[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tokens.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: SelectableText(
                          result.rawJson,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: const Key('ai_preview_add_current_tab_button'),
                    onPressed: () async {
                      await onAddToCurrentTab(result.widgets);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    child: const Text('Adicionar à aba atual'),
                  ),
                ),
                if (showCreateTab) ...<Widget>[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('ai_preview_create_new_tab_button'),
                      onPressed: () async {
                        await onCreateNewTab(suggestedName, result.widgets);
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      child: const Text('Criar nova aba'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
