import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/health_chart_metric_registry.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/infrastructure/ai/gemini_chart_spec_generator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const registry = HealthChartMetricRegistry();

  test(
    'sends x-goog-api-key header, omits key from URL, and parses JSON',
    () async {
      http.Request? captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, Object?>{
            'candidates': <Map<String, Object?>>[
              <String, Object?>{
                'content': <String, Object?>{
                  'parts': <Map<String, String>>[
                    <String, String>{
                      'text': jsonEncode(<String, Object?>{
                        'summary': 'Gráfico de passos gerado.',
                        'dashboard_name': null,
                        'widgets': <Map<String, Object?>>[
                          <String, Object?>{
                            'title': 'Passos 7 dias',
                            'chart_type': 'bar',
                            'metric_key': 'steps',
                            'time_range': 'last_7d',
                            'aggregation': 'sum',
                            'granularity': 'daily',
                            'span': 2,
                          },
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      final generator = GeminiChartSpecGenerator(client: mockClient);
      final result = await generator.generate(
        prompt: 'Quero meus passos dos últimos 7 dias',
        catalog: registry.all,
        availableRecordCountsByMetric: const <String, int>{'steps': 25},
        settings: const AiChartSettings(apiKey: 'unit-test-placeholder-key'),
      );

      expect(captured, isNotNull);
      expect(captured!.url.queryParameters, isEmpty);
      expect(captured!.headers['x-goog-api-key'], 'unit-test-placeholder-key');
      expect(result.modelUsed, 'gemini-3.8-flash');
      expect(result.widgets.single.metricKey, 'steps');
    },
  );

  test('falls back to secondary model on HTTP 503', () async {
    final requestedPaths = <String>[];
    final mockClient = MockClient((request) async {
      requestedPaths.add(request.url.path);
      if (requestedPaths.length == 1) {
        return http.Response('{"error": {"message": "overloaded"}}', 503);
      }
      return http.Response(
        jsonEncode(<String, Object?>{
          'candidates': <Map<String, Object?>>[
            <String, Object?>{
              'content': <String, Object?>{
                'parts': <Map<String, String>>[
                  <String, String>{
                    'text': jsonEncode(<String, Object?>{
                      'summary': 'Gerado no fallback.',
                      'widgets': <Map<String, Object?>>[
                        <String, Object?>{
                          'title': 'FC',
                          'chart_type': 'area',
                          'metric_key': 'heart_rate',
                          'time_range': 'last_7d',
                          'aggregation': 'avg',
                          'granularity': 'daily',
                          'span': 2,
                        },
                      ],
                    }),
                  },
                ],
              },
            },
          ],
        }),
        200,
      );
    });

    final generator = GeminiChartSpecGenerator(client: mockClient);
    final result = await generator.generate(
      prompt: 'Batimentos',
      catalog: registry.all,
      availableRecordCountsByMetric: const <String, int>{'heart_rate': 10},
      settings: const AiChartSettings(apiKey: 'unit-test-placeholder-key'),
    );

    expect(requestedPaths.length, 2);
    expect(requestedPaths[0], contains('gemini-3.8-flash'));
    expect(requestedPaths[1], contains('gemini-3.6-flash'));
    expect(result.modelUsed, 'gemini-3.6-flash');
  });

  test(
    'fails immediately without fallback on HTTP 401/403 auth error',
    () async {
      var attempts = 0;
      final mockClient = MockClient((request) async {
        attempts++;
        return http.Response('{"error": {"message": "API_KEY_INVALID"}}', 403);
      });

      final generator = GeminiChartSpecGenerator(client: mockClient);
      await expectLater(
        () => generator.generate(
          prompt: 'Batimentos',
          catalog: registry.all,
          availableRecordCountsByMetric: const <String, int>{},
          settings: const AiChartSettings(apiKey: 'bad-key'),
        ),
        throwsA(isA<AiGenerationException>()),
      );
      expect(attempts, 1);
    },
  );
}
