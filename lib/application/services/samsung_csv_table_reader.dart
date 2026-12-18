class SamsungTimestampParser {
  const SamsungTimestampParser();

  DateTime? parseUtc(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final epochMs = int.tryParse(trimmed);
    if (epochMs != null && epochMs > 0) {
      return DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
    }

    final normalized = _normalizeDateString(trimmed);
    return DateTime.tryParse(normalized)?.toUtc();
  }

  int? parseTimeOffsetMinutes(String? offsetRaw) {
    if (offsetRaw == null) {
      return null;
    }
    final match = RegExp(
      r'^(?:UTC)?([+-])(\d{2}):?(\d{2})$',
      caseSensitive: false,
    ).firstMatch(offsetRaw.trim());
    if (match == null) {
      return null;
    }
    final sign = match.group(1) == '-' ? -1 : 1;
    final hours = int.tryParse(match.group(2) ?? '');
    final minutes = int.tryParse(match.group(3) ?? '');
    if (hours == null || minutes == null) {
      return null;
    }
    return sign * (hours * 60 + minutes);
  }

  String _normalizeDateString(String input) {
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) {
      return '${input}T00:00:00Z';
    }
    var candidate = input.contains(' ') && !input.contains('T')
        ? input.replaceFirst(' ', 'T')
        : input;
    final hasZone =
        candidate.endsWith('Z') ||
        candidate.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(candidate);
    if (!hasZone) {
      candidate = '${candidate}Z';
    }
    return candidate;
  }
}

class SamsungCsvTableReader {
  const SamsungCsvTableReader();

  List<Map<String, String>> readRows(String rawContent) {
    final cleaned = _stripBom(rawContent);
    if (cleaned.trim().isEmpty) {
      return const <Map<String, String>>[];
    }

    final records = _parseCsvRecords(cleaned);
    if (records.isEmpty) {
      return const <Map<String, String>>[];
    }

    final headerIndex = _resolveHeaderIndex(records);
    if (headerIndex >= records.length) {
      return const <Map<String, String>>[];
    }

    final headers = _normalizeHeaders(records[headerIndex]);
    if (headers.isEmpty) {
      return const <Map<String, String>>[];
    }

    return _buildRowMaps(records, headerIndex + 1, headers);
  }

  String _stripBom(String content) {
    if (content.startsWith('\uFEFF')) {
      return content.substring(1);
    }
    return content;
  }

  int _resolveHeaderIndex(List<List<String>> records) {
    if (records.length < 2) {
      return 0;
    }
    final firstCell = records.first.isEmpty ? '' : records.first.first.trim();
    if (firstCell.startsWith('com.samsung.') ||
        firstCell.startsWith('com.sec.')) {
      return 1;
    }
    return 0;
  }

  List<String> _normalizeHeaders(List<String> rawHeaders) {
    final trimmed = rawHeaders.map((cell) => cell.trim()).toList();
    while (trimmed.isNotEmpty && trimmed.last.isEmpty) {
      trimmed.removeLast();
    }
    return trimmed;
  }

  List<Map<String, String>> _buildRowMaps(
    List<List<String>> records,
    int startRow,
    List<String> headers,
  ) {
    final rows = <Map<String, String>>[];
    for (var i = startRow; i < records.length; i++) {
      final rawCells = records[i];
      if (_isBlankRow(rawCells)) {
        continue;
      }
      final rowMap = <String, String>{};
      for (var col = 0; col < headers.length; col++) {
        final header = headers[col];
        if (header.isEmpty) {
          continue;
        }
        final value = col < rawCells.length ? rawCells[col].trim() : '';
        rowMap[header] = value;
      }
      if (rowMap.isNotEmpty) {
        rows.add(rowMap);
      }
    }
    return rows;
  }

  bool _isBlankRow(List<String> cells) {
    return cells.every((cell) => cell.trim().isEmpty);
  }

  List<List<String>> _parseCsvRecords(String input) {
    final records = <List<String>>[];
    var currentRow = <String>[];
    final currentCell = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (inQuotes) {
        i = _consumeQuotedChar(input, i, char, currentCell, (stillQuoted) {
          inQuotes = stillQuoted;
        });
        continue;
      }

      if (char == '"') {
        inQuotes = true;
      } else if (char == ',') {
        currentRow.add(currentCell.toString());
        currentCell.clear();
      } else if (char == '\r' || char == '\n') {
        if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
          i++;
        }
        currentRow.add(currentCell.toString());
        currentCell.clear();
        records.add(currentRow);
        currentRow = <String>[];
      } else {
        currentCell.write(char);
      }
    }

    if (currentCell.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentCell.toString());
      records.add(currentRow);
    }
    return records;
  }

  int _consumeQuotedChar(
    String input,
    int index,
    String char,
    StringBuffer cell,
    void Function(bool stillQuoted) setQuoted,
  ) {
    if (char != '"') {
      cell.write(char);
      return index;
    }
    final nextIndex = index + 1;
    if (nextIndex < input.length && input[nextIndex] == '"') {
      cell.write('"');
      return nextIndex;
    }
    setQuoted(false);
    return index;
  }
}
