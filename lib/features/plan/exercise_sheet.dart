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

const _mostSets = 10;
const _mostReps = 50;
const _restStep = 15;
const _longestRest = 600;
const _mostMinutes = 240;
const _mostLevel = 10;

/// How high the list of single sets gets before it scrolls on its own.
const _setListHeight = 252.0;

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

bool _same(List<SetEntry> sets) =>
    sets.every((s) => s.reps == sets.first.reps && s.kg == sets.first.kg);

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
    final sets = planned.sets;
    final each = _each ??= !_same(sets);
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
          onChanged: (value) {
            setState(() => _each = value);
            // Every set takes over the first one.
            if (!value && sets.isNotEmpty) {
              _setSets(List.filled(sets.length, sets.first));
            }
          },
        ),
      ),
      _Line(
        'Sets',
        ZStepper(
          value: '${sets.length}',
          lessLabel: 'Fewer sets',
          moreLabel: 'More sets',
          onLess: sets.length <= 1
              ? null
              : () => _setSets(sets.sublist(0, sets.length - 1)),
          onMore: sets.length >= _mostSets
              ? null
              : () => _setSets([...sets, sets.lastOrNull ?? _firstSet]),
        ),
      ),
      if (sets.isEmpty)
        const SizedBox.shrink()
      else if (!each) ...[
        _Line('Reps', _reps(planned, 0, all: true)),
        _Line('Weight', _weight(planned, 0, all: true)),
      ] else
        _SetList([
          for (var i = 0; i < sets.length; i++)
            (reps: _reps(planned, i), weight: _weight(planned, i)),
        ]),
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

  /// Puts [next] in place of the set at [index], or of [all] of them.
  void _change(
    PlannedExercise planned,
    int index,
    SetEntry next, {
    required bool all,
  }) => _setSets([
    for (final (i, set) in planned.sets.indexed) all || i == index ? next : set,
  ]);

  ZStepper _reps(PlannedExercise planned, int index, {bool all = false}) {
    final set = planned.sets[index];
    void change(int reps) => _change(
      planned,
      index,
      SetEntry.strength(reps: reps, kg: set.kg),
      all: all,
    );
    return ZStepper(
      value: '${set.reps}',
      compact: !all,
      valueWidth: all ? null : 44,
      lessLabel: all ? 'Fewer reps' : 'Fewer reps, set ${index + 1}',
      moreLabel: all ? 'More reps' : 'More reps, set ${index + 1}',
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
      SetEntry.strength(
        reps: set.reps,
        kg: next.clamp(0, heaviestShown) / weightIn(1, unit),
      ),
      all: all,
    );
    return ZStepper(
      value: weightText(set.kg, unit),
      compact: !all,
      valueWidth: all ? null : 68,
      lessLabel: all ? 'Less weight' : 'Less weight, set ${index + 1}',
      moreLabel: all ? 'More weight' : 'More weight, set ${index + 1}',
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

/// One row for each set: its number, repetitions and weight.
class _SetList extends StatelessWidget {
  const _SetList(this.sets);
  final List<({Widget reps, Widget weight})> sets;

  @override
  Widget build(BuildContext context) {
    final large = _large(context);
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, set) in sets.indexed) _row(context, i + 1, set, large),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      // With large text the sheet alone scrolls.
      child: large
          ? rows
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: _setListHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: rows,
              ),
            ),
    );
  }

  Widget _row(
    BuildContext context,
    int number,
    ({Widget reps, Widget weight}) set,
    bool large,
  ) {
    final label = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 24),
      child: Text(
        '$number',
        style: ZText.name.copyWith(color: context.z.inkSoft),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: large
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Align(alignment: Alignment.centerLeft, child: label),
                  set.reps,
                  set.weight,
                ],
              ),
            )
          : SizedBox(
              height: 46,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [label, set.reps, set.weight],
              ),
            ),
    );
  }
}
