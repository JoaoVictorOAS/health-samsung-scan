import 'package:health_samsung_scan/presentation/controllers/custom_charts_controller.dart';
import 'package:health_samsung_scan/presentation/controllers/dashboard_controller.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:health_samsung_scan/presentation/widgets/onboarding/onboarding_hero_art.dart';
import 'package:health_samsung_scan/presentation/widgets/onboarding/onboarding_step_views.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.dashboardController,
    required this.chartsController,
    required this.initialStepGoal,
    required this.onFinish,
    this.onCancelRevisit,
  });

  final DashboardController dashboardController;
  final CustomChartsController chartsController;
  final int initialStepGoal;
  final Future<void> Function(int stepGoal) onFinish;
  final VoidCallback? onCancelRevisit;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const int _totalSteps = 5;

  late final PageController _pageController;
  late int _selectedStepGoal;
  int _currentIndex = 0;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _selectedStepGoal = widget.initialStepGoal;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  OnboardingChapter get _currentChapter =>
      OnboardingChapter.values[_currentIndex];

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final accent = _currentChapter.accentColor(tokens);

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 48,
                    child: _currentIndex > 0
                        ? IconButton(
                            key: const Key('onboarding_back_button'),
                            tooltip: 'Voltar',
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: _isFinishing
                                ? null
                                : () => _goToPage(_currentIndex - 1),
                          )
                        : widget.onCancelRevisit != null
                        ? IconButton(
                            tooltip: 'Fechar tour',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _isFinishing
                                ? null
                                : widget.onCancelRevisit,
                          )
                        : null,
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (var i = 0; i < _totalSteps; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 6,
                            width: i == _currentIndex ? 28 : 8,
                            decoration: BoxDecoration(
                              color: i == _currentIndex
                                  ? accent
                                  : i < _currentIndex
                                  ? accent.withValues(alpha: 0.45)
                                  : tokens.hairline,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 68,
                    child: _currentIndex < _totalSteps - 1
                        ? TextButton(
                            key: const Key('onboarding_skip_button'),
                            onPressed: _isFinishing ? null : _handleFinish,
                            child: Text(
                              'Pular',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tokens.textSecondary,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentIndex = index);
                },
                children: <Widget>[
                  const WelcomeStepView(),
                  HealthConnectStepView(
                    dashboardController: widget.dashboardController,
                  ),
                  GoogleDriveStepView(
                    dashboardController: widget.dashboardController,
                  ),
                  AiChartsStepView(chartsController: widget.chartsController),
                  ReadyStepView(
                    dashboardController: widget.dashboardController,
                    chartsController: widget.chartsController,
                    selectedStepGoal: _selectedStepGoal,
                    onSelectStepGoal: (goal) {
                      setState(() => _selectedStepGoal = goal);
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  widget.dashboardController,
                  widget.chartsController,
                ]),
                builder: (context, _) {
                  return SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('onboarding_primary_cta'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 54),
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: _isFinishing ? null : _handlePrimaryAction,
                      child: _isFinishing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_resolvePrimaryLabel()),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _resolvePrimaryLabel() {
    switch (_currentIndex) {
      case 0:
        return 'Começar';
      case 1:
        return widget.dashboardController.hasHealthPermissions
            ? 'Continuar'
            : 'Configurar depois';
      case 2:
        return widget.dashboardController.hasDriveWritePermission
            ? 'Continuar'
            : 'Configurar depois';
      case 3:
        return widget.chartsController.aiSettings.isConfigured
            ? 'Continuar'
            : 'Continuar sem IA';
      default:
        return 'Explorar meu painel';
    }
  }

  Future<void> _handlePrimaryAction() async {
    if (_currentIndex < _totalSteps - 1) {
      await _goToPage(_currentIndex + 1);
      return;
    }
    await _handleFinish();
  }

  Future<void> _goToPage(int index) {
    return _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleFinish() async {
    setState(() => _isFinishing = true);
    try {
      await widget.onFinish(_selectedStepGoal);
    } finally {
      if (mounted) {
        setState(() => _isFinishing = false);
      }
    }
  }
}
