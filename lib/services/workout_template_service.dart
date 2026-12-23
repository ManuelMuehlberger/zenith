import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../models/typedefs.dart';
import '../models/workout_exercise.dart';
import '../models/workout_folder.dart';
import '../models/workout_set.dart';
import '../models/workout_template.dart';
import 'dao/plan_dao.dart';
import 'dao/workout_exercise_dao.dart';
import 'dao/workout_folder_dao.dart';
import 'dao/workout_template_dao.dart';

// policy: allow-public-api existing service, now observable.
/// Notifies listeners once after each change to templates or folders.
class WorkoutTemplateService extends ChangeNotifier {
  static const int maxFolderDepth = 0; // Folders hold workouts only.

  static final WorkoutTemplateService _instance =
      WorkoutTemplateService._internal();
  factory WorkoutTemplateService({
    WorkoutTemplateDao? workoutTemplateDao,
    WorkoutFolderDao? workoutFolderDao,
    WorkoutExerciseDao? workoutExerciseDao,
  }) {
    _instance._workoutTemplateDao = workoutTemplateDao ?? WorkoutTemplateDao();
    _instance._workoutFolderDao = workoutFolderDao ?? WorkoutFolderDao();
    _instance._workoutExerciseDao = workoutExerciseDao ?? WorkoutExerciseDao();
    return _instance;
  }
  WorkoutTemplateService._internal() {
    _workoutTemplateDao = WorkoutTemplateDao();
    _workoutFolderDao = WorkoutFolderDao();
    _workoutExerciseDao = WorkoutExerciseDao();
  }

  static WorkoutTemplateService get instance => _instance;

  late WorkoutTemplateDao _workoutTemplateDao;
  late WorkoutFolderDao _workoutFolderDao;
  late WorkoutExerciseDao _workoutExerciseDao;
  final Logger _logger = Logger('WorkoutTemplateService');

  // Cache for folders
  List<WorkoutFolder> _folders = [];
  bool _foldersLoaded = false;

  List<WorkoutFolder> get folders => getFoldersInParentSync(null);

  /// Get all workout templates ordered by folder and orderIndex
  Future<List<WorkoutTemplate>> getAllWorkoutTemplates() async {
    _logger.fine('Getting all workout templates');
    try {
      final templates = await _workoutTemplateDao
          .getAllWorkoutTemplatesOrdered();
      _logger.fine('Retrieved ${templates.length} workout templates');
      return templates;
    } catch (e) {
      _logger.severe('Failed to get all workout templates: $e');
      rethrow;
    }
  }

  /// Get workout templates in a specific folder
  Future<List<WorkoutTemplate>> getWorkoutTemplatesByFolder(
    WorkoutFolderId folderId,
  ) async {
    _logger.fine('Getting workout templates for folder: $folderId');
    try {
      final templates = await _workoutTemplateDao.getWorkoutTemplatesByFolderId(
        folderId,
      );
      _logger.fine(
        'Retrieved ${templates.length} workout templates for folder $folderId',
      );
      return templates;
    } catch (e) {
      _logger.severe(
        'Failed to get workout templates for folder $folderId: $e',
      );
      rethrow;
    }
  }

  /// Get workout templates without a folder
  Future<List<WorkoutTemplate>> getWorkoutTemplatesWithoutFolder() async {
    _logger.fine('Getting workout templates without folder');
    try {
      final templates = await _workoutTemplateDao
          .getWorkoutTemplatesWithoutFolder();
      _logger.fine(
        'Retrieved ${templates.length} workout templates without folder',
      );
      return templates;
    } catch (e) {
      _logger.severe('Failed to get workout templates without folder: $e');
      rethrow;
    }
  }

  /// Get a specific workout template by ID
  Future<WorkoutTemplate?> getWorkoutTemplateById(WorkoutTemplateId id) async {
    _logger.fine('Getting workout template with id: $id');
    try {
      final template = await _workoutTemplateDao.getWorkoutTemplateById(id);
      if (template != null) {
        _logger.fine('Found workout template with id: $id');
      } else {
        _logger.fine('No workout template found with id: $id');
      }
      return template;
    } catch (e) {
      _logger.severe('Failed to get workout template with id $id: $e');
      rethrow;
    }
  }

  /// Create a new workout template. It goes to the end of its folder unless
  /// [orderIndex] is given.
  Future<WorkoutTemplate> createWorkoutTemplate({
    required String name,
    String? description,
    int? iconCodePoint,
    int? colorValue,
    WorkoutFolderId? folderId,
    String? notes,
    int? orderIndex,
  }) async {
    _logger.fine('Creating new workout template: $name');
    try {
      final template = WorkoutTemplate(
        name: name,
        description: description,
        iconCodePoint: iconCodePoint,
        colorValue: colorValue,
        folderId: folderId,
        notes: notes,
        orderIndex: orderIndex ?? await _nextTemplateOrderIndex(folderId),
      );

      await _workoutTemplateDao.insert(template);
      _logger.fine('Created workout template with id: ${template.id}');
      notifyListeners();
      return template;
    } catch (e) {
      _logger.severe('Failed to create workout template: $e');
      rethrow;
    }
  }

  /// Update an existing workout template
  Future<void> updateWorkoutTemplate(WorkoutTemplate template) async {
    await _updateTemplate(template);
    notifyListeners();
  }

  Future<void> _updateTemplate(WorkoutTemplate template) async {
    _logger.fine('Updating workout template with id: ${template.id}');
    try {
      final count = await _workoutTemplateDao.updateWorkoutTemplate(template);
      if (count > 0) {
        _logger.fine(
          'Successfully updated workout template with id: ${template.id}',
        );
      } else {
        _logger.warning(
          'No workout template found to update with id: ${template.id}',
        );
      }
    } catch (e) {
      _logger.severe(
        'Failed to update workout template with id ${template.id}: $e',
      );
      rethrow;
    }
  }

  /// Delete a workout template
  Future<void> deleteWorkoutTemplate(WorkoutTemplateId id) async {
    await _deleteTemplate(id);
    notifyListeners();
  }

  Future<void> _deleteTemplate(WorkoutTemplateId id) async {
    _logger.fine('Deleting workout template with id: $id');
    try {
      final count = await _workoutTemplateDao.deleteWorkoutTemplate(id);
      if (count > 0) {
        _logger.fine('Successfully deleted workout template with id: $id');
      } else {
        _logger.warning('No workout template found to delete with id: $id');
      }
    } catch (e) {
      _logger.severe('Failed to delete workout template with id $id: $e');
      rethrow;
    }
  }

  /// Move a workout template to a different folder
  Future<void> moveTemplateToFolder(
    WorkoutTemplateId templateId,
    WorkoutFolderId? folderId,
  ) async {
    _logger.fine('Moving workout template $templateId to folder: $folderId');
    try {
      final template = await getWorkoutTemplateById(templateId);
      if (template == null) {
        throw Exception('Workout template not found: $templateId');
      }

      if (template.folderId == folderId) {
        return;
      }
      await updateWorkoutTemplate(
        template.copyWith(
          folderId: folderId,
          orderIndex: await _nextTemplateOrderIndex(folderId),
        ),
      );
      _logger.fine(
        'Successfully moved workout template $templateId to folder: $folderId',
      );
    } catch (e) {
      _logger.severe(
        'Failed to move workout template $templateId to folder $folderId: $e',
      );
      rethrow;
    }
  }

  Future<int> _nextTemplateOrderIndex(WorkoutFolderId? folderId) async {
    final siblings = await getTemplatesInFolder(folderId);
    return siblings.fold<int>(
      siblings.length,
      (next, template) => max(next, (template.orderIndex ?? -1) + 1),
    );
  }

  /// Get workout templates count by folder
  Future<Map<WorkoutFolderId?, int>> getTemplateCountByFolder() async {
    _logger.fine('Getting workout template count by folder');
    try {
      final allTemplates = await getAllWorkoutTemplates();
      final countMap = <WorkoutFolderId?, int>{};

      for (final template in allTemplates) {
        countMap[template.folderId] = (countMap[template.folderId] ?? 0) + 1;
      }

      _logger.fine(
        'Template count by folder calculated: ${countMap.length} folders',
      );
      return countMap;
    } catch (e) {
      _logger.severe('Failed to get template count by folder: $e');
      rethrow;
    }
  }

  // FOLDER MANAGEMENT OPERATIONS

  /// Load folder data into cache
  Future<void> loadFolders() async {
    _logger.info('Loading folder data');
    try {
      _folders = await _workoutFolderDao.getAllWorkoutFoldersOrdered();
      _foldersLoaded = true;
      _logger.fine('Loaded ${_folders.length} folders');
    } catch (e) {
      _logger.severe('Failed to load folder data: $e');
      _folders = [];
      _foldersLoaded = false;
    }
  }

  /// Create a new folder
  Future<WorkoutFolder> createFolder(
    String name, {
    WorkoutFolderId? parentFolderId,
  }) async {
    await _ensureFoldersLoaded();
    _logger.info(
      'Creating new folder with name: $name under parent: $parentFolderId',
    );

    final parentFolder = parentFolderId == null
        ? null
        : _requireFolderById(parentFolderId);
    final depth = parentFolder == null ? 0 : parentFolder.depth + 1;
    if (depth > maxFolderDepth) {
      throw StateError('Folders cannot contain folders.');
    }

    final folder = WorkoutFolder(
      name: name,
      parentFolderId: parentFolderId,
      depth: depth,
      orderIndex: _nextFolderOrderIndex(parentFolderId),
    );

    await _workoutFolderDao.insert(folder);
    _folders.add(folder);
    _logger.fine('Folder created with id: ${folder.id}');
    notifyListeners();
    return folder;
  }

  /// Update an existing folder
  Future<void> updateFolder(WorkoutFolder folder) async {
    await _ensureFoldersLoaded();
    _logger.info('Updating folder with id: ${folder.id}');
    await _workoutFolderDao.updateWorkoutFolder(folder);
    _replaceCachedFolder(folder);
    _logger.fine('Folder updated in cache');
    notifyListeners();
  }

  /// Delete a folder and move its templates to no folder
  Future<void> deleteFolder(String folderId) async {
    await _ensureFoldersLoaded();
    _logger.info('Deleting folder with id: $folderId');

    final folder = _requireFolderById(folderId);
    final subtreeFolderIds = {folderId, ..._getDescendantFolderIds(folderId)};

    final templates = await getAllWorkoutTemplates();
    var orderIndex = await _nextTemplateOrderIndex(null);
    await _workoutTemplateDao.updateAll([
      for (final template in templates)
        if (subtreeFolderIds.contains(template.folderId))
          template.copyWith(folderId: null, orderIndex: orderIndex++),
    ]);
    await _workoutFolderDao.deleteFolders(subtreeFolderIds);

    _folders.removeWhere(
      (cachedFolder) => subtreeFolderIds.contains(cachedFolder.id),
    );
    await _normalizeFolderOrderIndices(folder.parentFolderId);
    _logger.fine('Folder subtree deleted from database and cache');
    notifyListeners();
  }

  /// Reorder folders within a given parent scope.
  Future<void> reorderFoldersInParent(
    WorkoutFolderId? parentFolderId,
    int oldIndex,
    int newIndex,
  ) async {
    await _ensureFoldersLoaded();
    _logger.info(
      'Reordering folders in parent $parentFolderId from $oldIndex to $newIndex',
    );
    final siblings = getFoldersInParentSync(parentFolderId);
    if (oldIndex < 0 ||
        oldIndex >= siblings.length ||
        newIndex < 0 ||
        newIndex >= siblings.length) {
      _logger.warning('Invalid reorder indices for folders');
      return;
    }

    final movedFolder = siblings.removeAt(oldIndex);
    siblings.insert(newIndex, movedFolder);
    await _applyFolderOrder(parentFolderId, siblings);
    notifyListeners();
  }

  /// Move a folder into a different parent, validating cycles and depth.
  Future<void> moveFolderToParent(
    WorkoutFolderId folderId,
    WorkoutFolderId? parentFolderId,
  ) async {
    await _ensureFoldersLoaded();
    final folder = _requireFolderById(folderId);
    final oldParentFolderId = folder.parentFolderId;

    if (folderId == parentFolderId) {
      throw StateError('A folder cannot become its own parent.');
    }

    final descendantFolderIds = _getDescendantFolderIds(folderId);
    if (parentFolderId != null &&
        descendantFolderIds.contains(parentFolderId)) {
      throw StateError('A folder cannot be moved into one of its descendants.');
    }

    final parentFolder = parentFolderId == null
        ? null
        : _requireFolderById(parentFolderId);
    final targetDepth = parentFolder == null ? 0 : parentFolder.depth + 1;
    final maxSubtreeDepth = _getMaxSubtreeDepth(folderId);
    final depthDelta = targetDepth - folder.depth;

    if (maxSubtreeDepth + depthDelta > maxFolderDepth) {
      throw StateError('Folders cannot contain folders.');
    }

    final movedFolders = [
      folder.copyWith(
        parentFolderId: parentFolderId,
        depth: targetDepth,
        orderIndex: _nextFolderOrderIndex(parentFolderId),
      ),
      for (final descendant in descendantFolderIds.map(_requireFolderById))
        descendant.copyWith(depth: descendant.depth + depthDelta),
    ];
    await _workoutFolderDao.updateAll(movedFolders);
    movedFolders.forEach(_replaceCachedFolder);

    await _normalizeFolderOrderIndices(oldParentFolderId);
    if (oldParentFolderId != parentFolderId) {
      await _normalizeFolderOrderIndices(parentFolderId);
    }
    notifyListeners();
  }

  /// Reorder templates within a folder
  Future<void> reorderTemplatesInFolder(
    String? folderId,
    int oldIndex,
    int newIndex,
  ) async {
    _logger.info(
      'Reordering templates in folder $folderId from $oldIndex to $newIndex',
    );
    final templatesInFolder = folderId == null
        ? await getWorkoutTemplatesWithoutFolder()
        : await getWorkoutTemplatesByFolder(folderId);

    if (oldIndex < 0 ||
        oldIndex >= templatesInFolder.length ||
        newIndex < 0 ||
        newIndex >= templatesInFolder.length) {
      _logger.warning('Invalid reorder indices');
      return;
    }

    // Remove the template from the old position
    final template = templatesInFolder.removeAt(oldIndex);
    // Insert it at the new position
    templatesInFolder.insert(newIndex, template);

    await _workoutTemplateDao.updateAll([
      for (final (index, template) in templatesInFolder.indexed)
        template.copyWith(orderIndex: index),
    ]);
    notifyListeners();
  }

  /// Get folder by ID
  WorkoutFolder? getFolderById(String id) {
    try {
      return _folders.firstWhere((f) => f.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Synchronous cached view of folders directly inside the given parent.
  List<WorkoutFolder> getFoldersInParentSync(WorkoutFolderId? parentFolderId) {
    final foldersInParent = _folders
        .where((folder) => folder.parentFolderId == parentFolderId)
        .toList();
    foldersInParent.sort(
      (left, right) => (left.orderIndex ?? 0).compareTo(right.orderIndex ?? 0),
    );
    return foldersInParent;
  }

  /// Returns the ancestry path for a folder from root to the folder itself.
  List<WorkoutFolder> getFolderPathSync(WorkoutFolderId folderId) {
    final path = <WorkoutFolder>[];
    WorkoutFolder? currentFolder = getFolderById(folderId);
    while (currentFolder != null) {
      path.insert(0, currentFolder);
      currentFolder = currentFolder.parentFolderId == null
          ? null
          : getFolderById(currentFolder.parentFolderId!);
    }
    return path;
  }

  /// Returns whether moving a folder to a target parent would be valid.
  bool canMoveFolderToParentSync(
    WorkoutFolderId folderId,
    WorkoutFolderId? parentFolderId,
  ) {
    final folder = getFolderById(folderId);
    if (folder == null || folderId == parentFolderId) {
      return false;
    }

    final descendantFolderIds = _getDescendantFolderIds(folderId);
    if (parentFolderId != null &&
        descendantFolderIds.contains(parentFolderId)) {
      return false;
    }

    final parentFolder = parentFolderId == null
        ? null
        : getFolderById(parentFolderId);
    if (parentFolderId != null && parentFolder == null) {
      return false;
    }

    final targetDepth = parentFolder == null ? 0 : parentFolder.depth + 1;
    final maxSubtreeDepth = _getMaxSubtreeDepth(folderId);
    final depthDelta = targetDepth - folder.depth;
    return maxSubtreeDepth + depthDelta <= maxFolderDepth;
  }

  /// Get templates in a specific folder (cached version)
  Future<List<WorkoutTemplate>> getTemplatesInFolder(String? folderId) async {
    if (folderId == null) {
      return await getWorkoutTemplatesWithoutFolder();
    } else {
      return await getWorkoutTemplatesByFolder(folderId);
    }
  }

  /// Clear all user templates and folders
  Future<void> clearUserTemplatesAndFolders() async {
    _logger.warning('Clearing all user templates and folders');
    for (final template in await getAllWorkoutTemplates()) {
      await _deleteTemplate(template.id);
    }
    await _workoutFolderDao.deleteAll();

    _folders = [];
    _foldersLoaded = true;
    notifyListeners();
  }

  Future<void> _ensureFoldersLoaded() async {
    if (!_foldersLoaded) {
      await loadFolders();
    }
  }

  WorkoutFolder _requireFolderById(WorkoutFolderId folderId) {
    final folder = getFolderById(folderId);
    if (folder == null) {
      throw StateError('Folder not found: $folderId');
    }
    return folder;
  }

  int _nextFolderOrderIndex(WorkoutFolderId? parentFolderId) {
    final siblings = getFoldersInParentSync(parentFolderId);
    if (siblings.isEmpty) {
      return 0;
    }

    final highestOrderIndex = siblings
        .map((folder) => folder.orderIndex ?? 0)
        .reduce((left, right) => left > right ? left : right);
    return highestOrderIndex + 1;
  }

  Set<WorkoutFolderId> _getDescendantFolderIds(WorkoutFolderId folderId) {
    final descendants = <WorkoutFolderId>{};
    final pendingIds = <WorkoutFolderId>[folderId];

    while (pendingIds.isNotEmpty) {
      final currentFolderId = pendingIds.removeLast();
      final children = getFoldersInParentSync(currentFolderId);
      for (final child in children) {
        if (descendants.add(child.id)) {
          pendingIds.add(child.id);
        }
      }
    }

    return descendants;
  }

  int _getMaxSubtreeDepth(WorkoutFolderId folderId) {
    final folder = _requireFolderById(folderId);
    var maxDepthInSubtree = folder.depth;

    for (final descendantFolderId in _getDescendantFolderIds(folderId)) {
      final descendantFolder = _requireFolderById(descendantFolderId);
      if (descendantFolder.depth > maxDepthInSubtree) {
        maxDepthInSubtree = descendantFolder.depth;
      }
    }

    return maxDepthInSubtree;
  }

  Future<void> _normalizeFolderOrderIndices(
    WorkoutFolderId? parentFolderId,
  ) async {
    final siblings = getFoldersInParentSync(parentFolderId);
    await _applyFolderOrder(parentFolderId, siblings);
  }

  Future<void> _applyFolderOrder(
    WorkoutFolderId? parentFolderId,
    List<WorkoutFolder> orderedFolders,
  ) async {
    final updatedFolders = [
      for (final (index, folder) in orderedFolders.indexed)
        folder.copyWith(parentFolderId: parentFolderId, orderIndex: index),
    ];
    await _workoutFolderDao.updateAll(updatedFolders);
    updatedFolders.forEach(_replaceCachedFolder);
  }

  void _replaceCachedFolder(WorkoutFolder folder) {
    final index = _folders.indexWhere(
      (cachedFolder) => cachedFolder.id == folder.id,
    );
    if (index == -1) {
      _folders.add(folder);
    } else {
      _folders[index] = folder;
    }
  }

  // WHOLE PLANS, each change in one transaction

  /// Every template with its exercises.
  Future<List<StoredPlan>> readPlans() => PlanDao().readAll();

  /// Like [loadFolders], but throws if the folders cannot be read.
  Future<void> reloadFolders() async {
    _folders = await _workoutFolderDao.getAllWorkoutFoldersOrdered();
    _foldersLoaded = true;
  }

  Future<void> savePlans(List<StoredPlan> plans) async {
    await PlanDao().save(plans);
    notifyListeners();
  }

  /// Returns the id of the copy.
  Future<String> duplicatePlan(String id, {required String name}) async {
    final copy = await PlanDao().duplicate(id, name: name);
    notifyListeners();
    return copy;
  }

  Future<Future<void> Function()> deletePlanWithUndo(String id) async =>
      _withUndo(await PlanDao().delete(id));

  /// The templates inside move out of the folder.
  Future<Future<void> Function()> removeFolderWithUndo(String id) async {
    final restore = await PlanDao().removeFolder(id);
    _folders.removeWhere((folder) => folder.id == id);
    return _withUndo(restore);
  }

  Future<void> Function() _withUndo(Future<void> Function() restore) {
    notifyListeners();
    return () async {
      await restore();
      // Reads the folders again when they are next needed.
      _foldersLoaded = false;
      notifyListeners();
    };
  }

  // TEMPLATE EXERCISE MANAGEMENT

  /// Returns the exercises (with sets) defined for a given workout template.
  Future<List<WorkoutExercise>> getTemplateExercises(
    WorkoutTemplateId templateId,
  ) async {
    _logger.fine('Loading template exercises for template: $templateId');
    try {
      return await _workoutExerciseDao.getWithSetsByTemplateId(templateId);
    } catch (e) {
      _logger.severe('Failed to load template exercises for $templateId: $e');
      rethrow;
    }
  }

  /// Replaces all exercises and sets of a template. They get new ids, because
  /// [exercises] may come from another template or workout.
  Future<void> saveTemplateExercises(
    WorkoutTemplateId templateId,
    List<WorkoutExercise> exercises,
  ) async {
    try {
      await _workoutExerciseDao.replaceForTemplate(templateId, [
        for (final (index, exercise) in exercises.indexed)
          _copyForTemplate(exercise, templateId, index),
      ]);
      notifyListeners();
    } catch (e) {
      _logger.severe('Failed to save template exercises for $templateId: $e');
      rethrow;
    }
  }

  WorkoutExercise _copyForTemplate(
    WorkoutExercise source,
    WorkoutTemplateId templateId,
    int orderIndex,
  ) {
    final copy = WorkoutExercise(
      workoutTemplateId: templateId,
      exerciseSlug: source.exerciseSlug,
      notes: source.notes,
      orderIndex: orderIndex,
    );
    return copy.copyWith(
      sets: [
        for (final (index, set) in source.sets.indexed)
          WorkoutSet(
            workoutExerciseId: copy.id,
            setIndex: index,
            targetReps: set.targetReps,
            targetWeight: set.targetWeight,
            targetRestSeconds: set.targetRestSeconds,
            targetDurationSeconds: set.targetDurationSeconds,
            targetDifficulty: set.targetDifficulty,
          ),
      ],
    );
  }
}
