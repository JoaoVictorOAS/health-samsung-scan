import 'package:health_samsung_scan/domain/entities/health_record.dart';

class HealthRecordDeduplicator {
  const HealthRecordDeduplicator();

  List<HealthRecord> deduplicate(List<HealthRecord> records) {
    if (records.isEmpty) {
      return const <HealthRecord>[];
    }

    final byKey = <String, HealthRecord>{};
    for (final record in records) {
      final key = record.deduplicationKey;
      final existing = byKey[key];
      if (existing == null || _shouldReplace(existing, record)) {
        byKey[key] = record;
      }
    }

    final deduplicated = byKey.values.toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    return deduplicated;
  }

  bool _shouldReplace(HealthRecord existing, HealthRecord candidate) {
    final existingRichness = _metadataScore(existing);
    final candidateRichness = _metadataScore(candidate);
    return candidateRichness > existingRichness;
  }

  int _metadataScore(HealthRecord record) {
    var score = record.metadata.length;
    if (record.deviceName != null && record.deviceName!.isNotEmpty) {
      score += 2;
    }
    return score;
  }
}
