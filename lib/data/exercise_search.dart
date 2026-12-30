import '../domain/exercise.dart';
import 'exercise_aliases.dart';

/// Every word typed has to be part of the name, or one typing mistake away from
/// the start of one of its words. Another name counts too, then the muscle and
/// the equipment, so that "bicep dumbbell" finds something. Best match first,
/// else in the given order.
// policy: allow-public-api the search of the real and the sample exercises.
List<ExerciseInfo> searchExercises(
  Iterable<ExerciseInfo> exercises,
  String text,
) {
  final words = _words(text);
  if (words.isEmpty) return List.unmodifiable(exercises);
  final full = [for (final word in words) ..._words(shortForms[word] ?? word)];

  final matches = <(int, int, ExerciseInfo)>[];
  for (final (index, exercise) in exercises.indexed) {
    // An own exercise can be called by the short form itself.
    final score =
        _score(full, exercise) ??
        (exercise.isOwn ? _score(words, exercise) : null);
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
int? _score(List<String> words, ExerciseInfo exercise) {
  final parts = _words(exercise.name);
  final text = _Searched(
    parts: parts,
    joined: parts.join(),
    other: otherNames[exercise.id] ?? '',
    about: [..._words(exercise.main?.label ?? ''), exercise.equipment.name],
  );
  var score = text.joined.startsWith(words.first) ? 0 : 1;
  for (final word in words) {
    final cost = text.costOf(word);
    if (cost == null) return null;
    score += cost;
  }
  return score;
}

class _Searched {
  const _Searched({
    required this.parts,
    required this.joined,
    required this.other,
    required this.about,
  });

  /// The words of the name, and all of them as one: "pullup" is "Pull-Up".
  final List<String> parts;
  final String joined;

  /// Its other names, and its muscle and equipment.
  final String other;
  final List<String> about;

  /// How far [word] is from this exercise, null when it says nothing of it.
  int? costOf(String word) {
    // "rows" and "pull ups" are looked for as one of them.
    final one = word.length > 2 && word.endsWith('s')
        ? word.substring(0, word.length - 1)
        : word;
    if (parts.any((part) => part.startsWith(one))) return 0;
    if (joined.contains(one) && (one.length > 3 || _inside(one))) return 1;
    if (one.length > 2 && other.contains(one)) return 1;
    if (word.length <= 3) return null;
    if (parts.any((part) => _isOneMistake(word, part))) return 2;
    return about.any((part) => _begins(part, word)) ? 3 : null;
  }

  bool _inside(String word) => parts.any((part) => part.contains(word));
}

/// "bicep" and "biceps" are the same muscle, whichever is typed.
bool _begins(String part, String word) =>
    part.startsWith(word) || word.startsWith(part);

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
