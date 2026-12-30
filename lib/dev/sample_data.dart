import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/cover.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/insights.dart';
import '../domain/lighter.dart';
import '../domain/muscle.dart';
import '../domain/plan.dart';
import '../domain/plan_trace.dart';
import '../domain/profile.dart';
import '../domain/session.dart';
import '../domain/set_drafts.dart';
import '../domain/set_start.dart';
import '../domain/similarity.dart';
import '../domain/stores.dart';
import '../services/bundled_exercises.dart';
import 'sample_catalog_json.dart';
import 'sample_history_json.dart';

/// Thrown by every command of the failing variant.
// policy: allow-public-api screens and their tests catch it.
class SampleFailure implements Exception {
  const SampleFailure();

  @override
  String toString() => 'SampleFailure: the sample is set to fail';
}

/// What all sample stores read and change. One notification for everything, so
/// no store can miss a change of another.
// policy: allow-public-api shared by the sample store files.
class SampleData extends ChangeNotifier {
  SampleData({required this.now, this.fails = false});

  final Clock now;
  final bool fails;

  Profile? profile = const Profile(name: 'Alex');
  final exercises = <ExerciseInfo>[];
  final deletedExercises = <String>{};
  final folders = <PlanFolder>[];
  final plans = <WorkoutPlan>[];

  /// Newest first.
  final history = <PastWorkout>[];

  /// Oldest first.
  final bodyWeights = <BodyWeightEntry>[];
  RunningWorkout? running;

  /// What [running] keeps of its plan.
  PlanTrace? trace;

  /// The offer of the running workout after a break.
  Lighter? lighter;
  RestTimer? rest;

  /// The "Keep going" and the last question of "Still training?".
  DateTime? keptAt;
  DateTime? askedFor;

  /// The cardio clock of each exercise that has one.
  final clocks = <String, CardioClock>{};

  /// Changes an earlier version of the app left unsaved.
  WorkoutPlan? unsaved;

  /// Exercises of the running workout that were planned with different weights.
  final ownWeights = <String>{};
  final plates = <String, List<double>>{};
  final drafts = SetDrafts();

  /// By set id: what an open set had before it took over a logged weight.
  final untaken = <String, SetEntry>{};

  /// The set the rest follows.
  String? restSetId;

  /// The exercises that were switched out, oldest first.
  final switches = <ExerciseSwitch>[];
  int _ids = 0;

  String nextId(String prefix) => '$prefix-${++_ids}';

  DateTime get today {
    final time = now();
    return DateTime(time.year, time.month, time.day);
  }

  void changed() => notifyListeners();

  /// Every command starts here.
  void command() {
    if (fails) throw const SampleFailure();
  }

  ExerciseInfo exerciseNamed(String name) =>
      exercises.firstWhere((exercise) => exercise.name == name);

  int uses(String exerciseId) => history
      .where((w) => w.exercises.any((e) => e.exercise.id == exerciseId))
      .length;

  /// The sets of the newest workout with this exercise.
  List<SetEntry> lastSets(String exerciseId, {String? planId}) =>
      lastTime(history, exerciseId, planId: planId);

  /// Keeps [history] sorted.
  void addWorkout(PastWorkout workout) {
    history.add(workout);
    history.sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  /// One entry per day: today, or the day [on]. Null takes it away.
  void putBodyWeight(double? kg, {DateTime? on}) {
    final day = on ?? today;
    bodyWeights.removeWhere((entry) => entry.date == day);
    if (kg != null) bodyWeights.add(BodyWeightEntry(date: day, kg: kg));
    bodyWeights.sort((a, b) => a.date.compareTo(b.date));
  }

  void loadExercises() {
    for (final raw in _catalog['exercises'] as List) {
      final main = raw['main'] as String?;
      final name = raw['name'] as String;
      exercises.add(
        ExerciseInfo(
          id: slug(name),
          name: name,
          kind: main == null ? ExerciseKind.cardio : ExerciseKind.strength,
          equipment: Equipment.values.byName(
            (raw['equipment'] as String).toLowerCase(),
          ),
          main: main == null ? null : _muscle(main),
          helpers: List.unmodifiable([
            for (final helper in raw['helpers'] as List) _muscle('$helper'),
          ]),
          parts: _sampleParts[name] ?? const {},
          alsoWorks: _sampleAlsoWorks[name] ?? const [],
          steps: List.unmodifiable((raw['steps'] as List).cast<String>()),
          loadsPlates: BundledExercises.plateMachines.contains(slug(name)),
        ),
      );
    }
  }

  /// The workouts of the prototype. Without [all] only the three of
  /// "Push pull legs", outside any folder.
  void loadPlans({bool all = true}) {
    if (all) {
      for (final name in _catalog['folders'] as List) {
        folders.add(PlanFolder(id: slug('$name'), name: '$name'));
      }
    }
    for (final raw in _catalog['plans'] as List) {
      final folder = raw['folder'] as String?;
      if (folder != null && !all) continue;
      plans.add(_plan(raw as Map<String, dynamic>));
    }
  }

  WorkoutPlan _plan(Map<String, dynamic> raw) {
    final id = slug(raw['name'] as String);
    final folder = raw['folder'] as String?;
    var row = 0;
    return WorkoutPlan(
      id: id,
      name: raw['name'] as String,
      style: CoverStyle.values.byName(raw['style'] as String),
      color: CoverColor.values.byName(raw['color'] as String),
      folderId: folder == null ? null : slug(folder),
      exercises: List.unmodifiable([
        for (final exercise in raw['exercises'] as List)
          PlannedExercise(
            id: '$id-${++row}',
            exercise: exerciseNamed(exercise['name'] as String),
            restSeconds: exercise['rest'] as int,
            sets: List.unmodifiable([
              for (final set in exercise['sets'] as List)
                SetEntry.strength(
                  reps: set[0] as int,
                  kg: (set[1] as num).toDouble(),
                ),
            ]),
          ),
      ]),
    );
  }

  /// The history and body weights of sample_history.json from [since] on. Needs
  /// the exercises and plans.
  void loadHistory({DateTime? since}) {
    final json = jsonDecode(sampleHistoryJson) as Map<String, dynamic>;
    var number = 0;
    for (final raw in json['workouts'] as List) {
      final start = DateTime.parse('${raw['date']} ${raw['startTime']}');
      number++;
      if (since != null && start.isBefore(since)) continue;
      addWorkout(_workout('w$number', start, raw as Map<String, dynamic>));
    }
    for (final raw in json['bodyWeight'] as List) {
      final date = DateTime.parse(raw['date'] as String);
      // A week earlier, so that there is a change to show.
      if (since != null &&
          date.isBefore(since.subtract(const Duration(days: 7)))) {
        continue;
      }
      bodyWeights.add(
        BodyWeightEntry(date: date, kg: (raw['kg'] as num).toDouble()),
      );
    }
  }

  PastWorkout _workout(String id, DateTime start, Map<String, dynamic> raw) {
    final plan = plans.firstWhere((plan) => plan.name == raw['workout']);
    var row = 0;
    return PastWorkout(
      id: id,
      planId: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      startedAt: start,
      minutes: raw['minutes'] as int,
      mood: raw['mood'] as int?,
      note: raw['note'] as String? ?? '',
      exercises: List.unmodifiable([
        for (final exercise in raw['exercises'] as List)
          PastExercise(
            id: '$id-${++row}',
            exercise: exerciseNamed(exercise['name'] as String),
            sets: List.unmodifiable([
              for (final set in exercise['sets'] as List)
                SetEntry.strength(
                  reps: set['reps'] as int,
                  kg: (set['kg'] as num).toDouble(),
                ),
            ]),
          ),
      ]),
    );
  }
}

/// What the activation of the bundled exercises says of the parts, for the
/// samples, which have none.
const Map<String, Map<Muscle, MusclePart>> _sampleParts = {
  'Front squat': {Muscle.core: MusclePart.abs},
  'Romanian deadlift': {Muscle.back: MusclePart.lowerBack},
  'Barbell row': {Muscle.back: MusclePart.lats},
  'Lat pulldown': {Muscle.back: MusclePart.lats},
  'Pull-up': {Muscle.back: MusclePart.lats},
  'Face pull': {
    Muscle.shoulders: MusclePart.rearShoulders,
    Muscle.back: MusclePart.traps,
  },
  'Bench press': {
    Muscle.chest: MusclePart.chest,
    Muscle.shoulders: MusclePart.frontShoulders,
  },
  'Incline dumbbell': {
    Muscle.chest: MusclePart.upperChest,
    Muscle.shoulders: MusclePart.frontShoulders,
  },
  'Push-up': {Muscle.chest: MusclePart.chest},
  'Overhead press': {Muscle.shoulders: MusclePart.frontShoulders},
  'Lateral raise': {Muscle.shoulders: MusclePart.sideShoulders},
  'Plank': {
    Muscle.core: MusclePart.abs,
    Muscle.shoulders: MusclePart.frontShoulders,
  },
  'Hanging leg raise': {Muscle.core: MusclePart.abs},
};

const Map<String, List<MusclePart>> _sampleAlsoWorks = {
  'Lat pulldown': [MusclePart.middleBack],
  'Pull-up': [MusclePart.middleBack],
  'Barbell row': [MusclePart.middleBack, MusclePart.lowerBack],
  'Plank': [MusclePart.obliques],
  'Hanging leg raise': [MusclePart.obliques],
};

final Map<String, dynamic> _catalog =
    jsonDecode(sampleCatalogJson) as Map<String, dynamic>;

/// `Bench press` is `bench-press`, as in the database.
// policy: allow-public-api ids of new sample exercises are built the same way.
String slug(String name) =>
    name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');

Muscle _muscle(String label) =>
    Muscle.values.firstWhere((muscle) => muscle.label == label);
