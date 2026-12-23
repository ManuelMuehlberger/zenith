import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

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
                () => unawaited(_delete(page, exercise)),
                danger: true,
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Nothing asks first, the note offers Undo (NT2).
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
