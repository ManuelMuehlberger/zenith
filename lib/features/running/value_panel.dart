import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'running_controller.dart';
import 'step_button.dart';

/// The repetitions and levels offered as a grid. More repetitions go through
/// the field.
const _gridReps = 15;
const _gridLevels = 10;
const _gridColumns = 5;

/// What the header and the small card take above the sheet, and the height the
/// sheet has on any phone.
const _cardAbove = 390.0;
const _lowest = 280.0;

/// The sheet of the workout page. It leaves the card above in use, so it is
/// not a modal one. "Done", a tap outside, a swipe down and back close it.
class ValuePanel extends StatelessWidget {
  const ValuePanel({
    required this.controller,
    required this.pick,
    required this.onClose,
    super.key,
  });
  final RunningController controller;
  final ValuePick pick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final calm = ZMotion.calm(context);
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: calm ? 0 : 1, end: 0),
      duration: calm ? Duration.zero : ZMotion.sheet,
      curve: Curves.easeOut,
      builder: (context, away, child) =>
          FractionalTranslation(translation: Offset(0, away), child: child),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 0) onClose();
        },
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: Material(
            color: z.card,
            elevation: 12,
            shadowColor: z.ink,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ZSize.cardCorner),
            ),
            child: _content(context),
          ),
        ),
      ),
    );
  }

  /// The card above stays in sight with its button, so a tall picker scrolls
  /// while minus, "Done" and plus stay.
  Widget _content(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: max(_lowest, MediaQuery.sizeOf(context).height - _cardAbove),
    ),
    child: Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Grabber(onTap: onClose),
          Flexible(
            child: ListenableBuilder(
              listenable: controller.drafts,
              builder: (context, _) => _values(context),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _values(BuildContext context) {
    final set = controller.setOf(pick.exerciseId, pick.setId);
    final exercise = controller.exercise(pick.exerciseId);
    if (set == null || exercise == null) return const SizedBox.shrink();
    return switch (pick.kind) {
      ValueKind.weight => _Weight(
        controller: controller,
        exercise: exercise,
        set: set,
        onDone: onClose,
      ),
      ValueKind.reps => _grid(
        count: _gridReps,
        chosen: controller.entryOf(set).reps,
        noun: 'rep',
        onPick: (reps) => controller.change(
          set,
          SetEntry.strength(reps: reps, kg: controller.entryOf(set).kg),
        ),
      ),
      ValueKind.level => _grid(
        count: _gridLevels,
        chosen: controller.cardioEntryOf(exercise, set).level,
        noun: 'level',
        onPick: (level) => controller.change(
          set,
          SetEntry.cardio(
            seconds: controller.entryOf(set).seconds,
            level: level,
          ),
        ),
      ),
    };
  }

  /// 1 to [count], a tap picks and closes.
  Widget _grid({
    required int count,
    required int chosen,
    required String noun,
    required ValueChanged<int> onPick,
  }) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
    child: Column(
      spacing: 8,
      children: [
        for (var row = 0; row < count; row += _gridColumns)
          Row(
            spacing: 8,
            children: [
              for (var n = row + 1; n <= row + _gridColumns; n++)
                Expanded(
                  child: _Cell(
                    number: n,
                    label: noun == 'level' ? 'Level $n' : countText(n, noun),
                    selected: n == chosen,
                    onTap: () {
                      unawaited(HapticFeedback.lightImpact());
                      onPick(n);
                      onClose();
                    },
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}

/// The picker of the equipment, and below it minus, "Done" and plus.
class _Weight extends StatelessWidget {
  const _Weight({
    required this.controller,
    required this.exercise,
    required this.set,
    required this.onDone,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final SessionSet set;
  final VoidCallback onDone;

  /// [next] in kg.
  void _change(double next) => controller.change(
    set,
    SetEntry.strength(
      reps: controller.entryOf(set).reps,
      kg: next.clamp(0, heaviestShown / weightIn(1, controller.unit)),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _picker(),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
        child: _buttons(),
      ),
    ],
  );

  Widget _picker() {
    // The workout holds the exercise as it was when it was added.
    final info =
        controller.stores.exercises.byId(exercise.exercise.id) ??
        exercise.exercise;
    final profile = controller.stores.profile.profile;
    final unit = controller.unit;
    return ZWeightPicker(
      equipment: info.equipment,
      kg: controller.entryOf(set).kg,
      unit: unit,
      onChanged: _change,
      loadsPlates: info.loadsPlates,
      onLoadsPlates: info.equipment == Equipment.machine
          ? (value) => unawaited(controller.setLoadsPlates(info.id, value))
          : null,
      colours: profile?.plateColours ?? PlateColours.zenith,
      platesOff:
          (unit == WeightUnit.kg
              ? profile?.platesOffKg
              : profile?.platesOffLb) ??
          const [],
      plates: controller.session.platesOf(exercise.id),
      onPlates: (plates) => controller.keepPlates(exercise.id, plates),
    );
  }

  Widget _buttons() {
    final unit = controller.unit;
    final shown = shownWeight(controller.entryOf(set).kg, unit);
    final grid = weightGrid(exercise.exercise.equipment, unit);
    // What was tapped onto the bar no longer says the weight.
    void step(int way) {
      controller.keepPlates(exercise.id, null);
      _change(grid.next(shown, way) / weightIn(1, unit));
    }

    return Row(
      spacing: 8,
      children: [
        StepButton(
          icon: ZIcon.less,
          label: 'Less weight',
          size: ZSize.button,
          onStep: shown <= 0 ? null : () => step(-1),
        ),
        Expanded(
          child: ZButton('Done', kind: ZButtonKind.second, onPressed: onDone),
        ),
        StepButton(
          icon: ZIcon.add,
          label: 'More weight',
          size: ZSize.button,
          onStep: shown >= heaviestShown ? null : () => step(1),
        ),
      ],
    );
  }
}

/// The grabber, which also closes the sheet.
class _Grabber extends StatelessWidget {
  const _Grabber({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Close',
    corner: ZSize.iconCorner,
    onTap: onTap,
    child: SizedBox(
      height: ZSize.touch,
      child: Align(
        alignment: const Alignment(0, -0.5),
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: context.z.grabber,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
      ),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.number,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int number;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      selected: selected,
      corner: ZSize.trainingCorner,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: smallFieldHeight),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? z.accent : z.page,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.trainingCorner),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$number', style: ZText.heading.copyWith(color: z.ink)),
        ),
      ),
    );
  }
}
