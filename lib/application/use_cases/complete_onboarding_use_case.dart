import 'package:health_samsung_scan/application/use_cases/manage_custom_dashboards_use_case.dart';
import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/domain/ports/onboarding_store.dart';

class CompleteOnboardingUseCase {
  const CompleteOnboardingUseCase({
    required this._onboardingStore,
    required this._dashboardsUseCase,
  });

  static const String defaultStepsGaugeId = 'default_steps_gauge';

  final OnboardingStore _onboardingStore;
  final ManageCustomDashboardsUseCase _dashboardsUseCase;

  Future<OnboardingState> execute({required int preferredDailyStepGoal}) async {
    final safeGoal = preferredDailyStepGoal.clamp(2000, 50000);
    final completedState = OnboardingState(
      completed: true,
      completedAtUtc: DateTime.now().toUtc(),
      preferredDailyStepGoal: safeGoal,
    );
    await _onboardingStore.save(completedState);

    final dashboards = await _dashboardsUseCase.loadOrInitialize();
    for (final tab in dashboards) {
      for (final widget in tab.widgets) {
        if (widget.id == defaultStepsGaugeId &&
            widget.goalValue != safeGoal.toDouble()) {
          await _dashboardsUseCase.updateWidget(
            dashboardId: tab.id,
            widget: widget.copyWith(goalValue: safeGoal.toDouble()),
          );
        }
      }
    }

    return completedState;
  }
}
