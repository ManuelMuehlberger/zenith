import 'package:flutter/foundation.dart';

/// What a picked backup holds, compared with what is on the phone.
@immutable
class BackupContents {
  const BackupContents({
    this.onlyInBackup = 0,
    this.inBoth = 0,
    this.onlyOnPhone = 0,
    this.changed = 0,
    this.bodyWeights = 0,
    this.ownExercises = 0,
    this.plans = const [],
    this.lastWorkout,
    this.savedAt,
    this.isPhoneEmpty = false,
  });

  /// Finished workouts. The first number is what adding brings.
  final int onlyInBackup;
  final int inBoth;
  final int onlyOnPhone;

  /// Those of [inBoth] that are not the same on both sides.
  final int changed;

  /// What else adding brings: days with a body weight, own exercises, and the
  /// names of workouts to start.
  final int bodyWeights;
  final int ownExercises;
  final List<String> plans;

  /// The last finished workout in the backup.
  final DateTime? lastWorkout;

  /// Null if the file does not say when it was saved.
  final DateTime? savedAt;

  /// Nothing of the person is on the phone. Then the whole backup is restored,
  /// with its settings.
  final bool isPhoneEmpty;

  bool get hasNothingNew =>
      onlyInBackup == 0 &&
      bodyWeights == 0 &&
      ownExercises == 0 &&
      plans.isEmpty;

  BackupContents copyWith({DateTime? savedAt, bool? isPhoneEmpty}) =>
      BackupContents(
        onlyInBackup: onlyInBackup,
        inBoth: inBoth,
        onlyOnPhone: onlyOnPhone,
        changed: changed,
        bodyWeights: bodyWeights,
        ownExercises: ownExercises,
        plans: plans,
        lastWorkout: lastWorkout,
        savedAt: savedAt ?? this.savedAt,
        isPhoneEmpty: isPhoneEmpty ?? this.isPhoneEmpty,
      );
}
