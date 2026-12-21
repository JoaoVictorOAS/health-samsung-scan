import 'package:flutter_test/flutter_test.dart';
import 'package:health_samsung_scan/domain/entities/onboarding_state.dart';
import 'package:health_samsung_scan/infrastructure/storage/shared_prefs_onboarding_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'loads initial state, persists updates, and recovers from corrupt JSON',
    () async {
      final store = SharedPrefsOnboardingStore();

      final initial = await store.load();
      expect(initial.completed, isFalse);
      expect(initial.preferredDailyStepGoal, 10000);

      final completedAt = DateTime.utc(2026, 12, 21, 19, 30);
      final updated = OnboardingState(
        completed: true,
        completedAtUtc: completedAt,
        preferredDailyStepGoal: 12000,
      );
      await store.save(updated);

      final reloaded = await store.load();
      expect(reloaded, updated);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SharedPrefsOnboardingStore.storageKey,
        '{not-valid-json',
      );
      expect(await store.load(), const OnboardingState.initial());
    },
  );
}
