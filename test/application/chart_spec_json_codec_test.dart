import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/chart_spec_json_codec.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';

void main() {
  const codec = ChartSpecJsonCodec();

  test('encodeSpec and decodeSingleSpec round-trip cleanly', () {
    const spec = ChartWidgetSpec(
      id: 'spec_1',
      title: 'Batimentos 7 dias',
      subtitle: 'Média diária',
      chartType: ChartVisualType.area,
      metricKey: 'heart_rate',
      timeRange: ChartTimeRange.last7Days,
      aggregation: ChartAggregation.avg,
      granularity: ChartGranularity.daily,
      span: ChartLayoutSpan.full,
      colorHex: '#F04438',
    );
    final encoded = codec.encodeSpec(spec);
    final decoded = codec.decodeSingleSpec(encoded);
    expect(decoded, spec);
  });

  test('decodeAiResponse strips markdown fences and validates widgets', () {
    const fenced = '''
```json
{
  "summary": "Painel de cardio e sono pronto.",
  "dashboard_name": "Cardio & Sono",
  "widgets": [
    {
      "title": "Zonas de FC",
      "chart_type": "donut",
      "metric_key": "hr_zones",
      "time_range": "last_14d",
      "aggregation": "count",
      "granularity": "category",
      "span": 1,
      "rationale": "Mostra distribuição por faixa."
    }
  ]
}
```
''';
    final result = codec.decodeAiResponse(
      fenced,
      prompt: 'Quero zonas de cardio',
      modelUsed: 'gemini-3.8-flash',
    );
    expect(result.assistantSummary, 'Painel de cardio e sono pronto.');
    expect(result.suggestedDashboardName, 'Cardio & Sono');
    expect(result.widgets.length, 1);
    expect(result.widgets.first.createdByAi, isTrue);
    expect(result.widgets.first.aiPrompt, 'Quero zonas de cardio');
    expect(result.widgets.first.chartType, ChartVisualType.donut);
  });

  test('decodeSingleSpec rejects malformed JSON and invalid widgets', () {
    expect(
      () => codec.decodeSingleSpec('{not valid json'),
      throwsA(isA<ChartSpecValidationException>()),
    );
    expect(
      () => codec.decodeSingleSpec('{"foo": "bar"}'),
      throwsA(isA<ChartSpecValidationException>()),
    );
    expect(
      () => codec.decodeAiResponse(
        '{"summary": "vazio", "widgets": []}',
        prompt: 'teste',
        modelUsed: 'gemini-3.8-flash',
      ),
      throwsA(isA<ChartSpecValidationException>()),
    );
  });
}
