import 'dart:io';

import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';

/// Every bundled exercise with what the search and the order look at.
List<ExerciseInfo> bundledExercises() {
  final blocks = File(
    'assets/gym_exercises_complete.toml',
  ).readAsStringSync().split(RegExp(r'^\[exercise', multiLine: true)).skip(1);
  String of(String block, String key) =>
      RegExp('^$key = "?(.*?)"?\$', multiLine: true).firstMatch(block)?[1] ??
      '';
  return [
    for (final block in blocks)
      ExerciseInfo(
        id: of(block, 'slug'),
        name: of(block, 'name'),
        kind: of(block, 'cardio') == 'true'
            ? ExerciseKind.cardio
            : ExerciseKind.strength,
        equipment:
            Equipment.values.asNameMap()[of(
              block,
              'equipment',
            ).toLowerCase()] ??
            Equipment.bodyweight,
        main: Muscle.values
            .where((m) => m.label == of(block, 'primary_muscle_group'))
            .firstOrNull,
      ),
  ];
}

/// The id of every bundled exercise.
Set<String> bundledSlugs() => {
  for (final match in RegExp(
    'slug = "(.+)"',
  ).allMatches(File('assets/gym_exercises_complete.toml').readAsStringSync()))
    match[1]!,
};
