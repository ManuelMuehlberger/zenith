import 'package:flutter/foundation.dart';

import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/stores.dart';

/// The one selected chip: a muscle, cardio, or neither for "All".
typedef MuscleChip = ({Muscle? muscle, bool cardio});

const MuscleChip allChip = (muscle: null, cardio: false);
const MuscleChip cardioChip = (muscle: null, cardio: true);

/// Search text, filters and chosen exercises of the list.
class BrowserController extends ChangeNotifier {
  BrowserController(this.store) {
    store.addListener(_reload);
    _hits = _search();
  }

  final ExerciseStore store;

  var _text = '';
  Equipment? _equipment;
  var _chip = allChip;
  final _picked = <String>[];
  late List<ExerciseInfo> _hits;

  String get text => _text;
  Equipment? get equipment => _equipment;
  MuscleChip get chip => _chip;

  /// In the order they were added.
  List<String> get picked => List.unmodifiable(_picked);

  /// Kept until a filter or the store changes, so that adding one of hundreds
  /// does not search them all again.
  List<ExerciseInfo> get hits => _hits;

  List<ExerciseInfo> _search() => store.search(
    _text,
    equipment: _equipment,
    muscle: _chip.muscle,
    cardioOnly: _chip.cardio,
  );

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

  set chip(MuscleChip value) {
    _chip = value;
    _update();
  }

  void clearFilters() {
    _text = '';
    _equipment = null;
    _chip = allChip;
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
