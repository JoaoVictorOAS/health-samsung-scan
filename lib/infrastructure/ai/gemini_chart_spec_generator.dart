import 'dart:async';
import 'dart:convert';

import 'package:health_samsung_scan/application/services/chart_spec_json_codec.dart';
import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/chart_spec_generator.dart';
import 'package:http/http.dart' as http;

class GeminiChartSpecGenerator implements ChartSpecGenerator {
  GeminiChartSpecGenerator({
    this._client,
    HealthChartMetricRegistry registry = const HealthChartMetricRegistry(),
    ChartSpecJsonCodec? codec,
    this._timeout = const Duration(seconds: 25),
  }) : _registry = registry,
       _codec = codec ?? ChartSpecJsonCodec(registry: registry);

  final http.Client? _client;
  final HealthChartMetricRegistry _registry;
  final ChartSpecJsonCodec _codec;
  final Duration _timeout;

  static const String _apiHost = 'generativelanguage.googleapis.com';

  @override
  Future<AiChartGenerationResult> generate({
    required String prompt,
    required List<ChartMetricDefinition> catalog,
    required Map<String, int> availableRecordCountsByMetric,
    required AiChartSettings settings,
  }) async {
    final apiKey = settings.apiKey.trim();
    if (apiKey.isEmpty) {
      throw const AiGenerationException(
        'Chave da API Gemini não configurada. Adicione sua chave nas configurações.',
      );
    }

    final models = _buildModelChain(settings.preferredModel);
    final payload = _buildRequestBody(
      prompt: prompt,
      catalog: catalog,
      availableRecordCountsByMetric: availableRecordCountsByMetric,
    );
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-goog-api-key': apiKey,
    };

    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    AiGenerationException? lastError;

    try {
      for (final model in models) {
        final uri = Uri.https(
          _apiHost,
          '/v1beta/models/$model:generateContent',
        );
        final attempt = await _invokeModel(
          client: client,
          uri: uri,
          headers: headers,
          payload: payload,
          prompt: prompt,
          model: model,
        );
        if (attempt.result != null) {
          return attempt.result!;
        }
        lastError = attempt.error;
        if (attempt.stopFallback) {
          throw attempt.error!;
        }
      }
    } finally {
      if (ownsClient) {
        client.close();
      }
    }

    throw lastError ??
        const AiGenerationException(
          'Não foi possível gerar gráficos com a API Gemini no momento.',
        );
  }

  List<String> _buildModelChain(String preferredModel) {
    final ordered = <String>[
      preferredModel.trim(),
      ...AiChartSettings.supportedModels,
    ];
    final unique = <String>[];
    for (final model in ordered) {
      if (model.isNotEmpty && !unique.contains(model)) {
        unique.add(model);
      }
    }
    return unique;
  }

  Future<_ModelAttemptResult> _invokeModel({
    required http.Client client,
    required Uri uri,
    required Map<String, String> headers,
    required String payload,
    required String prompt,
    required String model,
  }) async {
    final http.Response response;
    try {
      response = await client
          .post(uri, headers: headers, body: payload)
          .timeout(_timeout);
    } on TimeoutException catch (error) {
      return _ModelAttemptResult.retryable(
        AiGenerationException(
          'Tempo esgotado ao consultar o modelo $model. Tente novamente.',
          cause: error,
        ),
      );
    } catch (error) {
      return _ModelAttemptResult.retryable(
        AiGenerationException(
          'Falha de conexão com a API Gemini ($model). Verifique sua internet.',
          cause: error,
        ),
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _parseSuccessResponse(
        responseBody: response.body,
        prompt: prompt,
        model: model,
      );
    }

    return _classifyHttpError(
      statusCode: response.statusCode,
      body: response.body,
      model: model,
    );
  }

  _ModelAttemptResult _parseSuccessResponse({
    required String responseBody,
    required String prompt,
    required String model,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(responseBody);
    } on FormatException catch (error) {
      return _ModelAttemptResult.fatal(
        AiGenerationException(
          'A API Gemini retornou uma resposta inválida.',
          cause: error,
        ),
      );
    }

    final text = _extractCandidateText(decoded);
    if (text == null || text.trim().isEmpty) {
      return _ModelAttemptResult.retryable(
        AiGenerationException(
          'O modelo $model não retornou conteúdo JSON para o seu pedido.',
        ),
      );
    }

    try {
      final result = _codec.decodeAiResponse(
        text,
        prompt: prompt,
        modelUsed: model,
      );
      return _ModelAttemptResult.success(result);
    } on ChartSpecValidationException catch (error) {
      return _ModelAttemptResult.fatal(
        AiGenerationException(error.message, cause: error),
      );
    }
  }

  _ModelAttemptResult _classifyHttpError({
    required int statusCode,
    required String body,
    required String model,
  }) {
    final upperBody = body.toUpperCase();
    final isAuthError =
        statusCode == 401 ||
        statusCode == 403 ||
        (statusCode == 400 &&
            (upperBody.contains('API_KEY_INVALID') ||
                upperBody.contains('API KEY') ||
                upperBody.contains('INVALID_ARGUMENT') &&
                    upperBody.contains('KEY')));

    if (isAuthError) {
      return const _ModelAttemptResult.fatal(
        AiGenerationException(
          'Chave da API Gemini inválida ou sem permissão. Verifique sua chave em Google AI Studio.',
        ),
      );
    }

    if (statusCode == 429) {
      return _ModelAttemptResult.retryable(
        AiGenerationException(
          'Limite de uso temporário atingido no modelo $model. Tente novamente em instantes.',
        ),
      );
    }

    if (statusCode == 404 || statusCode >= 500) {
      return _ModelAttemptResult.retryable(
        AiGenerationException(
          'Modelo $model indisponível no momento (HTTP $statusCode).',
        ),
      );
    }

    return _ModelAttemptResult.fatal(
      AiGenerationException(
        'Erro ao consultar a API Gemini (HTTP $statusCode).',
      ),
    );
  }

  String? _extractCandidateText(Object? decoded) {
    if (decoded is! Map<Object?, Object?>) {
      return null;
    }
    final candidates = decoded['candidates'];
    if (candidates is! List<Object?> || candidates.isEmpty) {
      return null;
    }
    final firstCandidate = candidates.first;
    if (firstCandidate is! Map<Object?, Object?>) {
      return null;
    }
    final content = firstCandidate['content'];
    if (content is! Map<Object?, Object?>) {
      return null;
    }
    final parts = content['parts'];
    if (parts is! List<Object?> || parts.isEmpty) {
      return null;
    }
    for (final part in parts) {
      if (part is Map<Object?, Object?>) {
        final text = part['text'];
        if (text is String && text.trim().isNotEmpty) {
          return text;
        }
      }
    }
    return null;
  }

  String _buildRequestBody({
    required String prompt,
    required List<ChartMetricDefinition> catalog,
    required Map<String, int> availableRecordCountsByMetric,
  }) {
    final catalogJson = catalog.isEmpty
        ? _registry.exportCatalogPromptJson()
        : jsonEncode(catalog.map((m) => m.toCatalogJson()).toList());
    final countsJson = jsonEncode(availableRecordCountsByMetric);

    final systemText =
        'Você é um especialista em visualização de dados de saúde (Samsung Health / Health Connect).\n'
        'Converta o pedido do usuário em português em especificações JSON válidas para gráficos.\n'
        'REGRAS ESTRITAS:\n'
        '1. Use APENAS chaves de métrica presentes no catálogo abaixo.\n'
        '2. Use APENAS chart_type compatível com a métrica escolhida.\n'
        '3. Escreva title, subtitle, summary, dashboard_name e rationale em português do Brasil.\n'
        '4. Gere de 1 a 4 widgets quando o usuário pedir um painel; se pedir um gráfico específico, gere apenas 1.\n'
        '5. Priorize métricas que já possuem registros disponíveis quando o pedido for aberto.\n'
        '6. Use span=2 para séries temporais ricas (linha/área/barras) e span=1 para rosca, pizza, gauge ou KPI.\n'
        '7. Retorne null em campos opcionais não aplicáveis (não invente chaves fora do schema).\n'
        'CATÁLOGO DE MÉTRICAS:\n$catalogJson\n'
        'REGISTROS DISPONÍVEIS POR MÉTRICA:\n$countsJson';

    final body = <String, Object?>{
      'systemInstruction': <String, Object?>{
        'parts': <Map<String, String>>[
          <String, String>{'text': systemText},
        ],
      },
      'contents': <Map<String, Object?>>[
        <String, Object?>{
          'role': 'user',
          'parts': <Map<String, String>>[
            <String, String>{'text': prompt},
          ],
        },
      ],
      'generationConfig': <String, Object?>{
        'temperature': 0.2,
        'responseMimeType': 'application/json',
        'responseSchema': _buildResponseSchema(catalog),
      },
    };
    return jsonEncode(body);
  }

  Map<String, Object?> _buildResponseSchema(
    List<ChartMetricDefinition> catalog,
  ) {
    final metricKeys = catalog.isEmpty
        ? _registry.allKeys
        : catalog.map((c) => c.key).toList(growable: false);
    final chartTypes = ChartVisualType.values
        .map((e) => e.key)
        .toList(growable: false);
    final timeRanges = ChartTimeRange.values
        .map((e) => e.key)
        .toList(growable: false);
    final aggregations = ChartAggregation.values
        .map((e) => e.key)
        .toList(growable: false);
    final granularities = ChartGranularity.values
        .map((e) => e.key)
        .toList(growable: false);

    return <String, Object?>{
      'type': 'OBJECT',
      'properties': <String, Object?>{
        'summary': <String, Object?>{
          'type': 'STRING',
          'description':
              'Resumo curto em português explicando os gráficos gerados.',
        },
        'dashboard_name': <String, Object?>{
          'type': 'STRING',
          'nullable': true,
          'description':
              'Nome sugerido caso o usuário peça uma nova aba/painel.',
        },
        'widgets': <String, Object?>{
          'type': 'ARRAY',
          'items': <String, Object?>{
            'type': 'OBJECT',
            'properties': <String, Object?>{
              'title': <String, Object?>{'type': 'STRING'},
              'subtitle': <String, Object?>{'type': 'STRING', 'nullable': true},
              'chart_type': <String, Object?>{
                'type': 'STRING',
                'enum': chartTypes,
              },
              'metric_key': <String, Object?>{
                'type': 'STRING',
                'enum': metricKeys,
              },
              'secondary_metric_key': <String, Object?>{
                'type': 'STRING',
                'nullable': true,
                'enum': metricKeys,
              },
              'time_range': <String, Object?>{
                'type': 'STRING',
                'enum': timeRanges,
              },
              'aggregation': <String, Object?>{
                'type': 'STRING',
                'enum': aggregations,
              },
              'granularity': <String, Object?>{
                'type': 'STRING',
                'enum': granularities,
              },
              'span': <String, Object?>{'type': 'INTEGER'},
              'goal_value': <String, Object?>{
                'type': 'NUMBER',
                'nullable': true,
              },
              'color_hex': <String, Object?>{
                'type': 'STRING',
                'nullable': true,
              },
              'rationale': <String, Object?>{
                'type': 'STRING',
                'nullable': true,
              },
            },
            'required': <String>[
              'title',
              'chart_type',
              'metric_key',
              'time_range',
              'aggregation',
              'granularity',
              'span',
            ],
          },
        },
      },
      'required': <String>['summary', 'widgets'],
    };
  }
}

class _ModelAttemptResult {
  const _ModelAttemptResult._({
    this.result,
    this.error,
    required this.stopFallback,
  });

  const _ModelAttemptResult.success(AiChartGenerationResult value)
    : this._(result: value, stopFallback: true);

  const _ModelAttemptResult.retryable(AiGenerationException failure)
    : this._(error: failure, stopFallback: false);

  const _ModelAttemptResult.fatal(AiGenerationException failure)
    : this._(error: failure, stopFallback: true);

  final AiChartGenerationResult? result;
  final AiGenerationException? error;
  final bool stopFallback;
}
