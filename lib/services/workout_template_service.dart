import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../models/workout_folder.dart';
import 'dao/plan_dao.dart';
import 'dao/workout_folder_dao.dart';

// policy: allow-public-api existing service, now observable.
/// Notifies listeners once after each change to templates or folders.
class WorkoutTemplateService extends ChangeNotifier {
  static final WorkoutTemplateService _instance =
      WorkoutTemplateService._internal();
  factory WorkoutTemplateService() => _instance;
  WorkoutTemplateService._internal();

  static WorkoutTemplateService get instance => _instance;

  final WorkoutFolderDao _workoutFolderDao = WorkoutFolderDao();
  final Logger _logger = Logger('WorkoutTemplateService');

  // Cache for folders
  List<WorkoutFolder> _folders = [];
  bool _foldersLoaded = false;

  List<WorkoutFolder> get folders => [..._folders]
    ..sort(
      (left, right) => (left.orderIndex ?? 0).compareTo(right.orderIndex ?? 0),
    );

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

  /// Create a new folder at the end of the list
  Future<WorkoutFolder> createFolder(String name) async {
    await _ensureFoldersLoaded();
    _logger.info('Creating new folder with name: $name');
    final folder = WorkoutFolder(
      name: name,
      orderIndex: _folders.fold<int>(
        0,
        (next, folder) => max(next, (folder.orderIndex ?? 0) + 1),
      ),
    );
    await _workoutFolderDao.insert(folder);
    _folders.add(folder);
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

  /// Get folder by ID
  WorkoutFolder? getFolderById(String id) {
    try {
      return _folders.firstWhere((f) => f.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> _ensureFoldersLoaded() async {
    if (!_foldersLoaded) {
      await loadFolders();
    }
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

  Future<void> savePlans(
    List<StoredPlan> plans, {
    bool keepPlaces = false,
  }) async {
    await PlanDao().save(plans, keepPlaces: keepPlaces);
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

  /// Puts a template before another one of a folder, or to its end.
  Future<Future<void> Function()> movePlanWithUndo(
    String id, {
    String? folderId,
    String? before,
  }) async => _withUndo(
    await PlanDao().movePlan(id, folderId: folderId, before: before),
  );

  /// Puts a folder before another one, or to the end.
  Future<Future<void> Function()> moveFolderWithUndo(
    String id, {
    String? before,
  }) async {
    final restore = await PlanDao().moveFolder(id, before: before);
    // Read again when they are next needed.
    _foldersLoaded = false;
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
}
