import 'dart:async';

import 'package:health_samsung_scan/di/app_dependencies.dart';
import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/pages/home_shell_page.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class HealthSamsungScanApp extends StatefulWidget {
  const HealthSamsungScanApp({
    super.key,
    required this.dependencies,
    this.themeMode = ThemeMode.system,
  });

  final AppDependencies dependencies;
  final ThemeMode themeMode;

  @override
  State<HealthSamsungScanApp> createState() => _HealthSamsungScanAppState();
}

class _HealthSamsungScanAppState extends State<HealthSamsungScanApp>
    with WidgetsBindingObserver {
  late final DashboardController _controller;
  late final CustomChartsController _chartsController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = widget.dependencies.createDashboardController();
    _chartsController = widget.dependencies.createCustomChartsController(
      _controller,
    );
    unawaited(_controller.initialize());
    unawaited(_chartsController.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.refreshOnAppResume());
        _controller.resumeLiveMonitoring();
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _controller.pauseLiveMonitoring();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chartsController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Health Samsung Scan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: widget.themeMode,
      home: HomeShellPage(
        controller: _controller,
        chartsController: _chartsController,
      ),
    );
  }
}
