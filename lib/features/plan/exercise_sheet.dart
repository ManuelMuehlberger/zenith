import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/set_start.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'each_sets.dart';
import 'plan_controller.dart';
import 'weight_part.dart';

const _mostSets = 10;
const _mostReps = 50;
const _restStep = 15;
const _longestRest = 600;
const _mostMinutes = 240;
const _mostLevel = 10;

/// For an exercise that came without any set.
const _firstSet = SetEntry.strength(reps: 10, kg: 0);

/// The sets, weight and rest of one exercise, for cardio its time and level.
/// [last] holds the logged sets of last time. Changes
/// show on the page at once. Without [restTimer] there is no rest to set.
/// [onSwap] and [onRemove] are called after the sheet is closed. The sheet
/// comes back when what was opened from it is closed, also when [onSwap]
/// answers that nothing was swapped.
void showExerciseSheet(
  BuildContext context,
  PlanController controller, {
  required String plannedId,
  required WeightUnit unit,
  required bool restTimer,
  Dumbbells? dumbbells,
  List<SetEntry> last = const [],
  required Future<bool> Function() onSwap,
  required VoidCallback onRemove,
  bool? each,
  ValueNotifier<int?>? open,
}) {
  final openSet = open ?? ValueNotifier<int?>(null);
  final planned = controller.exercise(plannedId);
  if (planned == null) return;
  final exercise = planned.exercise;
  // The mode chosen in the sheet, for when it comes back.
  var chosen = each;
  void leave(BuildContext sheet, _Away away) {
    // A second tap of the same moment would close the page too.
    if (!(ModalRoute.of(sheet)?.isCurrent ?? false)) return;
    Navigator.of(sheet).pop();
    unawaited(
      away(context).then((back) {
        if (!back || !context.mounted) return;
        showExerciseSheet(
          context,
          controller,
          plannedId: plannedId,
          unit: unit,
          restTimer: restTimer,
          // Which can have changed in a picker.
          dumbbells:
              AppScope.of(context).profile.profile?.dumbbells ?? dumbbells,
          last: last,
          onSwap: onSwap,
          onRemove: onRemove,
          each: chosen,
          open: openSet,
        );
      }),
    );
  }

  unawaited(
    showZSheet<void>(
      context,
      title: exercise.name,
      subtitle: equipmentName(exercise.equipment),
      titleEnd: (sheet) => ZInfoButton(
        label: 'About ${exercise.name}',
        onPressed: () => leave(sheet, (page) async {
          await Routes.exerciseInfo(page, exercise.id);
          return true;
        }),
      ),
      builder: (sheet) => _Content(
        controller,
        plannedId: plannedId,
        unit: unit,
        restTimer: restTimer,
        dumbbells: dumbbells,
        last: last,
        each: each,
        openSet: openSet,
        onEach: (value) => chosen = value,
        onAway: (away) => leave(sheet, away),
        onSwap: () async => !await onSwap(),
        onRemove: () {
          Navigator.of(sheet).pop();
          onRemove();
        },
      ),
    ),
  );
}

/// Opens something in place of the sheet, on the page. True brings the sheet
/// back once it is closed.
typedef _Away = Future<bool> Function(BuildContext page);

/// The sets with [reps] for every normal one.
List<SetEntry> _withReps(List<SetEntry> sets, int reps) => [
  for (final set in sets) set.kind.isMeasured ? set.copyWith(reps: reps) : set,
];

void _setRange(PlanController controller, String plannedId, int from, int to) {
  final planned = controller.exercise(plannedId);
  if (planned == null) return;
  controller.setWay(
    plannedId,
    WeightWay.climbs,
    topReps: to,
    sets: _withReps(planned.sets, from),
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
    required this.last,
    required this.each,
    required this.openSet,
    required this.onEach,
    required this.onAway,
    required this.onSwap,
    required this.onRemove,
  });
  final PlanController controller;
  final String plannedId;
  final WeightUnit unit;
  final bool restTimer;
  final Dumbbells? dumbbells;
  final List<SetEntry> last;
  final bool? each;

  /// The index of the set of "Each set" that is open.
  final ValueNotifier<int?> openSet;

  /// "Same sets" or "Each set" was chosen.
  final ValueChanged<bool> onEach;

  /// Leaves the sheet for another one or for a page.
  final void Function(_Away open) onAway;

  /// Swaps the exercise. True if the sheet shall come back.
  final Future<bool> Function() onSwap;
  final VoidCallback onRemove;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  /// Null until a mode is chosen: then it follows from the sets.
  late bool? _each = widget.each;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.controller, widget.openSet]),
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
    final starts = setStarts(
      planned.sets,
      way: planned.way,
      topReps: planned.range,
      last: widget.last,
      equipment: planned.exercise.equipment,
      unit: widget.unit,
      dumbbells: widget.dumbbells,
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
      if (each) ...[
        if (planned.range != null) _Line('Reps', _range(planned)),
        EachSets(
          controller: widget.controller,
          planned: planned,
          starts: starts,
          unit: widget.unit,
          dumbbells: widget.dumbbells,
          open: widget.openSet,
          onAdd: _addSet(planned),
          onAway: (show) => widget.onAway((page) async {
            await show(page);
            return true;
          }),
          onRange: () {
            final (:from, :to) = _rangeOf(planned);
            _openRange(from, to);
          },
        ),
      ] else
        ..._sameSets(planned),
      _weightPart(planned, starts, each: each),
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

  Widget _weightPart(
    PlannedExercise planned,
    List<SetStart> starts, {
    required bool each,
  }) {
    final equipment = planned.exercise.equipment;
    final unit = widget.unit;
    final lifted = measuredSets(widget.last);
    final normal = [
      for (final (i, set) in planned.sets.indexed)
        if (set.kind.isMeasured) i,
    ];
    final never = lifted.isEmpty;
    final kgs = [for (final i in normal) starts[i].start.kg];
    final top = kgs.fold(0.0, max);
    // Nothing added to the body cannot climb or stay: it is one rep more.
    final bare =
        equipment == Equipment.bodyweight &&
        planned.way == WeightWay.last &&
        normal.every((i) => planned.sets[i].kg == 0) &&
        lifted.every((set) => set.kg == 0);
    final set = never || planned.way == WeightWay.fixed || bare;
    final next = weightText(top, unit, equipment: equipment);
    return WeightPart(
      way: planned.way,
      onWay: bare ? null : (way) => _setWay(planned, way, starts),
      onInfo: () => _openWays(planned, top),
      caption: never
          ? 'The weight to start with'
          : bare
          ? null
          : _caption(planned, top),
      next: set ? null : (kgs.any((kg) => kg != top) ? 'up to $next' : next),
      stepper: set && !each && normal.isNotEmpty
          ? _weight(planned, normal.first)
          : null,
    );
  }

  /// How much [planned] climbs from [kg], such as `2.5 kg`.
  String _step(PlannedExercise planned, double kg) {
    final grid = weightGrid(
      planned.exercise.equipment,
      widget.unit,
      dumbbells: widget.dumbbells,
    );
    final step = grid.stepAt(shownWeight(kg, widget.unit));
    return '${numberText(step)} ${widget.unit.name}';
  }

  /// Explains the ways with the numbers of [planned], whose weight is [kg].
  void _openWays(PlannedExercise planned, double kg) {
    final (:from, :to) = _rangeOf(planned);
    final step = _step(planned, kg);
    widget.onAway((page) async {
      await showWaysSheet(
        page,
        from: from,
        // The range it would get, where it has none yet.
        to: planned.range == null ? min(_mostReps, from + climbRange) : to,
        step: step,
      );
      return true;
    });
  }

  String _caption(PlannedExercise planned, double kg) {
    switch (planned.way) {
      case WeightWay.last:
        return 'What you lifted last';
      case WeightWay.fixed:
        return 'The same in every workout';
      case WeightWay.climbs:
        return '${_step(planned, kg)} more once every set has '
            '${planned.range} reps';
    }
  }

  void _setWay(PlannedExercise planned, WeightWay way, List<SetStart> starts) {
    if (way == planned.way) return;
    var sets = planned.sets;
    int? topReps;
    if (way == WeightWay.climbs) {
      final reps = (measuredSets(sets).firstOrNull ?? sets.first).reps;
      topReps = min(_mostReps, reps + climbRange);
      sets = _withReps(sets, reps);
    }
    // A fixed weight starts where the next workout would.
    if (way == WeightWay.fixed) {
      sets = [
        for (final (i, set) in sets.indexed)
          set.kind.isMeasured && starts[i].start.kg > 0
              ? set.copyWith(kg: starts[i].start.kg)
              : set,
      ];
    }
    widget.controller.setWay(
      widget.plannedId,
      way,
      topReps: topReps,
      sets: sets,
    );
  }

  /// The planned reps and the upper number of an exercise that climbs.
  ({int from, int to}) _rangeOf(PlannedExercise planned) {
    final from =
        (measuredSets(planned.sets).firstOrNull ?? planned.sets.first).reps;
    return (from: from, to: max(from, planned.range ?? from));
  }

  /// Minus and plus move both numbers.
  Widget _range(PlannedExercise planned) {
    final (:from, :to) = _rangeOf(planned);
    void move(int by) =>
        _setRange(widget.controller, widget.plannedId, from + by, to + by);
    final text = repsText(from, to);
    return ZStepper(
      value: text,
      lessLabel: 'Fewer reps',
      moreLabel: 'More reps',
      valueLabel: '$text reps, change the range',
      onValue: () => _openRange(from, to),
      onLess: from <= 1 ? null : () => move(-1),
      onMore: to >= _mostReps ? null : () => move(1),
    );
  }

  void _openRange(int from, int to) {
    // The sheet and this state are gone when it opens.
    final controller = widget.controller;
    final plannedId = widget.plannedId;
    widget.onAway((page) async {
      await showRangeSheet(
        page,
        from: from,
        to: to,
        most: _mostReps,
        onChanged: (from, to) => _setRange(controller, plannedId, from, to),
      );
      return true;
    });
  }

  void _choose(PlannedExercise planned, {required bool each}) {
    setState(() => _each = each);
    widget.onEach(each);
    widget.openSet.value = null;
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
      if (first >= 0)
        _Line(
          'Reps',
          planned.range == null ? _reps(planned, first) : _range(planned),
        ),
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

  /// Puts [next] in place of all normal sets.
  void _change(PlannedExercise planned, SetEntry next) => _setSets([
    for (final set in planned.sets) set.kind.isMeasured ? next : set,
  ]);

  ZStepper _reps(PlannedExercise planned, int index) {
    final set = planned.sets[index];
    void change(int reps) => _change(planned, set.copyWith(reps: reps));
    return ZStepper(
      value: '${set.reps}',
      lessLabel: 'Fewer reps',
      moreLabel: 'More reps',
      onLess: set.reps <= 1 ? null : () => change(set.reps - 1),
      onMore: set.reps >= _mostReps ? null : () => change(set.reps + 1),
    );
  }

  ZStepper _weight(PlannedExercise planned, int index) {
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
      set.copyWith(kg: next.clamp(0, heaviestShown) / weightIn(1, unit)),
    );
    return ZStepper(
      value: weightText(set.kg, unit),
      lessLabel: 'Less weight',
      moreLabel: 'More weight',
      onLess: shown <= 0 ? null : () => change(grid.next(shown, -1)),
      onMore: shown >= heaviestShown ? null : () => change(grid.next(shown, 1)),
    );
  }

  Widget _actions(BuildContext context) {
    final swap = ZButton(
      'Swap',
      kind: ZButtonKind.second,
      icon: ZIcon.swap,
      onPressed: () {
        final swap = widget.onSwap;
        widget.onAway((_) => swap());
      },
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
