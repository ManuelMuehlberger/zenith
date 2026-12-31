import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/plan.dart';
import '../../domain/plan_saving.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'past_workout_controller.dart';
import 'set_stepper.dart';

/// The longest cardio set, as in the running workout.
const _mostSeconds = 240 * 60;
const _buttonHeight = 52.0;

/// The logged sets of one exercise. Changes apply at once, and after the sheet
/// is closed they can be undone.
void showSetsSheet(
  BuildContext context,
  PastWorkoutController controller, {
  required String pastExerciseId,
  required WeightUnit unit,
  Dumbbells? dumbbells,
  int highestLevel = usualHighestLevel,
}) {
  final done = _find(controller, pastExerciseId);
  if (done == null) return;
  unawaited(
    showZSheet<void>(
      context,
      title: done.exercise.name,
      builder: (_) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final current = _find(controller, pastExerciseId);
          return current == null
              ? const SizedBox.shrink()
              : _Sets(
                  current,
                  unit: unit,
                  dumbbells: dumbbells,
                  highestLevel: highestLevel,
                  onChanged: (sets) => controller.setSets(pastExerciseId, sets),
                );
        },
      ),
      bottom: (sheet) =>
          ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
    ).whenComplete(() {
      final now = _find(controller, pastExerciseId);
      if (!context.mounted || now == null || sameSets(now.sets, done.sets)) {
        return;
      }
      showZNote(
        context,
        '${done.exercise.name} changed',
        onUndo: () => controller.setSets(pastExerciseId, done.sets),
      );
    }),
  );
}

PastExercise? _find(PastWorkoutController controller, String id) {
  for (final done in controller.workout?.exercises ?? const <PastExercise>[]) {
    if (done.id == id) return done;
  }
  return null;
}

class _Sets extends StatelessWidget {
  const _Sets(
    this.done, {
    required this.unit,
    required this.dumbbells,
    required this.highestLevel,
    required this.onChanged,
  });
  final PastExercise done;
  final WeightUnit unit;
  final Dumbbells? dumbbells;

  /// The highest level of the cardio machines of the gym.
  final int highestLevel;
  final ValueChanged<List<SetEntry>> onChanged;

  List<SetEntry> get _sets => done.sets;

  /// A stepper changes values, which leaves the kind.
  void _set(int index, SetEntry next) => onChanged([
    for (final (i, set) in _sets.indexed)
      i == index ? next.copyWith(kind: set.kind) : set,
  ]);

  void _setKind(int index, SetKind kind) => onChanged([
    for (final (i, set) in _sets.indexed)
      i == index ? set.copyWith(kind: kind) : set,
  ]);

  List<SetKind> get _kinds => [for (final set in _sets) set.kind];

  /// `Set 2` or `Warm-up`.
  String _name(int index) => setName(_kinds, index);

  SetStepper _reps(int index) {
    final set = _sets[index];
    void change(int reps) =>
        _set(index, SetEntry.strength(reps: reps, kg: set.kg));
    return SetStepper(
      value: '${set.reps}',
      said: '${_name(index)}, ${countText(set.reps, 'rep')}',
      lessLabel: 'Fewer',
      width: 36,
      onLess: set.reps <= 1 ? null : () => change(set.reps - 1),
      onMore: set.reps >= mostReps ? null : () => change(set.reps + 1),
    );
  }

  SetStepper _weight(int index) {
    final set = _sets[index];
    final shown = shownWeight(set.kg, unit);
    final grid = weightGrid(
      done.exercise.equipment,
      unit,
      dumbbells: dumbbells,
    );
    void change(double next) => _set(
      index,
      SetEntry.strength(
        reps: set.reps,
        kg: next.clamp(0, heaviestShown) / weightIn(1, unit),
      ),
    );
    final text = weightText(set.kg, unit, equipment: done.exercise.equipment);
    return SetStepper(
      value: text,
      said: '${_name(index)}, $text',
      width: 74,
      onLess: shown <= 0 ? null : () => change(grid.next(shown, -1)),
      onMore: shown >= heaviestShown ? null : () => change(grid.next(shown, 1)),
    );
  }

  SetStepper _time(int index) {
    final set = _sets[index];
    final time = clockText(Duration(seconds: set.seconds));
    final level = done.exercise.logsLevel ? set.level : 0;
    void change(int seconds) =>
        _set(index, SetEntry.cardio(seconds: seconds, level: level));
    return SetStepper(
      value: time,
      said: '${_name(index)}, $time',
      width: 62,
      onLess: set.seconds <= 60 ? null : () => change(set.seconds - 60),
      onMore: set.seconds >= _mostSeconds
          ? null
          : () => change(set.seconds + 60),
    );
  }

  SetStepper _level(int index) {
    final set = _sets[index];
    final value = set.level == 0 ? '–' : 'level ${set.level}';
    void change(int level) =>
        _set(index, SetEntry.cardio(seconds: set.seconds, level: level));
    return SetStepper(
      value: value,
      said: '${_name(index)}, $value',
      width: 62,
      onLess: set.level <= 1 ? null : () => change(set.level - 1),
      onMore: set.level >= highestLevel ? null : () => change(set.level + 1),
    );
  }

  Widget _line(BuildContext context, int index) {
    final cardio = done.exercise.kind == ExerciseKind.cardio;
    return Container(
      constraints: const BoxConstraints(minHeight: 59),
      padding: const EdgeInsets.only(top: 7, bottom: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cardio)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 39),
                  child: ExcludeSemantics(
                    child: Text(
                      '${index + 1}',
                      style: ZText.name.copyWith(color: context.z.inkSoft),
                    ),
                  ),
                )
              else
                ZSetKindButton(
                  kind: _sets[index].kind,
                  number: measuredSets(_sets.take(index)).length + 1,
                  name: _name(index),
                  onChanged: (kind) => _setKind(index, kind),
                ),
              cardio ? _time(index) : _reps(index),
            ],
          ),
          if (!cardio)
            _weight(index)
          else if (done.exercise.logsLevel)
            _level(index),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var index = 0; index < _sets.length; index++) _line(context, index),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Expanded(
              child: _SetButton(
                'Add set',
                onTap: () => onChanged(withNewSet(_sets, fallback: _sets.last)),
              ),
            ),
            Expanded(
              child: _SetButton(
                'Remove last set',
                // An exercise keeps one set.
                onTap: _sets.length <= 1
                    ? null
                    : () => onChanged(_sets.sublist(0, _sets.length - 1)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ],
  );
}

/// The quiet half-width buttons below the sets, lower than a `ZButton`.
class _SetButton extends StatelessWidget {
  const _SetButton(this.label, {required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    onTap: onTap,
    corner: _buttonHeight / 2,
    child: Container(
      constraints: const BoxConstraints(minHeight: _buttonHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: onTap == null ? context.z.line : context.z.fill,
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: ZText.name.copyWith(
          color: onTap == null ? context.z.inkSoft : context.z.ink,
        ),
      ),
    ),
  );
}
