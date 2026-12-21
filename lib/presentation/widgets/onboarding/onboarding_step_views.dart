import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/domain/ports/health_permission_gateway.dart';
import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/charts/gemini_settings_sheet.dart';
import 'package:health_samsung_scan/presentation/widgets/onboarding/onboarding_hero_art.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
    required this.chapter,
    required this.title,
    required this.description,
    required this.body,
  });

  final OnboardingChapter chapter;
  final String title;
  final String description;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final accent = chapter.accentColor(tokens);

    return LayoutBuilder(
      builder: (context, constraints) {
        final heroHeight = constraints.maxHeight < 520 ? 148.0 : 184.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              OnboardingHeroStage(chapter: chapter, height: heroHeight),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    chapter.badgeLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.15,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              body,
            ],
          ),
        );
      },
    );
  }
}

class WelcomeStepView extends StatelessWidget {
  const WelcomeStepView({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return _StepScaffold(
      chapter: OnboardingChapter.welcome,
      title: 'Sua saúde, no seu ritmo',
      description: 'Um guia rápido para conectar sua pulseira Samsung Health, visualizar gráficos personalizados e deixar seu backup automático pronto.',
      body: Column(
        children: <Widget>[
          _FeaturePillRow(
            icon: Icons.favorite_rounded,
            color: tokens.heartRate,
            title: 'Leitura contínua da pulseira',
            subtitle:
                'Passos, batimentos, sono, SpO2, peso, altura e estresse.',
          ),
          const SizedBox(height: 10),
          _FeaturePillRow(
            icon: Icons.auto_awesome_rounded,
            color: tokens.sleep,
            title: 'Gráficos gerados por IA (JSON)',
            subtitle: 'Peça em português e o Gemini monta painéis sob medida.',
          ),
          const SizedBox(height: 10),
          _FeaturePillRow(
            icon: Icons.cloud_done_rounded,
            color: tokens.oxygen,
            title: 'Backup privado no seu Drive',
            subtitle:
                'Seus arquivos JSON e CSV vão direto para sua conta Google.',
          ),
        ],
      ),
    );
  }
}

class HealthConnectStepView extends StatelessWidget {
  const HealthConnectStepView({super.key, required this.dashboardController});

  final DashboardController dashboardController;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return ListenableBuilder(
      listenable: dashboardController,
      builder: (context, _) {
        final availability = dashboardController.healthConnectAvailability;
        final grantedCount = dashboardController.grantedHealthMetrics.length;
        final isConnected = dashboardController.hasHealthPermissions;

        return _StepScaffold(
          chapter: OnboardingChapter.healthConnect,
          title: 'Conecte sua pulseira',
          description: 'Os dados do Samsung Health chegam automaticamente pelo Android Health Connect, de forma segura e local no seu aparelho.',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _SoftCard(
                children: <Widget>[
                  _NumberedGuideRow(
                    number: '1',
                    color: tokens.heartRate,
                    text: 'No Samsung Health, abra Configurações → Health Connect e ative a sincronização.',
                  ),
                  const SizedBox(height: 12),
                  _NumberedGuideRow(
                    number: '2',
                    color: tokens.heartRate,
                    text: 'Toque abaixo para autorizar passos, batimentos, sono, SpO2, peso e altura.',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (isConnected)
                _ConfirmedPillCard(
                  color: tokens.activity,
                  title: 'Health Connect autorizado',
                  subtitle: '$grantedCount métrica(s) ativa(s) para leitura.',
                )
              else
                FilledButton.icon(
                  key: const Key('onboarding_connect_hc_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: tokens.heartRate,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: dashboardController.isLoading
                      ? null
                      : availability == HealthConnectAvailability.updateRequired
                      ? dashboardController.openInstallHealthConnect
                      : dashboardController.requestHealthPermissions,
                  icon: const Icon(Icons.health_and_safety_rounded, size: 20),
                  label: Text(
                    availability == HealthConnectAvailability.updateRequired
                        ? 'Atualizar Health Connect'
                        : 'Autorizar Health Connect',
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                'Dica: medições de Estresse podem ser importadas depois pela aba Exportação (ZIP/CSV/JSON).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class GoogleDriveStepView extends StatelessWidget {
  const GoogleDriveStepView({super.key, required this.dashboardController});

  final DashboardController dashboardController;

  static const List<int> _intervals = <int>[6, 12, 24];

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return ListenableBuilder(
      listenable: dashboardController,
      builder: (context, _) {
        final account = dashboardController.cloudAccount;
        final isAuthorized = dashboardController.hasDriveWritePermission;
        final selectedHours = dashboardController.config.intervalHours;

        return _StepScaffold(
          chapter: OnboardingChapter.googleDrive,
          title: 'Backup automático no Drive',
          description: 'Salve relatórios JSON e CSV automaticamente na sua pasta do Google Drive com o escopo mínimo (drive.file).',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _SoftCard(
                children: <Widget>[
                  Text(
                    'Frequência preferida de envio',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _intervals.map((hours) {
                      final isSelected = selectedHours == hours;
                      return ChoiceChip(
                        key: Key('onboarding_interval_${hours}h'),
                        label: Text('A cada ${hours}h'),
                        selected: isSelected,
                        onSelected: (_) {
                          dashboardController.updateConfiguration(
                            dashboardController.config.copyWith(
                              intervalHours: hours,
                              autoSyncEnabled: true,
                            ),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (isAuthorized && account != null)
                _ConfirmedPillCard(
                  color: tokens.activity,
                  title: account.preferredLabel,
                  subtitle: 'Permissão drive.file ativa.',
                )
              else
                FilledButton.icon(
                  key: const Key('onboarding_connect_drive_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: tokens.oxygen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: dashboardController.isLoading
                      ? null
                      : account != null
                      ? dashboardController.requestDrivePermissions
                      : dashboardController.connectGoogleDrive,
                  icon: const Icon(Icons.cloud_sync_rounded, size: 20),
                  label: Text(
                    account != null
                        ? 'Autorizar envio ao Drive'
                        : 'Conectar com Google',
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                'Sem .env e sem chaves no Git: você pode conectar ou pausar a qualquer momento na aba Automação.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AiChartsStepView extends StatefulWidget {
  const AiChartsStepView({super.key, required this.chartsController});

  final CustomChartsController chartsController;

  @override
  State<AiChartsStepView> createState() => _AiChartsStepViewState();
}

class _AiChartsStepViewState extends State<AiChartsStepView> {
  static const List<(String, String)> _examples = <(String, String)>[
    ('Batimentos em área 7d', 'heart_rate · area · last_7d'),
    ('Zonas de estresse', 'stress_zones · donut · last_30d'),
    ('Passos vs meta', 'steps · radial_gauge · 10k'),
  ];

  int _selectedExample = 0;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return ListenableBuilder(
      listenable: widget.chartsController,
      builder: (context, _) {
        final isConfigured = widget.chartsController.aiSettings.isConfigured;
        final previewSpec = _examples[_selectedExample].$2;

        return _StepScaffold(
          chapter: OnboardingChapter.aiCharts,
          title: 'Gráficos do seu jeito com IA',
          description: 'Descreva o que quer acompanhar em português e o Gemini gera automaticamente o JSON de configuração do seu gráfico.',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _SoftCard(
                children: <Widget>[
                  Text(
                    'Toque para ver como a IA traduz pedidos',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (var i = 0; i < _examples.length; i++)
                        ChoiceChip(
                          label: Text(_examples[i].$1),
                          selected: _selectedExample == i,
                          onSelected: (_) {
                            setState(() => _selectedExample = i);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.canvas,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tokens.hairline),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.data_object_rounded,
                          size: 16,
                          color: tokens.sleep,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            previewSpec,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (isConfigured)
                _ConfirmedPillCard(
                  color: tokens.activity,
                  title: 'Chave Gemini ativa',
                  subtitle:
                      'Salva apenas neste aparelho (${widget.chartsController.aiSettings.preferredModel}).',
                )
              else
                FilledButton.icon(
                  key: const Key('onboarding_config_gemini_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: tokens.sleep,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () {
                    GeminiSettingsSheet.show(
                      context,
                      initialSettings: widget.chartsController.aiSettings,
                      onSave: widget.chartsController.saveAiSettings,
                      onClearKey: widget.chartsController.clearAiApiKey,
                    );
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 20),
                  label: const Text('Configurar chave Gemini (opcional)'),
                ),
              const SizedBox(height: 10),
              Text(
                'O editor visual e JSON funcionam normalmente mesmo sem chave da IA.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ReadyStepView extends StatelessWidget {
  const ReadyStepView({
    super.key,
    required this.dashboardController,
    required this.chartsController,
    required this.selectedStepGoal,
    required this.onSelectStepGoal,
  });

  final DashboardController dashboardController;
  final CustomChartsController chartsController;
  final int selectedStepGoal;
  final ValueChanged<int> onSelectStepGoal;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final numberFormat = NumberFormat.decimalPattern('pt_BR');

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        dashboardController,
        chartsController,
      ]),
      builder: (context, _) {
        return _StepScaffold(
          chapter: OnboardingChapter.ready,
          title: 'Tudo pronto para começar',
          description: 'Escolha sua meta diária de passos e revise o que já ficou conectado. Você pode alterar tudo depois.',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _SoftCard(
                children: <Widget>[
                  _SummaryStatusRow(
                    label: 'Health Connect',
                    isDone: dashboardController.hasHealthPermissions,
                  ),
                  const Divider(height: 20),
                  _SummaryStatusRow(
                    label: 'Google Drive',
                    isDone: dashboardController.hasDriveWritePermission,
                  ),
                  const Divider(height: 20),
                  _SummaryStatusRow(
                    label: 'Gemini IA (gráficos)',
                    isDone: chartsController.aiSettings.isConfigured,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SoftCard(
                children: <Widget>[
                  Text(
                    'Meta diária de passos',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: OnboardingState.stepGoalPresets.map((goal) {
                      return ChoiceChip(
                        key: Key('onboarding_goal_$goal'),
                        label: Text(numberFormat.format(goal)),
                        selected: selectedStepGoal == goal,
                        onSelected: (_) => onSelectStepGoal(goal),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FeaturePillRow extends StatelessWidget {
  const _FeaturePillRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftCard extends StatelessWidget {
  const _SoftCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _NumberedGuideRow extends StatelessWidget {
  const _NumberedGuideRow({
    required this.number,
    required this.color,
    required this.text,
  });

  final String number;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: tokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfirmedPillCard extends StatelessWidget {
  const _ConfirmedPillCard({
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.check_circle_rounded, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStatusRow extends StatelessWidget {
  const _SummaryStatusRow({required this.label, required this.isDone});

  final String label;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final badgeColor = isDone ? tokens.activity : tokens.textSecondary;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isDone ? Icons.check_rounded : Icons.schedule_rounded,
                size: 14,
                color: badgeColor,
              ),
              const SizedBox(width: 4),
              Text(
                isDone ? 'Pronto' : 'Depois',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
