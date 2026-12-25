import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_overview.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

import '../helpers/sample_history.dart';

void main() {
  final sample = SampleHistory.load();
  final today = sample.today;

  /// The three workouts of the sample, each as it was done last. Any other one
  /// has a single exercise without muscles, or none when [isEmpty].
  WorkoutPlan planOf(
    String name, {
    String? folderId,
    DateTime? lastDone,
    bool isEmpty = false,
  }) {
    final done = sample.workouts.where((w) => w.name == name).lastOrNull;
    return WorkoutPlan(
      id: slug(name),
      name: name,
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      folderId: folderId,
      lastDone: lastDone,
      exercises: [
        for (final exercise in done?.exercises ?? <PastExercise>[])
          PlannedExercise(
            id: exercise.id,
            exercise: exercise.exercise,
            sets: exercise.sets,
            restSeconds: 120,
          ),
        if (done == null && !isEmpty)
          const PlannedExercise(
            id: 'walk',
            exercise: ExerciseInfo(
              id: 'walk',
              name: 'Walk',
              kind: ExerciseKind.cardio,
              equipment: Equipment.machine,
            ),
            sets: [],
            restSeconds: 0,
          ),
      ],
    );
  }

  final plans = [planOf('Push day'), planOf('Pull day'), planOf('Leg day')];

  List<String> names(List<WorkoutSuggestion> suggestions) => [
    for (final suggestion in suggestions) suggestion.plan.name,
  ];

  PastWorkout workout(DateTime start, {int minutes = 40, String? planId}) =>
      PastWorkout(
        id: '$start',
        planId: planId,
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: start,
        minutes: minutes,
        exercises: const [],
      );

  group('workout time', () {
    test('totals match the sample', () {
      final totals = SampleHistory.expected()['totals'] as Map<String, dynamic>;
      final report = workoutTimeReport(sample.workouts, today: today);

      expect(report.totalWorkouts, totals['workouts']);
      expect(report.perWeek, totals['perWeek']);
      expect(report.averageMinutes, totals['averageMinutes']);
    });

    test('the last 13 calendar weeks are summed per week and name', () {
      final report = workoutTimeReport(sample.workouts, today: today);

      expect(report.recentWorkouts, 32);
      expect(report.recentMinutes, 28 * 60 + 58);
      expect(report.minutesByWeek, hasLength(13));
      expect(report.minutesByWeek.first, 108);
      expect(report.minutesByWeek.last, 56);
      expect(report.averageByName, {
        'Push day': 52,
        'Pull day': 57,
        'Leg day': 54,
      });
    });

    test('a week runs from Monday to Sunday', () {
      final report = workoutTimeReport([
        workout(DateTime(2026, 12, 20, 23, 59), minutes: 10),
        workout(DateTime(2026, 12, 21, 0, 1), minutes: 20),
        workout(DateTime(2026, 9, 27), minutes: 30),
      ], today: today);

      expect(report.minutesByWeek.sublist(11), [10, 20]);
      expect(report.recentWorkouts, 2);
      expect(report.totalWorkouts, 3);
    });

    test('one workout counts as one a week', () {
      final report = workoutTimeReport([workout(today)], today: today);

      expect(report.perWeek, 1);
      expect(report.averageMinutes, 40);
    });

    test('an empty history is all zero', () {
      final report = workoutTimeReport([], today: today);

      expect(report.totalWorkouts, 0);
      expect(report.perWeek, 0);
      expect(report.averageMinutes, 0);
      expect(report.minutesByWeek, everyElement(0));
      expect(report.averageByName, isEmpty);
    });
  });

  group('body weight', () {
    BodyWeightReport report(
      Timeframe frame, [
      List<BodyWeightEntry>? entries,
    ]) => bodyWeightReport(
      entries ?? sample.bodyWeight,
      today: today,
      frame: frame,
    );

    for (final (frame, change, since) in [
      (Timeframe.days7, 0.3, DateTime(2026, 12, 13)),
      (Timeframe.weeks4, 0.7, DateTime(2026, 11, 22)),
      (Timeframe.months6, 1.6, DateTime(2026, 10, 4)),
    ]) {
      test('the change over ${frame.label} matches the sample', () {
        final result = report(frame);

        expect(result.latestKg, 78.4);
        expect(result.changeKg, closeTo(change, 0.001));
        expect(result.changeSince, since);
      });
    }

    test('an entry on the first day of the timeframe is its start', () {
      final result = report(Timeframe.days7, [
        BodyWeightEntry(date: DateTime(2026, 12, 22), kg: 80),
        BodyWeightEntry(date: DateTime(2026, 12, 15), kg: 79),
        BodyWeightEntry(date: DateTime(2026, 12, 1), kg: 77),
      ]);

      expect(result.entries.map((e) => e.kg), [77, 79, 80]);
      expect(result.changeKg, 1);
    });

    test('one entry has no change, none has no weight', () {
      final one = report(Timeframe.days7, [sample.bodyWeight.last]);
      final none = report(Timeframe.days7, []);

      expect(one.latestKg, 78.4);
      expect(one.changeKg, isNull);
      expect(one.changeSince, isNull);
      expect(none.latestKg, isNull);
      expect(none.entries, isEmpty);
    });
  });

  group('suggestions', () {
    List<WorkoutSuggestion> suggest(
      List<WorkoutPlan> from, {
      List<PastWorkout>? history,
    }) => workoutSuggestions(from, history ?? sample.workouts, today: today);

    test('on 22 December push day comes first and says why', () {
      final suggestions = suggest(plans);

      expect(names(suggestions), ['Push day', 'Pull day', 'Leg day']);
      expect(suggestions.first.restedMuscles, [Muscle.chest, Muscle.shoulders]);
      expect(
        suggestions.skip(1).map((s) => s.restedMuscles),
        everyElement(isEmpty),
      );
    });

    test('never done workouts come first, in list order', () {
      final suggestions = suggest([
        planOf('Push day'),
        planOf('New one'),
        planOf('New two'),
      ]);

      expect(names(suggestions), ['New one', 'New two', 'Push day']);
      expect(suggestions.first.restedMuscles, isEmpty);
    });

    test('one without exercises only comes when all are without', () {
      final empty = planOf('Only a name', isEmpty: true);
      final other = planOf('Another name', isEmpty: true);

      expect(names(suggest([empty, planOf('Push day')])), ['Push day']);
      expect(names(suggest([empty, planOf('In a folder', folderId: 'f')])), [
        'In a folder',
      ]);
      expect(names(suggest([empty, other])), ['Only a name', 'Another name']);
    });

    test('folder workouts need to be done in the last 30 days', () {
      final suggestions = suggest([
        planOf('Unused', folderId: 'f'),
        planOf('Long ago', folderId: 'f', lastDone: DateTime(2026, 11, 21)),
        planOf('In time', folderId: 'f', lastDone: DateTime(2026, 11, 22)),
        planOf('Push day', folderId: 'f'),
      ]);

      expect(names(suggestions), ['In time', 'Push day']);
    });

    test('if all are in folders and none is recent, all are suggested', () {
      final suggestions = suggest([
        planOf('Recent-ish', folderId: 'f', lastDone: DateTime(2026, 8, 1)),
        planOf('Unused', folderId: 'f'),
        planOf('Long ago', folderId: 'f', lastDone: DateTime(2026, 7, 1)),
      ], history: []);

      expect(names(suggestions), ['Unused', 'Long ago', 'Recent-ish']);
    });

    test('when all was trained yesterday the longest ago leads', () {
      final yesterday = DateTime(2026, 12, 21, 8);
      final history = [
        for (final plan in plans)
          PastWorkout(
            id: plan.id,
            planId: plan.id,
            name: plan.name,
            style: plan.style,
            color: plan.color,
            startedAt: yesterday,
            minutes: 40,
            exercises: [
              for (final planned in plan.exercises)
                PastExercise(
                  id: planned.id,
                  exercise: planned.exercise,
                  sets: planned.sets,
                ),
            ],
          ),
      ];
      final suggestions = suggest(plans, history: history);

      expect(names(suggestions), ['Push day', 'Pull day', 'Leg day']);
      expect(suggestions.first.restedMuscles, isEmpty);
    });

    test('a first card with one muscle trained yesterday says nothing', () {
      final suggestions = suggest([planOf('Leg day')]);

      expect(suggestions.single.restedMuscles, isEmpty);
    });

    test('with one workout only, the plan is still suggested', () {
      final suggestions = suggest(plans, history: [sample.workouts.first]);

      expect(names(suggestions), ['Pull day', 'Leg day', 'Push day']);
      expect(suggestions.first.restedMuscles, [Muscle.back, Muscle.shoulders]);
    });

    test('without history nothing is said about rest', () {
      final suggestions = suggest(plans, history: []);

      expect(names(suggestions), ['Push day', 'Pull day', 'Leg day']);
      expect(suggestions.first.restedMuscles, isEmpty);
    });

    test('a workout without a muscle never waits', () {
      final empty = WorkoutPlan(
        id: 'empty',
        name: 'Empty',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        exercises: [
          PlannedExercise(
            id: 'run',
            exercise: ExerciseInfo(
              id: 'run',
              name: 'Run',
              kind: ExerciseKind.cardio,
              equipment: Equipment.machine,
            ),
            sets: const [SetEntry.cardio(seconds: 600, level: 3)],
            restSeconds: 0,
          ),
        ],
      );
      final suggestions = suggest([planOf('Leg day'), empty]);

      expect(names(suggestions), ['Empty', 'Leg day']);
      expect(suggestions.first.restedMuscles, isEmpty);
    });
  });

  test('All measures the body weight from the first entry', () {
    final report = bodyWeightReport(
      [
        BodyWeightEntry(date: DateTime(2024, 3, 1), kg: 70),
        BodyWeightEntry(date: DateTime(2025, 3, 1), kg: 76),
        BodyWeightEntry(date: DateTime(2026, 12, 20), kg: 78),
      ],
      today: DateTime(2026, 12, 22),
      frame: Timeframe.all,
    );

    expect(report.changeKg, 8);
    expect(report.changeSince, DateTime(2024, 3, 1));
  });
}
