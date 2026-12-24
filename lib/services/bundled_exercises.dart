import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';
import 'package:toml/toml.dart';

import '../models/exercise.dart';
import '../models/muscle_group.dart';

// policy: allow-public-api split out of DatabaseHelper, its only caller.
/// Copies the exercises that ship with the app into the Exercise table.
class BundledExercises {
  const BundledExercises._();

  static const String asset = 'assets/gym_exercises_complete.toml';

  // policy: allow-public-api also marks the sample exercises.
  /// The bundled machines that are loaded with plates.
  static const Set<String> plateMachines = {
    'leg-press',
    'hack-squat-machine',
    'belt-squat',
    'seated-calf-raise',
    'hip-thrust-machine',
    'smith-machine-bench-press',
    'smith-machine-incline-bench-press',
    'smith-machine-reverse-grip-bench-press',
    'seated-smith-machine-shoulder-press',
    'smith-machine-bulgarian-split-squat',
    'smith-machine-front-squat',
    'smith-machine-squat',
    'smith-machine-one-handed-row',
    'smith-machine-hip-thrust',
  };

  static final Logger _logger = Logger('BundledExercises');

  /// Adds missing bundled exercises and refreshes the existing ones.
  /// User-created exercises are left alone.
  static Future<void> sync(DatabaseExecutor db) async {
    final toml = TomlDocument.parse(await rootBundle.loadString(asset)).toMap();
    final usedRows = await db.rawQuery(
      'SELECT DISTINCT exerciseSlug FROM WorkoutExercise',
    );
    final usedSlugs = {for (final row in usedRows) row['exerciseSlug']};

    var synced = 0;
    for (final entry in toml.entries) {
      if (!entry.key.startsWith('exercise_')) {
        continue;
      }
      try {
        final row = _toRow(entry.value as Map<String, dynamic>);
        await _write(db, row, keepType: usedSlugs.contains(row['slug']));
        synced++;
      } on FormatException catch (e) {
        _logger.severe('Skipping bundled ${entry.key}: ${e.message}');
      }
    }
    _logger.info('Synced $synced bundled exercises');
  }

  /// [keepType] leaves the type of an exercise that is already in use: sets
  /// logged as reps and weight would not show under a cardio exercise.
  static Future<void> _write(
    DatabaseExecutor db,
    Map<String, Object?> row, {
    required bool keepType,
  }) async {
    final updated = await db.update(
      'Exercise',
      keepType ? ({...row}..remove('type')) : row,
      where: 'slug = ? AND isCustom = 0',
      whereArgs: [row['slug']],
    );
    if (updated == 0) {
      await db.insert(
        'Exercise',
        row,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  static Map<String, Object?> _toRow(Map<String, dynamic> data) {
    final muscleGroup = data['primary_muscle_group'];
    final isKnownGroup = MuscleGroup.values.any((g) => g.name == muscleGroup);
    if (!isKnownGroup) {
      throw FormatException('invalid primary muscle group "$muscleGroup"');
    }
    // Some cardio entries, such as jumping lunges, are counted in reps.
    final isCardio = _flag(data, 'cardio') && _flag(data, 'timed');
    final type = isCardio ? ExerciseType.cardio : ExerciseType.strength;
    return {
      'slug': data['slug'],
      'name': data['name'],
      'primaryMuscleGroup': muscleGroup,
      'secondaryMuscleGroups': jsonEncode(
        data['secondary_muscle_groups'] ?? const [],
      ),
      'instructions': jsonEncode(data['instructions'] ?? const []),
      'equipment': data['equipment'] ?? '',
      'image': data['image'] ?? '',
      'animation': data['animation'] ?? '',
      'muscleActivation': jsonEncode(data['muscle_activation'] ?? const {}),
      'exerciseIntensity': (data['exercise_intensity'] as num? ?? 1.0)
          .toDouble(),
      'isBodyWeightExercise': _flag(data, 'bodyweight') ? 1 : 0,
      'isCustom': 0,
      'type': type.storageValue,
    };
  }

  static bool _flag(Map<String, dynamic> data, String key) {
    final value = data[key] ?? false;
    if (value is! bool) {
      throw FormatException('"$key" must be true or false');
    }
    return value;
  }
}
