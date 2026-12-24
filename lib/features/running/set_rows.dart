import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import 'running_controller.dart';
import 'value_sheets.dart';

const _weightWidth = 116.0;
const _repsWidth = 84.0;
const _columnGap = 8.0;
const _rowHeight = 52.0;

/// Where the mark sits beside the wheels: beside their chosen value.
const _wheelMiddle = 74.0;

/// True when "Last time" has no room beside the two value columns: on small
/// phones and with large text. It then stands on its own line.
bool stacksLastTime(BuildContext context, double width) {
  const columns = _weightWidth + _repsWidth + 2 * _columnGap;
  final needed = MediaQuery.textScalerOf(context).scale(80);
  return width - columns < needed;
}

/// The last time, weight and reps next to each other, as in the column header.
class SetColumns extends StatelessWidget {
  const SetColumns({
    required this.last,
    required this.weight,
    required this.reps,
    super.key,
  });
  final Widget last;
  final Widget weight;
  final Widget reps;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 20),
    child: LayoutBuilder(
      builder: (context, box) {
        // The child of the rail starts 52 in and ends 20 before the edge.
        final values = Row(
          spacing: _columnGap,
          children: [
            Expanded(flex: 116, child: Center(child: weight)),
            Expanded(flex: 84, child: Center(child: reps)),
          ],
        );
        if (stacksLastTime(context, box.maxWidth)) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [last, values],
          );
        }
        return Row(
          spacing: _columnGap,
          children: [
            Expanded(child: last),
            SizedBox(
              width: _weightWidth,
              child: Center(child: weight),
            ),
            SizedBox(
              width: _repsWidth,
              child: Center(child: reps),
            ),
          ],
        );
      },
    ),
  );
}

/// A text that shrinks instead of being cut or wrapped (TY4).
class _Value extends StatelessWidget {
  const _Value(this.text, this.style, {this.alignment = Alignment.center});
  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      text,
      style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

String _lastText(SessionSet set, WeightUnit unit) {
  final last = set.last;
  return last == null ? '–' : setText(last, unit);
}

/// A set that does not have the wheels: logged, which can be tapped to correct
/// it, or still open.
class SetRow extends StatelessWidget {
  const SetRow({
    required this.number,
    required this.set,
    required this.unit,
    required this.onCorrect,
    super.key,
  });
  final int number;
  final SessionSet set;
  final WeightUnit unit;
  final VoidCallback onCorrect;

  @override
  Widget build(BuildContext context) {
    final logged = set.logged;
    final entry = logged ?? set.planned;
    final z = context.z;
    final soft = ZText.body.copyWith(color: z.onNightSoft);
    final value = logged == null
        ? soft
        : ZText.label.copyWith(color: z.onNight);
    final row = ExerciseRail(
      mark: logged == null ? RailMark.open : RailMark.done,
      onDark: true,
      number: logged == null ? number : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _rowHeight),
        child: SetColumns(
          last: _Value(
            _lastText(set, unit),
            soft,
            alignment: Alignment.centerLeft,
          ),
          weight: _Value(weightText(entry.kg, unit, withUnit: false), value),
          reps: _Value('${entry.reps}', value),
        ),
      ),
    );
    if (logged != null) {
      return ZTap(
        label: 'Edit set $number',
        value: setText(logged, unit),
        onDark: true,
        corner: ZSize.iconCorner,
        onTap: onCorrect,
        child: row,
      );
    }
    final last = set.last;
    return Semantics(
      container: true,
      label: [
        'Set $number, ${setText(entry, unit)}',
        if (last != null) 'last time ${setText(last, unit)}',
      ].join(', '),
      excludeSemantics: true,
      child: row,
    );
  }
}

/// The set with the wheels and the button that logs or saves it.
class ActiveSetRow extends StatelessWidget {
  const ActiveSetRow({
    required this.controller,
    required this.exercise,
    required this.number,
    required this.set,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final int number;
  final SessionSet set;

  void _press() {
    if (set.logged != null) {
      controller.save(exercise.id, set);
      return;
    }
    HapticFeedback.mediumImpact();
    controller.log(exercise.id, set.id);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ExerciseRail(
      mark: RailMark.current,
      onDark: true,
      number: number,
      markAt: stacksLastTime(context, box.maxWidth - 72) ? null : _wheelMiddle,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            ListenableBuilder(
              listenable: controller.drafts,
              builder: (context, _) => _wheels(context),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: ZButton(
                set.logged == null ? 'Log set $number' : 'Save set $number',
                kind: ZButtonKind.training,
                onPressed: _press,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _wheels(BuildContext context) {
    final unit = controller.unit;
    final entry = controller.entryOf(set);
    final shown = shownWeight(entry.kg, unit);
    return SetColumns(
      last: _Value(
        _lastText(set, unit),
        ZText.body.copyWith(color: ChartPalette.lastTime),
        alignment: Alignment.centerLeft,
      ),
      weight: NumberWheel(
        value: shown,
        grid: weightGrid(exercise.exercise.equipment, unit),
        min: 0,
        max: heaviestShown,
        format: numberText,
        label: 'Set weight',
        onChanged: (value) => controller.change(
          set,
          SetEntry.strength(reps: entry.reps, kg: value / weightIn(1, unit)),
        ),
        onTapValue: () =>
            showWeightSheet(context, controller, exercise.id, set.id),
      ),
      reps: NumberWheel(
        value: entry.reps.toDouble(),
        grid: const StepGrid(1),
        min: 1,
        max: mostReps.toDouble(),
        format: numberText,
        label: 'Set reps',
        onChanged: (value) => controller.change(
          set,
          SetEntry.strength(reps: value.round(), kg: entry.kg),
        ),
        onTapValue: () =>
            showRepsSheet(context, controller, exercise.id, set.id),
      ),
    );
  }
}
