import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'profile_note.dart';

/// Kept with the store, so that leaving the page and coming back cannot start
/// a second run.
final _running = Expando<bool>();

bool backupRunning(BackupStore store) => _running[store] ?? false;

Future<void> saveBackup(BackupStore store, NavigatorState navigator) => _run(
  store,
  navigator,
  store.save,
  done: 'Backup file saved',
  failed: "Couldn't save the backup",
);

Future<void> restoreBackup(BackupStore store, NavigatorState navigator) => _run(
  store,
  navigator,
  store.restore,
  done: 'Backup restored',
  failed: "Couldn't restore the backup",
);

Future<void> _run(
  BackupStore store,
  NavigatorState navigator,
  Future<BackupResult> Function() action, {
  required String done,
  required String failed,
}) async {
  if (backupRunning(store)) return;
  _running[store] = true;
  var result = BackupResult.failed;
  try {
    result = await action();
  } catch (_) {
    // Stays failed, which the note says.
  } finally {
    _running[store] = false;
  }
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

/// Says what restoring does before the file picker opens.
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
