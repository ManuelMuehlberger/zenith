import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'plan_controller.dart';
import 'set_list.dart';

const _mostSets = 10;
const _mostReps = 50;
const _restStep = 15;
const _longestRest = 600;
const _mostMinutes = 240;
const _mostLevel = 10;

/// For an exercise that came without any set.
const _firstSet = SetEntry.strength(reps: 10, kg: 0);

/// The sets and rest of one exercise, for cardio its time and level. Changes
/// show on the page at once. Without [restTimer] there is no rest to set.
/// [onSwap] and [onRemove] are called after the sheet is closed.
void showExerciseSheet(
  BuildContext context,
  PlanController controller, {
  required String plannedId,
  required WeightUnit unit,
  required bool restTimer,
  Dumbbells? dumbbells,
  required VoidCallback onSwap,
  required VoidCallback onRemove,
}) {
  final planned = controller.exercise(plannedId);
  if (planned == null) return;
  unawaited(
    showZSheet<void>(
      context,
      title: planned.exercise.name,
      builder: (sheet) => _Content(
        controller,
        plannedId: plannedId,
        unit: unit,
        restTimer: restTimer,
        dumbbells: dumbbells,
        onSwap: () {
          Navigator.of(sheet).pop();
          onSwap();
        },
        onRemove: () {
          Navigator.of(sheet).pop();
          onRemove();
        },
      ),
    ),
  );
}

/// From 130% text on, a value stands below its name (TY7).
bool _large(BuildContext context) => hasLargeText(context);

/// Whether [sets] can be shown as "Same sets": all normal and alike.
bool _same(List<SetEntry> sets) => sets.every(
  (s) =>
      s.kind == SetKind.normal &&
      s.reps == sets.first.reps &&
      s.kg == sets.first.kg,
);

class _Content extends StatefulWidget {
  const _Content(
    this.controller, {
    required this.plannedId,
    required this.unit,
    required this.restTimer,
    required this.dumbbells,
    required this.onSwap,
    required this.onRemove,
  });
  final PlanController controller;
  final String plannedId;
  final WeightUnit unit;
  final bool restTimer;
  final Dumbbells? dumbbells;
  final VoidCallback onSwap;
  final VoidCallback onRemove;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  /// Null until a mode is chosen: then it follows from the sets.
  bool? _each;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final planned = widget.controller.exercise(widget.plannedId);
      if (planned == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (planned.exercise.kind == ExerciseKind.cardio)
            ..._cardio(planned)
          else
            ..._strength(planned),
          const SizedBox(height: 10),
          _actions(context),
        ],
      );
    },
  );

  void _setSets(List<SetEntry> sets) =>
      widget.controller.setSets(widget.plannedId, sets);

  /// One time and level for the whole exercise. A plan with several cardio
  /// sets, from an older version, shows their sum and becomes one on a change.
  List<Widget> _cardio(PlannedExercise planned) {
    final seconds = planned.sets.fold(0, (sum, set) => sum + set.seconds);
    final minutes = (seconds / 60).round();
    final logsLevel = planned.exercise.logsLevel;
    final level = logsLevel ? planned.sets.firstOrNull?.level ?? 0 : 0;
    void change({required int seconds, required int level}) =>
        _setSets([SetEntry.cardio(seconds: seconds, level: level)]);
    return [
      _Line(
        'Time',
        ZStepper(
          value: hoursText(minutes),
          lessLabel: 'Less time',
          moreLabel: 'More time',
          onLess: minutes <= 1
              ? null
              : () => change(seconds: (minutes - 1) * 60, level: level),
          onMore: minutes >= _mostMinutes
              ? null
              : () => change(seconds: (minutes + 1) * 60, level: level),
        ),
      ),
      if (logsLevel)
        _Line(
          'Level',
          ZStepper(
            value: level == 0 ? '–' : '$level',
            lessLabel: 'Lower level',
            moreLabel: 'Higher level',
            onLess: level <= 1
                ? null
                : () => change(seconds: seconds, level: level - 1),
            onMore: level >= _mostLevel
                ? null
                : () => change(seconds: seconds, level: level + 1),
          ),
        ),
    ];
  }

  List<Widget> _strength(PlannedExercise planned) {
    final each = _each ??= !_same(planned.sets);
    final rest = planned.restSeconds;
    void setRest(int seconds) => widget.controller.setRest(
      widget.plannedId,
      seconds.clamp(0, _longestRest),
    );
    return [
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 14),
        child: ZSegments<bool>(
          hug: true,
          choices: const [
            ZChoice(false, 'Same sets'),
            ZChoice(true, 'Each set'),
          ],
          selected: each,
          onChanged: (value) => _choose(planned, each: value),
        ),
      ),
      if (each) _eachSet(planned) else ..._sameSets(planned),
      if (widget.restTimer)
        _Line(
          'Rest',
          ZStepper(
            value: clockText(Duration(seconds: rest)),
            lessLabel: 'Less rest',
            moreLabel: 'More rest',
            onLess: rest <= 0 ? null : () => setRest(rest - _restStep),
            onMore: rest >= _longestRest
                ? null
                : () => setRest(rest + _restStep),
          ),
        ),
    ];
  }

  void _choose(PlannedExercise planned, {required bool each}) {
    setState(() => _each = each);
    // Every normal set takes over the first one. The others stay.
    final first = measuredSets(planned.sets).firstOrNull;
    if (each || first == null) return;
    _setSets([
      for (final set in planned.sets) set.kind.isMeasured ? first : set,
    ]);
  }

  /// The normal sets only, of which "Same sets" speaks.
  List<Widget> _sameSets(PlannedExercise planned) {
    final sets = planned.sets;
    final normal = measuredSets(sets).length;
    final first = sets.indexWhere((set) => set.kind.isMeasured);
    return [
      _count(
        planned,
        normal,
        onLess: normal <= 1
            ? null
            : () => _setSets(
                [...sets]
                  ..removeAt(sets.lastIndexWhere((set) => set.kind.isMeasured)),
              ),
      ),
      if (first >= 0) ...[
        _Line('Reps', _reps(planned, first, all: true)),
        _Line('Weight', _weight(planned, first, all: true)),
      ],
    ];
  }

  /// "Sets" with its stepper. More is a normal set like the last normal one.
  Widget _count(
    PlannedExercise planned,
    int value, {
    required VoidCallback? onLess,
  }) => _Line(
    'Sets',
    ZStepper(
      value: '$value',
      lessLabel: 'Fewer sets',
      moreLabel: 'More sets',
      onLess: onLess,
      onMore: _addSet(planned),
    ),
  );

  /// Null when there are as many normal sets as there can be.
  VoidCallback? _addSet(PlannedExercise planned) =>
      measuredSets(planned.sets).length >= _mostSets
      ? null
      : () => _setSets(withNewSet(planned.sets, fallback: _firstSet));

  Widget _eachSet(PlannedExercise planned) {
    final sets = planned.sets;
    final kinds = [for (final set in sets) set.kind];
    return SetList(
      [
        for (var i = 0; i < sets.length; i++)
          (
            mark: ZSetKindButton(
              kind: kinds[i],
              number: measuredSets(sets.take(i)).length + 1,
              name: setName(kinds, i),
              onChanged: (kind) =>
                  _change(planned, i, sets[i].copyWith(kind: kind), all: false),
              onRemove: sets.length <= 1
                  ? null
                  : () => _setSets([...sets]..removeAt(i)),
            ),
            reps: _reps(planned, i),
            weight: _weight(planned, i),
          ),
      ],
      large: _large(context),
      onAdd: _addSet(planned),
    );
  }

  /// Puts [next] in place of the set at [index], or of [all] normal ones.
  void _change(
    PlannedExercise planned,
    int index,
    SetEntry next, {
    required bool all,
  }) => _setSets([
    for (final (i, set) in planned.sets.indexed)
      (all ? set.kind.isMeasured : i == index) ? next : set,
  ]);

  /// `set 2` or `warm-up`, for a screen reader.
  String _spoken(PlannedExercise planned, int index) =>
      setName([for (final set in planned.sets) set.kind], index).toLowerCase();

  ZStepper _reps(PlannedExercise planned, int index, {bool all = false}) {
    final set = planned.sets[index];
    void change(int reps) =>
        _change(planned, index, set.copyWith(reps: reps), all: all);
    final name = _spoken(planned, index);
    return ZStepper(
      value: '${set.reps}',
      compact: !all,
      valueWidth: all ? null : 44,
      lessLabel: all ? 'Fewer reps' : 'Fewer reps, $name',
      moreLabel: all ? 'More reps' : 'More reps, $name',
      onLess: set.reps <= 1 ? null : () => change(set.reps - 1),
      onMore: set.reps >= _mostReps ? null : () => change(set.reps + 1),
    );
  }

  ZStepper _weight(PlannedExercise planned, int index, {bool all = false}) {
    final set = planned.sets[index];
    final unit = widget.unit;
    final shown = shownWeight(set.kg, unit);
    final grid = weightGrid(
      planned.exercise.equipment,
      unit,
      dumbbells: widget.dumbbells,
    );
    void change(double next) => _change(
      planned,
      index,
      set.copyWith(kg: next.clamp(0, heaviestShown) / weightIn(1, unit)),
      all: all,
    );
    final name = _spoken(planned, index);
    return ZStepper(
      value: weightText(set.kg, unit),
      compact: !all,
      valueWidth: all ? null : 68,
      lessLabel: all ? 'Less weight' : 'Less weight, $name',
      moreLabel: all ? 'More weight' : 'More weight, $name',
      onLess: shown <= 0 ? null : () => change(grid.next(shown, -1)),
      onMore: shown >= heaviestShown ? null : () => change(grid.next(shown, 1)),
    );
  }

  Widget _actions(BuildContext context) {
    final swap = ZButton(
      'Swap',
      kind: ZButtonKind.second,
      icon: ZIcon.swap,
      onPressed: widget.onSwap,
    );
    final remove = ZButton(
      'Remove',
      kind: ZButtonKind.second,
      icon: ZIcon.delete,
      onPressed: widget.onRemove,
    );
    return _large(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [swap, remove],
          )
        : Row(
            spacing: 8,
            children: [
              Expanded(child: swap),
              Expanded(child: remove),
            ],
          );
  }
}

/// A name and its stepper, under a line.
class _Line extends StatelessWidget {
  const _Line(this.label, this.stepper);
  final String label;
  final Widget stepper;

  @override
  Widget build(BuildContext context) {
    final name = Text(label, style: ZText.name);
    return Container(
      constraints: const BoxConstraints(minHeight: 61),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: _large(context)
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  name,
                  Align(alignment: Alignment.centerRight, child: stepper),
                ],
              ),
            )
          : Row(
              children: [
                Expanded(child: name),
                stepper,
              ],
            ),
    );
  }
}
