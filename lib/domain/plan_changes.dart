import 'dart:math';

import 'exercise.dart';
import 'plan.dart';
import 'plan_trace.dart';
import 'session.dart';
import 'usual_sets.dart';

// policy: allow-public-api the card of the finish page names each.
enum PlanChangeKind { sets, added, removed, switched }

/// One thing that was arranged differently today than the plan has it.
// policy: allow-public-api offered on the finish page.
class PlanChange {
  const PlanChange({
    required this.kind,
    required this.exercise,
    this.plannedId,
    this.sessionId,
    this.replaced,
    this.sets,
    this.was,
    this.warmUps = const [],
    this.windDowns = const [],
    this.after = const [],
    this.before = const [],
  });

  final PlanChangeKind kind;

  /// What the row shows: of a switch the new one.
  final ExerciseInfo exercise;

  /// The entry of the plan, null for an added exercise.
  final String? plannedId;

  /// The exercise of the workout, for an added one.
  final String? sessionId;

  /// What [exercise] was done instead of.
  final ExerciseInfo? replaced;

  /// How many normal sets the plan would get, and how many it has. Null when
  /// the number stays.
  final int? sets;
  final int? was;

  /// The warm-ups and wind-downs the plan would get on top, as logged today.
  final List<SetEntry> warmUps;
  final List<SetEntry> windDowns;

  /// The neighbours of an added exercise, the nearest first: ids of planned
  /// exercises, and of other added ones as [token] has them.
  final List<String> after;
  final List<String> before;

  /// Tells this change from all others, also after the page is opened again.
  String get key => '${kind.name}:${plannedId ?? sessionId}:${exercise.id}';

  /// How [after] and [before] name an added exercise.
  String get token => _addedToken(sessionId!);
}

String _addedToken(String sessionId) => 'added:$sessionId';

/// The logged sets of [exercises].
List<SetEntry> _logged(Iterable<SessionExercise> exercises) => [
  for (final exercise in exercises)
    for (final set in exercise.sets) ?set.logged,
];

/// What the workout [today] changes about [plan], which it was started from as
/// [trace] says. Sets that were not logged, other weights and reps and another
/// order are no change. What no longer fits [plan] is left out.
List<PlanChange> planChanges(
  PlanTrace trace,
  List<SessionExercise> today,
  WorkoutPlan plan,
) => _Comparison(trace, today, plan).changes();

class _Comparison {
  _Comparison(this.trace, this.today, this.plan) {
    _place();
  }

  final PlanTrace trace;
  final List<SessionExercise> today;
  final WorkoutPlan plan;

  /// By the id of the planned exercise: what stands in its place today, and
  /// what was switched out of it after some sets.
  final _holder = <String, SessionExercise>{};
  final _parts = <String, List<SessionExercise>>{};

  /// Where each exercise of the workout stands, by its id.
  final _tokens = <String, String>{};

  void _place() {
    for (final exercise in today) {
      final origin = trace.holders[exercise.id];
      final switchedFrom = trace.left[exercise.id];
      if (origin != null) {
        _holder[origin] = exercise;
      } else if (switchedFrom != null) {
        (_parts[switchedFrom] ??= []).add(exercise);
      }
      if (origin ?? switchedFrom case final id?) _tokens[exercise.id] = id;
    }
    _takeBack();
  }

  /// An exercise that was removed and added again is the planned one.
  void _takeBack() {
    for (final exercise in today) {
      if (_tokens.containsKey(exercise.id)) continue;
      final gone = trace.plan
          .where((s) => s.slug == exercise.exercise.id)
          .map((s) => s.plannedId)
          .where((id) => !_holder.containsKey(id))
          .firstOrNull;
      if (gone == null) continue;
      _holder[gone] = exercise;
      _tokens[exercise.id] = gone;
    }
  }

  List<PlanChange> changes() {
    final extra = <SessionExercise>[];
    final found = <String, PlanChange>{};
    final removed = <PlanChange>[];
    for (final started in trace.plan) {
      final planned = _plannedOf(started);
      final holder = _holder[started.plannedId];
      final parts = _parts[started.plannedId] ?? const [];
      final done = _logged(parts).length;
      if (holder == null) {
        if (parts.isEmpty && planned != null) removed.add(_removed(planned));
      } else if (holder.exercise.id == started.slug) {
        final change = planned == null
            ? null
            : _setsOf(started, planned, holder, _logged([...parts, holder]));
        if (change != null) found[holder.id] = change;
      } else if (done >= started.sets) {
        // Everything planned was done before, so this one came on top.
        extra.add(holder);
      } else if (planned != null &&
          (parts.isEmpty || _logged([holder]).isNotEmpty)) {
        found[holder.id] = _switched(
          started,
          planned,
          holder,
          _logged([...parts, holder]),
        );
      }
    }
    for (final change in _added(extra)) {
      found[change.sessionId!] = change;
    }
    return List.unmodifiable([
      for (final exercise in today) ?found[exercise.id],
      ...removed,
    ]);
  }

  /// Null when the plan meanwhile lost it or has another exercise there.
  PlannedExercise? _plannedOf(StartedExercise started) => plan.exercises
      .where((p) => p.id == started.plannedId && p.exercise.id == started.slug)
      .firstOrNull;

  /// What of [done] is more of each kind than was planned then and is now: the
  /// number of normal sets, and the further warm-ups and wind-downs.
  ({int? sets, int was, List<SetEntry> warmUps, List<SetEntry> windDowns})
  _more(StartedExercise started, PlannedExercise planned, List<SetEntry> done) {
    final others =
        trace.others[started.plannedId] ?? (warmUps: 0, windDowns: 0);
    final atStart = {
      SetKind.warmUp: others.warmUps,
      SetKind.normal: started.sets - others.warmUps - others.windDowns,
      SetKind.windDown: others.windDowns,
    };
    int most(SetKind kind) => max(
      atStart[kind]!,
      planned.sets.where((set) => set.kind == kind).length,
    );
    List<SetEntry> of(SetKind kind) => [
      for (final set in done)
        if (set.kind == kind) set,
    ];
    final normal = of(SetKind.normal).length;
    return (
      sets: normal > most(SetKind.normal) ? normal : null,
      was: measuredSets(planned.sets).length,
      warmUps: of(SetKind.warmUp).skip(most(SetKind.warmUp)).toList(),
      windDowns: of(SetKind.windDown).skip(most(SetKind.windDown)).toList(),
    );
  }

  PlanChange? _setsOf(
    StartedExercise started,
    PlannedExercise planned,
    SessionExercise holder,
    List<SetEntry> done,
  ) {
    final more = _more(started, planned, done);
    if (more.sets == null && more.warmUps.isEmpty && more.windDowns.isEmpty) {
      return null;
    }
    return PlanChange(
      kind: PlanChangeKind.sets,
      exercise: holder.exercise,
      plannedId: planned.id,
      sets: more.sets,
      was: more.sets == null ? null : more.was,
      warmUps: more.warmUps,
      windDowns: more.windDowns,
    );
  }

  PlanChange _switched(
    StartedExercise started,
    PlannedExercise planned,
    SessionExercise holder,
    List<SetEntry> done,
  ) {
    final more = holder.exercise.kind == planned.exercise.kind
        ? _more(started, planned, done)
        : null;
    return PlanChange(
      kind: PlanChangeKind.switched,
      exercise: holder.exercise,
      replaced: planned.exercise,
      plannedId: planned.id,
      sets: more?.sets,
      was: more?.sets == null ? null : more!.was,
      warmUps: more?.warmUps ?? const [],
      windDowns: more?.windDowns ?? const [],
    );
  }

  PlanChange _removed(PlannedExercise planned) => PlanChange(
    kind: PlanChangeKind.removed,
    exercise: planned.exercise,
    plannedId: planned.id,
  );

  /// The exercises that came on top and have a logged set.
  List<PlanChange> _added(List<SessionExercise> extra) {
    final ids = {
      for (final exercise in extra) exercise.id,
      for (final exercise in today)
        if (!_tokens.containsKey(exercise.id)) exercise.id,
    };
    final order = [
      for (final exercise in today)
        ids.contains(exercise.id)
            ? _addedToken(exercise.id)
            : _tokens[exercise.id]!,
    ];
    final meanwhile = _addedMeanwhile();
    final added = <PlanChange>[];
    for (final (index, exercise) in today.indexed) {
      if (!ids.contains(exercise.id) || _logged([exercise]).isEmpty) continue;
      final slug = exercise.exercise.id;
      if ((meanwhile[slug] ?? 0) > 0) {
        meanwhile[slug] = meanwhile[slug]! - 1;
        continue;
      }
      added.add(
        PlanChange(
          kind: PlanChangeKind.added,
          exercise: exercise.exercise,
          sessionId: exercise.id,
          after: order.sublist(0, index).reversed.toList(),
          before: order.sublist(index + 1),
        ),
      );
    }
    return added;
  }

  /// How often each exercise joined the plan since the workout started.
  Map<String, int> _addedMeanwhile() {
    final counts = <String, int>{};
    for (final planned in plan.exercises) {
      final slug = planned.exercise.id;
      counts[slug] = (counts[slug] ?? 0) + 1;
    }
    for (final started in trace.plan) {
      counts[started.slug] = (counts[started.slug] ?? 0) - 1;
    }
    return counts;
  }
}

/// [plan] with the [chosen] changes. Name, cover, folder and order stay.
/// [plannedFor] gives an exercise that joins the plan its sets and rest.
WorkoutPlan withChanges(
  WorkoutPlan plan,
  Iterable<PlanChange> chosen, {
  required PlannedExercise Function(ExerciseInfo exercise) plannedFor,
}) {
  final entries = [
    for (final planned in plan.exercises) (token: planned.id, planned: planned),
  ];
  int at(String token) => entries.indexWhere((e) => e.token == token);

  for (final change in chosen) {
    if (change.kind == PlanChangeKind.added) {
      final after = change.after.map(at).where((i) => i >= 0).firstOrNull;
      final before = change.before.map(at).where((i) => i >= 0).firstOrNull;
      entries.insert(after != null ? after + 1 : before ?? entries.length, (
        token: change.token,
        planned: plannedFor(change.exercise),
      ));
      continue;
    }
    final index = at(change.plannedId!);
    if (index < 0 || change.kind == PlanChangeKind.removed) continue;
    final planned = entries[index].planned;
    entries[index] = (
      token: change.plannedId!,
      planned: change.kind == PlanChangeKind.sets
          ? _withSets(planned, change)
          : _switchedTo(planned, change, plannedFor(change.exercise)),
    );
  }
  // Last, as they can be the neighbours of added ones.
  final gone = {
    for (final change in chosen)
      if (change.kind == PlanChangeKind.removed) change.plannedId,
  };
  return WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    folderId: plan.folderId,
    lastDone: plan.lastDone,
    exercises: List.unmodifiable([
      for (final entry in entries)
        if (!gone.contains(entry.token)) entry.planned,
    ]),
  );
}

PlannedExercise _withSets(PlannedExercise planned, PlanChange change) =>
    planned.copyWith(sets: _extended(planned.sets, change));

/// [sets] with what [change] adds. New normal sets are like the last planned
/// normal one. Further warm-ups follow the planned ones at the front, further
/// wind-downs come at the end.
List<SetEntry> _extended(List<SetEntry> sets, PlanChange change) {
  if (sets.isEmpty) return sets;
  var all = sets;
  for (var i = measuredSets(all).length; i < (change.sets ?? 0); i++) {
    all = withNewSet(all, fallback: sets.last);
  }
  final front = all.lastIndexWhere((set) => set.kind == SetKind.warmUp) + 1;
  return List.unmodifiable([
    ...all.take(front),
    ...change.warmUps,
    ...all.skip(front),
    ...change.windDowns,
  ]);
}

/// Like a switch during a workout: between exercises of one kind the sets, reps,
/// rest and the way of the weight stay and the weight is that of last time.
PlannedExercise _switchedTo(
  PlannedExercise old,
  PlanChange change,
  PlannedExercise fresh,
) {
  final kg = measuredSets(fresh.sets).firstOrNull?.kg ?? 0;
  // Not the usual sets: a switch is not an added exercise.
  var sets = plainSets(
    change.exercise,
    kg: kg,
    level: change.exercise.logsLevel ? 5 : 0,
  );
  if (old.exercise.kind == change.exercise.kind) {
    sets = change.exercise.kind == ExerciseKind.cardio
        ? old.sets
        : [
            for (final set in old.sets)
              // A warm-up or wind-down starts with its own of last time.
              set.copyWith(kg: set.kind.isMeasured ? kg : 0),
          ];
    sets = _extended(sets, change);
  }
  return PlannedExercise(
    id: fresh.id,
    exercise: change.exercise,
    restSeconds: old.restSeconds,
    sets: List.unmodifiable(sets),
    way: old.way,
    topReps: old.topReps,
  );
}
