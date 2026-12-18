import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';

void main() {
  group('SamsungTimestampParser', () {
    const parser = SamsungTimestampParser();

    test('parses epoch milliseconds in UTC', () {
      final parsed = parser.parseUtc('1765787400000');
      expect(parsed, isNotNull);
      expect(parsed!.isUtc, isTrue);
      expect(parsed.millisecondsSinceEpoch, 1765787400000);
    });

    test('parses naive Samsung datetime string as UTC', () {
      final parsed = parser.parseUtc('2026-12-15 08:30:45.123');
      expect(parsed, DateTime.utc(2026, 12, 15, 8, 30, 45, 123));
    });

    test('parses ISO-8601 string with explicit offset into UTC', () {
      final parsed = parser.parseUtc('2026-12-15T05:30:00-03:00');
      expect(parsed, DateTime.utc(2026, 12, 15, 8, 30));
    });

    test('parses date-only string as midnight UTC', () {
      final parsed = parser.parseUtc('2026-12-15');
      expect(parsed, DateTime.utc(2026, 12, 15));
    });

    test('parses Samsung time_offset strings to minutes', () {
      expect(parser.parseTimeOffsetMinutes('UTC-0300'), -180);
      expect(parser.parseTimeOffsetMinutes('UTC+02:30'), 150);
      expect(parser.parseTimeOffsetMinutes('invalid'), isNull);
    });
  });

  group('SamsungCsvTableReader', () {
    const reader = SamsungCsvTableReader();

    test(
      'skips Samsung metadata line 1, strips BOM, and trims trailing commas',
      () {
        const csv =
            '\uFEFFcom.samsung.shealth.tracker.heart_rate,1,3,0\n'
            'start_time,end_time,heart_rate,time_offset,\n'
            '2026-12-15 10:00:00.000,2026-12-15 10:01:00.000,72.0,UTC-0300,\n'
            '\n'
            '2026-12-15 10:10:00.000,2026-12-15 10:11:00.000,76.0,UTC-0300,\n';

        final rows = reader.readRows(csv);
        expect(rows, hasLength(2));
        expect(
          rows.first.keys,
          containsAll(<String>[
            'start_time',
            'end_time',
            'heart_rate',
            'time_offset',
          ]),
        );
        expect(rows.first['heart_rate'], '72.0');
        expect(rows.last['heart_rate'], '76.0');
      },
    );

    test('parses RFC 4180 quoted values with commas and escaped quotes', () {
      const csv =
          'name,note,score\n'
          '"Corrida, manhã","Ritmo ""forte""",91\n';

      final rows = reader.readRows(csv);
      expect(rows, hasLength(1));
      expect(rows.first['name'], 'Corrida, manhã');
      expect(rows.first['note'], 'Ritmo "forte"');
      expect(rows.first['score'], '91');
    });

    test('returns empty list for blank content', () {
      expect(reader.readRows('   \r\n  '), isEmpty);
    });
  });
}
