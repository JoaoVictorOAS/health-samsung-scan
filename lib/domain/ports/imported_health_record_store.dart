import 'package:health_samsung_scan/domain/entities/health_record.dart';

abstract interface class ImportedHealthRecordStore {
  List<HealthRecord> get records;

  void replaceAll(List<HealthRecord> records);

  void clear();
}
