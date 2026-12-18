enum SyncRunStatus {
  success('success', 'Concluído'),
  partialSuccess('partial_success', 'Parcial'),
  failed('failed', 'Falha'),
  skipped('skipped', 'Ignorado');

  const SyncRunStatus(this.key, this.displayLabel);

  final String key;
  final String displayLabel;

  static SyncRunStatus fromKey(String key) {
    for (final value in SyncRunStatus.values) {
      if (value.key == key) {
        return value;
      }
    }
    return SyncRunStatus.failed;
  }
}

class SyncRunResult {
  SyncRunResult({
    required this.runId,
    required DateTime executedAt,
    required this.status,
    required this.trigger,
    required this.recordCount,
    required List<String> uploadedFiles,
    required List<String> sourcesUsed,
    required this.message,
  }) : executedAt = executedAt.toUtc(),
       uploadedFiles = List<String>.unmodifiable(uploadedFiles),
       sourcesUsed = List<String>.unmodifiable(sourcesUsed);

  final String runId;
  final DateTime executedAt;
  final SyncRunStatus status;
  final String trigger;
  final int recordCount;
  final List<String> uploadedFiles;
  final List<String> sourcesUsed;
  final String message;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'run_id': runId,
      'executed_at_utc': executedAt.toIso8601String(),
      'status': status.key,
      'trigger': trigger,
      'record_count': recordCount,
      'uploaded_files': uploadedFiles,
      'sources_used': sourcesUsed,
      'message': message,
    };
  }

  static SyncRunResult? fromJson(Map<String, Object?> json) {
    final runId = json['run_id'];
    final executedAtRaw = json['executed_at_utc'];
    final statusRaw = json['status'];
    final trigger = json['trigger'];
    final recordCount = json['record_count'];
    final message = json['message'];

    if (runId is! String ||
        executedAtRaw is! String ||
        statusRaw is! String ||
        trigger is! String ||
        recordCount is! int ||
        message is! String) {
      return null;
    }

    final executedAt = DateTime.tryParse(executedAtRaw);
    if (executedAt == null) {
      return null;
    }

    return SyncRunResult(
      runId: runId,
      executedAt: executedAt.toUtc(),
      status: SyncRunStatus.fromKey(statusRaw),
      trigger: trigger,
      recordCount: recordCount,
      uploadedFiles: _stringList(json['uploaded_files']),
      sourcesUsed: _stringList(json['sources_used']),
      message: message,
    );
  }

  static List<String> _stringList(Object? value) {
    if (value is! List<Object?>) {
      return const <String>[];
    }
    return value.whereType<String>().toList();
  }
}
