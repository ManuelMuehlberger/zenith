import 'package:flutter/foundation.dart';

import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/similarity.dart';
import '../../domain/stores.dart';

/// The one selected chip: a muscle, cardio, or neither for "All".
typedef MuscleChip = ({Muscle? muscle, bool cardio});

const MuscleChip allChip = (muscle: null, cardio: false);
const MuscleChip cardioChip = (muscle: null, cardio: true);

/// Exercises of the list under one [title], which the list of a search and of
/// a filter does not have.
typedef ExerciseSection = ({String? title, List<ExerciseInfo> exercises});

/// Search text, filters and chosen exercises of the list.
class BrowserController extends ChangeNotifier {
  /// With [replacing] an exercise is being switched out: without a search or a
  /// filter the list starts with what replaces it best, and leaves out the
  /// [unavailable] ones.
  BrowserController(this.store, {this.replacing, this.unavailable = const {}}) {
    store.addListener(_reload);
    _hits = _search();
  }

  final ExerciseStore store;
  final String? replacing;
  final Set<String> unavailable;

  var _text = '';
  Equipment? _equipment;
  var _chip = allChip;
  MusclePart? _part;
  var _partsOpen = false;
  final _picked = <String>[];
  late List<ExerciseInfo> _hits;

  String get text => _text;
  Equipment? get equipment => _equipment;
  MuscleChip get chip => _chip;

  /// The chosen part of the muscle of the [chip].
  MusclePart? get part => _part;

  /// The parts of the muscle of the [chip], none where it is not split.
  List<MusclePart> get parts => switch (_chip.muscle) {
    final muscle? => MusclePart.of(muscle),
    null => const [],
  };

  /// Whether the pictures of the parts are asked for.
  bool get partsOpen => _partsOpen;

  /// In the order they were added.
  List<String> get picked => List.unmodifiable(_picked);

  /// Kept until a filter or the store changes, so that adding one of hundreds
  /// does not search them all again.
  List<ExerciseInfo> get hits => _hits;

  /// The deleted exercises that the search and the filters would find.
  List<ExerciseInfo> get deleted {
    final text = _text.trim().toLowerCase();
    final muscle = _chip.muscle;
    return [
      for (final exercise in store.deleted)
        if (exercise.name.toLowerCase().contains(text) &&
            (_equipment == null || exercise.equipment == _equipment) &&
            (muscle == null || exercise.main == muscle) &&
            (_part == null || exercise.part == _part) &&
            (!_chip.cardio || exercise.kind == ExerciseKind.cardio))
          exercise,
    ];
  }

  /// The list is in the order of what replaces [replacing] best.
  bool get isRanked =>
      replacing != null &&
      _text.trim().isEmpty &&
      _equipment == null &&
      _chip == allChip;

  /// The [hits] as they are shown. What replaces an exercise with a part comes
  /// in groups, the same part first.
  List<ExerciseSection> get sections {
    if (!isRanked) return [(title: null, exercises: _hits)];
    final replaced = store.byId(replacing!);
    final part = replaced?.part;
    if (replaced == null || part == null) {
      return [(title: 'Closest to ${replaced?.name ?? ''}', exercises: _hits)];
    }
    final groups = groupedByPart(replaced, _hits);
    // As in "Other shoulder exercises".
    final muscle = part.muscle == Muscle.shoulders
        ? 'shoulder'
        : part.muscle.label.toLowerCase();
    // "Other" would have nothing to refer to without the first group.
    final sameMuscle = groups.samePart.isEmpty
        ? '${muscle[0].toUpperCase()}${muscle.substring(1)} exercises'
        : 'Other $muscle exercises';
    final sections = [
      (
        title: 'Also for the ${part.label.toLowerCase()}',
        exercises: groups.samePart,
      ),
      (title: sameMuscle, exercises: groups.sameMuscle),
      (title: 'Others', exercises: groups.others),
    ];
    return [
      for (final section in sections)
        if (section.exercises.isNotEmpty) section,
    ];
  }

  List<ExerciseInfo> _search() => isRanked
      ? [
          for (final exercise in store.closestTo(replacing!))
            if (!unavailable.contains(exercise.id)) exercise,
        ]
      : _ofPart(
          store.search(
            _text,
            equipment: _equipment,
            muscle: _chip.muscle,
            cardioOnly: _chip.cardio,
          ),
        );

  List<ExerciseInfo> _ofPart(List<ExerciseInfo> found) => _part == null
      ? found
      : [
          for (final exercise in found)
            if (exercise.part == _part) exercise,
        ];

  void _reload() {
    _picked.removeWhere((id) => store.byId(id) == null);
    _update();
  }

  void _update() {
    _hits = _search();
    notifyListeners();
  }

  set text(String value) {
    _text = value;
    _update();
  }

  set equipment(Equipment? value) {
    _equipment = value;
    _update();
  }

  /// Another chip has no part chosen, and its pictures are open.
  set chip(MuscleChip value) {
    if (value != _chip) {
      _chip = value;
      _part = null;
      _partsOpen = parts.isNotEmpty;
    }
    _update();
  }

  /// A tap on a chip: on the selected one it closes or opens the pictures.
  void tapChip(MuscleChip value) {
    if (value == _chip && parts.isNotEmpty) _partsOpen = !_partsOpen;
    chip = value;
  }

  /// A tap on the picture of a part chooses it, a second one clears it.
  void tapPart(MusclePart value) {
    _part = value == _part ? null : value;
    _update();
  }

  void closeParts() {
    if (!_partsOpen) return;
    _partsOpen = false;
    notifyListeners();
  }

  void clearFilters() {
    _text = '';
    _equipment = null;
    _chip = allChip;
    _part = null;
    _partsOpen = false;
    _update();
  }

  void toggle(String id) {
    if (!_picked.remove(id)) _picked.add(id);
    notifyListeners();
  }

  @override
  void dispose() {
    store.removeListener(_reload);
    super.dispose();
  }
}
