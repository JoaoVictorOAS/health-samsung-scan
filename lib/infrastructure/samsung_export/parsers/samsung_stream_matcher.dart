import 'package:path/path.dart' as p;

class SamsungStreamMatcher {
  const SamsungStreamMatcher();

  bool matches(String filePathOrName, List<String> streamNames) {
    final baseName = p.posix.basename(filePathOrName.replaceAll('\\', '/'));
    for (final streamName in streamNames) {
      final escaped = RegExp.escape(streamName);
      final pattern = RegExp(
        '^$escaped(?:\\.\\d+)?\\.csv\$',
        caseSensitive: false,
      );
      if (pattern.hasMatch(baseName)) {
        return true;
      }
    }
    return false;
  }
}
