import 'part_key.dart';
import 'phone_parts.dart';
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

/// How many of each kind would go.
// policy: allow-public-api asked on the page.
final class BrakeQuestion {
  const BrakeQuestion(
    this.side, {
    required this.keys,
    required this.workouts,
    required this.weights,
    required this.exercises,
    required this.plans,
  });

  final BrakeSide side;

  /// An answer only holds for the same rows.
  final Set<String> keys;

  final int workouts;
  final int weights;
  final int exercises;
  final int plans;

  bool isSameAs(BrakeQuestion other) =>
      other.side == side &&
      other.keys.length == keys.length &&
      other.keys.containsAll(keys);
}

// policy: allow-public-api what one run may delete without a question.
const mostWorkoutsGone = 10;
// policy: allow-public-api what one run may delete without a question.
const mostWeightsGone = 10;
// policy: allow-public-api what one run may delete without a question.
const mostExercisesGone = 5;
// policy: allow-public-api that many plans can always go.
const fewPlansGone = 2;

/// The question to ask if deleting [gone] is a lot, or null. [plansBefore] is
/// how many plans there were.
// policy: allow-public-api stops a mistake, also one of our own.
BrakeQuestion? brakeFor(
  BrakeSide side,
  Iterable<String> gone, {
  required int plansBefore,
}) {
  Set<String> lives(String kind) => {
    for (final key in gone)
      if (kindOf(key) == kind && key == lifeOf(rootOf(key))) key,
  };
  final workouts = lives(workoutTable.kind);
  final exercises = lives(exerciseTable.kind);
  final plans = lives(planTable.kind);
  final weights = {
    for (final key in gone)
      if (kindOf(key) == weightTable.kind) key,
  };
  final isMuch =
      workouts.length > mostWorkoutsGone ||
      weights.length > mostWeightsGone ||
      exercises.length > mostExercisesGone ||
      plans.length > fewPlansGone && plans.length * 2 > plansBefore;
  if (!isMuch) return null;
  return BrakeQuestion(
    side,
    keys: {...workouts, ...exercises, ...plans, ...weights},
    workouts: workouts.length,
    weights: weights.length,
    exercises: exercises.length,
    plans: plans.length,
  );
}

int plansIn(Iterable<String> keys) => keys
    .where((key) => kindOf(key) == planTable.kind && key == lifeOf(rootOf(key)))
    .length;

// policy: allow-public-api how the brake counts what a phone has.
int plansOn(PhoneParts phone) => plansIn(phone.parts.keys);
