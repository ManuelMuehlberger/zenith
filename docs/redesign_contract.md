# Redesign contract

The Dart API that lets all packages of the [redesign plan](redesign_plan.md) work at the same time: screens build against it before the components and the data behind it exist. It was checked with `flutter analyze` on Flutter 3.50.4.

## Rules

1. F1 and F2 copy these files as they are. After that the signatures are frozen.
2. A package that needs a change does not work around it. It opens a small pull request that changes only the contract file, its fake or shell, and this document. That one is merged first.
3. Adding an optional parameter or a new method is fine. Renaming or removing something needs a check of every open branch.
4. Weights are kilograms, dates are local time, lists are unmodifiable.
5. Imports go in one direction only:

| Folder | Content | May import |
|---|---|---|
| `lib/domain/` | Types, store interfaces, calculations, wording | `foundation.dart` only |
| `lib/theme/` | Tokens, palettes, theme | Nothing of the app |
| `lib/ui/` | Components | `domain`, `theme` |
| `lib/features/<name>/` | Pages and their sheets | `domain`, `theme`, `ui`, `app`. Never another feature |
| `lib/app/` | Scope, routes, tabs, starting a workout | Everything except `services` and `dev` |
| `lib/data/` | The stores on top of the existing services | `domain`, `services`, `models` |
| `lib/dev/` | Sample stores and gallery, started by `lib/main_sample.dart` | Everything. Never imported by the real app |

`lib/ui/` widgets get plain values and callbacks. Pages read stores through `AppScope.of(context)` and listen with `ListenableBuilder`. Page state that is more than a flag goes into a `ChangeNotifier` in the same folder.

All widgets import `package:material_ui/material_ui.dart`, like the rest of the app, not `package:flutter/material.dart`.

## Types and stores

Pure Dart, owned by F1. No imports from `lib/models/` or `lib/services/`.

### `lib/domain/muscle.dart`

```dart
/// The ten groups shown to the user, in display order.
enum Muscle {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  core('Core'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  glutes('Glutes'),
  calves('Calves');

  const Muscle(this.label);
  final String label;
}

enum FigureShape { female, male }

enum FigureSide { front, back }
```

### `lib/domain/cover.dart`

```dart
enum CoverStyle { mosaic, rings, horizon, bloom, thread, braid }

enum CoverColor { orange, peach, steel, night, white }

/// Muscle families that have their own tile shape.
enum CoverFamily { chest, back, shoulders, arms, core, legs, cardio }

class CoverExercise {
  const CoverExercise({
    required this.family,
    required this.sets,
    required this.firstReps,
  });
  final CoverFamily family;
  final int sets;
  final int firstReps;
}

/// Everything needed to draw a cover. No exercises means the ghost cover.
class CoverSpec {
  const CoverSpec({
    required this.style,
    required this.color,
    this.exercises = const [],
  });
  final CoverStyle style;
  final CoverColor color;
  final List<CoverExercise> exercises;
}
```

### `lib/domain/cover_spec.dart`

```dart
import 'cover.dart';
import 'exercise.dart';
import 'history.dart';
import 'plan.dart';
import 'session.dart';

/// Rule CV2. The only way from a workout to its cover.
extension PlanCover on WorkoutPlan {
  CoverSpec get cover => throw UnimplementedError();
}

extension PastCover on PastWorkout {
  CoverSpec get cover => throw UnimplementedError();
}

extension RunningCover on RunningWorkout {
  CoverSpec get cover => throw UnimplementedError();
}

CoverFamily coverFamilyOf(ExerciseInfo exercise) => throw UnimplementedError();
```

### `lib/domain/exercise.dart`

```dart
import 'muscle.dart';

enum ExerciseKind { strength, cardio }

enum Equipment { barbell, dumbbell, machine, cable, bodyweight }

class ExerciseInfo {
  const ExerciseInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.equipment,
    this.main,
    this.helpers = const [],
    this.steps = const [],
    this.note = '',
    this.imagePath,
    this.isOwn = false,
    this.logsLevel = true,
    this.loadsPlates = false,
  });

  /// The exercise slug of the database.
  final String id;
  final String name;
  final ExerciseKind kind;
  final Equipment equipment;

  /// Null for cardio and for exercises without a known muscle.
  final Muscle? main;
  final List<Muscle> helpers;
  final List<String> steps;
  final String note;
  final String? imagePath;
  final bool isOwn;

  /// Whether cardio is logged with a level next to the time.
  final bool logsLevel;

  /// Whether a machine is loaded with plates. Only used for
  /// [Equipment.machine].
  final bool loadsPlates;
}

class OwnExerciseDraft {
  const OwnExerciseDraft({
    this.name = '',
    this.kind = ExerciseKind.strength,
    this.main,
    this.helpers = const [],
    this.equipment,
    this.note = '',
    this.imagePath,
    this.logsLevel = true,
  });
  final String name;
  final ExerciseKind kind;
  final Muscle? main;
  final List<Muscle> helpers;
  final Equipment? equipment;
  final String note;
  final String? imagePath;
  final bool logsLevel;
}
```

### `lib/domain/plan.dart`

```dart
import 'cover.dart';
import 'exercise.dart';

/// One set, planned or logged. Weights are kilograms everywhere.
class SetEntry {
  const SetEntry({
    this.reps = 0,
    this.kg = 0,
    this.seconds = 0,
    this.level = 0,
  });
  const SetEntry.strength({required this.reps, required this.kg})
    : seconds = 0,
      level = 0;
  const SetEntry.cardio({required this.seconds, required this.level})
    : reps = 0,
      kg = 0;
  final int reps;
  final double kg;
  final int seconds;

  /// Cardio effort, 1 to 10. 0 when not set.
  final int level;
}

class PlannedExercise {
  const PlannedExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SetEntry> sets;
  final int restSeconds;
}

/// A workout the user can start. Stored as WorkoutTemplate.
class WorkoutPlan {
  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    this.exercises = const [],
    this.folderId,
    this.lastDone,
  });
  final String id;
  final String name;
  final CoverStyle style;
  final CoverColor color;
  final List<PlannedExercise> exercises;
  final String? folderId;
  final DateTime? lastDone;
}

/// Folders hold workouts only, never other folders.
class PlanFolder {
  const PlanFolder({required this.id, required this.name});
  final String id;
  final String name;
}

enum StarterPlan { pushPullLegs, fullBody, upperLower }
```

### `lib/domain/session.dart`

```dart
import 'cover.dart';
import 'exercise.dart';
import 'plan.dart';

class SessionSet {
  const SessionSet({
    required this.id,
    required this.planned,
    this.logged,
    this.last,
  });
  final String id;

  /// Prefilled values. If all sets of the exercise were planned with the same
  /// weight, the open sets take over a logged one. Reps are never taken over.
  final SetEntry planned;
  final SetEntry? logged;

  /// The same set number the last time this exercise was done.
  final SetEntry? last;
}

class SessionExercise {
  const SessionExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
    this.takesOverWeight = false,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SessionSet> sets;
  final int restSeconds;

  /// Whether every set was planned with the same weight, so that the open ones
  /// take over a logged one.
  final bool takesOverWeight;

  bool get isDone => sets.every((set) => set.logged != null);
}

class RunningWorkout {
  const RunningWorkout({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    required this.startedAt,
    required this.exercises,
    required this.currentExerciseId,
    this.planId,
    this.lastLoggedAt,
  });
  final String id;
  final String? planId;
  final String name;
  final CoverStyle style;
  final CoverColor color;
  final DateTime startedAt;
  final List<SessionExercise> exercises;

  /// Null only while there are no exercises.
  final String? currentExerciseId;
  final DateTime? lastLoggedAt;
}

/// Counts from absolute times, so it stays right when the app was suspended.
class RestTimer {
  const RestTimer({required this.startedAt, required this.endsAt});
  final DateTime startedAt;
  final DateTime endsAt;
}

class CardioClock {
  const CardioClock({
    required this.exerciseId,
    required this.elapsed,
    this.runningSince,
  });
  final String exerciseId;

  /// Time collected before [runningSince].
  final Duration elapsed;

  /// Null while paused.
  final DateTime? runningSince;
}

class FinishDetails {
  const FinishDetails({
    required this.minutes,
    this.mood,
    this.note = '',
    this.bodyWeightKg,
  });

  /// The workout ends at its start plus these minutes.
  final int minutes;

  /// 1 (Bad) to 5 (Great).
  final int? mood;
  final String note;
  final double? bodyWeightKg;
}
```

### `lib/domain/history.dart`

```dart
import 'cover.dart';
import 'exercise.dart';
import 'plan.dart';

class PastExercise {
  const PastExercise({
    required this.id,
    required this.exercise,
    required this.sets,
  });
  final String id;
  final ExerciseInfo exercise;

  /// Logged sets only.
  final List<SetEntry> sets;
}

class PastWorkout {
  const PastWorkout({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    required this.startedAt,
    required this.minutes,
    required this.exercises,
    this.planId,
    this.mood,
    this.note = '',
  });
  final String id;
  final String? planId;
  final String name;
  final CoverStyle style;
  final CoverColor color;
  final DateTime startedAt;
  final int minutes;
  final List<PastExercise> exercises;
  final int? mood;
  final String note;

  int get setCount => exercises.fold(0, (sum, e) => sum + e.sets.length);
  double get totalKg => exercises
      .expand((e) => e.sets)
      .fold(0, (sum, set) => sum + set.reps * set.kg);
}
```

### `lib/domain/insights.dart`

```dart
import 'exercise.dart';
import 'history.dart';
import 'muscle.dart';
import 'plan.dart';

enum Timeframe {
  days7('7 days', '7d', 1),
  weeks4('4 weeks', '4w', 4),
  months6('6 months', '6m', 26),

  /// Everything since the first workout, cut into periods, see `periods.dart`.
  all('All', 'All', 0);

  const Timeframe(this.label, this.short, this.blocks);
  final String label;
  final String short;

  /// Rolling 7-day blocks averaged for this timeframe.
  final int blocks;
}

enum VolumeUnit { sets, kg }

enum UsualVerdict { more, usual, less, noComparison }

class UsualRange {
  const UsualRange(this.low, this.high);
  final double low;
  final double high;
}

class VolumeAmount {
  const VolumeAmount({required this.value, required this.verdict, this.usual});
  final double value;
  final UsualRange? usual;
  final UsualVerdict verdict;
}

class VolumeBlock {
  const VolumeBlock({
    required this.from,
    required this.to,
    required this.value,
    required this.inFrame,
  });
  final DateTime from;
  final DateTime to;
  final double value;

  /// Drawn orange. Blocks before the chosen span are dark.
  final bool inFrame;
}

class ExerciseVolume {
  const ExerciseVolume({
    required this.exercise,
    required this.sets,
    required this.kg,
    required this.helps,
  });
  final ExerciseInfo exercise;
  final double sets;
  final double kg;

  /// True when the filtered muscle is only a helper here.
  final bool helps;
}

class VolumeReport {
  const VolumeReport({
    required this.unit,
    required this.total,
    required this.byMuscle,
    required this.blocks,
    required this.exercises,
    this.muscle,
    this.period,
  });
  final VolumeUnit unit;

  /// Month, quarter or year, only for "All". The blocks are then those, each
  /// with its amount a week.
  final PeriodUnit? period;

  /// The filter. Null means all muscles, where each set counts once.
  final Muscle? muscle;
  final VolumeAmount total;

  /// Always all ten groups, whatever the filter is.
  final Map<Muscle, VolumeAmount> byMuscle;

  /// 18 blocks or all of a longer timeframe, oldest first. For "All" one for
  /// each period.
  final List<VolumeBlock> blocks;
  final List<ExerciseVolume> exercises;
}

class StrengthPoint {
  const StrengthPoint({required this.date, required this.percent});
  final DateTime date;

  /// Gain since the first workout with this exercise.
  final double percent;
}

class ExerciseStrength {
  const ExerciseStrength({
    required this.exercise,
    required this.points,
    required this.fromKg,
    required this.toKg,
    required this.gainPercent,
  });
  final ExerciseInfo exercise;
  final List<StrengthPoint> points;
  final double fromKg;
  final double toKg;

  /// Null until the exercise was done twice.
  final double? gainPercent;
}

class StrengthReport {
  const StrengthReport({
    required this.exercises,
    required this.together,
    required this.musclesWithData,
    this.muscle,
    this.gainPercent,
  });
  final Muscle? muscle;
  final double? gainPercent;
  final List<StrengthPoint> together;

  /// Largest gain first.
  final List<ExerciseStrength> exercises;
  final Set<Muscle> musclesWithData;
}

class ExerciseSession {
  const ExerciseSession({
    required this.workout,
    required this.sets,
    required this.best,
    required this.oneRepMaxKg,
    required this.inFrame,
  });
  final PastWorkout workout;
  final List<SetEntry> sets;
  final SetEntry best;
  final double oneRepMaxKg;
  final bool inFrame;
}

class ExerciseReport {
  const ExerciseReport({
    required this.exercise,
    required this.sessions,
    this.gainKg,
    this.bestKg,
  });
  final ExerciseInfo exercise;

  /// Oldest first.
  final List<ExerciseSession> sessions;
  final double? gainKg;
  final double? bestKg;
}

class BodyWeightEntry {
  const BodyWeightEntry({required this.date, required this.kg});
  final DateTime date;
  final double kg;
}

class BodyWeightReport {
  const BodyWeightReport({
    required this.entries,
    this.latestKg,
    this.changeKg,
    this.changeSince,
  });

  /// Oldest first.
  final List<BodyWeightEntry> entries;
  final double? latestKg;
  final double? changeKg;
  final DateTime? changeSince;
}

class WorkoutTimeReport {
  const WorkoutTimeReport({
    required this.totalWorkouts,
    required this.perWeek,
    required this.averageMinutes,
    required this.recentWorkouts,
    required this.recentMinutes,
    required this.minutesByWeek,
    required this.averageByName,
  });
  final int totalWorkouts;
  final double perWeek;
  final int averageMinutes;

  /// The last 13 weeks.
  final int recentWorkouts;
  final int recentMinutes;

  /// The last 13 weeks, oldest first.
  final List<int> minutesByWeek;
  final Map<String, int> averageByName;
}

/// Change against the last time, shown as a pill.
class ExerciseChange {
  const ExerciseChange({
    required this.exercise,
    required this.sets,
    this.kg = 0,
    this.reps = 0,
    this.seconds = 0,
    this.isFirstTime = false,
  });
  final PastExercise exercise;
  final List<SetEntry> sets;
  final double kg;
  final int reps;
  final int seconds;
  final bool isFirstTime;
}

class ExerciseBest {
  const ExerciseBest({
    required this.kg,
    required this.date,
    required this.count,
  });
  final double kg;

  /// The day it was first reached.
  final DateTime date;

  /// How many new bests the exercise has had.
  final int count;
}

class NewBest {
  const NewBest({
    required this.exercise,
    required this.kg,
    required this.previousKg,
    required this.date,
    required this.count,
  });
  final ExerciseInfo exercise;
  final double kg;
  final double previousKg;
  final DateTime date;

  /// How many new bests the exercise has had, this one included.
  final int count;
}

class WorkoutSummary {
  const WorkoutSummary({
    required this.workout,
    required this.changes,
    required this.newBests,
    required this.doneThisWeek,
    this.comparedWith,
  });
  final PastWorkout workout;
  final List<ExerciseChange> changes;
  final List<NewBest> newBests;

  /// Includes this workout.
  final int doneThisWeek;
  /// The day all changes are measured from, null when they differ (HI1).
  final DateTime? comparedWith;

  /// The achievements this workout reached, new bests aside, from the history
  /// up to and with it. Also before it is saved.
  final WorkoutMilestones milestones;
}

class WorkoutMilestones {
  final List<Milestone> workouts;
  final List<Milestone> weeksInARow;
  final List<BodyWeightMilestone> timesBodyWeight;
  final List<Milestone> weightLifted;
  final DateTime? first;
}

class WorkoutSuggestion {
  const WorkoutSuggestion({required this.plan, this.restedMuscles = const []});
  final WorkoutPlan plan;

  /// Filled for the first suggestion only, two at most.
  final List<Muscle> restedMuscles;
}

class Milestone {
  const Milestone({
    required this.target,
    required this.current,
    this.reachedOn,
  });
  final int target;
  final int current;
  final DateTime? reachedOn;
}

class AchievementReport {
  const AchievementReport({
    required this.records,
    required this.newBests,
    required this.weeksInARow,
    required this.workouts,
    required this.newBestCount,
    required this.timesBodyWeight,
    required this.weightLifted,
  });

  /// The newest record of each exercise, newest first.
  final List<NewBest> records;

  /// Every new best ever, newest first, and their number.
  final List<NewBest> newBests;
  final int newBestCount;

  /// Each list has all reached ones and the next open one.
  final List<Milestone> weeksInARow;
  final List<Milestone> workouts;
  final List<BodyWeightMilestone> timesBodyWeight;

  /// Target and current amount are in kg.
  final List<Milestone> weightLifted;
}

/// A free weight lifted [factor] times the body weight.
class BodyWeightMilestone {
  const BodyWeightMilestone({
    required this.factor,
    this.reachedOn,
    this.exercise,
    this.kg,
    this.neededKg,
    this.needsBodyWeight = false,
  });

  /// In quarters from 0.5 up.
  final double factor;
  final DateTime? reachedOn;

  /// The exercise that reached it, of an open one the closest: the heaviest
  /// free weight so far. Null without any.
  final ExerciseInfo? exercise;
  final double? kg;

  /// Only of the open one, with a current body weight.
  final double? neededKg;

  /// Only of the open one: the latest body weight is missing or too old.
  final bool needsBodyWeight;
}

/// The moments that may be gold (CO7).
enum GoldKind { workouts, years, planTimes, greatJump }

class GoldMoment {
  const GoldMoment({
    required this.kind,
    required this.day,
    this.number,
    this.workoutId,
    this.planId,
    this.exercise,
    this.gainPercent,
  });
  final GoldKind kind;

  /// Without a time of day.
  final DateTime day;

  /// The number of the workout, of the year or of the time of the plan.
  final int? number;

  /// Null for a year, which belongs to a day.
  final String? workoutId;
  final String? planId;

  /// Of a great jump, with its [gainPercent].
  final ExerciseInfo? exercise;
  final double? gainPercent;
}
```

### `lib/domain/profile.dart`

```dart
import 'muscle.dart';

enum WeightUnit { kg, lb }

enum PlateColours { zenith, competition, iron }

class Profile {
  const Profile({
    required this.name,
    this.figure = FigureShape.female,
    this.unit = WeightUnit.kg,
    this.weeklyGoal = 3,
    this.restSeconds = 120,
    this.vibrate = true,
    this.restTimer = true,
    this.plateColours = PlateColours.zenith,
    this.platesOffKg = const [],
    this.platesOffLb = const [],
  });
  final String name;
  final FigureShape figure;
  final WeightUnit unit;

  /// 1 to 7 workouts.
  final int weeklyGoal;

  /// 0 to 600, in steps of 15.
  final int restSeconds;
  final bool vibrate;

  /// Whether a rest starts after a logged set.
  final bool restTimer;
  final PlateColours plateColours;

  /// The plate sizes that are switched off.
  final List<double> platesOffKg;
  final List<double> platesOffLb;

  Profile copyWith({
    String? name,
    FigureShape? figure,
    WeightUnit? unit,
    int? weeklyGoal,
    int? restSeconds,
    bool? vibrate,
    bool? restTimer,
    PlateColours? plateColours,
    List<double>? platesOffKg,
    List<double>? platesOffLb,
  }) => Profile(
    name: name ?? this.name,
    figure: figure ?? this.figure,
    unit: unit ?? this.unit,
    weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    restSeconds: restSeconds ?? this.restSeconds,
    vibrate: vibrate ?? this.vibrate,
    restTimer: restTimer ?? this.restTimer,
    plateColours: plateColours ?? this.plateColours,
    platesOffKg: platesOffKg ?? this.platesOffKg,
    platesOffLb: platesOffLb ?? this.platesOffLb,
  );
}
```

### `lib/domain/stores.dart`

```dart
import 'package:flutter/foundation.dart';

import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'plan.dart';
import 'profile.dart';
import 'session.dart';

/// Takes a deletion back. Every deleting command returns one.
typedef Undo = Future<void> Function();

abstract interface class ProfileStore implements Listenable {
  /// Null until the first start is finished.
  Profile? get profile;
  Future<void> save(Profile profile);

  /// One entry per day. Saving again on the same day replaces it.
  Future<void> saveBodyWeight(double kg);
}

abstract interface class ExerciseStore implements Listenable {
  /// Most used first, then by name. Without deleted exercises.
  List<ExerciseInfo> get all;
  ExerciseInfo? byId(String id);
  List<ExerciseInfo> search(
    String text, {
    Equipment? equipment,
    Muscle? muscle,
    bool cardioOnly = false,
  });

  /// Two exercises to swap [id] for, with the same main muscle: the same kind
  /// of movement first, then the same equipment, then the most used. None of
  /// [without].
  List<ExerciseInfo> alternativesFor(String id, {Set<String> without});
  bool isNameTaken(String name);
  Future<ExerciseInfo> create(OwnExerciseDraft draft);
  Future<void> update(String id, OwnExerciseDraft draft);

  /// Puts the own exercise back as it is now, with its picture.
  Undo restorerOf(String id);
  Future<Undo> delete(String id);
  Future<void> setLoadsPlates(String id, bool value);
}

abstract interface class PlanStore implements Listenable {
  List<WorkoutPlan> get plans;
  List<PlanFolder> get folders;

  /// An empty plan with the next cover style and colour. Not stored until the
  /// first [savePlan].
  WorkoutPlan draftPlan({String? folderId});

  /// Default sets, reps, rest and the last best weight for a new exercise.
  PlannedExercise plannedFor(ExerciseInfo exercise);
  Future<void> savePlan(WorkoutPlan plan);
  Future<WorkoutPlan> duplicatePlan(String id);
  Future<Undo> deletePlan(String id);
  Future<void> addStarter(StarterPlan starter);
  Future<PlanFolder> createFolder(String name);
  Future<void> renameFolder(String id, String name);

  /// The workouts inside move out of the folder. They are not deleted.
  Future<Undo> removeFolder(String id);

  /// Puts the workout back as it is now. Null for one that is not stored.
  Undo? restorerOf(String id);

  /// Stores the unsaved changes an earlier version kept, and forgets them.
  Future<TakenOver?> storeUnsaved();
}

/// Where a tap on the live card leads.
enum LiveTarget { workout, finish, addExercise }

abstract interface class SessionStore implements Listenable {
  RunningWorkout? get current;

  /// Takes over what was tapped on the live card while the app was away. Await
  /// it before deciding anything about [current] when the app comes back.
  /// Throws if something could not be stored. It is kept and tried again, and
  /// [current] is behind until then.
  Future<void> catchUp();

  /// Null when no rest is running. Kept for 10 seconds after it ended.
  RestTimer? get rest;
  /// The cardio clock that runs, null while all of them stand.
  CardioClock? get cardio;
  CardioClock? cardioOf(String exerciseId);

  /// Throws StateError while another workout is running.
  Future<void> start(WorkoutPlan plan);
  Future<void> startEmpty();
  Future<void> repeat(PastWorkout workout);

  Future<void> selectExercise(String exerciseId);

  /// Logs the first open set, starts the rest and moves on when it was the
  /// last one.
  Future<void> logSet(String exerciseId, SetEntry entry);
  Future<void> correctSet(String exerciseId, String setId, SetEntry entry);
  Future<void> addSet(String exerciseId);
  Future<void> addExercise(ExerciseInfo exercise);
  Future<void> swapExercise(String exerciseId, ExerciseInfo replacement);
  Future<Undo> removeExercise(String exerciseId);

  /// To the place [to] among all exercises. Finished ones stay above. The first
  /// unfinished place is the lowest [to]. Moved above the current exercise, it
  /// becomes the current one.
  Future<void> moveExercise(String exerciseId, int to);

  /// The plates of one side as they were tapped, in the shown unit. Null when
  /// nothing was tapped. Kept in memory until the workout ends.
  List<double>? platesOf(String exerciseId);
  void keepPlates(String exerciseId, List<double>? plates);
  SetEntry? draftOf(SessionSet set);
  void keepDraft(SessionSet set, SetEntry? entry);

  void extendRest([int seconds = 30]);
  void skipRest();
  Future<void> startCardio(String exerciseId);
  Future<void> pauseCardio();

  /// What would be saved now. Logged sets only.
  PastWorkout preview({int? minutes});
  Future<PastWorkout> finish(FinishDetails details);
  Future<void> discard();
}

abstract interface class HistoryStore implements Listenable {
  /// Newest first.
  List<PastWorkout> get workouts;
  Future<void> correctSets(
    String workoutId,
    String pastExerciseId,
    List<SetEntry> sets,
  );
  Future<void> saveMood(String workoutId, {int? mood, String note = ''});

  /// Keeps the start and ends the workout [minutes] after it.
  Future<void> saveMinutes(String workoutId, int minutes);
  Future<Undo> delete(String workoutId);
}

/// Pure reads over the history. Notifies when any of its sources changed.
abstract interface class InsightsReader implements Listenable {
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.sets,
    Muscle? muscle,

    /// 0 is the oldest of the 18 blocks. Null means the whole timeframe.
    int? block,
  });
  StrengthReport strength(Timeframe frame, {Muscle? muscle});
  ExerciseReport exercise(String exerciseId, Timeframe frame);
  BodyWeightReport bodyWeight(Timeframe frame);

  /// Everything since the first workout: `LifetimeReport` with its periods and
  /// the layers of weight, for the sun and the mountain of "All".
  LifetimeReport lifetime();
  WorkoutTimeReport workoutTime();
  WorkoutSummary summary(PastWorkout workout);
  List<WorkoutSuggestion> suggestions();
  AchievementReport achievements();

  /// The heaviest weight of an exercise in saved workouts. Null when it was
  /// never done.
  ExerciseBest? bestOf(String exerciseId);

  /// Every moment that may be gold, oldest first (CO7).
  List<GoldMoment> goldMoments();

  /// The great jump of a workout that is not saved yet, with its set as
  /// indexes into it.
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout);

  /// Every time the workout of this plan was done, also of a deleted plan.
  /// Null if it never was.
  WorkoutProgress? workoutProgress(String planId);

  /// Workouts since Monday.
  int get doneThisWeek;
}

/// Why body weights do not go both ways although the sync is on, or why it could
/// not be switched on.
enum HealthIssue { refused, readRefused, writeRefused, failed }

/// Keeps the body weight the same here and in the health app of the phone.
abstract interface class HealthStore implements Listenable {
  /// `Apple Health` or `Health Connect`
  String get name;

  /// Whether this phone has one.
  bool get isAvailable;
  bool get isOn;

  /// Null while all is well.
  HealthIssue? get issue;

  /// How many days have a weight that was entered here.
  int get ownWeights;

  /// Whether any weight came from there. An iPhone does not tell that reading
  /// was refused.
  bool get hasRead;

  /// Asks for the permissions. [withOlder] also writes the weights from before.
  /// False if nothing was allowed.
  Future<bool> turnOn({required bool withOlder});

  /// What was read and written so far stays.
  Future<void> turnOff();

  /// Reads what is new there and writes what is new here, if it is on.
  Future<void> sync();

  /// Opens the health app. False where only the person can go there.
  Future<bool> openSettings();
}

enum BackupResult { done, cancelled, notABackup, tooNew, failed }

abstract interface class BackupStore {
  Future<BackupResult> save();
  Future<BackupResult> restore();
}

/// What only the debug section of Profile can do with the data.
abstract interface class DebugStore {
  Future<void> generateHistory();
  Future<void> clearAll();
}

/// Lets tests and samples decide what today is.
typedef Clock = DateTime Function();

class AppStores {
  const AppStores({
    required this.profile,
    required this.exercises,
    required this.plans,
    required this.session,
    required this.history,
    required this.insights,
    required this.backup,
    this.now = DateTime.now,
    this.health,
    this.debug,
    this.liveTarget,
  });
  final ProfileStore profile;
  final ExerciseStore exercises;
  final PlanStore plans;
  final SessionStore session;
  final HistoryStore history;
  final InsightsReader insights;
  final BackupStore backup;
  final Clock now;

  /// Null in samples.
  final HealthStore? health;

  /// Null in an app without the debug section.
  final DebugStore? debug;

  /// Where the app was opened from the live card. Whoever goes there sets it
  /// back to null.
  final ValueNotifier<LiveTarget?>? liveTarget;
}
```

### `lib/domain/calendar.dart`

```dart
import 'insights.dart';

int daysBetween(DateTime from, DateTime to) => throw UnimplementedError();
DateTime daysBefore(DateTime date, int days) => throw UnimplementedError();
DateTime mondayOf(DateTime date) => throw UnimplementedError();
int daysBack(Timeframe frame) => throw UnimplementedError();
```

### `lib/domain/periods.dart` and `calculations_lifetime.dart`

```dart
/// Months up to 36 months, quarters up to 120, then years.
enum PeriodUnit { month, quarter, year }

/// From the first workout to today, cut to the history, oldest first.
List<Period> periodsOf(DateTime first, DateTime today);

/// An average over [days] is divided by these weeks: the real number, at
/// least one.
double weeksOf(int days);

LifetimeReport lifetimeReport(
  List<PastWorkout> history, {
  required DateTime today,
});
```

### `lib/domain/calculations_volume.dart`

```dart
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'profile.dart';

// Stubs from F1, filled in by D2. Pure functions, no clock and no store.

VolumeReport volumeReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  required VolumeUnit unit,
  Muscle? muscle,
  int? block,
  WeightUnit weightUnit = WeightUnit.kg,
}) => throw UnimplementedError();
```

### `lib/domain/calculations_strength.dart`

```dart
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'plan.dart';

// Stubs from F1, filled in by D3. Pure functions, no clock and no store.

/// kg × (1 + reps ÷ 30)
double oneRepMax(SetEntry set) => throw UnimplementedError();

StrengthReport strengthReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  Muscle? muscle,
  List<BodyWeightEntry> bodyWeights = const [],
}) => throw UnimplementedError();

/// [exercise] describes it as it is now, and is needed when it was never done.
ExerciseReport exerciseReport(
  List<PastWorkout> history,
  String exerciseId, {
  required DateTime today,
  required Timeframe frame,
  ExerciseInfo? exercise,
  List<BodyWeightEntry> bodyWeights = const [],
}) => throw UnimplementedError();

WorkoutSummary workoutSummary(
  List<PastWorkout> history,
  PastWorkout workout, {
  int weeklyGoal = 3,
  List<BodyWeightEntry> bodyWeights = const [],
}) => throw UnimplementedError();

AchievementReport achievementReport(
  List<PastWorkout> history, {
  required DateTime today,
  required int weeklyGoal,
  required List<BodyWeightEntry> bodyWeights,
}) => throw UnimplementedError();
```

### `lib/domain/calculations_milestones.dart`

```dart
Iterable<int> targetsFrom(List<int> first, int step);
List<Milestone> milestonesOf(
  Iterable<int> targets,
  int current,
  DateTime? Function(int target) reachedOn,
);
int liftedStep(int kg);
List<Milestone> weightLiftedMilestones(List<PastWorkout> past);
List<BodyWeightMilestone> bodyWeightMilestones(
  List<PastWorkout> past,
  List<BodyWeightEntry> bodyWeights, {
  required DateTime today,
});
```

### `lib/domain/calculations_gold.dart`

```dart
List<GoldMoment> goldMoments(
  List<PastWorkout> history, {
  required List<BodyWeightEntry> bodyWeights,
  required DateTime today,
});
List<GoldMoment> goldMomentsOf(List<GoldMoment> moments, PastWorkout workout);

/// The great jump of [workout] as if it was saved after [history], with the set
/// that made it as indexes into the workout.
({GoldMoment moment, int exercise, int set})? greatJumpOf(
  List<PastWorkout> history,
  PastWorkout workout, {
  required List<BodyWeightEntry> bodyWeights,
  required DateTime today,
});
```

### `lib/domain/calculations_overview.dart`

```dart
import 'history.dart';
import 'insights.dart';
import 'plan.dart';

// Stubs from F1, filled in by D4. Pure functions, no clock and no store.

WorkoutTimeReport workoutTimeReport(
  List<PastWorkout> history, {
  required DateTime today,
}) => throw UnimplementedError();

BodyWeightReport bodyWeightReport(
  List<BodyWeightEntry> entries, {
  required DateTime today,
  required Timeframe frame,
}) => throw UnimplementedError();

List<WorkoutSuggestion> workoutSuggestions(
  List<WorkoutPlan> plans,
  List<PastWorkout> history, {
  required DateTime today,
}) => throw UnimplementedError();
```

### `lib/domain/wording.dart`

```dart
import 'exercise.dart';
import 'insights.dart';
import 'plan.dart';
import 'profile.dart';

// Every formatted value on screen comes from here. F1 implements them,
// with the wording table of the design spec as test cases.

const helpsText = 'Helps, counts half';
const strengthMeasureText = 'Estimated one-rep max, from weight and reps';
const notYetText = 'Not yet';
const repeatFirstText = 'Repeat an exercise first';

/// `3,834` or `12.5`: at most two decimals, no trailing zeros.
String numberText(num value) => throw UnimplementedError();

/// `1 set`, `12.5 sets`, `3 workouts`. Counts are whole or half.
String countText(num count, String noun) => throw UnimplementedError();

/// [kg] as a number of [unit].
double weightIn(double kg, WeightUnit unit) => throw UnimplementedError();

/// `62.5 kg`, or `137.5 lb`.
String weightText(double kg, WeightUnit unit, {bool withUnit = true, Equipment? equipment}) => throw UnimplementedError();

/// `78.0 kg`. Body weight always has one decimal.
String bodyWeightText(double kg, WeightUnit unit, {bool withUnit = true}) => throw UnimplementedError();

/// `4 × 8, 62.5 kg`, or `8, 8, 8, 7 reps, 62.5 kg`. [planned] writes cardio as
/// `10 min`.
String setsText(List<SetEntry> sets, WeightUnit unit, {bool planned = false, Equipment? equipment}) => throw UnimplementedError();

/// `2 of 3 sets`
String partSetsText(int part, int total) => throw UnimplementedError();

/// `40 kg × 8`, or `10:24, level 5`. [planned] writes cardio as `10 min`.
String setText(SetEntry set, WeightUnit unit, {bool planned = false, Equipment? equipment}) => throw UnimplementedError();

/// A shown weight, `+12.5` on a bodyweight exercise.
String loadText(double shown, Equipment? equipment) => throw UnimplementedError();

/// `Today`, `Yesterday`, `Sat 19 Dec`.
String dayText(DateTime day, DateTime today) => throw UnimplementedError();

/// `1:12`
String clockText(Duration duration) => throw UnimplementedError();

/// `2 h 46 min`
String hoursText(int minutes) => throw UnimplementedError();

/// `+2.5 kg`, `+1 rep`, `Same`, `First time`.
String changeText(ExerciseChange change, WeightUnit unit) => throw UnimplementedError();

/// [trained] is false when nothing was trained in the shown span.
String verdictText(UsualVerdict verdict, {bool trained = true}) => throw UnimplementedError();

/// `About 50 min`: 60 s work plus rest per set, 3 min per exercise, rounded to
/// 5 minutes. A cardio set counts its planned time instead. 0 without
/// exercises, else at least 5.
int plannedMinutes(WorkoutPlan plan) => throw UnimplementedError();
```

## Theme and app

Owned by F2.

### `lib/theme/zenith_tokens.dart`

```dart
import 'package:material_ui/material_ui.dart';

/// Colours by role. Widgets never name a colour value. The app has a
/// light and a dark set.
@immutable
class ZColors extends ThemeExtension<ZColors> {
  const ZColors({
    required this.page,
    required this.card,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.peach,
    required this.onPeachSoft,
    required this.steel,
    required this.onSteelSoft,
    required this.night,
    required this.onNight,
    required this.onNightSoft,
    required this.training,
    required this.trainingRaised,
    required this.nightRaised,
    required this.noteButton,
    required this.folder,
    required this.switchOff,
    required this.grabber,
    required this.dashed,
    required this.danger,
    required this.backdrop,
    required this.selected,
    required this.onSelected,
  });

  static const light = ZColors(
    page: Color(0xFFEFF0ED),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF141515),
    inkSoft: Color(0xFF5A5D5A),
    line: Color(0xFFD5D7D2),
    accent: Color(0xFFFF5330),
    onAccent: Color(0xFF141515),
    peach: Color(0xFFFFD3C6),
    onPeachSoft: Color(0xFF434646),
    steel: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // Turned to 160 degrees by a private GradientTransform.
      colors: [Color(0xFFE9EBE8), Color(0xFFB9BEBA)],
    ),
    onSteelSoft: Color(0xFF343737),
    night: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF262929), Color(0xFF131414)],
      stops: [0, 0.7],
    ),
    onNight: Color(0xFFFFFFFF),
    onNightSoft: Color(0xFFADB1AD),
    training: Color(0xFF141515),
    trainingRaised: Color(0xFF2C2E2E),
    nightRaised: Color(0xFF3A3D3D),
    noteButton: Color(0xFF434646),
    folder: Color(0xFFD9DBD7),
    switchOff: Color(0xFF7A7E7B),
    grabber: Color(0xFFC4C7C2),
    dashed: Color(0xFF8D918C),
    danger: Color(0xFFB3260A),
    backdrop: Color(0x80000000),
    selected: Color(0xFF141515),
    onSelected: Color(0xFFFFFFFF),
  );

  final Color page, card, ink, inkSoft, line, accent, onAccent, peach;
  final Color onPeachSoft, onSteelSoft, onNight, onNightSoft;
  final Color training, trainingRaised, nightRaised, noteButton, folder;
  final Color switchOff, grabber, dashed, danger, backdrop;
  final Color selected, onSelected;
  final LinearGradient steel, night;

  @override
  ZColors copyWith() => this;

  @override
  ZColors lerp(ZColors? other, double t) => t < 0.5 ? this : other ?? this;
}

/// Text by role. Archivo, one variable font.
abstract final class ZText {
  static const _wide = [FontVariation('wdth', 118), FontVariation('wght', 800)];
  static const _family = 'Archivo';

  static const number = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 40,
    height: 1,
    letterSpacing: -0.8,
  );
  static const total = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 34,
    height: 1.05,
    letterSpacing: -0.68,
  );
  static const title = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 28,
    height: 1.1,
    letterSpacing: -0.56,
  );
  static const heading = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 22,
    height: 1.15,
    letterSpacing: -0.44,
  );
  static const label = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 750)],
    fontSize: 17,
    height: 1.25,
  );
  static const name = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 650)],
    fontSize: 17,
    height: 1.25,
  );
  static const body = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 17,
    height: 1.25,
  );
  static const small = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 15,
    height: 1.25,
  );
  static const smallStrong = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 650)],
    fontSize: 15,
    height: 1.25,
  );
  static const tiny = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 13,
    height: 1.25,
  );
}

abstract final class ZSize {
  static const double margin = 12;
  static const double gap = 10;
  static const double cardPadding = 18;
  static const double tilePadding = 16;
  static const double header = 68;
  static const double workoutHeader = 60;
  static const double tabBar = 80;
  static const double runningBar = 76;
  static const double button = 56;
  static const double headerButton = 48;
  static const double touch = 44;
  static const double cardCorner = 28;
  static const double fieldCorner = 16;
  static const double iconCorner = 12;
  static const double trainingCorner = 20;
  static const double rowWithPicture = 68;
  static const double row = 52;
  static const double coverInRow = 48;
  static const double coverOnHome = 56;
  static const double coverOnPlan = 116;
  static const double maxContentWidth = 480;
}

abstract final class ZMotion {
  static const press = Duration(milliseconds: 120);
  static const note = Duration(milliseconds: 220);
  static const page = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 250);
  static const card = Duration(milliseconds: 320);
  static const cardStagger = Duration(milliseconds: 50);
  static const drop = Duration(milliseconds: 350);
  static const folder = Duration(milliseconds: 420);
  static const coverShrink = Duration(milliseconds: 600);
  static const settle = Cubic(.2, .9, .3, 1);
  static const overshoot = Cubic(.3, 1.4, .6, 1);

  /// True when the phone asks for less motion. Then show the end state.
  static bool calm(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

extension ZenithContext on BuildContext {
  ZColors get z => Theme.of(this).extension<ZColors>()!;
}
```

### `lib/app/app_scope.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';

class AppScope extends InheritedWidget {
  const AppScope({required this.stores, required super.child, super.key});
  final AppStores stores;

  static AppStores of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.stores;

  @override
  bool updateShouldNotify(AppScope oldWidget) => stores != oldWidget.stores;
}
```

### `lib/app/routes.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';

/// The only way to open a page. A feature never imports another feature.
abstract final class Routes {
  /// Comes up out of the running bar. With [toTabs] the pages between it and
  /// the tabs are closed, so that minimising leads to the bar.
  static Future<void> runningWorkout(
    BuildContext context, {
    bool toTabs = false,
  }) => _todo();
  static Future<void> finishWorkout(BuildContext context) => _todo();
  static Future<void> plan(BuildContext context, String? planId) => _todo();

  /// Returns the ids of the chosen exercises, empty when closed.
  static Future<List<String>> pickExercises(
    BuildContext context, {
    bool single = false,
  }) => throw UnimplementedError();
  static Future<void> exerciseLibrary(BuildContext context) => _todo();
  static Future<void> exerciseInfo(BuildContext context, String id) => _todo();

  /// Returns the id of the new exercise, or null.
  /// [editId] opens an own exercise for editing.
  static Future<String?> ownExercise(
    BuildContext context, {
    String name = '',
    String? editId,
  }) => throw UnimplementedError();
  static Future<void> strength(BuildContext context, {Muscle? muscle}) =>
      _todo();
  static Future<void> exerciseProgress(BuildContext context, String id) =>
      _todo();
  static Future<void> volume(BuildContext context, {Muscle? muscle}) => _todo();
  static Future<void> bodyWeight(BuildContext context) => _todo();
  static Future<void> history(BuildContext context) => _todo();
  static Future<void> workoutTime(BuildContext context) => _todo();
  static Future<void> pastWorkout(BuildContext context, String id) => _todo();
  static Future<void> achievements(BuildContext context) => _todo();
  static Future<void> allAchievements(BuildContext context, AwardKind kind) =>
      _todo();

  /// Every time of one workout. Opens on [workoutId], else on the latest.
  static Future<void> workoutProgress(
    BuildContext context,
    String planId, {
    String? workoutId,
  }) => _todo();
  static Future<void> profile(BuildContext context) => _todo();
  static Future<void> plates(BuildContext context) => _todo();

  /// Closes every page and selects the Home tab.
  static void home(BuildContext context) => throw UnimplementedError();

  static Future<void> _todo() => throw UnimplementedError();
}
```

### `lib/app/app_state.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';
import '../ui/navigation.dart';

/// What pages share and no store keeps. Lives as long as the app is open.
class AppState {
  /// The selected tab.
  final tab = ValueNotifier(ZTab.home);

  /// The timeframe of all Insights pages (HD3).
  final timeframe = ValueNotifier(Timeframe.days7);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStateScope>()!.state;
}

class AppStateScope extends InheritedWidget {
  const AppStateScope({required this.state, required super.child, super.key});
  final AppState state;

  @override
  bool updateShouldNotify(AppStateScope oldWidget) => state != oldWidget.state;
}
```

`ZenithApp(stores:, home:, navigatorKey:)` in `lib/app/zenith_app.dart` puts both scopes above the navigator.

### `lib/app/start_workout.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/history.dart';
import '../domain/plan.dart';

/// The only way a screen starts a workout. Asks what to do when another one
/// is running, then opens the running workout. Without [plan] and [repeat] it
/// starts an empty one. Starting the plan that is running continues it.
Future<void> startWorkout(
  BuildContext context, {
  WorkoutPlan? plan,
  PastWorkout? repeat,
}) => throw UnimplementedError();
```

## Components

F2 creates them as shells that already have the right size, the C packages fill them in. `build` methods are left out here.

What screens rely on and the C packages keep:

- `ZPage` puts the page margin around its content and the gap between cards between its `children`. Pages add neither.
- `ChartPalette.dialOff` (`#C9CCC7`) in `lib/theme/palettes.dart` is an open tick of the average workout time.

### `lib/ui/press.dart`

Pressed look, focus outline and semantics of everything that can be tapped. Components use it, screens use the components. A screen that needs a tappable shape of its own uses `ZTap`.

```dart
class ZTap extends StatelessWidget {
  const ZTap({
    required this.label,
    required this.onTap,
    required this.corner,
    required this.child,
    this.value,
    this.onDark = false,
    this.repeats = false,
    this.selected,
    this.toggled,
    super.key,
  });
}

/// The same without semantics.
class ZPress extends StatefulWidget {
  const ZPress({
    required this.onTap,
    required this.corner,
    required this.child,
    this.onDark = false,
    this.repeats = false,
    super.key,
  });
  const ZPress.custom({required this.onTap, required this.builder, super.key});
}

class ZFocusRing extends CustomPainter {
  const ZFocusRing(this.color, this.corner, {this.inside = false});
}
```

### `lib/ui/icons.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/exercise.dart';

/// The icons of docs/design/data/icons.json. No other icon set is used.
enum ZIcon {
  back,
  next,
  down,
  add,
  less,
  close,
  check,
  minimise,
  more,
  home,
  workouts,
  insights,
  search,
  info,
  edit,
  delete,
  folder,
  swap,
  drag,
  duplicate,
  cover,
  picture,
  turn,
  expand,
}

/// Draws an icon in the current text colour.
class ZGlyph extends StatelessWidget {
  const ZGlyph(
    this.icon, {
    this.size = 24,
    this.color,
    this.stroke,
    super.key,
  });
  final ZIcon icon;
  final double size;
  final Color? color;

  /// Line width on the 24 × 24 drawing, when a place draws an icon bolder than
  /// its data, like a small check.
  final double? stroke;
}

/// What the equipment is called in words.
String equipmentName(Equipment equipment);

/// The solid drawing of an equipment, without the square.
class EquipmentGlyph extends StatelessWidget {
  const EquipmentGlyph(this.equipment, {this.size = 24, this.color, super.key});
  final Equipment equipment;
  final double size;
  final Color? color;
}

/// Icon in a filled square, corner 12.
class EquipmentIcon extends StatelessWidget {
  const EquipmentIcon(this.equipment, {this.size = 48, super.key});
  final Equipment equipment;
  final double size;
}

/// The word of a mood, 1 to 5.
String moodWord(int mood);

/// 1 (Bad) to 5 (Great). Eyes and mouth only; the circle belongs to the button.
class MoodFace extends StatelessWidget {
  const MoodFace(this.mood, {this.size = 38, super.key});
  final int mood;
  final double size;
}
```

### `lib/ui/mood_faces.dart`, `lib/ui/first_workout.dart`

```dart
/// The five faces in a row. A tap on the chosen face gives null.
class MoodFaces extends StatelessWidget {
  const MoodFaces({required this.selected, required this.onChanged, super.key});
  final int? selected;
  final ValueChanged<int?> onChanged;
}

/// Takes the place of the workouts while there is none, on Home and Workouts.
/// Offers the ready-made workouts in a sheet.
class FirstWorkoutCard extends StatelessWidget {
  const FirstWorkoutCard({
    required this.plans,
    required this.onCreate,
    super.key,
  });
  final PlanStore plans;
  final VoidCallback onCreate;
}
```

### `lib/ui/controls.dart`

```dart
import 'package:material_ui/material_ui.dart';

import 'icons.dart';

/// main: the one main button. second: beside or below it. training: orange,
/// only while a workout runs. quiet: no fill. dashed: nothing there yet.
enum ZButtonKind { main, second, training, quiet, dashed }

/// 56 high, dashed 60. With [onPressed] null, [label] says what is missing.
/// [onColor] is for a button on a coloured card.
class ZButton extends StatelessWidget {
  const ZButton(
    this.label, {
    required this.onPressed,
    this.kind = ZButtonKind.main,
    this.icon,
    this.onColor = false,
    this.danger = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final ZButtonKind kind;
  final ZIcon? icon;
  final bool onColor;
  final bool danger;
}

/// filled: a quiet fill. raised: white with a shadow, such as Finish. quiet:
/// no fill, such as +30 s.
enum ZSmallKind { filled, raised, quiet }

/// 44 high, for Finish, Skip, +30 s, Remove and Add.
class ZSmallButton extends StatelessWidget {
  const ZSmallButton(
    this.label, {
    required this.onPressed,
    this.kind = ZSmallKind.filled,
    this.onDark = false,
    this.dashed = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final ZSmallKind kind;
  final bool onDark;
  final bool dashed;
}

/// 48 circle. [label] is read out.
class ZIconButton extends StatelessWidget {
  const ZIconButton(
    this.icon, {
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.onDark = false,
    super.key,
  });
  final ZIcon icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool onDark;
}

class ZMoreButton extends StatelessWidget {
  const ZMoreButton({
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool onDark;
}

class ZInfoButton extends StatelessWidget {
  const ZInfoButton({
    required this.label,
    required this.onPressed,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;
  final bool onDark;
}

class ZChoice<T> {
  const ZChoice(this.value, this.label);
  final T value;
  final String label;
}

/// Two or three choices. Fills the width it gets, or with [hug] is only as
/// wide as its labels need, with [labelPadding] beside each. The track is the
/// page colour, for a white card. [onPage] makes it white, [onColor]
/// see-through white for a coloured card.
class ZSegments<T> extends StatelessWidget {
  const ZSegments({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.onDark = false,
    this.onPage = false,
    this.onColor = false,
    this.hug = false,
    this.labelPadding = 18,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool onDark;
  final bool onPage;
  final bool onColor;
  final bool hug;
  final double labelPadding;
}

/// A single chip, such as the one that opens the equipment filter. [icon]
/// stands after the label.
class ZChip extends StatelessWidget {
  const ZChip(
    this.label, {
    required this.onPressed,
    this.selected,
    this.icon,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;
  final bool? selected;
  final ZIcon? icon;
  final bool onDark;
}

/// One row that scrolls sideways and keeps the selected chip visible.
/// [padding] is inside the scrolling area, so chips run to its edges.
class ZChips<T> extends StatefulWidget {
  const ZChips({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.leading,
    this.onDark = false,
    this.padding = EdgeInsets.zero,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget? leading;
  final bool onDark;
  final EdgeInsets padding;
}

class ZSwitch extends StatelessWidget {
  const ZSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
}

/// The mark only. The row it sits in is the button.
class ZRadio extends StatelessWidget {
  const ZRadio({required this.selected, super.key});
  final bool selected;
}

/// Buttons repeat while held. A null callback marks the end of the range.
/// [size] is 44 in rows and above that in a sheet about one number, where the
/// value is large. [compact] is for several steppers in a row, such as one per
/// set. [valueWidth] replaces the usual width of the value.
class ZStepper extends StatelessWidget {
  const ZStepper({
    required this.value,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
    this.size = 44,
    this.compact = false,
    this.valueWidth,
    super.key,
  });
  final String value;
  final String lessLabel;
  final String moreLabel;
  final VoidCallback? onLess;
  final VoidCallback? onMore;
  final double size;
  final bool compact;
  final double? valueWidth;
}

/// filled: in a white card or sheet. search: the white pill above a list.
/// name: a large name on a line. title: the answer to a question, on the page.
enum ZFieldKind { filled, search, name, title }

/// [label] is read out. [hint] stands in the empty field, else the label.
class ZTextField extends StatefulWidget {
  const ZTextField({
    required this.label,
    required this.controller,
    this.kind = ZFieldKind.filled,
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.leading,
    this.onChanged,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final ZFieldKind kind;
  final String? hint;
  final int maxLines;
  final int? maxLength;
  final Widget? leading;
  final ValueChanged<String>? onChanged;
}
```

### `lib/ui/surfaces.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';

/// Page background plus header, scrolling content and an optional fixed bottom.
class ZPage extends StatelessWidget {
  const ZPage({
    required this.header,
    required this.children,
    this.bottom,
    this.controller,
    this.inTab = false,
    super.key,
  });
  final Widget header;
  final List<Widget> children;
  final Widget? bottom;
  final ScrollController? controller;
  final bool inTab;
}

/// 68 high. Tab pages have no back arrow.
class ZHeader extends StatelessWidget {
  const ZHeader({this.title, this.back = true, this.trailing, this.small = false, super.key});
  final String? title;
  final bool back;
  final Widget? trailing;
}

/// The look of a card. The colour roles follow from it.
enum ZSurface { white, orange, peach, steel, night }

/// Corner 28, padding 18.
class ZCard extends StatelessWidget {
  const ZCard({
    required this.child,
    this.surface = ZSurface.white,
    this.padding,
    this.onTap,
    this.semanticLabel,
    super.key,
  });
  final Widget child;
  final ZSurface surface;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
}

/// The surface that belongs to a cover colour.
ZSurface surfaceOf(CoverColor color) => throw UnimplementedError();

/// list: a strong name and value. setting: plain text, grey value, 56 high.
/// menu: an action in a sheet, strong name, small grey value, 56 high.
enum ZRowKind { list, setting, menu }

/// 68 high with a picture, 52 without. The whole row is the button.
class ZRow extends StatelessWidget {
  const ZRow({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.value,
    this.arrow = false,
    this.divider = true,
    this.danger = false,
    this.kind = ZRowKind.list,
    this.onTap,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? value;
  final bool arrow;
  final bool divider;
  final bool danger;
  final ZRowKind kind;
  final VoidCallback? onTap;
}

/// In a card the card title, on the page the title of a group of rows.
/// [line] draws a divider below, for a card whose rows follow.
class ZSectionTitle extends StatelessWidget {
  const ZSectionTitle(this.title, {this.note, this.line = false, super.key});
  final String title;
  final String? note;
  final bool line;
}

/// Peach for an improvement, grey for everything else.
class ZChangePill extends StatelessWidget {
  const ZChangePill(this.text, {this.better = false, this.outlined = false, this.compact = false, super.key});
  final String text;
  final bool better;
}

/// Opens a bottom sheet with grabber, title and content. Closes with a tap
/// outside, a swipe down, the back gesture, or by popping. A sheet opened from
/// a sheet replaces it. [bottom] is the main button: it stays while the content
/// scrolls. The content ends with its own space above it.
Future<T?> showZSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  WidgetBuilder? bottom,
}) => throw UnimplementedError();

/// The note above the tab bar or bottom button. With [onUndo] it stays 5
/// seconds, else 3.5. A new note replaces the old one. [icon] stands before the
/// text. Call it with a context that is still shown, for example before a pop.
void showZNote(
  BuildContext context,
  String text, {
  VoidCallback? onUndo,
  ZIcon? icon,
}) => throw UnimplementedError();

/// Marks a bar at the bottom of the screen. Notes float above it while it is
/// shown. ZPage and the app shell do this for their bars.
class ZNoteFloor extends StatefulWidget {
  const ZNoteFloor({required this.child, super.key});
  final Widget child;
}

/// Shown where content could not be loaded.
class ZProblemCard extends StatelessWidget {
  const ZProblemCard({required this.text, required this.onRetry, super.key});
  final String text;
  final VoidCallback onRetry;
}
```

### `lib/ui/navigation.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';

enum ZTab { home, workouts, insights }

class ZTabBar extends StatelessWidget {
  const ZTabBar({
    required this.selected,
    required this.onSelected,
    this.joined = false,
    super.key,
  });
  final ZTab selected;
  final ValueChanged<ZTab> onSelected;
}

/// Sits directly above the tab bar while a workout runs.
class ZRunningBar extends StatelessWidget {
  const ZRunningBar({
    required this.workoutName,
    required this.title,
    required this.subtitle,
    required this.cover,
    this.rest,
    this.restShare = 0,
    this.restOver = false,
    this.elapsed,
    required this.onTap,
    super.key,
  });
  final String workoutName;
  final String title;
  final String subtitle;
  final Widget cover;
  final Duration? rest;
  final double restShare;
  final bool restOver;

  /// The workout time, shown when there is no rest and [restOver] is false.
  final Duration? elapsed;
  final VoidCallback onTap;
}

/// The circle in the header that opens to the left. Open, it hides the header
/// title beside it.
class ZTimeframeButton extends StatefulWidget {
  const ZTimeframeButton({
    required this.value,
    required this.onChanged,
    this.choices = Timeframe.values,
    super.key,
  });
  final Timeframe value;
  final ValueChanged<Timeframe> onChanged;
  final List<Timeframe> choices;
}
```

### `lib/ui/figure.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';

/// How a muscle is filled.
enum MuscleTone { none, light, medium, strong, main, helper }

/// Tones from amounts: share of the largest value, limits 0.35 and 0.8.
Map<Muscle, MuscleTone> tonesFor(Map<Muscle, double> amounts) =>
    throw UnimplementedError();

/// Fits its box, view box 180 × 392. With [onTap] every muscle is a button.
/// A change of [side] turns the figure, a change of [tones] fades.
class BodyFigure extends StatefulWidget {
  const BodyFigure({
    required this.shape,
    required this.side,
    required this.tones,
    this.selected,
    this.onTap,
    this.onDark = false,
    required this.semanticLabel,
    super.key,
  });
  final FigureShape shape;
  final FigureSide side;
  final Map<Muscle, MuscleTone> tones;
  final Muscle? selected;
  final ValueChanged<Muscle>? onTap;
  final bool onDark;
  final String semanticLabel;
}

/// The round button that turns a figure. [side] is the side shown now.
class FigureTurnButton extends StatelessWidget {
  const FigureTurnButton({required this.side, required this.onTap, super.key});
  final FigureSide side;
  final VoidCallback onTap;
}
```

The figure:

- `semanticLabel` says the content, for example "Chest 7 sets, Back 11 sets". With `onTap` each muscle of the visible side is also a button, read as selected when it is `selected` and as "Main" or "Helps, counts half" for those tones.
- A tap takes the muscle under the finger, else the nearest within 11. Forearms, neck and knees take nothing.
- `onTap` is called for the selected muscle too, so a second tap can clear it.
- `selected` is outlined. With `onDark` a muscle of tone `main` glows.
- The page places `FigureTurnButton` and keeps the side.

### `lib/ui/cover.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';

/// Corner is a quarter of [size], 24 at most. [visibleSets] hides the later
/// sets. [ring] draws a hairline outside. From 116 on a cover always has the
/// hairline and its shadow. The shapes and painted images are kept.
class WorkoutCover extends StatelessWidget {
  const WorkoutCover(
    this.spec, {
    required this.size,
    this.visibleSets,
    this.ring = false,
    super.key,
  });
  final CoverSpec spec;
  final double size;
  final int? visibleSets;
  final bool ring;
}

/// The finish animation. It covers its space with the card colour, builds the
/// cover and moves it into [target]. A tap skips it. Plays once, then lets
/// touches through.
class CoverBuildAnimation extends StatefulWidget {
  const CoverBuildAnimation({
    required this.spec,
    required this.target,
    required this.onDone,
    this.card,
    this.onSet,
    this.gold,
    super.key,
  });
  final CoverSpec spec;
  final Rect target;
  final VoidCallback onDone;

  /// The card the background shrinks into. Without it the background fades.
  final Rect? card;

  /// Reports how many sets are shown.
  final ValueChanged<int>? onSet;

  /// The set whose piece is gold while the cover is built (CO7).
  final CoverGold? gold;

  /// When the cover starts to move into its card, later with a [gold] piece.
  static Duration shrinkStartOf(CoverSpec spec, {CoverGold? gold});

  /// When the cover is complete.
  static Duration builtAfter(CoverSpec spec);
}

/// Both counted from 0 among the exercises with sets.
typedef CoverGold = ({int exercise, int set});
```

### `lib/ui/training.dart`

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/profile.dart';

/// A ruler, 12 per step, with a fixed orange mark. Without [onChanged] it is
/// a picture only. The number and the buttons beside it belong to the screen
/// (`ZStepper`).
class ZRuler extends StatelessWidget {
  const ZRuler({
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.major,
    required this.format,
    required this.label,
    this.onChanged,
    this.earlier = const [],
    this.large = false,
    super.key,
  });
  final double value;
  final double step;
  final double min;
  final double max;

  /// Every how many steps a long, labelled line is drawn.
  final int major;
  final String Function(double) format;
  final String label;
  final ValueChanged<double>? onChanged;

  /// Earlier values, drawn as dots above the lines, oldest lightest. Only the
  /// large ruler has room for them.
  final List<double> earlier;

  /// The taller ruler of the body weight page, 144 instead of 96.
  final bool large;
}

/// The loaded bar as a picture, on the first cards of Home.
class BarbellView extends StatelessWidget {
  const BarbellView({
    required this.kg,
    required this.unit,
    this.onAccent = false,
    super.key,
  });
  final double kg;
  final WeightUnit unit;

  /// True on an orange card, where the large plates are dark instead of orange.
  final bool onAccent;
}

/// 60 ticks around a value, 236 wide and high: the cardio clock on dark and
/// the average workout time on white.
class TickDial extends StatelessWidget {
  const TickDial({
    required this.share,
    required this.value,
    required this.caption,
    this.onTap,
    this.onDark = false,
    super.key,
  });

  /// 1 is a full round. Above 1 the ticks turn white from the start again. On
  /// white, a second round is drawn inside.
  final double share;
  final String value;
  final String caption;
  final VoidCallback? onTap;
  final bool onDark;
}
```

`ZWeightPicker` of `lib/ui/training/weight_picker.dart` is exported here too, see the last chapter.

### `lib/ui/amounts.dart`

One number of a workout or of the body: how a cover card shows it, and the
sheets that change it. Used by Finish and the past workout.

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/profile.dart';

/// A number with its word below, on a cover. With [onChange] it can be tapped.
class ZAmount extends StatelessWidget {
  const ZAmount(
    this.value,
    this.word, {
    required this.color,
    this.pencil = false,
    this.changeLabel,
    this.onChange,
    this.wordStrut,
    this.figures,
    this.minHeight = ZSize.button,
    super.key,
  });
}

/// The minutes of the workout, 1 to 300. Null when closed without "Save".
Future<int?> showWorkoutTimeSheet(BuildContext context, int minutes);

/// The body weight in kg. Null when closed without "Save".
Future<double?> showBodyWeightSheet(
  BuildContext context, {
  required double kg,
  required WeightUnit unit,
});
```

### `lib/ui/medals.dart`

One library; the parts are in `lib/ui/medals/`. A reached medal is drawn by a fragment shader, one for each `MedalShape`.

```dart
/// The colour of the card below a medal.
enum MedalGround { peach, steel, gold }

/// The numbers a medal is drawn from. [ground] is its card colour.
class MedalLook {
  factory MedalLook.newBest(String weight, {required int count});
  factory MedalLook.weeks(int weeks);
  factory MedalLook.workouts(int workouts);
  factory MedalLook.bodyWeight(int quarters);
  factory MedalLook.lifted(String amount, {required int step});
}

/// A still picture, kept in the image cache.
class Medal extends StatelessWidget {
  const Medal(this.look, {required this.size, this.label, this.shadow = true});
}

/// Live: enters, is turned by dragging, a tap plays the entrance again.
class TurningMedal extends StatefulWidget {
  const TurningMedal(
    this.look, {
    required this.size,
    required this.label,
    this.before,
    this.entrance = true,
  });
}

/// Not reached yet: a ring of stripes.
class OpenMedal extends StatelessWidget {
  const OpenMedal({
    required this.value,
    required this.unit,
    required this.progress,
    required this.stripes,
    required this.size,
    this.label,
  });
}
```

### `lib/ui/awards.dart`

The words around the medals, shared by achievements, Home, Finish and the past workout.

```dart
enum AwardKind { record, workouts, weeks, bodyWeight, lifted }

/// One medal with its words, reached or the next open one.
class Award {}

class AchievementData {
  factory AchievementData.read(AppStores stores);

  /// The medals one workout reached, rarest first, new bests aside.
  static List<Award> reachedBy(AppStores stores, WorkoutMilestones reached);
}

/// The card below a medal.
BoxDecoration medalGround(MedalGround ground, double corner);

/// A reached medal, large, to be turned.
void showMedalSheet(BuildContext context, Award award);
```

### `lib/ui/charts.dart`

One library; the parts are in `lib/ui/charts/`. All are painted directly.

```dart
import 'package:material_ui/material_ui.dart';

import '../domain/insights.dart';

/// Bars with an optional usual band. Dragging selects a bar.
///
/// [highlighted] is the chosen time span. A [selected] bar takes its place.
class ZBars extends StatelessWidget {
  const ZBars({
    required this.values,
    this.selected,
    this.highlighted = const {},
    this.usual,
    this.height = 130,
    this.onSelected,
    required this.describe,
    this.onOrange = false,
    this.inside,
    this.below,
    this.bleed = 0,
    super.key,
  });
  final List<double> values;
  final int? selected;
  final Set<int> highlighted;
  final UsualRange? usual;
  final double height;
  final ValueChanged<int?>? onSelected;
  final String Function(int) describe;
  final bool onOrange;

  /// A short text at the top of each bar. It makes the bars wide columns.
  final List<String>? inside;

  /// A short text under each bar. They add to [height].
  final List<String>? below;

  /// How far the usual band reaches past both sides, to the edges of a card.
  final double bleed;
}

/// The part from [highlightFrom] on is orange, the rest dark.
///
/// With [axes] there are percent lines on the right and months below, which
/// add to [height]. Without, the line fills the box from its lowest to its
/// highest value. [onDark] draws it white and glowing.
class ZLine extends StatelessWidget {
  const ZLine({
    required this.points,
    required this.highlightFrom,
    this.others = const [],
    this.height = 150,
    this.axes = true,
    required this.semanticLabel,
    this.onDark = false,
    this.until,
    this.selected,
    this.onSelected,
    this.describe,
    super.key,
  });
  final List<StrengthPoint> points;
  final DateTime highlightFrom;
  final List<List<StrengthPoint>> others;
  final double height;
  final bool axes;
  final String semanticLabel;
  final bool onDark;

  /// The right end of the time axis, usually today. Without it, the last date.
  final DateTime? until;

  /// An index into [points].
  final int? selected;

  /// Set to pick a point by dragging, tapping, keys or screen reader.
  final ValueChanged<int?>? onSelected;

  /// Says one point.
  final String Function(int)? describe;
}

/// The small gauge in a muscle row, 18 high. Hidden from screen readers, the
/// row says the amount and how it compares.
class UsualGauge extends StatelessWidget {
  const UsualGauge({
    required this.value,
    required this.max,
    this.usual,
    super.key,
  });
  final double value;
  final double max;
  final UsualRange? usual;
}

class ZCalendarDay {
  const ZCalendarDay({
    required this.date,
    required this.cover,
    this.label = '',
    this.gold = false,
  });
  final DateTime date;
  final Widget cover;
  final String label;

  /// A gold frame around the cover (CO7).
  final bool gold;
}

/// Weekday names and weeks from Monday to Sunday, with covers on the days that
/// had a workout. Only days from [from] to [to] are shown. It takes its width
/// from the card, rows are 48 high.
class ZCalendar extends StatelessWidget {
  const ZCalendar({
    required this.from,
    required this.to,
    required this.today,
    required this.days,
    required this.onTap,
    this.onDark = false,
    this.compact = false,
    super.key,
  });
  final DateTime from;
  final DateTime to;
  final DateTime today;
  final List<ZCalendarDay> days;
  final ValueChanged<DateTime> onTap;
  final bool onDark;
  final bool compact;
}

/// Three months as dots, for the workouts card on Home, each with its name and
/// count. The count is the number of entries of [workoutDays] in the month. For
/// dark cards.
class DotMonths extends StatelessWidget {
  const DotMonths({required this.today, required this.workoutDays, super.key});
  final DateTime today;
  final Set<DateTime> workoutDays;
}

/// One orange disc per workout this week, dashed for open ones. The disc
/// [landing] drops in once.
class GoalDiscs extends StatelessWidget {
  const GoalDiscs({
    required this.done,
    required this.goal,
    this.landing,
    super.key,
  });
  final int done;
  final int goal;
  final int? landing;
}
```

## Added on 24 December 2026

For the running workout page, the weight pickers and saving a changed workout. The code blocks above are updated by the change that builds this.

```dart
// lib/domain/profile.dart
enum PlateColours { zenith, competition, iron }
// Profile: + restTimer (true), plateColours (zenith),
//          platesOffKg and platesOffLb (List<double>, empty): sizes that are switched off

// lib/domain/exercise.dart
// ExerciseInfo: + loadsPlates (false). Only used for Equipment.machine.

// ExerciseStore
Future<void> setLoadsPlates(String id, bool value);

// SessionStore
/// To the place [to] among all exercises. Finished ones stay above. The first
/// unfinished place is the lowest [to]. Moved above the current exercise, it
/// becomes the current one.
Future<void> moveExercise(String exerciseId, int to);
/// The plates of one side as they were tapped, in the shown unit. Null when
/// nothing was tapped. Kept in memory until the workout ends.
List<double>? platesOf(String exerciseId);
void keepPlates(String exerciseId, List<double>? plates);

// PlanStore
/// For the Undo of the workout page, and for drafts of earlier versions.
Undo? restorerOf(String id);
Future<TakenOver?> storeUnsaved();

// lib/ui/training/weight_picker.dart
class ZWeightPicker extends StatelessWidget {
  const ZWeightPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,       // ValueChanged<double>, kg
    this.loadsPlates = false,
    this.onLoadsPlates,            // ValueChanged<bool>?, shows the switch
    this.colours = PlateColours.zenith,
    this.platesOff = const [],     // in the shown unit
    this.plates,                   // List<double>?, as tapped
    this.onPlates,                 // ValueChanged<List<double>>?
    super.key,
  });
}

// lib/ui/training.dart also exports
/// The plate sizes of [unit], heaviest first.
List<double> plateSizes(WeightUnit unit);

/// A plate seen from the front with its number. With [off] only its dashed
/// outline is left. Silent.
class PlateFace extends StatelessWidget {
  const PlateFace({
    required this.weight,
    required this.unit,
    this.colours = PlateColours.zenith,
    this.size = 54,
    this.off = false,
    super.key,
  });
}
```

Database version 22: `UserData.restTimer` (1), `UserData.plateColours` ('zenith'), `UserData.platesOffKg` and `platesOffLb` (''), `Exercise.loadsPlates` (0, and 1 for bundled machines that are loaded with plates), table `PlanDraft` (`planId`, `content` as JSON, `changedAt`).

## Every time of a workout

```dart
// lib/domain/calculations_progress.dart
WorkoutProgress? progressOfWorkout(
  List<PastWorkout> history,
  String planId, {
  required DateTime today,
  WorkoutPlan? plan,               // null when it was deleted
  WeightUnit unit = WeightUnit.kg,
});

// lib/domain/insights.dart
enum ProgressMeasure { weight, reps, time }
// ProgressEntry: sets, best, value (what the line follows, null for a time
//                without weight on a line of weights), change, weaker
// ExerciseProgress: exercise, measure, entries (one per time, null when not done)
// WorkoutProgress: planId, name, cover, times (oldest first), exercises by id,
//                  hasWeight, bars, rowsAt(index)

// lib/domain/wording.dart
String timesSinceText(int count, DateTime first, DateTime today);
String progressText(ExerciseProgress row, ProgressEntry entry, WeightUnit unit);
String changeSinceText(DateTime? day, DateTime today);  // null: 'last time'

// Shared rules: HI1 and ST6.
// lib/domain/calculations_records.dart
({PastWorkout workout, List<SetEntry> sets})? lastTimeOf(
  String exerciseId,
  String? planId,
  List<PastWorkout> earlier,       // oldest first
);
// lib/domain/calculations_strength.dart
bool followsWeight(Iterable<bool> times);  // oldest first, had weight

// lib/ui/progress_card.dart
class ZProgressCard extends StatelessWidget {
  const ZProgressCard(
    this.progress, {
    required this.today,
    required this.onTap,
    this.workoutId,                // whose bar is orange, else the latest
    super.key,
  });
}
```

## The live card

For the Live Activity of an iPhone and the Live Update of Android, see [DESIGN 9.10](DESIGN.md#910-while-a-workout-is-running).

```dart
// lib/domain/session.dart
/// [entry] as it is logged: with an effort level, or without one if [exercise]
/// does not log it.
SetEntry cardioEntry(ExerciseInfo exercise, SessionSet set, SetEntry entry);

// lib/domain/live_card.dart
/// What the phone shows of the running workout, with one step for each open set.
LiveCard liveCardOf(RunningWorkout workout, {...});
/// One tap with everything it changed. Applying it twice gives the same.
class LiveTap {...}

// lib/app/live_cover.dart
/// The cover as a square PNG.
Future<Uint8List?> drawLiveCover(CoverSpec spec, String? folder);
```

**How it works.** The app writes the whole card as JSON, with every step up to the end of the workout. The phone keeps it together with the taps that the app has not stored yet, in one file that is replaced as a whole. A tap is written there first, then the card moves on to its next step, all without the app. The app takes the taps over when it starts, when it comes to the front, or at once if it runs. The number of the last tap is stored in the same write as the set, and goes back to the phone with the next card (`applied`), which forgets the tap then. So a tap is neither lost nor counted twice, wherever the app is stopped.

**What cannot be stored** stays with the phone, together with the taps after it. `catchUp()` throws then, and so do `finish()` and `discard()`, because the end of a workout also ends its taps. A tap that can never be stored, because its set is gone or it cannot be read, is passed over.

**Taps on top of a newer card.** The clock belongs to a set, so every step has its own (`clock`), and only "Start" and "Pause" change it. "Start" pauses the others at the time of the tap. The rest belongs to the workout: that of a tap counts unless its set is no longer up and the app has started a later one. A step without a clock can therefore never run.

**The end of a rest on Android** is announced by `LiveService`. For the case that the system ends it, `RestEnd.kt` also sets an alarm. Whoever comes first notes the end in the file, so it buzzes once. The alarm is not exact, which would need a permission that the user has to give.

| Place | Task |
|---|---|
| `lib/domain/live_card.dart` | Decides all words, buttons and steps |
| `lib/data/live_sync.dart` | Sends the card, fetches the taps |
| `lib/services/live_activity_service.dart` | The channel `zenith/live` |
| `android/…/Live*.kt` | Keeps, draws and answers on Android |
| `ios/Runner/Live*.swift` | Keeps and answers on an iPhone |
| `ios/LiveCard/`, `ios/Shared/` | The extension that draws the Live Activity |
| `test/fixtures/live_taps.json` | Holds Dart, Kotlin and Swift to the same rules. `flutter test --update-goldens test/domain/live_taps_test.dart` writes it anew |

Whoever changes the JSON so that an older phone part cannot read it raises `liveCardVersion` in Dart, Kotlin and Swift.
