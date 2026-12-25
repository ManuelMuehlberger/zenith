import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/stores.dart';
import '../../ui/surfaces.dart';

/// Stores the changes the version before kept as unsaved, and says so on
/// [overlay] with a way back.
// policy: allow-public-api run once at the start of the app.
Future<void> takeOverUnsaved(PlanStore store, OverlayState overlay) async {
  final logger = Logger('takeOverUnsaved');
  void note(String text, {VoidCallback? onUndo}) {
    if (overlay.mounted) showZNoteOn(overlay, text, onUndo: onUndo);
  }

  Future<void> takeBack(Undo undo) async {
    try {
      await undo();
    } catch (error, stackTrace) {
      logger.severe('Failed to undo', error, stackTrace);
      note("Couldn't undo");
    }
  }

  try {
    final taken = await store.storeUnsaved();
    if (taken == null) return;
    note(
      '${taken.name} ${taken.isNew ? 'added' : 'changed'}',
      onUndo: () => unawaited(takeBack(taken.undo)),
    );
  } catch (error, stackTrace) {
    // They stay where they are and are tried at the next start.
    logger.severe('Failed to store unsaved changes', error, stackTrace);
    note("Couldn't save the workout");
  }
}
