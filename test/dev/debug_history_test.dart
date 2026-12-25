import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/debug_history.dart';

final _today = DateTime(2026, 12, 24, 18);

/// Every bundled exercise.
final _all = {
  for (final match in RegExp(
    'slug = "(.+)"',
  ).allMatches(File('assets/gym_exercises_complete.toml').readAsStringSync()))
    match[1]!,
};

void main() {
  final history = buildDebugHistory(today: _today, known: _all);
  final workouts = history.workouts;

  test('covers two years and ends yesterday', () {
    expect(workouts.first.startedAt!.year, 2024);
    expect(
      workouts.last.startedAt,
      isA<DateTime>()
          .having((d) => d.day, 'day', 23)
          .having((d) => d.month, 'month', 12),
    );
    final starts = [for (final workout in workouts) workout.startedAt!];
    expect(starts, [...starts]..sort());
    // 3 to 4 a week, without the breaks.
    expect(workouts.length, inInclusiveRange(290, 380));
  });

  test('has folders, covers, moods, notes and body weights', () {
    expect(history.folders, hasLength(1));
    expect(
      history.plans.where((plan) => plan.template.folderId == null),
      isNotEmpty,
    );
    expect(
      history.plans.map((plan) => plan.template.coverStyle).toSet(),
      hasLength(4),
    );
    expect(
      history.plans.map((plan) => plan.template.coverColor).toSet(),
      hasLength(5),
    );
    expect(workouts.where((w) => w.mood != null), isNotEmpty);
    final moods = [for (final workout in workouts) ?workout.mood];
    expect(moods.toSet(), {1, 2, 3, 4, 5});
    // Bad days are rare.
    final bad = moods.where((mood) => mood == 1).length;
    expect(bad, lessThan(moods.length * .1));
    expect(workouts.where((w) => w.notes != null), isNotEmpty);
    expect(history.weights.length, greaterThan(100));
    // Or they would go to the health app of the phone.
    expect(history.weights.every((entry) => entry.isMadeUp), isTrue);
  });

  test('has every kind of exercise, and each one of the list exists', () {
    final used = {
      for (final workout in workouts)
        for (final exercise in workout.exercises) exercise.exerciseSlug,
    };
    expect(used, hasLength(23));
    expect(used.difference(_all), isEmpty);
    List<double> weights(String slug) => [
      for (final workout in workouts)
        for (final exercise in workout.exercises)
          if (exercise.exerciseSlug == slug)
            for (final set in exercise.sets) set.actualWeight ?? 0,
    ];
    // Without added weight at first, with it later, and never with it.
    expect(weights('pull-up').first, 0);
    expect(weights('pull-up').last, greaterThan(5));
    expect(weights('push-up').toSet(), {0});
    final bike = workouts
        .expand((w) => w.exercises)
        .firstWhere((e) => e.exerciseSlug == 'stationary-bike');
    expect(bike.sets.single.actualDifficulty, greaterThan(0));
    expect(bike.sets.single.actualDurationSeconds, greaterThan(0));
  });

  test('makes slow progress, with different weights in some exercises', () {
    final bench = [
      for (final workout in workouts)
        for (final exercise in workout.exercises)
          if (exercise.exerciseSlug == 'bench-press')
            [for (final set in exercise.sets) set.actualWeight!],
    ];
    expect(bench.last.last, greaterThan(bench.first.last + 15));
    expect(bench.where((sets) => sets.toSet().length > 1), isNotEmpty);
  });

  test('is the same every time, and plans what was done last', () {
    final again = buildDebugHistory(today: _today, known: _all);

    List<Object?> content(DebugHistory of) => [
      for (final workout in of.workouts)
        [
          workout.name,
          workout.startedAt,
          for (final exercise in workout.exercises)
            for (final set in exercise.sets) set.actualWeight,
        ].join(' '),
    ];
    expect(content(again), content(history));
    final push = history.plans.first.template;
    final last = workouts.lastWhere((w) => w.templateId == push.id);
    expect(
      history.plans.first.exercises.first.sets.map((s) => s.targetWeight),
      last.exercises.first.sets.map((s) => s.actualWeight),
    );
  });

  test('leaves out exercises that are not there', () {
    final few = buildDebugHistory(today: _today, known: {'squat'});

    expect(
      few.workouts
          .expand((w) => w.exercises)
          .map((e) => e.exerciseSlug)
          .toSet(),
      {'squat'},
    );
  });
}
