import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import 'cardio_panel.dart';
import 'menu_sheets.dart';
import 'rest_row.dart';
import 'running_controller.dart';
import 'set_rows.dart';

/// The one open exercise, on dark.
class OpenExercise extends StatelessWidget {
  const OpenExercise({
    required this.controller,
    required this.exercise,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;

  @override
  Widget build(BuildContext context) {
    final cardio = exercise.exercise.kind == ExerciseKind.cardio;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.z.training,
        borderRadius: const BorderRadius.all(
          Radius.circular(ZSize.trainingCorner),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          if (cardio) ...[
            if (controller.session.rest case final rest?)
              RestRow(rest: rest, controller: controller),
            CardioPanel(controller: controller, exercise: exercise),
            const SizedBox(height: 8),
          ] else ...[
            _ColumnNames(unit: controller.unit),
            ..._sets(),
            _addSet(context),
          ],
        ],
      ),
    );
  }

  Widget _header(BuildContext context) => ExerciseRail(
    mark: RailMark.current,
    onDark: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  exercise.exercise.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.heading.copyWith(color: context.z.onNight),
                ),
              ),
            ),
            ZIconButton(
              ZIcon.moreVertical,
              label: 'Exercise options',
              onDark: true,
              onPressed: () =>
                  showOptionsSheet(context, controller, exercise.id),
            ),
          ],
        ),
      ),
    ),
  );

  /// The set rows, with the rest before the next open one.
  List<Widget> _sets() {
    final correcting = controller.correctingIn(exercise);
    final active = controller.activeSet(exercise);
    final rest = correcting == null && _somethingLeft
        ? controller.session.rest
        : null;
    final next = exercise.sets.indexWhere((set) => set.logged == null);
    final restRow = rest == null
        ? null
        : RestRow(
            key: const ValueKey('rest'),
            rest: rest,
            controller: controller,
          );
    return [
      for (final (index, set) in exercise.sets.indexed) ...[
        if (index == next) ?restRow,
        if (set.id == active?.id)
          // One key for whichever set is next, so that the wheels roll to its
          // values.
          ActiveSetRow(
            key: ValueKey(correcting == null ? 'next' : 'correcting'),
            controller: controller,
            exercise: exercise,
            number: index + 1,
            set: set,
          )
        else
          SetRow(
            key: ValueKey(set.id),
            number: index + 1,
            set: set,
            unit: controller.unit,
            onCorrect: () => controller.correct(set),
          ),
      ],
      if (next < 0) ?restRow,
    ];
  }

  bool get _somethingLeft =>
      controller.workout?.exercises.any((e) => !e.isDone) ?? false;

  Widget _addSet(BuildContext context) => ZTap(
    label: 'Add set',
    onDark: true,
    corner: ZSize.iconCorner,
    onTap: () => controller.addSet(exercise.id),
    child: ExerciseRail(
      mark: RailMark.add,
      onDark: true,
      markAt: 24,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // The last 8 are the edge of the card.
          padding: const EdgeInsets.only(bottom: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Text(
              'Add set',
              style: ZText.smallStrong.copyWith(color: context.z.onNight),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ColumnNames extends StatelessWidget {
  const _ColumnNames({required this.unit});
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final style = ZText.tiny.copyWith(color: context.z.onNightSoft);
    return ExcludeSemantics(
      child: ExerciseRail(
        mark: RailMark.none,
        onDark: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24),
          child: SetColumns(
            last: Text('Last time', style: style),
            weight: Text(unit.name, style: style),
            reps: Text('Reps', style: style),
          ),
        ),
      ),
    );
  }
}
