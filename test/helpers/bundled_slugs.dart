import 'dart:io';

/// The id of every bundled exercise.
Set<String> bundledSlugs() => {
  for (final match in RegExp(
    'slug = "(.+)"',
  ).allMatches(File('assets/gym_exercises_complete.toml').readAsStringSync()))
    match[1]!,
};
