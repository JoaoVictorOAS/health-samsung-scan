import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/health_record.dart';
import 'package:health_samsung_scan/domain/entities/health_summary.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/activity_progress_ring.dart';
import 'package:health_samsung_scan/presentation/widgets/heart_rate_sparkline.dart';
import 'package:health_samsung_scan/presentation/widgets/payload_preview_sheet.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.controller,
    required this.onOpenAutomation,
    required this.onOpenExport,
  });

  final DashboardController controller;
  final VoidCallback onOpenAutomation;
  final VoidCallback onOpenExport;

  @override
  Widget build(BuildContext context) {
    final bundle = controller.latestBundle;
    final summary = bundle?.summary ?? const HealthSummary.empty();
    final tokens = AppTelemetryColors.of(context);

    return RefreshIndicator(
      onRefresh: controller.refreshHealthData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          _StatusPillsRow(
            controller: controller,
            onOpenAutomation: onOpenAutomation,
          ),
          if (bundle != null && bundle.warnings.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _WarningsBanner(warnings: bundle.warnings),
          ],
          const SizedBox(height: 14),
          _ActivityHeroSurface(controller: controller, summary: summary),
          const SizedBox(height: 12),
          _HeartRateSurface(
            controller: controller,
            summary: summary,
            samples: controller.heartRateSeries,
          ),
          const SizedBox(height: 12),
          _VitalsGrid(
            controller: controller,
            summary: summary,
            onTapStressMissing: onOpenExport,
          ),
          const SizedBox(height: 12),
          _RecentRecordsSurface(
            records: bundle?.records ?? const <HealthRecord>[],
            accentColor: tokens.accent,
            onPreviewPayload: () => _showPayloadModal(context),
          ),
        ],
      ),
    );
  }

  void _showPayloadModal(BuildContext context) {
    final reports = controller.previewCurrentReports();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: AppTelemetryColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PayloadPreviewSheet(reports: reports),
    );
  }
}

class _StatusPillsRow extends StatelessWidget {
  const _StatusPillsRow({
    required this.controller,
    required this.onOpenAutomation,
  });

  final DashboardController controller;
  final VoidCallback onOpenAutomation;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final hcAvailable =
        controller.healthConnectAvailability ==
        HealthConnectAvailability.available;
    final hcActive = hcAvailable && controller.hasHealthPermissions;
    final hcText = switch (controller.healthConnectAvailability) {
      HealthConnectAvailability.available =>
        controller.hasHealthPermissions ? 'Health Connect' : 'Autorizar HC',
      HealthConnectAvailability.updateRequired => 'Atualizar HC',
      HealthConnectAvailability.unavailable => 'Somente CSV/ZIP',
    };

    final account = controller.cloudAccount;
    final driveConnected = controller.hasDriveWritePermission;
    final String driveText;
    final VoidCallback? driveTap;
    if (account == null) {
      driveText = 'Conectar com Google';
      driveTap = onOpenAutomation;
    } else if (!account.hasDrivePermission) {
      driveText = 'Autorizar Drive';
      driveTap = controller.requestDrivePermissions;
    } else {
      driveText = 'Drive: ${controller.config.driveFolderName}';
      driveTap = onOpenAutomation;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        StatusDotPill(
          label: hcText,
          isActive: hcActive,
          activeColor: tokens.activity,
          onTap: _resolveHealthTap(),
        ),
        StatusDotPill(
          label: driveText,
          isActive: driveConnected,
          activeColor: tokens.accent,
          onTap: driveTap,
        ),
        if (controller.importedRecordCount > 0)
          StatusDotPill(
            label: '${controller.importedRecordCount} importados',
            isActive: true,
            activeColor: tokens.stress,
          ),
      ],
    );
  }

  VoidCallback? _resolveHealthTap() {
    if (controller.healthConnectAvailability ==
            HealthConnectAvailability.available &&
        !controller.hasHealthPermissions) {
      return controller.requestHealthPermissions;
    }
    if (controller.healthConnectAvailability ==
        HealthConnectAvailability.updateRequired) {
      return controller.openInstallHealthConnect;
    }
    return null;
  }
}

class _ActivityHeroSurface extends StatelessWidget {
  const _ActivityHeroSurface({required this.controller, required this.summary});

  final DashboardController controller;
  final HealthSummary summary;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final goalSteps = 10000 * controller.config.lookbackDays;
    final distanceKm = (summary.totalDistanceMeters / 1000.0).toStringAsFixed(
      2,
    );

    return TelemetrySurface(
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              ActivityProgressRing(
                steps: summary.totalSteps,
                goalSteps: goalSteps,
                size: 120,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Atividade (${controller.config.lookbackDays}d)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CompactStatRow(
                      icon: Icons.route_rounded,
                      color: tokens.activity,
                      label: '$distanceKm km',
                    ),
                    const SizedBox(height: 6),
                    _CompactStatRow(
                      icon: Icons.local_fire_department_rounded,
                      color: tokens.stress,
                      label: '${summary.totalCaloriesKcal.round()} kcal',
                    ),
                    const SizedBox(height: 6),
                    _CompactStatRow(
                      icon: Icons.fitness_center_rounded,
                      color: tokens.accent,
                      label: '${summary.workoutCount} treino(s)',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: controller.isSyncing ? null : controller.syncNow,
                  icon: controller.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_rounded, size: 18),
                  label: Text(
                    controller.isSyncing
                        ? 'Sincronizando...'
                        : 'Sincronizar e Enviar ao Drive',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.outlined(
                tooltip: 'Atualizar leitura',
                onPressed: controller.isLoading
                    ? null
                    : controller.refreshHealthData,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactStatRow extends StatelessWidget {
  const _CompactStatRow({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeartRateSurface extends StatelessWidget {
  const _HeartRateSurface({
    required this.controller,
    required this.summary,
    required this.samples,
  });

  final DashboardController controller;
  final HealthSummary summary;
  final List<double> samples;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final primaryBpm = summary.latestHeartRate ?? summary.averageHeartRate;
    final hrHeadline = primaryBpm != null ? '${primaryBpm.round()} bpm' : '--';
    final hrRange = summary.minHeartRate != null && summary.maxHeartRate != null
        ? '${summary.minHeartRate!.round()}–${summary.maxHeartRate!.round()} bpm'
        : 'Sem faixa';
    final isLive = controller.isLiveMonitoringEnabled;
    final needsHrPermission =
        controller.healthConnectAvailability ==
            HealthConnectAvailability.available &&
        !controller.hasHeartRatePermission;
    final latestAt = summary.latestHeartRateAt;
    final latestLabel = latestAt != null
        ? 'Última • ${DateFormat('HH:mm').format(latestAt.toLocal())} • ${summary.heartRateSampleCount} amostra(s)'
        : null;

    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.favorite_rounded, size: 18, color: tokens.heartRate),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Frequência Cardíaca',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: isLive
                    ? tokens.heartRate.withValues(alpha: 0.14)
                    : tokens.surfaceSubtle,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(
                    color: isLive
                        ? tokens.heartRate.withValues(alpha: 0.4)
                        : tokens.hairline,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: controller.toggleLiveMonitoring,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isLive
                                ? tokens.heartRate
                                : tokens.textSecondary.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Ao vivo',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isLive
                                ? tokens.heartRate
                                : tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: <Widget>[
              Text(
                hrHeadline,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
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
                  hrRange,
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
          if (latestLabel != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              latestLabel,
              style: AppTypography.tabular(
                TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ),
          ],
          if (summary.averageHeartRate != null ||
              summary.restingHeartRate != null) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: <Widget>[
                if (summary.averageHeartRate != null)
                  Text(
                    'Média ${summary.averageHeartRate!.round()} bpm',
                    style: AppTypography.tabular(
                      TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                if (summary.restingHeartRate != null)
                  Text(
                    'Repouso ${summary.restingHeartRate!.round()} bpm',
                    style: AppTypography.tabular(
                      TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          HeartRateSparkline(samples: samples, height: 68),
          if (samples.isEmpty) ...<Widget>[
            const SizedBox(height: 6),
            if (needsHrPermission)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: controller.isLoading
                      ? null
                      : controller.requestHeartRatePermission,
                  icon: const Icon(Icons.favorite_border_rounded, size: 16),
                  label: const Text('Autorizar batimentos'),
                ),
              )
            else
              Text(
                'Sem batimentos no período. Verifique no Samsung Health → Health Connect se "Frequência cardíaca" está ativa.',
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
          ],
        ],
      ),
    );
  }
}

class _VitalsGrid extends StatelessWidget {
  const _VitalsGrid({
    required this.controller,
    required this.summary,
    required this.onTapStressMissing,
  });

  final DashboardController controller;
  final HealthSummary summary;
  final VoidCallback onTapStressMissing;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final hcAvailable =
        controller.healthConnectAvailability ==
        HealthConnectAvailability.available;
    final sleepHours = (summary.totalSleepMinutes / 60.0).toStringAsFixed(1);
    final spo2 = summary.averageOxygenSaturation != null
        ? '${summary.averageOxygenSaturation!.toStringAsFixed(1)}%'
        : '--';
    final bmi = summary.bmi;
    final weight = summary.latestWeightKg != null
        ? '${summary.latestWeightKg!.toStringAsFixed(1)} kg'
        : '--';
    final needsWeightPerm =
        summary.latestWeightKg == null &&
        hcAvailable &&
        !controller.hasWeightPermission;
    final weightSubtitle = needsWeightPerm
        ? 'Toque p/ autorizar HC'
        : (bmi != null ? 'IMC ${bmi.toStringAsFixed(1)}' : 'Última medição');

    final height = summary.latestHeightMeters != null
        ? '${summary.latestHeightMeters!.toStringAsFixed(2)} m'
        : '--';
    final needsHeightPerm =
        summary.latestHeightMeters == null &&
        hcAvailable &&
        !controller.hasHeightPermission;
    final heightSubtitle = needsHeightPerm
        ? 'Toque p/ autorizar HC'
        : (bmi != null
              ? 'IMC ${bmi.toStringAsFixed(1)}'
              : 'Perfil / Health Connect');

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _VitalTile(
                title: 'Sono',
                value: '${sleepHours}h',
                subtitle: '${summary.totalSleepMinutes.round()} min totais',
                icon: Icons.bedtime_rounded,
                accent: tokens.sleep,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _VitalTile(
                title: 'SpO2',
                value: spo2,
                subtitle: 'Saturação média',
                icon: Icons.air_rounded,
                accent: tokens.oxygen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _VitalTile(
                title: 'Peso',
                value: weight,
                subtitle: weightSubtitle,
                icon: Icons.monitor_weight_outlined,
                accent: tokens.accent,
                onTap: needsWeightPerm
                    ? controller.requestBodyMetricsPermission
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _VitalTile(
                title: 'Altura',
                value: height,
                subtitle: heightSubtitle,
                icon: Icons.height_rounded,
                accent: tokens.activity,
                onTap: needsHeightPerm
                    ? controller.requestBodyMetricsPermission
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _StressSurface(summary: summary, onTapMissing: onTapStressMissing),
      ],
    );
  }
}

class _StressSurface extends StatelessWidget {
  const _StressSurface({required this.summary, required this.onTapMissing});

  final HealthSummary summary;
  final VoidCallback onTapMissing;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final scoreValue = summary.latestStressScore ?? summary.averageStressScore;
    final hasData = scoreValue != null;
    final headline = hasData ? '${scoreValue.round()}' : '--';
    final hasRange =
        summary.minStressScore != null && summary.maxStressScore != null;
    final rangeLabel = hasRange
        ? '${summary.minStressScore!.round()}–${summary.maxStressScore!.round()}'
        : null;

    return TelemetrySurface(
      padding: const EdgeInsets.all(16),
      onTap: hasData ? null : onTapMissing,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.psychology_rounded, size: 18, color: tokens.stress),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Estresse',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              if (rangeLabel != null)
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
                    rangeLabel,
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
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                headline,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (hasData) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  '/ 100',
                  style: AppTypography.tabular(
                    TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasData
                ? 'Média ${(summary.averageStressScore ?? scoreValue).round()} • ${summary.stressSampleCount} amostra(s)'
                : 'O Samsung Health não envia Estresse para o Health Connect. Toque aqui para importar o ZIP/CSV ("Baixar dados pessoais").',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _VitalTile extends StatelessWidget {
  const _VitalTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _RecentRecordsSurface extends StatelessWidget {
  const _RecentRecordsSurface({
    required this.records,
    required this.accentColor,
    required this.onPreviewPayload,
  });

  final List<HealthRecord> records;
  final Color accentColor;
  final VoidCallback onPreviewPayload;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final recent = records.take(5).toList();

    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Registros recentes',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: records.isEmpty ? null : onPreviewPayload,
                icon: Icon(Icons.code_rounded, size: 17, color: accentColor),
                label: const Text('Ver JSON/CSV'),
              ),
            ],
          ),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Conecte o Health Connect ou importe um pacote do Samsung Health para visualizar amostras.',
                style: TextStyle(fontSize: 13, color: tokens.textSecondary),
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...<Widget>[
              if (i > 0) const Divider(height: 16),
              _RecentRecordRow(record: recent[i]),
            ],
        ],
      ),
    );
  }
}

class _RecentRecordRow extends StatelessWidget {
  const _RecentRecordRow({required this.record});

  final HealthRecord record;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final timeText = DateFormat('dd/MM HH:mm')
        .format(record.startTime.toLocal());
    final formattedVal = record.value == record.value.roundToDouble()
        ? record.value.toInt().toString()
        : record.value.toStringAsFixed(1);
    final sourceTag = record.source == HealthDataSourceType.healthConnect
        ? 'HC'
        : 'CSV';

    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                record.metricType.displayLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$timeText • $sourceTag',
                style: AppTypography.tabular(
                  TextStyle(fontSize: 11, color: tokens.textSecondary),
                ),
              ),
            ],
          ),
        ),
        Text(
          '$formattedVal ${record.unit}',
          style: AppTypography.tabular(
            TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _WarningsBanner extends StatelessWidget {
  const _WarningsBanner({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        warnings.join('\n'),
        style: TextStyle(fontSize: 12, color: scheme.onTertiaryContainer),
      ),
    );
  }
}
