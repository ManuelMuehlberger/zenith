import 'package:logging/logging.dart';
import '../models/exercise.dart';
import '../models/muscle_group.dart';
import 'dao/exercise_dao.dart';
import 'dao/plan_dao.dart';

class ExerciseService {
  static final ExerciseService _instance = ExerciseService._internal();
  factory ExerciseService() => _instance;
  ExerciseService._internal();

  final Logger _logger = Logger('ExerciseService');

  static ExerciseService get instance => _instance;

  // Inject DAOs - now can be overridden for testing
  ExerciseDao _exerciseDao = ExerciseDao();

  // Cache for exercises
  List<Exercise> _all = [];

  /// The exercises that can be picked for a workout.
  List<Exercise> get exercises => [
    for (final exercise in _all)
      if (!exercise.isArchived) exercise,
  ];

  // policy: allow-public-api name lookups must include deleted exercises.
  /// Every exercise, to show the ones that past workouts refer to.
  List<Exercise> get allExercises => _all;

  // Constructor for testing with dependency injection
  ExerciseService.withDependencies({required ExerciseDao exerciseDao})
    : _exerciseDao = exerciseDao;

  Future<void> loadExercises() async {
    _logger.info('Loading exercises');
    try {
      _all = await _exerciseDao.getAllExercises();
      _logger.info('Successfully loaded ${_all.length} exercises');
    } catch (e) {
      _logger.severe('Failed to load exercises: $e');
      _all = [];
    }
  }

  /// Like [loadExercises], but throws if the exercises cannot be read.
  Future<void> reload() async {
    _all = await _exerciseDao.getAllExercises();
  }

  Future<Exercise> createCustomExercise({
    required String name,
    required String primaryMuscleGroup,
    required List<String> secondaryMuscleGroups,
    required List<String> instructions,
    required String equipment,
    required String image,
    required bool isBodyWeightExercise,
    ExerciseType type = ExerciseType.strength,
    bool logsLevel = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Exercise name is required');
    }

    final exercise = Exercise(
      slug: await _buildUniqueCustomSlug(trimmedName),
      name: trimmedName,
      primaryMuscleGroup: _muscleGroupFromName(primaryMuscleGroup),
      secondaryMuscleGroups: secondaryMuscleGroups
          .where((group) => group.trim().isNotEmpty)
          .map(_muscleGroupFromName)
          .toList(),
      instructions: instructions
          .map((instruction) => instruction.trim())
          .where((instruction) => instruction.isNotEmpty)
          .toList(),
      equipment: equipment.trim(),
      image: image.trim(),
      animation: '',
      isBodyWeightExercise: isBodyWeightExercise,
      isCustom: true,
      type: type,
      logsLevel: logsLevel,
    );

    await _exerciseDao.createCustomExercise(exercise);
    _all = [..._all, exercise]..sort((a, b) => a.name.compareTo(b.name));
    _logger.info('Created custom exercise ${exercise.slug}');
    return exercise;
  }

  Future<Exercise> updateCustomExercise({
    required Exercise original,
    required String name,
    required String primaryMuscleGroup,
    required List<String> secondaryMuscleGroups,
    required List<String> instructions,
    required String equipment,
    required String image,
    required bool isBodyWeightExercise,
    required ExerciseType type,
    bool? logsLevel,
  }) async {
    if (!original.isCustom) {
      throw ArgumentError('Only custom exercises can be edited');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError('Exercise name cannot be empty');
    }

    final updated = Exercise(
      slug: original.slug,
      name: name.trim(),
      primaryMuscleGroup: _muscleGroupFromName(primaryMuscleGroup),
      secondaryMuscleGroups: secondaryMuscleGroups
          .where((group) => group.trim().isNotEmpty)
          .map(_muscleGroupFromName)
          .toList(),
      instructions: instructions
          .map((instruction) => instruction.trim())
          .where((instruction) => instruction.isNotEmpty)
          .toList(),
      equipment: equipment.trim(),
      image: image.trim(),
      animation: original.animation,
      isBodyWeightExercise: isBodyWeightExercise,
      isCustom: true,
      isArchived: original.isArchived,
      type: type,
      logsLevel: logsLevel ?? original.logsLevel,
      loadsPlates: original.loadsPlates,
    );

    await _exerciseDao.updateExercise(updated);
    _all =
        _all
            .map(
              (exercise) => exercise.slug == updated.slug ? updated : exercise,
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    _logger.info('Updated custom exercise ${updated.slug}');
    return updated;
  }

  /// Writes an own exercise as it was, to take changes of it back.
  // policy: allow-public-api used by the exercise store.
  Future<void> putBackCustomExercise(Exercise before) async {
    if (!before.isCustom) {
      throw ArgumentError('Only custom exercises can be edited');
    }
    await _exerciseDao.updateExercise(before);
    _all = await _exerciseDao.getAllExercises();
  }

  // policy: allow-public-api used by the exercise store.
  Future<void> setLoadsPlates(String slug, bool value) async {
    await _exerciseDao.setLoadsPlates(slug, value);
    _all = await _exerciseDao.getAllExercises();
  }

  /// Also takes it out of all plans. Returns how to put it back, there too.
  Future<Future<void> Function()> deleteCustomExercise(
    Exercise exercise,
  ) async {
    if (!exercise.isCustom) {
      throw ArgumentError('Only custom exercises can be deleted');
    }
    final undo = await PlanDao().archiveExercise(exercise.slug);
    _all = await _exerciseDao.getAllExercises();
    _logger.info('Deleted custom exercise ${exercise.slug}');
    return () async {
      await undo();
      _all = await _exerciseDao.getAllExercises();
    };
  }

  /// Brings a deleted one back to the list, not into the plans.
  Future<void> restoreCustomExercise(String slug) async {
    await _exerciseDao.unarchiveBySlug(slug);
    _all = await _exerciseDao.getAllExercises();
  }

  Future<String> _buildUniqueCustomSlug(String name) async {
    final baseSlug = _slugify(name);
    var slug = 'custom-$baseSlug';
    var suffix = 2;

    while (await _exerciseDao.getExerciseBySlug(slug) != null ||
        _all.any((exercise) => exercise.slug == slug)) {
      slug = 'custom-$baseSlug-$suffix';
      suffix++;
    }

    return slug;
  }

  String _slugify(String value) {
    final slug = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'exercise' : slug;
  }

  MuscleGroup _muscleGroupFromName(String name) {
    return MuscleGroup.fromName(name.trim());
  }

  void resetForTesting() {
    _logger.fine('resetForTesting: clearing exercises');
    _all = [];
  }
}
