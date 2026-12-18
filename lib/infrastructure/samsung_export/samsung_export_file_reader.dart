import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:health_samsung_scan/domain/exceptions/app_exception.dart';
import 'package:health_samsung_scan/domain/ports/samsung_export_archive_reader.dart';

class SamsungExportFileReader implements SamsungExportArchiveReader {
  const SamsungExportFileReader({
    this._maxUncompressedBytes = 100 * 1024 * 1024,
  });

  final int _maxUncompressedBytes;

  @override
  Future<List<ExportRawFile>> readFromInputFiles(
    List<ExportInputFile> files,
  ) async {
    final extracted = <ExportRawFile>[];
    for (final file in files) {
      final lower = file.name.toLowerCase();
      if (lower.endsWith('.zip')) {
        extracted.addAll(await readFromZipBytes(file.bytes));
      } else if (_isSupportedDirectFile(lower)) {
        extracted.add(
          ExportRawFile(
            fileName: file.name,
            content: utf8.decode(file.bytes, allowMalformed: true),
          ),
        );
      }
    }
    return extracted;
  }

  @override
  Future<List<ExportRawFile>> readFromZipBytes(Uint8List bytes) async {
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      throw const ExportParsingException('Arquivo ZIP inválido ou corrompido.');
    }

    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final files = <ExportRawFile>[];
      var cumulativeBytes = 0;

      for (final entry in archive) {
        if (!entry.isFile || entry.isSymbolicLink) {
          continue;
        }
        if (!_isSafeArchivePath(entry.name)) {
          continue;
        }
        if (!_isSupportedArchiveFile(entry.name.toLowerCase())) {
          continue;
        }

        final decodedBytes = entry.readBytes();
        if (decodedBytes == null) {
          continue;
        }
        cumulativeBytes += decodedBytes.length;
        if (cumulativeBytes > _maxUncompressedBytes) {
          throw const ExportParsingException(
            'Arquivo ZIP excede o limite de segurança de tamanho descompactado.',
          );
        }

        files.add(
          ExportRawFile(
            fileName: entry.name,
            content: utf8.decode(decodedBytes, allowMalformed: true),
          ),
        );
        entry.closeSync();
      }
      return files;
    } on AppException {
      rethrow;
    } catch (error) {
      throw ExportParsingException(
        'Não foi possível ler o arquivo ZIP do Samsung Health.',
        cause: error,
      );
    }
  }

  bool _isSupportedDirectFile(String lowerName) {
    return lowerName.endsWith('.csv') || lowerName.endsWith('.json');
  }

  bool _isSupportedArchiveFile(String lowerName) {
    return lowerName.endsWith('.csv') ||
        lowerName.endsWith('.binning_data.json');
  }

  bool _isSafeArchivePath(String entryPath) {
    final normalized = entryPath.replaceAll('\\', '/').trim();
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        RegExp(r'^[A-Za-z]:').hasMatch(normalized)) {
      return false;
    }
    final segments = normalized.split('/');
    return !segments.any((segment) => segment == '..');
  }
}
