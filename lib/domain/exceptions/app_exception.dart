abstract class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class HealthSourceException extends AppException {
  const HealthSourceException(super.message, {super.cause});
}

class ExportParsingException extends AppException {
  const ExportParsingException(super.message, {super.cause});
}

class CloudAuthException extends AppException {
  const CloudAuthException(super.message, {super.cause});
}

class CloudUploadException extends AppException {
  const CloudUploadException(super.message, {super.cause});
}

class AiGenerationException extends AppException {
  const AiGenerationException(super.message, {super.cause});
}

class ChartSpecValidationException extends AppException {
  const ChartSpecValidationException(super.message, {super.cause});
}
