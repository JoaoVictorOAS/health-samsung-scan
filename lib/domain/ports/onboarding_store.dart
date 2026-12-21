import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';

abstract interface class OnboardingStore {
  Future<OnboardingState> load();

  Future<void> save(OnboardingState state);
}
