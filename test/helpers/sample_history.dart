import 'dart:convert';
import 'dart:io';

import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

const _data = 'docs/design/data';

/// The history every prototype shows, as the domain sees it.
class SampleHistory {
  SampleHistory._(Map<String, dynamic> json)
    : today = DateTime.parse(json['today'] as String),
      weeklyGoal = json['weeklyGoal'] as int,
      exercises = {
        for (final Map<String, dynamic> e in json['exercises'])
          e['name'] as String: _exercise(e),
      },
      bodyWeight = [
        for (final Map<String, dynamic> e in json['bodyWeight'])
          BodyWeightEntry(
            date: DateTime.parse(e['date'] as String),
            kg: (e['kg'] as num).toDouble(),
          ),
      ] {
    workouts = [
      for (final (index, Map<String, dynamic> w)
          in (json['workouts'] as List).cast<Map<String, dynamic>>().indexed)
        _workout(index, w),
    ];
  }

  factory SampleHistory.load() => SampleHistory._(_read('sample_history.json'));

  /// The expected results for this history.
  static Map<String, dynamic> expected() => _read('expected_insights.json');

  static Map<String, dynamic> _read(String file) =>
      jsonDecode(File('$_data/$file').readAsStringSync())
          as Map<String, dynamic>;

  /// Tuesday, 22 December 2026.
  final DateTime today;
  final int weeklyGoal;

  /// By name.
  final Map<String, ExerciseInfo> exercises;

  /// Oldest first.
  final List<BodyWeightEntry> bodyWeight;

  /// Oldest first.
  late final List<PastWorkout> workouts;

  PastWorkout _workout(int index, Map<String, dynamic> json) => PastWorkout(
    id: 'workout-$index',
    planId: slug(json['workout'] as String),
    name: json['workout'] as String,
    style: CoverStyle.mosaic,
    color: CoverColor.orange,
    startedAt: DateTime.parse('${json['date']} ${json['startTime']}'),
    minutes: json['minutes'] as int,
    mood: json['mood'] as int?,
    exercises: [
      for (final Map<String, dynamic> e in json['exercises'])
        PastExercise(
          id: 'workout-$index-${slug(e['name'] as String)}',
          exercise: exercises[e['name']]!,
          sets: [
            for (final Map<String, dynamic> set in e['sets'])
              SetEntry.strength(
                reps: set['reps'] as int,
                kg: (set['kg'] as num).toDouble(),
              ),
          ],
        ),
    ],
  );
}

String slug(String name) => name.toLowerCase().replaceAll(' ', '-');

/// The sample file names no equipment, the prototypes do.
const _equipment = {
  'Bench press': Equipment.barbell,
  'Overhead press': Equipment.barbell,
  'Incline dumbbell': Equipment.dumbbell,
  'Lateral raise': Equipment.dumbbell,
  'Barbell row': Equipment.barbell,
  'Lat pulldown': Equipment.cable,
  'Face pull': Equipment.cable,
  'Hammer curl': Equipment.dumbbell,
  'Front squat': Equipment.barbell,
  'Romanian deadlift': Equipment.barbell,
  'Leg press': Equipment.machine,
  'Calf raise': Equipment.machine,
};

ExerciseInfo _exercise(Map<String, dynamic> json) {
  Muscle muscle(Object? label) =>
      Muscle.values.firstWhere((m) => m.label == label);
  final name = json['name'] as String;
  return ExerciseInfo(
    id: slug(name),
    name: name,
    kind: ExerciseKind.strength,
    equipment: _equipment[name]!,
    main: muscle(json['main']),
    helpers: [for (final helper in json['helpers']) muscle(helper)],
  );
}
