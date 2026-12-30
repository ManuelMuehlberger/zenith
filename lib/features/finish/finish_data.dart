import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/plan_changes.dart';
import '../../domain/plan_saving.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../ui/cover.dart';

/// Where the body weight ruler starts when nothing was ever entered.
const _firstBodyWeightKg = 70.0;

/// A great jump and the piece of the cover that is its set.
typedef FinishJump = ({CoverGold piece, String exercise, double percent});

/// The plan of the workout and what was arranged differently today.
typedef FinishKeep = ({String planId, String name, List<PlanChange> changes});

/// What the finish page shows, read once when it opens. Saving changes the
/// stores while the page is still on screen, and it must not change with them.
class FinishData {
  FinishData._({
    required this.workout,
    required this.summary,
    required this.isFirst,
    required this.unit,
    required this.weeklyGoal,
    required this.todayKg,
    required this.startKg,
    this.jump,
    this.keep,
  }) : cover = workout.cover;

  /// Null while no workout is running.
  static FinishData? read(AppStores stores, {int? minutes}) {
    if (stores.session.current == null) return null;
    final workout = stores.session.preview(minutes: minutes);
    final weights = stores.insights.bodyWeight(Timeframe.months6).entries;
    final latest = weights.lastOrNull;
    final now = stores.now();
    final isToday =
        latest != null &&
        latest.date.year == now.year &&
        latest.date.month == now.month &&
        latest.date.day == now.day;
    return FinishData._(
      workout: workout,
      summary: stores.insights.summary(workout),
      isFirst: stores.history.workouts.isEmpty,
      unit: stores.profile.profile?.unit ?? WeightUnit.kg,
      weeklyGoal: stores.profile.profile?.weeklyGoal ?? 3,
      todayKg: isToday ? latest.kg : null,
      startKg: latest?.kg ?? _firstBodyWeightKg,
      jump: _jumpOf(stores, workout),
      keep: _keepOf(stores),
    );
  }

  /// Null without a plan that still exists, and when nothing was changed.
  static FinishKeep? _keepOf(AppStores stores) {
    final workout = stores.session.current!;
    final trace = stores.session.trace;
    final id = workout.planId;
    final plan = id == null ? null : storedPlan(stores.plans, id);
    if (trace == null || plan == null) return null;
    final changes = _possible(
      stores,
      planChanges(trace, workout.exercises, plan),
    );
    return changes.isEmpty
        ? null
        : (planId: plan.id, name: nameToSave(plan), changes: changes);
  }

  /// A deleted exercise does not go into a plan again.
  static List<PlanChange> _possible(
    AppStores stores,
    List<PlanChange> changes,
  ) => [
    for (final change in changes)
      if (change.kind == PlanChangeKind.removed ||
          stores.exercises.byId(change.exercise.id) != null)
        change,
  ];

  static FinishJump? _jumpOf(AppStores stores, PastWorkout workout) {
    final found = stores.insights.jumpOf(workout);
    if (found == null) return null;
    return (
      piece: (exercise: found.exercise, set: found.set),
      exercise: found.moment.exercise!.name,
      percent: found.moment.gainPercent!,
    );
  }

  final PastWorkout workout;
  final WorkoutSummary summary;
  final CoverSpec cover;

  /// Nothing to compare with, and a medal of its own.
  final bool isFirst;
  final WeightUnit unit;
  final int weeklyGoal;

  /// The body weight already stored for today.
  final double? todayKg;
  final double startKg;

  /// The great jump of this workout (CO7).
  final FinishJump? jump;

  /// What can be kept in the plan.
  final FinishKeep? keep;

  /// `Tuesday 22 December`
  String get date => longDayText(workout.startedAt, workout.startedAt);

  /// `Change since 16 Dec`, or null without anything to compare with.
  String? get since {
    if (isFirst || summary.changes.every((change) => change.isFirstTime)) {
      return null;
    }
    return changeSinceText(summary.comparedWith, workout.startedAt);
  }

  /// The weight lifted by the first [sets] sets, as a number of [unit]. Null
  /// when the whole workout lifted none.
  String? liftedAfter(int sets) => _kgAfter(workout.setCount) == 0
      ? null
      : numberText(weightIn(_kgAfter(sets), unit).round());

  double _kgAfter(int sets) => workout.exercises
      .expand((exercise) => exercise.liftedBySet)
      .take(sets)
      .fold(0, (sum, kg) => sum + kg);
}
