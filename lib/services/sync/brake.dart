import 'package:flutter/foundation.dart' show mapEquals;

import 'amounts.dart';
import 'part_key.dart';
import 'sync_schema.dart';

/// Where so much was deleted that a person should say whether it was meant.
// policy: allow-public-api asked on the page.
enum BrakeSide {
  /// On this phone. The others would delete it too.
  here,

  /// On another phone, or by a mistake. This phone would delete it too.
  elsewhere,
}

/// What a person decides about it.
// policy: allow-public-api asked on the page.
enum BrakeAnswer { keep, delete }

/// How many of each kind would go. One that is emptied counts like one that is
/// deleted.
// policy: allow-public-api asked on the page.
final class BrakeQuestion {
  BrakeQuestion(this.side, this.lost, {required this.earlier});

  final BrakeSide side;

  /// What is left of each, by its key, or null. An answer only holds for the
  /// same ones in the same state.
  final Map<String, Amount?> lost;

  /// How many are gone since yesterday already. No answer brings them back.
  final int earlier;

  late final int workouts = _count(workoutTable.kind);
  late final int weights = _count(weightTable.kind);
  late final int exercises = _count(exerciseTable.kind);
  late final int plans = _count(planTable.kind);

  int _count(String kind) => _of(kind, lost.keys);

  bool isSameAs(BrakeQuestion other) =>
      other.side == side && mapEquals(_texts(other.lost), _texts(lost));

  static Map<String, String> _texts(Map<String, Amount?> lost) => {
    for (final MapEntry(:key, :value) in lost.entries) key: '$value',
  };
}

int _of(String kind, Iterable<String> keys) =>
    keys.where((key) => kindOf(key) == kind).length;

// policy: allow-public-api what may be deleted in a day without a question.
const mostWorkoutsGone = 10;
// policy: allow-public-api what may be deleted in a day without a question.
const mostWeightsGone = 10;
// policy: allow-public-api what may be deleted in a day without a question.
const mostExercisesGone = 5;
// policy: allow-public-api that many plans can always go.
const fewPlansGone = 2;

/// What is gone within this time is counted together.
// policy: allow-public-api what may be deleted in a day without a question.
const brakeTime = Duration(hours: 24);

/// Whether losing the things with these [keys] is a lot. [plansBefore] is how
/// many plans there were.
// policy: allow-public-api stops a mistake, also one of our own.
bool isMuch(Iterable<String> keys, {required int plansBefore}) {
  final plans = _of(planTable.kind, keys);
  return _of(workoutTable.kind, keys) > mostWorkoutsGone ||
      _of(weightTable.kind, keys) > mostWeightsGone ||
      _of(exerciseTable.kind, keys) > mostExercisesGone ||
      plans > fewPlansGone && plans * 2 > plansBefore;
}

// policy: allow-public-api how the brake counts what a phone has.
int plansIn(Iterable<String> keys) => keys
    .where((key) => kindOf(key) == planTable.kind && key == lifeOf(rootOf(key)))
    .length;
