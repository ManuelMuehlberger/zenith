import 'package:fuzzywuzzy/fuzzywuzzy.dart';
import 'package:logging/logging.dart';
import '../models/exercise.dart';
import '../models/muscle_group.dart';
import 'dao/exercise_dao.dart';
import 'dao/workout_exercise_dao.dart';

class ExerciseService {
  static final ExerciseService _instance = ExerciseService._internal();
  factory ExerciseService() => _instance;
  ExerciseService._internal();

  final Logger _logger = Logger('ExerciseService');

  static ExerciseService get instance => _instance;

  // Inject DAOs - now can be overridden for testing
  ExerciseDao _exerciseDao = ExerciseDao();
  WorkoutExerciseDao _workoutExerciseDao = WorkoutExerciseDao();

  // Cache for exercises
  List<Exercise> _all = [];

  /// The exercises that can be picked for a workout.
  List<Exercise> get exercises => [
    for (final exercise in _all)
      if (!exercise.isArchived) exercise,
  ];

  /// What search looks through.
  List<Exercise> get _exercises => exercises;

  // policy: allow-public-api name lookups must include deleted exercises.
  /// Every exercise, to show the ones that past workouts refer to.
  List<Exercise> get allExercises => _all;

  // Cache for exercise frequency
  Map<String, int> _exerciseFrequency = {};

  // Constructor for testing with dependency injection
  ExerciseService.withDependencies({
    required ExerciseDao exerciseDao,
    WorkoutExerciseDao? workoutExerciseDao,
  }) : _exerciseDao = exerciseDao,
       _workoutExerciseDao = workoutExerciseDao ?? WorkoutExerciseDao();

  Future<void> loadExercises() async {
    _logger.info('Loading exercises');
    try {
      _all = await _exerciseDao.getAllExercises();
      _logger.info('Successfully loaded ${_all.length} exercises');
    } catch (e) {
      _logger.severe('Failed to load exercises: $e');
      _all = [];
    }

    await loadExerciseFrequency();
  }

  /// Like [loadExercises], but throws if the exercises cannot be read.
  Future<void> reload() async {
    _all = await _exerciseDao.getAllExercises();
    await loadExerciseFrequency();
  }

  Future<void> loadExerciseFrequency() async {
    _logger.info('Loading exercise frequency');
    try {
      _exerciseFrequency = await _workoutExerciseDao.getExerciseFrequency();
      _logger.info(
        'Successfully loaded frequency for ${_exerciseFrequency.length} exercises',
      );
    } catch (e) {
      _logger.severe('Failed to load exercise frequency: $e');
      _exerciseFrequency = {};
    }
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

  Future<void> deleteCustomExercise(Exercise exercise) async {
    if (!exercise.isCustom) {
      throw ArgumentError('Only custom exercises can be deleted');
    }
    await _exerciseDao.archiveBySlug(exercise.slug);
    _all = await _exerciseDao.getAllExercises();
    _logger.info('Deleted custom exercise ${exercise.slug}');
  }

  /// Takes back [deleteCustomExercise].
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

  List<Exercise> searchExercises(String query) {
    final trimmedQuery = query.trim();
    _logger.fine('Searching exercises with query: "$trimmedQuery"');
    if (trimmedQuery.isEmpty) {
      _logger.fine('Query is empty, returning all exercises');
      return _exercises;
    }

    final lowerQuery = trimmedQuery.toLowerCase();
    _logger.fine(
      'searchExercises: processing query="$trimmedQuery" (lowercased="$lowerQuery")',
    );

    // Start with strict contains matches to prioritize exact/substring hits
    final containsMatches = _exercises.where((exercise) {
      final name = exercise.name.toLowerCase();
      final primary = exercise.primaryMuscleGroup.name.toLowerCase();
      final secondaries = exercise.secondaryMuscleGroups.map(
        (mg) => mg.name.toLowerCase(),
      );
      final equipment = exercise.equipment.toLowerCase();
      final normalizedEquipment = equipment == 'dumbell'
          ? 'dumbbell'
          : equipment;
      return name.contains(lowerQuery) ||
          primary.contains(lowerQuery) ||
          secondaries.any((mg) => mg.contains(lowerQuery)) ||
          (normalizedEquipment.isNotEmpty &&
              normalizedEquipment.contains(lowerQuery)) ||
          (lowerQuery.contains('bodyweight') && exercise.isBodyWeightExercise);
    }).toList();
    _logger.fine(
      'searchExercises: found ${containsMatches.length} contains matches',
    );

    // Fuzzy matches across name, muscle groups, equipment, and bodyweight
    _logger.fine(
      'searchExercises: running fuzzy search on ${_exercises.length} exercises',
    );
    final fuzzyResults = extractAllSorted<Exercise>(
      query: lowerQuery,
      choices: _exercises,
      getter: (e) => _buildSearchBlob(e),
      cutoff: 70, // stricter primary cutoff to avoid noisy false positives
    );
    _logger.fine(
      'searchExercises: containsMatches=${containsMatches.length}, fuzzyCandidates=${fuzzyResults.length}',
    );
    // Log up to 5 top fuzzy candidates (name:score)
    final topFuzzySample = fuzzyResults
        .take(5)
        .map((r) => '${r.choice.name}:${r.score}')
        .join(', ');
    if (topFuzzySample.isNotEmpty) {
      _logger.finer('searchExercises top fuzzy candidates: $topFuzzySample');
    }

    // Merge scores, giving contains matches a perfect score to rank them first
    final Map<Exercise, int> scored = {};
    for (final r in fuzzyResults) {
      scored[r.choice] = r.score;
    }
    for (final e in containsMatches) {
      scored[e] = 100;
    }
    _logger.finer(
      'searchExercises: merged scored entries count=${scored.length}',
    );

    // If there are NO direct contains matches and too few results, add top fuzzy
    // suggestions based on NAME only (to avoid tokens like "bodyweight" dominating).
    const int minResults = 6;
    const int fallbackLimit = 12;
    if (containsMatches.isEmpty &&
        scored.length < minResults &&
        _exercises.length > scored.length) {
      _logger.fine(
        'searchExercises: No direct contains matches and scored.length=${scored.length} < minResults=$minResults — running name-only fallback',
      );
      final top = extractTop<Exercise>(
        query: lowerQuery,
        choices: _exercises,
        getter: (e) => e.name.toLowerCase(),
        limit: fallbackLimit,
        cutoff: 50, // allow more candidates but still keep a floor
      );
      final int bestScore = top.isNotEmpty ? top.first.score : 0;
      _logger.finer(
        'searchExercises fallback: topCandidates=${top.length}, bestScore=$bestScore',
      );
      final fallbackSample = top
          .take(8)
          .map((r) => '${r.choice.name}:${r.score}')
          .join(', ');
      if (fallbackSample.isNotEmpty) {
        _logger.finer('searchExercises fallback candidates: $fallbackSample');
      }
      if (bestScore >= 70) {
        // guard against unrelated queries
        for (final t in top) {
          if (!scored.containsKey(t.choice)) {
            scored[t.choice] = t.score;
            _logger.fine(
              'searchExercises fallback: adding ${t.choice.name} with score ${t.score}',
            );
            if (scored.length >= minResults) break;
          }
        }
      } else {
        _logger.fine(
          'searchExercises fallback: bestScore $bestScore below guard threshold, not adding fallback results',
        );
      }
    }

    // Sort by score desc, then by frequency desc, then by name asc for stability
    final sorted = scored.entries.toList()
      ..sort((a, b) {
        final scoreCmp = b.value.compareTo(a.value);
        if (scoreCmp != 0) return scoreCmp;

        // If scores are equal, prioritize by frequency
        final freqA = _exerciseFrequency[a.key.slug] ?? 0;
        final freqB = _exerciseFrequency[b.key.slug] ?? 0;
        final freqCmp = freqB.compareTo(freqA);
        if (freqCmp != 0) return freqCmp;

        return a.key.name.compareTo(b.key.name);
      });

    final results = sorted.map((e) => e.key).toList();
    // Log top result names for easier debugging
    final topNames = results.take(10).map((ex) => ex.name).toList();
    _logger.fine(
      'searchExercises result count=${results.length} for query="$trimmedQuery" (contains=${containsMatches.length}, fuzzyCandidates=${fuzzyResults.length}) top=${topNames.join(", ")}',
    );
    return results;
  }

  // Build a lowercased searchable string for an exercise for fuzzy matching
  String _buildSearchBlob(Exercise e) {
    final equipment = e.equipment.toLowerCase() == 'dumbell'
        ? 'dumbbell'
        : e.equipment.toLowerCase();
    final secondaries = e.secondaryMuscleGroups
        .map((mg) => mg.name.toLowerCase())
        .join(' ');
    final bodyweight = e.isBodyWeightExercise ? 'bodyweight' : '';
    final custom = e.isCustom ? 'custom' : '';
    final type = e.type.label.toLowerCase();
    final blob =
        '${e.name.toLowerCase()} ${e.primaryMuscleGroup.name.toLowerCase()} $secondaries $equipment $bodyweight $custom $type';
    // Use a very fine-grained log level because this is called many times during fuzzy evaluation.
    _logger.finest(
      'buildSearchBlob(${e.name}) => "$blob" (len=${blob.length})',
    );
    return blob;
  }

  // Test-only helpers to enable widget testing without DB
  void setDependenciesForTesting({
    ExerciseDao? exerciseDao,
    List<Exercise>? seedExercises,
  }) {
    _logger.fine('setDependenciesForTesting called');
    if (exerciseDao != null) {
      _exerciseDao = exerciseDao;
      _logger.fine('setDependenciesForTesting: exerciseDao overridden');
    }
    if (seedExercises != null) {
      _all = seedExercises;
      _logger.fine(
        'setDependenciesForTesting: seeded ${_all.length} exercises',
      );
    }
  }

  void resetForTesting() {
    _logger.fine('resetForTesting: clearing exercises');
    _all = [];
  }
}
