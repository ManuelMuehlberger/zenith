import 'package:flutter/semantics.dart';

import 'carry.dart';
import 'shelves.dart';

const _up = CustomSemanticsAction(label: 'Move up');
const _down = CustomSemanticsAction(label: 'Move down');

/// Moves a workout one place in its folder, or outside of folders.
Map<CustomSemanticsAction, VoidCallback> planSteps(Carry carry, String id) {
  final folder = carry.shelves.folders
      .where((shelf) => shelf.plans.any((plan) => plan.id == id))
      .firstOrNull;
  final plans = folder?.plans ?? carry.shelves.loose;
  return _steps(
    [for (final plan in plans) plan.id],
    id,
    (before) => carry.step(PlanMove(id, before, folderId: folder?.folder.id)),
  );
}

/// Moves a folder one place.
Map<CustomSemanticsAction, VoidCallback> folderSteps(Carry carry, String id) =>
    _steps(
      [for (final shelf in carry.shelves.folders) shelf.folder.id],
      id,
      (before) => carry.step(FolderMove(id, before)),
    );

Map<CustomSemanticsAction, VoidCallback> _steps(
  List<String> ids,
  String id,
  void Function(String? before) move,
) {
  final at = ids.indexOf(id);
  return {
    if (at > 0) _up: () => move(ids[at - 1]),
    if (at >= 0 && at < ids.length - 1)
      _down: () => move(ids.elementAtOrNull(at + 2)),
  };
}
