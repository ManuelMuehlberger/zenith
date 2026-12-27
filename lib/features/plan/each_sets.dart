import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/set_start.dart';
import '../../domain/wording.dart';
import '../../ui/surfaces.dart';
import 'plan_controller.dart';
import 'set_list.dart';
import 'set_picker.dart';
import 'set_values.dart';

/// "Each set" of the exercise sheet: the list of [planned], and what its open
/// set changes.
// policy: allow-public-api part of the exercise sheet
class EachSets extends StatelessWidget {
  const EachSets({
    required this.controller,
    required this.planned,
    required this.starts,
    required this.unit,
    required this.open,
    required this.onAdd,
    required this.onAway,
    required this.onRange,
    this.dumbbells,
    super.key,
  });
  final PlanController controller;
  final PlannedExercise planned;
  final List<SetStart> starts;
  final WeightUnit unit;
  final Dumbbells? dumbbells;

  /// The index of the open set. It outlasts the sheet, which leaves for a
  /// picker and comes back.
  final ValueNotifier<int?> open;

  /// Null when there are as many normal sets as there can be.
  final VoidCallback? onAdd;

  /// Opens something in place of the sheet, which then comes back.
  final void Function(Future<void> Function(BuildContext page)) onAway;

  /// Opens the range of an exercise that climbs.
  final VoidCallback onRange;

  List<SetKind> get _kinds => [for (final set in planned.sets) set.kind];

  @override
  Widget build(BuildContext context) => SetList(
    [for (var i = 0; i < planned.sets.length; i++) _row(context, i)],
    open: open.value,
    onToggle: (i) => open.value = open.value == i ? null : i,
    onAdd: onAdd == null ? null : _add,
  );

  void _add() {
    // Open before the list is built with it.
    open.value = placeOfNewSet(_kinds);
    onAdd!();
  }

  SetRow _row(BuildContext context, int index) {
    final kinds = _kinds;
    return (
      kind: kinds[index],
      number: measuredSets(planned.sets.take(index)).length + 1,
      name: setName(kinds, index),
      amount: _amount(index),
      fields: _fields(index),
      onKind: (kind) => _setKind(index, kind),
      onRemove: planned.sets.length <= 1 ? null : () => _remove(context, index),
    );
  }

  /// The upper number of reps of the set at [index], where it climbs.
  int? _top(int index) =>
      planned.sets[index].kind.isMeasured ? planned.range : null;

  /// What the next workout starts with, and the reps as they are planned.
  String _amount(int index) {
    final reps = planned.sets[index].reps;
    final kg = starts[index].start.kg;
    final top = _top(index);
    final text = repsText(reps, top);
    if (kg == 0) {
      return top == null ? countText(reps, 'rep') : '$text reps';
    }
    final equipment = planned.exercise.equipment;
    return '${weightText(kg, unit, equipment: equipment)} × $text';
  }

  Widget _fields(int index) {
    final set = planned.sets[index];
    final top = _top(index);
    final PickedSet pick = (
      controller: controller,
      plannedId: planned.id,
      index: index,
      unit: unit,
    );
    final start = starts[index];
    return SetValues(
      key: ValueKey(index),
      kg: start.start.kg,
      reps: set.reps,
      top: top,
      equipment: planned.exercise.equipment,
      unit: unit,
      dumbbells: dumbbells,
      onKg: start.isPlanned
          ? (kg) => _change(index, set.copyWith(kg: kg))
          : null,
      onCount: top == null
          ? (reps) => _change(index, set.copyWith(reps: reps))
          : null,
      onWeight: () =>
          onAway((page) => showWeightPicker(page, pick, start: start.start.kg)),
      onReps: top == null
          ? () => onAway((page) => showRepsPicker(page, pick))
          : onRange,
    );
  }

  void _change(int index, SetEntry next) => controller.setSets(planned.id, [
    for (final (i, set) in planned.sets.indexed) i == index ? next : set,
  ]);

  /// A set that becomes a normal one of an exercise that climbs takes the
  /// lower number of its range.
  void _setKind(int index, SetKind kind) {
    final normal = measuredSets(planned.sets).firstOrNull;
    final takes = planned.range != null && kind.isMeasured && normal != null;
    _change(
      index,
      planned.sets[index].copyWith(
        kind: kind,
        reps: takes ? normal.reps : null,
      ),
    );
  }

  /// Removes the set at [index], which "Undo" puts back.
  void _remove(BuildContext context, int index) {
    final removed = planned.sets[index];
    final name = setName(_kinds, index);
    // The sheet may be another one by the time of "Undo".
    final controller = this.controller;
    final open = this.open;
    final plannedId = planned.id;
    open.value = null;
    controller.setSets(plannedId, [...planned.sets]..removeAt(index));
    showZNote(
      context,
      '$name removed',
      onUndo: () {
        final sets = controller.exercise(plannedId)?.sets;
        if (sets == null) return;
        final at = min(index, sets.length);
        // The open set stays the same one.
        final shown = open.value;
        if (shown != null && shown >= at) open.value = shown + 1;
        controller.setSets(plannedId, [...sets]..insert(at, removed));
      },
    );
  }
}
