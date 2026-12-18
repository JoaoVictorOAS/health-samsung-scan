import 'package:health_samsung_scan/domain/entities/health_metric_type.dart';
import 'package:health_samsung_scan/domain/entities/sync_configuration.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/telemetry_surface.dart';
import 'package:material_ui/material_ui.dart';

class AutomationPage extends StatefulWidget {
  const AutomationPage({super.key, required this.controller});

  final DashboardController controller;

  @override
  State<AutomationPage> createState() => _AutomationPageState();
}

class _AutomationPageState extends State<AutomationPage> {
  late final TextEditingController _folderController;
  String _lastSyncedFolder = '';

  @override
  void initState() {
    super.initState();
    _lastSyncedFolder = widget.controller.config.driveFolderName;
    _folderController = TextEditingController(text: _lastSyncedFolder);
  }

  @override
  void didUpdateWidget(covariant AutomationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final latestFolder = widget.controller.config.driveFolderName;
    if (latestFolder != _lastSyncedFolder) {
      _lastSyncedFolder = latestFolder;
      _folderController.text = latestFolder;
    }
  }

  @override
  void dispose() {
    _folderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final config = controller.config;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        _PipelineStripSurface(controller: controller),
        const SizedBox(height: 12),
        _GoogleAccountSurface(controller: controller),
        const SizedBox(height: 12),
        _DriveDestinationSurface(
          folderController: _folderController,
          config: config,
          onSaveFolder: () => _saveFolderName(config),
          onToggleJson: (enabled) => _toggleFormat(
            config: config,
            exportJson: enabled,
            exportCsv: config.exportCsv,
          ),
          onToggleCsv: (enabled) => _toggleFormat(
            config: config,
            exportJson: config.exportJson,
            exportCsv: enabled,
          ),
        ),
        const SizedBox(height: 12),
        _ScheduleSurface(
          config: config,
          hasDrivePermission: controller.hasDriveWritePermission,
          onToggleAutoSync: (enabled) => controller.updateConfiguration(
            config.copyWith(autoSyncEnabled: enabled),
          ),
          onIntervalChanged: (hours) => controller.updateConfiguration(
            config.copyWith(intervalHours: hours),
          ),
          onLookbackChanged: (days) => controller.updateConfiguration(
            config.copyWith(lookbackDays: days),
          ),
          onToggleWifiOnly: (wifiOnly) => controller.updateConfiguration(
            config.copyWith(wifiOnly: wifiOnly),
          ),
        ),
        const SizedBox(height: 12),
        _MetricSelectionSurface(
          enabledMetrics: config.enabledMetrics,
          onToggleMetric: (metric, selected) =>
              _toggleMetric(config, metric, selected),
        ),
      ],
    );
  }

  void _saveFolderName(SyncConfiguration config) {
    widget.controller.updateConfiguration(
      config.copyWith(driveFolderName: _folderController.text),
    );
  }

  void _toggleFormat({
    required SyncConfiguration config,
    required bool exportJson,
    required bool exportCsv,
  }) {
    widget.controller.updateConfiguration(
      config.copyWith(exportJson: exportJson, exportCsv: exportCsv),
    );
  }

  void _toggleMetric(
    SyncConfiguration config,
    HealthMetricType metric,
    bool selected,
  ) {
    final updated = Set<HealthMetricType>.from(config.enabledMetrics);
    if (selected) {
      updated.add(metric);
    } else if (updated.length > 1) {
      updated.remove(metric);
    }
    widget.controller.updateConfiguration(
      config.copyWith(enabledMetrics: updated),
    );
  }
}

class _PipelineStripSurface extends StatelessWidget {
  const _PipelineStripSurface({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final config = controller.config;
    final formatLabel = <String>[
      if (config.exportJson) 'JSON',
      if (config.exportCsv) 'CSV',
    ].join(' + ');

    return TelemetrySurface(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          _PipelineNode(
            icon: Icons.watch_rounded,
            label: 'Pulseira',
            active:
                controller.hasHealthPermissions ||
                controller.importedRecordCount > 0,
            color: tokens.activity,
          ),
          Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: tokens.textSecondary,
          ),
          _PipelineNode(
            icon: Icons.description_outlined,
            label: formatLabel.isEmpty ? 'Formato' : formatLabel,
            active: config.hasAnyExportFormat,
            color: tokens.accent,
          ),
          Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: tokens.textSecondary,
          ),
          _PipelineNode(
            icon: Icons.cloud_done_outlined,
            label: config.driveFolderName,
            active: controller.hasDriveWritePermission,
            color: tokens.accent,
          ),
        ],
      ),
    );
  }
}

class _PipelineNode extends StatelessWidget {
  const _PipelineNode({
    required this.icon,
    required this.label,
    required this.active,
    required this.color,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final tint = active ? color : tokens.textSecondary;
    return Expanded(
      child: Column(
        children: <Widget>[
          Icon(icon, size: 18, color: tint),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: active ? tokens.textPrimary : tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleAccountSurface extends StatelessWidget {
  const _GoogleAccountSurface({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final account = controller.cloudAccount;
    final hasDrivePermission = account?.hasDrivePermission ?? false;

    final String badgeLabel;
    final Color badgeColor;
    if (account == null) {
      badgeLabel = 'Desconectado';
      badgeColor = tokens.textSecondary;
    } else if (hasDrivePermission) {
      badgeLabel = 'Autorizado';
      badgeColor = tokens.activity;
    } else {
      badgeLabel = 'Permissão pendente';
      badgeColor = tokens.stress;
    }

    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Conta Google e Google Drive',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            account != null ? account.preferredLabel : 'Conecte sua conta Google para autorizar o salvamento de relatórios no Drive.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: account != null ? FontWeight.w600 : FontWeight.w400,
              color: account != null
                  ? tokens.textPrimary
                  : tokens.textSecondary,
            ),
          ),
          if (account != null) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  hasDrivePermission
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 16,
                  color: hasDrivePermission ? tokens.activity : tokens.stress,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hasDrivePermission
                        ? 'Permissão para criar e salvar arquivos no Drive concedida'
                        : 'Permissão para salvar arquivos no Drive pendente',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: hasDrivePermission
                          ? tokens.activity
                          : tokens.stress,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Escopo mínimo (drive.file): o app acessa apenas as pastas e relatórios criados por ele.',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (account == null)
                FilledButton.icon(
                  onPressed: controller.isLoading
                      ? null
                      : controller.connectGoogleDrive,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Conectar com Google'),
                )
              else ...<Widget>[
                if (!hasDrivePermission)
                  FilledButton.icon(
                    onPressed: controller.isLoading
                        ? null
                        : controller.requestDrivePermissions,
                    icon: const Icon(Icons.verified_user_outlined, size: 18),
                    label: const Text('Autorizar salvar no Drive'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: controller.isLoading
                        ? null
                        : controller.requestDrivePermissions,
                    icon: const Icon(Icons.verified_user_outlined, size: 18),
                    label: const Text('Verificar permissão'),
                  ),
                OutlinedButton.icon(
                  onPressed: controller.isLoading
                      ? null
                      : controller.disconnectGoogleDrive,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Desconectar'),
                ),
              ],
            ],
          ),
          if (!hasDrivePermission) ...<Widget>[
            const SizedBox(height: 8),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                dense: true,
                leading: Icon(
                  Icons.help_outline_rounded,
                  size: 18,
                  color: tokens.textSecondary,
                ),
                title: Text(
                  'Ajuda: erro UNREGISTERED_ON_API_CONSOLE?',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '1. No Google Cloud Console, ative a Google Drive API.\n'
                      '2. Em Tela de consentimento OAuth, adicione seu e-mail em Test Users.\n'
                      '3. Em Credenciais → ID do cliente OAuth → Android, cadastre:\n'
                      '   Pacote: com.joaovictoroas.health_samsung_scan\n'
                      '   SHA-1: o fingerprint fixo exibido na release (zero .env).',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DriveDestinationSurface extends StatelessWidget {
  const _DriveDestinationSurface({
    required this.folderController,
    required this.config,
    required this.onSaveFolder,
    required this.onToggleJson,
    required this.onToggleCsv,
  });

  final TextEditingController folderController;
  final SyncConfiguration config;
  final VoidCallback onSaveFolder;
  final ValueChanged<bool> onToggleJson;
  final ValueChanged<bool> onToggleCsv;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Destino e Formatos de Saída',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: folderController,
                  decoration: const InputDecoration(
                    labelText: 'Pasta no Google Drive',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: onSaveFolder,
                child: const Text('Salvar'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gerar JSON normalizado'),
            subtitle: const Text('Estrutura completa com resumo + registros'),
            value: config.exportJson,
            onChanged: onToggleJson,
          ),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gerar CSV consolidado'),
            subtitle: const Text('Pronto para Google Sheets e planilhas'),
            value: config.exportCsv,
            onChanged: onToggleCsv,
          ),
        ],
      ),
    );
  }
}

class _ScheduleSurface extends StatelessWidget {
  const _ScheduleSurface({
    required this.config,
    required this.hasDrivePermission,
    required this.onToggleAutoSync,
    required this.onIntervalChanged,
    required this.onLookbackChanged,
    required this.onToggleWifiOnly,
  });

  final SyncConfiguration config;
  final bool hasDrivePermission;
  final ValueChanged<bool> onToggleAutoSync;
  final ValueChanged<int> onIntervalChanged;
  final ValueChanged<int> onLookbackChanged;
  final ValueChanged<bool> onToggleWifiOnly;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Agendamento em Segundo Plano',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ativar envio automático'),
            subtitle: const Text('Executa via Android WorkManager'),
            value: config.autoSyncEnabled,
            onChanged: onToggleAutoSync,
          ),
          if (!hasDrivePermission) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Conecte sua conta Google e autorize o Drive acima para habilitar envios automáticos.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.stress,
                ),
              ),
            ),
          ],
          const Divider(),
          const SizedBox(height: 12),
          Text(
            'Frequência',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const <ButtonSegment<int>>[
                ButtonSegment<int>(value: 1, label: Text('1h')),
                ButtonSegment<int>(value: 6, label: Text('6h')),
                ButtonSegment<int>(value: 12, label: Text('12h')),
                ButtonSegment<int>(value: 24, label: Text('24h')),
              ],
              selected: <int>{config.intervalHours},
              onSelectionChanged: (values) {
                if (values.isNotEmpty) {
                  onIntervalChanged(values.first);
                }
              },
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Janela de coleta',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const <ButtonSegment<int>>[
                ButtonSegment<int>(value: 1, label: Text('1d')),
                ButtonSegment<int>(value: 7, label: Text('7d')),
                ButtonSegment<int>(value: 14, label: Text('14d')),
                ButtonSegment<int>(value: 30, label: Text('30d')),
              ],
              selected: <int>{config.lookbackDays},
              onSelectionChanged: (values) {
                if (values.isNotEmpty) {
                  onLookbackChanged(values.first);
                }
              },
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Somente em Wi-Fi'),
            value: config.wifiOnly,
            onChanged: onToggleWifiOnly,
          ),
        ],
      ),
    );
  }
}

class _MetricSelectionSurface extends StatelessWidget {
  const _MetricSelectionSurface({
    required this.enabledMetrics,
    required this.onToggleMetric,
  });

  final Set<HealthMetricType> enabledMetrics;
  final void Function(HealthMetricType metric, bool selected) onToggleMetric;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return TelemetrySurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Métricas incluídas nos relatórios',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: HealthMetricType.values.map((metric) {
              return FilterChip(
                label: Text(metric.displayLabel),
                selected: enabledMetrics.contains(metric),
                onSelected: (selected) => onToggleMetric(metric, selected),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
