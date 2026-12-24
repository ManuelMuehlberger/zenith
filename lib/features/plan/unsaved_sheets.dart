import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/plan.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'plan_controller.dart';

/// What to do with changes that are not saved.
// policy: allow-public-api answer of the sheets about unsaved changes.
enum UnsavedChoice { save, discard, edit }

Future<UnsavedChoice?> _ask(
  BuildContext context, {
  required String title,
  required String? text,
  required List<(String, UnsavedChoice, ZButtonKind)> choices,
}) => showZSheet<UnsavedChoice>(
  context,
  title: title,
  builder: (sheet) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: text == null
        ? const SizedBox.shrink()
        : Text(text, style: ZText.body.copyWith(color: sheet.z.inkSoft)),
  ),
  bottom: (sheet) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (final (label, choice, kind) in choices)
        ZButton(
          label,
          kind: kind,
          danger: choice == UnsavedChoice.discard,
          onPressed: () => Navigator.of(sheet).pop(choice),
        ),
    ],
  ),
);

/// Asked before a changed workout is left. Null keeps editing.
// policy: allow-public-api the sheet of the workout page.
Future<UnsavedChoice?> askToSave(BuildContext context, String name) => _ask(
  context,
  title: 'Save your changes?',
  text: '$name was changed.',
  choices: const [
    ('Save', UnsavedChoice.save, ZButtonKind.main),
    ('Discard changes', UnsavedChoice.discard, ZButtonKind.second),
    ('Keep editing', UnsavedChoice.edit, ZButtonKind.quiet),
  ],
);

/// Offers the changes of a workout that were not saved, for example because
/// the app ended. Saving and discarding happen here. Returns the workout to go
/// on with, when that was chosen, and with [mustChoose] also when the sheet
/// was only closed or saving failed, so that the changes are not written over. Without unsaved changes nothing is shown.
// policy: allow-public-api shown at the start and on another workout page.
Future<WorkoutPlan?> offerUnsaved(
  BuildContext context, {
  bool mustChoose = false,
}) async {
  final store = AppScope.of(context).plans;
  final kept = store.unsaved;
  if (kept == null) return null;
  final stored = storedPlan(store, kept.id);

  Future<void> drop() async {
    try {
      await store.dropUnsaved();
    } catch (_) {
      if (context.mounted) showZNote(context, "Couldn't discard the changes");
    }
  }

  // They were saved, only removing them did not happen.
  if (stored != null && samePlan(kept, stored)) {
    await drop();
    return null;
  }
  final name = kept.name.trim().isEmpty ? unnamed : kept.name.trim();
  final choice = await _ask(
    context,
    title: '$name has unsaved changes',
    text: null,
    choices: const [
      ('Keep editing', UnsavedChoice.edit, ZButtonKind.main),
      ('Save', UnsavedChoice.save, ZButtonKind.second),
      ('Discard changes', UnsavedChoice.discard, ZButtonKind.quiet),
    ],
  );
  switch (choice) {
    case UnsavedChoice.save:
      try {
        await store.savePlan(planToSave(store, kept));
      } catch (_) {
        if (context.mounted) showZNote(context, "Couldn't save the workout");
        return mustChoose ? kept : null;
      }
      await drop();
    case UnsavedChoice.discard:
      await drop();
    case UnsavedChoice.edit:
      return kept;
    case null:
      return mustChoose ? kept : null;
  }
  return null;
}
