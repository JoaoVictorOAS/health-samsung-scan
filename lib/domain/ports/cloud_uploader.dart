import 'package:health_samsung_scan/domain/ports/report_serializer.dart';

class UploadedCloudFile {
  const UploadedCloudFile({
    required this.fileId,
    required this.fileName,
    this.webViewLink,
  });

  final String fileId;
  final String fileName;
  final String? webViewLink;
}

abstract interface class CloudUploader {
  Future<String> ensureFolder(String folderName, {required String accessToken});

  Future<UploadedCloudFile> uploadFile({
    required String folderId,
    required SerializedReport report,
    required String accessToken,
  });
}
