import 'package:uuid/uuid.dart';
import '../domain/set_kind.dart';
import 'typedefs.dart';

// policy: allow-public-api names the logged values a user can empty again.

class WorkoutSet {
  final WorkoutSetId id;
  final WorkoutExerciseId workoutExerciseId;
  final int setIndex;

  // --- Template Fields ---
  final int? targetReps;
  final double? targetWeight;
  final int? targetRestSeconds;
  final int? targetDurationSeconds;
  final int? targetDifficulty;

  /// What a set of a running workout starts with where that is not what was
  /// planned, from last time.
  final int? startReps;
  final double? startWeight;

  /// What was entered ahead for a set of a running workout. It holds over what
  /// the set would start with and over a logged weight of an earlier set.
  final int? changedReps;
  final double? changedWeight;

  int? get reps => startReps ?? targetReps;
  double? get weight => startWeight ?? targetWeight;

  // --- Logged Fields ---
  final int? actualReps;
  final double? actualWeight;
  final int? actualDurationSeconds;
  final int? actualDifficulty;
  final bool isCompleted;

  /// Warm-up, normal or wind-down.
  final SetKind kind;

  WorkoutSet({
    WorkoutSetId? id,
    required this.workoutExerciseId,
    required this.setIndex,
    this.targetReps,
    this.targetWeight,
    this.targetRestSeconds,
    this.targetDurationSeconds,
    this.targetDifficulty,
    this.startReps,
    this.startWeight,
    this.changedReps,
    this.changedWeight,
    this.actualReps,
    this.actualWeight,
    this.actualDurationSeconds,
    this.actualDifficulty,
    this.isCompleted = false,
    this.kind = SetKind.normal,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workoutExerciseId': workoutExerciseId,
      'setIndex': setIndex,
      'targetReps': targetReps,
      'targetWeight': targetWeight,
      'targetRestSeconds': targetRestSeconds,
      'targetDurationSeconds': targetDurationSeconds,
      'targetDifficulty': targetDifficulty,
      'startReps': startReps,
      'startWeight': startWeight,
      'changedReps': changedReps,
      'changedWeight': changedWeight,
      'actualReps': actualReps,
      'actualWeight': actualWeight,
      'actualDurationSeconds': actualDurationSeconds,
      'actualDifficulty': actualDifficulty,
      'isCompleted': isCompleted ? 1 : 0,
      'kind': kind.name,
    };
  }

  factory WorkoutSet.fromMap(Map<String, dynamic> map) {
    return WorkoutSet(
      id: _readRequiredString(map, 'id'),
      workoutExerciseId: _readRequiredString(map, 'workoutExerciseId'),
      setIndex: _readRequiredInt(map, 'setIndex'),
      targetReps: _readNullableInt(map, 'targetReps'),
      targetWeight: _readNullableDouble(map, 'targetWeight'),
      targetRestSeconds: _readNullableInt(map, 'targetRestSeconds'),
      targetDurationSeconds: _readNullableInt(map, 'targetDurationSeconds'),
      targetDifficulty: _readNullableInt(map, 'targetDifficulty'),
      startReps: _readNullableInt(map, 'startReps'),
      startWeight: _readNullableDouble(map, 'startWeight'),
      changedReps: _readNullableInt(map, 'changedReps'),
      changedWeight: _readNullableDouble(map, 'changedWeight'),
      actualReps: _readNullableInt(map, 'actualReps'),
      actualWeight: _readNullableDouble(map, 'actualWeight'),
      actualDurationSeconds: _readNullableInt(map, 'actualDurationSeconds'),
      actualDifficulty: _readNullableInt(map, 'actualDifficulty'),
      isCompleted: _readBool(map, 'isCompleted'),
      kind: SetKind.read(map['kind']),
    );
  }

  WorkoutSet copyWith({
    WorkoutSetId? id,
    WorkoutExerciseId? workoutExerciseId,
    int? setIndex,
    Object? targetReps = _undefined,
    Object? targetWeight = _undefined,
    Object? targetRestSeconds = _undefined,
    Object? targetDurationSeconds = _undefined,
    Object? targetDifficulty = _undefined,
    Object? startReps = _undefined,
    Object? startWeight = _undefined,
    Object? changedReps = _undefined,
    Object? changedWeight = _undefined,
    Object? actualReps = _undefined,
    Object? actualWeight = _undefined,
    Object? actualDurationSeconds = _undefined,
    Object? actualDifficulty = _undefined,
    Object? isCompleted = _undefined,
    SetKind? kind,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
      setIndex: setIndex ?? this.setIndex,
      targetReps: targetReps == _undefined
          ? this.targetReps
          : targetReps as int?,
      targetWeight: targetWeight == _undefined
          ? this.targetWeight
          : targetWeight as double?,
      targetRestSeconds: targetRestSeconds == _undefined
          ? this.targetRestSeconds
          : targetRestSeconds as int?,
      targetDurationSeconds: targetDurationSeconds == _undefined
          ? this.targetDurationSeconds
          : targetDurationSeconds as int?,
      targetDifficulty: targetDifficulty == _undefined
          ? this.targetDifficulty
          : targetDifficulty as int?,
      startReps: startReps == _undefined ? this.startReps : startReps as int?,
      startWeight: startWeight == _undefined
          ? this.startWeight
          : startWeight as double?,
      changedReps: changedReps == _undefined
          ? this.changedReps
          : changedReps as int?,
      changedWeight: changedWeight == _undefined
          ? this.changedWeight
          : changedWeight as double?,
      actualReps: actualReps == _undefined
          ? this.actualReps
          : actualReps as int?,
      actualWeight: actualWeight == _undefined
          ? this.actualWeight
          : actualWeight as double?,
      actualDurationSeconds: actualDurationSeconds == _undefined
          ? this.actualDurationSeconds
          : actualDurationSeconds as int?,
      actualDifficulty: actualDifficulty == _undefined
          ? this.actualDifficulty
          : actualDifficulty as int?,
      isCompleted: isCompleted == _undefined
          ? this.isCompleted
          : (isCompleted as bool?) ?? this.isCompleted,
      kind: kind ?? this.kind,
    );
  }
}

// Sentinel object to distinguish between null and undefined
const Object _undefined = Object();

String _readRequiredString(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw FormatException('Missing or invalid "$key" for WorkoutSet');
}

int _readRequiredInt(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Missing or invalid "$key" for WorkoutSet');
}

int? _readNullableInt(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  throw FormatException('Invalid "$key" for WorkoutSet: expected int');
}

double? _readNullableDouble(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  throw FormatException('Invalid "$key" for WorkoutSet: expected num');
}

bool _readBool(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    return false;
  }
  if (value is bool) {
    return value;
  }
  if (value is int) {
    return value == 1;
  }
  throw FormatException('Invalid "$key" for WorkoutSet: expected bool or int');
}
