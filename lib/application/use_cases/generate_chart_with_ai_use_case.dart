import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/chart_spec_generator.dart';

class GenerateChartWithAiUseCase {
  const GenerateChartWithAiUseCase({
    required this._generator,
    this._registry = const HealthChartMetricRegistry(),
  });

  final ChartSpecGenerator _generator;
  final HealthChartMetricRegistry _registry;

  Future<AiChartGenerationResult> execute({
    required String prompt,
    required List<HealthRecord> availableRecords,
    required AiChartSettings settings,
  }) async {
    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      throw const AiGenerationException(
        'Descreva o gráfico ou painel que você deseja criar.',
      );
    }

    if (!settings.isConfigured) {
      throw const AiGenerationException(
        'Configure sua chave da API Gemini antes de gerar gráficos com IA.',
      );
    }

    final counts = _registry.countAvailableRecordsByMetric(availableRecords);
    final result = await _generator.generate(
      prompt: trimmedPrompt,
      catalog: _registry.all,
      availableRecordCountsByMetric: counts,
      settings: settings,
    );

    final validated = result.widgets
        .map(_registry.validateAndNormalize)
        .toList(growable: false);
    if (validated.isEmpty) {
      throw const ChartSpecValidationException(
        'A IA não retornou gráficos válidos para o catálogo atual.',
      );
    }

    return AiChartGenerationResult(
      widgets: validated,
      suggestedDashboardName: result.suggestedDashboardName,
      assistantSummary: result.assistantSummary,
      modelUsed: result.modelUsed,
      rawJson: result.rawJson,
    );
  }
}
