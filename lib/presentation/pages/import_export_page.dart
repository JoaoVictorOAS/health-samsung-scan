import 'package:health_samsung_scan/application/use_cases/import_samsung_export_use_case.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:material_ui/material_ui.dart';

class ImportExportPage extends StatelessWidget {
  const ImportExportPage({super.key, required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final importResult = controller.lastImportResult;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        _ImportHeroSurface(
          isImporting: controller.isImporting,
          onImportTap: controller.pickAndImportSamsungFiles,
        ),
        const SizedBox(height: 12),
        const _CollapsibleStorageReference(),
        if (importResult != null) ...<Widget>[
          const SizedBox(height: 12),
          _ImportedBreakdownSurface(
            result: importResult,
            isSyncing: controller.isSyncing,
            onUploadImported: () => controller.syncNow(
              bundleOverride: importResult.bundle,
              trigger: 'import',
            ),
          ),
        ],
      ],
    );
  }
}

class _ImportHeroSurface extends StatelessWidget {
  const _ImportHeroSurface({
    required this.isImporting,
    required this.onImportTap,
  });

  final bool isImporting;
  final VoidCallback onImportTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.folder_zip_rounded,
                  size: 22,
                  color: tokens.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Importar pacote Samsung Health',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Selecione o ZIP ou os CSVs gerados por "Baixar dados pessoais" (inclui Estresse).',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isImporting ? null : onImportTap,
              icon: isImporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(
                isImporting
                    ? 'Processando exportação...'
                    : 'Importar pasta/ZIP ou CSV do Samsung Health',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollapsibleStorageReference extends StatelessWidget {
  const _CollapsibleStorageReference();

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          leading: Icon(Icons.storage_rounded, color: tokens.accent, size: 20),
          title: Text(
            'Onde o Samsung Health guarda esses dados?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          children: const <Widget>[
            _StoragePathItem(
              title: '1. Banco interno (Knox / SQLCipher)',
              pathText: '/data/data/com.sec.android.app.shealth/databases/SecureHealthData.db',
              note: 'Criptografado pelo Android; sem acesso direto sem root.',
            ),
            Divider(height: 18),
            _StoragePathItem(
              title: '2. Sincronização automática (Health Connect)',
              pathText: 'Samsung Health → Configurações → Health Connect',
              note: 'Sincroniza passos, FC, sono, treinos, SpO2, peso e altura em 2º plano.',
            ),
            Divider(height: 18),
            _StoragePathItem(
              title: '3. Exportação manual completa',
              pathText:
                  'Downloads/Samsung Health/samsunghealth_<usuario>_<data>/',
              note: 'Gera CSVs + JSONs sob demanda com estresse, peso e altura (incluindo binning_data.json).',
            ),
          ],
        ),
      ),
    );
  }
}

class _StoragePathItem extends StatelessWidget {
  const _StoragePathItem({
    required this.title,
    required this.pathText,
    required this.note,
  });

  final String title;
  final String pathText;
  final String note;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            pathText,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: tokens.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(note, style: TextStyle(fontSize: 12, color: tokens.textSecondary)),
      ],
    );
  }
}

class _ImportedBreakdownSurface extends StatelessWidget {
  const _ImportedBreakdownSurface({
    required this.result,
    required this.isSyncing,
    required this.onUploadImported,
  });

  final ImportExportResult result;
  final bool isSyncing;
  final VoidCallback onUploadImported;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final summary = result.bundle.summary;
    final total = summary.totalRecords == 0 ? 1 : summary.totalRecords;

    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Resumo da Exportação Importada',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${result.bundle.records.length} registro(s) de ${result.parsedFiles.length} arquivo(s) • ${result.skippedFiles.length} ignorado(s)',
            style: AppTypography.tabular(
              TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
          ),
          const SizedBox(height: 14),
          for (final entry in summary.countsByMetric.entries) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        entry.key.displayLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      Text(
                        '${entry.value}',
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (entry.value / total).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: tokens.surfaceSubtle,
                      color: tokens.accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isSyncing || result.bundle.isEmpty
                  ? null
                  : onUploadImported,
              icon: const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text('Enviar dados importados ao Drive'),
            ),
          ),
        ],
      ),
    );
  }
}
