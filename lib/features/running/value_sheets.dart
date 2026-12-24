import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'running_controller.dart';
import 'step_button.dart';

/// The minus and plus of a sheet about one number.
const _stepSize = 52.0;

/// The longest cardio set that can be typed in, in minutes.
const _mostMinutes = 240;

/// The repetitions offered as a grid. More go through the wheel.
const _gridReps = 15;
const _gridColumns = 5;

/// The weight of one set: steps, and for a barbell the loaded bar and the
/// plates, else a ruler. Changes apply at once.
void showWeightSheet(
  BuildContext context,
  RunningController controller,
  String exerciseId,
  String setId,
) => unawaited(
  showZSheet<void>(
    context,
    title: 'Weight',
    builder: (_) => ListenableBuilder(
      listenable: controller.drafts,
      builder: (context, _) =>
          _WeightContent(controller, exerciseId: exerciseId, setId: setId),
    ),
    bottom: (context) => ZButton(
      'Done',
      kind: ZButtonKind.training,
      onPressed: () => Navigator.of(context).pop(),
    ),
  ),
);

class _WeightContent extends StatefulWidget {
  const _WeightContent(
    this.controller, {
    required this.exerciseId,
    required this.setId,
  });
  final RunningController controller;
  final String exerciseId;
  final String setId;

  @override
  State<_WeightContent> createState() => _WeightContentState();
}

class _WeightContentState extends State<_WeightContent> {
  final _rolling = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _rolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final exerciseId = widget.exerciseId;
    final setId = widget.setId;
    final set = controller.setOf(exerciseId, setId);
    final exercise = controller.exercise(exerciseId)?.exercise;
    if (set == null || exercise == null) return const SizedBox.shrink();
    final unit = controller.unit;
    final entry = controller.entryOf(set);
    final shown = shownWeight(entry.kg, unit);
    final grid = weightGrid(exercise.equipment, unit);

    void change(double next) => controller.change(
      set,
      SetEntry.strength(
        reps: entry.reps,
        kg: next.clamp(0, heaviestShown) / weightIn(1, unit),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        _AmountRow(
          value: shown,
          rolling: _rolling,
          unit: unit.name,
          lessLabel: 'Lighter',
          moreLabel: 'Heavier',
          onLess: shown <= 0 ? null : () => change(grid.next(shown, -1)),
          onMore: shown >= heaviestShown
              ? null
              : () => change(grid.next(shown, 1)),
        ),
        const SizedBox(height: 14),
        if (exercise.equipment == Equipment.barbell)
          BarbellPicker(
            kg: entry.kg,
            unit: unit,
            onChanged: (kg) => change(shownWeight(kg, unit)),
          )
        else
          ZRuler(
            value: shown,
            grid: grid,
            min: 0,
            max: heaviestShown,
            format: numberText,
            label: 'Weight',
            onChanged: change,
            rolling: _rolling,
          ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// Minus, a large number with its unit, plus, across the sheet.
class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.value,
    required this.rolling,
    required this.unit,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
  });
  final double value;
  final ValueListenable<double?> rolling;
  final String unit;
  final String lessLabel;
  final String moreLabel;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      StepButton(
        icon: ZIcon.less,
        label: lessLabel,
        size: _stepSize,
        onStep: onLess,
      ),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 5,
            children: [
              RollingNumber(
                value: value,
                rolling: rolling,
                format: numberText,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
                style: ZText.number.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(unit, style: ZText.name.copyWith(color: context.z.inkSoft)),
            ],
          ),
        ),
      ),
      StepButton(
        icon: ZIcon.add,
        label: moreLabel,
        size: _stepSize,
        onStep: onMore,
      ),
    ],
  );
}

/// 1 to 15, a tap picks and closes.
void showRepsSheet(
  BuildContext context,
  RunningController controller,
  String exerciseId,
  String setId,
) => unawaited(
  showZSheet<void>(
    context,
    title: 'Reps',
    builder: (context) {
      final set = controller.setOf(exerciseId, setId);
      if (set == null) return const SizedBox.shrink();
      final entry = controller.entryOf(set);
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          spacing: 8,
          children: [
            for (var row = 0; row < _gridReps; row += _gridColumns)
              Row(
                spacing: 8,
                children: [
                  for (var reps = row + 1; reps <= row + _gridColumns; reps++)
                    Expanded(
                      child: _RepsCell(
                        reps: reps,
                        selected: reps == entry.reps,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          controller.change(
                            set,
                            SetEntry.strength(reps: reps, kg: entry.kg),
                          );
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
    },
  ),
);

class _RepsCell extends StatelessWidget {
  const _RepsCell({
    required this.reps,
    required this.selected,
    required this.onTap,
  });
  final int reps;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: countText(reps, 'rep'),
    selected: selected,
    corner: ZSize.iconCorner,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: ZSize.button),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? context.z.accent : context.z.page,
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.iconCorner)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('$reps', style: ZText.heading),
      ),
    ),
  );
}

/// The cardio time, typed in. Opening it stops the clock, "Save" logs it, or
/// corrects a logged set.
void showTimeSheet(
  BuildContext context,
  RunningController controller,
  String exerciseId,
  String setId,
) {
  final exercise = controller.exercise(exerciseId);
  final set = controller.setOf(exerciseId, setId);
  if (exercise == null || set == null) return;
  var seconds = set.logged?.seconds ?? 0;
  final clock = controller.session.cardio;
  if (set.logged == null && clock?.exerciseId == exerciseId) {
    final since = clock!.runningSince;
    final ran = since == null
        ? Duration.zero
        : controller.stores.now().difference(since);
    seconds = (clock.elapsed + ran).inSeconds;
    unawaited(controller.pauseCardio());
  }
  if (seconds == 0) seconds = set.planned.seconds;
  final minutes = ValueNotifier((seconds / 60).round().clamp(1, _mostMinutes));

  void save(BuildContext sheet) {
    Navigator.of(sheet).pop();
    final entry = SetEntry.cardio(
      seconds: minutes.value * 60,
      level: controller.cardioEntryOf(exercise, set).level,
    );
    HapticFeedback.mediumImpact();
    unawaited(
      set.logged == null
          ? controller.log(exerciseId, setId, entry: entry)
          : controller.save(exerciseId, set, entry: entry),
    );
  }

  unawaited(
    showZSheet<void>(
      context,
      title: 'Time',
      builder: (_) => ValueListenableBuilder(
        valueListenable: minutes,
        builder: (context, value, _) => _TimeContent(
          minutes: value,
          onChanged: (next) => minutes.value = next.clamp(1, _mostMinutes),
        ),
      ),
      bottom: (context) => ZButton('Save', onPressed: () => save(context)),
    ),
  );
}

class _TimeContent extends StatefulWidget {
  const _TimeContent({required this.minutes, required this.onChanged});
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  State<_TimeContent> createState() => _TimeContentState();
}

class _TimeContentState extends State<_TimeContent> {
  final _rolling = ValueNotifier<double?>(null);

  int get minutes => widget.minutes;
  ValueChanged<int> get onChanged => widget.onChanged;

  @override
  void dispose() {
    _rolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _AmountRow(
        value: minutes.toDouble(),
        rolling: _rolling,
        unit: 'min',
        lessLabel: 'Less',
        moreLabel: 'More',
        onLess: minutes <= 1 ? null : () => onChanged(minutes - 1),
        onMore: minutes >= _mostMinutes ? null : () => onChanged(minutes + 1),
      ),
      const SizedBox(height: 14),
      ZRuler(
        value: minutes.toDouble(),
        grid: const StepGrid(1),
        min: 1,
        max: _mostMinutes.toDouble(),
        major: 10,
        format: numberText,
        label: 'Time in minutes',
        onChanged: (value) => onChanged(value.round()),
        rolling: _rolling,
      ),
      const SizedBox(height: 18),
    ],
  );
}
