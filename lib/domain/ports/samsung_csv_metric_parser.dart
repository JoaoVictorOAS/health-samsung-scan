import 'package:health_samsung_scan/domain/entities/health_record.dart';

abstract interface class SamsungCsvMetricParser {
  String get streamName;

  bool canParse(String fileName);

  List<HealthRecord> parse(
    List<Map<String, String>> rows, {
    required String fileName,
  });
}
