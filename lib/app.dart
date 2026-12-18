import 'dart:async';

import 'package:health_samsung_scan/di/app_dependencies.dart';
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

class _HealthSamsungScanAppState extends State<HealthSamsungScanApp> {
  late final DashboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.dependencies.createDashboardController();
    unawaited(_controller.initialize());
  }

  @override
  void dispose() {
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
      home: HomeShellPage(controller: _controller),
    );
  }
}
