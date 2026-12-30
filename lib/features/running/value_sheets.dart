import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/haptics.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'running_controller.dart';

/// The minus and plus of a sheet about one number.
const _stepSize = 52.0;

/// The longest cardio set that can be typed in, in minutes.
const _mostMinutes = 240;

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
  final clock = controller.session.cardioOf(exerciseId);
  if (set.logged == null && clock != null) {
    seconds = clock.pausedAt(controller.stores.now()).elapsed.inSeconds;
    // The clock of another exercise goes on.
    if (clock.runningSince != null) unawaited(controller.pauseCardio());
  }
  if (seconds == 0) seconds = set.planned.seconds;
  final minutes = ValueNotifier((seconds / 60).round().clamp(1, _mostMinutes));

  void save(BuildContext sheet) {
    Navigator.of(sheet).pop();
    final entry = SetEntry.cardio(
      seconds: minutes.value * 60,
      level: controller.cardioEntryOf(exercise, set).level,
    );
    Haptics.mediumImpact();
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
      bottom: (context) => ZButton(
        'Save',
        onPressed: set.logged != null || controller.canLog(exerciseId)
            ? () => save(context)
            : null,
      ),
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
        lessLabel: 'Less time',
        moreLabel: 'More time',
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
