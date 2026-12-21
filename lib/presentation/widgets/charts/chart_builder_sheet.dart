import 'package:flutter/services.dart';
import 'package:health_samsung_scan/application/services/chart_spec_json_codec.dart';
import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/theme/chart_palette.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/auto_chart_renderer.dart';
import 'package:material_ui/material_ui.dart';

class ChartBuilderSheet extends StatefulWidget {
  const ChartBuilderSheet({
    super.key,
    required this.registry,
    required this.codec,
    required this.resolvePreview,
    required this.onSave,
    this.initialSpec,
    this.initialJsonMode = false,
  });

  final HealthChartMetricRegistry registry;
  final ChartSpecJsonCodec codec;
  final ResolvedChartData Function(ChartWidgetSpec spec) resolvePreview;
  final Future<void> Function(ChartWidgetSpec spec) onSave;
  final ChartWidgetSpec? initialSpec;
  final bool initialJsonMode;

  static Future<void> show(
    BuildContext context, {
    required HealthChartMetricRegistry registry,
    required ChartSpecJsonCodec codec,
    required ResolvedChartData Function(ChartWidgetSpec spec) resolvePreview,
    required Future<void> Function(ChartWidgetSpec spec) onSave,
    ChartWidgetSpec? initialSpec,
    bool initialJsonMode = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ChartBuilderSheet(
        registry: registry,
        codec: codec,
        resolvePreview: resolvePreview,
        onSave: onSave,
        initialSpec: initialSpec,
        initialJsonMode: initialJsonMode,
      ),
    );
  }

  @override
  State<ChartBuilderSheet> createState() => _ChartBuilderSheetState();
}

class _ChartBuilderSheetState extends State<ChartBuilderSheet> {
  late ChartWidgetSpec _spec;
  late final TextEditingController _titleController;
  late final TextEditingController _goalController;
  late final TextEditingController _jsonController;
  late bool _isJsonMode;
  String? _validationError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _spec =
        widget.initialSpec ??
        ChartWidgetSpec(
          id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
          title: 'Evolução de Passos',
          chartType: ChartVisualType.bar,
          metricKey: 'steps',
          timeRange: ChartTimeRange.last7Days,
          aggregation: ChartAggregation.sum,
          granularity: ChartGranularity.daily,
          span: ChartLayoutSpan.full,
          goalValue: 10000,
        );
    _isJsonMode = widget.initialJsonMode;
    _titleController = TextEditingController(text: _spec.title);
    _goalController = TextEditingController(
      text: _spec.goalValue != null ? _formatGoalInput(_spec.goalValue!) : '',
    );
    _jsonController = TextEditingController(
      text: widget.codec.encodeSpec(_spec),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _goalController.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  String _formatGoalInput(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 4, 18, 18 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.initialSpec == null
                        ? 'Novo Gráfico'
                        : 'Editar Gráfico',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                SegmentedButton<bool>(
                  segments: const <ButtonSegment<bool>>[
                    ButtonSegment<bool>(value: false, label: Text('Visual')),
                    ButtonSegment<bool>(value: true, label: Text('JSON')),
                  ],
                  selected: <bool>{_isJsonMode},
                  onSelectionChanged: (selection) {
                    _switchMode(selection.first);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_validationError != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _validationError!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Flexible(
              child: SingleChildScrollView(
                child: _isJsonMode
                    ? _buildJsonEditor(tokens)
                    : _buildVisualEditor(tokens),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('chart_builder_save_button'),
              onPressed: _isSaving ? null : _handleSave,
              child: Text(
                widget.initialSpec == null
                    ? 'Adicionar ao Painel'
                    : 'Salvar Alterações',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualEditor(AppTelemetryColors tokens) {
    final definition =
        widget.registry.findByKey(_spec.metricKey) ?? widget.registry.all.first;
    final previewData = widget.resolvePreview(_spec);
    final secondaryOptions = widget.registry.all
        .where(
          (m) =>
              !m.isCategorical &&
              m.key != definition.key &&
              m.key != 'blood_pressure',
        )
        .toList();
    final canHaveSecondary =
        !definition.isCategorical &&
        definition.key != 'blood_pressure' &&
        (_spec.chartType == ChartVisualType.bar ||
            _spec.chartType == ChartVisualType.line ||
            _spec.chartType == ChartVisualType.area);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tokens.canvas,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tokens.hairline),
          ),
          child: AutoChartRenderer(data: previewData, height: 150),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('chart_builder_title_field'),
          controller: _titleController,
          decoration: const InputDecoration(labelText: 'Título do gráfico'),
          onChanged: (value) {
            setState(() {
              _spec = _spec.copyWith(title: value);
              _validationError = null;
            });
          },
        ),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Métrica de saúde'),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: definition.key,
              isDense: true,
              isExpanded: true,
              items: widget.registry.all
                  .map(
                    (metric) => DropdownMenuItem<String>(
                      value: metric.key,
                      child: Text('${metric.name} (${metric.unit})'),
                    ),
                  )
                  .toList(),
              onChanged: (key) {
                if (key == null) return;
                _onMetricChanged(key);
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          definition.description,
          style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
        ),
        const SizedBox(height: 12),
        Text(
          'Tipo de visualização',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: definition.supportedChartTypes
              .map(
                (type) => ChoiceChip(
                  label: Text(type.label),
                  selected: _spec.chartType == type,
                  onSelected: (_) {
                    setState(() {
                      _spec = widget.registry.validateAndNormalize(
                        _spec.copyWith(chartType: type),
                      );
                      _syncGoalController();
                    });
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Período'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ChartTimeRange>(
                    value: _spec.timeRange,
                    isDense: true,
                    isExpanded: true,
                    items: ChartTimeRange.values
                        .map(
                          (range) => DropdownMenuItem<ChartTimeRange>(
                            value: range,
                            child: Text(range.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(
                          () => _spec = _spec.copyWith(timeRange: value),
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Largura'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ChartLayoutSpan>(
                    value: _spec.span,
                    isDense: true,
                    isExpanded: true,
                    items: ChartLayoutSpan.values
                        .map(
                          (span) => DropdownMenuItem<ChartLayoutSpan>(
                            value: span,
                            child: Text(span.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _spec = _spec.copyWith(span: value));
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!definition.isCategorical)
          Row(
            children: <Widget>[
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Agregação'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<ChartAggregation>(
                      value: _spec.aggregation,
                      isDense: true,
                      isExpanded: true,
                      items: ChartAggregation.values
                          .map(
                            (agg) => DropdownMenuItem<ChartAggregation>(
                              value: agg,
                              child: Text(agg.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(
                            () => _spec = _spec.copyWith(aggregation: value),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Granularidade'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<ChartGranularity>(
                      value: _spec.granularity,
                      isDense: true,
                      isExpanded: true,
                      items: ChartGranularity.values
                          .where((g) => g != ChartGranularity.category)
                          .map(
                            (g) => DropdownMenuItem<ChartGranularity>(
                              value: g,
                              child: Text(g.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(
                            () => _spec = _spec.copyWith(granularity: value),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (canHaveSecondary) ...<Widget>[
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Segunda série opcional (comparar)',
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                value:
                    secondaryOptions.any(
                      (m) => m.key == _spec.secondaryMetricKey,
                    )
                    ? _spec.secondaryMetricKey
                    : null,
                isDense: true,
                isExpanded: true,
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Nenhuma'),
                  ),
                  ...secondaryOptions.map(
                    (metric) => DropdownMenuItem<String?>(
                      value: metric.key,
                      child: Text(metric.name),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _spec = _spec.copyWith(
                      secondaryMetricKey: value,
                      clearSecondaryMetric: value == null,
                    );
                  });
                },
              ),
            ),
          ),
        ],
        if (!definition.isCategorical) ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            controller: _goalController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Meta de referência opcional (${definition.unit})',
              hintText: 'Ex: 10000',
            ),
            onChanged: (raw) {
              final parsed = double.tryParse(raw.replaceAll(',', '.').trim());
              setState(() {
                if (parsed != null && parsed > 0) {
                  _spec = _spec.copyWith(goalValue: parsed);
                } else {
                  _spec = _spec.copyWith(clearGoalValue: true);
                }
              });
            },
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Cor da série',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            ChoiceChip(
              label: const Text('Automática'),
              selected: _spec.colorHex == null,
              onSelected: (_) {
                setState(() => _spec = _spec.copyWith(clearColorHex: true));
              },
            ),
            for (final hex in ChartPaletteResolver.presetHexSwatches())
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  setState(() => _spec = _spec.copyWith(colorHex: hex));
                },
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: ChartPaletteResolver.parseHexColor(hex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _spec.colorHex == hex
                          ? tokens.textPrimary
                          : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildJsonEditor(AppTelemetryColors tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Especificação JSON declarativa. Edite os campos e clique em "Aplicar JSON" para validar e atualizar o preview visual.',
          style: TextStyle(fontSize: 12, color: tokens.textSecondary),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('chart_builder_json_field'),
          controller: _jsonController,
          maxLines: 14,
          minLines: 8,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            color: tokens.textPrimary,
          ),
          decoration: const InputDecoration(
            alignLabelWithHint: true,
            labelText: 'JSON do gráfico',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _copyJson,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copiar JSON'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('chart_builder_apply_json_button'),
                onPressed: _applyJsonToSpec,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Aplicar JSON'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _onMetricChanged(String key) {
    final nextDef = widget.registry.findByKey(key);
    if (nextDef == null) return;
    final previousDef = widget.registry.findByKey(_spec.metricKey);
    final shouldUpdateTitle =
        _titleController.text.trim().isEmpty ||
        _titleController.text.trim() == previousDef?.name;

    final updated = widget.registry.validateAndNormalize(
      _spec.copyWith(
        metricKey: nextDef.key,
        title: shouldUpdateTitle ? nextDef.name : _spec.title,
        chartType: nextDef.supportedChartTypes.contains(_spec.chartType)
            ? _spec.chartType
            : nextDef.defaultChartType,
        aggregation: nextDef.defaultAggregation,
        granularity: nextDef.defaultGranularity,
        goalValue: nextDef.defaultGoalValue,
        clearGoalValue: nextDef.defaultGoalValue == null,
        clearSecondaryMetric: true,
      ),
    );
    setState(() {
      _spec = updated;
      if (shouldUpdateTitle) {
        _titleController.text = updated.title;
      }
      _syncGoalController();
      _validationError = null;
    });
  }

  void _syncGoalController() {
    _goalController.text = _spec.goalValue != null
        ? _formatGoalInput(_spec.goalValue!)
        : '';
  }

  void _switchMode(bool jsonMode) {
    if (jsonMode == _isJsonMode) return;
    if (jsonMode) {
      _jsonController.text = widget.codec.encodeSpec(
        _spec.copyWith(title: _titleController.text.trim()),
      );
      setState(() {
        _isJsonMode = true;
        _validationError = null;
      });
      return;
    }

    if (_applyJsonToSpec(silentSuccess: true)) {
      setState(() => _isJsonMode = false);
    }
  }

  bool _applyJsonToSpec({bool silentSuccess = false}) {
    try {
      final parsed = widget.codec.decodeSingleSpec(
        _jsonController.text,
        fallbackId: _spec.id,
        createdByAi: _spec.createdByAi,
      );
      setState(() {
        _spec = parsed.copyWith(id: _spec.id);
        _titleController.text = _spec.title;
        _syncGoalController();
        _validationError = null;
      });
      if (!silentSuccess && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('JSON validado e aplicado.')),
        );
      }
      return true;
    } on ChartSpecValidationException catch (error) {
      setState(() => _validationError = error.message);
      return false;
    }
  }

  Future<void> _copyJson() async {
    await Clipboard.setData(ClipboardData(text: _jsonController.text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('JSON copiado.')));
    }
  }

  Future<void> _handleSave() async {
    if (_isJsonMode && !_applyJsonToSpec(silentSuccess: true)) {
      return;
    }
    try {
      final validated = widget.registry.validateAndNormalize(
        _spec.copyWith(title: _titleController.text),
      );
      setState(() {
        _isSaving = true;
        _validationError = null;
      });
      await widget.onSave(validated);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on ChartSpecValidationException catch (error) {
      setState(() => _validationError = error.message);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
