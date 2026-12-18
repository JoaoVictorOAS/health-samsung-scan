import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';

abstract interface class SyncHistoryStore {
  Future<List<SyncRunResult>> loadHistory();

  Future<void> append(SyncRunResult result);

  Future<void> clear();
}
