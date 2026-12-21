import 'dart:async';

import 'package:health_samsung_scan/di/app_dependencies.dart';
import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/pages/home_shell_page.dart';
import 'package:health_samsung_scan/presentation/pages/onboarding_page.dart';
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
  bool _onboardingLoaded = false;
  bool _showOnboarding = false;
  bool _isRevisit = false;
  int _preferredStepGoal = OnboardingState.defaultDailyStepGoal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = widget.dependencies.createDashboardController();
    _chartsController = widget.dependencies.createCustomChartsController(
      _controller,
    );
    unawaited(_loadOnboardingState());
    unawaited(_controller.initialize());
    unawaited(_chartsController.initialize());
  }

  Future<void> _loadOnboardingState() async {
    final state = await widget.dependencies.onboardingStore.load();
    if (!mounted) {
      return;
    }
    setState(() {
      _onboardingLoaded = true;
      _showOnboarding = !state.completed;
      _isRevisit = false;
      _preferredStepGoal = state.preferredDailyStepGoal;
    });
  }

  Future<void> _completeOnboarding(int stepGoal) async {
    final state = await widget.dependencies.completeOnboardingUseCase.execute(
      preferredDailyStepGoal: stepGoal,
    );
    await _chartsController.initialize();
    if (!mounted) {
      return;
    }
    setState(() {
      _preferredStepGoal = state.preferredDailyStepGoal;
      _showOnboarding = false;
      _isRevisit = false;
    });
  }

  void _openOnboardingTour() {
    setState(() {
      _showOnboarding = true;
      _isRevisit = true;
    });
  }

  void _closeOnboardingRevisit() {
    setState(() {
      _showOnboarding = false;
      _isRevisit = false;
    });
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
    final Widget home;
    if (!_onboardingLoaded) {
      home = const Scaffold(body: SizedBox.shrink());
    } else if (_showOnboarding) {
      home = OnboardingPage(
        key: const ValueKey<String>('onboarding_page'),
        dashboardController: _controller,
        chartsController: _chartsController,
        initialStepGoal: _preferredStepGoal,
        onFinish: _completeOnboarding,
        onCancelRevisit: _isRevisit ? _closeOnboardingRevisit : null,
      );
    } else {
      home = HomeShellPage(
        key: const ValueKey<String>('home_shell_page'),
        controller: _controller,
        chartsController: _chartsController,
        onOpenOnboarding: _openOnboardingTour,
      );
    }

    return MaterialApp(
      title: 'Health Samsung Scan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: widget.themeMode,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: home,
      ),
    );
  }
}
