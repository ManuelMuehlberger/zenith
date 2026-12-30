import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/cover_spec.dart';
import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/plan_saving.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// Edit and delete an own exercise. [page] is the context of its info page,
/// which is left after deleting.
void showExerciseMenu(BuildContext page, ExerciseInfo exercise) {
  unawaited(
    showZSheet<void>(
      page,
      title: exercise.name,
      builder: (sheet) {
        Widget row(
          ZIcon icon,
          String title,
          VoidCallback onTap, {
          bool danger = false,
        }) => ZRow(
          kind: ZRowKind.menu,
          title: title,
          danger: danger,
          divider: !danger,
          leading: ZGlyph(
            icon,
            size: 22,
            color: danger ? sheet.z.danger : sheet.z.ink,
          ),
          onTap: () {
            Navigator.of(sheet).pop();
            onTap();
          },
        );
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: sheet.z.line)),
          ),
          child: Column(
            children: [
              row(
                ZIcon.edit,
                'Edit exercise',
                () => unawaited(Routes.ownExercise(page, editId: exercise.id)),
              ),
              row(
                ZIcon.delete,
                'Delete exercise',
                () => unawaited(_ask(page, exercise)),
                danger: true,
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Asks first and names the workouts that lose the exercise (NT2).
Future<void> _ask(BuildContext page, ExerciseInfo exercise) async {
  final plans = [
    for (final plan in AppScope.of(page).plans.plans)
      if (plan.exercises.any((e) => e.exercise.id == exercise.id)) plan,
  ];
  final delete = await showZSheet<bool>(
    page,
    title: 'Delete ${exercise.name}?',
    builder: (_) => _WhatGoes(plans),
    bottom: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        ZButton(
          'Delete',
          danger: true,
          kind: ZButtonKind.second,
          onPressed: () => Navigator.of(sheet).pop(true),
        ),
        ZButton(
          'Cancel',
          kind: ZButtonKind.quiet,
          onPressed: () => Navigator.of(sheet).pop(),
        ),
      ],
    ),
  );
  if ((delete ?? false) && page.mounted) await _delete(page, exercise);
}

class _WhatGoes extends StatelessWidget {
  const _WhatGoes(this.plans);
  final List<WorkoutPlan> plans;

  static const _counts = ['two', 'three', 'four', 'five', 'six'];

  String get _these {
    final count = plans.length;
    if (count == 1) return 'this workout';
    final word = _counts.elementAtOrNull(count - 2) ?? '$count';
    return 'these $word workouts';
  }

  @override
  Widget build(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plans.isNotEmpty) ...[
            Text('It leaves your list and $_these:', style: soft),
            const SizedBox(height: 16),
            _workouts(context),
            const SizedBox(height: 18),
          ],
          Text(
            'You can bring it back from the end of the list of exercises.',
            style: soft,
          ),
        ],
      ),
    );
  }

  /// Two side by side, one below the other with large text.
  Widget _workouts(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final alone = plans.length == 1 || hasLargeText(context);
      final width = alone
          ? constraints.maxWidth
          : (constraints.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final plan in plans)
            SizedBox(
              width: width,
              child: Row(
                spacing: 10,
                children: [
                  WorkoutCover(plan.cover, size: ZSize.coverInRow),
                  Expanded(child: Text(nameToSave(plan), style: ZText.name)),
                ],
              ),
            ),
        ],
      );
    },
  );
}

Future<void> _delete(BuildContext page, ExerciseInfo exercise) async {
  final store = AppScope.of(page).exercises;
  try {
    final undo = await store.delete(exercise.id);
    if (!page.mounted) return;
    showZNote(
      page,
      '${exercise.name} deleted',
      onUndo: () => unawaited(undo()),
    );
    Navigator.of(page).pop();
  } catch (_) {
    if (page.mounted) showZNote(page, "Couldn't delete the exercise");
  }
}
