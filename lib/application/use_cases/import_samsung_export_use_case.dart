import 'package:health_samsung_scan/application/services/health_record_deduplicator.dart';
import 'package:health_samsung_scan/application/services/report_bundle_builder.dart';
import 'package:health_samsung_scan/application/services/samsung_csv_table_reader.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_report_bundle.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/imported_health_record_store.dart';
import 'package:health_samsung_scan/domain/ports/samsung_csv_metric_parser.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/heart_rate_binning_json_parser.dart';
import 'package:health_samsung_scan/infrastructure/samsung_export/parsers/stress_binning_json_parser.dart';

class ImportExportResult {
  const ImportExportResult({
    required this.bundle,
    required this.parsedFiles,
    required this.skippedFiles,
  });

  final HealthReportBundle bundle;
  final List<String> parsedFiles;
  final List<String> skippedFiles;
}

class ImportSamsungExportUseCase {
  ImportSamsungExportUseCase({
    required this._archiveReader,
    required this._tableReader,
    required List<SamsungCsvMetricParser> parsers,
    required this._deduplicator,
    required this._bundleBuilder,
    required this._importedRecordStore,
    this._binningJsonParser = const HeartRateBinningJsonParser(),
    this._stressBinningJsonParser = const StressBinningJsonParser(),
  }) : _parsers = List<SamsungCsvMetricParser>.unmodifiable(parsers);

  final SamsungExportArchiveReader _archiveReader;
  final SamsungCsvTableReader _tableReader;
  final List<SamsungCsvMetricParser> _parsers;
  final HealthRecordDeduplicator _deduplicator;
  final ReportBundleBuilder _bundleBuilder;
  final ImportedHealthRecordStore _importedRecordStore;
  final HeartRateBinningJsonParser _binningJsonParser;
  final StressBinningJsonParser _stressBinningJsonParser;

  Future<ImportExportResult> execute(List<ExportInputFile> inputFiles) async {
    if (inputFiles.isEmpty) {
      throw const ExportParsingException(
        'Nenhum arquivo da exportação do Samsung Health foi selecionado.',
      );
    }

    final rawFiles = await _archiveReader.readFromInputFiles(inputFiles);
    final parsedRecords = <HealthRecord>[];
    final parsedFiles = <String>[];
    final skippedFiles = <String>[];

    for (final rawFile in rawFiles) {
      final records = _parseRawFile(rawFile);
      if (records.isNotEmpty) {
        parsedRecords.addAll(records);
        parsedFiles.add(rawFile.fileName);
      } else {
        skippedFiles.add(rawFile.fileName);
      }
    }

    final deduplicated = _deduplicator.deduplicate(parsedRecords);
    _importedRecordStore.replaceAll(deduplicated);

    final periodBounds = _computePeriodBounds(deduplicated);
    final bundle = _bundleBuilder.buildBundle(
      records: deduplicated,
      periodStart: periodBounds.$1,
      periodEnd: periodBounds.$2,
    );

    return ImportExportResult(
      bundle: bundle,
      parsedFiles: List<String>.unmodifiable(parsedFiles),
      skippedFiles: List<String>.unmodifiable(skippedFiles),
    );
  }

  List<HealthRecord> _parseRawFile(ExportRawFile rawFile) {
    if (rawFile.fileName.toLowerCase().endsWith('.json')) {
      final collectedJson = <HealthRecord>[];
      if (_binningJsonParser.canParse(
        rawFile.fileName,
        content: rawFile.content,
      )) {
        collectedJson.addAll(
          _binningJsonParser.parse(rawFile.content, fileName: rawFile.fileName),
        );
      }
      if (_stressBinningJsonParser.canParse(
        rawFile.fileName,
        content: rawFile.content,
      )) {
        collectedJson.addAll(
          _stressBinningJsonParser.parse(
            rawFile.content,
            fileName: rawFile.fileName,
          ),
        );
      }
      return collectedJson;
    }

    final matchingParsers = _parsers
        .where((parser) => parser.canParse(rawFile.fileName))
        .toList();
    if (matchingParsers.isEmpty) {
      return const <HealthRecord>[];
    }

    final rows = _tableReader.readRows(rawFile.content);
    if (rows.isEmpty) {
      return const <HealthRecord>[];
    }

    final collected = <HealthRecord>[];
    for (final parser in matchingParsers) {
      collected.addAll(parser.parse(rows, fileName: rawFile.fileName));
    }
    return collected;
  }

  (DateTime, DateTime) _computePeriodBounds(List<HealthRecord> records) {
    final now = DateTime.now().toUtc();
    if (records.isEmpty) {
      return (now.subtract(const Duration(days: 7)), now);
    }
    var minStart = records.first.startTime;
    var maxEnd = records.first.endTime;
    for (final record in records.skip(1)) {
      if (record.startTime.isBefore(minStart)) {
        minStart = record.startTime;
      }
      if (record.endTime.isAfter(maxEnd)) {
        maxEnd = record.endTime;
      }
    }
    return (minStart, maxEnd);
  }
}
