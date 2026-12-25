import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan_changes.dart';
import '../../domain/plan_saving.dart';
import '../../domain/stores.dart';
import '../../ui/surfaces.dart';
import 'finish_data.dart';

/// Says on an overlay what became of the plan. Shown once Home is there.
typedef KeptNote = void Function(OverlayState overlay);

/// Changes the plan by the changes of [keep] whose keys are in [chosen]. Call it
/// after the workout is saved: it never throws. Null when there is nothing to
/// tell, because nothing was chosen or the plan is gone or has it already.
Future<KeptNote?> keepInPlan(
  PlanStore plans,
  FinishKeep keep,
  Set<String> chosen,
) async {
  final changes = [
    for (final change in keep.changes)
      if (chosen.contains(change.key)) change,
  ];
  if (changes.isEmpty) return null;
  final logger = Logger('keepInPlan');
  try {
    final plan = storedPlan(plans, keep.planId);
    if (plan == null) return null;
    final changed = withChanges(plan, changes, plannedFor: plans.plannedFor);
    if (samePlan(plan, changed)) return null;
    final back = plans.restorerOf(plan.id)!;
    await plans.savePlan(changed);
    return (overlay) => showZNoteOn(
      overlay,
      '${keep.name} updated',
      onUndo: () => unawaited(_takeBack(overlay, back, logger)),
    );
  } catch (error, stackTrace) {
    logger.severe("Couldn't change the plan", error, stackTrace);
    return (overlay) => showZNoteOn(overlay, "Couldn't change ${keep.name}");
  }
}

Future<void> _takeBack(OverlayState overlay, Undo back, Logger logger) async {
  try {
    await back();
  } catch (error, stackTrace) {
    logger.severe('Failed to undo', error, stackTrace);
    if (overlay.mounted) showZNoteOn(overlay, "Couldn't undo");
  }
}
