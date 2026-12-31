import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/auto_backup.dart';
import '../../domain/backup_wording.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'backup_sheets.dart';
import 'profile_note.dart';

/// Kept with the store, so that leaving the page and coming back cannot start
/// a second run.
final _running = Expando<bool>();

bool backupRunning(BackupStore store) => _running[store] ?? false;

/// One at a time, [action] says itself what came of it.
// policy: allow-public-api also what the automatic backup does.
Future<void> oneAtATime(
  BackupStore store,
  Future<void> Function() action,
) async {
  if (backupRunning(store)) return;
  _running[store] = true;
  try {
    await action();
  } finally {
    _running[store] = false;
  }
}

Future<void> saveBackup(BackupStore store, NavigatorState navigator) =>
    oneAtATime(store, () async {
      var result = BackupResult.failed;
      try {
        result = await store.save();
      } catch (_) {
        // Stays failed, which the note says.
      }
      _say(
        navigator,
        result,
        done: 'Backup file saved',
        failed: "Couldn't save the backup",
      );
    });

/// Lets a backup be picked, says what it would bring, and adds it to the data
/// or replaces everything with it.
Future<void> restoreBackup(AppStores stores, NavigatorState navigator) =>
    oneAtATime(
      stores.backup,
      () => askAboutBackup(stores, navigator, stores.backup.open),
    );

/// The rest of [restoreBackup] with the backup that [open] gives.
// policy: allow-public-api an earlier day of the automatic backup.
Future<void> askAboutBackup(
  AppStores stores,
  NavigatorState navigator,
  Future<({BackupResult result, OpenBackup? backup})> Function() open,
) async {
  OpenBackup? backup;
  try {
    final opened = await open();
    backup = opened.backup;
    if (backup == null) return _sayRestored(navigator, opened.result);
    await _ask(backup, stores, navigator);
  } catch (_) {
    _sayRestored(navigator, BackupResult.failed);
  } finally {
    await backup?.close();
  }
}

/// Until there is an answer. The sheet comes back after "Back", and with new
/// numbers if the data changed while it was open.
Future<void> _ask(
  OpenBackup backup,
  AppStores stores,
  NavigatorState navigator,
) async {
  while (navigator.mounted) {
    final context = navigator.context;
    if (!context.mounted) return;
    final contents = backup.contents;
    final choice = await showBackupSheet(
      context,
      contents,
      today: stores.now(),
    );
    switch (choice) {
      case null:
        return;
      case BackupChoice.add:
        final undo = await backup.add();
        if (undo == null) continue;
        return noteOn(
          navigator,
          backupDoneText(contents),
          onUndo: () => unawaited(_takeBack(undo, navigator)),
        );
      case BackupChoice.replace:
        // Said before the question what may be lost.
        if (stores.session.current != null) {
          return _sayRestored(navigator, BackupResult.running);
        }
        if (!contents.isPhoneEmpty) {
          if (!context.mounted) return;
          final isSure = await showReplaceSheet(
            context,
            contents,
            stopsSaving: stores.autoBackup?.state == AutoBackupState.on,
          );
          if (!isSure) continue;
        }
        return _sayRestored(
          navigator,
          await backup.replace(),
          done: contents.isPhoneEmpty ? backupDoneText(contents) : null,
        );
    }
  }
}

Future<void> _takeBack(Undo undo, NavigatorState navigator) async {
  try {
    await undo();
  } catch (_) {
    noteOn(navigator, "Couldn't undo");
  }
}

void _sayRestored(
  NavigatorState navigator,
  BackupResult result, {
  String? done,
}) => _say(
  navigator,
  result,
  done: done ?? 'Backup restored',
  failed: "Couldn't restore the backup",
);

void _say(
  NavigatorState navigator,
  BackupResult result, {
  required String done,
  required String failed,
}) {
  final text = switch (result) {
    BackupResult.done => done,
    BackupResult.cancelled => null,
    BackupResult.notABackup => 'This is not a Zenith backup',
    BackupResult.tooNew => 'This backup is from a newer version',
    BackupResult.running => 'Finish your workout first',
    BackupResult.failed => failed,
  };
  if (text == null) return;
  noteOn(
    navigator,
    text,
    icon: result == BackupResult.done ? ZIcon.check : null,
  );
}

/// Says what restoring does before the file picker opens, where the data on the
/// phone cannot be read and so not be compared.
void showRestoreSheet(BuildContext context, {required VoidCallback onChoose}) =>
    unawaited(
      showZSheet<void>(
        context,
        title: 'Restore a backup?',
        builder: (_) => const Padding(
          padding: EdgeInsets.only(bottom: 20),
          child: Text('This replaces everything in the app.'),
        ),
        bottom: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            ZButton(
              'Choose file',
              onPressed: () {
                Navigator.of(sheet).pop();
                onChoose();
              },
            ),
            ZButton(
              'Cancel',
              kind: ZButtonKind.quiet,
              onPressed: () => Navigator.of(sheet).pop(),
            ),
          ],
        ),
      ),
    );
