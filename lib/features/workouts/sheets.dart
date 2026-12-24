import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// "Workout" or "Folder".
void showCreateSheet(
  BuildContext page, {
  required VoidCallback onWorkout,
  required VoidCallback onFolder,
}) => unawaited(
  showZSheet<void>(
    page,
    title: 'Create',
    builder: (sheet) => Column(
      children: [
        _CreateRow(ZIcon.workouts, 'Workout', () {
          Navigator.of(sheet).pop();
          onWorkout();
        }),
        // The next sheet takes the place of this one.
        _CreateRow(ZIcon.folder, 'Folder', onFolder),
      ],
    ),
  ),
);

/// 64 high with the divider above it.
class _CreateRow extends StatelessWidget {
  const _CreateRow(this.icon, this.title, this.onTap);
  final ZIcon icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.z.line)),
    ),
    constraints: const BoxConstraints(minHeight: 64),
    child: ZRow(
      kind: ZRowKind.menu,
      title: title,
      divider: false,
      leading: ZGlyph(icon, size: 20, color: context.z.ink),
      onTap: onTap,
    ),
  );
}

/// Names a new folder, or with [folder] renames or removes one. A new one is
/// reported to [onCreated].
void showFolderSheet(
  BuildContext page,
  PlanStore store, {
  PlanFolder? folder,
  ValueChanged<PlanFolder>? onCreated,
}) {
  final name = TextEditingController(text: folder?.name);
  var busy = false;

  /// Keeps a second tap away and the sheet with its text when it fails.
  Future<void> run(
    BuildContext sheet,
    Future<void> Function() command, {
    required String failed,
  }) async {
    if (busy) return;
    busy = true;
    try {
      await command();
    } catch (_) {
      if (sheet.mounted) showZNote(sheet, failed);
    } finally {
      busy = false;
    }
  }

  Future<void> save(BuildContext sheet) => run(sheet, () async {
    final text = name.text.trim();
    if (folder == null) {
      final created = await store.createFolder(text);
      onCreated?.call(created);
    } else if (text != folder.name) {
      await store.renameFolder(folder.id, text);
    }
    if (sheet.mounted) Navigator.of(sheet).pop();
  }, failed: "Couldn't save the folder");

  Future<void> remove(BuildContext sheet) => run(sheet, () async {
    final undo = await store.removeFolder(folder!.id);
    if (page.mounted) {
      showZNote(
        page,
        'Folder removed, workouts kept',
        onUndo: () => unawaited(_takeBack(page, undo)),
      );
    }
    if (sheet.mounted) Navigator.of(sheet).pop();
  }, failed: "Couldn't remove the folder");

  unawaited(
    showZSheet<void>(
      page,
      title: folder == null ? 'New folder' : 'Folder',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZTextField(
            label: 'Folder name',
            hint: 'Name',
            controller: name,
            bold: true,
          ),
          if (folder != null) ...[
            const SizedBox(height: 8),
            ZRow(
              kind: ZRowKind.menu,
              title: 'Remove folder',
              danger: true,
              divider: false,
              leading: ZGlyph(ZIcon.delete, size: 20, color: sheet.z.danger),
              onTap: () => unawaited(remove(sheet)),
            ),
          ],
          const SizedBox(height: 14),
        ],
      ),
      bottom: (sheet) => ListenableBuilder(
        listenable: name,
        builder: (_, _) => ZButton(
          'Save',
          onPressed: name.text.trim().isEmpty
              ? null
              : () => unawaited(save(sheet)),
        ),
      ),
    ),
  );
}

Future<void> _takeBack(BuildContext page, Undo undo) async {
  try {
    await undo();
  } catch (_) {
    if (page.mounted) showZNote(page, "Couldn't undo");
  }
}

/// The ready-made workouts, to add one set of them.
void showReadyMadeSheet(BuildContext page, PlanStore store) {
  var busy = false;

  Future<void> add(BuildContext sheet, StarterPlan starter) async {
    if (busy) return;
    busy = true;
    try {
      await store.addStarter(starter);
      if (sheet.mounted) Navigator.of(sheet).pop();
    } catch (_) {
      if (sheet.mounted) showZNote(sheet, "Couldn't add the workouts");
    } finally {
      busy = false;
    }
  }

  const starters = [
    (StarterPlan.pushPullLegs, 'Push, pull, legs', 3),
    (StarterPlan.fullBody, 'Full body', 2),
    (StarterPlan.upperLower, 'Upper, lower', 2),
  ];
  unawaited(
    showZSheet<void>(
      page,
      title: 'Ready-made workouts',
      builder: (sheet) => Column(
        children: [
          for (final (starter, name, count) in starters)
            ZRow(
              title: name,
              subtitle: '$count workouts ready to use',
              divider: starter != StarterPlan.upperLower,
              onTap: () => unawaited(add(sheet, starter)),
            ),
        ],
      ),
    ),
  );
}
