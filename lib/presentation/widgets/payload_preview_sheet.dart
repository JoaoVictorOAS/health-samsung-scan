import 'dart:convert';

import 'package:health_samsung_scan/domain/ports/report_serializer.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class PayloadPreviewSheet extends StatefulWidget {
  const PayloadPreviewSheet({super.key, required this.reports});

  final List<SerializedReport> reports;

  @override
  State<PayloadPreviewSheet> createState() => _PayloadPreviewSheetState();
}

class _PayloadPreviewSheetState extends State<PayloadPreviewSheet> {
  static const int _maxPreviewChars = 8000;
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final reports = widget.reports;
    final selectedReport = reports.isEmpty
        ? null
        : reports[_selectedIndex.clamp(0, reports.length - 1)];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.hairline,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Prévia do envio ao Drive',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                if (selectedReport != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceSubtle,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      _formatBytes(selectedReport.bytes.length),
                      style: AppTypography.tabular(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (reports.length > 1) ...<Widget>[
              SegmentedButton<int>(
                segments: <ButtonSegment<int>>[
                  for (var i = 0; i < reports.length; i++)
                    ButtonSegment<int>(
                      value: i,
                      label: Text(
                        reports[i].fileName.split('.').last.toUpperCase(),
                      ),
                    ),
                ],
                selected: <int>{_selectedIndex.clamp(0, reports.length - 1)},
                onSelectionChanged: (Set<int> selection) {
                  if (selection.isNotEmpty) {
                    setState(() {
                      _selectedIndex = selection.first;
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
            if (selectedReport == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Nenhum formato ou registro disponível para pré-visualizar.',
                  style: TextStyle(color: tokens.textSecondary),
                ),
              )
            else ...<Widget>[
              Text(
                selectedReport.fileName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 360),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _decodePreview(selectedReport),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.45,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _decodePreview(SerializedReport report) {
    final decoded = utf8.decode(report.bytes, allowMalformed: true);
    if (decoded.length <= _maxPreviewChars) {
      return decoded;
    }
    return '${decoded.substring(0, _maxPreviewChars)}\n... (truncado para prévia)';
  }

  String _formatBytes(int length) {
    if (length < 1024) {
      return '$length B';
    }
    return '${(length / 1024.0).toStringAsFixed(1)} KB';
  }
}
