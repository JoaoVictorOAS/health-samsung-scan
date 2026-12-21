import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/pages/automation_page.dart';
import 'package:health_samsung_scan/presentation/pages/custom_charts_page.dart';
import 'package:health_samsung_scan/presentation/pages/dashboard_page.dart';
import 'package:health_samsung_scan/presentation/pages/history_page.dart';
import 'package:health_samsung_scan/presentation/pages/import_export_page.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({
    super.key,
    required this.controller,
    required this.chartsController,
    this.onOpenOnboarding,
  });

  final DashboardController controller;
  final CustomChartsController chartsController;
  final VoidCallback? onOpenOnboarding;

  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  static const List<String> _tabTitles = <String>[
    'Health Samsung Scan',
    'Gráficos',
    'Exportação Local',
    'Automação Drive',
    'Histórico',
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return Scaffold(
          appBar: AppBar(
            title: Text(_tabTitles[_selectedIndex]),
            actions: <Widget>[
              if (controller.isLoading)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tokens.accent,
                    ),
                  ),
                ),
              if (widget.onOpenOnboarding != null)
                IconButton(
                  key: const Key('reopen_onboarding_button'),
                  tooltip: 'Tour inicial',
                  icon: const Icon(Icons.auto_stories_outlined),
                  onPressed: widget.onOpenOnboarding,
                ),
            ],
          ),
          body: Column(
            children: <Widget>[
              if (controller.errorMessage != null)
                _FeedbackBanner(
                  message: controller.errorMessage!,
                  isError: true,
                  onDismiss: controller.clearMessages,
                )
              else if (controller.statusMessage != null)
                _FeedbackBanner(
                  message: controller.statusMessage!,
                  isError: false,
                  onDismiss: controller.clearMessages,
                ),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: <Widget>[
                    DashboardPage(
                      controller: controller,
                      onOpenExport: () => _selectTab(2),
                      onOpenAutomation: () => _selectTab(3),
                    ),
                    CustomChartsPage(controller: widget.chartsController),
                    ImportExportPage(controller: controller),
                    AutomationPage(controller: controller),
                    HistoryPage(controller: controller),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: tokens.hairline)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectTab,
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.monitor_heart_outlined),
                  selectedIcon: Icon(Icons.monitor_heart_rounded),
                  label: 'Resumo',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_graph_outlined),
                  selectedIcon: Icon(Icons.auto_graph_rounded),
                  label: 'Gráficos',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_zip_outlined),
                  selectedIcon: Icon(Icons.folder_zip_rounded),
                  label: 'Exportação',
                ),
                NavigationDestination(
                  icon: Icon(Icons.cloud_sync_outlined),
                  selectedIcon: Icon(Icons.cloud_sync_rounded),
                  label: 'Automação',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: 'Histórico',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isError
        ? scheme.errorContainer
        : scheme.primaryContainer;
    final foreground = isError
        ? scheme.onErrorContainer
        : scheme.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: foreground,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, size: 18, color: foreground),
                onPressed: onDismiss,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
