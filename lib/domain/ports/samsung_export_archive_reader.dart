import 'dart:typed_data';

class ExportInputFile {
  const ExportInputFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

class ExportRawFile {
  const ExportRawFile({required this.fileName, required this.content});

  final String fileName;
  final String content;
}

abstract interface class SamsungExportArchiveReader {
  Future<List<ExportRawFile>> readFromZipBytes(Uint8List bytes);

  Future<List<ExportRawFile>> readFromInputFiles(List<ExportInputFile> files);
}
