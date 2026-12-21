import 'dart:convert';

import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';

class ChartSpecJsonCodec {
  const ChartSpecJsonCodec({
    this._registry = const HealthChartMetricRegistry(),
  });

  final HealthChartMetricRegistry _registry;

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  String encodeSpec(ChartWidgetSpec spec) {
    return _prettyEncoder.convert(spec.toJson());
  }

  ChartWidgetSpec decodeSingleSpec(
    String rawJson, {
    String? fallbackId,
    bool createdByAi = false,
  }) {
    final decoded = _decodeJsonMap(rawJson);
    final candidateMap = _extractSingleWidgetMap(decoded);
    if (candidateMap == null) {
      throw const ChartSpecValidationException(
        'JSON inválido: informe um objeto de gráfico com "title" e "metric_key".',
      );
    }

    final generatedId =
        fallbackId ?? 'custom_${DateTime.now().microsecondsSinceEpoch}';
    final parsed = ChartWidgetSpec.fromJson(
      candidateMap,
      fallbackId: generatedId,
      defaultCreatedByAi: createdByAi,
    );
    if (parsed == null) {
      throw const ChartSpecValidationException(
        'Não foi possível ler o gráfico a partir do JSON. Verifique os campos "metric_key" e "title".',
      );
    }
    return _registry.validateAndNormalize(parsed);
  }

  AiChartGenerationResult decodeAiResponse(
    String rawJson, {
    required String prompt,
    required String modelUsed,
  }) {
    final cleaned = _stripCodeFences(rawJson);
    final decoded = _decodeJsonMap(cleaned);
    final rawWidgets = decoded['widgets'];
    final widgetMaps = <Map<String, Object?>>[];

    if (rawWidgets is List<Object?>) {
      for (final item in rawWidgets) {
        final map = _asStringObjectMap(item);
        if (map != null) {
          widgetMaps.add(map);
        }
      }
    } else if (decoded.containsKey('metric_key') ||
        decoded.containsKey('metric')) {
      widgetMaps.add(decoded);
    }

    if (widgetMaps.isEmpty) {
      throw const ChartSpecValidationException(
        'A IA não retornou nenhuma especificação de gráfico válida.',
      );
    }

    final baseTimestamp = DateTime.now().microsecondsSinceEpoch;
    final validatedWidgets = <ChartWidgetSpec>[];
    for (var i = 0; i < widgetMaps.length; i++) {
      final candidate = ChartWidgetSpec.fromJson(
        widgetMaps[i],
        fallbackId: 'ai_${baseTimestamp}_$i',
        defaultCreatedByAi: true,
      );
      if (candidate == null) {
        continue;
      }
      final enriched = candidate.copyWith(
        id: 'ai_${baseTimestamp}_$i',
        createdByAi: true,
        aiPrompt: prompt.trim(),
        order: i,
      );
      validatedWidgets.add(_registry.validateAndNormalize(enriched));
    }

    if (validatedWidgets.isEmpty) {
      throw const ChartSpecValidationException(
        'Os gráficos sugeridos pela IA não passaram na validação do catálogo.',
      );
    }

    final summaryRaw = decoded['summary'];
    final summary = summaryRaw is String && summaryRaw.trim().isNotEmpty
        ? summaryRaw.trim()
        : '${validatedWidgets.length} gráfico(s) gerado(s) com base no seu pedido.';
    final dashboardNameRaw = decoded['dashboard_name'];
    final suggestedDashboardName =
        dashboardNameRaw is String && dashboardNameRaw.trim().isNotEmpty
        ? dashboardNameRaw.trim()
        : null;

    return AiChartGenerationResult(
      widgets: validatedWidgets,
      suggestedDashboardName: suggestedDashboardName,
      assistantSummary: summary,
      modelUsed: modelUsed,
      rawJson: _prettyEncoder.convert(decoded),
    );
  }

  Map<String, Object?> _decodeJsonMap(String rawJson) {
    final cleaned = _stripCodeFences(rawJson);
    if (cleaned.isEmpty) {
      throw const ChartSpecValidationException('O conteúdo JSON está vazio.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(cleaned);
    } on FormatException catch (error) {
      throw ChartSpecValidationException(
        'JSON malformado: ${error.message}',
        cause: error,
      );
    }
    final map = _asStringObjectMap(decoded);
    if (map == null) {
      throw const ChartSpecValidationException(
        'O JSON precisa ser um objeto ({ ... }).',
      );
    }
    return map;
  }

  Map<String, Object?>? _extractSingleWidgetMap(Map<String, Object?> decoded) {
    if (decoded.containsKey('metric_key') || decoded.containsKey('metric')) {
      return decoded;
    }
    final nested = _asStringObjectMap(decoded['widget']);
    if (nested != null) {
      return nested;
    }
    final list = decoded['widgets'];
    if (list is List<Object?> && list.length == 1) {
      return _asStringObjectMap(list.first);
    }
    return null;
  }

  String _stripCodeFences(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('```')) {
      return trimmed;
    }
    final firstNewline = trimmed.indexOf('\n');
    if (firstNewline == -1) {
      return trimmed;
    }
    final withoutOpening = trimmed.substring(firstNewline + 1);
    final closingIndex = withoutOpening.lastIndexOf('```');
    if (closingIndex == -1) {
      return withoutOpening.trim();
    }
    return withoutOpening.substring(0, closingIndex).trim();
  }

  Map<String, Object?>? _asStringObjectMap(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final result = <String, Object?>{};
    for (final entry in raw.entries) {
      if (entry.key is String) {
        result[entry.key as String] = entry.value;
      }
    }
    return result;
  }
}
