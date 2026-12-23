import '../domain/exercise.dart';

/// Every word typed has to be part of the name, or one typing mistake away from
/// the start of one of its words. Best match first, else in the given order.
// policy: allow-public-api the search of the real and the sample exercises.
List<ExerciseInfo> searchExercises(
  Iterable<ExerciseInfo> exercises,
  String text,
) {
  final words = _words(text);
  if (words.isEmpty) return List.unmodifiable(exercises);

  final matches = <(int, int, ExerciseInfo)>[];
  for (final (index, exercise) in exercises.indexed) {
    final score = _score(words, exercise.name.toLowerCase());
    if (score != null) matches.add((score, index, exercise));
  }
  matches.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return List.unmodifiable(matches.map((match) => match.$3));
}

List<String> _words(String text) => text
    .toLowerCase()
    .split(RegExp(r'[\s-]+'))
    .where((word) => word.isNotEmpty)
    .toList();

/// Lower is better, null is no match.
int? _score(List<String> words, String name) {
  var score = name.startsWith(words.first) ? 0 : 1;
  for (final word in words) {
    if (name.contains(word)) continue;
    final close =
        word.length > 3 &&
        _words(name).any((part) => _isOneMistake(word, part));
    if (!close) return null;
    score += 2;
  }
  return score;
}

/// Whether one change, gap, extra or swapped letter turns [typed] into the
/// start of [word].
bool _isOneMistake(String typed, String word) {
  var same = 0;
  while (same < typed.length &&
      same < word.length &&
      typed[same] == word[same]) {
    same++;
  }
  final rest = typed.substring(same);
  final other = word.substring(same);
  if (rest.isEmpty) return true;
  bool begins(String a, int from) =>
      from <= other.length && other.substring(from).startsWith(a);
  final swapped =
      rest.length > 1 &&
      other.length > 1 &&
      rest[0] == other[1] &&
      rest[1] == other[0] &&
      begins(rest.substring(2), 2);
  return swapped ||
      begins(rest.substring(1), 1) ||
      begins(rest, 1) ||
      begins(rest.substring(1), 0);
}
