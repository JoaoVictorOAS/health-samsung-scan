import 'package:flutter/foundation.dart';

@immutable
class OnboardingState {
  const OnboardingState({
    this.completed = false,
    this.completedAtUtc,
    this.preferredDailyStepGoal = defaultDailyStepGoal,
  });

  const OnboardingState.initial()
    : completed = false,
      completedAtUtc = null,
      preferredDailyStepGoal = defaultDailyStepGoal;

  const OnboardingState.completedDefault()
    : completed = true,
      completedAtUtc = null,
      preferredDailyStepGoal = defaultDailyStepGoal;

  static const int defaultDailyStepGoal = 10000;
  static const List<int> stepGoalPresets = <int>[6000, 8000, 10000, 12000];

  final bool completed;
  final DateTime? completedAtUtc;
  final int preferredDailyStepGoal;

  OnboardingState copyWith({
    bool? completed,
    DateTime? completedAtUtc,
    bool clearCompletedAt = false,
    int? preferredDailyStepGoal,
  }) {
    return OnboardingState(
      completed: completed ?? this.completed,
      completedAtUtc: clearCompletedAt
          ? null
          : (completedAtUtc ?? this.completedAtUtc),
      preferredDailyStepGoal:
          preferredDailyStepGoal ?? this.preferredDailyStepGoal,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'completed': completed,
      if (completedAtUtc != null)
        'completed_at_utc': completedAtUtc!.toUtc().toIso8601String(),
      'preferred_daily_step_goal': preferredDailyStepGoal,
    };
  }

  static OnboardingState fromJson(Map<String, Object?> json) {
    final rawCompleted = json['completed'];
    final rawDate = json['completed_at_utc'];
    final rawGoal = json['preferred_daily_step_goal'];
    final parsedGoal = rawGoal is num && rawGoal.isFinite
        ? rawGoal.toInt().clamp(2000, 50000)
        : defaultDailyStepGoal;
    final parsedDate = rawDate is String
        ? DateTime.tryParse(rawDate)?.toUtc()
        : null;

    return OnboardingState(
      completed: rawCompleted is bool ? rawCompleted : false,
      completedAtUtc: parsedDate,
      preferredDailyStepGoal: parsedGoal,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is OnboardingState &&
        other.completed == completed &&
        other.completedAtUtc == completedAtUtc &&
        other.preferredDailyStepGoal == preferredDailyStepGoal;
  }

  @override
  int get hashCode =>
      Object.hash(completed, completedAtUtc, preferredDailyStepGoal);
}
