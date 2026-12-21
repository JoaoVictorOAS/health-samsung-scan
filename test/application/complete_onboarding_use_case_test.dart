import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/application/use_cases/complete_onboarding_use_case.dart';
import 'package:health_samsung_scan/application/use_cases/manage_custom_dashboards_use_case.dart';
import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/domain/ports/custom_dashboard_store.dart';
import 'package:health_samsung_scan/domain/ports/onboarding_store.dart';

class _MemOnboardingStore implements OnboardingStore {
  OnboardingState state = const OnboardingState.initial();

  @override
  Future<OnboardingState> load() async => state;

  @override
  Future<void> save(OnboardingState value) async {
    state = value;
  }
}

class _MemDashboardStore implements CustomDashboardStore {
  List<CustomDashboardTab> tabs = <CustomDashboardTab>[];

  @override
  Future<List<CustomDashboardTab>> loadDashboards() async =>
      List<CustomDashboardTab>.from(tabs);

  @override
  Future<void> saveDashboards(List<CustomDashboardTab> dashboards) async {
    tabs = List<CustomDashboardTab>.from(dashboards);
  }
}

void main() {
  test('CompleteOnboardingUseCase saves completion, clamps goal, and updates steps gauge', () async {
    final onboardingStore = _MemOnboardingStore();
    final dashboardStore = _MemDashboardStore();
    final dashboardsUseCase = ManageCustomDashboardsUseCase(
      store: dashboardStore,
    );
    final useCase = CompleteOnboardingUseCase(
      onboardingStore: onboardingStore,
      dashboardsUseCase: dashboardsUseCase,
    );

    final result = await useCase.execute(preferredDailyStepGoal: 12000);
    expect(result.completed, isTrue);
    expect(result.completedAtUtc, isNotNull);
    expect(result.preferredDailyStepGoal, 12000);
    expect(onboardingStore.state, result);

    final dashboards = await dashboardsUseCase.loadOrInitialize();
    final gauge = dashboards.first.widgets.firstWhere(
      (w) => w.id == CompleteOnboardingUseCase.defaultStepsGaugeId,
    );
    expect(gauge.goalValue, 12000.0);

    final clampedLow = await useCase.execute(preferredDailyStepGoal: 500);
    expect(clampedLow.preferredDailyStepGoal, 2000);
  });
}
