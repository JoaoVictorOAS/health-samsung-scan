import 'package:health_samsung_scan/domain/entities/sync_run_result.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final history = controller.history;

    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: TelemetrySurface(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.cloud_queue_rounded,
                  size: 36,
                  color: tokens.textSecondary,
                ),
                const SizedBox(height: 10),
                Text(
                  'Nenhuma sincronização executada',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Toque em "Sincronizar e Enviar ao Drive" na aba Resumo para registrar o primeiro envio.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Text(
                'Execuções Recentes (${history.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: controller.clearHistory,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Limpar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final run in history) ...<Widget>[
          _HistoryRunSurface(run: run),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _HistoryRunSurface extends StatelessWidget {
  const _HistoryRunSurface({required this.run});

  final SyncRunResult run;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final formattedDate = DateFormat('dd/MM/yyyy HH:mm')
        .format(run.executedAt.toLocal());
    final badgeColor = switch (run.status) {
      SyncRunStatus.success => tokens.activity,
      SyncRunStatus.partialSuccess => tokens.stress,
      SyncRunStatus.failed => scheme.error,
      SyncRunStatus.skipped => tokens.textSecondary,
    };

    return TelemetrySurface(
      padding: const EdgeInsets.all(14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${run.status.displayLabel} • ${run.trigger}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formattedDate,
                        style: AppTypography.tabular(
                          TextStyle(fontSize: 11, color: tokens.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    run.message,
                    style: TextStyle(fontSize: 13, color: tokens.textPrimary),
                  ),
                  if (run.recordCount > 0 ||
                      run.uploadedFiles.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _RunMetaTag(label: '${run.recordCount} registro(s)'),
                        for (final fileName in run.uploadedFiles)
                          _RunMetaTag(label: fileName),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RunMetaTag extends StatelessWidget {
  const _RunMetaTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AppTypography.tabular(
          TextStyle(fontSize: 11, color: tokens.textSecondary),
        ),
      ),
    );
  }
}
