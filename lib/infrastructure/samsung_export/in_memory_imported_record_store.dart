import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';

class InMemoryImportedRecordStore implements ImportedHealthRecordStore {
  List<HealthRecord> _records = const <HealthRecord>[];

  @override
  List<HealthRecord> get records => _records;

  @override
  void replaceAll(List<HealthRecord> records) {
    _records = List<HealthRecord>.unmodifiable(records);
  }

  @override
  void clear() {
    _records = const <HealthRecord>[];
  }
}
