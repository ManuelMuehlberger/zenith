import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/stores.dart';

/// Which muscles a tap on the figure chooses.
enum TapMode { main, help }

/// The state of the form, with the rules of its taps and of its button.
class OwnExerciseController extends ChangeNotifier {
  OwnExerciseController(this.store, {String name = '', this.editId}) {
    final edited = editId == null ? null : store.byId(editId!);
    if (edited != null) _load(edited);
    _originalName = edited?.name.toLowerCase();
    nameField.text = edited?.name ?? name;
    nameField.addListener(notifyListeners);
  }

  final ExerciseStore store;
  final String? editId;
  final nameField = TextEditingController();
  final noteField = TextEditingController();

  String? _originalName;
  var _kind = ExerciseKind.strength;
  var _mode = TapMode.main;
  Muscle? _main;
  final _helpers = <Muscle>{};
  Equipment? _equipment;
  String? _imagePath;
  var _logsLevel = true;
  Muscle? _refused;
  var _saving = false;

  ExerciseKind get kind => _kind;
  TapMode get mode => _mode;
  Muscle? get main => _main;
  Equipment? get equipment => _equipment;
  String? get imagePath => _imagePath;
  bool get logsLevel => _logsLevel;
  bool get saving => _saving;

  /// In the order of the groups (WD2).
  List<Muscle> get helpers => [
    for (final muscle in Muscle.values)
      if (_helpers.contains(muscle)) muscle,
  ];

  /// The equipment of the kind. Cardio has a machine or nothing.
  List<Equipment> get choices => _kind == ExerciseKind.cardio
      ? const [Equipment.machine, Equipment.bodyweight]
      : Equipment.values;

  String get hint {
    if (_refused case final muscle?) {
      return '${muscle.label} is already the main muscle';
    }
    return _mode == TapMode.main
        ? 'Tap the main muscle'
        : 'Tap the muscles that help, they count half';
  }

  /// What is still missing, or null when the exercise can be saved.
  String? get missing {
    final name = nameField.text.trim();
    if (name.isEmpty) return 'Give it a name';
    if (name.toLowerCase() != _originalName && store.isNameTaken(name)) {
      return 'This name is taken';
    }
    if (_kind == ExerciseKind.cardio) return null;
    if (_main == null) return 'Choose a main muscle';
    return _equipment == null ? 'Choose the equipment' : null;
  }

  void _load(ExerciseInfo exercise) {
    _kind = exercise.kind;
    _main = exercise.main;
    _helpers.addAll(exercise.helpers);
    _equipment = exercise.equipment;
    _imagePath = exercise.imagePath;
    _logsLevel = exercise.logsLevel;
    noteField.text = exercise.note;
  }

  set kind(ExerciseKind value) {
    _kind = value;
    if (!choices.contains(_equipment)) _equipment = null;
    notifyListeners();
  }

  set mode(TapMode value) {
    _mode = value;
    _refused = null;
    notifyListeners();
  }

  set equipment(Equipment? value) {
    _equipment = value;
    notifyListeners();
  }

  set imagePath(String? value) {
    _imagePath = value;
    notifyListeners();
  }

  set logsLevel(bool value) {
    _logsLevel = value;
    notifyListeners();
  }

  /// The first main muscle leads on to the helpers.
  void tapMuscle(Muscle muscle) {
    _refused = null;
    if (_mode == TapMode.main) {
      if (_main == null) _mode = TapMode.help;
      _main = muscle;
      _helpers.remove(muscle);
    } else if (muscle == _main) {
      _refused = muscle;
    } else if (!_helpers.remove(muscle)) {
      _helpers.add(muscle);
    }
    notifyListeners();
  }

  /// Creates or updates and returns the id. A second call while the first one
  /// runs returns null. Throws what the store throws.
  Future<String?> save() async {
    if (_saving || missing != null) return null;
    _saving = true;
    final cardio = _kind == ExerciseKind.cardio;
    final draft = OwnExerciseDraft(
      name: nameField.text.trim(),
      kind: _kind,
      main: cardio ? null : _main,
      helpers: cardio ? const [] : helpers,
      equipment: _equipment,
      note: noteField.text.trim(),
      imagePath: _imagePath,
      logsLevel: !cardio || _logsLevel,
    );
    try {
      final id = editId;
      if (id == null) return (await store.create(draft)).id;
      await store.update(id, draft);
      return id;
    } catch (_) {
      _saving = false;
      rethrow;
    }
  }

  @override
  void dispose() {
    nameField.dispose();
    noteField.dispose();
    super.dispose();
  }
}
